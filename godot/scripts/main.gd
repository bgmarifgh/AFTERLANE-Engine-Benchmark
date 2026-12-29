extends Node3D

const CYCLE_DURATION: float = 120.0
# Calibrated to Grab3D Hiker FK stride analysis (walk=1.52 m/s, run=2.75 m/s @ 1.0x)
const WALK_SPEED: float = 2.05
const JOG_SPEED: float = 3.85
const SPRINT_SPEED: float = 5.25
const GRAVITY: float = 20.0
const JUMP_VELOCITY: float = 7.4

const BASE_FOV: float = 64.0
const SPRINT_FOV: float = 68.0

const INTRO_DURATION: float = 2.8
const INTRO_START_YAW: float = -1.62
const INTRO_START_PITCH: float = 0.16
const INTRO_START_DIST: float = 4.6

const QUALITY_PRESETS: Array[Dictionary] = [
	{
		"name": "Low",
		"scale": 0.70,
		"shadows": false,
		"shadow_size": 512,
		"shadow_dist": 0.0,
		"tree_lod0_end": 26.0,
		"tree_lod1_end": 62.0,
		"tree_lod2_end": 145.0,
		"rock_lod0_end": 24.0,
		"rock_end": 52.0,
		"prop_end": 48.0,
		"bush_end": 38.0,
		"fern_end": 20.0,
		"grass_end": 0.0,
		"grass_on": false,
		"detail_end": 0.0,
		"detail_on": false,
		"cam_far": 1350.0,
		"filmic": false,
		"light_shafts": false,
		"refl_strength": 0.35
	},
	{
		"name": "Bal",
		"scale": 0.80,
		"shadows": true,
		"shadow_size": 512,
		"shadow_dist": 52.0,
		"tree_lod0_end": 40.0,
		"tree_lod1_end": 92.0,
		"tree_lod2_end": 190.0,
		"rock_lod0_end": 32.0,
		"rock_end": 74.0,
		"prop_end": 76.0,
		"bush_end": 58.0,
		"fern_end": 34.0,
		"grass_end": 36.0,
		"grass_on": true,
		"detail_end": 26.0,
		"detail_on": true,
		"cam_far": 1750.0,
		"filmic": true,
		"light_shafts": true,
		"refl_strength": 0.72
	},
	{
		"name": "High",
		"scale": 1.00,
		"shadows": true,
		"shadow_size": 1024,
		"shadow_dist": 85.0,
		"tree_lod0_end": 54.0,
		"tree_lod1_end": 122.0,
		"tree_lod2_end": 230.0,
		"rock_lod0_end": 44.0,
		"rock_end": 106.0,
		"prop_end": 108.0,
		"bush_end": 82.0,
		"fern_end": 48.0,
		"grass_end": 52.0,
		"grass_on": true,
		"detail_end": 40.0,
		"detail_on": true,
		"cam_far": 1850.0,
		"filmic": true,
		"light_shafts": true,
		"refl_strength": 1.00
	}
]

const PICKUP_COLORS: Array[Color] = [
	Color(0.76, 0.50, 0.24), # Wood Scrap
	Color(0.56, 0.66, 0.74), # Salvage Metal
	Color(0.54, 0.76, 0.34), # Ration Pack
	Color(0.24, 0.74, 0.88), # Water Canteen
	Color(0.88, 0.34, 0.32)  # Medkit
]

const ENV_GLB_DIR: String = "res://assets/environment/"

var _layout: WorldLayout
var _survival: SurvivalState
var _telemetry: TelemetryRecorder
var _hud: SurvivalHud
var _state_store: WorldStateStore
var _sector_manager: SectorManager
var _streamer: WorldStreamer

var _shared_mat: StandardMaterial3D
var _terrain_mat: Material
var _weather: WeatherController
var _wind_foliage_mats: Array = []
var _wind_bark_mats: Array = []
var _shared_tree_lod1_meshes: Array[ArrayMesh] = []
var _shared_tree_lod2_meshes: Array[ArrayMesh] = []
var _shared_rock_mesh: Mesh
var _shared_rock_mat: Material
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _camera: Camera3D
var _player: Node3D
var _player_char: PlayerCharacter
var _car: DrivableCar
var _town_info: Dictionary = {}
var _e4_info: Dictionary = {}
var _object_pool: ObjectPool
var _audio_mgr: AudioManager
var _reflection_probe: ReflectionProbe
var _reflection_probe_west: ReflectionProbe
var _water_mat_ref: Material
var _light_shaft_nodes: Array = []
var _light_shaft_mat: StandardMaterial3D
var _bloom_enabled: bool = true
var _refl_enabled: bool = true
var _hud_scale: float = 1.0
var _night_light_mats: Array = []
var _light_cones: Array = []
var _interior_lights: Array = []
var _warn_light_mat: StandardMaterial3D
var _blink_warn_t: float = 0.0
var _prev_sector_coord: Vector2i = Vector2i(0, 0)
var _sector_cross_timer: float = 0.0
var _dust_puff_timer: float = 0.0
var _in_vehicle: bool = false
var _vehicle_cam_mode: int = 0 # 0 = Chase, 1 = Cabin
var _vehicle_cam_yaw_off: float = 0.0

var _tree_chunks_data: Array[Dictionary] = []
var _rock_chunks_data: Array[Dictionary] = []
var _bush_chunks_data: Array[Dictionary] = []
var _log_chunks_data: Array[Dictionary] = []
var _stump_chunks_data: Array[Dictionary] = []
var _fern_chunks_data: Array[Dictionary] = []
var _grass_chunks_data: Array[Dictionary] = []
var _branch_chunks_data: Array[Dictionary] = []
var _stone_chunks_data: Array[Dictionary] = []
var _debris_chunks_data: Array[Dictionary] = []
var _pickup_mm: MultiMesh
var _beacon: MeshInstance3D

var _campfire_flame: MeshInstance3D
var _campfire_flame_inner: MeshInstance3D
var _campfire_embers: CPUParticles3D
var _campfire_smoke: CPUParticles3D
var _campfire_light: OmniLight3D
var _fx_enabled: bool = true

var _quality_idx: int = 1 # Default: Balanced
var _is_first_person: bool = false
var _yaw: float = -1.35 # Looks east-southeast across campfire, road, drivable car & Millbrook Crossing
var _pitch: float = deg_to_rad(10.0)
var _cam_dist: float = 6.2
var _car_cam_dist: float = 7.4
var _cam_mouse_drag: bool = false
var _head_bob_t: float = 0.0
var _intro_active: bool = true
var _intro_timer: float = 0.0
var _last_horiz_speed: float = 0.0

var _vel_y: float = 0.0
var _grounded: bool = true

var _day_number: int = 1
var _day_progress: float = 0.31 # Crisp early morning sunlight (~07:26) framing terrain relief
var _cycle_enabled: bool = true
var _sky_update_timer: float = 0.0
var _weather_car_timer: float = 0.0
var _last_day_f: float = 0.7
var _last_twilight_w: float = 0.3

var _boot_start_usec: int = 0
var _first_frame_done: bool = false
var _slow_tick_timer: float = 0.0
var _minimap_tick_timer: float = 0.0
var _lod_visible_trees: int = 0
var _lod_visible_bushes: int = 0
var _lod_visible_ferns: int = 0
var _lod_visible_grass: int = 0
var _lod0_tree_chunks: int = 0
var _lod1_tree_chunks: int = 0
var _lod2_tree_chunks: int = 0
var _shadow_tree_chunks: int = 0
var _current_zone: String = "open_clearing"

func _ready() -> void:
	_boot_start_usec = Time.get_ticks_usec()
	_layout = WorldLayout.new()
	_survival = SurvivalState.new()
	_telemetry = TelemetryRecorder.new()
	_shared_mat = MeshFactory.make_matte_vertex_material()

	_setup_environment_and_sun()
	_build_terrain()
	_build_distant_hills()
	_build_building()
	_town_info = TownBuilder.build_town(self, _layout)
	_e4_info = E4WorldBuilder.build_e4(self, _layout)
	_collect_district_lights()
	_build_hero_props()
	_build_chunked_environment()
	_build_logs_and_stumps()
	_build_bushes()
	_build_micro_ground_details()
	_setup_weather()
	_setup_audio_and_pool()
	_build_pickups()
	_build_campfire()
	_build_drivable_car()
	_build_player()
	_build_camera()
	_build_hud()
	_setup_world_streaming()

	_apply_quality_preset(_quality_idx, false)
	_apply_day_night(_day_progress)
	_hud.set_weather_label(_weather.get_short_label(), _weather.auto_cycle)
	_hud.set_bloom_label(_bloom_enabled)
	_hud.set_reflections_label(_refl_enabled)
	_update_chunk_lods()
	_hud.update_survival(_survival)

func _collect_district_lights() -> void:
	_night_light_mats.clear()
	_light_cones.clear()
	_interior_lights.clear()
	var t_mats: Variant = _town_info.get("night_light_mats", [])
	if t_mats is Array:
		for m in t_mats:
			_night_light_mats.append(m)
	var t_cones: Variant = _town_info.get("light_cones", [])
	if t_cones is Array:
		for c in t_cones:
			_light_cones.append(c)
	for info in [_town_info, _e4_info]:
		var i_lights: Variant = info.get("interior_lights", [])
		if i_lights is Array:
			for l in i_lights:
				_interior_lights.append(l)
	var wmat: Variant = _e4_info.get("warn_light_mat", null)
	if wmat is StandardMaterial3D:
		_warn_light_mat = wmat
	_water_mat_ref = _e4_info.get("water_mat", null) as Material
	_light_shaft_nodes.clear()
	var e4_shafts: Variant = _e4_info.get("light_shaft_nodes", [])
	if e4_shafts is Array:
		for sn in (e4_shafts as Array):
			_light_shaft_nodes.append(sn)
	var smat: Variant = _e4_info.get("light_shaft_mat", null)
	if smat is StandardMaterial3D:
		_light_shaft_mat = smat
	# Lightweight forest-clearing volumetric-style sun-shaft haze cards (2 additive quads, zero shadows, OFF on Low)
	if _light_shaft_mat != null:
		var c_mesh := QuadMesh.new()
		c_mesh.size = Vector2(5.2, 16.0)
		var clearing_pts: Array[Vector3] = [Vector3(-11.0, WorldLayout.sample_height(-11.0, 2.0) + 7.2, 2.0), Vector3(14.5, WorldLayout.sample_height(14.5, 19.0) + 7.6, 19.0)]
		for ci in range(clearing_pts.size()):
			var cs := MeshInstance3D.new()
			cs.name = "ClearingSunShaft_%d" % ci
			cs.mesh = c_mesh
			cs.material_override = _light_shaft_mat
			cs.position = clearing_pts[ci]
			cs.rotation = Vector3(0.0, 0.55 + float(ci) * 0.85, 0.30)
			cs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cs.visibility_range_end = 110.0
			add_child(cs)
			_light_shaft_nodes.append(cs)

func _setup_audio_and_pool() -> void:
	_object_pool = ObjectPool.new()
	_object_pool.name = "ObjectPool"
	add_child(_object_pool)
	_object_pool.setup(self, 16, 6)

	_audio_mgr = AudioManager.new()
	_audio_mgr.name = "AudioManager"
	add_child(_audio_mgr)
	_audio_mgr.setup(_object_pool)

func _setup_environment_and_sun() -> void:
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_curve = 0.14
	_sky_mat.ground_curve = 0.06
	_sky_mat.sun_angle_max = 18.0
	_sky_mat.sun_curve = 0.08
	_sky_mat.energy_multiplier = 1.0

	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.55, 0.62, 0.68)
	_env.ambient_light_energy = 0.66
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	_env.fog_density = 0.0012
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.05
	_env.adjustment_saturation = 0.94
	_env.adjustment_brightness = 1.0
	_env.glow_enabled = _bloom_enabled
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	_env.glow_hdr_threshold = 1.05
	_env.glow_intensity = 0.22
	_env.glow_strength = 0.65
	_env.glow_bloom = 0.06
	_env.set_glow_level(0, 0.35)
	_env.set_glow_level(1, 0.55)
	_env.set_glow_level(2, 0.45)
	_env.set_glow_level(3, 0.20)

	var world_env := WorldEnvironment.new()
	world_env.environment = _env
	add_child(world_env)

	# Two static mobile ReflectionProbes (UPDATE_ONCE) covering Hub/Millbrook & Westgate Depot/River
	_reflection_probe = ReflectionProbe.new()
	_reflection_probe.name = "HubReflectionProbe"
	_reflection_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	_reflection_probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	_reflection_probe.size = Vector3(180.0, 40.0, 180.0)
	_reflection_probe.position = Vector3(24.0, 12.0, 14.0)
	_reflection_probe.intensity = 0.64
	_reflection_probe.max_distance = 170.0
	_reflection_probe.visible = _refl_enabled
	add_child(_reflection_probe)

	_reflection_probe_west = ReflectionProbe.new()
	_reflection_probe_west.name = "WestgateReflectionProbe"
	_reflection_probe_west.update_mode = ReflectionProbe.UPDATE_ONCE
	_reflection_probe_west.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	_reflection_probe_west.size = Vector3(120.0, 36.0, 130.0)
	_reflection_probe_west.position = Vector3(-72.0, 12.0, 6.0)
	_reflection_probe_west.intensity = 0.58
	_reflection_probe_west.max_distance = 135.0
	_reflection_probe_west.visible = _refl_enabled
	add_child(_reflection_probe_west)

	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.05
	_sun.shadow_normal_bias = 1.6
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 52.0
	_sun.directional_shadow_pancake_size = 20.0
	add_child(_sun)

func _build_terrain() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = MeshFactory.build_terrain_mesh(80)
	_terrain_mat = MeshFactory.make_terrain_shader_material()
	mi.material_override = _terrain_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _build_distant_hills() -> void:
	var hills := MeshInstance3D.new()
	hills.name = "DistantHorizonHills"
	hills.mesh = MeshFactory.build_distant_hills_mesh()
	hills.material_override = _shared_mat
	hills.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hills)

func _build_building() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "AbandonedShelter"
	mi.mesh = MeshFactory.build_building_mesh()
	mi.position = Vector3(0.0, WorldLayout.sample_height(0.0, 0.0), 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)

func _find_first_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_first_mesh_instance(child)
		if found != null:
			return found
	return null

func _load_glb_scene(asset_name: String) -> PackedScene:
	var path: String = ENV_GLB_DIR + asset_name + ".glb"
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path) as PackedScene
	return null

func _extract_glb_mesh_and_mat(asset_name: String) -> Dictionary:
	var scene := _load_glb_scene(asset_name)
	if scene == null:
		return {}
	var inst := scene.instantiate()
	var mi := _find_first_mesh_instance(inst)
	var result: Dictionary = {}
	if mi != null and mi.mesh != null:
		var mat: Material = mi.get_active_material(0)
		result = {"mesh": mi.mesh, "material": mat}
	inst.free()
	return result

