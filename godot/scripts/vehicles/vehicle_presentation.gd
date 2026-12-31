class_name VehiclePresentation
extends Node3D

## AFTERLANE Phase 1 — Vehicle Presentation & Camera Anchor Layer
## Separates visual nodes, lighting/indicators, weather response, procedural horn audio,
## and camera anchor computation from VehicleController physics/state orchestration.
## Wraps the existing DrivableCar visual hierarchy without modifying drivable_car.gd.

enum CameraMode {
	CHASE = 0,
	CLOSE = 1,
	HOOD = 2,
	CABIN = 3
}

const CAMERA_LABELS: Array[String] = ["CHASE", "CLOSE", "HOOD", "CABIN"]

var definition: VehicleDefinition
var height_provider: Callable = Callable()
var tunnel_ceiling_provider: Callable = Callable()
var _car: DrivableCar
var _car_node: Node3D
var _allow_spotlights: bool = true

var _horn_player: AudioStreamPlayer3D
var _horn_stream: AudioStreamWAV
var _horn_active: bool = false
var _horn_pulse_timer: float = 0.0
var _drift_swing_smooth: float = 0.0
var _look_ahead_smooth: float = 0.0
# Reusable camera anchor dictionary (zero per-frame allocations)
var _cam_anchor: Dictionary = {
	"pos": Vector3.ZERO,
	"target": Vector3.ZERO,
	"fov": 64.0,
	"is_interior": false
}

func bind_car(car_node: Node3D, defn: VehicleDefinition, allow_spotlights: bool = true) -> void:
	_car_node = car_node
	_car = car_node as DrivableCar
	definition = defn
	_allow_spotlights = allow_spotlights
	_drift_swing_smooth = 0.0
	_look_ahead_smooth = 0.0
	_enhance_charger_materials()
	_ensure_horn_audio()

func _enhance_charger_materials() -> void:
	# Subtle polish on the real 1970 Charger R/T materials for crisp gl_compatibility daylight reflections.
	# Zero modification to geometry, wheels, suspension, lights, or DrivableCar physics.
	if _car == null:
		return
	if _car._body_mat != null:
		_car._body_mat.roughness = 0.14
		_car._body_mat.metallic = 0.78
		_car._body_mat.clearcoat_enabled = true
		_car._body_mat.clearcoat = 1.0
		_car._body_mat.clearcoat_roughness = 0.05
	if _car._chrome_mat != null:
		_car._chrome_mat.roughness = 0.09
		_car._chrome_mat.metallic = 0.98
	if _car._glass_mat != null:
		_car._glass_mat.roughness = 0.08
		_car._glass_mat.metallic = 0.28

func get_car_node() -> Node3D:
	return _car_node

func get_camera_mode_label(mode: int) -> String:
	var idx: int = clampi(mode, 0, CAMERA_LABELS.size() - 1)
	return CAMERA_LABELS[idx]

func is_visual_ready() -> bool:
	if _car != null:
		return _car.is_visual_ready()
	return _car_node != null

func get_mesh_count() -> int:
	if _car != null:
		return _car.get_mesh_count()
	return 0

func apply_visual_state(state: VehicleVisualState, drive_transform_externally: bool = false) -> void:
	if state == null or _car_node == null:
		return
	# When wrapping a live local DrivableCar, step_physics() already updates internal
	# suspension, wheels, lights, and brake/reverse glow directly. Only drive node transforms
	# here for future remote/replay vehicle interpolation.
	if drive_transform_externally:
		_car_node.position = state.position
		_car_node.rotation = state.rotation_euler
		if _car != null:
			_car.vehicle_yaw = state.rotation_euler.y
			_car.steer_angle = state.steer_angle_rad
			_car.wheel_spin = state.wheel_rotation_rad
			_car.headlights_on = state.headlights_on
			_car.indicator_mode = state.indicator_mode
			_car._indicator_blink_on = state.indicator_blink_on
			_car.handbrake_active = state.handbrake_active
			_car.surface_type = state.surface_type
			_car._update_headlight_visuals(_allow_spotlights)
			_car._apply_indicator_mats()

func step_presentation(delta: float) -> void:
	if _horn_pulse_timer > 0.0:
		_horn_pulse_timer = maxf(0.0, _horn_pulse_timer - delta)
		if _horn_pulse_timer <= 0.0 and not _horn_active:
			_stop_horn()

func toggle_headlights() -> bool:
	if _car == null:
		return false
	return _car.toggle_headlights(_allow_spotlights)

func set_headlights(on: bool) -> void:
	if _car == null:
		return
	if _car.headlights_on != on:
		_car.headlights_on = on
		_car._update_headlight_visuals(_allow_spotlights)

func is_headlights_on() -> bool:
	return _car.headlights_on if _car != null else false

func set_indicator(mode: int) -> int:
	if _car == null:
		return 0
	return _car.set_indicator(mode)

