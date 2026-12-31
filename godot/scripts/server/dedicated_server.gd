class_name DedicatedServer
extends Node

## AFTERLANE Phase 5 — Headless Dedicated ENet Server
## Run via:
##   godot4 --headless --path godot res://scenes/server/dedicated_server.tscn -- --port=24565 --bind=0.0.0.0 --max-clients=4
## Server-authoritative session lifecycle, world-version handshake, rate limiting,
## movement-bound validation, heartbeat timeouts, and snapshot broadcasting.
## Zero rendering, zero GPU, zero Android client hosting.

var config: NetworkConfig = NetworkConfig.new()
var session: NetworkSession = NetworkSession.new()

var bind_address: String = "0.0.0.0"
var _enet: ENetConnection
var _running: bool = false
var _server_seq: int = 0
var _broadcast_timer: float = 0.0
var _sweep_timer: float = 0.0
var _log_timer: float = 0.0
var _total_rejected_states: int = 0

func _ready() -> void:
	_parse_cli_args()
	_start_server()

func _parse_cli_args() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--port="):
			config.server_port = clampi(a.substr(7).to_int(), 1024, 65535)
		elif a.begins_with("--bind="):
			var ip: String = a.substr(7).strip_edges()
			if NetworkConfig.is_valid_host(ip):
				bind_address = ip
		elif a.begins_with("--max-clients="):
			config.max_clients = clampi(a.substr(14).to_int(), 1, 16)
		elif a.begins_with("--snapshot-hz="):
			config.snapshot_send_hz = clampf(a.substr(14).to_float(), 5.0, 25.0)

func _start_server() -> void:
	var sid: String = "AL-%d" % (int(Time.get_unix_time_from_system()) % 100000)
	session.reset(sid)
	_enet = ENetConnection.new()
	var err: Error = _enet.create_host_bound(bind_address, config.server_port, config.max_clients, 2)
	if err != OK:
		push_error("[AFTERLANE-SRV] Failed to bind ENet UDP %s:%d (err %d)" % [bind_address, config.server_port, int(err)])
		get_tree().quit(1)
		return
	_running = true
	print("[AFTERLANE-SRV] Started session=%s bind=%s:%d max_clients=%d snap_hz=%.1f world=%s proto=%d" % [
		sid, bind_address, config.server_port, config.max_clients, config.snapshot_send_hz,
		NetworkProtocol.WORLD_VERSION, NetworkProtocol.PROTOCOL_VERSION
	])

func _physics_process(delta: float) -> void:
	if not _running or _enet == null:
		return

	var now_ms: int = Time.get_ticks_msec()

	var polls: int = 0
	while polls < 64:
		polls += 1
		var ev: Array = _enet.service(0)
		var ev_type: int = int(ev[0])
		if ev_type == ENetConnection.EVENT_NONE:
			break
		var peer: ENetPacketPeer = ev[1] as ENetPacketPeer
		match ev_type:
			ENetConnection.EVENT_CONNECT:
				if peer != null:
					print("[AFTERLANE-SRV] Incoming peer connected (awaiting HELLO)")
			ENetConnection.EVENT_DISCONNECT:
				if peer != null:
					_handle_peer_disconnect(peer, "Disconnected")
			ENetConnection.EVENT_RECEIVE:
				if peer != null:
					var pkt: PackedByteArray = peer.get_packet()
					var ch: int = int(ev[3])
					_handle_packet(peer, pkt, ch, now_ms)

	# Broadcast authoritative validated world snapshots
	_broadcast_timer += delta
	if _broadcast_timer >= config.get_send_interval_sec():
		_broadcast_timer = 0.0
		_broadcast_world_snapshot(now_ms)

	# Sweep timed-out inactive clients
	_sweep_timer += delta
	if _sweep_timer >= 1.0:
		_sweep_timer = 0.0
		_sweep_timeouts(now_ms)

	# Periodic concise operational log
	_log_timer += delta
	if _log_timer >= 15.0:
		_log_timer = 0.0
		if session.get_player_count() > 0:
			print("[AFTERLANE-SRV] Status players=%d/%d seq=%d rejected_states=%d" % [
				session.get_player_count(), config.max_clients, _server_seq, _total_rejected_states
			])