func _build_hero_props() -> void:
	var cache: Dictionary = {}
	for i in range(_layout.hero_props.size()):
		var hp: Dictionary = _layout.hero_props[i]
		var asset_name: String = str(hp["asset"])
		if not cache.has(asset_name):
			cache[asset_name] = _load_glb_scene(asset_name)
		var scene: PackedScene = cache[asset_name]
		if scene == null:
			continue
		var node := scene.instantiate() as Node3D
		if node == null:
			continue
		node.name = "HeroProp_%s_%d" % [asset_name, i]
		node.position = Vector3(float(hp["x"]), float(hp["y"]), float(hp["z"]))
		node.rotation.y = float(hp["rot_y"])
		node.scale = hp["scale"] as Vector3
		_set_shadow_recursive(node, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		add_child(node)

func _set_shadow_recursive(node: Node, mode: GeometryInstance3D.ShadowCastingSetting) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = mode
	for child in node.get_children():
		_set_shadow_recursive(child, mode)

func _build_chunked_environment() -> void:
	var bark_mat: Material = MeshFactory.make_wind_bark_material("bark_albedo.jpg", "bark_normal.jpg", Color.WHITE, 0.90, 0.14, 6.5)
	var dead_bark_mat: Material = MeshFactory.make_wind_bark_material("bark_albedo.jpg", "bark_normal.jpg", Color(0.66, 0.64, 0.59), 0.95, 0.08, 6.5)
	_wind_bark_mats.append(bark_mat)
	_wind_bark_mats.append(dead_bark_mat)

	var spruce_leaf: Material = MeshFactory.make_wind_foliage_material("foliage_spruce.png", 0.42, 0.14, 6.5)
	var pine_leaf: Material = MeshFactory.make_wind_foliage_material("foliage_pine.png", 0.40, 0.14, 6.5)
	var broad_leaf: Material = MeshFactory.make_wind_foliage_material("foliage_broadleaf.png", 0.44, 0.14, 6.5)
	_wind_foliage_mats.append(spruce_leaf)
	_wind_foliage_mats.append(pine_leaf)
	_wind_foliage_mats.append(broad_leaf)
	var variant_leaf_mats: Array[Material] = [
		spruce_leaf,
		pine_leaf,
		broad_leaf,
		spruce_leaf,
		broad_leaf,
		broad_leaf # unused for dead snag (variant 5)
	]

	var tree_lod0_meshes: Array[ArrayMesh] = []
	var tree_lod1_meshes: Array[ArrayMesh] = []
	var tree_lod2_meshes: Array[ArrayMesh] = []
	for sp in range(6):
		var bm: Material = dead_bark_mat if sp == 5 else bark_mat
		tree_lod0_meshes.append(MeshFactory.build_tree_mesh(sp, 0, bm, variant_leaf_mats[sp]))
		tree_lod1_meshes.append(MeshFactory.build_tree_mesh(sp, 1, bm, variant_leaf_mats[sp]))
		tree_lod2_meshes.append(MeshFactory.build_tree_mesh(sp, 2, bm, variant_leaf_mats[sp]))
	_shared_tree_lod1_meshes = tree_lod1_meshes
	_shared_tree_lod2_meshes = tree_lod2_meshes

	# Spawn multi-layer extreme-detail procedural hero trees around the roadside clearing
	# (roots, fluted bark, knots, bracket fungi, 3-order branches, thousands of instanced leaf blades!).
	# Kept strictly to the hero clearing (NOT every sector) per mobile ES 3.0 tier discipline.
	var hero_tree_root := Node3D.new()
	hero_tree_root.name = "HeroExtremeTrees"
	add_child(hero_tree_root)
	var hero_specs := [
		{"sp": 2, "x":  8.6, "z":  5.2, "seed": 4102, "yaw": 0.4},  # Broadleaf oak beside parked Charger
		{"sp": 0, "x": -9.2, "z":  6.8, "seed": 4118, "yaw": 1.3},  # Mature spruce left of shelter
		{"sp": 1, "x": 12.8, "z": -1.6, "seed": 4135, "yaw": 2.4},  # Scots pine across shoulder
		{"sp": 2, "x": -11.4, "z": -3.2, "seed": 4151, "yaw": 3.8}, # Second varied oak / golden hue
		{"sp": 5, "x":  6.2, "z": -6.8, "seed": 4177, "yaw": 0.9}   # Dead standing snag w/ shelf fungi
	]
	var hero_leaf_mats := {
		0: ExtremeTreeBuilder._make_instanced_leaf_material(0),
		1: ExtremeTreeBuilder._make_instanced_leaf_material(1),
		2: ExtremeTreeBuilder._make_instanced_leaf_material(2)
	}
	var hero_fungi_mat := ExtremeTreeBuilder._make_fungi_material()
	var total_hero_leaves: int = 0
	var total_hero_tris: int = 0
	for hs in hero_specs:
		var sp_id: int = int(hs["sp"])
		var hbm: Material = dead_bark_mat if sp_id == 5 else bark_mat
		var hlm: Material = hero_leaf_mats.get(sp_id, null)
		var info: Dictionary = ExtremeTreeBuilder.build_hero_tree_assembly(
			sp_id, int(hs["seed"]), MicroGeometrySystem.DetailTier.TIER_HIGH, hbm, hlm, hero_fungi_mat
		)
		var tn: Node3D = info["node"] as Node3D
		var hx: float = float(hs["x"])
		var hz: float = float(hs["z"])
		tn.position = Vector3(hx, WorldLayout.sample_height(hx, hz) - 0.04, hz)
		tn.rotation.y = float(hs["yaw"])
		hero_tree_root.add_child(tn)
		var st_d: Dictionary = info["stats"]
		total_hero_leaves += int(st_d.get("leaf_instances", 0))
		total_hero_tris += int(st_d.get("effective_tris", 0))
	MicroGeometrySystem.register_asset_stats("hero_extreme_trees", {
		"count": hero_specs.size(),
		"total_leaf_instances": total_hero_leaves,
		"total_effective_tris": total_hero_tris,
		"tier": "HIGH"
	})

	# Real CC0 photogrammetry boulder for instanced rock chunks (fallback if missing)
	var rock0_info := _extract_glb_mesh_and_mat("boulder_01")
	var rock1_info := _extract_glb_mesh_and_mat("boulder_01_lod1")
	var rock_lod0_mesh: Mesh = rock0_info.get("mesh", null) as Mesh
	var rock_lod0_mat: Material = rock0_info.get("material", _shared_mat) as Material
	var rock_lod1_mesh: Mesh = rock1_info.get("mesh", rock_lod0_mesh) as Mesh
	var rock_lod1_mat: Material = rock1_info.get("material", rock_lod0_mat) as Material
	if rock_lod1_mat is StandardMaterial3D:
		var rm1_std := (rock_lod1_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
		var rn_tex := MeshFactory.load_tex("rock_normal.jpg")
		var ro_tex := MeshFactory.load_tex("rock_orm.png")
		if rn_tex != null:
			rm1_std.normal_enabled = true
			rm1_std.normal_texture = rn_tex
			rm1_std.normal_scale = 0.85
		if ro_tex != null:
			rm1_std.orm_texture = ro_tex
			rm1_std.ao_enabled = true
			rm1_std.ao_light_affect = 0.42
			rm1_std.roughness = 1.0
			rm1_std.metallic = 1.0
		rm1_std.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
		rock_lod1_mat = rm1_std
	_shared_rock_mesh = rock_lod1_mesh
	_shared_rock_mat = rock_lod1_mat

	var total_chunks: int = WorldLayout.CHUNK_GRID * WorldLayout.CHUNK_GRID
	var half: float = WorldLayout.HALF_WORLD
	var cs: float = WorldLayout.CHUNK_SIZE

	for idx in range(total_chunks):
		var gx: int = idx % WorldLayout.CHUNK_GRID
		var gz: int = idx / WorldLayout.CHUNK_GRID
		var cx: float = -half + (float(gx) + 0.5) * cs
		var cz: float = -half + (float(gz) + 0.5) * cs
		var center := Vector3(cx, WorldLayout.sample_height(cx, cz), cz)

		# Split trees per chunk by the 6 E2 variants
		var t_list: Array = _layout.tree_chunks[idx]
		if not t_list.is_empty():
			var buckets: Array = [[], [], [], [], [], []]
			for t in t_list:
				var sp: int = clampi(int(t.get("species", 0)), 0, 5)
				(buckets[sp] as Array).append(t)

			var lod0_nodes: Array[MultiMeshInstance3D] = []
			var lod1_nodes: Array[MultiMeshInstance3D] = []
			var lod2_nodes: Array[MultiMeshInstance3D] = []
			var chunk_tree_count: int = 0

			for sp in range(6):
				var sp_list: Array = buckets[sp]
				if sp_list.is_empty():
					continue
				var mm0 := MultiMesh.new()
				mm0.transform_format = MultiMesh.TRANSFORM_3D
				mm0.use_colors = true
				mm0.mesh = tree_lod0_meshes[sp]
				mm0.instance_count = sp_list.size()

				var mm1 := MultiMesh.new()
				mm1.transform_format = MultiMesh.TRANSFORM_3D
				mm1.use_colors = true
				mm1.mesh = tree_lod1_meshes[sp]
				mm1.instance_count = sp_list.size()

				var mm2 := MultiMesh.new()
				mm2.transform_format = MultiMesh.TRANSFORM_3D
				mm2.use_colors = true
				mm2.mesh = tree_lod2_meshes[sp]
				mm2.instance_count = sp_list.size()

				for i in range(sp_list.size()):
					var t: Dictionary = sp_list[i]
					var s: float = float(t["scale"])
					var age_t: float = float(t["age_tint"])
					var local_pos := Vector3(float(t["x"]) - center.x, float(t["y"]) - center.y, float(t["z"]) - center.z)
					var basis := Basis(Vector3.UP, float(t["rot_y"])) * Basis(Vector3.RIGHT, float(t.get("tilt_x", 0.0))) * Basis(Vector3.BACK, float(t.get("tilt_z", 0.0)))
					basis = basis.scaled(Vector3(s, s, s))
					var xform := Transform3D(basis, local_pos)
					var tint: Color
					if sp == 5:
						tint = Color(0.76, 0.75, 0.72).lerp(Color(0.95, 0.92, 0.88), age_t)
					elif sp == 3 or sp == 4:
						tint = Color(0.90, 0.95, 0.86).lerp(Color(1.04, 1.00, 0.88), age_t)
					else:
						tint = Color(0.86, 0.88, 0.84).lerp(Color(1.05, 0.98, 0.84), age_t)
					mm0.set_instance_transform(i, xform)
					mm0.set_instance_color(i, tint)
					mm1.set_instance_transform(i, xform)
					mm1.set_instance_color(i, tint)
					mm2.set_instance_transform(i, xform)
					mm2.set_instance_color(i, tint)

				var n0 := MultiMeshInstance3D.new()
				n0.multimesh = mm0
				n0.position = center
				n0.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				add_child(n0)
				lod0_nodes.append(n0)

				var n1 := MultiMeshInstance3D.new()
				n1.multimesh = mm1
				n1.position = center
				n1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				n1.visible = false
				add_child(n1)
				lod1_nodes.append(n1)

				var n2 := MultiMeshInstance3D.new()
				n2.multimesh = mm2
				n2.position = center
				n2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				n2.visible = false
				add_child(n2)
				lod2_nodes.append(n2)

				chunk_tree_count += sp_list.size()

			_tree_chunks_data.append({
				"center": center,
				"lod0_nodes": lod0_nodes,
				"lod1_nodes": lod1_nodes,
				"lod2_nodes": lod2_nodes,
				"count": chunk_tree_count
			})

		# Instanced CC0 boulders in this chunk (shadows disabled for mobile fill-rate savings)
		var r_list: Array = _layout.rock_chunks[idx]
		if not r_list.is_empty() and rock_lod0_mesh != null:
			var rm0 := MultiMesh.new()
			rm0.transform_format = MultiMesh.TRANSFORM_3D
			rm0.use_colors = true
			rm0.mesh = rock_lod0_mesh
			rm0.instance_count = r_list.size()

			var rm1 := MultiMesh.new()
			rm1.transform_format = MultiMesh.TRANSFORM_3D
			rm1.use_colors = true
			rm1.mesh = rock_lod1_mesh
			rm1.instance_count = r_list.size()

			for i in range(r_list.size()):
				var r: Dictionary = r_list[i]
				var local_pos := Vector3(float(r["x"]) - center.x, float(r["y"]) - center.y, float(r["z"]) - center.z)
				var basis := Basis(Vector3.UP, float(r["rot_y"])).scaled(Vector3(float(r["sx"]), float(r["sy"]), float(r["sz"])))
				var xform := Transform3D(basis, local_pos)
				var sh: float = float(r["shade"])
				var tint := Color(sh, sh * 0.99, sh * 0.96)
				rm0.set_instance_transform(i, xform)
				rm0.set_instance_color(i, tint)
				rm1.set_instance_transform(i, xform)
				rm1.set_instance_color(i, tint)

			var rn0 := MultiMeshInstance3D.new()
			rn0.multimesh = rm0
			rn0.material_override = rock_lod0_mat
			rn0.position = center
			rn0.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(rn0)

			var rn1 := MultiMeshInstance3D.new()
			rn1.multimesh = rm1
			rn1.material_override = rock_lod1_mat
			rn1.position = center
			rn1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rn1.visible = false
			add_child(rn1)

			_rock_chunks_data.append({"center": center, "lod0": rn0, "lod1": rn1})

func _build_logs_and_stumps() -> void:
	var log_info := _extract_glb_mesh_and_mat("dead_tree_trunk")
	var stump_info := _extract_glb_mesh_and_mat("tree_stump_01")
	var log_mesh: Mesh = log_info.get("mesh", null) as Mesh
	var log_mat: Material = log_info.get("material", _shared_mat) as Material
	var stump_mesh: Mesh = stump_info.get("mesh", null) as Mesh
	var stump_mat: Material = stump_info.get("material", _shared_mat) as Material

	var half: float = WorldLayout.HALF_WORLD
	var cs: float = WorldLayout.CHUNK_SIZE
	for idx in range(WorldLayout.CHUNK_GRID * WorldLayout.CHUNK_GRID):
		var gx: int = idx % WorldLayout.CHUNK_GRID
		var gz: int = idx / WorldLayout.CHUNK_GRID
		var cx: float = -half + (float(gx) + 0.5) * cs
		var cz: float = -half + (float(gz) + 0.5) * cs
		var center := Vector3(cx, WorldLayout.sample_height(cx, cz), cz)

		var l_list: Array = _layout.log_chunks[idx]
		if not l_list.is_empty() and log_mesh != null:
			var lmm := MultiMesh.new()
			lmm.transform_format = MultiMesh.TRANSFORM_3D
			lmm.use_colors = false
			lmm.mesh = log_mesh
			lmm.instance_count = l_list.size()
			for i in range(l_list.size()):
				var lg: Dictionary = l_list[i]
				var s: float = float(lg["scale"])
				var local_pos := Vector3(float(lg["x"]) - center.x, float(lg["y"]) - center.y, float(lg["z"]) - center.z)
				var basis := Basis(Vector3.UP, float(lg["rot_y"])) * Basis(Vector3.BACK, float(lg.get("pitch", 0.0)))
				lmm.set_instance_transform(i, Transform3D(basis.scaled(Vector3(s, s, s)), local_pos))
			var lnode := MultiMeshInstance3D.new()
			lnode.multimesh = lmm
			lnode.material_override = log_mat
			lnode.position = center
			lnode.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lnode.visibility_range_end = 76.0 + 46.0
			add_child(lnode)
			_log_chunks_data.append({"center": center, "node": lnode})

		var st_list: Array = _layout.stump_chunks[idx]
		if not st_list.is_empty() and stump_mesh != null:
			var smm := MultiMesh.new()
			smm.transform_format = MultiMesh.TRANSFORM_3D
			smm.use_colors = false
			smm.mesh = stump_mesh
			smm.instance_count = st_list.size()
			for i in range(st_list.size()):
				var st_item: Dictionary = st_list[i]
				var s: float = float(st_item["scale"])
				var local_pos := Vector3(float(st_item["x"]) - center.x, float(st_item["y"]) - center.y, float(st_item["z"]) - center.z)
				var basis := Basis(Vector3.UP, float(st_item["rot_y"])).scaled(Vector3(s, s, s))
				smm.set_instance_transform(i, Transform3D(basis, local_pos))
			var snode := MultiMeshInstance3D.new()
			snode.multimesh = smm
			snode.material_override = stump_mat
			snode.position = center
			snode.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			snode.visibility_range_end = 76.0 + 46.0
			add_child(snode)
			_stump_chunks_data.append({"center": center, "node": snode})

func _build_bushes() -> void:
	var bush_leaf_mat: Material = MeshFactory.make_wind_foliage_material("foliage_broadleaf.png", 0.44, 0.12, 1.5)
	_wind_foliage_mats.append(bush_leaf_mat)
	var bush_meshes: Array[ArrayMesh] = [
		MeshFactory.build_bush_mesh(0, bush_leaf_mat),
		MeshFactory.build_bush_mesh(1, bush_leaf_mat)
	]
	var half: float = WorldLayout.HALF_WORLD
	var cs: float = WorldLayout.CHUNK_SIZE
	for idx in range(WorldLayout.CHUNK_GRID * WorldLayout.CHUNK_GRID):
		var b_list: Array = _layout.bush_chunks[idx]
		if b_list.is_empty():
			continue
		var gx: int = idx % WorldLayout.CHUNK_GRID
		var gz: int = idx / WorldLayout.CHUNK_GRID
		var cx: float = -half + (float(gx) + 0.5) * cs
		var cz: float = -half + (float(gz) + 0.5) * cs
		var center := Vector3(cx, WorldLayout.sample_height(cx, cz), cz)
		var v_buckets: Array = [[], []]
		for b in b_list:
			var v: int = clampi(int(b.get("variant", 0)), 0, 1)
			(v_buckets[v] as Array).append(b)
		var nodes: Array[MultiMeshInstance3D] = []
		for v in range(2):
			var vl: Array = v_buckets[v]
			if vl.is_empty():
				continue
			var bmm := MultiMesh.new()
			bmm.transform_format = MultiMesh.TRANSFORM_3D
			bmm.use_colors = true
			bmm.mesh = bush_meshes[v]
			bmm.instance_count = vl.size()
			for i in range(vl.size()):
				var b: Dictionary = vl[i]
				var s: float = float(b["scale"])
				var local_pos := Vector3(float(b["x"]) - center.x, float(b["y"]) - center.y, float(b["z"]) - center.z)
				var basis := Basis(Vector3.UP, float(b["rot_y"])).scaled(Vector3(s, s * 0.92, s))
				bmm.set_instance_transform(i, Transform3D(basis, local_pos))
				var tint: Color = Color(0.84, 0.86, 0.78).lerp(Color(1.00, 0.92, 0.80), float(b["tint"])) if v == 0 else Color(0.76, 0.68, 0.56).lerp(Color(0.95, 0.84, 0.68), float(b["tint"]))
				bmm.set_instance_color(i, tint)
			var bnode := MultiMeshInstance3D.new()
			bnode.multimesh = bmm
			bnode.position = center
			bnode.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bnode.visibility_range_end = 58.0 + 46.0 # +46m covers 64m chunk half-diagonal (45.25m)
			add_child(bnode)
			nodes.append(bnode)
		_bush_chunks_data.append({"center": center, "nodes": nodes, "count": b_list.size()})

func _build_micro_ground_details() -> void:
	## 8x8 (32m) micro-chunks for near-player details (half-diagonal 22.6m -> +23m margin).
	var fern_mat: Material = MeshFactory.make_wind_foliage_material("foliage_fern.png", 0.38, 0.08, 0.9)
	_wind_foliage_mats.append(fern_mat)
	var fern_mesh := MeshFactory.build_fern_mesh()

	var grass_mat: Material = MeshFactory.make_wind_foliage_material("foliage_grass.png", 0.40, 0.11, 0.7)
	_wind_foliage_mats.append(grass_mat)
	var grass_mesh := MeshFactory.build_grass_tuft_mesh()

	var branch_mat := MeshFactory.make_pbr_material("bark_albedo.jpg", "bark_normal.jpg", 0.96, 1.0, 0.90)
	branch_mat.vertex_color_use_as_albedo = true
	var branch_mesh := MeshFactory.build_branch_mesh()

	var stone_mat := MeshFactory.make_pbr_material("rock_albedo.jpg", "", 0.95, 1.0, 0.0)
	stone_mat.vertex_color_use_as_albedo = true
	var stone_mesh := MeshFactory.build_stone_patch_mesh()

	var debris_mat := MeshFactory.make_foliage_material("foliage_broadleaf.png", 0.42)
	var debris_mesh := MeshFactory.build_debris_mesh()

	var half: float = WorldLayout.HALF_WORLD
	var dcs: float = WorldLayout.DETAIL_CHUNK_SIZE
	for idx in range(WorldLayout.DETAIL_CHUNK_GRID * WorldLayout.DETAIL_CHUNK_GRID):
		var gx: int = idx % WorldLayout.DETAIL_CHUNK_GRID
		var gz: int = idx / WorldLayout.DETAIL_CHUNK_GRID
		var cx: float = -half + (float(gx) + 0.5) * dcs
		var cz: float = -half + (float(gz) + 0.5) * dcs
		var center := Vector3(cx, WorldLayout.sample_height(cx, cz), cz)

		# Ferns
		var f_list: Array = _layout.fern_chunks[idx]
		if not f_list.is_empty():
			var fmm := MultiMesh.new()
			fmm.transform_format = MultiMesh.TRANSFORM_3D
			fmm.use_colors = true
			fmm.mesh = fern_mesh
			fmm.instance_count = f_list.size()
			for i in range(f_list.size()):
				var f: Dictionary = f_list[i]
				var local_pos := Vector3(float(f["x"]) - center.x, float(f["y"]) - center.y, float(f["z"]) - center.z)
				var basis := Basis(Vector3.UP, float(f["rot_y"])).scaled(Vector3(float(f["sx"]), float(f["sy"]), float(f["sx"])))
				fmm.set_instance_transform(i, Transform3D(basis, local_pos))
				fmm.set_instance_color(i, Color(0.80, 0.86, 0.72).lerp(Color(1.0, 0.96, 0.82), float(f["tint"])))
			var fnode := MultiMeshInstance3D.new()
			fnode.multimesh = fmm
			fnode.material_override = fern_mat
			fnode.position = center
			fnode.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fnode.visibility_range_end = 34.0 + 23.0
			add_child(fnode)
			_fern_chunks_data.append({"center": center, "node": fnode, "count": f_list.size()})

		# Grass tufts
		var g_list: Array = _layout.grass_chunks[idx]
		if not g_list.is_empty():
			var gmm := MultiMesh.new()
			gmm.transform_format = MultiMesh.TRANSFORM_3D
			gmm.use_colors = true
			gmm.mesh = grass_mesh
			gmm.instance_count = g_list.size()
			for i in range(g_list.size()):
				var g: Dictionary = g_list[i]
				var sx: float = float(g["sx"])
				var sy: float = float(g["sy"])
				var local_pos := Vector3(float(g["x"]) - center.x, float(g["y"]) - center.y, float(g["z"]) - center.z)
				var basis := Basis(Vector3.UP, float(g["rot_y"])).scaled(Vector3(sx, sy, sx))
				gmm.set_instance_transform(i, Transform3D(basis, local_pos))
				gmm.set_instance_color(i, Color(0.84, 0.84, 0.78).lerp(Color(1.02, 0.96, 0.84), float(g["tint"])))
			var gnode := MultiMeshInstance3D.new()
			gnode.multimesh = gmm
			gnode.material_override = grass_mat
			gnode.position = center
			gnode.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gnode.visibility_range_end = 36.0 + 23.0
			add_child(gnode)
			_grass_chunks_data.append({"center": center, "node": gnode, "count": g_list.size()})

		# Fallen branches
		var br_list: Array = _layout.branch_chunks[idx]
		if not br_list.is_empty():
			var brmm := MultiMesh.new()
			brmm.transform_format = MultiMesh.TRANSFORM_3D
			brmm.use_colors = true
			brmm.mesh = branch_mesh
			brmm.instance_count = br_list.size()
			for i in range(br_list.size()):
				var br: Dictionary = br_list[i]
				var s: float = float(br["scale"])
				var sh: float = float(br["shade"])
				var local_pos := Vector3(float(br["x"]) - center.x, float(br["y"]) - center.y, float(br["z"]) - center.z)
				var basis := Basis(Vector3.UP, float(br["rot_y"])).scaled(Vector3(s, s, s))
				brmm.set_instance_transform(i, Transform3D(basis, local_pos))
				brmm.set_instance_color(i, Color(sh * 0.88, sh * 0.82, sh * 0.76))
			var brnode := MultiMeshInstance3D.new()
			brnode.multimesh = brmm
			brnode.material_override = branch_mat
			brnode.position = center
			brnode.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			brnode.visibility_range_end = 26.0 + 23.0
			add_child(brnode)
			_branch_chunks_data.append({"center": center, "node": brnode})

		# Exposed stone patches
		var sp_list: Array = _layout.stone_chunks[idx]
		if not sp_list.is_empty():
			var spmm := MultiMesh.new()
			spmm.transform_format = MultiMesh.TRANSFORM_3D
			spmm.use_colors = true
			spmm.mesh = stone_mesh
			spmm.instance_count = sp_list.size()
			for i in range(sp_list.size()):
				var sp_item: Dictionary = sp_list[i]
				var sx: float = float(sp_item["sx"])
				var sy: float = float(sp_item["sy"])
				var sh: float = float(sp_item["shade"])
				var local_pos := Vector3(float(sp_item["x"]) - center.x, float(sp_item["y"]) - center.y, float(sp_item["z"]) - center.z)
				var basis := Basis(Vector3.UP, float(sp_item["rot_y"])).scaled(Vector3(sx, sy, sx))
				spmm.set_instance_transform(i, Transform3D(basis, local_pos))
				spmm.set_instance_color(i, Color(sh, sh * 0.98, sh * 0.94))
			var spnode := MultiMeshInstance3D.new()
			spnode.multimesh = spmm
			spnode.material_override = stone_mat
			spnode.position = center
			spnode.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			spnode.visibility_range_end = 26.0 + 23.0
			add_child(spnode)
			_stone_chunks_data.append({"center": center, "node": spnode})

		# Scattered fallen leaf/litter debris
		var db_list: Array = _layout.debris_chunks[idx]
		if not db_list.is_empty():
			var dbmm := MultiMesh.new()
			dbmm.transform_format = MultiMesh.TRANSFORM_3D
			dbmm.use_colors = true
			dbmm.mesh = debris_mesh
			dbmm.instance_count = db_list.size()
			for i in range(db_list.size()):
				var db: Dictionary = db_list[i]
				var s: float = float(db["scale"])
				var local_pos := Vector3(float(db["x"]) - center.x, float(db["y"]) - center.y, float(db["z"]) - center.z)
				var basis := Basis(Vector3.UP, float(db["rot_y"])).scaled(Vector3(s, 1.0, s))
				dbmm.set_instance_transform(i, Transform3D(basis, local_pos))
				# Dry russet-brown / ochre / dark leaf litter tones
				dbmm.set_instance_color(i, Color(0.56, 0.42, 0.28).lerp(Color(0.76, 0.62, 0.38), float(db["tint"])))
			var dbnode := MultiMeshInstance3D.new()
			dbnode.multimesh = dbmm
			dbnode.material_override = debris_mat
			dbnode.position = center
			dbnode.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			dbnode.visibility_range_end = 26.0 + 23.0
			add_child(dbnode)
			_debris_chunks_data.append({"center": center, "node": dbnode})

func _setup_weather() -> void:
	var e4_foliage: Variant = _e4_info.get("wind_foliage_mats", [])
	if e4_foliage is Array:
		for fm in (e4_foliage as Array):
			_wind_foliage_mats.append(fm)
	var wet_entries: Array = []
	var town_wet: Variant = _town_info.get("wet_mats", [])
	if town_wet is Array:
		wet_entries.append_array(town_wet as Array)
	var e4_wet: Variant = _e4_info.get("wet_mats", [])
	if e4_wet is Array:
		wet_entries.append_array(e4_wet as Array)
	var water_mat: Material = _e4_info.get("water_mat", null) as Material
	_weather = WeatherController.new()
	_weather.name = "WeatherController"
	add_child(_weather)
	_weather.setup(self, _layout, _terrain_mat, water_mat, _wind_foliage_mats, _wind_bark_mats, wet_entries)

func _setup_world_streaming() -> void:
	_state_store = WorldStateStore.new()
	var loaded_save: bool = _state_store.load_from_disk()
	var origin_id: String = WorldLayout.sector_id(Vector2i(0, 0))
	if loaded_save:
		# Restore saved vehicle pose/state across sessions while staying safely inside playable bounds
		if _car != null:
			var vs: Dictionary = _state_store.get_vehicle_state()
			var vx: float = clampf(float(vs.get("pos_x", WorldLayout.CAR_SPAWN_X)), -WorldLayout.WORLD_PLAYER_BOUND + 6.0, WorldLayout.WORLD_PLAYER_BOUND - 6.0)
			var vz: float = clampf(float(vs.get("pos_z", WorldLayout.CAR_SPAWN_Z)), -WorldLayout.WORLD_PLAYER_BOUND + 6.0, WorldLayout.WORLD_PLAYER_BOUND - 6.0)
			var vyaw: float = float(vs.get("yaw", WorldLayout.CAR_SPAWN_YAW))
			_car.setup(_layout, vx, vz, vyaw)
			if bool(vs.get("headlights_on", false)) and not _car.headlights_on:
				_car.toggle_headlights(_quality_idx != 0)
		# Restore origin campfire & collected pickup interaction state
		if bool(_state_store.get_interaction(origin_id, "campfire_lit", false)):
			_survival.campfire_lit = true
			if _campfire_flame != null:
				_campfire_flame.visible = true
			if _campfire_flame_inner != null:
				_campfire_flame_inner.visible = true
			if _campfire_light != null:
				_campfire_light.visible = true
		for i in range(_layout.targets.size()):
			if str(_state_store.get_object_state(origin_id, "pickup_%d" % i, "present")) == "collected":
				_layout.targets[i]["collected"] = true
				if _pickup_mm != null:
					_pickup_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0.0, -20.0, 0.0)))
	var water_mat: Material = _e4_info.get("water_mat", null) as Material
	_sector_manager = SectorManager.new()
	_sector_manager.name = "SectorManager"
	add_child(_sector_manager)
	_sector_manager.setup(
		_state_store,
		_terrain_mat,
		_shared_mat,
		water_mat,
		_shared_tree_lod1_meshes,
		_shared_tree_lod2_meshes,
		_shared_rock_mesh,
		_shared_rock_mat
	)
	_sector_manager.sector_loaded.connect(func(coord: Vector2i, _lod: int):
		if _hud != null:
			_hud.reveal_minimap_sector(coord)
	)
	var sm_bush_mat: Material = _sector_manager.get_wind_foliage_mat()
	if sm_bush_mat != null:
		_wind_foliage_mats.append(sm_bush_mat)
	for vsid in _state_store.get_visited_sector_ids():
		var parts: PackedStringArray = vsid.split("_")
		if parts.size() == 3:
			_hud.reveal_minimap_sector(Vector2i(int(parts[1]), int(parts[2])))
	_streamer = WorldStreamer.new()
	_streamer.name = "WorldStreamer"
	add_child(_streamer)
	_streamer.setup(_sector_manager, _state_store, _quality_idx)
	_streamer.force_refresh(Vector2(_player.position.x, _player.position.z), Vector2.ZERO, false)
	if _car != null:
		_car.sector_manager = _sector_manager
		# Ensure the sector containing the restored car is also ready if parked away from origin
		var car_sec: Vector2i = WorldLayout.world_to_sector(_car.position.x, _car.position.z)
		if car_sec != Vector2i(0, 0):
			_state_store.mark_visited(WorldLayout.sector_id(car_sec))
			_hud.reveal_minimap_sector(car_sec)

