class_name NetworkVehicleReplica
extends Node3D

## AFTERLANE Phase 5 — Visual-Only Interpolated Remote Player Vehicle
## Zero local touch input, zero DrivableCar physics, zero StaticBody3D collision.
## Renders a lightweight Adreno-612-friendly muscle fastback coupe with spinning/
## steerable wheels, lights, turn indicators, and server-assigned player nameplate.

const MAX_BUFFERED_SNAPSHOTS: int = 16
const TELEPORT_SNAP_DIST_M: float = 25.0

const PAINT_PALETTE: Array[Color] = [
	Color(0.14, 0.44, 0.86), # Cobalt Blue
	Color(0.84, 0.22, 0.16), # Signal Red
	Color(0.14, 0.66, 0.36), # British Green
	Color(0.92, 0.62, 0.12), # Sunburst Amber
	Color(0.56, 0.28, 0.78), # Deep Violet
	Color(0.86, 0.88, 0.90)  # Pearl Silver
]

var player_id: int = 0
var display_name: String = "Driver"
var vehicle_id: String = "charger_rt_classic"
var interp_delay_ms: float = 110.0
var max_extrapolation_ms: float = 120.0

var _snapshots: Array[NetworkVehicleState] = []
var _last_rendered_pos: Vector3 = Vector3.ZERO
var _last_server_time_ms: int = 0
var _last_rx_local_ms: int = 0
var _has_rendered: bool = false
var _actual_interp_delay_ms: float = 110.0

var _wheels: Array[Node3D] = [] # FL, FR, RL, RR
var _headlight_mat: StandardMaterial3D
var _taillight_mat: StandardMaterial3D
var _ind_left_mat: StandardMaterial3D
var _ind_right_mat: StandardMaterial3D
var _name_label: Label3D
var _body_color: Color = Color(0.14, 0.44, 0.86)

func setup_identity(pid: int, p_name: String, v_id: String, color_idx: int) -> void:
	player_id = pid
	display_name = NetworkProtocol.sanitize_player_name(p_name)
	vehicle_id = NetworkProtocol.sanitize_vehicle_id(v_id)
	_body_color = PAINT_PALETTE[posmod(color_idx, PAINT_PALETTE.size())]
	name = "RemotePlayer_%d" % pid
	if _name_label != null:
		_name_label.text = "%s [#%d]" % [display_name, player_id]

func _ready() -> void:
	_build_replica_mesh()
	if _name_label != null:
		_name_label.text = "%s [#%d]" % [display_name, player_id]

