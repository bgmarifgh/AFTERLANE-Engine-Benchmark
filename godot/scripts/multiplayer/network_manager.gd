class_name NetworkManager
extends Node

## AFTERLANE Phase 5 — Client ENet Transport & Vehicle Replication Manager
## Completely optional: in default SOLO mode, zero sockets are opened and zero
## per-frame overhead is added to local Free Roam, Racing, Drift, or Ghost Replay.
## Uses Godot 4.4.1 ENetConnection directly (no fragile node-path RPC coupling).

enum Role {
	NONE = 0,
	CLIENT = 1
}

enum ConnState {
	SOLO = 0,       # No multiplayer session requested (default)
	OFFLINE = 1,    # Disconnected or failed connection
	CONNECTING = 2, # Active ENet handshake in progress
	ONLINE = 3      # Server-validated MSG_WELCOME completed
}

signal connection_state_changed(new_state: int, detail_text: String)
signal roster_updated(roster: Array[Dictionary])
signal player_joined(player_id: int, display_name: String)
signal player_left(player_id: int, reason: String)
signal connection_error(message: String)

var config: NetworkConfig = NetworkConfig.new()
var session: NetworkSession = NetworkSession.new()
var diagnostics: NetworkDiagnostics = NetworkDiagnostics.new()

var role: int = Role.NONE
var conn_state: int = ConnState.SOLO
var local_player_id: int = 0
var active_vehicle_id: String = "charger_rt_classic"

var _enet: ENetConnection
var _server_peer: ENetPacketPeer
var _replicas_root: Node3D
var _replicas: Dictionary = {} # int player_id -> NetworkVehicleReplica

var _connect_elapsed: float = 0.0
var _send_timer: float = 0.0
var _hb_timer: float = 0.0
var _local_seq: int = 0
var _last_pong_local_ms: int = 0
var _server_time_offset_ms: float = 0.0
var _has_server_offset: bool = false

var _user_requested_disconnect: bool = false
var _reconnect_attempts: int = 0
var _reconnect_timer: float = -1.0
var _last_roster_sig: String = ""
var _last_markers_out: Array[Dictionary] = []

func setup(remote_players_parent: Node3D, veh_id: String = "charger_rt_classic") -> void:
	config.load_config()
	active_vehicle_id = veh_id
	_replicas_root = remote_players_parent
	diagnostics.interp_delay_ms = config.interp_delay_ms

func connect_to_server(address: String = "", port: int = -1, p_name: String = "") -> bool:
	var addr: String = address.strip_edges() if not address.strip_edges().is_empty() else config.server_address
	var prt: int = port if port > 0 else config.server_port
	var nm: String = p_name if not p_name.strip_edges().is_empty() else config.player_name

	if not config.apply_user_endpoint(addr, prt, nm):
		var err_msg: String = "Invalid server address or port (1024-65535)."
		diagnostics.last_error = err_msg
		connection_error.emit(err_msg)
		return false

	_teardown_socket(false)
	_user_requested_disconnect = false
	_reconnect_attempts = 0
	_reconnect_timer = -1.0
	diagnostics.reset()
	diagnostics.last_error = ""
	diagnostics.disconnect_reason = ""
	return _begin_enet_connect()

func _begin_enet_connect() -> bool:
	_enet = ENetConnection.new()
	var err: Error = _enet.create_host(1, 2)
	if err != OK:
		var msg: String = "Failed to initialize ENet client (err %d)." % int(err)
		diagnostics.last_error = msg
		_set_state(ConnState.OFFLINE, msg)
		connection_error.emit(msg)
		_enet = null
		return false

	_server_peer = _enet.connect_to_host(config.server_address, config.server_port, 2)
	if _server_peer == null:
		var msg2: String = "Unable to connect to %s:%d." % [config.server_address, config.server_port]
		diagnostics.last_error = msg2
		_enet.destroy()
		_enet = null
		_set_state(ConnState.OFFLINE, msg2)
		connection_error.emit(msg2)
		return false

	role = Role.CLIENT
	_connect_elapsed = 0.0
	_send_timer = 0.0
	_hb_timer = 0.0
	_has_server_offset = false
	_set_state(ConnState.CONNECTING, "Connecting %s:%d" % [config.server_address, config.server_port])
	return true

func disconnect_from_server(reason: String = "Disconnected") -> void:
	_user_requested_disconnect = true
	_reconnect_timer = -1.0
	_reconnect_attempts = 0
	diagnostics.disconnect_reason = reason
	_teardown_socket(true)
	_clear_all_replicas()
	session.reset("")
	local_player_id = 0
	role = Role.NONE
	_set_state(ConnState.SOLO, "Offline Free Roam")
	_emit_roster_if_changed()