func _persist_world_state() -> void:
	if _state_store == null:
		return
	if _car != null:
		_state_store.update_vehicle_state(_car.position.x, _car.position.z, _car.vehicle_yaw, _car.headlights_on, _car.surface_type)
	_state_store.save_to_disk()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_persist_world_state()

func _exit_tree() -> void:
	_persist_world_state()

func _build_pickups() -> void:
	_pickup_mm = MultiMesh.new()
	_pickup_mm.transform_format = MultiMesh.TRANSFORM_3D
	_pickup_mm.use_colors = true
	_pickup_mm.mesh = MeshFactory.build_pickup_mesh()
	_pickup_mm.instance_count = _layout.targets.size()

	for i in range(_layout.targets.size()):
		var td: Dictionary = _layout.targets[i]
		var p_type: int = int(td["type"])
		var pos := Vector3(float(td["x"]), float(td["y"]), float(td["z"]))
		_pickup_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))
		_pickup_mm.set_instance_color(i, PICKUP_COLORS[clampi(p_type, 0, PICKUP_COLORS.size() - 1)])

	var p_node := MultiMeshInstance3D.new()
	p_node.name = "PickupsMultiMesh"
	p_node.multimesh = _pickup_mm
	p_node.material_override = _shared_mat
	p_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p_node)

	_beacon = MeshInstance3D.new()
	var bmesh := PrismMesh.new()
	bmesh.size = Vector3(0.32, 0.36, 0.32)
	_beacon.mesh = bmesh
	_beacon.rotation.x = PI
	_beacon.material_override = MeshFactory.make_unshaded_color_material(Color(0.98, 0.78, 0.28))
	_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon.visible = false
	add_child(_beacon)

