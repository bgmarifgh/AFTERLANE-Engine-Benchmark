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
var _last_wetness: float = 0.0

# Phase 7: Customization, materials & optional GLB/GLTF rig
var customization: VehicleCustomization
var external_rig: VehicleModelLoader.ModelRig
var _rim_mat_override: StandardMaterial3D
var _plate_mat_override: StandardMaterial3D
var _halo_mat_ref: StandardMaterial3D
var _stripe_meshes: Array[Node3D] = []
var _accessory_nodes: Dictionary = {} # acc_id -> Array[Node3D]
var _last_plate_key: String = ""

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
	_last_wetness = 0.0
	_last_plate_key = ""
	_stripe_meshes.clear()
	_accessory_nodes.clear()
	_rim_mat_override = null
	_plate_mat_override = null
	_halo_mat_ref = null

	if external_rig != null and external_rig.root != null and is_instance_valid(external_rig.root):
		external_rig.root.queue_free()
	external_rig = null

	var vid: String = defn.vehicle_id if defn != null else VehicleRegistry.DEFAULT_VEHICLE_ID
	customization = VehicleCustomization.load_for_vehicle(vid)

	_prepare_visual_hooks()
	_apply_customization_now()
	_ensure_horn_audio()

func _prepare_visual_hooks() -> void:
	# If a VehicleDefinition specifies a verified external GLB/GLTF/TSCN model, mount it
	# through VehicleModelLoader while keeping the procedural car untouched when empty.
	if definition != null and definition.has_external_visual_model() and _car_node != null:
		external_rig = VehicleModelLoader.load_model_for_definition(definition)
		if external_rig != null and external_rig.is_valid():
			if _car != null and _car._chassis_pivot != null:
				_car._chassis_pivot.visible = false
				for w in _car._wheel_pivots:
					if w != null:
						w.visible = false
			_car_node.add_child(external_rig.root)

	if _car == null:
		return

	# Non-destructive discovery of Charger rim, plate, stripe, and halo materials on existing hierarchy.
	_rim_mat_override = StandardMaterial3D.new()
	_plate_mat_override = VehicleMaterialLibrary.make_plate_material(customization.plate_text, customization.plate_theme_id)

	if _car._headlight_halo_l != null and _car._headlight_halo_l.material_override is StandardMaterial3D:
		_halo_mat_ref = _car._headlight_halo_l.material_override as StandardMaterial3D

	# Discover wheel rim / spoke / hub meshes inside _car._wheel_spin_nodes (preserve tire & lug nut visuals)
	for spin_node in _car._wheel_spin_nodes:
		if spin_node == null:
			continue
		for child in spin_node.get_children():
			if child is MeshInstance3D:
				var mi := child as MeshInstance3D
				if mi.material_override == _car._chrome_mat:
					# Deep-dish rim, hub cap, and 5-spoke star share chrome material; override onto shared rim material
					# (exclude tiny wheel fastener batch at mesh visibility_range_end == 26.0 so lug nuts stay chrome!)
					if mi.visibility_range_end <= 0.1:
						mi.material_override = _rim_mat_override

	# Discover front/rear license plate boxes & racing stripe meshes inside _chassis_pivot
	if _car._chassis_pivot != null:
		_scan_charger_chassis(_car._chassis_pivot)
		_build_visual_accessories(_car._chassis_pivot)

func _scan_charger_chassis(root: Node3D) -> void:
	for child in root.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			# Racing stripes on chassis and hood
			if mi.material_override == _car._stripe_mat:
				_stripe_meshes.append(mi)
			# License plate meshes sit at z ~ -2.36 (front) and z ~ +2.412 (rear) with box size ~0.36x0.14x0.025
			elif mi.mesh is BoxMesh:
				var bm := mi.mesh as BoxMesh
				var sz: Vector3 = bm.size
				if absf(sz.x - 0.36) < 0.04 and absf(sz.y - 0.14) < 0.02 and sz.z < 0.04:
					mi.material_override = _plate_mat_override
		elif child == _car._hood_pivot and _car._hood_pivot != null:
			for hchild in _car._hood_pivot.get_children():
				if hchild is MeshInstance3D and (hchild as MeshInstance3D).material_override == _car._stripe_mat:
					_stripe_meshes.append(hchild as MeshInstance3D)
	if not _stripe_meshes.is_empty():
		_accessory_nodes["racing_stripes"] = _stripe_meshes