func _teardown_socket(send_graceful: bool) -> void:
	if _server_peer != null and send_graceful:
		_server_peer.peer_disconnect_now(0)
	_server_peer = null
	if _enet != null:
		_enet.destroy()
		_enet = null

func step(delta: float, local_vs: VehicleVisualState) -> void:
	# Pending reconnect backoff
	if _reconnect_timer >= 0.0:
		_reconnect_timer -= delta
		if _reconnect_timer <= 0.0:
			_reconnect_timer = -1.0
			_begin_enet_connect()
		return

	if _enet == null or role != Role.CLIENT:
		return

	var now_ms: int = Time.get_ticks_msec()

	# Poll ENet events (capped per frame to protect Android frame pacing)
	var polls: int = 0
	while _enet != null and polls < 24:
		polls += 1
		var ev: Array = _enet.service(0)
		var ev_type: int = int(ev[0])
		if ev_type == ENetConnection.EVENT_NONE:
			break
		var peer: ENetPacketPeer = ev[1] as ENetPacketPeer
		match ev_type:
			ENetConnection.EVENT_CONNECT:
				_send_hello()
			ENetConnection.EVENT_DISCONNECT:
				_handle_disconnect("Server closed connection")
				return
			ENetConnection.EVENT_RECEIVE:
				if peer != null:
					var pkt: PackedByteArray = peer.get_packet()
					var ch: int = int(ev[3])
					_handle_packet(pkt, ch, now_ms)

	if conn_state == ConnState.CONNECTING:
		_connect_elapsed += delta
		if _connect_elapsed >= config.connect_timeout_sec:
			_handle_disconnect("Connection timed out")
		return

	if conn_state != ConnState.ONLINE or _server_peer == null:
		return

	# Check server silence timeout
	if _last_pong_local_ms > 0 and float(now_ms - _last_pong_local_ms) > (config.client_timeout_sec * 1000.0):
		_handle_disconnect("Server heartbeat timeout")
		return

	# Periodic heartbeat RTT ping
	_hb_timer += delta
	if _hb_timer >= config.heartbeat_interval_sec:
		_hb_timer = 0.0
		_send_ping(now_ms)

	# Send compact local vehicle state at configured Hz (independent of DrivableCar input!)
	_send_timer += delta
	var send_interval: float = config.get_send_interval_sec()
	if _send_timer >= send_interval and local_vs != null:
		_send_timer = 0.0
		_local_seq += 1
		var ns: NetworkVehicleState = NetworkVehicleState.from_visual_state(local_player_id, _local_seq, now_ms, local_vs)
		var bytes: PackedByteArray = ns.encode_client_packet()
		_server_peer.send(NetworkProtocol.CHANNEL_STATE, bytes, 0) # unreliable sequenced
		diagnostics.record_tx()

	# Smooth remote vehicle replica interpolation
	var avg_interp: float = config.interp_delay_ms
	if not _replicas.is_empty():
		var sum_i: float = 0.0
		for rep_v in _replicas.values():
			var rep: NetworkVehicleReplica = rep_v as NetworkVehicleReplica
			rep.interp_delay_ms = config.interp_delay_ms
			rep.max_extrapolation_ms = config.max_extrapolation_ms
			rep.step_interpolation(now_ms, _server_time_offset_ms)
			sum_i += rep.get_current_interp_delay_ms()
		avg_interp = sum_i / float(_replicas.size())
	diagnostics.interp_delay_ms = avg_interp
	diagnostics.connected_players = maxi(1, session.get_player_count())

	# Real ENet transport statistics
	var enet_loss_ratio: float = -1.0
	if _server_peer != null:
		var enet_rtt: float = _server_peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)
		if enet_rtt > 0.0 and diagnostics.ping_ms < 0:
			diagnostics.ping_ms = int(roundf(enet_rtt))
		var raw_loss: float = _server_peer.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS)
		if raw_loss >= 0.0:
			enet_loss_ratio = raw_loss / float(ENetPacketPeer.PACKET_LOSS_SCALE)
	diagnostics.tick(delta, enet_loss_ratio)

func _send_hello() -> void:
	if _server_peer == null:
		return
	var pkt: PackedByteArray = NetworkProtocol.make_control_packet(NetworkProtocol.MSG_HELLO, {
		"pv": NetworkProtocol.PROTOCOL_VERSION,
		"wv": config.get_world_version(),
		"name": config.player_name,
		"veh": active_vehicle_id
	})
	_server_peer.send(NetworkProtocol.CHANNEL_CONTROL, pkt, ENetPacketPeer.FLAG_RELIABLE)