func get_indicator_mode() -> int:
	return _car.indicator_mode if _car != null else 0

func is_indicator_blink_on() -> bool:
	return _car._indicator_blink_on if _car != null else false

func toggle_hood() -> bool:
	if _car == null:
		return false
	return _car.toggle_hood()

func is_hood_open() -> bool:
	return _car.hood_open if _car != null else false

func apply_quality(allow_spotlights: bool, effects_enabled: bool) -> void:
	_allow_spotlights = allow_spotlights
	if _car != null:
		_car.apply_quality_lights(allow_spotlights)
		_car.set_effects_enabled(effects_enabled)

func apply_weather(wetness: float, rain_intensity: float) -> void:
	if _car != null:
		_car.apply_weather(wetness, rain_intensity)

func set_day_factor(day_factor: float) -> void:
	if _car != null:
		_car.set_day_factor(day_factor)

func set_horn_active(active: bool) -> void:
	if _horn_active == active:
		return
	_horn_active = active
	if _horn_active:
		_start_horn()
	elif _horn_pulse_timer <= 0.0:
		_stop_horn()

func pulse_horn(duration_sec: float = 0.24) -> void:
	_horn_pulse_timer = maxf(_horn_pulse_timer, duration_sec)
	_start_horn()

func _start_horn() -> void:
	if _horn_player == null:
		_ensure_horn_audio()
	if _horn_player != null and _horn_stream != null and not _horn_player.playing:
		_horn_player.play()

func _stop_horn() -> void:
	if _horn_player != null and _horn_player.playing:
		_horn_player.stop()

func _ensure_horn_audio() -> void:
	if _car_node == null:
		return
	if _horn_stream == null:
		_horn_stream = _build_dual_tone_horn_wav()
	if _horn_player == null:
		_horn_player = AudioStreamPlayer3D.new()
		_horn_player.name = "VehicleHornAudio"
		_horn_player.stream = _horn_stream
		_horn_player.volume_db = -5.5
		_horn_player.unit_size = 10.0
		_horn_player.max_distance = 70.0
		_horn_player.position = Vector3(0.0, 0.9, -1.8)
		_car_node.add_child(_horn_player)

func _build_dual_tone_horn_wav() -> AudioStreamWAV:
	# Synthesizes a compact classic dual-tone muscle-car horn (415 Hz + 515 Hz, 0.25s loop).
	const SAMPLE_RATE: int = 22050
	const DURATION: float = 0.25
	var frames: int = int(SAMPLE_RATE * DURATION)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in range(frames):
		var t: float = float(i) / float(SAMPLE_RATE)
		var f1: float = sin(TAU * 415.0 * t)
		var f2: float = sin(TAU * 515.0 * t)
		var h1: float = 0.30 * sin(TAU * 830.0 * t)
		var h2: float = 0.22 * sin(TAU * 1030.0 * t)
		var raw: float = (f1 + f2) * 0.44 + (h1 + h2) * 0.30
		var shaped: float = clampf(tanh(raw * 1.35) * 0.72, -1.0, 1.0)
		var s: int = int(roundf(shaped * 32767.0))
		data.encode_s16(i * 2, s)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = frames
	wav.data = data
	return wav

