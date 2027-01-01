extends Node3D

## AFTERLANE Phase 7 — Touch-Ready 3D Garage & Car Lab
## Launch standalone via F6 on res://scenes/development/car_lab/car_preview.tscn
## or directly from the in-game Racing HUD Settings Drawer -> GARAGE button.
##
## Features:
## - Real 3D preview of charger_rt_classic (or verified external GLB/GLTF via VehicleModelLoader)
## - Full persistent customization saved to user://afterlane_vehicle_customization.json
##   (paint, wheel style, rim finish, window tint, headlight style, license plate, accessories)
## - Preserves Car Lab inspection tools (Load V2, Prod Ref, diagnostics, hood/lights, spin, lighting)
## - Android-safe _input() touch orbit & pinch-zoom (ignores DEVICE_ID_EMULATION, handles ev.canceled)
## - Mobile-safe gl_compatibility studio lighting with UPDATE_ONCE ReflectionProbe
## - Zero global class_name (prevents any collision with production scripts).

const SOURCE_CAR_SCRIPT_PATH: String = "res://scripts/development/car_lab/charger_v2_drivable_car.gd"
const SOURCE_README_PATH: String = "res://scripts/development/car_lab/README.txt"
const PROD_REF_SCRIPT_PATH: String = "res://scripts/drivable_car.gd"
const RACING_MAIN_SCENE_PATH: String = "res://scenes/racing/racing_main.tscn"

const LIGHTING_PRESETS: Array[String] = [
	"Emerald Studio",
	"Studio Bright",
	"Warm Sunset",
	"Night Inspect"
]

# Camera orbit state
var _cam_pivot: Node3D
var _camera: Camera3D
var _cam_yaw: float = deg_to_rad(38.0)
var _cam_pitch: float = deg_to_rad(15.0)
var _cam_dist: float = 5.9
var _cam_pan: Vector3 = Vector3(0.0, 0.72, 0.0)
var _target_yaw: float = deg_to_rad(38.0)
var _target_pitch: float = deg_to_rad(15.0)
var _target_dist: float = 5.9
var _target_pan: Vector3 = Vector3(0.0, 0.72, 0.0)
var _auto_rotate: bool = true

# Pointer / Android touch input state
var _orbit_dragging: bool = false
var _pan_dragging: bool = false
var _active_touches: Dictionary = {}
var _prev_pinch_dist: float = 0.0
var _prev_pinch_mid: Vector2 = Vector2.ZERO

# Studio environment nodes
var _world_env: WorldEnvironment
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _key_light: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _rim_light: DirectionalLight3D
var _reflection_probe: ReflectionProbe
var _floor_mesh: MeshInstance3D
var _floor_mat: ShaderMaterial
var _light_preset_idx: int = 0

# Loaded vehicle & Garage state
var _registry: VehicleRegistry
var _active_def: VehicleDefinition
var _presentation: VehiclePresentation
var _customization: VehicleCustomization
var _car_holder: Node3D
var _car_instance: Node3D
var _active_source_path: String = ""
var _active_source_label: String = "NONE"
var _hood_supported: bool = false
var _hood_mode: String = "none"
var _hood_open_state: bool = false
var _hood_pivot_ref: Node3D
var _hood_tween: Tween
var _headlights_supported: bool = false
var _headlights_argc: int = 0
var _headlights_on_state: bool = false
var _last_missing_deps: Array[String] = []
var _last_diag: Dictionary = {}

# UI nodes
var _ui_layer: CanvasLayer
var _ui_visible: bool = true
var _panel_root: Control
var _info_panel: PanelContainer
var _garage_panel: PanelContainer
var _cam_bar: PanelContainer
var _blocking_controls: Array[Control] = []

var _status_label: Label
var _spec_label: Label
var _diag_label: RichTextLabel
var _missing_banner: PanelContainer
var _missing_banner_label: Label
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: float = 0.0

var _btn_hood: Button
var _btn_headlights: Button
var _btn_light_preset: Button
var _btn_turntable: Button
var _btn_toggle_ui: Button
var _btn_tab_garage: Button
var _btn_tab_lab: Button
var _garage_scroll: ScrollContainer
var _lab_box: VBoxContainer
var _plate_input: LineEdit
var _paint_buttons: Dictionary = {}
var _wheel_buttons: Dictionary = {}
var _rim_buttons: Dictionary = {}
var _tint_buttons: Dictionary = {}
var _hl_buttons: Dictionary = {}
var _plate_theme_buttons: Dictionary = {}
var _acc_buttons: Dictionary = {}
var _active_tab: String = "garage" # garage | lab

func _ready() -> void:
	_registry = VehicleRegistry.new()
	_registry.load_default_catalog()
	_active_def = _registry.get_default_vehicle()
	var vid: String = _active_def.vehicle_id if _active_def != null else VehicleRegistry.DEFAULT_VEHICLE_ID
	_customization = VehicleCustomization.load_for_vehicle(vid)

	_build_studio_environment()
	_build_camera_rig()
	_car_holder = Node3D.new()
	_car_holder.name = "CarHolder"
	add_child(_car_holder)

	_build_hud()
	_apply_lighting_preset(0)
	_load_garage_vehicle(_active_def)

