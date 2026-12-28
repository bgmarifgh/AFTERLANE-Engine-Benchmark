class_name DrivableCar
extends Node3D

## AFTERLANE E3 — Custom Stable 4-Wheel Suspension Drivable Passenger Car
## Designed for 30 Hz physics stability on Redmi Note 7 Pro (Adreno 612, GL Compatibility).
## Avoids VehicleBody3D jitter/flipping by sampling analytical terrain/road heights directly
## at all 4 wheel contacts and resolving 6-circle collisions against WorldLayout walls & props.

const WHEEL_RADIUS: float = 0.33
const WHEEL_WIDTH: float = 0.24
const WHEELBASE_HALF: float = 1.34
const TRACK_HALF: float = 0.80
const INTERACT_RANGE: float = 3.8

const MAX_SPEED_ASPHALT: float = 19.2 # ~69 km/h
const MAX_SPEED_GRAVEL: float = 15.0  # ~54 km/h
const MAX_SPEED_GRASS: float = 12.2   # ~44 km/h
const MAX_REVERSE_SPEED: float = 6.2  # ~22 km/h
const ACCEL_RATE: float = 7.4
const BRAKE_RATE: float = 11.8
const REVERSE_ACCEL: float = 4.8

const STEER_LOW_RAD: float = 0.56  # ~32 deg at low speed
const STEER_HIGH_RAD: float = 0.19 # ~11 deg at high speed
const DRIVER_SEAT_LOCAL: Vector3 = Vector3(-0.39, 0.44, -0.05)

var layout: WorldLayout
var vehicle_yaw: float = 0.0
var velocity_xz: Vector2 = Vector2.ZERO
var signed_speed: float = 0.0
var steer_angle: float = 0.0
var wheel_spin: float = 0.0
var surface_type: String = "asphalt"
var headlights_on: bool = false
var is_occupied: bool = false
var _last_hit_cooldown: float = 0.0

var _chassis_pivot: Node3D
var _steering_wheel: Node3D
var _wheel_pivots: Array[Node3D] = [] # FL, FR, RL, RR
var _wheel_spin_nodes: Array[Node3D] = []
var _body_mat: StandardMaterial3D
var _trim_mat: StandardMaterial3D
var _tire_mat: StandardMaterial3D
var _glass_mat: StandardMaterial3D
var _headlight_l: SpotLight3D
var _headlight_r: SpotLight3D
var _headlight_lens_mat: StandardMaterial3D
var _taillight_mat: StandardMaterial3D
var _engine_audio: AudioStreamPlayer3D
var _tire_audio: AudioStreamPlayer3D
var _wetness: float = 0.0
var _rain_intensity: float = 0.0

var _chassis_pitch: float = 0.0
var _chassis_roll: float = 0.0
var _chassis_y: float = 0.0
var _susp_offsets: Array[float] = [0.0, 0.0, 0.0, 0.0]

var _mesh_count: int = 0

func _ready() -> void:
	if _chassis_pivot == null:
		_build_visual_car()
		_setup_audio()

func is_visual_ready() -> bool:
	return _chassis_pivot != null and _wheel_pivots.size() == 4 and _mesh_count > 0

func get_mesh_count() -> int:
	return _mesh_count

func setup(world_layout: WorldLayout, spawn_x: float, spawn_z: float, spawn_yaw: float) -> void:
	layout = world_layout
	if _chassis_pivot == null:
		_build_visual_car()
		_setup_audio()
	vehicle_yaw = spawn_yaw
	var gy: float = WorldLayout.sample_support_height(spawn_x, spawn_z) + (0.04 if WorldLayout.is_on_paved_road(spawn_x, spawn_z) else 0.0)
	position = Vector3(spawn_x, gy, spawn_z)
	rotation = Vector3(0.0, vehicle_yaw, 0.0)
	_chassis_y = gy
	_update_suspension(0.016, 0.0, 0.0, 0.0)

func _make_car_mat(col: Color, rough: float = 0.56, metal: float = 0.30) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = metal
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return mat

