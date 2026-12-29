extends Node3D

## AFTERLANE — Development Car Lab (Isolated 3D Vehicle Inspection Scene)
## Launch independently via Godot Editor (F6 on res://scenes/development/car_lab/car_preview.tscn)
## or CLI: godot --path godot res://scenes/development/car_lab/car_preview.tscn
##
## IMPORTANT ISOLATION RULES:
## - No global class_name declared (zero collision risk with production scripts).
## - Production drivable_car.gd, main.gd, HUD, minimap, and project.godot are untouched.
## - Primary target loads the supplied charger_procedural_v2.zip script from:
##     res://scripts/development/car_lab/charger_v2_drivable_car.gd
## - If that source script is not present yet, NO fake replacement car is spawned.
##   Use the explicit "Load Prod Ref" button ONLY when you want to compare against
##   the current production res://scripts/drivable_car.gd.

const SOURCE_CAR_SCRIPT_PATH: String = "res://scripts/development/car_lab/charger_v2_drivable_car.gd"
const SOURCE_README_PATH: String = "res://scripts/development/car_lab/README.txt"
const PROD_REF_SCRIPT_PATH: String = "res://scripts/drivable_car.gd"

const LIGHTING_PRESETS: Array[String] = [
	"Studio Bright",
	"Warm Sunset",
	"Dramatic Rim",
	"Night Inspect"
]

# Camera orbit state
var _cam_pivot: Node3D
var _camera: Camera3D
var _cam_yaw: float = deg_to_rad(38.0)
var _cam_pitch: float = deg_to_rad(18.0)
var _cam_dist: float = 6.2
var _cam_pan: Vector3 = Vector3(0.0, 0.72, 0.0)
var _target_yaw: float = deg_to_rad(38.0)
var _target_pitch: float = deg_to_rad(18.0)
var _target_dist: float = 6.2
var _target_pan: Vector3 = Vector3(0.0, 0.72, 0.0)
var _auto_rotate: bool = false

# Pointer / touch input state
var _orbit_dragging: bool = false
var _pan_dragging: bool = false
var _active_touches: Dictionary = {}
var _prev_pinch_dist: float = 0.0
var _prev_pinch_mid: Vector2 = Vector2.ZERO

# Studio nodes
var _world_env: WorldEnvironment
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _key_light: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _rim_light: DirectionalLight3D
var _floor_mesh: MeshInstance3D
var _floor_mat: ShaderMaterial
var _light_preset_idx: int = 0

# Loaded car nodes & state
var _car_holder: Node3D
var _car_instance: Node3D
var _active_source_path: String = ""
var _active_source_label: String = "NONE"
var _hood_supported: bool = false
var _hood_mode: String = "none" # method_toggle | method_bool | pivot | none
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
var _status_label: Label
var _diag_label: RichTextLabel
var _missing_banner: PanelContainer
var _missing_banner_label: Label
var _btn_hood: Button
var _btn_headlights: Button
var _btn_light_preset: Button
var _btn_turntable: Button
var _btn_load_v2: Button
var _btn_load_prod: Button
var _btn_toggle_ui: Button
var _preset_badge: Label

func _ready() -> void:
	_build_studio_environment()
	_build_camera_rig()
	_car_holder = Node3D.new()
	_car_holder.name = "CarHolder"
	add_child(_car_holder)
	_build_hud()
	_apply_lighting_preset(0)
	_load_vehicle_from_path(SOURCE_CAR_SCRIPT_PATH, "CHARGER V2 SOURCE", false)