func _build_studio_environment() -> void:
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_top_color = Color(0.08, 0.16, 0.12)
	_sky_mat.sky_horizon_color = Color(0.20, 0.30, 0.25)
	_sky_mat.ground_horizon_color = Color(0.12, 0.16, 0.14)
	_sky_mat.ground_bottom_color = Color(0.05, 0.07, 0.06)
	_sky_mat.sun_angle_max = 20.0

	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.70
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 1.08
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.fog_enabled = false

	_world_env = WorldEnvironment.new()
	_world_env.name = "StudioEnvironment"
	_world_env.environment = _env
	add_child(_world_env)

	# 3-point automotive showroom lighting rig (gl_compatibility safe)
	_key_light = DirectionalLight3D.new()
	_key_light.name = "KeyLight"
	_key_light.rotation_degrees = Vector3(-40.0, 38.0, 0.0)
	_key_light.light_color = Color(1.0, 0.98, 0.95)
	_key_light.light_energy = 1.45
	_key_light.shadow_enabled = true
	_key_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_key_light.directional_shadow_max_distance = 18.0
	add_child(_key_light)

	_fill_light = DirectionalLight3D.new()
	_fill_light.name = "FillLight"
	_fill_light.rotation_degrees = Vector3(-24.0, -135.0, 0.0)
	_fill_light.light_color = Color(0.76, 0.92, 0.86)
	_fill_light.light_energy = 0.62
	_fill_light.shadow_enabled = false
	add_child(_fill_light)

	_rim_light = DirectionalLight3D.new()
	_rim_light.name = "RimLight"
	_rim_light.rotation_degrees = Vector3(-20.0, 158.0, 0.0)
	_rim_light.light_color = Color(0.88, 1.0, 0.94)
	_rim_light.light_energy = 0.88
	_rim_light.shadow_enabled = false
	add_child(_rim_light)

	# Controlled UPDATE_ONCE ReflectionProbe for crisp automotive clearcoat without per-frame mobile cost
	_reflection_probe = ReflectionProbe.new()
	_reflection_probe.name = "GarageReflectionProbe"
	_reflection_probe.position = Vector3(0.0, 1.4, 0.0)
	_reflection_probe.size = Vector3(14.0, 7.0, 14.0)
	_reflection_probe.box_projection = false
	_reflection_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	_reflection_probe.intensity = 0.90
	_reflection_probe.max_distance = 24.0
	add_child(_reflection_probe)

	# Showroom turntable floor shader (0 texture samplers, ES 3.0 safe)
	var plane := PlaneMesh.new()
	plane.size = Vector2(72.0, 72.0)

	var sh := Shader.new()
	sh.code = """shader_type spatial;
uniform vec4 base_color : source_color = vec4(0.11, 0.14, 0.13, 1.0);
uniform vec4 ring_color : source_color = vec4(0.22, 0.72, 0.42, 1.0);
uniform vec4 grid_color : source_color = vec4(0.22, 0.28, 0.26, 1.0);
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float grid_line(float coord, float step_m, float width_m) {
	float d = abs(fract(coord / step_m - 0.5) - 0.5) * step_m;
	return 1.0 - smoothstep(width_m * 0.4, width_m, d);
}

void fragment() {
	float dist = length(world_pos.xz);
	float fade = 1.0 - smoothstep(9.0, 32.0, dist);
	float major_g = max(grid_line(world_pos.x, 1.0, 0.018), grid_line(world_pos.z, 1.0, 0.018)) * 0.55;
	float ring1 = 1.0 - smoothstep(0.02, 0.055, abs(dist - 3.35));
	float ring2 = (1.0 - smoothstep(0.015, 0.04, abs(dist - 3.65))) * 0.45;
	vec3 col = base_color.rgb;
	col = mix(col, grid_color.rgb, major_g * fade);
	col = mix(col, ring_color.rgb, clamp(ring1 * 0.85 + ring2, 0.0, 1.0));
	ALBEDO = col;
	ROUGHNESS = mix(0.68, 0.34, smoothstep(4.2, 0.0, dist));
	METALLIC = 0.18;
}
"""
	_floor_mat = ShaderMaterial.new()
	_floor_mat.shader = sh

	_floor_mesh = MeshInstance3D.new()
	_floor_mesh.name = "StudioGroundPlane"
	_floor_mesh.mesh = plane
	_floor_mesh.material_override = _floor_mat
	_floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_floor_mesh)

func _build_camera_rig() -> void:
	_cam_pivot = Node3D.new()
	_cam_pivot.name = "OrbitCameraPivot"
	add_child(_cam_pivot)

	_camera = Camera3D.new()
	_camera.name = "PreviewCamera"
	_camera.fov = 42.0
	_camera.near = 0.08
	_camera.far = 180.0
	_camera.current = true
	_cam_pivot.add_child(_camera)
	_apply_camera_transform()

func _apply_camera_transform() -> void:
	if _cam_pivot == null or _camera == null:
		return
	_cam_pivot.position = _cam_pan
	_cam_pivot.rotation = Vector3(-_cam_pitch, _cam_yaw, 0.0)
	_camera.position = Vector3(0.0, 0.0, _cam_dist)

func _process(delta: float) -> void:
	var dt: float = clampf(delta, 0.0, 0.1)
	if _toast_timer > 0.0:
		_toast_timer -= dt
		if _toast_timer <= 0.0 and _toast_panel != null:
			_toast_panel.visible = false
	if _auto_rotate and not _orbit_dragging and _active_touches.is_empty():
		_target_yaw += dt * 0.24
	var t: float = 1.0 - exp(-10.0 * dt)
	_cam_yaw = lerpf(_cam_yaw, _target_yaw, t)
	_cam_pitch = lerpf(_cam_pitch, _target_pitch, t)
	_cam_dist = lerpf(_cam_dist, _target_dist, t)
	_cam_pan = _cam_pan.lerp(_target_pan, t)
	_apply_camera_transform()

func _is_point_on_ui(pos: Vector2) -> bool:
	if not _ui_visible:
		return _btn_toggle_ui != null and _btn_toggle_ui.get_global_rect().has_point(pos)
	for ctrl in _blocking_controls:
		if ctrl != null and is_instance_valid(ctrl) and ctrl.is_visible_in_tree():
			if ctrl.get_global_rect().has_point(pos):
				return true
	return false

func _input(event: InputEvent) -> void:
	# Android-reliable screen touch & drag routing (ignore synthesized mouse emulation).
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if st.canceled:
			_active_touches.erase(st.index)
			return
		if st.pressed:
			if not _is_point_on_ui(st.position):
				_active_touches[st.index] = st.position
				if _active_touches.size() == 2:
					var pts: Array = _active_touches.values()
					_prev_pinch_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
					_prev_pinch_mid = ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5
		else:
			_active_touches.erase(st.index)
		return
	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.device == InputEvent.DEVICE_ID_EMULATION or not _active_touches.has(sd.index):
			return
		_active_touches[sd.index] = sd.position
		if _active_touches.size() == 1:
			_auto_rotate = false
			_sync_turntable_button()
			_target_yaw -= sd.relative.x * 0.0082
			_target_pitch = clampf(_target_pitch + sd.relative.y * 0.0068, deg_to_rad(-2.0), deg_to_rad(84.0))
		elif _active_touches.size() >= 2:
			var pts2: Array = _active_touches.values()
			var p0: Vector2 = pts2[0]
			var p1: Vector2 = pts2[1]
			var d: float = p0.distance_to(p1)
			var mid: Vector2 = (p0 + p1) * 0.5
			if _prev_pinch_dist > 2.0:
				_zoom_by((_prev_pinch_dist - d) * 0.016)
				_pan_by_screen_delta(mid - _prev_pinch_mid)
			_prev_pinch_dist = d
			_prev_pinch_mid = mid

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_by(-0.6)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_by(0.6)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and mb.shift_pressed:
				_pan_dragging = true
				_orbit_dragging = false
			else:
				_orbit_dragging = mb.pressed
				if mb.pressed:
					_auto_rotate = false
					_sync_turntable_button()
				else:
					_pan_dragging = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_pan_dragging = mb.pressed
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if _orbit_dragging:
			_target_yaw -= mm.relative.x * 0.0085
			_target_pitch = clampf(_target_pitch + mm.relative.y * 0.0072, deg_to_rad(-2.0), deg_to_rad(84.0))
		elif _pan_dragging:
			_pan_by_screen_delta(mm.relative)
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and (_plate_input == null or not _plate_input.has_focus()):
			_handle_shortcut(ke.keycode)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_active_touches.clear()
		_orbit_dragging = false
		_pan_dragging = false