func _build_campfire() -> void:
	var cf_y: float = WorldLayout.sample_height(WorldLayout.CAMPFIRE_POS.x, WorldLayout.CAMPFIRE_POS.y)
	var pit_scene := _load_glb_scene("stone_fire_pit")
	if pit_scene != null:
		var pit := pit_scene.instantiate() as Node3D
		pit.name = "Campfire"
		# Raw stone_fire_pit.glb minY is -0.186 m; raise slightly so stones seat naturally in dirt
		pit.position = Vector3(WorldLayout.CAMPFIRE_POS.x, cf_y + 0.14, WorldLayout.CAMPFIRE_POS.y)
		_set_shadow_recursive(pit, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		add_child(pit)
	else:
		var cf_node := MeshInstance3D.new()
		cf_node.name = "Campfire"
		cf_node.mesh = MeshFactory.build_campfire_mesh()
		cf_node.material_override = _shared_mat
		cf_node.position = Vector3(WorldLayout.CAMPFIRE_POS.x, cf_y, WorldLayout.CAMPFIRE_POS.y)
		cf_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cf_node)

	_campfire_flame = MeshInstance3D.new()
	var fmesh := CylinderMesh.new()
	fmesh.top_radius = 0.0
	fmesh.bottom_radius = 0.24
	fmesh.height = 0.62
	fmesh.radial_segments = 6
	_campfire_flame.mesh = fmesh
	_campfire_flame.material_override = MeshFactory.make_unshaded_color_material(Color(1.0, 0.50, 0.14))
	_campfire_flame.position = Vector3(WorldLayout.CAMPFIRE_POS.x, cf_y + 0.44, WorldLayout.CAMPFIRE_POS.y)
	_campfire_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_campfire_flame.visible = false
	add_child(_campfire_flame)

	_campfire_flame_inner = MeshInstance3D.new()
	var imesh := CylinderMesh.new()
	imesh.top_radius = 0.0
	imesh.bottom_radius = 0.13
	imesh.height = 0.42
	imesh.radial_segments = 6
	_campfire_flame_inner.mesh = imesh
	_campfire_flame_inner.material_override = MeshFactory.make_unshaded_color_material(Color(1.0, 0.86, 0.42))
	_campfire_flame_inner.position = Vector3(WorldLayout.CAMPFIRE_POS.x, cf_y + 0.36, WorldLayout.CAMPFIRE_POS.y)
	_campfire_flame_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_campfire_flame_inner.visible = false
	add_child(_campfire_flame_inner)

	var emb_mat := StandardMaterial3D.new()
	emb_mat.albedo_color = Color(1.0, 0.72, 0.26, 0.92)
	emb_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	emb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	emb_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var emb_q := QuadMesh.new(); emb_q.size = Vector2(0.08, 0.08)
	_campfire_embers = CPUParticles3D.new()
	_campfire_embers.position = Vector3(WorldLayout.CAMPFIRE_POS.x, cf_y + 0.46, WorldLayout.CAMPFIRE_POS.y)
	_campfire_embers.amount = 14
	_campfire_embers.lifetime = 1.4
	_campfire_embers.randomness = 0.6
	_campfire_embers.mesh = emb_q
	_campfire_embers.material_override = emb_mat
	_campfire_embers.direction = Vector3(0.0, 1.0, 0.0)
	_campfire_embers.spread = 22.0
	_campfire_embers.initial_velocity_min = 0.9
	_campfire_embers.initial_velocity_max = 2.0
	_campfire_embers.gravity = Vector3(0.25, 0.15, 0.10)
	_campfire_embers.emitting = false
	_campfire_embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_campfire_embers)

	var smk_mat := StandardMaterial3D.new()
	smk_mat.albedo_color = Color(0.56, 0.56, 0.54, 0.22)
	smk_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smk_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smk_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smk_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var smk_q := QuadMesh.new(); smk_q.size = Vector2(0.56, 0.56)
	_campfire_smoke = CPUParticles3D.new()
	_campfire_smoke.position = Vector3(WorldLayout.CAMPFIRE_POS.x, cf_y + 0.72, WorldLayout.CAMPFIRE_POS.y)
	_campfire_smoke.amount = 10
	_campfire_smoke.lifetime = 2.8
	_campfire_smoke.randomness = 0.5
	_campfire_smoke.mesh = smk_q
	_campfire_smoke.material_override = smk_mat
	_campfire_smoke.direction = Vector3(0.0, 1.0, 0.0)
	_campfire_smoke.spread = 16.0
	_campfire_smoke.initial_velocity_min = 0.5
	_campfire_smoke.initial_velocity_max = 1.1
	_campfire_smoke.gravity = Vector3(0.18, 0.08, 0.08)
	_campfire_smoke.scale_amount_min = 0.7
	_campfire_smoke.scale_amount_max = 1.9
	_campfire_smoke.emitting = false
	_campfire_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_campfire_smoke)

	_campfire_light = OmniLight3D.new()
	_campfire_light.light_color = Color(1.0, 0.62, 0.28)
	_campfire_light.light_energy = 2.4
	_campfire_light.omni_range = 10.5
	_campfire_light.shadow_enabled = false
	_campfire_light.position = Vector3(WorldLayout.CAMPFIRE_POS.x, cf_y + 0.95, WorldLayout.CAMPFIRE_POS.y)
	_campfire_light.visible = false
	add_child(_campfire_light)

func _build_drivable_car() -> void:
	_car = DrivableCar.new()
	_car.name = "PlayerCar"
	add_child(_car)
	_car.setup(_layout, WorldLayout.CAR_SPAWN_X, WorldLayout.CAR_SPAWN_Z, WorldLayout.CAR_SPAWN_YAW)

func _build_player() -> void:
	_player = Node3D.new()
	_player.name = "Player"
	var start_x: float = WorldLayout.SPAWN_POS.x
	var start_z: float = WorldLayout.SPAWN_POS.y
	_player.position = Vector3(start_x, WorldLayout.sample_support_height(start_x, start_z), start_z)
	_player.rotation.y = _yaw
	add_child(_player)

	_player_char = PlayerCharacter.new()
	_player_char.name = "Survivor"
	_player.add_child(_player_char)

func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = BASE_FOV
	_camera.near = 0.16
	_camera.far = 480.0
	add_child(_camera)
	_player_char.attach_fp_arms_to_camera(_camera)
	var focus := _player.position + Vector3(0.0, 1.32, 0.0)
	var offset := Vector3(
		sin(INTRO_START_YAW) * cos(INTRO_START_PITCH) * INTRO_START_DIST,
		sin(INTRO_START_PITCH) * INTRO_START_DIST,
		cos(INTRO_START_YAW) * cos(INTRO_START_PITCH) * INTRO_START_DIST
	)
	_camera.position = _layout.clamp_camera_pos(focus, focus + offset)
	_camera.look_at(focus, Vector3.UP)

func _build_hud() -> void:
	_hud = SurvivalHud.new()
	_hud.interact_pressed.connect(_try_interact)
	_hud.jump_pressed.connect(_try_jump)
	_hud.toggle_camera_pressed.connect(_toggle_camera_mode)
	_hud.toggle_cycle_pressed.connect(func():
		_cycle_enabled = not _cycle_enabled
		_hud.set_cycle_enabled(_cycle_enabled)
		_hud.show_toast("Day/night cycle ON" if _cycle_enabled else "Day/night cycle paused")
	)
	_hud.weather_cycle_pressed.connect(_cycle_weather_manual)
	_hud.cycle_quality_pressed.connect(func():
		_quality_idx = (_quality_idx + 1) % QUALITY_PRESETS.size()
		_apply_quality_preset(_quality_idx, true)
	)
	_hud.zoom_delta.connect(func(d: float):
		if _in_vehicle:
			_car_cam_dist = clampf(_car_cam_dist + d, 5.2, 11.5)
		else:
			_cam_dist = clampf(_cam_dist + d, 2.8, 13.0)
	)
	_hud.camera_drag.connect(_rotate_camera)
	_hud.start_benchmark_pressed.connect(_start_benchmark)
	_hud.export_json_pressed.connect(_export_json)
	_hud.use_ration_pressed.connect(func():
		_hud.show_toast(_survival.use_ration())
		_hud.update_survival(_survival)
	)
	_hud.use_water_pressed.connect(func():
		_hud.show_toast(_survival.use_water())
		_hud.update_survival(_survival)
	)
	_hud.use_medkit_pressed.connect(func():
		_hud.show_toast(_survival.use_medkit())
		_hud.update_survival(_survival)
	)
	_hud.user_interacted.connect(func(): _intro_active = false)
	_hud.exit_vehicle_pressed.connect(_exit_vehicle)
	_hud.vehicle_cam_pressed.connect(_toggle_vehicle_cam)
	_hud.toggle_headlights_pressed.connect(_toggle_headlights)
	_hud.recover_vehicle_pressed.connect(_recover_vehicle)
	_hud.indicator_pressed.connect(func(mode: int):
		if _car != null:
			var active_m: int = _car.set_indicator(mode)
			_hud.set_indicator_visual(active_m, _car._indicator_blink_on)
	)
	_hud.toggle_effects_pressed.connect(_toggle_effects)
	_hud.toggle_bloom_pressed.connect(_toggle_bloom)
	_hud.toggle_reflections_pressed.connect(_toggle_reflections)
	_hud.hud_scale_changed.connect(func(s: float): _hud_scale = s)
	add_child(_hud)
	_hud.setup_minimap(_layout)
	_hud.set_effects_label(_fx_enabled)

func _rotate_camera(delta: Vector2) -> void:
	_intro_active = false
	if _in_vehicle:
		if _vehicle_cam_mode == 0:
			_vehicle_cam_yaw_off = clampf(_vehicle_cam_yaw_off - delta.x * 0.0052, -1.55, 1.55)
		return
	var sens_x: float = 0.0055 if _is_first_person else 0.0062
	var sens_y: float = 0.0048 if _is_first_person else 0.0052
	_yaw -= delta.x * sens_x
	if _is_first_person:
		_pitch = clampf(_pitch - delta.y * sens_y, deg_to_rad(-65.0), deg_to_rad(65.0))
	else:
		_pitch = clampf(_pitch + delta.y * sens_y, deg_to_rad(-4.0), deg_to_rad(62.0))

