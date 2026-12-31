class_name VehicleInputState
extends RefCounted

## AFTERLANE Phase 0 — Shared Vehicle Input Contract
## Reusable input payload for local controls, future remote replication, and future replays.
## Contains NO physics, networking, or ghost playback implementation.

var steer: float = 0.0                # [-1.0 right, +1.0 left] matching DrivableCar convention
var throttle: float = 0.0             # [0.0, 1.0]
var brake: float = 0.0                # [0.0, 1.0]
var reverse: float = 0.0              # [0.0, 1.0]
var handbrake: float = 0.0            # [0.0, 1.0]

# Gear inputs
var gear_shift: int = 0               # -1 downshift, 0 none, +1 upshift
var gear_target: int = -1             # -1 auto/unchanged, 0 neutral, 1..N manual gear

# Camera inputs
var camera_toggle_pressed: bool = false
var camera_zoom_delta: float = 0.0
var camera_look_delta: Vector2 = Vector2.ZERO

# Lighting & indicator inputs
var headlights_toggle_pressed: bool = false
var indicator_input: int = 0          # -1 left, 0 none/unchanged, +1 right
var hood_toggle_pressed: bool = false
var horn_pressed: bool = false
var reset_pressed: bool = false

func reset() -> void:
	steer = 0.0
	throttle = 0.0
	brake = 0.0
	reverse = 0.0
	handbrake = 0.0
	gear_shift = 0
	gear_target = -1
	camera_toggle_pressed = false
	camera_zoom_delta = 0.0
	camera_look_delta = Vector2.ZERO
	headlights_toggle_pressed = false
	indicator_input = 0
	hood_toggle_pressed = false
	horn_pressed = false
	reset_pressed = false

func clone() -> VehicleInputState:
	var copy := VehicleInputState.new()
	copy.steer = steer
	copy.throttle = throttle
	copy.brake = brake
	copy.reverse = reverse
	copy.handbrake = handbrake
	copy.gear_shift = gear_shift
	copy.gear_target = gear_target
	copy.camera_toggle_pressed = camera_toggle_pressed
	copy.camera_zoom_delta = camera_zoom_delta
	copy.camera_look_delta = camera_look_delta
	copy.headlights_toggle_pressed = headlights_toggle_pressed
	copy.indicator_input = indicator_input
	copy.hood_toggle_pressed = hood_toggle_pressed
	copy.horn_pressed = horn_pressed
	copy.reset_pressed = reset_pressed
	return copy

func to_dict() -> Dictionary:
	return {
		"steer": steer,
		"throttle": throttle,
		"brake": brake,
		"reverse": reverse,
		"handbrake": handbrake,
		"gear_shift": gear_shift,
		"gear_target": gear_target,
		"camera_toggle_pressed": camera_toggle_pressed,
		"camera_zoom_delta": camera_zoom_delta,
		"camera_look_delta_x": camera_look_delta.x,
		"camera_look_delta_y": camera_look_delta.y,
		"headlights_toggle_pressed": headlights_toggle_pressed,
		"indicator_input": indicator_input,
		"hood_toggle_pressed": hood_toggle_pressed,
		"horn_pressed": horn_pressed,
		"reset_pressed": reset_pressed
	}

static func from_dict(d: Dictionary) -> VehicleInputState:
	var st := VehicleInputState.new()
	st.steer = float(d.get("steer", 0.0))
	st.throttle = float(d.get("throttle", 0.0))
	st.brake = float(d.get("brake", 0.0))
	st.reverse = float(d.get("reverse", 0.0))
	st.handbrake = float(d.get("handbrake", 0.0))
	st.gear_shift = int(d.get("gear_shift", 0))
	st.gear_target = int(d.get("gear_target", -1))
	st.camera_toggle_pressed = bool(d.get("camera_toggle_pressed", false))
	st.camera_zoom_delta = float(d.get("camera_zoom_delta", 0.0))
	st.camera_look_delta = Vector2(float(d.get("camera_look_delta_x", 0.0)), float(d.get("camera_look_delta_y", 0.0)))
	st.headlights_toggle_pressed = bool(d.get("headlights_toggle_pressed", false))
	st.indicator_input = int(d.get("indicator_input", 0))
	st.hood_toggle_pressed = bool(d.get("hood_toggle_pressed", false))
	st.horn_pressed = bool(d.get("horn_pressed", false))
	st.reset_pressed = bool(d.get("reset_pressed", false))
	return st