func _handle_shortcut(keycode: int) -> void:
	match keycode:
		KEY_1: _set_camera_preset("hero")
		KEY_2: _set_camera_preset("front")
		KEY_3: _set_camera_preset("rear")
		KEY_4: _set_camera_preset("wheel")
		KEY_5: _set_camera_preset("interior")
		KEY_6: _set_camera_preset("top")
		KEY_R: _set_camera_preset("hero")
		KEY_H: _on_toggle_hood()
		KEY_L: _on_toggle_headlights()
		KEY_G: _on_cycle_lighting()
		KEY_T: _on_toggle_turntable()
		KEY_EQUAL, KEY_KP_ADD, KEY_PLUS: _zoom_by(-0.6)
		KEY_MINUS, KEY_KP_SUBTRACT: _zoom_by(0.6)
		KEY_TAB, KEY_U: _on_toggle_ui()

func _zoom_by(delta_dist: float) -> void:
	_target_dist = clampf(_target_dist + delta_dist, 1.3, 14.0)

func _pan_by_screen_delta(rel: Vector2) -> void:
	if _camera == null:
		return
	var scale_f: float = _target_dist * 0.0014
	var right_v: Vector3 = _camera.global_transform.basis.x
	var up_v: Vector3 = _camera.global_transform.basis.y
	_target_pan -= right_v * rel.x * scale_f
	_target_pan += up_v * rel.y * scale_f
	_target_pan.y = clampf(_target_pan.y, 0.15, 3.2)
	_target_pan.x = clampf(_target_pan.x, -3.5, 3.5)
	_target_pan.z = clampf(_target_pan.z, -3.5, 3.5)

func _set_camera_preset(preset: String) -> void:
	_auto_rotate = false
	_sync_turntable_button()
	var center_y: float = float(_last_diag.get("center_y", 0.72))
	var span: float = maxf(3.8, float(_last_diag.get("length", 4.9)))
	var base_dist: float = clampf(span * 1.18, 4.8, 8.6)
	_target_pan = Vector3(0.0, center_y, 0.0)
	match preset:
		"hero":
			_target_yaw = deg_to_rad(38.0)
			_target_pitch = deg_to_rad(15.0)
			_target_dist = base_dist
		"front":
			_target_yaw = deg_to_rad(180.0)
			_target_pitch = deg_to_rad(7.0)
			_target_dist = base_dist * 0.88
		"rear":
			_target_yaw = 0.0
			_target_pitch = deg_to_rad(10.0)
			_target_dist = base_dist * 0.88
		"wheel":
			_target_pan = Vector3(-0.88, 0.38, -1.42)
			_target_yaw = deg_to_rad(-112.0)
			_target_pitch = deg_to_rad(6.0)
			_target_dist = 2.05
		"interior":
			_target_pan = Vector3(-0.28, 0.96, 0.08)
			_target_yaw = deg_to_rad(-16.0)
			_target_pitch = deg_to_rad(12.0)
			_target_dist = 1.65
		"top":
			_target_yaw = 0.0
			_target_pitch = deg_to_rad(82.0)
			_target_dist = base_dist * 1.15

func _clear_loaded_car() -> void:
	if _hood_tween != null:
		_hood_tween.kill()
		_hood_tween = null
	_hood_pivot_ref = null
	_hood_supported = false
	_hood_mode = "none"
	_hood_open_state = false
	_headlights_supported = false
	_headlights_argc = 0
	_headlights_on_state = false
	if _presentation != null:
		_presentation.queue_free()
		_presentation = null
	if _car_instance != null:
		if is_instance_valid(_car_instance):
			_car_instance.queue_free()
		_car_instance = null
	_car_holder.position = Vector3.ZERO
	_active_source_path = ""
	_active_source_label = "NONE"
	_last_missing_deps.clear()
	_last_diag.clear()

func _load_garage_vehicle(defn: VehicleDefinition) -> void:
	_clear_loaded_car()
	_active_def = defn
	if defn == null:
		_load_vehicle_from_path(PROD_REF_SCRIPT_PATH, "CHARGER R/T CLASSIC", true)
		return
	_customization = VehicleCustomization.load_for_vehicle(defn.vehicle_id)
	var spath: String = defn.vehicle_script_path if not defn.vehicle_script_path.is_empty() else PROD_REF_SCRIPT_PATH
	_load_vehicle_from_path(spath, defn.display_name.to_upper(), true)

func _scan_script_dependencies(script_path: String) -> Array[String]:
	var missing: Array[String] = []
	if not FileAccess.file_exists(script_path):
		missing.append("Missing source file: " + script_path)
		return missing
	var fa := FileAccess.open(script_path, FileAccess.READ)
	if fa == null:
		missing.append("Cannot open source file: " + script_path)
		return missing
	var src: String = fa.get_as_text()
	fa.close()
	if script_path != PROD_REF_SCRIPT_PATH:
		var rx_cls := RegEx.new()
		if rx_cls.compile("(?m)^\\s*class_name\\s+DrivableCar\\b") == OK and rx_cls.search(src) != null:
			missing.append("Duplicate global class_name 'DrivableCar' (remove or rename in dev copy)")
	return missing

func _load_vehicle_from_path(script_path: String, label: String, is_garage_ref: bool) -> void:
	_clear_loaded_car()
	_active_source_path = script_path
	_active_source_label = label

	if not ResourceLoader.exists(script_path) and not FileAccess.file_exists(script_path):
		_last_missing_deps.append("Missing source script: " + script_path)
		_update_missing_banner(true, is_garage_ref)
		_update_controls_state()
		_render_diagnostics()
		return

	_last_missing_deps = _scan_script_dependencies(script_path)
	for d in _last_missing_deps:
		if d.find("Duplicate global class_name") != -1:
			_update_missing_banner(true, is_garage_ref)
			_update_controls_state()
			_render_diagnostics()
			return

	var res: Resource = load(script_path)
	if res == null or not (res is GDScript):
		_last_missing_deps.append("Failed to load GDScript: " + script_path)
		_update_missing_banner(true, is_garage_ref)
		_update_controls_state()
		_render_diagnostics()
		return

	var gd := res as GDScript
	if not gd.can_instantiate():
		_last_missing_deps.append("Script cannot instantiate: " + script_path)
		_update_missing_banner(true, is_garage_ref)
		_update_controls_state()
		_render_diagnostics()
		return

	var obj: Object = gd.new()
	if obj == null or not (obj is Node3D):
		if obj != null:
			obj.free()
		_last_missing_deps.append("Script root is not Node3D: " + script_path)
		_update_missing_banner(true, is_garage_ref)
		_update_controls_state()
		_render_diagnostics()
		return

	_car_instance = obj as Node3D
	_car_instance.name = "LoadedVehicle"
	_car_holder.add_child(_car_instance)
	call_deferred("_post_load_inspect", is_garage_ref)

