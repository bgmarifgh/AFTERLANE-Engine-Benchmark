class_name NetworkVehicleState
extends RefCounted

## AFTERLANE Phase 5 — Compact Binary Replicated Vehicle State
## Encodes/decodes full presentation state into a fixed 57-byte binary record
## (no per-snapshot JSON allocations on Android/server).
## Header: 1 byte msg_type + binary body.

const RECORD_SIZE: int = 56
const CLIENT_PACKET_SIZE: int = 1 + RECORD_SIZE # 57 bytes total

const FLAG_BRAKING: int = 1
const FLAG_REVERSING: int = 2
const FLAG_HANDBRAKE: int = 4
const FLAG_HEADLIGHTS: int = 8
const FLAG_IND_LEFT: int = 16
const FLAG_IND_RIGHT: int = 32
const FLAG_IND_BLINK: int = 64
const FLAG_HOOD_OPEN: int = 128

const SURFACE_NAMES: Array[String] = ["asphalt", "gravel", "grass"]

var player_id: int = 0
var seq: int = 0
var time_ms: int = 0

var position: Vector3 = Vector3.ZERO
var rotation_euler: Vector3 = Vector3.ZERO # (pitch, yaw, roll) rad
var velocity: Vector3 = Vector3.ZERO       # m/s

var steer_angle_rad: float = 0.0
var wheel_rotation_rad: float = 0.0
var wheel_susp_avg: float = 0.0
var rpm_ratio: float = 0.18
var gear_idx: int = 0      # -1=R, 0=N, 1..6
var flags: int = 0
var surface_id: int = 0    # 0=asphalt, 1=gravel, 2=grass

static func from_visual_state(pid: int, sequence: int, t_ms: int, vs: VehicleVisualState) -> NetworkVehicleState:
	var ns := NetworkVehicleState.new()
	ns.player_id = pid
	ns.seq = sequence
	ns.time_ms = t_ms
	if vs == null:
		return ns
	ns.position = vs.position
	ns.rotation_euler = vs.rotation_euler
	ns.velocity = vs.velocity
	ns.steer_angle_rad = vs.steer_angle_rad
	ns.wheel_rotation_rad = vs.wheel_rotation_rad
	var s_sum: float = 0.0
	for i in range(vs.wheel_susp_offsets.size()):
		s_sum += vs.wheel_susp_offsets[i]
	ns.wheel_susp_avg = s_sum * 0.25 if vs.wheel_susp_offsets.size() == 4 else 0.0
	ns.rpm_ratio = clampf(vs.rpm_ratio, 0.0, 1.0)
	ns.gear_idx = _gear_label_to_idx(vs.gear_label)
	var fl: int = 0
	if vs.is_braking: fl |= FLAG_BRAKING
	if vs.is_reversing: fl |= FLAG_REVERSING
	if vs.handbrake_active: fl |= FLAG_HANDBRAKE
	if vs.headlights_on: fl |= FLAG_HEADLIGHTS
	if vs.indicator_mode < 0: fl |= FLAG_IND_LEFT
	elif vs.indicator_mode > 0: fl |= FLAG_IND_RIGHT
	if vs.indicator_blink_on: fl |= FLAG_IND_BLINK
	if vs.hood_open: fl |= FLAG_HOOD_OPEN
	ns.flags = fl
	ns.surface_id = _surface_to_id(vs.surface_type)
	return ns

func clone() -> NetworkVehicleState:
	var c := NetworkVehicleState.new()
	c.player_id = player_id
	c.seq = seq
	c.time_ms = time_ms
	c.position = position
	c.rotation_euler = rotation_euler
	c.velocity = velocity
	c.steer_angle_rad = steer_angle_rad
	c.wheel_rotation_rad = wheel_rotation_rad
	c.wheel_susp_avg = wheel_susp_avg
	c.rpm_ratio = rpm_ratio
	c.gear_idx = gear_idx
	c.flags = flags
	c.surface_id = surface_id
	return c

func is_braking() -> bool: return (flags & FLAG_BRAKING) != 0
func is_reversing() -> bool: return (flags & FLAG_REVERSING) != 0
func is_handbrake() -> bool: return (flags & FLAG_HANDBRAKE) != 0
func is_headlights_on() -> bool: return (flags & FLAG_HEADLIGHTS) != 0
func is_ind_left() -> bool: return (flags & FLAG_IND_LEFT) != 0
func is_ind_right() -> bool: return (flags & FLAG_IND_RIGHT) != 0
func is_ind_blink_on() -> bool: return (flags & FLAG_IND_BLINK) != 0
func is_hood_open() -> bool: return (flags & FLAG_HOOD_OPEN) != 0

func get_gear_label() -> String:
	if gear_idx < 0: return "R"
	if gear_idx == 0: return "N"
	return str(gear_idx)

func get_surface_name() -> String:
	return SURFACE_NAMES[clampi(surface_id, 0, SURFACE_NAMES.size() - 1)]