func _send_ping(now_ms: int) -> void:
	if _server_peer == null:
		return
	var pkt: PackedByteArray = NetworkProtocol.make_control_packet(NetworkProtocol.MSG_PING, {
		"ct": now_ms
	})
	_server_peer.send(NetworkProtocol.CHANNEL_CONTROL, pkt, ENetPacketPeer.FLAG_RELIABLE)

func _handle_packet(pkt: PackedByteArray, channel: int, now_ms: int) -> void:
	if pkt.is_empty():
		return
	if channel == NetworkProtocol.CHANNEL_STATE:
		_handle_world_snapshot(pkt, now_ms)
		return
	var d: Dictionary = NetworkProtocol.parse_control_packet(pkt, 4096)
	if d.is_empty():
		return
	var t: int = int(d.get("t", -1))
	match t:
		NetworkProtocol.MSG_WELCOME:
			_handle_welcome(d, now_ms)
		NetworkProtocol.MSG_REJECT:
			var reason: String = str(d.get("msg", "Rejected by server"))
			diagnostics.last_error = reason
			_user_requested_disconnect = true # Do not auto-reconnect on version/full rejection
			_handle_disconnect(reason)
		NetworkProtocol.MSG_PLAYER_JOINED:
			var pid: int = int(d.get("id", 0))
			if pid > 0 and pid != local_player_id:
				var p_name: String = str(d.get("name", "Driver"))
				var v_id: String = str(d.get("veh", "charger_rt_classic"))
				var c_idx: int = int(d.get("col", 0))
				session.add_client_player(pid, p_name, v_id, c_idx, false)
				_ensure_replica(pid, p_name, v_id, c_idx)
				player_joined.emit(pid, p_name)
				_emit_roster_if_changed()
		NetworkProtocol.MSG_PLAYER_LEFT:
			var pid_l: int = int(d.get("id", 0))
			var why: String = str(d.get("msg", "Left"))
			if pid_l > 0 and pid_l != local_player_id:
				session.remove_by_id(pid_l)
				_remove_replica(pid_l)
				player_left.emit(pid_l, why)
				_emit_roster_if_changed()
		NetworkProtocol.MSG_PONG:
			var ct: int = int(d.get("ct", 0))
			var st: int = int(d.get("st", 0))
			if ct > 0 and now_ms >= ct:
				var rtt: int = now_ms - ct
				diagnostics.ping_ms = rtt
				var est_offset: float = float(st) - (float(ct) + float(rtt) * 0.5)
				if not _has_server_offset:
					_server_time_offset_ms = est_offset
					_has_server_offset = true
				else:
					_server_time_offset_ms = lerpf(_server_time_offset_ms, est_offset, 0.25)
				_last_pong_local_ms = now_ms
		NetworkProtocol.MSG_CLIENT_RACE_CLAIM:
			var r_msg: String = str(d.get("msg", "Client race results are not trusted."))
			diagnostics.last_error = r_msg
			connection_error.emit(r_msg)

func _handle_welcome(d: Dictionary, now_ms: int) -> void:
	var server_wv: String = str(d.get("wv", ""))
	if server_wv != config.get_world_version():
		_user_requested_disconnect = true
		_handle_disconnect("World version mismatch (%s)" % server_wv)
		return

	local_player_id = int(d.get("id", 0))
	if local_player_id <= 0:
		_handle_disconnect("Invalid server-assigned player ID")
		return

	_clear_all_replicas()
	session.reset(str(d.get("sid", "")))
	_last_pong_local_ms = now_ms
	_reconnect_attempts = 0
	var server_t: int = int(d.get("st", 0))
	_server_time_offset_ms = float(server_t - now_ms)
	_has_server_offset = true

	var raw_roster: Variant = d.get("roster", [])
	if raw_roster is Array:
		for item in (raw_roster as Array):
			if item is Dictionary:
				var e: Dictionary = item as Dictionary
				var pid: int = int(e.get("id", 0))
				if pid <= 0:
					continue
				var nm: String = str(e.get("name", "Driver"))
				var vid: String = str(e.get("veh", "charger_rt_classic"))
				var col: int = int(e.get("col", 0))
				var is_loc: bool = (pid == local_player_id)
				session.add_client_player(pid, nm, vid, col, is_loc)
				if not is_loc:
					_ensure_replica(pid, nm, vid, col)

	_set_state(ConnState.ONLINE, "Session %s" % session.session_id)
	_emit_roster_if_changed()