func _handle_packet(peer: ENetPacketPeer, pkt: PackedByteArray, channel: int, now_ms: int) -> void:
	if pkt.is_empty():
		return
	if channel == NetworkProtocol.CHANNEL_STATE:
		_handle_client_state(peer, pkt, now_ms)
		return
	if pkt.size() > NetworkProtocol.MAX_PACKET_BYTES * 2:
		return
	var d: Dictionary = NetworkProtocol.parse_control_packet(pkt, NetworkProtocol.MAX_PACKET_BYTES * 2)
	if d.is_empty():
		return
	var t: int = int(d.get("t", -1))
	match t:
		NetworkProtocol.MSG_HELLO:
			_handle_hello(peer, d, now_ms)
		NetworkProtocol.MSG_PING:
			_handle_ping(peer, d, now_ms)
		NetworkProtocol.MSG_CLIENT_RACE_CLAIM:
			# Security invariant: NEVER trust client-submitted race results.
			_send_control(peer, NetworkProtocol.MSG_CLIENT_RACE_CLAIM, {
				"code": NetworkProtocol.REJECT_UNTRUSTED_RESULT,
				"msg": "Server authority rejected untrusted client race result claim."
			})
			print("[AFTERLANE-SRV] Rejected untrusted client race claim.")

func _handle_hello(peer: ENetPacketPeer, d: Dictionary, now_ms: int) -> void:
	var pv: int = int(d.get("pv", -1))
	if pv != NetworkProtocol.PROTOCOL_VERSION:
		_reject_peer(peer, NetworkProtocol.REJECT_PROTOCOL_MISMATCH, "Protocol mismatch (server v%d)" % NetworkProtocol.PROTOCOL_VERSION)
		return
	var wv: String = str(d.get("wv", ""))
	if wv != NetworkProtocol.WORLD_VERSION:
		_reject_peer(peer, NetworkProtocol.REJECT_WORLD_MISMATCH, "World version mismatch (expected %s)" % NetworkProtocol.WORLD_VERSION)
		return
	if session.get_player_count() >= config.max_clients and session.get_by_peer(peer).is_empty():
		_reject_peer(peer, NetworkProtocol.REJECT_SERVER_FULL, "Server full (%d/%d)" % [session.get_player_count(), config.max_clients])
		return

	var p_name: String = str(d.get("name", "Driver"))
	var v_id: String = str(d.get("veh", "charger_rt_classic"))
	var entry: Dictionary = session.add_server_player(peer, p_name, v_id, now_ms)
	var pid: int = int(entry["id"])

	# Send WELCOME with full real roster
	var roster_wire: Array[Dictionary] = []
	for r in session.get_public_roster():
		roster_wire.append({
			"id": int(r["id"]),
			"name": str(r["name"]),
			"veh": str(r["vehicle_id"]),
			"col": int(r["color_idx"])
		})
	_send_control(peer, NetworkProtocol.MSG_WELCOME, {
		"id": pid,
		"sid": session.session_id,
		"st": now_ms,
		"wv": NetworkProtocol.WORLD_VERSION,
		"hz": config.snapshot_send_hz,
		"roster": roster_wire
	})

	# Notify all OTHER real peers
	var join_pkt: PackedByteArray = NetworkProtocol.make_control_packet(NetworkProtocol.MSG_PLAYER_JOINED, {
		"id": pid,
		"name": str(entry["name"]),
		"veh": str(entry["vehicle_id"]),
		"col": int(entry["color_idx"])
	})
	for other in session.get_peer_list():
		if other != peer:
			other.send(NetworkProtocol.CHANNEL_CONTROL, join_pkt, ENetPacketPeer.FLAG_RELIABLE)

	print("[AFTERLANE-SRV] JOINED id=%d name='%s' veh='%s' players=%d/%d" % [
		pid, str(entry["name"]), str(entry["vehicle_id"]), session.get_player_count(), config.max_clients
	])

func _handle_ping(peer: ENetPacketPeer, d: Dictionary, now_ms: int) -> void:
	var entry: Dictionary = session.get_by_peer(peer)
	if entry.is_empty():
		return
	entry["last_seen_ms"] = now_ms
	var enet_rtt: float = peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)
	if enet_rtt > 0.0:
		entry["ping_ms"] = int(roundf(enet_rtt))
	_send_control(peer, NetworkProtocol.MSG_PONG, {
		"ct": int(d.get("ct", 0)),
		"st": now_ms
	})