func _toggle_camera_mode() -> void:
	_intro_active = false
	if _in_vehicle:
		_toggle_vehicle_cam()
		return
	_is_first_person = not _is_first_person
	_player_char.set_first_person(_is_first_person)
	if _is_first_person:
		_pitch = clampf(-_pitch * 0.4, deg_to_rad(-25.0), deg_to_rad(25.0))
		_hud.show_toast("First-Person View")
	else:
		_pitch = deg_to_rad(13.0)
		_hud.show_toast("Third-Person View")
	_hud.set_camera_mode(_is_first_person)

func _toggle_vehicle_cam() -> void:
	_vehicle_cam_mode = 1 - _vehicle_cam_mode
	var is_cabin: bool = _vehicle_cam_mode == 1
	_player_char.set_cabin_hidden(is_cabin)
	_hud.set_vehicle_cam_label(is_cabin)
	_hud.show_toast("Cabin Camera" if is_cabin else "Chase Camera")

func _toggle_headlights() -> void:
	if _car == null:
		return
	var allow_spots: bool = _quality_idx != 0
	var on: bool = _car.toggle_headlights(allow_spots)
	_hud.set_headlights_label(on)
	_hud.show_toast("Headlights ON" if on else "Headlights OFF")

func _toggle_effects() -> void:
	_fx_enabled = not _fx_enabled
	if _car != null:
		_car.set_effects_enabled(_fx_enabled)
	if _campfire_embers != null:
		_campfire_embers.emitting = _fx_enabled and _survival.campfire_lit
	if _campfire_smoke != null:
		_campfire_smoke.emitting = _fx_enabled and _survival.campfire_lit
	_hud.set_effects_label(_fx_enabled)
	_hud.show_toast("Effects ON (dust, smoke, halos)" if _fx_enabled else "Effects OFF (baseline)", 2.2)

func _toggle_bloom() -> void:
	_bloom_enabled = not _bloom_enabled
	_apply_bloom_settings()
	_hud.set_bloom_label(_bloom_enabled)
	_hud.show_toast("Bloom ON" if _bloom_enabled else "Bloom OFF", 1.6)

func _toggle_reflections() -> void:
	_refl_enabled = not _refl_enabled
	if _reflection_probe != null:
		_reflection_probe.visible = _refl_enabled
	if _reflection_probe_west != null:
		_reflection_probe_west.visible = _refl_enabled
	_hud.set_reflections_label(_refl_enabled)
	_hud.show_toast("Reflections ON (Probes)" if _refl_enabled else "Reflections OFF", 1.6)

func _apply_bloom_settings() -> void:
	if _env == null:
		return
	_env.glow_enabled = _bloom_enabled
	if _quality_idx == 2:
		_env.glow_intensity = 0.35
		_env.glow_bloom = 0.10
		_env.glow_hdr_threshold = 0.98
	else:
		_env.glow_intensity = 0.22
		_env.glow_bloom = 0.06
		_env.glow_hdr_threshold = 1.05

func _recover_vehicle() -> void:
	if _car == null:
		return
	var msg: String = _car.recover_to_nearest_road()
	_vehicle_cam_yaw_off = 0.0
	_hud.show_toast(msg, 3.0)

func _apply_quality_preset(idx: int, notify: bool) -> void:
	var p: Dictionary = QUALITY_PRESETS[idx]
	var res_scale: float = float(p["scale"])
	var shadows: bool = bool(p["shadows"])
	var shadow_size: int = int(p["shadow_size"])
	var shadow_dist: float = float(p["shadow_dist"])

	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale = res_scale

	_sun.shadow_enabled = shadows
	_sun.directional_shadow_max_distance = maxf(shadow_dist, 10.0)
	RenderingServer.directional_shadow_atlas_set_size(shadow_size, false)

	_camera.far = float(p["cam_far"])
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC if bool(p["filmic"]) else Environment.TONE_MAPPER_LINEAR
	if _weather != null:
		_weather.apply_quality_preset(idx)
		_env.fog_density = _weather.get_fog_density_for_preset(idx)
	else:
		_env.fog_density = 0.0018 if idx == 0 else (0.0012 if idx == 1 else 0.00095)
	var prop_vis: float = float(p["prop_end"]) + 46.0
	var bush_vis: float = float(p["bush_end"]) + 46.0
	var fern_vis: float = float(p["fern_end"]) + 23.0
	var grass_vis: float = maxf(float(p["grass_end"]) + 23.0, 1.0)
	var detail_vis: float = maxf(float(p["detail_end"]) + 23.0, 1.0)
	for c in _log_chunks_data:
		(c["node"] as MultiMeshInstance3D).visibility_range_end = prop_vis
	for c in _stump_chunks_data:
		(c["node"] as MultiMeshInstance3D).visibility_range_end = prop_vis
	for c in _bush_chunks_data:
		for bn in (c["nodes"] as Array):
			(bn as MultiMeshInstance3D).visibility_range_end = bush_vis
	for c in _fern_chunks_data:
		(c["node"] as MultiMeshInstance3D).visibility_range_end = fern_vis
	for c in _grass_chunks_data:
		var gn := c["node"] as MultiMeshInstance3D
		gn.visibility_range_end = grass_vis
		if not bool(p["grass_on"]):
			gn.visible = false
	for arr in [_branch_chunks_data, _stone_chunks_data, _debris_chunks_data]:
		for c in arr:
			var dn := c["node"] as MultiMeshInstance3D
			dn.visibility_range_end = detail_vis
			if not bool(p["detail_on"]):
				dn.visible = false

	var bank_nodes_var: Variant = _e4_info.get("bank_detail_nodes", [])
	if bank_nodes_var is Array:
		var bank_vis: float = 52.0 if idx == 0 else (72.0 if idx == 1 else 96.0)
		for bn_item in (bank_nodes_var as Array):
			if bn_item is MultiMeshInstance3D:
				var bm := bn_item as MultiMeshInstance3D
				var is_weed: bool = bm.name == "E4ReedsAndWeeds"
				bm.visibility_range_end = (bank_vis * 0.78) if is_weed else bank_vis
				bm.visible = (not is_weed) or idx > 0

	if _car != null:
		_car.apply_quality_lights(idx != 0)
	if _streamer != null:
		_streamer.set_quality_preset(idx)
	# Preset defaults for mobile bloom & reflection probe (users can still override in Settings drawer)
	if idx == 0:
		_bloom_enabled = false
		_refl_enabled = false
	elif notify:
		_bloom_enabled = true
		_refl_enabled = true
	_apply_bloom_settings()
	if _reflection_probe != null:
		_reflection_probe.visible = _refl_enabled
	if _reflection_probe_west != null:
		_reflection_probe_west.visible = _refl_enabled
	var shafts_on: bool = bool(p.get("light_shafts", true)) and _fx_enabled
	for sn in _light_shaft_nodes:
		if sn is MeshInstance3D:
			(sn as MeshInstance3D).visible = shafts_on
	if _water_mat_ref is ShaderMaterial:
		(_water_mat_ref as ShaderMaterial).set_shader_parameter("refl_strength", float(p.get("refl_strength", 0.72)) if _refl_enabled else 0.18)
	_hud.set_bloom_label(_bloom_enabled)
	_hud.set_reflections_label(_refl_enabled)
	_hud.set_quality_label(str(p["name"]))
	_update_chunk_lods()
	if notify:
		var sh_label: String = ("%dpx" % shadow_size) if shadows else "OFF"
		_hud.show_toast("Preset %s · Res %.0f%% · Shd %s" % [str(p["name"]), res_scale * 100.0, sh_label])

func _update_chunk_lods() -> void:
	var p: Dictionary = QUALITY_PRESETS[_quality_idx]
	var cam_xz := Vector2(_player.position.x, _player.position.z)
	var lod0_d2: float = pow(float(p["tree_lod0_end"]) + 32.0, 2.0)
	var lod1_d2: float = pow(float(p["tree_lod1_end"]) + 38.0, 2.0)
	var lod2_d2: float = pow(float(p["tree_lod2_end"]) + 46.0, 2.0)
	var rock0_d2: float = pow(float(p["rock_lod0_end"]) + 32.0, 2.0)
	var rock1_d2: float = pow(float(p["rock_end"]) + 46.0, 2.0)
	var prop_d2: float = pow(float(p["prop_end"]) + 46.0, 2.0)
	var bush_d2: float = pow(float(p["bush_end"]) + 46.0, 2.0)
	var fern_d2: float = pow(float(p["fern_end"]) + 23.0, 2.0)
	var grass_d2: float = pow(float(p["grass_end"]) + 23.0, 2.0)
	var detail_d2: float = pow(float(p["detail_end"]) + 23.0, 2.0)
	var shadows_on: bool = bool(p["shadows"])
	var sh_d2: float = pow(float(p["shadow_dist"]) + 34.0, 2.0)

	_lod0_tree_chunks = 0
	_lod1_tree_chunks = 0
	_lod2_tree_chunks = 0
	_shadow_tree_chunks = 0
	_lod_visible_trees = 0

	for c in _tree_chunks_data:
		var center: Vector3 = c["center"]
		var d2: float = cam_xz.distance_squared_to(Vector2(center.x, center.z))
		var lod0_nodes: Array = c["lod0_nodes"]
		var lod1_nodes: Array = c["lod1_nodes"]
		var lod2_nodes: Array = c["lod2_nodes"]
		var t_count: int = int(c["count"])
		if d2 <= lod0_d2:
			var cast_sh: bool = shadows_on and d2 <= sh_d2
			var sh_mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for n0 in lod0_nodes:
				(n0 as MultiMeshInstance3D).visible = true
				(n0 as MultiMeshInstance3D).cast_shadow = sh_mode
			for n1 in lod1_nodes:
				(n1 as MultiMeshInstance3D).visible = false
			for n2 in lod2_nodes:
				(n2 as MultiMeshInstance3D).visible = false
			_lod0_tree_chunks += 1
			_lod_visible_trees += t_count
			if cast_sh:
				_shadow_tree_chunks += 1
		elif d2 <= lod1_d2:
			for n0 in lod0_nodes:
				(n0 as MultiMeshInstance3D).visible = false
			for n1 in lod1_nodes:
				(n1 as MultiMeshInstance3D).visible = true
			for n2 in lod2_nodes:
				(n2 as MultiMeshInstance3D).visible = false
			_lod1_tree_chunks += 1
			_lod_visible_trees += t_count
		elif d2 <= lod2_d2:
			for n0 in lod0_nodes:
				(n0 as MultiMeshInstance3D).visible = false
			for n1 in lod1_nodes:
				(n1 as MultiMeshInstance3D).visible = false
			for n2 in lod2_nodes:
				(n2 as MultiMeshInstance3D).visible = true
			_lod2_tree_chunks += 1
			_lod_visible_trees += t_count
		else:
			for n0 in lod0_nodes:
				(n0 as MultiMeshInstance3D).visible = false
			for n1 in lod1_nodes:
				(n1 as MultiMeshInstance3D).visible = false
			for n2 in lod2_nodes:
				(n2 as MultiMeshInstance3D).visible = false

	for c in _rock_chunks_data:
		var center: Vector3 = c["center"]
		var d2: float = cam_xz.distance_squared_to(Vector2(center.x, center.z))
		var rn0: MultiMeshInstance3D = c["lod0"]
		var rn1: MultiMeshInstance3D = c["lod1"]
		if d2 <= rock0_d2:
			rn0.visible = true
			rn1.visible = false
		elif d2 <= rock1_d2:
			rn0.visible = false
			rn1.visible = true
		else:
			rn0.visible = false
			rn1.visible = false

	for c in _log_chunks_data:
		var center: Vector3 = c["center"]
		(c["node"] as MultiMeshInstance3D).visible = cam_xz.distance_squared_to(Vector2(center.x, center.z)) <= prop_d2
	for c in _stump_chunks_data:
		var center: Vector3 = c["center"]
		(c["node"] as MultiMeshInstance3D).visible = cam_xz.distance_squared_to(Vector2(center.x, center.z)) <= prop_d2

	_lod_visible_bushes = 0
	for c in _bush_chunks_data:
		var center: Vector3 = c["center"]
		var vis: bool = cam_xz.distance_squared_to(Vector2(center.x, center.z)) <= bush_d2
		for bn in (c["nodes"] as Array):
			(bn as MultiMeshInstance3D).visible = vis
		if vis:
			_lod_visible_bushes += int(c["count"])

	_lod_visible_ferns = 0
	for c in _fern_chunks_data:
		var center: Vector3 = c["center"]
		var fn := c["node"] as MultiMeshInstance3D
		var vis: bool = cam_xz.distance_squared_to(Vector2(center.x, center.z)) <= fern_d2
		fn.visible = vis
		if vis:
			_lod_visible_ferns += int(c["count"])

	var grass_on: bool = bool(p["grass_on"])
	_lod_visible_grass = 0
	for c in _grass_chunks_data:
		var center: Vector3 = c["center"]
		var gn := c["node"] as MultiMeshInstance3D
		var vis: bool = grass_on and cam_xz.distance_squared_to(Vector2(center.x, center.z)) <= grass_d2
		gn.visible = vis
		if vis:
			_lod_visible_grass += int(c["count"])

	var detail_on: bool = bool(p["detail_on"])
	for arr in [_branch_chunks_data, _stone_chunks_data, _debris_chunks_data]:
		for c in arr:
			var center: Vector3 = c["center"]
			(c["node"] as MultiMeshInstance3D).visible = detail_on and cam_xz.distance_squared_to(Vector2(center.x, center.z)) <= detail_d2

	_current_zone = WorldLayout.classify_forest_zone(_player.position.x, _player.position.z)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_cam_mouse_drag = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed and not _is_first_person:
			if _in_vehicle:
				_car_cam_dist = clampf(_car_cam_dist - 0.8, 5.2, 11.5)
			else:
				_cam_dist = clampf(_cam_dist - 0.9, 2.8, 13.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed and not _is_first_person:
			if _in_vehicle:
				_car_cam_dist = clampf(_car_cam_dist + 0.8, 5.2, 11.5)
			else:
				_cam_dist = clampf(_cam_dist + 0.9, 2.8, 13.0)
	elif event is InputEventMouseMotion and _cam_mouse_drag:
		var mm := event as InputEventMouseMotion
		_rotate_camera(mm.relative)
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.keycode == KEY_E:
			_try_interact()
		elif k.keycode == KEY_SPACE and not _in_vehicle:
			_try_jump()
		elif k.keycode == KEY_V or k.keycode == KEY_C:
			_toggle_camera_mode()
		elif k.keycode == KEY_L and _in_vehicle:
			_toggle_headlights()
		elif k.keycode == KEY_H and _car != null:
			var is_op: bool = _car.toggle_hood()
			_hud.show_toast("Hood opened — 426 Hemi V8 engine bay (H)" if is_op else "Hood closed (H)", 2.2)
		elif k.keycode == KEY_R and _in_vehicle:
			_recover_vehicle()
		elif k.keycode == KEY_P:
			_cycle_enabled = not _cycle_enabled
			_hud.set_cycle_enabled(_cycle_enabled)
		elif k.keycode == KEY_T:
			_cycle_weather_manual()
		elif k.keycode == KEY_Y and _weather != null:
			var auto_on: bool = _weather.toggle_auto_cycle()
			_hud.set_weather_label(_weather.get_short_label(), auto_on)
			_hud.show_toast("Weather auto-cycle ON" if auto_on else "Weather locked (manual)")
		elif k.keycode == KEY_Q:
			_quality_idx = (_quality_idx + 1) % QUALITY_PRESETS.size()
			_apply_quality_preset(_quality_idx, true)

func _cycle_weather_manual() -> void:
	if _weather == null:
		return
	var nxt: WeatherController.WeatherState = _weather.cycle_weather(4.5)
	_hud.set_weather_label(_weather.get_short_label(), _weather.auto_cycle)
	_hud.show_toast("Weather → " + WeatherController.STATE_NAMES[int(nxt)] + " (T: cycle, Y: auto)", 2.8)

func _try_jump() -> void:
	_intro_active = false
	if _grounded and _survival.stamina >= 8.0:
		_vel_y = JUMP_VELOCITY
		_grounded = false
		_survival.stamina = maxf(0.0, _survival.stamina - 8.0)

func _find_nearest_pickup() -> int:
	var best_idx: int = -1
	var best_d2: float = WorldLayout.INTERACT_RANGE * WorldLayout.INTERACT_RANGE
	var px: float = _player.position.x
	var pz: float = _player.position.z
	for i in range(_layout.targets.size()):
		var t: Dictionary = _layout.targets[i]
		if bool(t["collected"]):
			continue
		var dx: float = px - float(t["x"])
		var dz: float = pz - float(t["z"])
		var d2: float = dx * dx + dz * dz
		if d2 < best_d2:
			best_d2 = d2
			best_idx = i
	return best_idx

func _is_near_campfire_interact() -> bool:
	var px: float = _player.position.x
	var pz: float = _player.position.z
	return Vector2(px, pz).distance_squared_to(WorldLayout.CAMPFIRE_POS) <= (WorldLayout.CAMPFIRE_INTERACT_RANGE * WorldLayout.CAMPFIRE_INTERACT_RANGE)

func _is_near_car_interact() -> bool:
	if _car == null or _in_vehicle:
		return false
	var px: float = _player.position.x
	var pz: float = _player.position.z
	return Vector2(px, pz).distance_squared_to(Vector2(_car.position.x, _car.position.z)) <= (DrivableCar.INTERACT_RANGE * DrivableCar.INTERACT_RANGE)

func _enter_vehicle() -> void:
	if _car == null or _in_vehicle:
		return
	_intro_active = false
	_in_vehicle = true
	_vel_y = 0.0
	_grounded = true
	_head_bob_t = 0.0
	_last_horiz_speed = 0.0
	_vehicle_cam_yaw_off = 0.0
	_beacon.visible = false
	_car.set_occupied(true)
	_player.global_transform = _car.get_driver_seat_world_transform()
	_player_char.set_seated_driving(true, 0.0)
	_player_char.set_cabin_hidden(_vehicle_cam_mode == 1)
	_hud.set_driving_mode(true)
	_hud.set_vehicle_cam_label(_vehicle_cam_mode == 1)
	_hud.set_headlights_label(_car.headlights_on)
	_hud.show_toast("Driving — tap Exit [E] to step out", 2.8)

func _exit_vehicle() -> void:
	if _car == null or not _in_vehicle:
		return
	_in_vehicle = false
	var exit_pos: Vector3 = _car.get_exit_position()
	_car.set_occupied(false)
	_player.position = exit_pos
	_player.rotation = Vector3(0.0, _car.vehicle_yaw, 0.0)
	_yaw = _car.vehicle_yaw
	_vel_y = 0.0
	_grounded = true
	_last_horiz_speed = 0.0
	_player_char.set_cabin_hidden(false)
	_player_char.set_seated_driving(false)
	_hud.set_driving_mode(false)
	_persist_world_state()
	_hud.show_toast("Vehicle parked")

func _try_interact() -> void:
	_intro_active = false
	if _in_vehicle:
		_exit_vehicle()
		return
	if _is_near_car_interact():
		_enter_vehicle()
		return
	var idx: int = _find_nearest_pickup()
	if idx >= 0:
		var t: Dictionary = _layout.targets[idx]
		t["collected"] = true
		_pickup_mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0.0, -20.0, 0.0)))
		if _state_store != null:
			_state_store.set_object_state(WorldLayout.sector_id(Vector2i(0, 0)), "pickup_%d" % idx, "collected")
		var msg: String = _survival.collect_pickup(int(t["type"]))
		_player_char.trigger_interact_gesture()
		_hud.show_toast(msg)
		_hud.update_survival(_survival)
		return
	if _is_near_campfire_interact():
		var msg: String = _survival.toggle_campfire()
		_campfire_flame.visible = _survival.campfire_lit
		if _campfire_flame_inner != null: _campfire_flame_inner.visible = _survival.campfire_lit
		_campfire_light.visible = _survival.campfire_lit
		if _campfire_embers != null: _campfire_embers.emitting = _fx_enabled and _survival.campfire_lit
		if _campfire_smoke != null: _campfire_smoke.emitting = _fx_enabled and _survival.campfire_lit
		if _state_store != null:
			_state_store.set_interaction(WorldLayout.sector_id(Vector2i(0, 0)), "campfire_lit", _survival.campfire_lit)
		_persist_world_state()
		_player_char.trigger_interact_gesture()
		_hud.show_toast(msg)
		_hud.update_survival(_survival)

