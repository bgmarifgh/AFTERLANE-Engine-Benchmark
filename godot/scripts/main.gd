extends Node3D

const CYCLE_DURATION: float = 120.0
const WALK_SPEED: float = 6.0
const SPRINT_SPEED: float = 10.0
const BUFFER_SIZE: int = 600
const WARMUP_SEC: float = 120.0
const RECORD_SEC: float = 300.0

var _layout: WorldLayout
var _hud: BenchmarkHud
var _player: Node3D
var _camera: Camera3D
var _sun: DirectionalLight3D
var _env: Environment
var _target_meshes: Array[MeshInstance3D] = []
var _target_mat_idle: StandardMaterial3D
var _target_mat_done: StandardMaterial3D

var _yaw: float = 0.0
var _pitch: float = deg_to_rad(18.0)
var _cam_dist: float = 8.5
var _cam_mouse_drag: bool = false

var _day_progress: float = 0.30
var _cycle_enabled: bool = true
var _shadows_enabled: bool = true
var _collected_count: int = 0

var _boot_start_usec: int = 0
var _load_time_ms: float = 0.0
var _first_frame_done: bool = false
var _frame_ring: PackedFloat32Array = PackedFloat32Array()
var _ring_idx: int = 0
var _ring_filled: int = 0
var _hud_timer: float = 0.0

var _bench_phase: String = "idle" # idle | warmup | recording | done
var _bench_elapsed: float = 0.0
var _recorded_frames: PackedFloat32Array = PackedFloat32Array()
var _last_summary: Dictionary = {}

func _ready() -> void:
	_boot_start_usec = Time.get_ticks_usec()
	_frame_ring.resize(BUFFER_SIZE)
	_layout = WorldLayout.new()

	_setup_environment_and_sun()
	_build_ground()
	_build_building()
	_build_instanced_trees_and_rocks()
	_build_targets()
	_build_player()
	_build_camera()
	_build_hud()
	_apply_day_night(_day_progress)

func _setup_environment_and_sun() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.55, 0.62, 0.68)
	_env.ambient_light_energy = 0.65
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	_env.fog_density = 0.0055
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	var world_env := WorldEnvironment.new()
	world_env.environment = _env
	add_child(world_env)

	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = _shadows_enabled
	_sun.shadow_bias = 0.04
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 140.0
	add_child(_sun)

func _make_grid_texture() -> ImageTexture:
	var sz: int = 256
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var base := Color(0.30, 0.32, 0.28)
	var alt := Color(0.27, 0.29, 0.25)
	var line := Color(0.36, 0.38, 0.33)
	for y in range(sz):
		for x in range(sz):
			var checker: bool = ((x / 64) + (y / 64)) % 2 == 0
			var c := base if checker else alt
			if (x % 64) < 2 or (y % 64) < 2:
				c = line
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _build_ground() -> void:
	var mesh_inst := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(WorldLayout.GROUND_SIZE, WorldLayout.GROUND_SIZE)
	plane.subdivide_width = 1
	plane.subdivide_depth = 1
	mesh_inst.mesh = plane

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _make_grid_texture()
	mat.uv1_scale = Vector3(32, 32, 1)
	mat.roughness = 0.96
	mesh_inst.material_override = mat
	add_child(mesh_inst)