func _post_load_inspect(is_garage_ref: bool) -> void:
	if _car_instance == null or not is_instance_valid(_car_instance):
		return
	if _collect_mesh_instances(_car_instance).is_empty() and _car_instance.has_method("_build_visual_car"):
		_car_instance.call("_build_visual_car")
	_car_instance.set_physics_process(false)

	# Bind VehiclePresentation so real customization & external GLB model pipeline work live!
	if is_garage_ref and _active_def != null:
		_presentation = VehiclePresentation.new()
		_presentation.name = "GaragePresentation"
		add_child(_presentation)
		_presentation.bind_car(_car_instance, _active_def, true)
		_presentation.apply_customization(_customization)

	_detect_car_features()
	_last_diag = _compute_model_diagnostics(_car_instance)
	if _last_diag.has("min_y"):
		_car_holder.position.y = -float(_last_diag["min_y"])
	_refresh_reflection_probe()
	_set_camera_preset("hero")
	_auto_rotate = true
	_sync_turntable_button()
	_update_missing_banner(false, is_garage_ref)
	_update_controls_state()
	_sync_garage_buttons()
	_render_diagnostics()

func _refresh_reflection_probe() -> void:
	if _reflection_probe != null:
		_reflection_probe.update_mode = ReflectionProbe.UPDATE_ONCE

func _detect_car_features() -> void:
	_hood_supported = false
	_hood_mode = "none"
	_hood_pivot_ref = null
	_headlights_supported = false
	_headlights_argc = 0
	if _car_instance == null:
		return
	var method_argc: Dictionary = {}
	for m in _car_instance.get_method_list():
		if typeof(m) == TYPE_DICTIONARY:
			var d: Dictionary = m
			method_argc[str(d.get("name", ""))] = (d.get("args", []) as Array).size()
	if method_argc.has("toggle_hood"):
		_hood_supported = true
		_hood_mode = "method_toggle"
	elif method_argc.has("set_hood_open"):
		_hood_supported = true
		_hood_mode = "method_bool"
	else:
		var pivot := _find_node_by_name_fragment(_car_instance, "hood")
		if pivot is Node3D:
			_hood_pivot_ref = pivot as Node3D
			_hood_supported = true
			_hood_mode = "pivot"
	if method_argc.has("toggle_headlights"):
		_headlights_supported = true
		_headlights_argc = int(method_argc["toggle_headlights"])

func _find_node_by_name_fragment(root: Node, frag: String) -> Node:
	var target: String = frag.to_lower()
	for child in root.get_children():
		var cn: String = str(child.name).to_lower()
		if cn.find(target) != -1 and (cn.find("pivot") != -1 or cn.find("hinge") != -1):
			return child
		var deeper := _find_node_by_name_fragment(child, frag)
		if deeper != null:
			return deeper
	return null