func _apply_day_night(progress: float) -> void:
	var angle: float = progress * TAU - PI * 0.5
	var elev: float = sin(angle)
	var dir := Vector3(cos(angle) * 0.72, maxf(elev, 0.10), -0.48).normalized()
	_sun.transform = Transform3D.IDENTITY.looking_at(-dir, Vector3.UP)

	var day_f: float = clampf((elev + 0.18) / 0.88, 0.0, 1.0)
	var twilight_w: float = clampf(1.0 - absf(day_f - 0.36) / 0.34, 0.0, 1.0)
	_last_day_f = day_f
	_last_twilight_w = twilight_w

	var wx_sun_dim: float = _weather.sun_dim if _weather != null else 1.0
	var wx_amb_mul: float = _weather.ambient_mul if _weather != null else 1.0
	var wx_desat: float = _weather.sky_desat if _weather != null else 0.0
	var wx_flash: float = _weather.thunder_flash if _weather != null else 0.0
	var wx_fog_density: float = _weather.get_fog_density_for_preset(_quality_idx) if _weather != null else (0.0018 if _quality_idx == 0 else (0.0012 if _quality_idx == 1 else 0.00095))

	# Grounded post-apocalyptic natural sky gradient (no saturated cyan/neon cartoon tones)
	var sky_top: Color = Color(0.03, 0.05, 0.09).lerp(Color(0.24, 0.35, 0.49), day_f).lerp(Color(0.26, 0.25, 0.33), twilight_w * 0.55)
	var sky_hor: Color = Color(0.07, 0.09, 0.14).lerp(Color(0.56, 0.61, 0.65), day_f).lerp(Color(0.68, 0.45, 0.30), twilight_w * 0.78)
	var overcast_top: Color = Color(0.04, 0.05, 0.08).lerp(Color(0.32, 0.36, 0.40), day_f)
	var overcast_hor: Color = Color(0.07, 0.08, 0.11).lerp(Color(0.46, 0.49, 0.52), day_f)
	sky_top = sky_top.lerp(overcast_top, wx_desat * 0.72)
	sky_hor = sky_hor.lerp(overcast_hor, wx_desat * 0.78)
	var gnd_hor: Color = sky_hor.darkened(0.22)
	var gnd_bot: Color = Color(0.05, 0.06, 0.07).lerp(Color(0.21, 0.22, 0.19), day_f)

	_sky_mat.sky_top_color = sky_top
	_sky_mat.sky_horizon_color = sky_hor
	_sky_mat.ground_horizon_color = gnd_hor
	_sky_mat.ground_bottom_color = gnd_bot

	_env.fog_light_color = sky_hor.lerp(Color(0.84, 0.88, 0.94), wx_flash * 0.28)
	_env.fog_density = wx_fog_density
	_env.ambient_light_color = Color(0.32, 0.40, 0.52).lerp(Color(0.64, 0.68, 0.72), day_f).lerp(Color(0.54, 0.58, 0.62), wx_desat * 0.45)
	_env.ambient_light_energy = maxf(lerpf(0.30, 0.76, day_f) * wx_amb_mul, 0.26) + wx_flash * 0.22
	# Grounded cinematic color grading across Clear Day, Cloudy, Rain, Fog, Sunset & Night
	var is_fog_wx: float = clampf((_weather.fog_amount - 0.35) * 1.4, 0.0, 1.0) if _weather != null else 0.0
	_env.adjustment_enabled = true
	_env.adjustment_contrast = clampf(lerpf(1.07, 1.05, day_f) + wx_desat * 0.02 - is_fog_wx * 0.05, 0.98, 1.12)
	_env.adjustment_saturation = clampf(lerpf(0.84, 0.98, day_f) - wx_desat * 0.18 + twilight_w * 0.09 - is_fog_wx * 0.10, 0.64, 1.08)
	_env.adjustment_brightness = clampf(lerpf(0.96, 1.02, day_f) - is_fog_wx * 0.02, 0.92, 1.04)
	# Emissive streetlights & subtle ground cones ramp smoothly at dusk/night
	var night_f: float = clampf(1.0 - day_f * 1.35, 0.0, 1.0)
	for lm in _night_light_mats:
		if lm is StandardMaterial3D:
			(lm as StandardMaterial3D).emission_energy_multiplier = lerpf(0.12, 2.4, night_f)
	var show_cones: bool = night_f > 0.22 and _fx_enabled
	for lc in _light_cones:
		if lc is MeshInstance3D:
			(lc as MeshInstance3D).visible = show_cones
	var sun_col := Color(0.56, 0.66, 0.90).lerp(Color(1.0, 0.84, 0.64), twilight_w * 0.65).lerp(Color(1.0, 0.95, 0.86), clampf(day_f * 1.15 - 0.15, 0.0, 1.0)).lerp(Color(0.80, 0.84, 0.90), wx_desat * 0.40)
	_sun.light_energy = lerpf(0.28, 1.62, day_f) * wx_sun_dim + wx_flash * 0.55
	_sun.light_color = sun_col

	# Sync sky-horizon reflection & backlit sun-translucency uniforms across water, terrain puddles & foliage shaders
	var refl_mul: float = float(QUALITY_PRESETS[_quality_idx].get("refl_strength", 0.72)) if _refl_enabled else 0.18
	if _water_mat_ref is ShaderMaterial:
		var wm := _water_mat_ref as ShaderMaterial
		wm.set_shader_parameter("sky_horizon_color", sky_hor)
		wm.set_shader_parameter("sun_dir", dir)
		wm.set_shader_parameter("sun_color", sun_col)
		wm.set_shader_parameter("refl_strength", refl_mul)
	if _terrain_mat is ShaderMaterial:
		(_terrain_mat as ShaderMaterial).set_shader_parameter("sky_horizon_color", sky_hor)
	for fm in _wind_foliage_mats:
		if fm is ShaderMaterial:
			var fsm := fm as ShaderMaterial
			fsm.set_shader_parameter("sun_dir", dir)
			fsm.set_shader_parameter("sun_color", sun_col)

	# Modulate lightweight additive skylight & clearing sun-shafts (faded in overcast/rain/night)
	if _light_shaft_mat != null:
		var shaft_vis_ok: bool = bool(QUALITY_PRESETS[_quality_idx].get("light_shafts", true)) and _fx_enabled and day_f > 0.16 and wx_sun_dim > 0.42
		var shaft_alpha: float = clampf((day_f - 0.12) * wx_sun_dim * (0.09 + twilight_w * 0.05), 0.0, 0.14)
		_light_shaft_mat.albedo_color = Color(sun_col.r, sun_col.g, sun_col.b, shaft_alpha)
		for sn in _light_shaft_nodes:
			if sn is MeshInstance3D:
				(sn as MeshInstance3D).visible = shaft_vis_ok

	_player_char.set_day_factor(day_f)
	if _car != null:
		_car.set_day_factor(day_f)

	var total_minutes: int = int(progress * 1440.0) % 1440
	var hh: int = total_minutes / 60
	var mm: int = total_minutes % 60
	var loc_label: String = "Clearing"
	if _current_zone == "town":
		loc_label = "Millbrook"
	elif _current_zone == "industrial":
		loc_label = "Westgate Depot"
	elif _current_zone == "farm":
		loc_label = "Oakridge Farms"
	elif _current_zone == "river":
		loc_label = "Millbrook Creek"
	elif _current_zone == "dense_forest" or _current_zone == "woodland":
		loc_label = "Forest"
	elif _current_zone == "roadside":
		loc_label = "Highway"
	var wx_str: String = _weather.get_state_name().capitalize() if _weather != null else "Clear"
	_hud.set_clock("%s · %02d:%02d · %s" % [loc_label, hh, mm, wx_str])

func _start_benchmark() -> void:
	_telemetry.start_benchmark()
	_hud.set_bench_label(_telemetry.phase_button_label())
	_hud.show_toast("2m warm-up started (excluded from score)", 3.2)

