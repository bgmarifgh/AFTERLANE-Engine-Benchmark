class_name VehicleVisualState
extends RefCounted

## AFTERLANE Phase 0 — Shared Vehicle Visual State Contract
## Snapshot contract consumed by VehiclePresentation, HUD telemetry, future remote
## vehicle interpolation, and future keyframe ghost replay.
## Contains NO networking, physics, or ghost playback implementation.

var position: Vector3 = Vector3.ZERO
var rotation_euler: Vector3 = Vector3.ZERO # radians (pitch, yaw, roll)
var velocity: Vector3 = Vector3.ZERO

var steer_angle_rad: float = 0.0
var wheel_rotation_rad: float = 0.0
var wheel_susp_offsets: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0]) # FL, FR, RL, RR

var rpm_ratio: float = 0.18               # Normalized [0.0, 1.0]
var gear_label: String = "N"              # "R", "N", "1", "2", ...

var is_braking: bool = false
var is_reversing: bool = false
var handbrake_active: bool = false
var headlights_on: bool = false
var indicator_mode: int = 0               # -1 left, 0 off, +1 right
var indicator_blink_on: bool = false
var hood_open: bool = false
var surface_type: String = "asphalt"
var timestamp_ms: int = 0

func reset() -> void:
	position = Vector3.ZERO
	rotation_euler = Vector3.ZERO
	velocity = Vector3.ZERO
	steer_angle_rad = 0.0
	wheel_rotation_rad = 0.0
	wheel_susp_offsets = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	rpm_ratio = 0.18
	gear_label = "N"
	is_braking = false
	is_reversing = false
	handbrake_active = false
	headlights_on = false
	indicator_mode = 0
	indicator_blink_on = false
	hood_open = false
	surface_type = "asphalt"
	timestamp_ms = 0

func clone() -> VehicleVisualState:
	var copy := VehicleVisualState.new()
	copy.position = position
	copy.rotation_euler = rotation_euler
	copy.velocity = velocity
	copy.steer_angle_rad = steer_angle_rad
	copy.wheel_rotation_rad = wheel_rotation_rad
	copy.wheel_susp_offsets = wheel_susp_offsets.duplicate()
	copy.rpm_ratio = rpm_ratio
	copy.gear_label = gear_label
	copy.is_braking = is_braking
	copy.is_reversing = is_reversing
	copy.handbrake_active = handbrake_active
	copy.headlights_on = headlights_on
	copy.indicator_mode = indicator_mode
	copy.indicator_blink_on = indicator_blink_on
	copy.hood_open = hood_open
	copy.surface_type = surface_type
	copy.timestamp_ms = timestamp_ms
	return copy

func to_dict() -> Dictionary:
	return {
		"pos": [position.x, position.y, position.z],
		"rot": [rotation_euler.x, rotation_euler.y, rotation_euler.z],
		"vel": [velocity.x, velocity.y, velocity.z],
		"steer_angle_rad": steer_angle_rad,
		"wheel_rotation_rad": wheel_rotation_rad,
		"wheel_susp_offsets": Array(wheel_susp_offsets),
		"rpm_ratio": rpm_ratio,
		"gear_label": gear_label,
		"is_braking": is_braking,
		"is_reversing": is_reversing,
		"handbrake_active": handbrake_active,
		"headlights_on": headlights_on,
		"indicator_mode": indicator_mode,
		"indicator_blink_on": indicator_blink_on,
		"hood_open": hood_open,
		"surface_type": surface_type,
		"timestamp_ms": timestamp_ms
	}

static func from_dict(d: Dictionary) -> VehicleVisualState:
	var st := VehicleVisualState.new()
	var p: Array = d.get("pos", [0.0, 0.0, 0.0])
	if p.size() == 3:
		st.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
	var r: Array = d.get("rot", [0.0, 0.0, 0.0])
	if r.size() == 3:
		st.rotation_euler = Vector3(float(r[0]), float(r[1]), float(r[2]))
	var v: Array = d.get("vel", [0.0, 0.0, 0.0])
	if v.size() == 3:
		st.velocity = Vector3(float(v[0]), float(v[1]), float(v[2]))
	st.steer_angle_rad = float(d.get("steer_angle_rad", 0.0))
	st.wheel_rotation_rad = float(d.get("wheel_rotation_rad", 0.0))
	var w: Array = d.get("wheel_susp_offsets", [0.0, 0.0, 0.0, 0.0])
	if w.size() == 4:
		st.wheel_susp_offsets = PackedFloat32Array([float(w[0]), float(w[1]), float(w[2]), float(w[3])])
	st.rpm_ratio = float(d.get("rpm_ratio", 0.18))
	st.gear_label = str(d.get("gear_label", "N"))
	st.is_braking = bool(d.get("is_braking", false))
	st.is_reversing = bool(d.get("is_reversing", false))
	st.handbrake_active = bool(d.get("handbrake_active", false))
	st.headlights_on = bool(d.get("headlights_on", false))
	st.indicator_mode = int(d.get("indicator_mode", 0))
	st.indicator_blink_on = bool(d.get("indicator_blink_on", false))
	st.hood_open = bool(d.get("hood_open", false))
	st.surface_type = str(d.get("surface_type", "asphalt"))
	st.timestamp_ms = int(d.get("timestamp_ms", 0))
	return st