func _add_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _build_building() -> void:
	var b := Node3D.new()
	b.name = "AbandonedBuilding"
	add_child(b)

	var concrete := Color(0.46, 0.45, 0.42)
	var concrete_dark := Color(0.35, 0.34, 0.32)
	var rust := Color(0.38, 0.24, 0.18)
	var wood := Color(0.42, 0.31, 0.20)
	var h: float = 3.6
	var t: float = WorldLayout.WALL_THICKNESS
	var hw: float = WorldLayout.BUILDING_HALF_W
	var hd: float = WorldLayout.BUILDING_HALF_D

	# Floor slab
	_add_box(b, Vector3(hw * 2.0 + 0.4, 0.12, hd * 2.0 + 0.4), Vector3(0, 0.06, 0), concrete_dark)
	# Back wall (-Z) with central window cutout
	_add_box(b, Vector3(3.6, h, t), Vector3(-3.2, h * 0.5, -hd), concrete)
	_add_box(b, Vector3(3.6, h, t), Vector3(3.2, h * 0.5, -hd), concrete)
	_add_box(b, Vector3(2.8, 1.1, t), Vector3(0, 0.55, -hd), concrete)
	_add_box(b, Vector3(2.8, 1.0, t), Vector3(0, h - 0.5, -hd), concrete)
	# Side walls (-X, +X)
	_add_box(b, Vector3(t, h, hd * 2.0), Vector3(-hw, h * 0.5, 0), concrete)
	_add_box(b, Vector3(t, h, hd * 2.0), Vector3(hw, h * 0.5, 0), concrete)
	# Front wall (+Z) around open doorway
	var seg_w: float = hw - WorldLayout.DOOR_HALF_W
	_add_box(b, Vector3(seg_w, h, t), Vector3(-(WorldLayout.DOOR_HALF_W + seg_w * 0.5), h * 0.5, hd), concrete)
	_add_box(b, Vector3(seg_w, h, t), Vector3((WorldLayout.DOOR_HALF_W + seg_w * 0.5), h * 0.5, hd), concrete)
	_add_box(b, Vector3(WorldLayout.DOOR_HALF_W * 2.0, 1.3, t), Vector3(0, h - 0.65, hd), concrete)
	# Rusted roof overhang
	_add_box(b, Vector3(11.0, 0.22, 9.0), Vector3(0, h + 0.11, 0), rust)
	# Interior crate/table
	_add_box(b, Vector3(1.8, 0.75, 0.9), Vector3(0, 0.43, -2.5), wood)

func _build_instanced_trees_and_rocks() -> void:
	# 500 Tree Trunks (MultiMesh)
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.20
	trunk_mesh.bottom_radius = 0.28
	trunk_mesh.height = 4.0
	trunk_mesh.radial_segments = 6
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.36, 0.26, 0.19)
	trunk_mat.roughness = 0.95
	trunk_mesh.material = trunk_mat

	var trunk_mm := MultiMesh.new()
	trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
	trunk_mm.mesh = trunk_mesh
	trunk_mm.instance_count = _layout.trees.size()

	# 500 Tree Canopies (MultiMesh)
	var canopy_mesh := CylinderMesh.new()
	canopy_mesh.top_radius = 0.0
	canopy_mesh.bottom_radius = 2.1
	canopy_mesh.height = 5.5
	canopy_mesh.radial_segments = 6
	var canopy_mat := StandardMaterial3D.new()
	canopy_mat.albedo_color = Color(0.18, 0.29, 0.20)
	canopy_mat.roughness = 0.92
	canopy_mesh.material = canopy_mat

	var canopy_mm := MultiMesh.new()
	canopy_mm.transform_format = MultiMesh.TRANSFORM_3D
	canopy_mm.mesh = canopy_mesh
	canopy_mm.instance_count = _layout.trees.size()

	for i in range(_layout.trees.size()):
		var t: Dictionary = _layout.trees[i]
		var s: float = t["scale"]
		var basis := Basis(Vector3.UP, float(t["rot_y"])).scaled(Vector3(s, s, s))
		trunk_mm.set_instance_transform(i, Transform3D(basis, Vector3(t["x"], 2.0 * s, t["z"])))
		canopy_mm.set_instance_transform(i, Transform3D(basis, Vector3(t["x"], 5.2 * s, t["z"])))

	var trunk_node := MultiMeshInstance3D.new()
	trunk_node.multimesh = trunk_mm
	add_child(trunk_node)

	var canopy_node := MultiMeshInstance3D.new()
	canopy_node.multimesh = canopy_mm
	add_child(canopy_node)

	# 100 Rocks (MultiMesh)
	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 0.72
	rock_mesh.height = 1.44
	rock_mesh.radial_segments = 7
	rock_mesh.rings = 4
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.42, 0.43, 0.44)
	rock_mat.roughness = 0.95
	rock_mesh.material = rock_mat

	var rock_mm := MultiMesh.new()
	rock_mm.transform_format = MultiMesh.TRANSFORM_3D
	rock_mm.mesh = rock_mesh
	rock_mm.instance_count = _layout.rocks.size()
	for i in range(_layout.rocks.size()):
		var r: Dictionary = _layout.rocks[i]
		var basis := Basis(Vector3.UP, float(r["rot_y"])).scaled(Vector3(r["sx"], r["sy"], r["sz"]))
		rock_mm.set_instance_transform(i, Transform3D(basis, Vector3(r["x"], float(r["sy"]) * 0.42, r["z"])))

	var rock_node := MultiMeshInstance3D.new()
	rock_node.multimesh = rock_mm
	add_child(rock_node)

