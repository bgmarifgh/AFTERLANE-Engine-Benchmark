class_name NetworkProtocol
extends RefCounted

## AFTERLANE Phase 5 — Shared ENet Binary Protocol Constants & Safe Helpers
## Single source of truth used by both headless DedicatedServer and Android clients.

const PROTOCOL_VERSION: int = 1
const WORLD_VERSION: String = "afterlane-world-v3.2048"

const CHANNEL_CONTROL: int = 0   # Reliable ordered: handshake, roster, heartbeat, errors
const CHANNEL_STATE: int = 1     # Unreliable sequenced: compact vehicle snapshots

const MAX_PACKET_BYTES: int = 256
const MAX_WORLD_SNAPSHOT_BYTES: int = 1400 # Safe under standard Ethernet/Wi-Fi MTU
const MAX_NAME_LEN: int = 20
const MAX_VEHICLE_ID_LEN: int = 32

# Control message IDs (Channel 0)
const MSG_HELLO: int = 1
const MSG_WELCOME: int = 2
const MSG_REJECT: int = 3
const MSG_PLAYER_JOINED: int = 4
const MSG_PLAYER_LEFT: int = 5
const MSG_PING: int = 6
const MSG_PONG: int = 7
const MSG_CLIENT_RACE_CLAIM: int = 10 # Guarded: server rejects untrusted client claims

# State message IDs (Channel 1)
const MSG_CLIENT_STATE: int = 8
const MSG_WORLD_SNAPSHOT: int = 9

# Reject / disconnect codes
const REJECT_NONE: int = 0
const REJECT_BAD_PACKET: int = 1
const REJECT_PROTOCOL_MISMATCH: int = 2
const REJECT_WORLD_MISMATCH: int = 3
const REJECT_SERVER_FULL: int = 4
const REJECT_UNTRUSTED_RESULT: int = 5
const REJECT_TIMEOUT: int = 6

static func sanitize_player_name(raw: String) -> String:
	var s: String = raw.strip_edges()
	var out: String = ""
	for i in range(mini(s.length(), MAX_NAME_LEN)):
		var code: int = s[i].unicode_at(0)
		var ok: bool = (
			(code >= 48 and code <= 57) or
			(code >= 65 and code <= 90) or
			(code >= 97 and code <= 122) or
			code == 95 or code == 45 or code == 32
		)
		if ok:
			out += s[i]
	out = out.strip_edges()
	if out.is_empty():
		return "Driver"
	return out

static func sanitize_vehicle_id(raw: String) -> String:
	var s: String = raw.strip_edges().to_lower()
	var out: String = ""
	for i in range(mini(s.length(), MAX_VEHICLE_ID_LEN)):
		var code: int = s[i].unicode_at(0)
		var ok: bool = (
			(code >= 48 and code <= 57) or
			(code >= 97 and code <= 122) or
			code == 95 or code == 45
		)
		if ok:
			out += s[i]
	if out.is_empty():
		return "charger_rt_classic"
	return out

static func make_control_packet(msg_type: int, payload: Dictionary) -> PackedByteArray:
	var d: Dictionary = payload.duplicate()
	d["t"] = msg_type
	var txt: String = JSON.stringify(d)
	var body: PackedByteArray = txt.to_utf8_buffer()
	var pkt := PackedByteArray()
	pkt.resize(1 + body.size())
	pkt[0] = msg_type & 0xFF
	for i in range(body.size()):
		pkt[1 + i] = body[i]
	return pkt

static func parse_control_packet(pkt: PackedByteArray, max_bytes: int = 1200) -> Dictionary:
	if pkt.size() < 2 or pkt.size() > max_bytes:
		return {}
	var msg_type: int = pkt[0]
	var body: PackedByteArray = pkt.slice(1)
	var txt: String = body.get_string_from_utf8()
	if txt.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return {}
	var d: Dictionary = parsed as Dictionary
	if int(d.get("t", -1)) != msg_type:
		return {}
	return d