func _collect_mesh_instances(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	_walk_meshes(root, out)
	return out

func _walk_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out.append(node as MeshInstance3D)
	for child in node.get_children():
		_walk_meshes(child, out)

func _compute_model_diagnostics(root: Node3D) -> Dictionary:
	var meshes: Array[MeshInstance3D] = _collect_mesh_instances(root)
	var total_tris: int = 0
	var unique_mats: Dictionary = {}
	var root_inv: Transform3D = root.global_transform.affine_inverse()
	var has_aabb: bool = false
	var combined := AABB()
	for mi in meshes:
		total_tris += VehicleModelLoader.count_mesh_triangles(mi.mesh)
		if mi.material_override != null:
			unique_mats[mi.material_override] = true
		var nlow: String = str(mi.name).to_lower()
		if not mi.visible or nlow.find("halo") != -1 or nlow.find("cone") != -1:
			continue
		var taabb: AABB = _transform_aabb(mi.mesh.get_aabb(), root_inv * mi.global_transform)
		if not has_aabb:
			combined = taabb
			has_aabb = true
		else:
			combined = combined.merge(taabb)
	var sz: Vector3 = combined.size if has_aabb else Vector3.ZERO
	return {
		"mesh_count": meshes.size(),
		"tri_count": total_tris,
		"material_count": unique_mats.size(),
		"width": sz.x,
		"height": sz.y,
		"length": sz.z,
		"min_y": combined.position.y if has_aabb else 0.0,
		"center_y": (combined.position.y + combined.end.y) * 0.5 if has_aabb else 0.72
	}

func _transform_aabb(aabb: AABB, xf: Transform3D) -> AABB:
	var p: Vector3 = aabb.position
	var s: Vector3 = aabb.size
	var corners: Array[Vector3] = [
		p,
		p + Vector3(s.x, 0.0, 0.0),
		p + Vector3(0.0, s.y, 0.0),
		p + Vector3(0.0, 0.0, s.z),
		p + Vector3(s.x, s.y, 0.0),
		p + Vector3(s.x, 0.0, s.z),
		p + Vector3(0.0, s.y, s.z),
		p + s
	]
	var out := AABB(xf * corners[0], Vector3.ZERO)
	for i in range(1, corners.size()):
		out = out.expand(xf * corners[i])
	return out

func _apply_lighting_preset(idx: int) -> void:
	_light_preset_idx = posmod(idx, LIGHTING_PRESETS.size())
	match _light_preset_idx:
		0: # Emerald Studio (AFTERLANE signature green-dominant garage)
			_sky_mat.sky_top_color = Color(0.07, 0.16, 0.12)
			_sky_mat.sky_horizon_color = Color(0.20, 0.34, 0.27)
			_sky_mat.ground_horizon_color = Color(0.11, 0.16, 0.14)
			_sky_mat.ground_bottom_color = Color(0.05, 0.07, 0.06)
			_env.ambient_light_energy = 0.72
			_env.tonemap_exposure = 1.10
			_key_light.rotation_degrees = Vector3(-40.0, 38.0, 0.0)
			_key_light.light_color = Color(1.0, 0.98, 0.94)
			_key_light.light_energy = 1.48
			_fill_light.light_color = Color(0.76, 0.94, 0.86)
			_fill_light.light_energy = 0.65
			_rim_light.light_color = Color(0.84, 1.0, 0.92)
			_rim_light.light_energy = 0.92
			_floor_mat.set_shader_parameter("base_color", Color(0.10, 0.13, 0.12))
			_floor_mat.set_shader_parameter("ring_color", Color(0.20, 0.76, 0.44))
		1: # Studio Bright
			_sky_mat.sky_top_color = Color(0.74, 0.79, 0.82)
			_sky_mat.sky_horizon_color = Color(0.85, 0.88, 0.90)
			_sky_mat.ground_horizon_color = Color(0.74, 0.78, 0.76)
			_sky_mat.ground_bottom_color = Color(0.45, 0.48, 0.47)
			_env.ambient_light_energy = 0.68
			_env.tonemap_exposure = 1.04
			_key_light.rotation_degrees = Vector3(-44.0, 34.0, 0.0)
			_key_light.light_color = Color(1.0, 0.98, 0.95)
			_key_light.light_energy = 1.38
			_fill_light.light_color = Color(0.84, 0.92, 0.98)
			_fill_light.light_energy = 0.56
			_rim_light.light_color = Color(0.94, 0.98, 1.0)
			_rim_light.light_energy = 0.72
			_floor_mat.set_shader_parameter("base_color", Color(0.32, 0.35, 0.34))
			_floor_mat.set_shader_parameter("ring_color", Color(0.16, 0.62, 0.34))
		2: # Warm Sunset
			_sky_mat.sky_top_color = Color(0.26, 0.32, 0.46)
			_sky_mat.sky_horizon_color = Color(0.92, 0.60, 0.38)
			_sky_mat.ground_horizon_color = Color(0.50, 0.34, 0.26)
			_sky_mat.ground_bottom_color = Color(0.16, 0.14, 0.14)
			_env.ambient_light_energy = 0.52
			_env.tonemap_exposure = 1.08
			_key_light.rotation_degrees = Vector3(-16.0, 62.0, 0.0)
			_key_light.light_color = Color(1.0, 0.72, 0.46)
			_key_light.light_energy = 1.65
			_fill_light.light_color = Color(0.56, 0.68, 0.92)
			_fill_light.light_energy = 0.42
			_rim_light.light_color = Color(1.0, 0.84, 0.66)
			_rim_light.light_energy = 0.85
			_floor_mat.set_shader_parameter("base_color", Color(0.20, 0.18, 0.17))
			_floor_mat.set_shader_parameter("ring_color", Color(0.92, 0.62, 0.28))
		3: # Night Inspect
			_sky_mat.sky_top_color = Color(0.03, 0.05, 0.06)
			_sky_mat.sky_horizon_color = Color(0.07, 0.12, 0.12)
			_sky_mat.ground_horizon_color = Color(0.04, 0.07, 0.07)
			_sky_mat.ground_bottom_color = Color(0.02, 0.03, 0.03)
			_env.ambient_light_energy = 0.26
			_env.tonemap_exposure = 1.15
			_key_light.rotation_degrees = Vector3(-48.0, 22.0, 0.0)
			_key_light.light_color = Color(0.74, 0.84, 0.96)
			_key_light.light_energy = 0.70
			_fill_light.light_color = Color(0.28, 0.44, 0.42)
			_fill_light.light_energy = 0.26
			_rim_light.light_color = Color(0.68, 0.92, 0.84)
			_rim_light.light_energy = 1.05
			_floor_mat.set_shader_parameter("base_color", Color(0.07, 0.09, 0.09))
			_floor_mat.set_shader_parameter("ring_color", Color(0.24, 0.88, 0.56))
	if _btn_light_preset != null:
		_btn_light_preset.text = "Light: %s" % LIGHTING_PRESETS[_light_preset_idx]
	if _car_instance != null and _car_instance.has_method("set_day_factor"):
		var day_f: float = 0.72 if _light_preset_idx == 0 else (1.0 if _light_preset_idx == 1 else (0.50 if _light_preset_idx == 2 else 0.05))
		_car_instance.call("set_day_factor", day_f)
	_refresh_reflection_probe()

func _on_toggle_hood() -> void:
	if not _hood_supported or _car_instance == null:
		return
	match _hood_mode:
		"method_toggle":
			var res = _car_instance.call("toggle_hood")
			_hood_open_state = bool(res) if typeof(res) == TYPE_BOOL else (not _hood_open_state)
		"method_bool":
			_hood_open_state = not _hood_open_state
			_car_instance.call("set_hood_open", _hood_open_state)
		"pivot":
			if _hood_pivot_ref != null:
				_hood_open_state = not _hood_open_state
				if _hood_tween != null:
					_hood_tween.kill()
				_hood_tween = create_tween()
				_hood_tween.tween_property(_hood_pivot_ref, "rotation:x", deg_to_rad(56.0) if _hood_open_state else 0.0, 0.4)
	_update_controls_state()

func _on_toggle_headlights() -> void:
	if not _headlights_supported or _car_instance == null:
		return
	var res = _car_instance.call("toggle_headlights", true) if _headlights_argc >= 1 else _car_instance.call("toggle_headlights")
	_headlights_on_state = bool(res) if typeof(res) == TYPE_BOOL else (not _headlights_on_state)
	_update_controls_state()

func _on_cycle_lighting() -> void:
	_apply_lighting_preset(_light_preset_idx + 1)

func _on_toggle_turntable() -> void:
	_auto_rotate = not _auto_rotate
	_sync_turntable_button()

func _sync_turntable_button() -> void:
	if _btn_turntable != null:
		_btn_turntable.text = "Spin: ON" if _auto_rotate else "Spin: OFF"

func _on_toggle_ui() -> void:
	_ui_visible = not _ui_visible
	if _panel_root != null:
		_panel_root.visible = _ui_visible
	if _btn_toggle_ui != null:
		_btn_toggle_ui.text = "Hide UI" if _ui_visible else "Show UI"

func _on_apply_save_pressed() -> void:
	if _plate_input != null:
		_customization.plate_text = VehicleCustomization.sanitize_plate_text(_plate_input.text)
		_plate_input.text = _customization.plate_text
	if _presentation != null:
		_presentation.apply_customization(_customization)
	var ok: bool = _customization.save()
	_show_toast("Customization saved!" if ok else "Failed to save customization", 2.0)

func _on_reset_customization_pressed() -> void:
	_customization.reset_defaults()
	if _plate_input != null:
		_plate_input.text = _customization.plate_text
	if _presentation != null:
		_presentation.apply_customization(_customization)
	_sync_garage_buttons()
	_show_toast("Defaults restored (tap APPLY to save)", 2.0)

func _on_back_to_race_pressed() -> void:
	if ResourceLoader.exists(RACING_MAIN_SCENE_PATH):
		get_tree().change_scene_to_file(RACING_MAIN_SCENE_PATH)
	else:
		_show_toast("Racing scene not found", 2.0)

func _apply_live_preview() -> void:
	if _presentation != null:
		_presentation.apply_customization(_customization)
	_sync_garage_buttons()

func _show_toast(msg: String, dur: float = 2.0) -> void:
	if _toast_panel == null or _toast_label == null:
		return
	_toast_label.text = msg
	_toast_panel.visible = true
	_toast_timer = dur

func _make_panel_style(accent: Color = Color(0.24, 0.78, 0.44, 0.72), bg: Color = Color(0.05, 0.08, 0.07, 0.88)) -> StyleBoxFlat:
	var ps := StyleBoxFlat.new()
	ps.bg_color = bg
	ps.border_color = accent
	ps.set_border_width_all(1)
	ps.set_corner_radius_all(10)
	ps.set_content_margin_all(10)
	return ps

func _make_btn(txt: String, min_sz: Vector2 = Vector2(0, 48), accent: bool = false) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = min_sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 11)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.11, 0.34, 0.20, 0.94) if accent else Color(0.08, 0.12, 0.11, 0.92)
	st.border_color = Color(0.26, 0.86, 0.48, 0.85) if accent else Color(0.45, 0.56, 0.52, 0.40)
	st.set_border_width_all(1)
	st.set_corner_radius_all(7)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_color_override("font_color", Color(0.95, 0.98, 0.96))
	return b