func _build_targets() -> void:
	_target_mat_idle = StandardMaterial3D.new()
	_target_mat_idle.albedo_color = Color(0.89, 0.60, 0.17)
	_target_mat_idle.emission_enabled = true
	_target_mat_idle.emission = Color(0.55, 0.32, 0.05)

	_target_mat_done = StandardMaterial3D.new()
	_target_mat_done.albedo_color = Color(0.18, 0.55, 0.53)
	_target_mat_done.emission_enabled = true
	_target_mat_done.emission = Color(0.05, 0.22, 0.22)

	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(0.75, 0.75, 0.75)

	for i in range(_layout.targets.size()):
		var td: Dictionary = _layout.targets[i]
		var mi := MeshInstance3D.new()
		mi.mesh = box_mesh
		mi.material_override = _target_mat_idle
		mi.position = Vector3(td["x"], 0.65, td["z"])
		add_child(mi)
		_target_meshes.append(mi)

func _build_player() -> void:
	_player = Node3D.new()
	_player.position = Vector3(0.0, 0.0, 12.0)

	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = WorldLayout.PLAYER_RADIUS
	cap.height = 1.4
	body.mesh = cap
	body.position = Vector3(0, 0.85, 0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.24, 0.35, 0.44)
	body.material_override = bmat
	_player.add_child(body)

	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.24
	sph.height = 0.48
	head.mesh = sph
	head.position = Vector3(0, 1.72, 0)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.76, 0.68, 0.60)
	head.material_override = hmat
	_player.add_child(head)

	var visor := MeshInstance3D.new()
	var vmesh := BoxMesh.new()
	vmesh.size = Vector3(0.32, 0.1, 0.14)
	visor.mesh = vmesh
	visor.position = Vector3(0, 1.74, -0.20)
	var vmat := StandardMaterial3D.new()
	vmat.albedo_color = Color(0.92, 0.64, 0.18)
	visor.material_override = vmat
	_player.add_child(visor)

	add_child(_player)

func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 62.0
	_camera.near = 0.2
	_camera.far = 360.0
	add_child(_camera)