func is_finite_and_in_bounds() -> bool:
	if not is_finite(position.x) or not is_finite(position.y) or not is_finite(position.z):
		return false
	if not is_finite(rotation_euler.x) or not is_finite(rotation_euler.y) or not is_finite(rotation_euler.z):
		return false
	if not is_finite(velocity.x) or not is_finite(velocity.y) or not is_finite(velocity.z):
		return false
	if not is_finite(steer_angle_rad) or not is_finite(wheel_rotation_rad) or not is_finite(rpm_ratio):
		return false
	if position.x < NetworkConfig.WORLD_MIN_X or position.x > NetworkConfig.WORLD_MAX_X:
		return false
	if position.z < NetworkConfig.WORLD_MIN_Z or position.z > NetworkConfig.WORLD_MAX_Z:
		return false
	if position.y < NetworkConfig.WORLD_MIN_Y or position.y > NetworkConfig.WORLD_MAX_Y:
		return false
	if velocity.length() > NetworkConfig.MAX_SPEED_MS:
		return false
	if absf(steer_angle_rad) > 1.35:
		return false
	if rpm_ratio < -0.05 or rpm_ratio > 1.15:
		return false
	return true

func encode_record_into(spb: StreamPeerBuffer) -> void:
	# Total = 56 bytes fixed binary layout
	spb.put_u16(clampi(player_id, 0, 65535))          # 2
	spb.put_u32(seq & 0xFFFFFFFF)                     # 4 -> 6
	spb.put_u32(time_ms & 0xFFFFFFFF)                 # 4 -> 10
	spb.put_float(position.x)                         # 4 -> 14
	spb.put_float(position.y)                         # 4 -> 18
	spb.put_float(position.z)                         # 4 -> 22
	spb.put_float(rotation_euler.x)                   # 4 -> 26
	spb.put_float(rotation_euler.y)                   # 4 -> 30
	spb.put_float(rotation_euler.z)                   # 4 -> 34
	spb.put_float(velocity.x)                         # 4 -> 38
	spb.put_float(velocity.z)                         # 4 -> 42
	spb.put_16(clampi(int(roundf(steer_angle_rad * 1000.0)), -32767, 32767)) # 2 -> 44
	spb.put_float(wheel_rotation_rad)                 # 4 -> 48
	spb.put_16(clampi(int(roundf(wheel_susp_avg * 1000.0)), -32767, 32767))  # 2 -> 50
	spb.put_u8(clampi(int(roundf(clampf(rpm_ratio, 0.0, 1.0) * 255.0)), 0, 255)) # 1 -> 51
	spb.put_8(clampi(gear_idx, -1, 12))               # 1 -> 52
	spb.put_u8(flags & 0xFF)                          # 1 -> 53
	spb.put_u8(surface_id & 0xFF)                     # 1 -> 54
	spb.put_u16(0)                                    # 2 reserved padding -> 56

static func decode_record_from(spb: StreamPeerBuffer) -> NetworkVehicleState:
	if spb.get_available_bytes() < RECORD_SIZE:
		return null
	var ns := NetworkVehicleState.new()
	ns.player_id = spb.get_u16()
	ns.seq = spb.get_u32()
	ns.time_ms = spb.get_u32()
	var px: float = spb.get_float()
	var py: float = spb.get_float()
	var pz: float = spb.get_float()
	ns.position = Vector3(px, py, pz)
	var rx: float = spb.get_float()
	var ry: float = spb.get_float()
	var rz: float = spb.get_float()
	ns.rotation_euler = Vector3(rx, ry, rz)
	var vx: float = spb.get_float()
	var vz: float = spb.get_float()
	ns.velocity = Vector3(vx, 0.0, vz)
	ns.steer_angle_rad = float(spb.get_16()) * 0.001
	ns.wheel_rotation_rad = spb.get_float()
	ns.wheel_susp_avg = float(spb.get_16()) * 0.001
	ns.rpm_ratio = float(spb.get_u8()) / 255.0
	ns.gear_idx = spb.get_8()
	ns.flags = spb.get_u8()
	ns.surface_id = spb.get_u8()
	spb.get_u16() # reserved
	return ns

func encode_client_packet() -> PackedByteArray:
	var spb := StreamPeerBuffer.new()
	spb.put_u8(NetworkProtocol.MSG_CLIENT_STATE)
	encode_record_into(spb)
	return spb.data_array

static func decode_client_packet(pkt: PackedByteArray) -> NetworkVehicleState:
	if pkt.size() != CLIENT_PACKET_SIZE or pkt[0] != NetworkProtocol.MSG_CLIENT_STATE:
		return null
	var spb := StreamPeerBuffer.new()
	spb.data_array = pkt
	spb.seek(1)
	return decode_record_from(spb)

static func _gear_label_to_idx(lbl: String) -> int:
	if lbl == "R": return -1
	if lbl == "N": return 0
	if lbl.is_valid_int(): return lbl.to_int()
	return 1

static func _surface_to_id(s: String) -> int:
	match s.to_lower():
		"gravel": return 1
		"grass": return 2
		_: return 0