func _build_replica_mesh() -> void:
	# Compact low-draw-call sculpted coupe silhouette (zero shadows, zero colliders)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = _body_color
	body_mat.metallic = 0.55
	body_mat.roughness = 0.30

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.08, 0.14, 0.20, 0.88)
	glass_mat.roughness = 0.12
	glass_mat.metallic = 0.3

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.14, 0.15, 0.17)
	trim_mat.roughness = 0.65

	_headlight_mat = StandardMaterial3D.new()
	_headlight_mat.albedo_color = Color(0.85, 0.90, 0.95)
	_headlight_mat.emission_enabled = true
	_headlight_mat.emission = Color(1.0, 0.96, 0.82)
	_headlight_mat.emission_energy_multiplier = 0.0

	_taillight_mat = StandardMaterial3D.new()
	_taillight_mat.albedo_color = Color(0.55, 0.06, 0.06)
	_taillight_mat.emission_enabled = true
	_taillight_mat.emission = Color(1.0, 0.12, 0.08)
	_taillight_mat.emission_energy_multiplier = 0.35

	_ind_left_mat = StandardMaterial3D.new()
	_ind_left_mat.albedo_color = Color(0.65, 0.42, 0.05)
	_ind_left_mat.emission_enabled = true
	_ind_left_mat.emission = Color(1.0, 0.62, 0.08)
	_ind_left_mat.emission_energy_multiplier = 0.0

	_ind_right_mat = StandardMaterial3D.new()
	_ind_right_mat.albedo_color = Color(0.65, 0.42, 0.05)
	_ind_right_mat.emission_enabled = true
	_ind_right_mat.emission = Color(1.0, 0.62, 0.08)
	_ind_right_mat.emission_energy_multiplier = 0.0

	_add_box("Chassis", Vector3(1.92, 0.56, 4.78), Vector3(0.0, 0.60, 0.0), body_mat)
	_add_box("Hood", Vector3(1.76, 0.12, 1.48), Vector3(0.0, 0.90, -1.28), body_mat)
	_add_box("Cabin", Vector3(1.56, 0.46, 2.02), Vector3(0.0, 1.09, 0.18), glass_mat)
	_add_box("Roof", Vector3(1.50, 0.08, 1.38), Vector3(0.0, 1.34, 0.10), body_mat)
	_add_box("FrontBumper", Vector3(1.96, 0.18, 0.18), Vector3(0.0, 0.42, -2.42), trim_mat)
	_add_box("RearBumper", Vector3(1.96, 0.18, 0.18), Vector3(0.0, 0.42, 2.42), trim_mat)
	_add_box("Spoiler", Vector3(1.74, 0.10, 0.24), Vector3(0.0, 0.96, 2.18), trim_mat)

	# Lights & turn indicators
	_add_box("HeadlightL", Vector3(0.42, 0.14, 0.08), Vector3(-0.62, 0.68, -2.40), _headlight_mat)
	_add_box("HeadlightR", Vector3(0.42, 0.14, 0.08), Vector3(0.62, 0.68, -2.40), _headlight_mat)
	_add_box("TailLightBar", Vector3(1.48, 0.14, 0.08), Vector3(0.0, 0.68, 2.40), _taillight_mat)
	_add_box("IndL", Vector3(0.18, 0.12, 0.09), Vector3(-0.82, 0.68, 2.40), _ind_left_mat)
	_add_box("IndR", Vector3(0.18, 0.12, 0.09), Vector3(0.82, 0.68, 2.40), _ind_right_mat)

	# 4 lightweight wheel pivots (FL, FR, RL, RR)
	_wheels.clear()
	var w_offsets: Array[Vector3] = [
		Vector3(-0.88, 0.35, -1.44),
		Vector3(0.88, 0.35, -1.44),
		Vector3(-0.88, 0.35, 1.44),
		Vector3(0.88, 0.35, 1.44)
	]
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.10, 0.10, 0.12)
	tire_mat.roughness = 0.88
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.76, 0.78, 0.82)
	rim_mat.metallic = 0.85
	rim_mat.roughness = 0.25

	for i in range(4):
		var pivot := Node3D.new()
		pivot.position = w_offsets[i]
		add_child(pivot)
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.35
		cyl.bottom_radius = 0.35
		cyl.height = 0.26
		cyl.radial_segments = 12
		var tire := MeshInstance3D.new()
		tire.mesh = cyl
		tire.material_override = tire_mat
		tire.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		tire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(tire)
		var rim_m := CylinderMesh.new()
		rim_m.top_radius = 0.20
		rim_m.bottom_radius = 0.20
		rim_m.height = 0.28
		rim_m.radial_segments = 8
		var rim := MeshInstance3D.new()
		rim.mesh = rim_m
		rim.material_override = rim_mat
		rim.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(rim)
		_wheels.append(pivot)

	# Lightweight overhead player label (real server-assigned name/ID)
	_name_label = Label3D.new()
	_name_label.name = "PlayerNameplate"
	_name_label.position = Vector3(0.0, 2.05, 0.0)
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 28
	_name_label.pixel_size = 0.0085
	_name_label.modulate = Color(0.95, 0.98, 1.0)
	_name_label.outline_size = 6
	_name_label.outline_modulate = Color(0.03, 0.05, 0.08, 0.95)
	_name_label.text = "%s [#%d]" % [display_name, player_id]
	add_child(_name_label)