func _build_hud() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "CarLabGarageHUD"
	add_child(_ui_layer)

	var top_bar := HBoxContainer.new()
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 0.0
	top_bar.offset_left = 14
	top_bar.offset_top = 12
	top_bar.offset_right = 330
	top_bar.offset_bottom = 60
	top_bar.add_theme_constant_override("separation", 8)
	_ui_layer.add_child(top_bar)

	var back_btn := _make_btn("< DRIVE", Vector2(96, 48), true)
	back_btn.pressed.connect(_on_back_to_race_pressed)
	top_bar.add_child(back_btn)

	_btn_toggle_ui = _make_btn("Hide UI", Vector2(88, 48), false)
	_btn_toggle_ui.pressed.connect(_on_toggle_ui)
	top_bar.add_child(_btn_toggle_ui)

	_blocking_controls.append(back_btn)
	_blocking_controls.append(_btn_toggle_ui)

	_panel_root = Control.new()
	_panel_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_panel_root)

	# Left vehicle info & quick controls card
	_info_panel = PanelContainer.new()
	_info_panel.offset_left = 14
	_info_panel.offset_top = 68
	_info_panel.offset_right = 286
	_info_panel.offset_bottom = 352
	_info_panel.add_theme_stylebox_override("panel", _make_panel_style())
	_panel_root.add_child(_info_panel)
	_blocking_controls.append(_info_panel)

	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 6)
	_info_panel.add_child(iv)

	var brand := Label.new()
	brand.text = "AFTERLANE GARAGE"
	brand.add_theme_font_size_override("font_size", 15)
	brand.add_theme_color_override("font_color", Color(0.28, 0.88, 0.50))
	iv.add_child(brand)

	_status_label = Label.new()
	_status_label.text = "Charger R/T Classic"
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", Color(0.96, 0.98, 0.97))
	iv.add_child(_status_label)

	_spec_label = Label.new()
	_spec_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_spec_label.add_theme_font_size_override("font_size", 11)
	_spec_label.add_theme_color_override("font_color", Color(0.76, 0.86, 0.82))
	if _active_def != null:
		_spec_label.text = "Class: %s  |  Drivetrain: %s\nTop Speed: %d km/h  |  %d-Speed\nModel: Procedural 1970 Charger R/T" % [
			_active_def.get_class_label(),
			_active_def.get_drivetrain_label(),
			int(roundf(_active_def.max_speed_asphalt_ms * 3.6)),
			_active_def.gear_ratios.size()
		]
	iv.add_child(_spec_label)

	var q_grid := GridContainer.new()
	q_grid.columns = 2
	q_grid.add_theme_constant_override("h_separation", 6)
	q_grid.add_theme_constant_override("v_separation", 6)
	iv.add_child(q_grid)

	_btn_hood = _make_btn("Hood", Vector2(122, 48))
	_btn_hood.pressed.connect(_on_toggle_hood)
	q_grid.add_child(_btn_hood)

	_btn_headlights = _make_btn("Lights", Vector2(122, 48))
	_btn_headlights.pressed.connect(_on_toggle_headlights)
	q_grid.add_child(_btn_headlights)

	_btn_light_preset = _make_btn("Light: Emerald", Vector2(122, 48))
	_btn_light_preset.pressed.connect(_on_cycle_lighting)
	q_grid.add_child(_btn_light_preset)

	_btn_turntable = _make_btn("Spin: ON", Vector2(122, 48))
	_btn_turntable.pressed.connect(_on_toggle_turntable)
	q_grid.add_child(_btn_turntable)

	# Right-side Garage Customization & Car Lab panel
	_garage_panel = PanelContainer.new()
	_garage_panel.anchor_left = 1.0
	_garage_panel.anchor_right = 1.0
	_garage_panel.anchor_top = 0.0
	_garage_panel.anchor_bottom = 1.0
	_garage_panel.offset_left = -324
	_garage_panel.offset_right = -14
	_garage_panel.offset_top = 12
	_garage_panel.offset_bottom = -82
	_garage_panel.add_theme_stylebox_override("panel", _make_panel_style())
	_panel_root.add_child(_garage_panel)
	_blocking_controls.append(_garage_panel)

	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 8)
	_garage_panel.add_child(gv)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	gv.add_child(tabs)
	_btn_tab_garage = _make_btn("CUSTOMIZE", Vector2(0, 48), true)
	_btn_tab_garage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_tab_garage.pressed.connect(func() -> void: _switch_tab("garage"))
	tabs.add_child(_btn_tab_garage)
	_btn_tab_lab = _make_btn("CAR LAB", Vector2(0, 48), false)
	_btn_tab_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_tab_lab.pressed.connect(func() -> void: _switch_tab("lab"))
	tabs.add_child(_btn_tab_lab)

	# Tab 1: Customization ScrollContainer
	_garage_scroll = ScrollContainer.new()
	_garage_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_garage_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	gv.add_child(_garage_scroll)

	var cv := VBoxContainer.new()
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_theme_constant_override("separation", 8)
	_garage_scroll.add_child(cv)

	_add_section_label(cv, "BODY PAINT")
	var paint_grid := GridContainer.new()
	paint_grid.columns = 2
	paint_grid.add_theme_constant_override("h_separation", 6)
	paint_grid.add_theme_constant_override("v_separation", 6)
	cv.add_child(paint_grid)
	for p in VehicleCustomization.get_available_paints(_active_def):
		var pid: String = str(p["id"])
		var b := _make_btn(str(p.get("name", pid)), Vector2(130, 48))
		var pcol: Color = p.get("color", Color.WHITE) as Color
		var st := b.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
		st.border_color = pcol
		st.border_width_left = 8
		b.add_theme_stylebox_override("normal", st)
		b.pressed.connect(func() -> void:
			_customization.paint_id = pid
			_apply_live_preview()
		)
		paint_grid.add_child(b)
		_paint_buttons[pid] = b

	_add_section_label(cv, "WHEEL STYLE")
	_build_option_grid(cv, VehicleCustomization.WHEEL_STYLES, _wheel_buttons, func(oid: String) -> void:
		_customization.wheel_style_id = oid
		_apply_live_preview()
	)

	_add_section_label(cv, "RIM COLOR")
	_build_option_grid(cv, VehicleCustomization.RIM_COLORS, _rim_buttons, func(oid: String) -> void:
		_customization.rim_color_id = oid
		_apply_live_preview()
	)

	_add_section_label(cv, "WINDOW TINT")
	_build_option_grid(cv, VehicleCustomization.WINDOW_TINTS, _tint_buttons, func(oid: String) -> void:
		_customization.window_tint_id = oid
		_apply_live_preview()
	)

	_add_section_label(cv, "HEADLIGHT APPEARANCE")
	_build_option_grid(cv, VehicleCustomization.HEADLIGHT_STYLES, _hl_buttons, func(oid: String) -> void:
		_customization.headlight_style_id = oid
		_apply_live_preview()
	)

	_add_section_label(cv, "LICENSE PLATE")
	_plate_input = LineEdit.new()
	_plate_input.max_length = VehicleCustomization.MAX_PLATE_LEN
	_plate_input.text = _customization.plate_text
	_plate_input.placeholder_text = "AFTRLN"
	_plate_input.custom_minimum_size = Vector2(0, 48)
	_plate_input.text_changed.connect(func(new_t: String) -> void:
		_customization.plate_text = VehicleCustomization.sanitize_plate_text(new_t)
		if _presentation != null:
			_presentation.apply_customization(_customization)
	)
	cv.add_child(_plate_input)
	_build_option_grid(cv, VehicleCustomization.PLATE_THEMES, _plate_theme_buttons, func(oid: String) -> void:
		_customization.plate_theme_id = oid
		_apply_live_preview()
	)

	_add_section_label(cv, "VISUAL ACCESSORIES")
	_build_option_grid(cv, VehicleCustomization.ACCESSORY_DEFS, _acc_buttons, func(aid: String) -> void:
		var next_v: bool = not _customization.is_accessory_enabled(aid)
		_customization.set_accessory_enabled(aid, next_v)
		_apply_live_preview()
	)

	# Tab 2: Original Car Lab Diagnostics
	_lab_box = VBoxContainer.new()
	_lab_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lab_box.visible = false
	_lab_box.add_theme_constant_override("separation", 6)
	gv.add_child(_lab_box)

	var src_row := HBoxContainer.new()
	src_row.add_theme_constant_override("separation", 6)
	_lab_box.add_child(src_row)
	var b_v2 := _make_btn("Load V2", Vector2(0, 48))
	b_v2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_v2.pressed.connect(func() -> void: _load_vehicle_from_path(SOURCE_CAR_SCRIPT_PATH, "CHARGER V2 SOURCE", false))
	src_row.add_child(b_v2)
	var b_prod := _make_btn("Charger R/T", Vector2(0, 48), true)
	b_prod.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_prod.pressed.connect(func() -> void: _load_garage_vehicle(_active_def))
	src_row.add_child(b_prod)

	_diag_label = RichTextLabel.new()
	_diag_label.bbcode_enabled = true
	_diag_label.scroll_active = true
	_diag_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_diag_label.add_theme_font_size_override("normal_font_size", 11)
	_lab_box.add_child(_diag_label)

	# Footer Apply / Reset row
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	gv.add_child(foot)
	var btn_reset := _make_btn("RESET", Vector2(88, 48))
	btn_reset.pressed.connect(_on_reset_customization_pressed)
	foot.add_child(btn_reset)
	var btn_save := _make_btn("APPLY & SAVE", Vector2(0, 48), true)
	btn_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_save.pressed.connect(_on_apply_save_pressed)
	foot.add_child(btn_save)

	# Bottom camera preset bar
	_cam_bar = PanelContainer.new()
	_cam_bar.anchor_left = 0.5
	_cam_bar.anchor_right = 0.5
	_cam_bar.anchor_top = 1.0
	_cam_bar.anchor_bottom = 1.0
	_cam_bar.offset_left = -286
	_cam_bar.offset_right = 286
	_cam_bar.offset_top = -70
	_cam_bar.offset_bottom = -12
	_cam_bar.add_theme_stylebox_override("panel", _make_panel_style())
	_panel_root.add_child(_cam_bar)
	_blocking_controls.append(_cam_bar)

	var cam_hbox := HBoxContainer.new()
	cam_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	cam_hbox.add_theme_constant_override("separation", 6)
	_cam_bar.add_child(cam_hbox)
	for pair in [["3/4", "hero"], ["Front", "front"], ["Rear", "rear"], ["Wheel", "wheel"], ["Interior", "interior"], ["Top", "top"]]:
		var cb := _make_btn(str(pair[0]), Vector2(84, 48))
		var pid: String = str(pair[1])
		cb.pressed.connect(func() -> void: _set_camera_preset(pid))
		cam_hbox.add_child(cb)

	# Missing dependency banner (only visible when Load V2 fails)
	_missing_banner = PanelContainer.new()
	_missing_banner.anchor_left = 0.5
	_missing_banner.anchor_right = 0.5
	_missing_banner.anchor_top = 0.5
	_missing_banner.anchor_bottom = 0.5
	_missing_banner.offset_left = -200
	_missing_banner.offset_right = 200
	_missing_banner.offset_top = -60
	_missing_banner.offset_bottom = 60
	_missing_banner.visible = false
	_missing_banner.add_theme_stylebox_override("panel", _make_panel_style(Color(0.92, 0.52, 0.24), Color(0.20, 0.09, 0.07, 0.94)))
	_panel_root.add_child(_missing_banner)
	_missing_banner_label = Label.new()
	_missing_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_missing_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_missing_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_missing_banner_label.add_theme_font_size_override("font_size", 12)
	_missing_banner.add_child(_missing_banner_label)

	# Toast banner
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.offset_left = -150
	_toast_panel.offset_right = 150
	_toast_panel.offset_top = 16
	_toast_panel.offset_bottom = 58
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", _make_panel_style())
	_ui_layer.add_child(_toast_panel)
	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 13)
	_toast_panel.add_child(_toast_label)

	_sync_garage_buttons()