func _build_visual_accessories(chassis: Node3D) -> void:
	# Guard against duplicating accessories if bind_car() is called again
	if chassis.has_node("Phase7Accessories"):
		var old: Node = chassis.get_node("Phase7Accessories")
		chassis.remove_child(old)
		old.queue_free()

	var acc_root := Node3D.new()
	acc_root.name = "Phase7Accessories"
	chassis.add_child(acc_root)

	var matte_blk: StandardMaterial3D = VehicleMaterialLibrary.make_accessory_material(Color(0.055, 0.058, 0.064), 0.58, 0.22)
	var satin_blk: StandardMaterial3D = VehicleMaterialLibrary.make_accessory_material(Color(0.075, 0.080, 0.088), 0.42, 0.36)
	var pin_chrome: StandardMaterial3D = VehicleMaterialLibrary.make_accessory_material(Color(0.88, 0.90, 0.94), 0.12, 0.96)

	# 1. Rear fastback window louvers (lightweight 5-slat assembly, zero shadow casting)
	var louver_root := Node3D.new()
	louver_root.name = "RearWindowLouvers"
	for i in range(5):
		var slat := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.16 - float(i) * 0.03, 0.016, 0.11)
		slat.mesh = bm
		slat.material_override = matte_blk
		slat.position = Vector3(0.0, 1.32 - float(i) * 0.082, 0.72 + float(i) * 0.20)
		slat.rotation_degrees = Vector3(-16.0, 0.0, 0.0)
		slat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slat.visibility_range_end = 52.0
		louver_root.add_child(slat)
	acc_root.add_child(louver_root)
	_accessory_nodes["rear_louvers"] = [louver_root]

	# 2. Classic chrome hood pins (attached to hood pivot when available so they open WITH the hood!)
	var pin_parent: Node3D = _car._hood_pivot if _car._hood_pivot != null else acc_root
	if pin_parent.has_node("Phase7HoodPins"):
		var old_p: Node = pin_parent.get_node("Phase7HoodPins")
		pin_parent.remove_child(old_p)
		old_p.queue_free()
	var pins_root := Node3D.new()
	pins_root.name = "Phase7HoodPins"
	var pin_local_y: float = 0.008 if _car._hood_pivot != null else 0.855
	var pin_local_z: float = -1.16 if _car._hood_pivot != null else -2.04
	for sx in [-0.56, 0.56]:
		var plate := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.042
		pm.bottom_radius = 0.042
		pm.height = 0.008
		pm.radial_segments = 10
		plate.mesh = pm
		plate.material_override = pin_chrome
		plate.position = Vector3(sx, pin_local_y, pin_local_z)
		plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plate.visibility_range_end = 30.0
		pins_root.add_child(plate)
		var ring := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = 0.014
		rm.outer_radius = 0.022
		rm.rings = 8
		rm.ring_segments = 6
		ring.mesh = rm
		ring.material_override = pin_chrome
		ring.position = Vector3(sx, pin_local_y + 0.016, pin_local_z)
		ring.rotation_degrees = Vector3(0.0, 0.0, 22.0 * signf(sx))
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.visibility_range_end = 26.0
		pins_root.add_child(ring)
	pin_parent.add_child(pins_root)
	_accessory_nodes["hood_pins"] = [pins_root]

	# 3. Front lower chin splitter lip extension
	var splitter_root := Node3D.new()
	splitter_root.name = "FrontSplitterLip"
	var sp_mesh := MeshInstance3D.new()
	var sp_bm := BoxMesh.new()
	sp_bm.size = Vector3(1.76, 0.032, 0.24)
	sp_mesh.mesh = sp_bm
	sp_mesh.material_override = satin_blk
	sp_mesh.position = Vector3(0.0, 0.195, -2.36)
	sp_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp_mesh.visibility_range_end = 56.0
	splitter_root.add_child(sp_mesh)
	for sx in [-0.46, 0.46]:
		var rod := MeshInstance3D.new()
		var rcm := CylinderMesh.new()
		rcm.top_radius = 0.008
		rcm.bottom_radius = 0.008
		rcm.height = 0.16
		rcm.radial_segments = 6
		rod.mesh = rcm
		rod.material_override = pin_chrome
		rod.position = Vector3(sx, 0.28, -2.42)
		rod.rotation_degrees = Vector3(-16.0, 0.0, 0.0)
		rod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rod.visibility_range_end = 30.0
		splitter_root.add_child(rod)
	acc_root.add_child(splitter_root)
	_accessory_nodes["front_splitter"] = [splitter_root]

func apply_customization(cfg: VehicleCustomization) -> void:
	if cfg == null:
		return
	customization = cfg.clone()
	customization.sanitize()
	_apply_customization_now()