func _build_studio_environment() -> void:
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_top_color = Color(0.76, 0.79, 0.83)
	_sky_mat.sky_horizon_color = Color(0.86, 0.87, 0.89)
	_sky_mat.ground_horizon_color = Color(0.78, 0.79, 0.81)
	_sky_mat.ground_bottom_color = Color(0.46, 0.48, 0.51)
	_sky_mat.sun_angle_max = 22.0

	var sky := Sky.new()
	sky.sky_material = _sky_mat

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.65
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 1.05
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.fog_enabled = false

	_world_env = WorldEnvironment.new()
	_world_env.name = "StudioEnvironment"
	_world_env.environment = _env
	add_child(_world_env)

	# 3-point neutral studio lighting rig
	_key_light = DirectionalLight3D.new()
	_key_light.name = "KeyLight"
	_key_light.rotation_degrees = Vector3(-42.0, 36.0, 0.0)
	_key_light.light_color = Color(1.0, 0.98, 0.95)
	_key_light.light_energy = 1.35
	_key_light.shadow_enabled = true
	_key_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_key_light.directional_shadow_max_distance = 24.0
	add_child(_key_light)

	_fill_light = DirectionalLight3D.new()
	_fill_light.name = "FillLight"
	_fill_light.rotation_degrees = Vector3(-28.0, -135.0, 0.0)
	_fill_light.light_color = Color(0.84, 0.90, 1.0)
	_fill_light.light_energy = 0.55
	_fill_light.shadow_enabled = false
	add_child(_fill_light)

	_rim_light = DirectionalLight3D.new()
	_rim_light.name = "RimLight"
	_rim_light.rotation_degrees = Vector3(-22.0, 162.0, 0.0)
	_rim_light.light_color = Color(0.95, 0.97, 1.0)
	_rim_light.light_energy = 0.72
	_rim_light.shadow_enabled = false
	add_child(_rim_light)

	# Neutral ground plane with pure-math studio meter grid (0 texture samplers, ES 3.0 safe)
	var plane := PlaneMesh.new()
	plane.size = Vector2(80.0, 80.0)
	plane.subdivide_width = 1
	plane.subdivide_depth = 1

	var sh := Shader.new()
	sh.code = """shader_type spatial;
uniform vec4 base_color : source_color = vec4(0.36, 0.37, 0.39, 1.0);
uniform vec4 minor_line : source_color = vec4(0.43, 0.44, 0.47, 1.0);
uniform vec4 major_line : source_color = vec4(0.55, 0.58, 0.62, 1.0);
uniform vec4 axis_x_col : source_color = vec4(0.75, 0.34, 0.32, 1.0);
uniform vec4 axis_z_col : source_color = vec4(0.32, 0.52, 0.78, 1.0);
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
	float fade = 1.0 - smoothstep(10.0, 36.0, dist);
	float minor_g = max(grid_line(world_pos.x, 0.25, 0.012), grid_line(world_pos.z, 0.25, 0.012)) * 0.35;
	float major_g = max(grid_line(world_pos.x, 1.0, 0.022), grid_line(world_pos.z, 1.0, 0.022)) * 0.72;
	vec3 col = base_color.rgb;
	col = mix(col, minor_line.rgb, minor_g * fade);
	col = mix(col, major_line.rgb, major_g * fade);
	float ax_x = (1.0 - smoothstep(0.012, 0.028, abs(world_pos.z))) * fade * 0.85;
	float ax_z = (1.0 - smoothstep(0.012, 0.028, abs(world_pos.x))) * fade * 0.85;
	col = mix(col, axis_x_col.rgb, ax_x);
	col = mix(col, axis_z_col.rgb, ax_z);
	ALBEDO = col;
	ROUGHNESS = 0.86;
	METALLIC = 0.02;
}
"""
	_floor_mat = ShaderMaterial.new()
	_floor_mat.shader = sh

	_floor_mesh = MeshInstance3D.new()
	_floor_mesh.name = "StudioGroundPlane"
	_floor_mesh.mesh = plane
	_floor_mesh.material_override = _floor_mat
	_floor_mesh.position = Vector3.ZERO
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
	_camera.far = 200.0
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
	if _auto_rotate and not _orbit_dragging:
		_target_yaw += dt * 0.34
	var t: float = 1.0 - exp(-10.5 * dt)
	_cam_yaw = lerpf(_cam_yaw, _target_yaw, t)
	_cam_pitch = lerpf(_cam_pitch, _target_pitch, t)
	_cam_dist = lerpf(_cam_dist, _target_dist, t)
	_cam_pan = _cam_pan.lerp(_target_pan, t)
	_apply_camera_transform()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_by(-0.65)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_by(0.65)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and mb.shift_pressed:
				_pan_dragging = true
				_orbit_dragging = false
			else:
				_orbit_dragging = mb.pressed
				if not mb.pressed:
					_pan_dragging = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_pan_dragging = mb.pressed
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _orbit_dragging:
			_target_yaw -= mm.relative.x * 0.0085
			_target_pitch = clampf(_target_pitch + mm.relative.y * 0.0075, deg_to_rad(-2.0), deg_to_rad(86.0))
		elif _pan_dragging:
			_pan_by_screen_delta(mm.relative)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_active_touches[st.index] = st.position
		else:
			_active_touches.erase(st.index)
		if _active_touches.size() == 2:
			var pts: Array = _active_touches.values()
			_prev_pinch_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			_prev_pinch_mid = ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_active_touches[sd.index] = sd.position
		if _active_touches.size() == 1:
			_target_yaw -= sd.relative.x * 0.0085
			_target_pitch = clampf(_target_pitch + sd.relative.y * 0.0075, deg_to_rad(-2.0), deg_to_rad(86.0))
		elif _active_touches.size() >= 2:
			var pts: Array = _active_touches.values()
			var p0: Vector2 = pts[0]
			var p1: Vector2 = pts[1]
			var d: float = p0.distance_to(p1)
			var mid: Vector2 = (p0 + p1) * 0.5
			if _prev_pinch_dist > 1.0:
				_zoom_by((_prev_pinch_dist - d) * 0.018)
				_pan_by_screen_delta(mid - _prev_pinch_mid)
			_prev_pinch_dist = d
			_prev_pinch_mid = mid
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			_handle_shortcut(ke.keycode)