func _add_section_label(parent: VBoxContainer, txt: String) -> void:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", Color(0.30, 0.88, 0.52))
	parent.add_child(l)

func _build_option_grid(parent: VBoxContainer, defs: Array[Dictionary], btn_map: Dictionary, on_pick: Callable) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	parent.add_child(grid)
	for d in defs:
		var oid: String = str(d["id"])
		var b := _make_btn(str(d["name"]), Vector2(130, 48))
		b.pressed.connect(func() -> void: on_pick.call(oid))
		grid.add_child(b)
		btn_map[oid] = b

func _switch_tab(tab: String) -> void:
	_active_tab = tab
	var is_g: bool = (tab == "garage")
	if _garage_scroll != null:
		_garage_scroll.visible = is_g
	if _lab_box != null:
		_lab_box.visible = not is_g
	_set_btn_active(_btn_tab_garage, is_g)
	_set_btn_active(_btn_tab_lab, not is_g)

func _set_btn_active(b: Button, active: bool) -> void:
	if b == null:
		return
	var st := b.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	if st == null:
		return
	st.bg_color = Color(0.11, 0.36, 0.22, 0.96) if active else Color(0.08, 0.12, 0.11, 0.90)
	if st.border_width_left < 4:
		st.border_color = Color(0.28, 0.88, 0.50, 0.95) if active else Color(0.45, 0.56, 0.52, 0.36)
	b.add_theme_stylebox_override("normal", st)