func _build_scene_config() -> Dictionary:
	var p: Dictionary = QUALITY_PRESETS[_quality_idx]
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var sc: float = float(p["scale"])
	return {
		"seed": WorldLayout.WORLD_SEED,
		"ground_m": WorldLayout.GROUND_SIZE,
		"active_sector": [WorldLayout.ACTIVE_SECTOR.x, WorldLayout.ACTIVE_SECTOR.y],
		"target_world_m": WorldLayout.TARGET_WORLD_SIZE,
		"target_sector_size_m": WorldLayout.TARGET_SECTOR_SIZE,
		"target_sector_grid": WorldLayout.TARGET_SECTOR_GRID,
		"trees_total": WorldLayout.TREE_COUNT,
		"trees_by_variant": _layout.trees_by_variant,
		"harvest_metadata_ready": true,
		"rocks_total": WorldLayout.ROCK_COUNT,
		"fallen_logs_total": WorldLayout.FALLEN_LOG_COUNT,
		"stumps_total": WorldLayout.STUMP_COUNT,
		"bushes_total": WorldLayout.BUSH_COUNT,
		"bush_max_dist_m": float(p["bush_end"]),
		"visible_bushes": _lod_visible_bushes,
		"ferns_total": WorldLayout.FERN_COUNT,
		"fern_max_dist_m": float(p["fern_end"]),
		"visible_ferns": _lod_visible_ferns,
		"branches_total": WorldLayout.BRANCH_COUNT,
		"stone_patches_total": WorldLayout.STONE_PATCH_COUNT,
		"debris_total": WorldLayout.DEBRIS_COUNT,
		"hero_props_count": _layout.hero_props.size(),
		"grass_tufts_count": _layout.grass_tufts.size(),
		"grass_max_dist_m": float(p["grass_end"]),
		"visible_grass": _lod_visible_grass,
		"visible_trees": _lod_visible_trees,
		"forest_zone": _current_zone,
		"road_surface": "dirt_gravel",
		"pickups_total": WorldLayout.TARGET_COUNT,
		"pickups_collected": _survival.total_collected,
		"chunk_grid": "%dx%d" % [WorldLayout.CHUNK_GRID, WorldLayout.CHUNK_GRID],
		"detail_chunk_grid": "%dx%d" % [WorldLayout.DETAIL_CHUNK_GRID, WorldLayout.DETAIL_CHUNK_GRID],
		"sky_mode": "procedural_incremental_rad32",
		"preset": str(p["name"]),
		"scaling_3d_scale": sc,
		"viewport_px": [int(vp_size.x), int(vp_size.y)],
		"effective_3d_px": [int(vp_size.x * sc), int(vp_size.y * sc)],
		"shadows_enabled": bool(p["shadows"]),
		"shadow_atlas_px": int(p["shadow_size"]),
		"shadow_max_dist_m": float(p["shadow_dist"]),
		"camera_mode": "first_person" if _is_first_person else "third_person",
		"camera_dist_m": _cam_dist,
		"camera_yaw_deg": rad_to_deg(_yaw),
		"player_pos": [_player.position.x, _player.position.y, _player.position.z],
		"dist_to_shelter_m": Vector2(_player.position.x, _player.position.z).length(),
		"character": _player_char.get_stats(),
		"char_fill_omnilight_enabled": false,
		"cycle_duration_sec": CYCLE_DURATION,
		"day_progress": _day_progress,
		"lod0_tree_chunks": _lod0_tree_chunks,
		"lod1_tree_chunks": _lod1_tree_chunks,
		"lod2_tree_chunks": _lod2_tree_chunks,
		"shadow_tree_chunks": _shadow_tree_chunks,
		"town": _town_info,
		"e4": {
			"instantiated": bool(_e4_info.get("instantiated", false)),
			"meshes_created": int(_e4_info.get("meshes_created", 0)),
			"water_ok": bool(_e4_info.get("water_ok", false)),
			"industrial_buildings": int(_e4_info.get("industrial_buildings", 0)),
			"farm_buildings": int(_e4_info.get("farm_buildings", 0)),
			"bridges": int(_e4_info.get("bridges", 0)),
			"total_e4_buildings": int(_e4_info.get("total_e4_buildings", 0))
		},
		"in_vehicle": _in_vehicle,
		"car_speed_kmh": _car.get_speed_kmh() if _car != null else 0.0,
		"car_surface": _car.surface_type if _car != null else "none",
		"car_indicator_mode": _car.indicator_mode if _car != null else 0,
		"fx_enabled": _fx_enabled,
		"bloom_enabled": _bloom_enabled,
		"reflections_enabled": _refl_enabled,
		"hud_scale": _hud_scale,
		"audio_voices": _audio_mgr.get_active_voices() if _audio_mgr != null else 0,
		"multimesh_instances": _lod_visible_trees + _lod_visible_bushes + _lod_visible_ferns + _lod_visible_grass,
		"occluders": int(_town_info.get("occluder_count", 0)) + int(_e4_info.get("occluder_count", 0)),
		"weather": _weather.get_stats() if _weather != null else {},
		"streaming": _sector_manager.get_stats() if _sector_manager != null else {},
		"persistence": _state_store.export_summary() if _state_store != null else {},
		"debug_diagnostics": _build_debug_diagnostics()
	}

func _build_debug_diagnostics() -> Dictionary:
	var town_ok: bool = bool(_town_info.get("instantiated", false)) and int(_town_info.get("total_buildings", 0)) >= 5
	var car_ok: bool = _car != null and _car.is_visual_ready()
	var map_ok: bool = _hud != null and _hud.minimap != null and _hud.minimap.is_initialized
	var wx_stats: Dictionary = _weather.get_stats() if _weather != null else {}
	return {
		"active_scene": get_tree().current_scene.scene_file_path if get_tree().current_scene != null else "res://scenes/main.tscn",
		"town_instantiated": town_ok,
		"town_buildings": int(_town_info.get("total_buildings", 0)),
		"town_meshes": int(_town_info.get("meshes_created", 0)),
		"town_textures_loaded": int(_town_info.get("textures_loaded", 0)),
		"vehicle_instantiated": car_ok,
		"vehicle_meshes": _car.get_mesh_count() if _car != null else 0,
		"vehicle_pos": [_car.position.x, _car.position.y, _car.position.z] if _car != null else [],
		"player_pos": [_player.position.x, _player.position.y, _player.position.z],
		"minimap_initialized": map_ok,
		"minimap_markers": _hud.minimap.marker_count if map_ok else 0,
		"minimap_discovered": _hud.minimap.discovered_count if map_ok else 0,
		"minimap_draw_usec": _hud.minimap.last_draw_usec if map_ok else 0,
		"e4_instantiated": bool(_e4_info.get("instantiated", false)),
		"e4_water_ok": bool(_e4_info.get("water_ok", false)),
		"e4_ind_buildings": int(_e4_info.get("industrial_buildings", 0)),
		"e4_farm_buildings": int(_e4_info.get("farm_buildings", 0)),
		"e4_bridges": int(_e4_info.get("bridges", 0)),
		"wx_state": str(wx_stats.get("state", "CLEAR")),
		"wx_auto": bool(wx_stats.get("auto_cycle", true)),
		"wx_rain_particles": int(wx_stats.get("rain_particles", 0)),
		"wx_sheltered": bool(wx_stats.get("sheltered", false)),
		"wx_wetness": float(wx_stats.get("wetness", 0.0)),
		"sec_cur": [WorldLayout.world_to_sector(_player.position.x, _player.position.z).x, WorldLayout.world_to_sector(_player.position.x, _player.position.z).y],
		"sec_loaded": int(_sector_manager.get_stats().get("loaded_count", 1)) if _sector_manager != null else 1,
		"sec_active": int(_sector_manager.get_stats().get("active_count", 1)) if _sector_manager != null else 1,
		"sec_revealed": _hud.minimap.revealed_sector_count if map_ok else 1
	}

func _export_json() -> void:
	var msg: String = _telemetry.export_json(_build_scene_config())
	_hud.show_toast(msg, 4.0)