func _handle_client_state(peer: ENetPacketPeer, pkt: PackedByteArray, now_ms: int) -> void:
	var entry: Dictionary = session.get_by_peer(peer)
	if entry.is_empty():
		return # Ignore unauthenticated packets before HELLO/WELCOME
	if pkt.size() != NetworkVehicleState.CLIENT_PACKET_SIZE:
		_reject_update(entry)
		return

	# Per-client rate limit (guards packet-flooding DoS)
	var min_dt_ms: float = 1000.0 / NetworkConfig.MAX_RATE_HZ
	var prev_state_ms: int = int(entry.get("last_state_ms", 0))
	if prev_state_ms > 0 and float(now_ms - prev_state_ms) < min_dt_ms * 0.72:
		_reject_update(entry)
		return

	var ns: NetworkVehicleState = NetworkVehicleState.decode_client_packet(pkt)
	if ns == null or not ns.is_finite_and_in_bounds():
		_reject_update(entry)
		return

	# Monotonic sequence check (drop stale/replayed packets)
	var last_seq: int = int(entry.get("last_seq", -1))
	if ns.seq <= last_seq:
		return

	# Displacement / speed sanity guard against teleport hacks
	var prev_state: NetworkVehicleState = entry.get("state", null) as NetworkVehicleState
	if prev_state != null and prev_state_ms > 0:
		var dt_s: float = clampf(float(now_ms - prev_state_ms) * 0.001, 0.02, 2.0)
		var jump_m: float = ns.position.distance_to(prev_state.position)
		if jump_m > NetworkConfig.MAX_TELEPORT_DIST_M and (jump_m / dt_s) > (NetworkConfig.MAX_SPEED_MS * 1.45):
			_reject_update(entry)
			return

	# Server identity lock: NEVER trust client-provided player_id
	ns.player_id = int(entry["id"])
	ns.time_ms = now_ms

	entry["state"] = ns
	entry["last_seq"] = ns.seq
	entry["last_state_ms"] = now_ms
	entry["last_seen_ms"] = now_ms

func _reject_update(entry: Dictionary) -> void:
	_total_rejected_states += 1
	entry["rejected_count"] = int(entry.get("rejected_count", 0)) + 1

func _broadcast_world_snapshot(now_ms: int) -> void:
	var all_players: Array = session.get_all_players_raw()
	if all_players.is_empty():
		return
	var states: Array[NetworkVehicleState] = []
	for pv in all_players:
		var e: Dictionary = pv as Dictionary
		var st: NetworkVehicleState = e.get("state", null) as NetworkVehicleState
		if st != null:
			states.append(st)
	if states.is_empty():
		return

	_server_seq += 1
	var spb := StreamPeerBuffer.new()
	spb.put_u8(NetworkProtocol.MSG_WORLD_SNAPSHOT)
	spb.put_u32(_server_seq & 0xFFFFFFFF)
	spb.put_u32(now_ms & 0xFFFFFFFF)
	spb.put_u16(states.size())
	for st in states:
		st.encode_record_into(spb)

	var bytes: PackedByteArray = spb.data_array
	if bytes.size() > NetworkProtocol.MAX_WORLD_SNAPSHOT_BYTES:
		return
	for peer in session.get_peer_list():
		peer.send(NetworkProtocol.CHANNEL_STATE, bytes, 0) # unreliable sequenced

func _sweep_timeouts(now_ms: int) -> void:
	var timeout_ms: float = config.client_timeout_sec * 1000.0
	var timed_out: Array[ENetPacketPeer] = []
	for pv in session.get_all_players_raw():
		var e: Dictionary = pv as Dictionary
		var last_ms: int = int(e.get("last_seen_ms", now_ms))
		if float(now_ms - last_ms) > timeout_ms:
			var p: ENetPacketPeer = e.get("peer", null) as ENetPacketPeer
			if p != null:
				timed_out.append(p)
	for p in timed_out:
		_handle_peer_disconnect(p, "Timeout")
		p.peer_disconnect_now(NetworkProtocol.REJECT_TIMEOUT)

func _handle_peer_disconnect(peer: ENetPacketPeer, reason: String) -> void:
	var removed: Dictionary = session.remove_by_peer(peer)
	if removed.is_empty():
		return
	var pid: int = int(removed["id"])
	var left_pkt: PackedByteArray = NetworkProtocol.make_control_packet(NetworkProtocol.MSG_PLAYER_LEFT, {
		"id": pid,
		"msg": reason
	})
	for other in session.get_peer_list():
		other.send(NetworkProtocol.CHANNEL_CONTROL, left_pkt, ENetPacketPeer.FLAG_RELIABLE)
	print("[AFTERLANE-SRV] LEFT id=%d name='%s' reason=%s players=%d/%d" % [
		pid, str(removed["name"]), reason, session.get_player_count(), config.max_clients
	])

func _reject_peer(peer: ENetPacketPeer, code: int, msg: String) -> void:
	_send_control(peer, NetworkProtocol.MSG_REJECT, {"code": code, "msg": msg})
	peer.peer_disconnect_later(code)
	print("[AFTERLANE-SRV] REJECTED peer code=%d msg='%s'" % [code, msg])

func _send_control(peer: ENetPacketPeer, msg_type: int, payload: Dictionary) -> void:
	var pkt: PackedByteArray = NetworkProtocol.make_control_packet(msg_type, payload)
	peer.send(NetworkProtocol.CHANNEL_CONTROL, pkt, ENetPacketPeer.FLAG_RELIABLE)

func _exit_tree() -> void:
	if _enet != null:
		for p in session.get_peer_list():
			p.peer_disconnect_now(0)
		_enet.destroy()
		_enet = null
	_running = false
	print("[AFTERLANE-SRV] Server shut down.")
