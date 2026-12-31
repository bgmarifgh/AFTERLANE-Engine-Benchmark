class_name NetworkConfig
extends RefCounted

## AFTERLANE Phase 5 — Configurable Multiplayer Transport & Validation Settings
## Persists user-edited LAN server settings locally (NO hardcoded external VPS IPs).

const SAVE_PATH: String = "user://afterlane_network_config.json"

var server_address: String = "127.0.0.1"
var server_port: int = 24565
var player_name: String = "Driver"
var max_clients: int = 4

# Replication & interpolation tuning (initial target for 30 Hz physics tick / Android LAN)
var snapshot_send_hz: float = 15.0          # 2 physics ticks per snapshot
var interp_delay_ms: float = 110.0          # Target 100-120 ms buffer
var max_extrapolation_ms: float = 120.0
var heartbeat_interval_sec: float = 1.0
var connect_timeout_sec: float = 8.0
var client_timeout_sec: float = 6.0
var reconnect_max_attempts: int = 3
var reconnect_delay_sec: float = 2.5

# Server-side authority & anti-cheat validation bounds (matched to 2048x2048 world)
const WORLD_MIN_X: float = 0.0
const WORLD_MAX_X: float = 2048.0
const WORLD_MIN_Z: float = 0.0
const WORLD_MAX_Z: float = 2048.0
const WORLD_MIN_Y: float = -8.0
const WORLD_MAX_Y: float = 85.0
const MAX_SPEED_MS: float = 38.0            # Headroom above Charger 24.5 m/s asphalt max
const MAX_RATE_HZ: float = 28.0             # Max accepted client state packets/sec
const MAX_TELEPORT_DIST_M: float = 28.0     # Max single-update jump without server reset
const SNAPSHOT_BUFFER_CAP: int = 16

func get_world_version() -> String:
	return NetworkProtocol.WORLD_VERSION

func get_protocol_version() -> int:
	return NetworkProtocol.PROTOCOL_VERSION

func get_send_interval_sec() -> float:
	return 1.0 / clampf(snapshot_send_hz, 5.0, 25.0)

static func is_valid_host(addr: String) -> bool:
	var s: String = addr.strip_edges()
	if s.is_empty() or s.length() > 128:
		return false
	for i in range(s.length()):
		var c: int = s[i].unicode_at(0)
		var ok: bool = (
			(c >= 48 and c <= 57) or
			(c >= 65 and c <= 90) or
			(c >= 97 and c <= 122) or
			c == 46 or c == 45 or c == 58 # '.', '-', ':' (IPv4, hostname, IPv6)
		)
		if not ok:
			return false
	return true

func apply_user_endpoint(addr: String, port_val: int, name_val: String) -> bool:
	var clean_addr: String = addr.strip_edges()
	if not is_valid_host(clean_addr):
		return false
	if port_val < 1024 or port_val > 65535:
		return false
	server_address = clean_addr
	server_port = port_val
	player_name = NetworkProtocol.sanitize_player_name(name_val)
	save()
	return true

func save() -> bool:
	var payload: Dictionary = {
		"v": 1,
		"server_address": server_address,
		"server_port": server_port,
		"player_name": player_name,
		"interp_delay_ms": interp_delay_ms
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return true

func load_config() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var txt: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return false
	var d: Dictionary = parsed as Dictionary
	var addr: String = str(d.get("server_address", server_address))
	if is_valid_host(addr):
		server_address = addr
	server_port = clampi(int(d.get("server_port", server_port)), 1024, 65535)
	player_name = NetworkProtocol.sanitize_player_name(str(d.get("player_name", player_name)))
	interp_delay_ms = clampf(float(d.get("interp_delay_ms", interp_delay_ms)), 60.0, 240.0)
	return true