func _add_box(node_name: String, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func push_snapshot(state: NetworkVehicleState, rx_local_ms: int) -> void:
	if state == null:
		return
	# Reject stale or duplicate sequence numbers
	if not _snapshots.is_empty():
		var last: NetworkVehicleState = _snapshots[_snapshots.size() - 1]
		if state.seq <= last.seq:
			return
	_snapshots.append(state.clone())
	while _snapshots.size() > MAX_BUFFERED_SNAPSHOTS:
		_snapshots.pop_front()
	_last_server_time_ms = state.time_ms
	_last_rx_local_ms = rx_local_ms

func get_current_interp_delay_ms() -> float:
	return _actual_interp_delay_ms

func get_latest_position_xz() -> Vector2:
	return Vector2(_last_rendered_pos.x, _last_rendered_pos.z)

func get_latest_yaw() -> float:
	return rotation.y

func step_interpolation(now_local_ms: int, estimated_server_offset_ms: float) -> void:
	if _snapshots.is_empty():
		return
	var est_server_now_ms: float = float(now_local_ms) + estimated_server_offset_ms
	var target_time_ms: float = est_server_now_ms - interp_delay_ms

	var n: int = _snapshots.size()
	var s0: NetworkVehicleState = _snapshots[0]
	var s1: NetworkVehicleState = _snapshots[n - 1]

	var pos: Vector3
	var rot: Vector3
	var steer: float
	var wheel_spin: float
	var active_state: NetworkVehicleState = s1

	if n == 1 or target_time_ms >= float(s1.time_ms):
		# Short bounded extrapolation (prevents runaway rubber-banding during stalls)
		var over_ms: float = clampf(target_time_ms - float(s1.time_ms), 0.0, max_extrapolation_ms)
		pos = s1.position + s1.velocity * (over_ms * 0.001)
		rot = s1.rotation_euler
		steer = s1.steer_angle_rad
		wheel_spin = s1.wheel_rotation_rad
		_actual_interp_delay_ms = interp_delay_ms - over_ms
	elif target_time_ms <= float(s0.time_ms):
		pos = s0.position
		rot = s0.rotation_euler
		steer = s0.steer_angle_rad
		wheel_spin = s0.wheel_rotation_rad
		active_state = s0
		_actual_interp_delay_ms = float(s1.time_ms) - float(s0.time_ms)
	else:
		# Find bracketing pair
		var found_a: NetworkVehicleState = s0
		var found_b: NetworkVehicleState = s1
		for i in range(n - 1):
			if float(_snapshots[i].time_ms) <= target_time_ms and float(_snapshots[i + 1].time_ms) >= target_time_ms:
				found_a = _snapshots[i]
				found_b = _snapshots[i + 1]
				break
		var span: float = maxf(float(found_b.time_ms - found_a.time_ms), 1.0)
		var alpha: float = clampf((target_time_ms - float(found_a.time_ms)) / span, 0.0, 1.0)
		if found_a.position.distance_to(found_b.position) > TELEPORT_SNAP_DIST_M:
			pos = found_b.position
			rot = found_b.rotation_euler
		else:
			pos = found_a.position.lerp(found_b.position, alpha)
			rot = Vector3(
				lerp_angle(found_a.rotation_euler.x, found_b.rotation_euler.x, alpha),
				lerp_angle(found_a.rotation_euler.y, found_b.rotation_euler.y, alpha),
				lerp_angle(found_a.rotation_euler.z, found_b.rotation_euler.z, alpha)
			)
		steer = lerpf(found_a.steer_angle_rad, found_b.steer_angle_rad, alpha)
		wheel_spin = lerpf(found_a.wheel_rotation_rad, found_b.wheel_rotation_rad, alpha)
		active_state = found_b
		_actual_interp_delay_ms = est_server_now_ms - target_time_ms

	global_position = pos
	rotation = rot
	_last_rendered_pos = pos
	_has_rendered = true

	# Update front steer & wheel spin visuals
	for i in range(_wheels.size()):
		var w: Node3D = _wheels[i]
		w.rotation = Vector3(-wheel_spin, steer if i < 2 else 0.0, 0.0)

	# Update real light/indicator states from replicated flags
	if _headlight_mat != null:
		_headlight_mat.emission_energy_multiplier = 2.4 if active_state.is_headlights_on() else 0.0
	if _taillight_mat != null:
		_taillight_mat.emission_energy_multiplier = 2.8 if (active_state.is_braking() or active_state.is_handbrake()) else (0.7 if active_state.is_headlights_on() else 0.2)
	var blink_on: bool = active_state.is_ind_blink_on()
	if _ind_left_mat != null:
		_ind_left_mat.emission_energy_multiplier = 2.6 if (active_state.is_ind_left() and blink_on) else 0.0
	if _ind_right_mat != null:
		_ind_right_mat.emission_energy_multiplier = 2.6 if (active_state.is_ind_right() and blink_on) else 0.0