func _process(raw_delta: float) -> void:
	if not _first_frame_done:
		_telemetry.load_time_ms = float(Time.get_ticks_usec() - _boot_start_usec) / 1000.0
		_first_frame_done = true

	var frame_ms: float = raw_delta * 1000.0
	var delta: float = minf(raw_delta, 0.1)

	var objs_now: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	var draws_now: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var car_kmh: float = _car.get_speed_kmh() if _car != null else 0.0
	var wx_name_now: String = _weather.get_state_name() if _weather != null else "CLEAR"
	var cur_sec_tick: Vector2i = WorldLayout.world_to_sector(_car.position.x if (_in_vehicle and _car != null) else _player.position.x, _car.position.z if (_in_vehicle and _car != null) else _player.position.z)
	if cur_sec_tick != _prev_sector_coord:
		_prev_sector_coord = cur_sec_tick
		_sector_cross_timer = 2.0
	elif _sector_cross_timer > 0.0:
		_sector_cross_timer = maxf(0.0, _sector_cross_timer - raw_delta)
	var is_indoor_now: bool = (not _in_vehicle) and _weather != null and bool(_weather.get_stats().get("sheltered", false))
	var bench_evt: String = _telemetry.record_frame(frame_ms, raw_delta, _last_horiz_speed > 0.25, objs_now, draws_now, _current_zone, _lod_visible_trees, _in_vehicle, car_kmh, wx_name_now, _last_day_f < 0.25, is_indoor_now, _sector_cross_timer > 0.0)
	if bench_evt == "recording_started":
		_hud.show_toast("Recording 5m benchmark now...", 3.0)
	elif bench_evt == "recording_done":
		_hud.show_toast("Benchmark done — tap JSON to export", 4.0)

	# Step E5 dynamic weather system & crossfaded ambience
	if _weather != null:
		var focus_wx: Vector3 = _car.position if (_in_vehicle and _car != null) else _player.position
		_weather.step(delta, focus_wx, _current_zone, _in_vehicle, _last_day_f, _last_twilight_w)
		_weather_car_timer += delta
		if _weather_car_timer >= 0.1:
			_weather_car_timer = 0.0
			if _car != null:
				_car.apply_weather(_weather.wetness, _weather.rain_intensity)

	# Step E6 time-sliced world streaming & directional vehicle look-ahead
	if _streamer != null:
		var stream_focus := Vector2(_car.position.x, _car.position.z) if (_in_vehicle and _car != null) else Vector2(_player.position.x, _player.position.z)
		var stream_vel := _car.velocity_xz if (_in_vehicle and _car != null) else Vector2(-sin(_player.rotation.y), -cos(_player.rotation.y)) * _last_horiz_speed
		_streamer.step(delta, stream_focus, stream_vel, _in_vehicle)

	# Throttled day/night + weather lighting update (~10 Hz to avoid per-frame uniform churn)
	var need_sky_tick: bool = _cycle_enabled or (_weather != null and (_weather.is_transitioning() or _weather.thunder_flash > 0.005))
	if _cycle_enabled:
		var next_p: float = _day_progress + delta / CYCLE_DURATION
		if next_p >= 1.0:
			_day_number += 1
			next_p = fposmod(next_p, 1.0)
		_day_progress = next_p
	if need_sky_tick:
		_sky_update_timer += delta
		if _sky_update_timer >= 0.1:
			_sky_update_timer = 0.0
			_apply_day_night(_day_progress)

	var t_now: float = float(Time.get_ticks_msec()) * 0.001
	var map_open: bool = _hud != null and _hud.is_full_map_open()

	if _in_vehicle and _car != null:
		# Driving input (analog steering wheel + multi-touch pedals + desktop keyboard)
		var steer_in: float = _hud.drive_steer + (_hud.drive_left - _hud.drive_right)
		var throttle_in: float = _hud.drive_throttle
		var rev_in: float = _hud.drive_reverse
		var brake_in: float = _hud.drive_brake
		var handbrake_in: float = _hud.drive_handbrake
		if not map_open:
			if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
				steer_in += 1.0
			if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
				steer_in -= 1.0
			if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
				throttle_in = 1.0
			if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
				rev_in = 1.0
			if Input.is_key_pressed(KEY_SPACE):
				brake_in = 1.0
			if Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_B):
				handbrake_in = 1.0
		else:
			steer_in = 0.0
			throttle_in = 0.0
			rev_in = 0.0
			brake_in = 0.45
			handbrake_in = 1.0
		steer_in = clampf(steer_in, -1.0, 1.0)

		_car.step_physics(delta, throttle_in, brake_in, rev_in, steer_in, handbrake_in)
		_player.global_transform = _car.get_driver_seat_world_transform()
		_player_char.update_seated_steer(steer_in)
		_last_horiz_speed = absf(_car.signed_speed)
		_survival.update(delta, false, false, Vector2(_car.position.x, _car.position.z))

		var target_fov_d: float = lerpf(BASE_FOV, 73.0, clampf(absf(_car.signed_speed) / 22.0, 0.0, 1.0))
		_camera.fov = lerpf(_camera.fov, target_fov_d, minf(1.0, delta * 6.0))

		if _vehicle_cam_mode == 1:
			# First-person muscle car cabin view calibrated to seated survivor eye height (~1.16 m) over sculpted hood
			var eye_local: Vector3 = DrivableCar.DRIVER_SEAT_LOCAL + Vector3(0.0, 1.12, -0.04)
			var eye_world: Vector3 = _car._chassis_pivot.global_transform * eye_local
			var look_world: Vector3 = _car._chassis_pivot.global_transform * (eye_local + Vector3(0.0, -0.10, -14.0))
			_camera.position = eye_world
			_camera.look_at(look_world, Vector3.UP)
		else:
			if absf(_car.signed_speed) > 1.2:
				_vehicle_cam_yaw_off = lerpf(_vehicle_cam_yaw_off, 0.0, minf(1.0, delta * 2.4))
			var cam_yaw: float = _car.vehicle_yaw + _vehicle_cam_yaw_off
			var focus_c: Vector3 = _car.position + Vector3(0.0, 1.38, 0.0)
			var back_dir := Vector3(sin(cam_yaw), 0.0, cos(cam_yaw))
			var lift_y: float = lerpf(2.15, 3.15, clampf((_car_cam_dist - 5.2) / 6.3, 0.0, 1.0))
			var desired_c: Vector3 = focus_c + back_dir * _car_cam_dist + Vector3(0.0, lift_y, 0.0)
			var clamped_c: Vector3 = _layout.clamp_camera_pos(focus_c, desired_c)
			_camera.position = _camera.position.lerp(clamped_c, minf(1.0, delta * 9.5))
			_camera.look_at(focus_c - back_dir * 2.6, Vector3.UP)

		_beacon.visible = false
		_hud.set_prompt("Streaming sector..." if _car.preload_hold else "", _car.preload_hold)
		_hud.set_indicator_visual(_car.indicator_mode, _car._indicator_blink_on)
		_hud.update_speedometer(_car.get_speed_kmh(), _car.get_gear_label(), _car.surface_type, _car.get_rpm_ratio())
	else:
		# Settle parked car gently only if still coasting
		if _car != null and absf(_car.signed_speed) > 0.02:
			_car.step_physics(delta, 0.0, 0.0, 0.0, 0.0)

		# Movement input
		var move: Vector2 = Vector2.ZERO if map_open else _hud.move_vector
		if not map_open:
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

		var move_mag: float = clampf(move.length(), 0.0, 1.0)
		var is_moving: bool = move_mag > 0.045
		if is_moving:
			_intro_active = false
		var want_sprint: bool = (not map_open) and (_hud.sprint_active or Input.is_key_pressed(KEY_SHIFT))
		var can_sprint: bool = _survival.update(delta, is_moving, want_sprint, Vector2(_player.position.x, _player.position.z))
		var speed: float = SPRINT_SPEED if can_sprint else lerpf(1.25, JOG_SPEED, move_mag)
		var prev_x: float = _player.position.x
		var prev_z: float = _player.position.z
		var wish_dir: Vector3 = Vector3.ZERO

		if is_moving:
			var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
			var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
			wish_dir = (right * move.x - fwd * move.y).normalized()
			var extra_p_cols: Array = _sector_manager.get_nearby_colliders(_player.position.x, _player.position.z, 16.0) if _sector_manager != null else []
			var next_xz: Vector2 = _layout.resolve_player_collision(Vector2(
				_player.position.x + wish_dir.x * speed * delta,
				_player.position.z + wish_dir.z * speed * delta
			), extra_p_cols)
			_player.position.x = next_xz.x
			_player.position.z = next_xz.y
			if not _is_first_person:
				var target_yaw: float = atan2(-wish_dir.x, -wish_dir.z)
				_player.rotation.y = lerp_angle(_player.rotation.y, target_yaw, minf(1.0, delta * 11.0))
			_head_bob_t += delta * (12.0 if can_sprint else (8.4 if speed > WALK_SPEED else 5.8))
		else:
			_head_bob_t = 0.0

		if _is_first_person:
			_player.rotation.y = _yaw

		var ground_y: float = WorldLayout.sample_support_height(_player.position.x, _player.position.z)
		if not _grounded or _vel_y > 0.0:
			var was_airborne: bool = not _grounded
			_vel_y -= GRAVITY * delta
			_player.position.y += _vel_y * delta
			if _player.position.y <= ground_y:
				_player.position.y = ground_y
				_vel_y = 0.0
				_grounded = true
				if was_airborne:
					_player_char.notify_landed()
		else:
			_player.position.y = ground_y

		var move_dx: float = _player.position.x - prev_x
		var move_dz: float = _player.position.z - prev_z
		var actual_horiz_speed: float = sqrt(move_dx * move_dx + move_dz * move_dz) / maxf(delta, 0.001)
		_last_horiz_speed = actual_horiz_speed
		_player_char.update_animation(delta, actual_horiz_speed, _grounded, can_sprint, _player.rotation.y)

		var target_fov: float = SPRINT_FOV if (can_sprint and actual_horiz_speed > 2.4) else BASE_FOV
		_camera.fov = lerpf(_camera.fov, target_fov, minf(1.0, delta * 7.5))

		if _is_first_person:
			var bob: float = sin(_head_bob_t) * 0.042 if (is_moving and _grounded) else 0.0
			_camera.position = _player.position + Vector3(0.0, 1.64 + bob, 0.0)
			_camera.rotation = Vector3(_pitch, _yaw, 0.0)
		elif _intro_active:
			_intro_timer += delta
			var t: float = clampf(_intro_timer / INTRO_DURATION, 0.0, 1.0)
			var ease_t: float = t * t * (3.0 - 2.0 * t)
			var cur_yaw: float = lerpf(INTRO_START_YAW, _yaw, ease_t)
			var cur_pitch: float = lerpf(INTRO_START_PITCH, _pitch, ease_t)
			var cur_dist: float = lerpf(INTRO_START_DIST, _cam_dist, ease_t)
			var focus := _player.position + Vector3(0.0, lerpf(1.32, 1.40, ease_t), 0.0)
			var cam_offset := Vector3(
				sin(cur_yaw) * cos(cur_pitch) * cur_dist,
				sin(cur_pitch) * cur_dist,
				cos(cur_yaw) * cos(cur_pitch) * cur_dist
			)
			_camera.position = _layout.clamp_camera_pos(focus, focus + cam_offset)
			_camera.look_at(focus, Vector3.UP)
			if t >= 1.0:
				_intro_active = false
		else:
			var look_ahead := wish_dir * (0.38 if can_sprint else (0.18 if is_moving else 0.0))
			var focus := _player.position + Vector3(0.0, 1.40, 0.0) + look_ahead
			var cam_offset := Vector3(
				sin(_yaw) * cos(_pitch) * _cam_dist,
				sin(_pitch) * _cam_dist,
				cos(_yaw) * cos(_pitch) * _cam_dist
			)
			var target_pos: Vector3 = _layout.clamp_camera_pos(focus, focus + cam_offset)
			_camera.position = _camera.position.lerp(target_pos, minf(1.0, delta * 12.0))
			_camera.look_at(focus, Vector3.UP)

		if _is_near_car_interact():
			_beacon.visible = false
			_hud.set_prompt("Tap Interact [E] — Drive Muscle Car", true)
		else:
			var nearest_idx: int = _find_nearest_pickup()
			if nearest_idx >= 0:
				var td: Dictionary = _layout.targets[nearest_idx]
				var p_type: int = int(td["type"])
				_beacon.visible = true
				_beacon.position = Vector3(float(td["x"]), float(td["y"]) + 1.05 + sin(t_now * 3.8) * 0.12, float(td["z"]))
				_beacon.rotation.y = t_now * 2.2
				_hud.set_prompt("Tap Interact [E] — " + WorldLayout.PICKUP_NAMES[p_type], true)
			elif _is_near_campfire_interact():
				_beacon.visible = false
				var action: String = "Extinguish campfire" if _survival.campfire_lit else "Light campfire (1 Wood)"
				_hud.set_prompt("Tap Interact [E] — " + action, true)
			else:
				_beacon.visible = false
				_hud.set_prompt("Warming by campfire" if _survival.is_near_fire else "", false)

	if _survival.campfire_lit:
		var f: float = 0.88 + sin(t_now * 11.5) * 0.14
		_campfire_flame.scale = Vector3(1.0, f, 1.0)
		if _campfire_flame_inner != null:
			var fi: float = 0.86 + cos(t_now * 15.0) * 0.16
			_campfire_flame_inner.scale = Vector3(1.0, fi, 1.0)
		_campfire_light.light_energy = 2.2 + sin(t_now * 9.5) * 0.38
		var near_cf: bool = _camera.global_position.distance_squared_to(Vector3(WorldLayout.CAMPFIRE_POS.x, 0.0, WorldLayout.CAMPFIRE_POS.y)) <= 1600.0
		if _campfire_embers != null: _campfire_embers.emitting = _fx_enabled and near_cf
		if _campfire_smoke != null: _campfire_smoke.emitting = _fx_enabled and near_cf

	# Step pooled FX/audio emitters & gentle Westgate hazard beacon pulse at dusk/night
	if _object_pool != null:
		_object_pool.step(delta)
	if _fx_enabled and _object_pool != null and _in_vehicle and _car != null and _last_horiz_speed > 4.5 and (_hud.drive_brake > 0.3 or _hud.drive_handbrake > 0.3):
		_dust_puff_timer -= delta
		if _dust_puff_timer <= 0.0:
			_dust_puff_timer = 0.14
			var r_off := Vector3(cos(_car.vehicle_yaw) * 0.82, 0.22, -sin(_car.vehicle_yaw) * 0.82)
			var back_p := Vector3(sin(_car.vehicle_yaw) * 1.45, 0.0, cos(_car.vehicle_yaw) * 1.45)
			_object_pool.spawn_puff(_car.global_position + back_p + r_off, Vector3(0.0, 0.7, 0.0), 0.52, 0.45, 1.55)
			_object_pool.spawn_puff(_car.global_position + back_p - r_off, Vector3(0.0, 0.7, 0.0), 0.52, 0.45, 1.55)
	if _warn_light_mat != null:
		_blink_warn_t += delta
		var pulse_w: float = 0.5 + 0.5 * sin(_blink_warn_t * 3.1)
		var night_w: float = clampf(1.0 - _last_day_f * 1.2, 0.25, 1.0)
		_warn_light_mat.emission_energy_multiplier = lerpf(0.18, 2.8 * night_w, pulse_w)

	if _audio_mgr != null:
		var focus_a: Vector3 = _car.global_position if (_in_vehicle and _car != null) else _player.global_position
		var raw_surf: String = _car.surface_type if (_in_vehicle and _car != null) else WorldLayout.sample_surface_type(_player.position.x, _player.position.z)
		var surf_cap: String = raw_surf.capitalize()
		var rpm_v: float = _car.get_rpm_ratio() if (_in_vehicle and _car != null) else 0.14
		var thr_v: float = clampf(_hud.drive_throttle + (1.0 if Input.is_key_pressed(KEY_W) else 0.0), 0.0, 1.0) if _in_vehicle else 0.0
		var wet_v: float = _weather.wetness if _weather != null else 0.0
		var rain_v: float = _weather.rain_intensity if _weather != null else 0.0
		_audio_mgr.update_state(delta, focus_a, _last_horiz_speed, _grounded, is_indoor_now, _in_vehicle, rpm_v, thr_v, surf_cap, _current_zone, _last_day_f, wet_v, rain_v)

	# Keep top-center CompassStrip synced every frame
	var compass_yaw: float = _car.vehicle_yaw if (_in_vehicle and _car != null) else _yaw
	_hud.set_compass_heading(compass_yaw)

	_minimap_tick_timer += raw_delta
	if _minimap_tick_timer >= 0.05:
		_minimap_tick_timer = 0.0
		var map_yaw: float = _car.vehicle_yaw if (_in_vehicle and _car != null) else _yaw
		var car_xz := Vector2(_car.position.x, _car.position.z) if _car != null else Vector2(WorldLayout.CAR_SPAWN_X, WorldLayout.CAR_SPAWN_Z)
		var car_yaw_v: float = _car.vehicle_yaw if _car != null else WorldLayout.CAR_SPAWN_YAW
		_hud.update_minimap(Vector2(_player.position.x, _player.position.z), map_yaw, car_xz, car_yaw_v, _in_vehicle, _survival.campfire_lit)

	_slow_tick_timer += raw_delta
	if _slow_tick_timer >= 0.25:
		_slow_tick_timer = 0.0
		_update_chunk_lods()
		# Distance-gate shadowless interior fill lights (< 45 m & dusk/night/overcast)
		var focus_l: Vector3 = _car.global_position if (_in_vehicle and _car != null) else _player.global_position
		var interior_energy: float = lerpf(1.9, 0.35, _last_day_f)
		for il in _interior_lights:
			if il is OmniLight3D:
				var om := il as OmniLight3D
				var near_il: bool = om.global_position.distance_squared_to(focus_l) <= 2025.0
				om.visible = near_il and _last_day_f < 0.88
				om.light_energy = interior_energy
		_hud.update_survival(_survival)
		if _telemetry.phase != "idle":
			_hud.set_bench_label(_telemetry.phase_button_label())

		var stats: Dictionary = _telemetry.compute_live_stats()
		var p: Dictionary = QUALITY_PRESETS[_quality_idx]
		var draws: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var objs: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		var tris: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		var mem_mib: float = Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
		var vram_mib: float = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
		var sh_txt: String = ("%dpx" % int(p["shadow_size"])) if bool(p["shadows"]) else "OFF"
		var mode_str: String = ("CAR %.0fkm/h %s" % [car_kmh, "CAB" if _vehicle_cam_mode == 1 else "CHS"]) if _in_vehicle else ("%s %.1fm/s" % [_player_char.current_state_name(), _last_horiz_speed])
		var dbg: Dictionary = _build_debug_diagnostics()
		var car_pt_s: String = ("(%.1f,%.1f,%.1f)" % [_car.position.x, _car.position.y, _car.position.z]) if _car != null else "NONE"
		var wx_stats_hud: Dictionary = _weather.get_stats() if _weather != null else {}
		var sec_stats: Dictionary = _sector_manager.get_stats() if _sector_manager != null else {"loaded_count": 1, "active_count": 1, "near_count": 1, "middle_count": 0, "far_count": 0, "last_load_ms": 0.0}
		var cur_sec: Vector2i = WorldLayout.world_to_sector(_player.position.x, _player.position.z)
		if _state_store != null and _car != null:
			_state_store.update_vehicle_state(_car.position.x, _car.position.z, _car.vehicle_yaw, _car.headlights_on, _car.surface_type)
		if _weather != null:
			_hud.set_weather_label(_weather.get_short_label(), _weather.auto_cycle)
		var mm_total: int = _lod_visible_trees + _lod_visible_bushes + _lod_visible_ferns + _lod_visible_grass
		var aud_v: int = _audio_mgr.get_active_voices() if _audio_mgr != null else 0
		var occ_n: int = int(_town_info.get("occluder_count", 0)) + int(_e4_info.get("occluder_count", 0))
		var text: String = "FPS: %.1f (1%%: %.1f) · %.1fms · %s\nP50/95/99: %.1f / %.1f / %.1f ms\nDraws:%d Objs:%d Tris:%d Mem:%.0fM VRAM:%.0fM\nMM:%d Trees:%d (L%d/%d/%d) Occ:%d Aud:%d\nSec:(%d,%d) Ld:%d/%d N%d/M%d/F%d %.1fms\nTown:%s(%db/%dm) Car:%s %s\nE4: Ind:%d Frm:%d Brdg:%d Riv:%s\nWx:%s Wet:%.0f%% Rain:%d %s\nPlr:(%.1f,%.1f,%.1f) Map:%s(%d/%.2fms)\n%s · Res%.0f%% · Shd:%s · Blm:%s Refl:%s" % [
			float(stats["avg_fps"]), float(stats["low_1pct_fps"]), frame_ms, ("CAR" if _in_vehicle else ("FP" if _is_first_person else "TP")),
			float(stats["p50_ms"]), float(stats["p95_ms"]), float(stats["p99_ms"]),
			draws, objs, tris, mem_mib, vram_mib,
			mm_total, _lod_visible_trees, _lod0_tree_chunks, _lod1_tree_chunks, _lod2_tree_chunks, occ_n, aud_v,
			cur_sec.x, cur_sec.y, int(sec_stats["loaded_count"]), 64, int(sec_stats["near_count"]), int(sec_stats["middle_count"]), int(sec_stats["far_count"]), float(sec_stats["last_load_ms"]),
			"YES" if bool(dbg["town_instantiated"]) else "NO", int(dbg["town_buildings"]), int(dbg["town_meshes"]),
			"YES" if bool(dbg["vehicle_instantiated"]) else "NO", car_pt_s,
			int(dbg["e4_ind_buildings"]), int(dbg["e4_farm_buildings"]), int(dbg["e4_bridges"]), "OK" if bool(dbg["e4_water_ok"]) else "NO",
			str(wx_stats_hud.get("state", "CLEAR")), float(wx_stats_hud.get("wetness", 0.0)) * 100.0, int(wx_stats_hud.get("rain_particles", 0)), ("IN" if bool(wx_stats_hud.get("sheltered", false)) else "OUT"),
			_player.position.x, _player.position.y, _player.position.z,
			"YES" if bool(dbg["minimap_initialized"]) else "NO", int(dbg["minimap_markers"]), float(dbg["minimap_draw_usec"]) / 1000.0,
			str(p["name"]), float(p["scale"]) * 100.0, sh_txt, "ON" if _bloom_enabled else "OFF", "ON" if _refl_enabled else "OFF"
		]
		_hud.update_metrics(text, float(stats["avg_fps"]), frame_ms)