func _handle_shortcut(keycode: int) -> void:
	match keycode:
		KEY_1: _set_camera_preset("hero")
		KEY_2: _set_camera_preset("front")
		KEY_3: _set_camera_preset("rear")
		KEY_4: _set_camera_preset("left")
		KEY_5: _set_camera_preset("right")
		KEY_6: _set_camera_preset("top")
		KEY_R: _set_camera_preset("hero")
		KEY_H: _on_toggle_hood()
		KEY_L: _on_toggle_headlights()
		KEY_G: _on_cycle_lighting()
		KEY_T: _on_toggle_turntable()
		KEY_EQUAL, KEY_KP_ADD, KEY_PLUS: _zoom_by(-0.65)
		KEY_MINUS, KEY_KP_SUBTRACT: _zoom_by(0.65)
		KEY_TAB, KEY_U: _on_toggle_ui()

func _zoom_by(delta_dist: float) -> void:
	_target_dist = clampf(_target_dist + delta_dist, 1.6, 18.0)

func _pan_by_screen_delta(rel: Vector2) -> void:
	if _camera == null:
		return
	var scale_f: float = _target_dist * 0.00145
	var right_v: Vector3 = _camera.global_transform.basis.x
	var up_v: Vector3 = _camera.global_transform.basis.y
	_target_pan -= right_v * rel.x * scale_f
	_target_pan += up_v * rel.y * scale_f
	_target_pan.y = clampf(_target_pan.y, 0.1, 4.5)
	_target_pan.x = clampf(_target_pan.x, -5.0, 5.0)
	_target_pan.z = clampf(_target_pan.z, -5.0, 5.0)

func _set_camera_preset(preset: String) -> void:
	_auto_rotate = false
	_sync_turntable_button()
	var center_y: float = 0.72
	if _last_diag.has("center_y"):
		center_y = float(_last_diag["center_y"])
	var span: float = 5.0
	if _last_diag.has("length"):
		span = maxf(3.6, float(_last_diag["length"]))
	var base_dist: float = clampf(span * 1.25, 4.8, 9.5)
	_target_pan = Vector3(0.0, center_y, 0.0)
	match preset:
		"hero":
			_target_yaw = deg_to_rad(38.0)
			_target_pitch = deg_to_rad(18.0)
			_target_dist = base_dist
		"front":
			_target_yaw = deg_to_rad(180.0)
			_target_pitch = deg_to_rad(8.0)
			_target_dist = base_dist * 0.92
		"rear":
			_target_yaw = 0.0
			_target_pitch = deg_to_rad(10.0)
			_target_dist = base_dist * 0.92
		"left":
			_target_yaw = deg_to_rad(-90.0)
			_target_pitch = deg_to_rad(8.0)
			_target_dist = base_dist * 1.02
		"right":
			_target_yaw = deg_to_rad(90.0)
			_target_pitch = deg_to_rad(8.0)
			_target_dist = base_dist * 1.02
		"top":
			_target_yaw = 0.0
			_target_pitch = deg_to_rad(84.0)
			_target_dist = base_dist * 1.18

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
	if _car_instance != null:
		if is_instance_valid(_car_instance):
			_car_instance.queue_free()
		_car_instance = null
	_car_holder.position = Vector3.ZERO
	_active_source_path = ""
	_active_source_label = "NONE"
	_last_missing_deps.clear()
	_last_diag.clear()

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

	# Check class_name collision with production DrivableCar when inspecting dev copy
	if script_path != PROD_REF_SCRIPT_PATH:
		var rx_cls := RegEx.new()
		if rx_cls.compile("(?m)^\\s*class_name\\s+DrivableCar\\b") == OK and rx_cls.search(src) != null:
			missing.append("Duplicate global class_name 'DrivableCar' (remove or rename in dev copy)")

	# Check quoted res:// paths referenced via preload/load/etc.
	var rx_res := RegEx.new()
	if rx_res.compile("res://[A-Za-z0-9_./\\-]+") == OK:
		var seen: Dictionary = {}
		for m in rx_res.search_all(src):
			var p: String = m.get_string()
			if seen.has(p):
				continue
			seen[p] = true
			if not ResourceLoader.exists(p) and not FileAccess.file_exists(p):
				missing.append("Unresolved path: " + p)

	# Check known global helper symbols used in AFTERLANE if script references them
	var helper_map: Dictionary = {
		"MuscleCarMesh": "res://scripts/muscle_car_mesh.gd",
		"CarDetailBuilder": "res://scripts/car_detail_builder.gd",
		"MicroGeometrySystem": "res://scripts/micro_geometry_system.gd",
		"WorldLayout": "res://scripts/world_layout.gd",
		"SectorManager": "res://scripts/sector_manager.gd",
		"AudioManager": "res://scripts/audio_manager.gd",
		"ObjectPool": "res://scripts/object_pool.gd"
	}
	for sym in helper_map.keys():
		if src.find(str(sym)) != -1:
			var hp: String = str(helper_map[sym])
			if not ResourceLoader.exists(hp):
				missing.append("Missing class " + str(sym) + " (" + hp + ")")
	return missing