func _build_visual_car() -> void:
	_chassis_pivot = Node3D.new()
	_chassis_pivot.name = "ChassisPivot"
	add_child(_chassis_pivot)

	# Muted weathered slate-blue rural passenger hatchback/sedan
	var body_mat := _make_car_mat(Color(0.24, 0.32, 0.36), 0.62, 0.28)
	var trim_mat := _make_car_mat(Color(0.14, 0.14, 0.15), 0.88, 0.08)
	var rust_mat := _make_car_mat(Color(0.35, 0.22, 0.15), 0.90, 0.12)
	var int_mat := _make_car_mat(Color(0.18, 0.17, 0.16), 0.94, 0.0)
	var chrome_mat := _make_car_mat(Color(0.58, 0.60, 0.62), 0.36, 0.72)

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.20, 0.26, 0.28, 0.48)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.18
	glass_mat.metallic = 0.30
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_body_mat = body_mat
	_trim_mat = trim_mat
	_glass_mat = glass_mat

	_headlight_lens_mat = StandardMaterial3D.new()
	_headlight_lens_mat.albedo_color = Color(0.76, 0.74, 0.66)
	_headlight_lens_mat.emission_enabled = false
	_headlight_lens_mat.emission = Color(1.0, 0.90, 0.70)
	_headlight_lens_mat.emission_energy_multiplier = 2.4

	_taillight_mat = StandardMaterial3D.new()
	_taillight_mat.albedo_color = Color(0.52, 0.11, 0.10)
	_taillight_mat.emission_enabled = true
	_taillight_mat.emission = Color(0.95, 0.14, 0.10)
	_taillight_mat.emission_energy_multiplier = 0.35

	# Lower body shell (car forward is -Z)
	_add_box(_chassis_pivot, Vector3(0.0, 0.62, 0.0), Vector3(1.82, 0.50, 4.38), body_mat, true)
	# Subtle rust rocker sills along lower flanks
	_add_box(_chassis_pivot, Vector3(-0.90, 0.38, 0.0), Vector3(0.06, 0.14, 2.38), rust_mat, false)
	_add_box(_chassis_pivot, Vector3( 0.90, 0.38, 0.0), Vector3(0.06, 0.14, 2.38), rust_mat, false)
	# Front & rear weathered bumpers
	_add_box(_chassis_pivot, Vector3(0.0, 0.42, -2.20), Vector3(1.86, 0.22, 0.20), trim_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.44,  2.20), Vector3(1.86, 0.24, 0.22), trim_mat, false)
	# Hood slope & trunk deck
	_add_box(_chassis_pivot, Vector3(0.0, 0.88, -1.42), Vector3(1.72, 0.14, 1.38), body_mat, true).rotation.x = deg_to_rad(5.0)
	_add_box(_chassis_pivot, Vector3(0.0, 0.90,  1.66), Vector3(1.70, 0.14, 0.94), body_mat, false)
	# Front grille & license plate
	_add_box(_chassis_pivot, Vector3(0.0, 0.64, -2.20), Vector3(1.06, 0.22, 0.06), trim_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.40, -2.31), Vector3(0.46, 0.14, 0.03), _make_car_mat(Color(0.76, 0.75, 0.70), 0.75, 0.05), false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.44,  2.32), Vector3(0.46, 0.14, 0.03), _make_car_mat(Color(0.76, 0.75, 0.70), 0.75, 0.05), false)

	# Cabin roof & thin A/B/C pillars so interior & seated driver are clearly visible!
	_add_box(_chassis_pivot, Vector3(0.0, 1.44, 0.20), Vector3(1.52, 0.09, 2.02), body_mat, true)
	for sx in [-0.73, 0.73]:
		_add_box(_chassis_pivot, Vector3(sx, 1.15, -0.78), Vector3(0.09, 0.64, 0.10), body_mat, false).rotation.x = deg_to_rad(28.0)
		_add_box(_chassis_pivot, Vector3(sx, 1.16,  0.14), Vector3(0.08, 0.56, 0.10), body_mat, false)
		_add_box(_chassis_pivot, Vector3(sx, 1.15,  1.10), Vector3(0.10, 0.62, 0.16), body_mat, false).rotation.x = deg_to_rad(-24.0)
		# Side mirrors
		_add_box(_chassis_pivot, Vector3(sx * 1.36, 0.96, -0.68), Vector3(0.20, 0.11, 0.12), trim_mat, false)

	# Semi-transparent tinted windshield, rear glass & side glass
	_add_box(_chassis_pivot, Vector3(0.0, 1.16, -0.82), Vector3(1.42, 0.56, 0.04), glass_mat, false).rotation.x = deg_to_rad(28.0)
	_add_box(_chassis_pivot, Vector3(0.0, 1.16,  1.14), Vector3(1.42, 0.54, 0.04), glass_mat, false).rotation.x = deg_to_rad(-24.0)
	_add_box(_chassis_pivot, Vector3(-0.76, 1.16, 0.18), Vector3(0.03, 0.44, 1.72), glass_mat, false)
	_add_box(_chassis_pivot, Vector3( 0.76, 1.16, 0.18), Vector3(0.03, 0.44, 1.72), glass_mat, false)

	# Visible interior: dashboard, seats, center console, steering wheel
	_add_box(_chassis_pivot, Vector3(0.0, 0.80, -0.62), Vector3(1.48, 0.24, 0.36), int_mat, false)
	_add_box(_chassis_pivot, Vector3(-0.39, 0.56, 0.05), Vector3(0.46, 0.14, 0.48), int_mat, false)
	_add_box(_chassis_pivot, Vector3( 0.39, 0.56, 0.05), Vector3(0.46, 0.14, 0.48), int_mat, false)
	_add_box(_chassis_pivot, Vector3(-0.39, 0.88, 0.28), Vector3(0.44, 0.54, 0.12), int_mat, false).rotation.x = deg_to_rad(-12.0)
	_add_box(_chassis_pivot, Vector3( 0.39, 0.88, 0.28), Vector3(0.44, 0.54, 0.12), int_mat, false).rotation.x = deg_to_rad(-12.0)
	_add_box(_chassis_pivot, Vector3(0.0, 0.52, -0.10), Vector3(0.22, 0.22, 0.86), trim_mat, false)

	# Rotating steering wheel
	_steering_wheel = Node3D.new()
	_steering_wheel.position = Vector3(-0.39, 0.90, -0.34)
	_steering_wheel.rotation.x = deg_to_rad(-22.0)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.145
	torus.outer_radius = 0.175
	torus.rings = 14
	torus.ring_segments = 8
	var sw_mesh := MeshInstance3D.new()
	sw_mesh.mesh = torus
	sw_mesh.rotation.x = PI * 0.5
	sw_mesh.material_override = trim_mat
	sw_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_steering_wheel.add_child(sw_mesh)
	_add_box(_steering_wheel, Vector3.ZERO, Vector3(0.30, 0.035, 0.035), trim_mat, false)
	_chassis_pivot.add_child(_steering_wheel)

	# Headlight lenses + brake taillights
	_add_box(_chassis_pivot, Vector3(-0.62, 0.66, -2.20), Vector3(0.30, 0.18, 0.05), _headlight_lens_mat, false)
	_add_box(_chassis_pivot, Vector3( 0.62, 0.66, -2.20), Vector3(0.30, 0.18, 0.05), _headlight_lens_mat, false)
	_add_box(_chassis_pivot, Vector3(-0.66, 0.72,  2.20), Vector3(0.30, 0.16, 0.05), _taillight_mat, false)
	_add_box(_chassis_pivot, Vector3( 0.66, 0.72,  2.20), Vector3(0.30, 0.16, 0.05), _taillight_mat, false)

	# Toggleable unshadowed SpotLight3D headlights (enabled only when lights toggled ON & quality != Low)
	_headlight_l = _make_headlight(Vector3(-0.62, 0.66, -2.28))
	_headlight_r = _make_headlight(Vector3( 0.62, 0.66, -2.28))
	_chassis_pivot.add_child(_headlight_l)
	_chassis_pivot.add_child(_headlight_r)

	# 4 articulated wheels (FL, FR, RL, RR)
	var tire_mat := _make_car_mat(Color(0.09, 0.09, 0.10), 0.94, 0.04)
	_tire_mat = tire_mat
	var wheel_coords: Array[Vector3] = [
		Vector3(-TRACK_HALF, WHEEL_RADIUS, -WHEELBASE_HALF),
		Vector3( TRACK_HALF, WHEEL_RADIUS, -WHEELBASE_HALF),
		Vector3(-TRACK_HALF, WHEEL_RADIUS,  WHEELBASE_HALF),
		Vector3( TRACK_HALF, WHEEL_RADIUS,  WHEELBASE_HALF)
	]
	for wc in wheel_coords:
		var pivot := Node3D.new()
		pivot.position = wc
		add_child(pivot)
		_wheel_pivots.append(pivot)

		var spin_node := Node3D.new()
		pivot.add_child(spin_node)
		_wheel_spin_nodes.append(spin_node)

		var tire := MeshInstance3D.new()
		var tcm := CylinderMesh.new()
		tcm.top_radius = WHEEL_RADIUS; tcm.bottom_radius = WHEEL_RADIUS
		tcm.height = WHEEL_WIDTH; tcm.radial_segments = 14
		tire.mesh = tcm
		tire.rotation.z = PI * 0.5
		tire.material_override = tire_mat
		tire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spin_node.add_child(tire)
		_mesh_count += 1

		var rim := MeshInstance3D.new()
		var rcm := CylinderMesh.new()
		rcm.top_radius = WHEEL_RADIUS * 0.60; rcm.bottom_radius = WHEEL_RADIUS * 0.60
		rcm.height = WHEEL_WIDTH + 0.02; rcm.radial_segments = 10
		rim.mesh = rcm
		rim.rotation.z = PI * 0.5
		rim.material_override = chrome_mat
		rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spin_node.add_child(rim)
		_mesh_count += 1

		# Visible crossbar spoke so tire rotation reads cleanly while driving!
		_add_box(spin_node, Vector3(0.0, 0.0, 0.0), Vector3(WHEEL_WIDTH + 0.04, 0.06, WHEEL_RADIUS * 1.05), trim_mat, false)

