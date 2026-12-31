class_name NetworkSession
extends RefCounted

## AFTERLANE Phase 5 — Server-Authoritative Player Roster & Session State
## Stores strictly real connected peers with server-assigned player IDs.
## Zero fake players or pre-populated dummy roster entries.

var session_id: String = ""
var world_version: String = NetworkProtocol.WORLD_VERSION
var server_started_msec: int = 0

var _next_player_id: int = 1
var _players_by_id: Dictionary = {}   # int player_id -> Dictionary
var _peer_to_player: Dictionary = {}  # ENetPacketPeer -> int player_id

func reset(new_session_id: String = "") -> void:
	session_id = new_session_id
	server_started_msec = Time.get_ticks_msec()
	_next_player_id = 1
	_players_by_id.clear()
	_peer_to_player.clear()

func allocate_player_id() -> int:
	var pid: int = _next_player_id
	_next_player_id += 1
	if _next_player_id > 65000:
		_next_player_id = 1
	while _players_by_id.has(pid):
		pid += 1
	return pid

func add_server_player(peer: ENetPacketPeer, display_name: String, vehicle_id: String, now_ms: int) -> Dictionary:
	# Prevent duplicate player instances if a peer somehow retries handshake
	if _peer_to_player.has(peer):
		return _players_by_id.get(_peer_to_player[peer], {}) as Dictionary
	var pid: int = allocate_player_id()
	var color_idx: int = (pid - 1) % 6
	var entry: Dictionary = {
		"id": pid,
		"name": NetworkProtocol.sanitize_player_name(display_name),
		"vehicle_id": NetworkProtocol.sanitize_vehicle_id(vehicle_id),
		"color_idx": color_idx,
		"join_ms": now_ms,
		"last_seen_ms": now_ms,
		"last_state_ms": 0,
		"last_seq": -1,
		"rejected_count": 0,
		"ping_ms": -1,
		"state": null,
		"peer": peer
	}
	_players_by_id[pid] = entry
	_peer_to_player[peer] = pid
	return entry

func add_client_player(pid: int, display_name: String, vehicle_id: String, color_idx: int, is_local: bool) -> void:
	_players_by_id[pid] = {
		"id": pid,
		"name": NetworkProtocol.sanitize_player_name(display_name),
		"vehicle_id": NetworkProtocol.sanitize_vehicle_id(vehicle_id),
		"color_idx": color_idx,
		"is_local": is_local,
		"ping_ms": -1,
		"last_seen_ms": Time.get_ticks_msec()
	}

func remove_by_peer(peer: ENetPacketPeer) -> Dictionary:
	if not _peer_to_player.has(peer):
		return {}
	var pid: int = int(_peer_to_player[peer])
	_peer_to_player.erase(peer)
	var removed: Dictionary = _players_by_id.get(pid, {}) as Dictionary
	_players_by_id.erase(pid)
	return removed

func remove_by_id(pid: int) -> Dictionary:
	if not _players_by_id.has(pid):
		return {}
	var removed: Dictionary = _players_by_id[pid] as Dictionary
	if removed.has("peer"):
		_peer_to_player.erase(removed["peer"])
	_players_by_id.erase(pid)
	return removed

func get_by_peer(peer: ENetPacketPeer) -> Dictionary:
	if not _peer_to_player.has(peer):
		return {}
	var pid: int = int(_peer_to_player[peer])
	return _players_by_id.get(pid, {}) as Dictionary

func get_by_id(pid: int) -> Dictionary:
	return _players_by_id.get(pid, {}) as Dictionary

func has_player(pid: int) -> bool:
	return _players_by_id.has(pid)

func get_player_count() -> int:
	return _players_by_id.size()

func get_all_players_raw() -> Array:
	return _players_by_id.values()

func get_public_roster() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry_v in _players_by_id.values():
		var e: Dictionary = entry_v as Dictionary
		out.append({
			"id": int(e.get("id", 0)),
			"name": str(e.get("name", "Driver")),
			"vehicle_id": str(e.get("vehicle_id", "charger_rt_classic")),
			"color_idx": int(e.get("color_idx", 0)),
			"ping_ms": int(e.get("ping_ms", -1)),
			"is_local": bool(e.get("is_local", false))
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["id"]) < int(b["id"])
	)
	return out

func get_peer_list() -> Array[ENetPacketPeer]:
	var peers: Array[ENetPacketPeer] = []
	for p in _peer_to_player.keys():
		if p is ENetPacketPeer:
			peers.append(p as ENetPacketPeer)
	return peers