func _build_hud() -> void:
	_hud = BenchmarkHud.new()
	_hud.interact_pressed.connect(_try_interact)
	_hud.toggle_cycle_pressed.connect(func():
		_cycle_enabled = not _cycle_enabled
		_hud.set_cycle_enabled(_cycle_enabled)
	)
	_hud.toggle_shadows_pressed.connect(func():
		_shadows_enabled = not _shadows_enabled
		_sun.shadow_enabled = _shadows_enabled
		_hud.set_shadows_enabled(_shadows_enabled)
	)
	_hud.zoom_delta.connect(func(d: float): _cam_dist = clampf(_cam_dist + d, 4.0, 16.0))
	_hud.camera_drag.connect(func(delta: Vector2):
		_yaw -= delta.x * 0.0065
		_pitch = clampf(_pitch + delta.y * 0.0055, deg_to_rad(-5.0), deg_to_rad(65.0))
	)
	_hud.start_benchmark_pressed.connect(_start_benchmark)
	_hud.export_json_pressed.connect(_export_json)
	add_child(_hud)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_cam_mouse_drag = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_dist = clampf(_cam_dist - 1.0, 4.0, 16.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_dist = clampf(_cam_dist + 1.0, 4.0, 16.0)
	elif event is InputEventMouseMotion and _cam_mouse_drag:
		var mm := event as InputEventMouseMotion
		_yaw -= mm.relative.x * 0.006
		_pitch = clampf(_pitch + mm.relative.y * 0.005, deg_to_rad(-5.0), deg_to_rad(65.0))
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.keycode == KEY_E or k.keycode == KEY_SPACE:
			_try_interact()
		elif k.keycode == KEY_P:
			_cycle_enabled = not _cycle_enabled
			_hud.set_cycle_enabled(_cycle_enabled)

func _start_benchmark() -> void:
	_bench_phase = "warmup"
	_bench_elapsed = 0.0
	_recorded_frames = PackedFloat32Array()
	_hud.set_bench_label("Warmup..")
	_hud.set_status("2m warm-up active (excluded from score)")

func _find_nearest_target() -> int:
	var best_idx: int = -1
	var best_d2: float = WorldLayout.INTERACT_RANGE * WorldLayout.INTERACT_RANGE
	var px: float = _player.position.x
	var pz: float = _player.position.z
	for i in range(_layout.targets.size()):
		var t: Dictionary = _layout.targets[i]
		if t["collected"]:
			continue
		var dx: float = px - float(t["x"])
		var dz: float = pz - float(t["z"])
		var d2: float = dx * dx + dz * dz
		if d2 < best_d2:
			best_d2 = d2
			best_idx = i
	return best_idx

func _try_interact() -> void:
	var idx: int = _find_nearest_target()
	if idx >= 0:
		_layout.targets[idx]["collected"] = true
		_target_meshes[idx].material_override = _target_mat_done
		_collected_count += 1

func _apply_day_night(progress: float) -> void:
	var angle: float = progress * TAU - PI * 0.5
	var elev: float = sin(angle)
	var dir := Vector3(cos(angle) * 0.72, maxf(elev, 0.08), -0.45).normalized()
	_sun.transform = Transform3D.IDENTITY.looking_at(-dir, Vector3.UP)

	var day_f: float = clampf((elev + 0.15) / 0.85, 0.0, 1.0)
	var night_sky := Color(0.05, 0.07, 0.11)
	var dusk_sky := Color(0.48, 0.34, 0.26)
	var day_sky := Color(0.44, 0.52, 0.58)
	var sky := night_sky.lerp(dusk_sky, clampf(day_f * 2.0, 0.0, 1.0)).lerp(day_sky, clampf((day_f - 0.35) * 1.6, 0.0, 1.0))

	_env.background_color = sky
	_env.fog_light_color = sky
	_env.ambient_light_energy = lerpf(0.22, 0.72, day_f)
	_sun.light_energy = lerpf(0.25, 1.55, day_f)
	_sun.light_color = Color(0.55, 0.65, 0.90).lerp(Color(1.0, 0.95, 0.86), day_f)

func _compute_stats(samples: PackedFloat32Array) -> Dictionary:
	if samples.is_empty():
		return {"avg_fps": 0.0, "low_1pct_fps": 0.0, "p50_ms": 0.0, "p95_ms": 0.0, "p99_ms": 0.0, "samples": 0}
	var arr: Array[float] = []
	var sum: float = 0.0
	for v in samples:
		arr.append(v)
		sum += v
	arr.sort()
	var n: int = arr.size()
	var avg_ms: float = sum / float(n)
	var p50: float = arr[clampi(int(n * 0.50), 0, n - 1)]
	var p95: float = arr[clampi(int(n * 0.95), 0, n - 1)]
	var p99: float = arr[clampi(int(n * 0.99), 0, n - 1)]
	return {
		"avg_fps": 1000.0 / maxf(avg_ms, 0.001),
		"low_1pct_fps": 1000.0 / maxf(p99, 0.001),
		"p50_ms": p50,
		"p95_ms": p95,
		"p99_ms": p99,
		"samples": n
	}

func _export_json() -> void:
	var samples := _recorded_frames if _recorded_frames.size() > 30 else _frame_ring.slice(0, _ring_filled)
	var stats := _compute_stats(samples)
	var payload := {
		"engine": "godot_4",
		"renderer": "gl_compatibility",
		"os": OS.get_name(),
		"device": OS.get_model_name(),
		"load_time_ms": _load_time_ms,
		"static_mem_mib": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		"peak_static_mem_mib": Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0,
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"viewport": [get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y],
		"shadows_enabled": _shadows_enabled,
		"targets_collected": _collected_count,
		"benchmark_phase": _bench_phase,
		"stats": stats,
		"timestamp_unix": Time.get_unix_time_from_system()
	}
	var path := "user://benchmark_run_%d.json" % int(Time.get_unix_time_from_system())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "  "))
		f.close()
		_hud.set_status("Saved: " + path)
	else:
		_hud.set_status("Export failed: cannot write user://")