func _load_vehicle_from_path(script_path: String, label: String, is_reference: bool) -> void:
	_clear_loaded_car()
	_active_source_path = script_path
	_active_source_label = label

	if not ResourceLoader.exists(script_path) and not FileAccess.file_exists(script_path):
		_last_missing_deps.append("Missing source script: " + script_path)
		if not is_reference and not FileAccess.file_exists(SOURCE_README_PATH):
			_last_missing_deps.append("Missing source notes: " + SOURCE_README_PATH)
		_update_missing_banner(true, is_reference)
		_update_controls_state()
		_render_diagnostics()
		return

	_last_missing_deps = _scan_script_dependencies(script_path)

	# Refuse to load a dev copy that still declares duplicate class_name DrivableCar
	var has_dup_class: bool = false
	for d in _last_missing_deps:
		if d.find("Duplicate global class_name") != -1:
			has_dup_class = true
			break
	if has_dup_class:
		_update_missing_banner(true, is_reference)
		_update_controls_state()
		_render_diagnostics()
		return

	var res: Resource = load(script_path)
	if res == null or not (res is GDScript):
		_last_missing_deps.append("Failed to compile/load GDScript: " + script_path)
		_update_missing_banner(true, is_reference)
		_update_controls_state()
		_render_diagnostics()
		return

	var gd := res as GDScript
	if not gd.can_instantiate():
		_last_missing_deps.append("Script has parse/compile errors or cannot instantiate: " + script_path)
		_update_missing_banner(true, is_reference)
		_update_controls_state()
		_render_diagnostics()
		return

	var obj: Object = gd.new()
	if obj == null or not (obj is Node3D):
		if obj != null:
			obj.free()
		_last_missing_deps.append("Source script root is not Node3D: " + script_path)
		_update_missing_banner(true, is_reference)
		_update_controls_state()
		_render_diagnostics()
		return

	_car_instance = obj as Node3D
	_car_instance.name = "LoadedVehicle"
	_car_holder.add_child(_car_instance)

	# Some scripts build geometry in _ready(); defer diagnostics one frame so all children exist
	call_deferred("_post_load_inspect", is_reference)

func _post_load_inspect(is_reference: bool) -> void:
	if _car_instance == null or not is_instance_valid(_car_instance):
		return
	# Try optional safe visual-only helpers if the car didn't populate in _ready()
	if _collect_mesh_instances(_car_instance).is_empty():
		if _car_instance.has_method("_build_visual_car"):
			_car_instance.call("_build_visual_car")
	# Avoid crashing physics/audio tied to WorldLayout when inspecting standalone
	_car_instance.set_physics_process(false)
	_detect_car_features()
	_last_diag = _compute_model_diagnostics(_car_instance)
	if _last_diag.has("min_y"):
		_car_holder.position.y = -float(_last_diag["min_y"])
	_set_camera_preset("hero")
	_update_missing_banner(false, is_reference)
	_update_controls_state()
	_render_diagnostics()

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
			var mn: String = str(d.get("name", ""))
			var args: Array = d.get("args", [])
			method_argc[mn] = args.size()

	if method_argc.has("toggle_hood"):
		_hood_supported = true
		_hood_mode = "method_toggle"
	elif method_argc.has("set_hood_open"):
		_hood_supported = true
		_hood_mode = "method_bool"
	else:
		var pivot := _find_node_by_name_fragment(_car_instance, "hood")
		if pivot != null and pivot is Node3D:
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
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			out.append(mi)
	for child in node.get_children():
		_walk_meshes(child, out)