func _handle_world_snapshot(pkt: PackedByteArray, now_ms: int) -> void:
	if pkt.size() < 11 or pkt[0] != NetworkProtocol.MSG_WORLD_SNAPSHOT:
		return
	var spb := StreamPeerBuffer.new()
	spb.data_array = pkt
	spb.seek(1)
	var server_seq: int = spb.get_u32()
	var server_t_ms: int = spb.get_u32()
	var count: int = spb.get_u16()
	var expected_bytes: int = 11 + count * NetworkVehicleState.RECORD_SIZE
	if pkt.size() < expected_bytes or count > 32:
		return

	diagnostics.record_rx_snapshot(server_seq)
	if not _has_server_offset:
		_server_time_offset_ms = float(server_t_ms - now_ms)
		_has_server_offset = true
	_last_pong_local_ms = now_ms

	for _i in range(count):
		var ns: NetworkVehicleState = NetworkVehicleState.decode_record_from(spb)
		if ns == null or not ns.is_finite_and_in_bounds():
			continue
		if ns.player_id == local_player_id or ns.player_id <= 0:
			continue
		if _replicas.has(ns.player_id):
			var rep: NetworkVehicleReplica = _replicas[ns.player_id] as NetworkVehicleReplica
			rep.push_snapshot(ns, now_ms)

func _handle_disconnect(reason: String) -> void:
	diagnostics.disconnect_reason = reason
	_teardown_socket(false)
	_clear_all_replicas()
	session.reset("")
	local_player_id = 0
	role = Role.NONE
	_set_state(ConnState.OFFLINE, reason)
	_emit_roster_if_changed()

	if not _user_requested_disconnect and _reconnect_attempts < config.reconnect_max_attempts:
		_reconnect_attempts += 1
		_reconnect_timer = config.reconnect_delay_sec
		connection_error.emit("%s (retry %d/%d)" % [reason, _reconnect_attempts, config.reconnect_max_attempts])
	elif not reason.is_empty():
		connection_error.emit(reason)

func _ensure_replica(pid: int, p_name: String, v_id: String, color_idx: int) -> void:
	if _replicas_root == null:
		return
	if _replicas.has(pid):
		var existing: NetworkVehicleReplica = _replicas[pid] as NetworkVehicleReplica
		existing.setup_identity(pid, p_name, v_id, color_idx)
		return
	var rep := NetworkVehicleReplica.new()
	rep.setup_identity(pid, p_name, v_id, color_idx)
	_replicas_root.add_child(rep)
	_replicas[pid] = rep

func _remove_replica(pid: int) -> void:
	if not _replicas.has(pid):
		return
	var rep: NetworkVehicleReplica = _replicas[pid] as NetworkVehicleReplica
	_replicas.erase(pid)
	if rep != null:
		rep.queue_free()

func _clear_all_replicas() -> void:
	for rep_v in _replicas.values():
		var rep: NetworkVehicleReplica = rep_v as NetworkVehicleReplica
		if rep != null:
			rep.queue_free()
	_replicas.clear()

func _set_state(new_state: int, detail: String) -> void:
	conn_state = new_state
	diagnostics.connected_players = maxi(1, session.get_player_count()) if new_state == ConnState.ONLINE else 1
	connection_state_changed.emit(new_state, detail)

func _emit_roster_if_changed() -> void:
	var roster: Array[Dictionary] = session.get_public_roster()
	var sig: String = JSON.stringify(roster)
	if sig != _last_roster_sig:
		_last_roster_sig = sig
		roster_updated.emit(roster)

func get_remote_map_markers() -> Array[Dictionary]:
	_last_markers_out.clear()
	if conn_state != ConnState.ONLINE:
		return _last_markers_out
	for rep_v in _replicas.values():
		var rep: NetworkVehicleReplica = rep_v as NetworkVehicleReplica
		if rep == null:
			continue
		var entry: Dictionary = session.get_by_id(rep.player_id)
		var c_idx: int = int(entry.get("color_idx", 0))
		var col: Color = NetworkVehicleReplica.PAINT_PALETTE[posmod(c_idx, NetworkVehicleReplica.PAINT_PALETTE.size())]
		_last_markers_out.append({
			"id": str(rep.player_id),
			"pos": rep.get_latest_position_xz(),
			"yaw": rep.get_latest_yaw(),
			"label": rep.display_name,
			"color": col
		})
	return _last_markers_out

func _exit_tree() -> void:
	_teardown_socket(true)
	_clear_all_replicas()