func get_camera_anchor(
	mode: int,
	zoom_distance: float,
	look_yaw: float,
	look_pitch: float,
	fov_base: float = 64.0
) -> Dictionary:
	if _car_node == null:
		_cam_anchor["pos"] = Vector3(0.0, 4.0, 8.0)
		_cam_anchor["target"] = Vector3.ZERO
		_cam_anchor["fov"] = fov_base
		_cam_anchor["is_interior"] = false
		return _cam_anchor

	var car_pos: Vector3 = _car_node.global_position
	var car_yaw: float = _car.vehicle_yaw if _car != null else _car_node.rotation.y
	var steer_norm: float = clampf(_car.steer_angle / 0.50, -1.0, 1.0) if _car != null else 0.0
	var signed_spd: float = _car.signed_speed if _car != null else 0.0
	var speed_ratio: float = clampf(absf(signed_spd) / 24.5, 0.0, 1.0)

	# Compute lateral drift slip velocity relative to vehicle heading for subtle chase-camera swing
	var slip_bias: float = 0.0
	if _car != null and absf(signed_spd) > 2.5:
		var v_fwd := Vector2(-sin(car_yaw), -cos(car_yaw))
		var v_right := Vector2(cos(car_yaw), -sin(car_yaw))
		var lat_v: float = _car.velocity_xz.dot(v_right)
		var fwd_v: float = maxf(absf(_car.velocity_xz.dot(v_fwd)), 2.5)
		var slip_ratio: float = clampf(lat_v / fwd_v, -0.55, 0.55)
		slip_bias = clampf(slip_ratio * 0.28 + steer_norm * 0.14 * speed_ratio, -0.26, 0.26)
	_drift_swing_smooth = lerpf(_drift_swing_smooth, slip_bias, 0.12)
	_look_ahead_smooth = lerpf(_look_ahead_smooth, steer_norm * 0.95 * speed_ratio, 0.12)

	var total_yaw: float = car_yaw + look_yaw - (_drift_swing_smooth if (mode == CameraMode.CHASE or mode == CameraMode.CLOSE) else 0.0)
	var fwd := Vector3(-sin(total_yaw), 0.0, -cos(total_yaw))
	var right := Vector3(cos(total_yaw), 0.0, -sin(total_yaw))

	match mode:
		CameraMode.CABIN:
			var seat_xf: Transform3D = _car.get_driver_seat_world_transform() if _car != null else _car_node.global_transform
			var eye_pos: Vector3 = seat_xf.origin + seat_xf.basis * Vector3(0.0, 1.12, -0.05)
			var look_dir: Vector3 = (fwd * cos(look_pitch) + Vector3.UP * sin(look_pitch)).normalized()
			_cam_anchor["pos"] = eye_pos
			_cam_anchor["target"] = eye_pos + look_dir * 14.0
			_cam_anchor["fov"] = clampf(fov_base + 4.0 + speed_ratio * 5.0, 58.0, 78.0)
			_cam_anchor["is_interior"] = true
		CameraMode.HOOD:
			var hood_local := Vector3(0.0, 1.16, -0.78)
			var hood_pos: Vector3 = _car_node.global_transform * hood_local
			var look_h: Vector3 = (fwd * cos(look_pitch) + Vector3.UP * sin(look_pitch)).normalized()
			_cam_anchor["pos"] = hood_pos
			_cam_anchor["target"] = hood_pos + look_h * 18.0
			_cam_anchor["fov"] = clampf(fov_base + 6.0 + speed_ratio * 9.5, 62.0, 84.0)
			_cam_anchor["is_interior"] = false
		CameraMode.CLOSE:
			var close_dist: float = clampf(zoom_distance * 0.76 + speed_ratio * 0.85, 3.8, 8.2)
			var close_pitch: float = clampf(0.17 + look_pitch, -0.08, 0.72)
			var offset_c: Vector3 = (-fwd * cos(close_pitch) + Vector3.UP * sin(close_pitch)) * close_dist + Vector3.UP * 1.14
			var pos_c: Vector3 = car_pos + offset_c
			var gy_c: float = _sample_ground_y(pos_c.x, pos_c.z) + 0.55
			if pos_c.y < gy_c:
				pos_c.y = gy_c
			var ceil_c: float = _sample_ceiling_y(pos_c.x, pos_c.z, car_pos.y)
			if pos_c.y > ceil_c:
				pos_c.y = maxf(gy_c, ceil_c)
			_cam_anchor["pos"] = pos_c
			_cam_anchor["target"] = car_pos + Vector3.UP * 0.96 + fwd * 1.5 - right * (_look_ahead_smooth * 0.45)
			_cam_anchor["fov"] = clampf(fov_base + 2.0 + speed_ratio * 8.0, 58.0, 78.0)
			_cam_anchor["is_interior"] = false
		_:
			var chase_dist: float = clampf(zoom_distance + speed_ratio * 1.35, 4.8, 13.0)
			var chase_pitch: float = clampf(0.22 + look_pitch - speed_ratio * 0.03, -0.05, 0.85)
			var offset: Vector3 = (-fwd * cos(chase_pitch) + Vector3.UP * sin(chase_pitch)) * chase_dist + Vector3.UP * (1.36 + speed_ratio * 0.14)
			var pos: Vector3 = car_pos + offset
			var gy: float = _sample_ground_y(pos.x, pos.z) + 0.60
			if pos.y < gy:
				pos.y = gy
			var ceil_y: float = _sample_ceiling_y(pos.x, pos.z, car_pos.y)
			if pos.y > ceil_y:
				pos.y = maxf(gy, ceil_y)
			_cam_anchor["pos"] = pos
			_cam_anchor["target"] = car_pos + Vector3.UP * 1.02 + fwd * (2.0 + speed_ratio * 1.2) - right * (_look_ahead_smooth * 0.65)
			_cam_anchor["fov"] = clampf(fov_base + speed_ratio * 11.5, 62.0, 82.0)
			_cam_anchor["is_interior"] = false
	return _cam_anchor

func _sample_ground_y(x: float, z: float) -> float:
	if height_provider.is_valid():
		return float(height_provider.call(x, z))
	return WorldLayout.sample_support_height(x, z)

func _sample_ceiling_y(x: float, z: float, car_y: float) -> float:
	if tunnel_ceiling_provider.is_valid():
		var info: Variant = tunnel_ceiling_provider.call(x, z, car_y)
		if info is Dictionary and bool((info as Dictionary).get("in_tunnel", false)):
			return float((info as Dictionary).get("ceiling_y", 9999.0)) - 0.65
	return 9999.0