func _count_mesh_triangles(mesh: Mesh) -> int:
	var tris: int = 0
	if mesh is ArrayMesh:
		var am := mesh as ArrayMesh
		for s in range(am.get_surface_count()):
			var arr: Array = am.surface_get_arrays(s)
			if arr.size() <= Mesh.ARRAY_VERTEX:
				continue
			var verts = arr[Mesh.ARRAY_VERTEX]
			if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] is PackedInt32Array and (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > 0:
				tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			elif verts is PackedVector3Array:
				tris += (verts as PackedVector3Array).size() / 3
	else:
		var faces: PackedVector3Array = mesh.get_faces()
		tris += faces.size() / 3
	return tris

func _compute_model_diagnostics(root: Node3D) -> Dictionary:
	var meshes: Array[MeshInstance3D] = _collect_mesh_instances(root)
	var total_tris: int = 0
	var unique_mats: Dictionary = {}
	var wheel_nodes: Array[String] = []
	var all_wheel_seen: Dictionary = {}

	var root_inv: Transform3D = root.global_transform.affine_inverse()
	var has_aabb: bool = false
	var combined := AABB()

	_walk_wheel_nodes(root, wheel_nodes, all_wheel_seen)

	for mi in meshes:
		total_tris += _count_mesh_triangles(mi.mesh)
		if mi.material_override != null:
			unique_mats[mi.material_override] = true
		elif mi.mesh is ArrayMesh:
			var am := mi.mesh as ArrayMesh
			for s in range(am.get_surface_count()):
				var sm: Material = mi.get_surface_override_material(s)
				if sm == null:
					sm = am.surface_get_material(s)
				if sm != null:
					unique_mats[sm] = true
		elif mi.mesh is PrimitiveMesh:
			var pm := mi.mesh as PrimitiveMesh
			if pm.material != null:
				unique_mats[pm.material] = true

		# Exclude invisible emissive halo cones or disabled light cones from body dimensions
		var nlow: String = str(mi.name).to_lower()
		if not mi.visible or nlow.find("halo") != -1 or nlow.find("cone") != -1:
			continue
		var local_aabb: AABB = mi.mesh.get_aabb()
		var rel_xf: Transform3D = root_inv * mi.global_transform
		var transformed: AABB = _transform_aabb(local_aabb, rel_xf)
		if not has_aabb:
			combined = transformed
			has_aabb = true
		else:
			combined = combined.merge(transformed)

	var mat_summary: Dictionary = {}
	for m in unique_mats.keys():
		var mc: String = (m as Object).get_class()
		mat_summary[mc] = int(mat_summary.get(mc, 0)) + 1

	var size_v: Vector3 = combined.size if has_aabb else Vector3.ZERO
	return {
		"mesh_count": meshes.size(),
		"tri_count": total_tris,
		"material_count": unique_mats.size(),
		"material_classes": mat_summary,
		"wheel_nodes": wheel_nodes,
		"width": size_v.x,
		"height": size_v.y,
		"length": size_v.z,
		"min_y": combined.position.y if has_aabb else 0.0,
		"max_y": combined.end.y if has_aabb else 0.0,
		"center_y": (combined.position.y + combined.end.y) * 0.5 if has_aabb else 0.72
	}

func _walk_wheel_nodes(node: Node, out: Array[String], seen: Dictionary) -> void:
	var nlow: String = str(node.name).to_lower()
	var is_wheel: bool = nlow.find("wheel") != -1 or nlow.find("tire") != -1 or nlow.find("rim") != -1
	if is_wheel and nlow.find("steering") == -1 and not seen.has(node.get_path()):
		seen[node.get_path()] = true
		out.append(str(node.name))
	for child in node.get_children():
		_walk_wheel_nodes(child, out, seen)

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
	var name_str: String = LIGHTING_PRESETS[_light_preset_idx]
	match _light_preset_idx:
		0: # Studio Bright
			_sky_mat.sky_top_color = Color(0.76, 0.79, 0.83)
			_sky_mat.sky_horizon_color = Color(0.86, 0.87, 0.89)
			_sky_mat.ground_horizon_color = Color(0.78, 0.79, 0.81)
			_sky_mat.ground_bottom_color = Color(0.46, 0.48, 0.51)
			_env.ambient_light_energy = 0.65
			_env.tonemap_exposure = 1.05
			_key_light.rotation_degrees = Vector3(-42.0, 36.0, 0.0)
			_key_light.light_color = Color(1.0, 0.98, 0.95)
			_key_light.light_energy = 1.35
			_fill_light.light_color = Color(0.84, 0.90, 1.0)
			_fill_light.light_energy = 0.55
			_rim_light.light_color = Color(0.95, 0.97, 1.0)
			_rim_light.light_energy = 0.72
			_floor_mat.set_shader_parameter("base_color", Color(0.36, 0.37, 0.39))
		1: # Warm Sunset
			_sky_mat.sky_top_color = Color(0.28, 0.34, 0.48)
			_sky_mat.sky_horizon_color = Color(0.92, 0.62, 0.42)
			_sky_mat.ground_horizon_color = Color(0.55, 0.38, 0.28)
			_sky_mat.ground_bottom_color = Color(0.18, 0.16, 0.16)
			_env.ambient_light_energy = 0.50
			_env.tonemap_exposure = 1.08
			_key_light.rotation_degrees = Vector3(-16.0, 62.0, 0.0)
			_key_light.light_color = Color(1.0, 0.72, 0.46)
			_key_light.light_energy = 1.65
			_fill_light.light_color = Color(0.56, 0.68, 0.92)
			_fill_light.light_energy = 0.42
			_rim_light.light_color = Color(1.0, 0.84, 0.66)
			_rim_light.light_energy = 0.85
			_floor_mat.set_shader_parameter("base_color", Color(0.28, 0.26, 0.25))
		2: # Dramatic Rim
			_sky_mat.sky_top_color = Color(0.08, 0.09, 0.11)
			_sky_mat.sky_horizon_color = Color(0.17, 0.19, 0.22)
			_sky_mat.ground_horizon_color = Color(0.10, 0.11, 0.13)
			_sky_mat.ground_bottom_color = Color(0.04, 0.04, 0.05)
			_env.ambient_light_energy = 0.32
			_env.tonemap_exposure = 1.12
			_key_light.rotation_degrees = Vector3(-34.0, 48.0, 0.0)
			_key_light.light_color = Color(0.98, 0.98, 1.0)
			_key_light.light_energy = 1.20
			_fill_light.light_color = Color(0.45, 0.56, 0.72)
			_fill_light.light_energy = 0.25
			_rim_light.light_color = Color(0.90, 0.95, 1.0)
			_rim_light.light_energy = 1.65
			_floor_mat.set_shader_parameter("base_color", Color(0.14, 0.15, 0.17))
		3: # Night Inspect
			_sky_mat.sky_top_color = Color(0.03, 0.04, 0.07)
			_sky_mat.sky_horizon_color = Color(0.08, 0.10, 0.15)
			_sky_mat.ground_horizon_color = Color(0.05, 0.06, 0.09)
			_sky_mat.ground_bottom_color = Color(0.02, 0.02, 0.03)
			_env.ambient_light_energy = 0.22
			_env.tonemap_exposure = 1.15
			_key_light.rotation_degrees = Vector3(-50.0, 22.0, 0.0)
			_key_light.light_color = Color(0.72, 0.80, 0.96)
			_key_light.light_energy = 0.65
			_fill_light.light_color = Color(0.32, 0.40, 0.56)
			_fill_light.light_energy = 0.20
			_rim_light.light_color = Color(0.76, 0.86, 1.0)
			_rim_light.light_energy = 0.95
			_floor_mat.set_shader_parameter("base_color", Color(0.10, 0.11, 0.13))
	if _btn_light_preset != null:
		_btn_light_preset.text = "Light: " + name_str
	if _car_instance != null and _car_instance.has_method("set_day_factor"):
		var day_f: float = 1.0 if _light_preset_idx == 0 else (0.55 if _light_preset_idx == 1 else (0.25 if _light_preset_idx == 2 else 0.05))
		_car_instance.call("set_day_factor", day_f)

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

func _build_hud() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "CarLabHUD"
	add_child(_ui_layer)

	# Always-visible compact toggle button in top-right corner
	_btn_toggle_ui = Button.new()
	_btn_toggle_ui.text = "Hide UI"
	_btn_toggle_ui.custom_minimum_size = Vector2(96, 48)
	_btn_toggle_ui.anchor_left = 1.0
	_btn_toggle_ui.anchor_right = 1.0
	_btn_toggle_ui.offset_left = -112
	_btn_toggle_ui.offset_top = 14
	_btn_toggle_ui.offset_right = -16
	_btn_toggle_ui.offset_bottom = 62
	_btn_toggle_ui.pressed.connect(_on_toggle_ui)
	_ui_layer.add_child(_btn_toggle_ui)

	_panel_root = Control.new()
	_panel_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_panel_root)

	# Left diagnostics panel
	var diag_panel := PanelContainer.new()
	diag_panel.offset_left = 16
	diag_panel.offset_top = 14
	diag_panel.offset_right = 344
	diag_panel.offset_bottom = 420
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.08, 0.09, 0.11, 0.84)
	ps.border_color = Color(0.32, 0.36, 0.42, 0.9)
	ps.set_border_width_all(1)
	ps.set_corner_radius_all(8)
	ps.set_content_margin_all(12)
	diag_panel.add_theme_stylebox_override("panel", ps)
	_panel_root.add_child(diag_panel)

	var diag_vbox := VBoxContainer.new()
	diag_vbox.add_theme_constant_override("separation", 6)
	diag_panel.add_child(diag_vbox)

	var title := Label.new()
	title.text = "AFTERLANE — CAR LAB"
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	diag_vbox.add_child(title)

	_status_label = Label.new()
	_status_label.text = "Source: initializing..."
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", Color(0.76, 0.84, 0.95))
	diag_vbox.add_child(_status_label)

	var src_row := HBoxContainer.new()
	src_row.add_theme_constant_override("separation", 6)
	diag_vbox.add_child(src_row)

	_btn_load_v2 = Button.new()
	_btn_load_v2.text = "Load V2"
	_btn_load_v2.custom_minimum_size = Vector2(0, 40)
	_btn_load_v2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_load_v2.pressed.connect(func(): _load_vehicle_from_path(SOURCE_CAR_SCRIPT_PATH, "CHARGER V2 SOURCE", false))
	src_row.add_child(_btn_load_v2)

	_btn_load_prod = Button.new()
	_btn_load_prod.text = "Prod Ref"
	_btn_load_prod.custom_minimum_size = Vector2(0, 40)
	_btn_load_prod.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_load_prod.tooltip_text = "Optional reference-only load of production res://scripts/drivable_car.gd"
	_btn_load_prod.pressed.connect(func(): _load_vehicle_from_path(PROD_REF_SCRIPT_PATH, "PROD REFERENCE", true))
	src_row.add_child(_btn_load_prod)

	_diag_label = RichTextLabel.new()
	_diag_label.bbcode_enabled = true
	_diag_label.scroll_active = true
	_diag_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_diag_label.custom_minimum_size = Vector2(0, 260)
	_diag_label.add_theme_font_size_override("normal_font_size", 12)
	diag_vbox.add_child(_diag_label)

	# Center warning banner shown when primary charger_v2_drivable_car.gd is absent or fails to load
	_missing_banner = PanelContainer.new()
	_missing_banner.anchor_left = 0.5
	_missing_banner.anchor_right = 0.5
	_missing_banner.anchor_top = 0.5
	_missing_banner.anchor_bottom = 0.5
	_missing_banner.offset_left = -220
	_missing_banner.offset_right = 220
	_missing_banner.offset_top = -64
	_missing_banner.offset_bottom = 64
	var ws := StyleBoxFlat.new()
	ws.bg_color = Color(0.22, 0.10, 0.08, 0.90)
	ws.border_color = Color(0.92, 0.52, 0.24, 0.95)
	ws.set_border_width_all(2)
	ws.set_corner_radius_all(10)
	ws.set_content_margin_all(16)
	_missing_banner.add_theme_stylebox_override("panel", ws)
	_missing_banner.visible = false
	_panel_root.add_child(_missing_banner)

	_missing_banner_label = Label.new()
	_missing_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_missing_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_missing_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_missing_banner_label.add_theme_font_size_override("font_size", 13)
	_missing_banner_label.add_theme_color_override("font_color", Color(1.0, 0.93, 0.84))
	_missing_banner.add_child(_missing_banner_label)

	# Right-side action controls (hood / lights / lighting preset / spin)
	var act_panel := PanelContainer.new()
	act_panel.anchor_left = 1.0
	act_panel.anchor_right = 1.0
	act_panel.offset_left = -210
	act_panel.offset_top = 74
	act_panel.offset_right = -16
	act_panel.offset_bottom = 292
	act_panel.add_theme_stylebox_override("panel", ps.duplicate())
	_panel_root.add_child(act_panel)

	var act_vbox := VBoxContainer.new()
	act_vbox.add_theme_constant_override("separation", 6)
	act_panel.add_child(act_vbox)

	_btn_hood = Button.new()
	_btn_hood.text = "Hood: N/A"
	_btn_hood.custom_minimum_size = Vector2(0, 44)
	_btn_hood.pressed.connect(_on_toggle_hood)
	act_vbox.add_child(_btn_hood)

	_btn_headlights = Button.new()
	_btn_headlights.text = "Headlights: N/A"
	_btn_headlights.custom_minimum_size = Vector2(0, 44)
	_btn_headlights.pressed.connect(_on_toggle_headlights)
	act_vbox.add_child(_btn_headlights)

	_btn_light_preset = Button.new()
	_btn_light_preset.text = "Light: Studio Bright"
	_btn_light_preset.custom_minimum_size = Vector2(0, 44)
	_btn_light_preset.pressed.connect(_on_cycle_lighting)
	act_vbox.add_child(_btn_light_preset)

	_btn_turntable = Button.new()
	_btn_turntable.text = "Spin: OFF"
	_btn_turntable.custom_minimum_size = Vector2(0, 44)
	_btn_turntable.pressed.connect(_on_toggle_turntable)
	act_vbox.add_child(_btn_turntable)

	# Bottom camera presets bar
	var cam_bar := PanelContainer.new()
	cam_bar.anchor_left = 0.5
	cam_bar.anchor_right = 0.5
	cam_bar.anchor_top = 1.0
	cam_bar.anchor_bottom = 1.0
	cam_bar.offset_left = -360
	cam_bar.offset_right = 360
	cam_bar.offset_top = -70
	cam_bar.offset_bottom = -14
	cam_bar.add_theme_stylebox_override("panel", ps.duplicate())
	_panel_root.add_child(cam_bar)

	var cam_hbox := HBoxContainer.new()
	cam_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	cam_hbox.add_theme_constant_override("separation", 6)
	cam_bar.add_child(cam_hbox)

	var presets: Array = [
		["3/4", "hero"],
		["Front", "front"],
		["Rear", "rear"],
		["Left", "left"],
		["Right", "right"],
		["Top", "top"],
		["Reset", "hero"]
	]
	for p in presets:
		var b := Button.new()
		b.text = str(p[0])
		b.custom_minimum_size = Vector2(82, 40)
		var pid: String = str(p[1])
		b.pressed.connect(func(): _set_camera_preset(pid))
		cam_hbox.add_child(b)

	_preset_badge = Label.new()
	_preset_badge.anchor_left = 0.5
	_preset_badge.anchor_right = 0.5
	_preset_badge.offset_left = -220
	_preset_badge.offset_right = 220
	_preset_badge.offset_top = 14
	_preset_badge.offset_bottom = 42
	_preset_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preset_badge.text = "Drag: Orbit  |  Right/Shift+Drag: Pan  |  Wheel/Pinch: Zoom"
	_preset_badge.add_theme_font_size_override("font_size", 12)
	_preset_badge.add_theme_color_override("font_color", Color(0.92, 0.94, 0.96, 0.88))
	_panel_root.add_child(_preset_badge)