func _process(delta: float) -> void:
	if not _first_frame_done:
		_load_time_ms = float(Time.get_ticks_usec() - _boot_start_usec) / 1000.0
		_first_frame_done = true

	var frame_ms: float = delta * 1000.0
	_frame_ring[_ring_idx] = frame_ms
	_ring_idx = (_ring_idx + 1) % BUFFER_SIZE
	_ring_filled = mini(_ring_filled + 1, BUFFER_SIZE)

	if _bench_phase == "warmup":
		_bench_elapsed += delta
		if _bench_elapsed >= WARMUP_SEC:
			_bench_phase = "recording"
			_bench_elapsed = 0.0
			_hud.set_bench_label("Rec..")
			_hud.set_status("Recording frames (auto-finishes at 5m)")
	elif _bench_phase == "recording":
		_bench_elapsed += delta
		_recorded_frames.append(frame_ms)
		if _bench_elapsed >= RECORD_SEC:
			_bench_phase = "done"
			_hud.set_bench_label("Done")
			_hud.set_status("Run complete — tap JSON to export")

	# Day/night cycle
	if _cycle_enabled:
		_day_progress = fposmod(_day_progress + delta / CYCLE_DURATION, 1.0)
		_apply_day_night(_day_progress)

	# Movement input (keyboard + touch joystick)
	var move := _hud.move_vector
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move.x += 1.0
	if move.length() > 1.0:
		move = move.normalized()

	var sprinting: bool = _hud.sprint_active or Input.is_key_pressed(KEY_SHIFT)
	var speed: float = SPRINT_SPEED if sprinting else WALK_SPEED

	if move.length_squared() > 0.002:
		var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
		var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
		var wish := (right * move.x - fwd * move.y).normalized()
		var next_xz := _layout.resolve_player_collision(Vector2(
			_player.position.x + wish.x * speed * delta,
			_player.position.z + wish.z * speed * delta
		))
		_player.position.x = next_xz.x
		_player.position.z = next_xz.y
		var target_yaw: float = atan2(-wish.x, -wish.z)
		_player.rotation.y = lerp_angle(_player.rotation.y, target_yaw, minf(1.0, delta * 12.0))

	# Spring-arm orbit camera
	var focus := _player.position + Vector3(0.0, 1.45, 0.0)
	var cam_offset := Vector3(
		sin(_yaw) * cos(_pitch) * _cam_dist,
		sin(_pitch) * _cam_dist,
		cos(_yaw) * cos(_pitch) * _cam_dist
	)
	var cam_pos := focus + cam_offset
	cam_pos.y = maxf(cam_pos.y, 0.6)
	_camera.position = _camera.position.lerp(cam_pos, minf(1.0, delta * 14.0))
	_camera.look_at(focus, Vector3.UP)

	# Spin targets gently
	var t_now: float = Time.get_ticks_msec() * 0.001
	for i in range(_target_meshes.size()):
		if not _layout.targets[i]["collected"]:
			_target_meshes[i].rotation.y = t_now * 1.1 + i * 0.2

	# Prompt
	var nearest: int = _find_nearest_target()
	_hud.set_prompt("Tap Interact [E] to collect target" if nearest >= 0 else "")

	# Refresh HUD text at ~4 Hz
	_hud_timer += delta
	if _hud_timer >= 0.25:
		_hud_timer = 0.0
		var stats := _compute_stats(_frame_ring.slice(0, _ring_filled))
		_last_summary = stats
		var mem_mib: float = Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
		var peak_mib: float = Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0
		var draws: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var prims: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		var text := "FPS: %.1f (1%% low: %.1f) · %.1f ms\nP50/P95/P99: %.1f / %.1f / %.1f ms\nMem: %.1f MiB (peak %.1f MiB)\nDraws: %d · Prims: %d\nLoad: %.0f ms · Targets: %d / 50\nCycle: %d%%" % [
			stats["avg_fps"], stats["low_1pct_fps"], frame_ms,
			stats["p50_ms"], stats["p95_ms"], stats["p99_ms"],
			mem_mib, peak_mib, draws, prims,
			_load_time_ms, _collected_count, int(_day_progress * 100.0)
		]
		_hud.update_metrics(text, frame_ms)