func _make_headlight(pos: Vector3) -> SpotLight3D:
	var sl := SpotLight3D.new()
	sl.position = pos
	sl.light_color = Color(1.0, 0.91, 0.72)
	sl.light_energy = 3.2
	sl.spot_range = 24.0
	sl.spot_angle = 36.0
	sl.shadow_enabled = false
	sl.visible = false
	return sl

func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, cast_shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_mesh_count += 1
	return mi

func _setup_audio() -> void:
	var eng_path := "res://assets/audio/car_engine_loop.wav"
	if ResourceLoader.exists(eng_path):
		var s := ResourceLoader.load(eng_path)
		if s is AudioStreamWAV:
			(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
			(s as AudioStreamWAV).loop_end = 22050
		_engine_audio = AudioStreamPlayer3D.new()
		_engine_audio.stream = s
		_engine_audio.unit_size = 8.0
		_engine_audio.max_distance = 45.0
		_engine_audio.volume_db = -14.0
		add_child(_engine_audio)

	var tire_path := "res://assets/audio/car_tire_loop.wav"
	if ResourceLoader.exists(tire_path):
		var ts := ResourceLoader.load(tire_path)
		if ts is AudioStreamWAV:
			(ts as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
			(ts as AudioStreamWAV).loop_end = 22050
		_tire_audio = AudioStreamPlayer3D.new()
		_tire_audio.stream = ts
		_tire_audio.unit_size = 6.0
		_tire_audio.max_distance = 32.0
		_tire_audio.volume_db = -28.0
		add_child(_tire_audio)

func set_occupied(occupied: bool) -> void:
	is_occupied = occupied
	if _engine_audio != null:
		if occupied:
			if not _engine_audio.playing:
				_engine_audio.play()
		else:
			_engine_audio.stop()
	if _tire_audio != null and not occupied:
		_tire_audio.stop()

func toggle_headlights(allow_spotlights: bool) -> bool:
	headlights_on = not headlights_on
	if _headlight_lens_mat != null:
		_headlight_lens_mat.emission_enabled = headlights_on
	if _headlight_l != null:
		_headlight_l.visible = headlights_on and allow_spotlights
	if _headlight_r != null:
		_headlight_r.visible = headlights_on and allow_spotlights
	return headlights_on

func apply_quality_lights(allow_spotlights: bool) -> void:
	if _headlight_l != null:
		_headlight_l.visible = headlights_on and allow_spotlights
	if _headlight_r != null:
		_headlight_r.visible = headlights_on and allow_spotlights

func apply_weather(wetness: float, rain_intensity: float) -> void:
	_wetness = clampf(wetness, 0.0, 1.0)
	_rain_intensity = clampf(rain_intensity, 0.0, 1.0)
	if _body_mat != null:
		var d: float = lerpf(1.0, 0.76, _wetness)
		_body_mat.albedo_color = Color(0.24 * d, 0.32 * d, 0.36 * d)
		_body_mat.roughness = lerpf(0.62, 0.16, _wetness)
		_body_mat.metallic = lerpf(0.28, 0.42, _wetness)
	if _trim_mat != null:
		_trim_mat.roughness = lerpf(0.88, 0.34, _wetness)
	if _tire_mat != null:
		_tire_mat.roughness = lerpf(0.94, 0.42, _wetness)
	if _glass_mat != null:
		_glass_mat.roughness = lerpf(0.18, 0.06, _wetness)

func get_driver_seat_world_transform() -> Transform3D:
	return _chassis_pivot.global_transform * Transform3D(Basis.IDENTITY, DRIVER_SEAT_LOCAL)

func get_exit_position() -> Vector3:
	## Checks driver door (-X), then passenger door (+X), then rear/front so player never clips inside walls!
	var offsets: Array[Vector3] = [
		Vector3(-1.55, 0.0, 0.0),
		Vector3( 1.55, 0.0, 0.0),
		Vector3( 0.0, 0.0, 2.85),
		Vector3( 0.0, 0.0, -2.85)
	]
	for off in offsets:
		var wp: Vector3 = global_transform * off
		if not layout.is_point_blocked(Vector2(wp.x, wp.z), 0.44):
			return Vector3(wp.x, WorldLayout.sample_support_height(wp.x, wp.z), wp.z)
	var fallback: Vector3 = global_transform * Vector3(-1.55, 0.0, 0.0)
	return Vector3(fallback.x, WorldLayout.sample_support_height(fallback.x, fallback.z), fallback.z)

func recover_to_nearest_road() -> String:
	var info: Dictionary = WorldLayout.find_nearest_road_point(Vector2(position.x, position.z))
	var pt: Vector2 = info["pos"]
	vehicle_yaw = float(info["yaw"])
	velocity_xz = Vector2.ZERO
	signed_speed = 0.0
	var gy: float = WorldLayout.sample_support_height(pt.x, pt.y) + (0.04 if WorldLayout.is_on_paved_road(pt.x, pt.y) else 0.0)
	position = Vector3(pt.x, gy, pt.y)
	rotation = Vector3(0.0, vehicle_yaw, 0.0)
	_chassis_y = gy
	return "Vehicle recovered to nearest road (%.0f m)" % float(info["dist"])

func get_speed_kmh() -> float:
	return absf(signed_speed) * 3.6

func get_gear_label() -> String:
	if signed_speed < -0.35:
		return "R"
	if absf(signed_speed) <= 0.35:
		return "N"
	var kmh: float = absf(signed_speed) * 3.6
	if kmh < 18.0: return "1"
	if kmh < 34.0: return "2"
	if kmh < 52.0: return "3"
	return "4"

func get_rpm_ratio() -> float:
	var kmh: float = absf(signed_speed) * 3.6
	if signed_speed < -0.35:
		return clampf(kmh / 24.0, 0.22, 0.92)
	var band: float = fmod(kmh, 18.0) / 18.0
	return clampf(0.18 + band * 0.65 + (0.12 if kmh > 50.0 else 0.0), 0.18, 0.96)

func step_physics(delta: float, throttle: float, brake: float, reverse_in: float, steer_input: float) -> void:
	if layout == null:
		return
	var dt: float = minf(delta, 0.06)
	_last_hit_cooldown = maxf(0.0, _last_hit_cooldown - dt)

	# Surface traction under vehicle center (bridges report asphalt/gravel; shallow river off-bridge reports water)
	surface_type = WorldLayout.sample_surface_type(position.x, position.z)
	var max_spd: float = MAX_SPEED_GRASS
	var grip: float = 3.9
	var drag: float = 0.52
	if surface_type == "asphalt":
		max_spd = MAX_SPEED_ASPHALT
		grip = 7.8
		drag = 0.22
	elif surface_type == "gravel":
		max_spd = MAX_SPEED_GRAVEL
		grip = 5.2
		drag = 0.36
	elif surface_type == "water":
		max_spd = 6.5
		grip = 2.8
		drag = 1.65

	# Subtle physically justified wet-surface handling (responsive steering & braking preserved)
	var wet_grip_mul: float = lerpf(1.0, 0.86 if surface_type == "asphalt" else 0.88, _wetness)
	grip *= wet_grip_mul
	var eff_brake_rate: float = BRAKE_RATE * lerpf(1.0, 0.90, _wetness)

	var fwd := Vector2(-sin(vehicle_yaw), -cos(vehicle_yaw))
	var right := Vector2(cos(vehicle_yaw), -sin(vehicle_yaw))
	var fwd_v: float = velocity_xz.dot(fwd)
	var lat_v: float = velocity_xz.dot(right)

	# Speed-dependent steering response (tight low-speed maneuvering, stable high-speed handling)
	var spd_ratio: float = clampf(absf(fwd_v) / MAX_SPEED_ASPHALT, 0.0, 1.0)
	var max_steer: float = lerpf(STEER_LOW_RAD, STEER_HIGH_RAD, spd_ratio)
	var target_steer: float = steer_input * max_steer
	steer_angle = lerpf(steer_angle, target_steer, minf(1.0, dt * 8.5))

	# Gentle terrain slope force along forward axis
	var h_front: float = WorldLayout.sample_support_height(position.x + fwd.x * 1.4, position.z + fwd.y * 1.4)
	var h_back: float = WorldLayout.sample_support_height(position.x - fwd.x * 1.4, position.z - fwd.y * 1.4)
	var slope_accel: float = clampf((h_back - h_front) / 2.8, -0.35, 0.35) * 9.8 * 0.55

	var accel: float = slope_accel
	if throttle > 0.01 and is_occupied:
		var torque_fade: float = clampf(1.0 - maxf(0.0, fwd_v) / max_spd, 0.0, 1.0)
		accel += ACCEL_RATE * throttle * (0.40 + 0.60 * torque_fade)
	if reverse_in > 0.01 and is_occupied:
		if fwd_v > 0.8:
			accel -= eff_brake_rate * reverse_in
		else:
			var rev_fade: float = clampf(1.0 - maxf(0.0, -fwd_v) / MAX_REVERSE_SPEED, 0.0, 1.0)
			accel -= REVERSE_ACCEL * reverse_in * (0.45 + 0.55 * rev_fade)
	if brake > 0.01 and is_occupied:
		if absf(fwd_v) > 0.15:
			accel -= signf(fwd_v) * eff_brake_rate * brake
		else:
			fwd_v = 0.0

	fwd_v += accel * dt
	# Rolling drag / idle engine brake
	var roll_drag: float = drag + (0.65 if (throttle < 0.01 and reverse_in < 0.01) else 0.0)
	if not is_occupied:
		roll_drag = 3.2 # Park brake holds parked car reliably!
	fwd_v -= fwd_v * minf(1.0, roll_drag * dt)
	if absf(fwd_v) < 0.06 and throttle < 0.01 and reverse_in < 0.01:
		fwd_v = 0.0
	fwd_v = clampf(fwd_v, -MAX_REVERSE_SPEED, max_spd)

	# Kinematic bicycle yaw update scaled smoothly from 0..1 m/s to prevent spinning in place
	var yaw_rate: float = (fwd_v / (WHEELBASE_HALF * 2.0)) * tan(steer_angle)
	var yaw_blend: float = clampf(absf(fwd_v) / 1.4, 0.0, 1.0)
	vehicle_yaw += yaw_rate * yaw_blend * dt

	# Lateral tire grip (allows subtle gravel/grass slip while staying super controllable)
	lat_v -= lat_v * minf(1.0, grip * dt)

	var new_fwd := Vector2(-sin(vehicle_yaw), -cos(vehicle_yaw))
	var new_right := Vector2(cos(vehicle_yaw), -sin(vehicle_yaw))
	velocity_xz = new_fwd * fwd_v + new_right * lat_v

	# Integrate & resolve 6-circle collision against shelter, town buildings, trees, rocks, logs, stumps, wrecks
	var next_xz := Vector2(position.x, position.z) + velocity_xz * dt
	var col: Dictionary = layout.resolve_vehicle_collision(next_xz, vehicle_yaw, velocity_xz)
	var resolved_xz: Vector2 = col["pos"]
	velocity_xz = col["vel"]
	signed_speed = velocity_xz.dot(new_fwd)

	# Keep position grounded on terrain/road
	position.x = resolved_xz.x
	position.z = resolved_xz.y
	rotation.y = vehicle_yaw

	# Advance wheel rotation from signed longitudinal motion
	wheel_spin += (signed_speed * dt) / WHEEL_RADIUS
	_steering_wheel.rotation.z = -steer_angle * 4.2

	# Brake / reverse taillight brightness
	var braking_on: bool = is_occupied and (brake > 0.05 or (reverse_in > 0.05 and signed_speed > 0.2))
	_taillight_mat.emission_energy_multiplier = 2.6 if braking_on else (0.95 if headlights_on else 0.30)

	# Update 4-wheel suspension contact heights & clamped chassis pitch/roll
	_update_suspension(dt, accel, lat_v, steer_angle)
	_update_audio(throttle, reverse_in)

func _update_suspension(dt: float, long_accel: float, lat_v: float, steer: float) -> void:
	if _chassis_pivot == null or _wheel_pivots.size() < 4:
		return
	var wheel_local: Array[Vector2] = [
		Vector2(-TRACK_HALF, -WHEELBASE_HALF), # FL
		Vector2( TRACK_HALF, -WHEELBASE_HALF), # FR
		Vector2(-TRACK_HALF,  WHEELBASE_HALF), # RL
		Vector2( TRACK_HALF,  WHEELBASE_HALF)  # RR
	]
	var hs: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var avg_h: float = 0.0
	for i in range(4):
		var wl: Vector2 = wheel_local[i]
		var wp: Vector3 = global_transform * Vector3(wl.x, 0.0, wl.y)
		var road_bump: float = 0.04 if WorldLayout.is_on_paved_road(wp.x, wp.z) else 0.0
		hs[i] = WorldLayout.sample_support_height(wp.x, wp.z) + road_bump
		avg_h += hs[i]
	avg_h *= 0.25
	position.y = lerpf(position.y, avg_h, minf(1.0, dt * 16.0))
	_chassis_y = position.y

	# Terrain plane pitch & roll + dynamic squat/dive/corner-roll (strictly clamped to prevent rollovers!)
	var front_h: float = (hs[0] + hs[1]) * 0.5
	var rear_h: float = (hs[2] + hs[3]) * 0.5
	var left_h: float = (hs[0] + hs[2]) * 0.5
	var right_h: float = (hs[1] + hs[3]) * 0.5
	var terrain_pitch: float = atan2(front_h - rear_h, WHEELBASE_HALF * 2.0)
	var terrain_roll: float = atan2(right_h - left_h, TRACK_HALF * 2.0)
	var dyn_pitch: float = clampf(-long_accel * 0.0045, -0.055, 0.055)
	var dyn_roll: float = clampf((steer * signed_speed * 0.012) - lat_v * 0.008, -0.075, 0.075)
	_chassis_pitch = lerpf(_chassis_pitch, clampf(terrain_pitch + dyn_pitch, deg_to_rad(-15.0), deg_to_rad(15.0)), minf(1.0, dt * 10.0))
	_chassis_roll = lerpf(_chassis_roll, clampf(terrain_roll + dyn_roll, deg_to_rad(-11.0), deg_to_rad(11.0)), minf(1.0, dt * 10.0))
	_chassis_pivot.rotation = Vector3(_chassis_pitch, 0.0, _chassis_roll)

	for i in range(4):
		var target_y: float = clampf((hs[i] - position.y) + WHEEL_RADIUS, WHEEL_RADIUS - 0.14, WHEEL_RADIUS + 0.16)
		_susp_offsets[i] = lerpf(_susp_offsets[i], target_y, minf(1.0, dt * 18.0))
		_wheel_pivots[i].position.y = _susp_offsets[i]
		_wheel_pivots[i].rotation.y = steer if i < 2 else 0.0
		_wheel_spin_nodes[i].rotation.x = wheel_spin

func _update_audio(throttle: float, reverse_in: float) -> void:
	if _engine_audio != null and is_occupied:
		var rpm: float = get_rpm_ratio()
		_engine_audio.pitch_scale = lerpf(0.75, 2.15, rpm)
		var load_boost: float = 4.5 if (throttle > 0.1 or reverse_in > 0.1) else 0.0
		_engine_audio.volume_db = lerpf(-16.0, -8.0, rpm) + load_boost * 0.5
	if _tire_audio != null and is_occupied:
		var spd_f: float = clampf(absf(signed_speed) / 14.0, 0.0, 1.0)
		if spd_f > 0.08:
			if not _tire_audio.playing:
				_tire_audio.play()
			var surf_gain: float = 0.0 if surface_type == "asphalt" else (4.0 if surface_type == "gravel" else (5.0 if surface_type == "water" else 2.5))
			var wet_hiss: float = _wetness * 3.5 if surface_type != "water" else 0.0
			_tire_audio.volume_db = lerpf(-30.0, -14.0, spd_f) + surf_gain + wet_hiss
			_tire_audio.pitch_scale = lerpf(0.65, 1.45, spd_f) + _rain_intensity * 0.08
		else:
			_tire_audio.stop()