func _update_missing_banner(show_banner: bool, is_reference: bool) -> void:
	if _missing_banner == null or _missing_banner_label == null:
		return
	_missing_banner.visible = show_banner
	if show_banner:
		if is_reference:
			_missing_banner_label.text = "Failed to load production reference script:\n" + PROD_REF_SCRIPT_PATH
		else:
			_missing_banner_label.text = "charger_procedural_v2.zip source script not found yet.\n\nCopy its drivable_car.gd to:\n" + SOURCE_CAR_SCRIPT_PATH + "\n(remove/rename duplicate class_name DrivableCar if present)\nthen press 'Load V2'.\n\nNo fake replacement car is displayed."

func _update_controls_state() -> void:
	if _status_label != null:
		_status_label.text = "Source: " + _active_source_label
	if _btn_hood != null:
		_btn_hood.disabled = not _hood_supported
		if _hood_supported:
			_btn_hood.text = ("Hood: OPEN [H]" if _hood_open_state else "Hood: CLOSED [H]")
		else:
			_btn_hood.text = "Hood: N/A"
	if _btn_headlights != null:
		_btn_headlights.disabled = not _headlights_supported
		if _headlights_supported:
			_btn_headlights.text = ("Lights: ON [L]" if _headlights_on_state else "Lights: OFF [L]")
		else:
			_btn_headlights.text = "Lights: N/A"