func _sync_garage_buttons() -> void:
	if _customization == null:
		return
	for k in _paint_buttons.keys():
		_set_btn_active(_paint_buttons[k] as Button, str(k) == _customization.paint_id)
	for k in _wheel_buttons.keys():
		_set_btn_active(_wheel_buttons[k] as Button, str(k) == _customization.wheel_style_id)
	for k in _rim_buttons.keys():
		_set_btn_active(_rim_buttons[k] as Button, str(k) == _customization.rim_color_id)
	for k in _tint_buttons.keys():
		_set_btn_active(_tint_buttons[k] as Button, str(k) == _customization.window_tint_id)
	for k in _hl_buttons.keys():
		_set_btn_active(_hl_buttons[k] as Button, str(k) == _customization.headlight_style_id)
	for k in _plate_theme_buttons.keys():
		_set_btn_active(_plate_theme_buttons[k] as Button, str(k) == _customization.plate_theme_id)
	for k in _acc_buttons.keys():
		var on: bool = _customization.is_accessory_enabled(str(k))
		var ab := _acc_buttons[k] as Button
		_set_btn_active(ab, on)
		for d in VehicleCustomization.ACCESSORY_DEFS:
			if str(d["id"]) == str(k):
				ab.text = "%s: %s" % [str(d["name"]), "ON" if on else "OFF"]
				break

func _update_missing_banner(show_banner: bool, is_garage_ref: bool) -> void:
	if _missing_banner == null or _missing_banner_label == null:
		return
	_missing_banner.visible = show_banner
	if show_banner:
		if is_garage_ref:
			_missing_banner_label.text = "Failed to load vehicle script:\n" + _active_source_path
		else:
			_missing_banner_label.text = "charger_v2_drivable_car.gd not present yet.\nTap 'Charger R/T' to customize production vehicle.\n\nNo fake replacement car is spawned."

func _update_controls_state() -> void:
	if _status_label != null:
		_status_label.text = _active_source_label
	if _spec_label != null and _presentation != null and _active_def != null:
		_spec_label.text = "Class: %s  |  Drivetrain: %s\nTop Speed: %d km/h  |  %d-Speed\nModel: %s" % [
			_active_def.get_class_label(),
			_active_def.get_drivetrain_label(),
			int(roundf(_active_def.max_speed_asphalt_ms * 3.6)),
			_active_def.gear_ratios.size(),
			_presentation.get_visual_pipeline_label()
		]
	if _btn_hood != null:
		_btn_hood.disabled = not _hood_supported
		_btn_hood.text = ("Hood: OPEN" if _hood_open_state else "Hood: CLOSED") if _hood_supported else "Hood: N/A"
	if _btn_headlights != null:
		_btn_headlights.disabled = not _headlights_supported
		_btn_headlights.text = ("Lights: ON" if _headlights_on_state else "Lights: OFF") if _headlights_supported else "Lights: N/A"

func _render_diagnostics() -> void:
	if _diag_label == null:
		return
	var lines := PackedStringArray()
	lines.append("[b]Source:[/b] " + _active_source_path)
	lines.append("[b]Pipeline:[/b] " + (_presentation.get_visual_pipeline_label() if _presentation != null else "Direct script"))
	if _last_diag.is_empty():
		lines.append("[b]Loaded:[/b] None")
	else:
		lines.append("[b]Meshes:[/b] %d  |  [b]Tris:[/b] %d" % [int(_last_diag.get("mesh_count", 0)), int(_last_diag.get("tri_count", 0))])
		lines.append("[b]Materials:[/b] %d" % int(_last_diag.get("material_count", 0)))
		lines.append("[b]Size (L×W×H):[/b] %.2f × %.2f × %.2f m" % [
			float(_last_diag.get("length", 0.0)),
			float(_last_diag.get("width", 0.0)),
			float(_last_diag.get("height", 0.0))
		])
		lines.append("[b]Hood:[/b] %s  |  [b]Lights:[/b] %s" % [
			_hood_mode if _hood_supported else "none",
			"supported" if _headlights_supported else "none"
		])
		lines.append("[b]Probe:[/b] ReflectionProbe UPDATE_ONCE")
	if _last_missing_deps.is_empty():
		lines.append("[color=#5ee88c][b]Issues:[/b] 0[/color]")
	else:
		lines.append("[color=#ff9a6a][b]Issues (%d):[/b][/color]" % _last_missing_deps.size())
		for md in _last_missing_deps:
			lines.append("• " + md)
	_diag_label.text = "\n".join(lines)