func _apply_customization_now() -> void:
	if customization == null:
		return
	var paint_preset: Dictionary = customization.get_paint_preset(definition)
	var base_col: Color = paint_preset.get("color", Color(0.055, 0.058, 0.065)) as Color
	var metallic: float = float(paint_preset.get("metallic", 0.78))
	var rough: float = float(paint_preset.get("roughness", 0.14))

	if _car != null:
		VehicleMaterialLibrary.apply_paint(_car._body_mat, base_col, metallic, rough, _last_wetness)
		VehicleMaterialLibrary.apply_glass_tint(_car._glass_mat, customization.window_tint_id, _last_wetness)
		VehicleMaterialLibrary.apply_rim_finish(_rim_mat_override, customization.rim_color_id, customization.wheel_style_id)
		VehicleMaterialLibrary.apply_headlight_style(
			_car._headlight_lens_mat,
			_car._headlight_l,
			_car._headlight_r,
			_halo_mat_ref,
			customization.headlight_style_id
		)
		if _car._chrome_mat != null:
			_car._chrome_mat.roughness = 0.09
			_car._chrome_mat.metallic = 0.98
		# Rebuild dynamic plate texture ONLY when text or theme actually changes
		var plate_key: String = "%s|%s" % [customization.plate_text, customization.plate_theme_id]
		if plate_key != _last_plate_key and _plate_mat_override != null:
			_last_plate_key = plate_key
			VehicleMaterialLibrary.update_plate_material(_plate_mat_override, customization.plate_text, customization.plate_theme_id)

	# Toggle supported procedural Charger visual accessories
	for acc_id in _accessory_nodes.keys():
		var on: bool = customization.is_accessory_enabled(str(acc_id))
		var nodes: Array = _accessory_nodes[acc_id] as Array
		for n in nodes:
			if n is Node3D and is_instance_valid(n):
				(n as Node3D).visible = on

	# Mirror visual customization onto any mounted external GLB/GLTF rig
	if external_rig != null and external_rig.is_valid():
		for bmi in external_rig.body_meshes:
			if bmi.material_override is StandardMaterial3D:
				VehicleMaterialLibrary.apply_paint(bmi.material_override as StandardMaterial3D, base_col, metallic, rough, _last_wetness)
		for gmi in external_rig.glass_meshes:
			if gmi.material_override is StandardMaterial3D:
				VehicleMaterialLibrary.apply_glass_tint(gmi.material_override as StandardMaterial3D, customization.window_tint_id, _last_wetness)
		for rmi in external_rig.rim_meshes:
			rmi.material_override = _rim_mat_override
		for pmi in external_rig.plate_meshes:
			pmi.material_override = _plate_mat_override
		for acc_key in external_rig.accessory_nodes.keys():
			var acc_on: bool = customization.is_accessory_enabled(str(acc_key))
			for an in (external_rig.accessory_nodes[acc_key] as Array):
				if an is Node3D and is_instance_valid(an):
					(an as Node3D).visible = acc_on

func get_visual_pipeline_label() -> String:
	if external_rig != null and external_rig.is_valid():
		return "GLB/GLTF (%s)" % external_rig.source_path.get_file()
	return "Procedural 1970 Charger R/T"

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
	if external_rig != null and external_rig.is_valid():
		return external_rig.mesh_count
	if _car != null:
		return _car.get_mesh_count()
	return 0

func apply_visual_state(state: VehicleVisualState, drive_transform_externally: bool = false) -> void:
	if state == null or _car_node == null:
		return
	if external_rig != null and external_rig.is_valid():
		VehicleModelLoader.apply_wheel_state(external_rig, state.steer_angle_rad, state.wheel_rotation_rad, state.wheel_susp_offsets)
		VehicleModelLoader.apply_steering_wheel(external_rig, state.steer_angle_rad)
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
	if external_rig != null and external_rig.is_valid() and _car != null:
		VehicleModelLoader.apply_wheel_state(external_rig, _car.steer_angle, _car.wheel_spin, _car._susp_offsets)
		VehicleModelLoader.apply_steering_wheel(external_rig, _car.steer_angle)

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
	_last_wetness = clampf(wetness, 0.0, 1.0)
	if _car != null:
		_car.apply_weather(wetness, rain_intensity)
		# Re-apply customized paint & glass tint so DrivableCar's internal jet-black wetness
		# calculation never wipes out the player's selected paint color or window tint.
		if customization != null:
			var paint_preset: Dictionary = customization.get_paint_preset(definition)
			var base_col: Color = paint_preset.get("color", Color(0.055, 0.058, 0.065)) as Color
			VehicleMaterialLibrary.apply_paint(
				_car._body_mat,
				base_col,
				float(paint_preset.get("metallic", 0.78)),
				float(paint_preset.get("roughness", 0.14)),
				_last_wetness
			)
			VehicleMaterialLibrary.apply_glass_tint(_car._glass_mat, customization.window_tint_id, _last_wetness)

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