func _render_diagnostics() -> void:
	if _diag_label == null:
		return
	var lines: PackedStringArray = PackedStringArray()
	lines.append("[b]Script:[/b] " + _active_source_path)
	if _last_diag.is_empty():
		lines.append("[b]Loaded:[/b] No vehicle instantiated")
	else:
		lines.append("[b]Meshes:[/b] " + str(_last_diag.get("mesh_count", 0)))
		lines.append("[b]Triangles:[/b] " + str(_last_diag.get("tri_count", 0)))
		lines.append("[b]Materials:[/b] " + str(_last_diag.get("material_count", 0)))
		var mc: Dictionary = _last_diag.get("material_classes", {})
		if not mc.is_empty():
			var parts: PackedStringArray = PackedStringArray()
			for k in mc.keys():
				parts.append(str(k) + "×" + str(mc[k]))
			lines.append("  " + ", ".join(parts))
		var wnodes: Array = _last_diag.get("wheel_nodes", [])
		lines.append("[b]Wheel nodes:[/b] " + str(wnodes.size()))
		if not wnodes.is_empty():
			var sample_count: int = mini(wnodes.size(), 8)
			var wsample: PackedStringArray = PackedStringArray()
			for i in range(sample_count):
				wsample.append(str(wnodes[i]))
			var suffix: String = " ..." if wnodes.size() > sample_count else ""
			lines.append("  " + ", ".join(wsample) + suffix)
		var l: float = float(_last_diag.get("length", 0.0))
		var w: float = float(_last_diag.get("width", 0.0))
		var h: float = float(_last_diag.get("height", 0.0))
		lines.append("[b]Dimensions (L×W×H):[/b] %.2f × %.2f × %.2f m" % [l, w, h])
		lines.append("[b]Raw Y range:[/b] %.3f .. %.3f m" % [float(_last_diag.get("min_y", 0.0)), float(_last_diag.get("max_y", 0.0))])
		lines.append("[b]Hood control:[/b] " + (_hood_mode if _hood_supported else "none"))
		lines.append("[b]Headlights:[/b] " + ("toggle_headlights()" if _headlights_supported else "none"))

	lines.append("")
	if _last_missing_deps.is_empty():
		lines.append("[color=#79d98c][b]Missing deps:[/b] 0[/color]")
	else:
		lines.append("[color=#ff9a6a][b]Missing / Issues (" + str(_last_missing_deps.size()) + "):[/b][/color]")
		for md in _last_missing_deps:
			lines.append("• " + md)

	_diag_label.text = "\n".join(lines)
