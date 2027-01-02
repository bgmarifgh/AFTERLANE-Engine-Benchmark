extends Node3D

## AFTERLANE Phase 3 — Vehicle-Only 2.0 km x 2.0 km Modern Open-World Racing Scene
## Spawns directly inside charger_rt_classic on Grand Parkway inside a 64-sector
## (8 x 8 x 256 m) streamed green modern world with bridges, tunnels, and mountain touge.
## Preserves legacy res://scenes/main.tscn, drivable_car.gd, Car Lab, and survival files.

const QUALITY_LABELS: Array[String] = ["LOW", "MED", "HIGH"]
const TIME_PRESETS: Array[float] = [0.26, 0.50, 0.72, 0.94] # Dawn, Noon, Golden Hour, Night

var _road_net: CityRoadNetwork
var _city_assets: CityAssetFactory
var _city_streamer: CitySectorStreamer
var _city_layout: CityWorldLayout

var _object_pool: ObjectPool
var _audio_mgr: AudioManager
var _weather: WeatherController

var _registry: VehicleRegistry
var _vehicle: VehicleController
var _hud: RacingHUD
var _race_manager: RaceManager
var _ghost_playback: GhostPlayback
var _remote_players_root: Node3D
var _network_manager: NetworkManager

var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _reflection_probe: ReflectionProbe

var _camera: Camera3D
var _cam_mode: int = VehiclePresentation.CameraMode.CHASE
var _cam_zoom: float = 7.0
var _cam_look_yaw: float = 0.0
var _cam_look_pitch: float = 0.0
var _cam_drag_idle_t: float = 0.0
var _cam_pos_smooth: Vector3 = Vector3.ZERO
var _cam_look_smooth: Vector3 = Vector3.ZERO
var _cam_initialized: bool = false

var _quality_idx: int = 1
var _day_progress: float = 0.48 # Crisp sunlit late-morning sky
var _time_preset_idx: int = 1
var _day_factor: float = 1.0
var _twilight_w: float = 0.0
var _last_env_sun_dim: float = -1.0
var _last_env_fog: float = -1.0
var _last_env_day: float = -1.0
var _status_timer: float = 0.0
var _last_sector: Vector2i = Vector2i(-999, -999)

func _ready() -> void:
	_road_net = CityRoadNetwork.new()
	_city_assets = CityAssetFactory.new()
	_city_streamer = CitySectorStreamer.new()
	_city_streamer.name = "CitySectorStreamer"
	add_child(_city_streamer)
	_city_streamer.setup(_road_net, _city_assets)

	_city_layout = CityWorldLayout.new()
	_city_layout.configure(_road_net, _city_streamer)

	# Activate opt-in city provider hooks on WorldLayout so unmodified DrivableCar
	# rides real modern city roads, bridges, roundabouts, and surfaces seamlessly.
	WorldLayout.set_city_provider(
		Callable(_road_net, "sample_support_height"),
		Callable(_road_net, "sample_surface_type"),
		Callable(_road_net, "is_on_paved_road"),
		Callable(_road_net, "find_nearest_road_point")
	)

	_setup_environment_and_sun()
	_build_green_horizon_skirt()
	# Stream ONLY the immediate spawn neighborhood (never all 64 sectors at startup on Android!)
	_city_streamer.force_load_neighborhood(CityRoadNetwork.SPAWN_POS_XZ, 1)

	_setup_weather()
	_setup_audio_and_pool()
	_setup_vehicle()
	_setup_camera()
	_setup_hud()
	_setup_racing_gameplay()
	_setup_multiplayer()

	_apply_quality_preset(_quality_idx, false)
	_apply_day_night(_day_progress, true)
	_hud.show_toast("AFTERLANE 2km World — %s Ready" % _vehicle.get_display_name(), 3.0)

func _exit_tree() -> void:
	# Always clear static city provider so legacy survival scenes remain 100% isolated.
	WorldLayout.clear_city_provider()

func _setup_environment_and_sun() -> void:
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_curve = 0.14
	_sky_mat.ground_curve = 0.06
	_sky_mat.sun_angle_max = 18.0
	_sky_mat.sun_curve = 0.08
	_sky_mat.energy_multiplier = 1.05

	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.60, 0.72, 0.82)
	_env.ambient_light_energy = 0.78
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	_env.fog_density = 0.00058
	_env.fog_light_color = Color(0.75, 0.87, 0.95)
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.07
	_env.adjustment_saturation = 1.10
	_env.adjustment_brightness = 1.03
	_env.glow_enabled = false

	var world_env := WorldEnvironment.new()
	world_env.name = "CityWorldEnvironment"
	world_env.environment = _env
	add_child(world_env)

	_sun = DirectionalLight3D.new()
	_sun.name = "CitySun"
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.045
	_sun.shadow_normal_bias = 1.4
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 58.0
	_sun.directional_shadow_pancake_size = 20.0
	add_child(_sun)

func _build_green_horizon_skirt() -> void:
	# Continuous low-cost valley apron + sculpted 360° distant mountain range framing the 2 km world
	# (eliminates abrupt square sector borders and visible flat void edges from high mountain roads)
	var plane := PlaneMesh.new()
	plane.size = Vector2(6200.0, 6200.0)
	var m_floor := StandardMaterial3D.new()
	m_floor.albedo_color = Color(0.16, 0.34, 0.14)
	m_floor.roughness = 0.96
	var mi := MeshInstance3D.new()
	mi.name = "CountrysideHorizonSkirt"
	mi.mesh = plane
	mi.material_override = m_floor
	mi.position = Vector3(1024.0, -4.2, 1024.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

	# Sculpted outer alpine mountain ring (strictly outside all 4 corners: sqrt(1024^2+1024^2)=1448 m)
	var center := Vector2(1024.0, 1024.0)
	var inner_r: float = 1510.0
	var mid_r: float = 2040.0
	var outer_r: float = 2720.0
	var segs: int = 72
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var ring_radii: Array[float] = [inner_r, mid_r, outer_r]
	var ring_pts: Array = []
	var ring_cols: Array = []
	for ri in range(ring_radii.size()):
		var rad: float = ring_radii[ri]
		var pts: Array[Vector3] = []
		var cols: Array[Color] = []
		for si in range(segs + 1):
			var ang: float = (float(si % segs) / float(segs)) * TAU
			var wx: float = center.x + cos(ang) * rad
			var wz: float = center.y + sin(ang) * rad
			var h: float = -3.8
			if ri == 1:
				var n1: float = NaturalNoise.ridged_2d(wx * 0.0014 + 2.3, wz * 0.0014 - 1.9, 3, 2101)
				var n2: float = NaturalNoise.fbm_2d(wx * 0.0022 - 4.1, wz * 0.0022 + 3.2, 3, 2203)
				var east_boost: float = 1.45 if cos(ang) > 0.15 else 1.0
				h = (36.0 + n1 * 92.0 + n2 * 44.0) * east_boost
			elif ri == 2:
				var n3: float = NaturalNoise.ridged_2d(wx * 0.0011 - 5.4, wz * 0.0011 + 6.1, 4, 2309)
				var east_b2: float = 1.38 if cos(ang) > 0.1 else 1.0
				h = (88.0 + n3 * 168.0) * east_b2
			pts.append(Vector3(wx, h, wz))
			var col: Color
			if h < 18.0:
				col = Color(0.16, 0.34, 0.15)
			elif h < 72.0:
				col = Color(0.16, 0.34, 0.15).lerp(Color(0.32, 0.36, 0.34), clampf((h - 18.0) / 54.0, 0.0, 1.0))
			else:
				col = Color(0.32, 0.36, 0.34).lerp(Color(0.56, 0.62, 0.68), clampf((h - 72.0) / 145.0, 0.0, 0.85))
			cols.append(col)
		ring_pts.append(pts)
		ring_cols.append(cols)

	for ri in range(ring_radii.size() - 1):
		var r0: Array = ring_pts[ri] as Array
		var r1: Array = ring_pts[ri + 1] as Array
		var c0: Array = ring_cols[ri] as Array
		var c1: Array = ring_cols[ri + 1] as Array
		for si in range(segs):
			var p00: Vector3 = r0[si] as Vector3
			var p10: Vector3 = r0[si + 1] as Vector3
			var p11: Vector3 = r1[si + 1] as Vector3
			var p01: Vector3 = r1[si] as Vector3
			st.set_color(c0[si] as Color); st.add_vertex(p00)
			st.set_color(c0[si + 1] as Color); st.add_vertex(p10)
			st.set_color(c1[si + 1] as Color); st.add_vertex(p11)
			st.set_color(c0[si] as Color); st.add_vertex(p00)
			st.set_color(c1[si + 1] as Color); st.add_vertex(p11)
			st.set_color(c1[si] as Color); st.add_vertex(p01)

	st.generate_normals()
	var m_mtn := StandardMaterial3D.new()
	m_mtn.vertex_color_use_as_albedo = true
	m_mtn.roughness = 0.94
	m_mtn.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mtn_mi := MeshInstance3D.new()
	mtn_mi.name = "HorizonMountainRange"
	mtn_mi.mesh = st.commit()
	mtn_mi.material_override = m_mtn
	mtn_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mtn_mi)

func _setup_weather() -> void:
	_weather = WeatherController.new()
	_weather.name = "WeatherController"
	add_child(_weather)
	_weather.setup(self, _city_layout, null, null, [], [], _city_assets.wet_mats)

func _setup_audio_and_pool() -> void:
	_object_pool = ObjectPool.new()
	_object_pool.name = "ObjectPool"
	add_child(_object_pool)
	_object_pool.setup(self, 12, 4)

	_audio_mgr = AudioManager.new()
	_audio_mgr.name = "AudioManager"
	add_child(_audio_mgr)
	_audio_mgr.setup(_object_pool)

func _setup_vehicle() -> void:
	_registry = VehicleRegistry.new()
	_registry.load_default_catalog()

	_vehicle = VehicleController.new()
	_vehicle.name = "VehicleController"
	add_child(_vehicle)
	_vehicle.setup(
		_city_layout,
		null,
		CityRoadNetwork.SPAWN_POS_XZ.x,
		CityRoadNetwork.SPAWN_POS_XZ.y,
		CityRoadNetwork.SPAWN_YAW,
		_registry,
		VehicleRegistry.DEFAULT_VEHICLE_ID,
		_quality_idx != 0
	)
	if _vehicle.presentation != null:
		_vehicle.presentation.height_provider = Callable(_road_net, "sample_support_height")
		_vehicle.presentation.tunnel_ceiling_provider = Callable(_road_net, "get_tunnel_info")
	var car_node: Node3D = _vehicle.get_car_node()
	if car_node != null:
		_reflection_probe = ReflectionProbe.new()
		_reflection_probe.name = "VehicleReflectionProbe"
		_reflection_probe.position = Vector3(0.0, 1.4, 0.0)
		_reflection_probe.size = Vector3(18.0, 9.0, 18.0)
		_reflection_probe.box_projection = false
		_reflection_probe.update_mode = ReflectionProbe.UPDATE_ONCE
		_reflection_probe.intensity = 0.72
		_reflection_probe.max_distance = 36.0
		car_node.add_child(_reflection_probe)

func _setup_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "RacingCamera"
	_camera.near = 0.2
	_camera.far = 1150.0
	_camera.fov = 64.0
	_camera.current = true
	add_child(_camera)
	_update_camera(0.016, true)

func _setup_hud() -> void:
	_hud = RacingHUD.new()
	_hud.name = "RacingHUD"
	add_child(_hud)
	_hud.setup(_city_layout, _vehicle)
	_hud.navigation.bind_city_road_network(_road_net)
	_hud.refresh_touch_blocking_controls()
	_hud.camera_cycle_requested.connect(_on_camera_cycle)
	_hud.zoom_delta_requested.connect(_on_zoom_delta)
	_hud.camera_look_dragged.connect(_on_camera_look_drag)
	_hud.weather_cycle_requested.connect(_on_weather_cycle)
	_hud.time_cycle_requested.connect(_on_time_cycle)
	_hud.quality_cycle_requested.connect(_on_quality_cycle)
	_hud.garage_requested.connect(_on_open_garage)

	_city_streamer.sector_loaded.connect(func(coord: Vector2i, dist_name: String) -> void:
		if _hud != null and not dist_name.is_empty():
			_hud.show_toast("Entering %s" % dist_name, 1.8)
	)

func _setup_racing_gameplay() -> void:
	_ghost_playback = GhostPlayback.new()
	add_child(_ghost_playback)

	_race_manager = RaceManager.new()
	_race_manager.name = "RaceManager"
	add_child(_race_manager)
	_race_manager.setup(self, _ghost_playback)
	_race_manager.reposition_vehicle_requested.connect(_on_race_reposition)
	_race_manager.toast_requested.connect(func(msg: String, dur: float) -> void:
		if _hud != null:
			_hud.show_toast(msg, dur)
	)
	_race_manager.mode_changed.connect(func(_m: int, _ev: RaceDefinition) -> void:
		if _hud != null and _hud.navigation != null and _race_manager != null:
			_hud.navigation.clear_destination()
			_hud.navigation.set_checkpoints(_race_manager.get_map_checkpoints())
	)
	_race_manager.checkpoint_passed.connect(func(_cp: int, _tot: int, _lap: int, _tl: int) -> void:
		if _hud != null and _hud.navigation != null and _race_manager != null:
			_hud.navigation.set_checkpoints(_race_manager.get_map_checkpoints())
	)
	_race_manager.event_finished.connect(func(_res: RaceResults) -> void:
		if _hud != null:
			_hud.release_all_touch_inputs()
			if _hud.navigation != null and _race_manager != null:
				_hud.navigation.set_checkpoints(_race_manager.get_map_checkpoints())
	)

	if _hud != null:
		_hud.bind_race_manager(_race_manager)
		_hud.hud_settings_updated.connect(func(s: HUDSettings) -> void:
			if _race_manager != null:
				_race_manager.set_free_roam_drift_enabled(s.show_free_roam_drift)
		)
		_hud.event_start_requested.connect(func(ev_id: String) -> void:
			var veh_id: String = _vehicle.definition.vehicle_id if (_vehicle != null and _vehicle.definition != null) else VehicleRegistry.DEFAULT_VEHICLE_ID
			_race_manager.start_event(ev_id, veh_id)
		)
		_hud.event_retry_requested.connect(func() -> void:
			var veh_id: String = _vehicle.definition.vehicle_id if (_vehicle != null and _vehicle.definition != null) else VehicleRegistry.DEFAULT_VEHICLE_ID
			_race_manager.retry_current_event(veh_id)
		)
		_hud.event_free_roam_requested.connect(func() -> void:
			_race_manager.return_to_free_roam()
		)
		if _hud.navigation != null:
			_hud.navigation.set_checkpoints(_race_manager.get_map_checkpoints())

func _setup_multiplayer() -> void:
	# Dedicated root outside CitySectorStreamer so remote players stay visible across sector streaming
	_remote_players_root = Node3D.new()
	_remote_players_root.name = "RemotePlayersRoot"
	add_child(_remote_players_root)

	_network_manager = NetworkManager.new()
	_network_manager.name = "NetworkManager"
	add_child(_network_manager)
	var veh_id: String = _vehicle.definition.vehicle_id if (_vehicle != null and _vehicle.definition != null) else VehicleRegistry.DEFAULT_VEHICLE_ID
	_network_manager.setup(_remote_players_root, veh_id)

	_network_manager.connection_state_changed.connect(func(st: int, detail: String) -> void:
		if _hud != null and st == NetworkManager.ConnState.ONLINE:
			_hud.show_toast("Connected: %s" % detail, 2.2)
	)
	_network_manager.player_joined.connect(func(pid: int, p_name: String) -> void:
		if _hud != null:
			_hud.show_toast("%s [#%d] joined" % [p_name, pid], 2.0)
	)
	_network_manager.player_left.connect(func(pid: int, _why: String) -> void:
		if _hud != null:
			_hud.show_toast("Player #%d left" % pid, 1.8)
	)
	_network_manager.connection_error.connect(func(msg: String) -> void:
		if _hud != null and not msg.is_empty():
			_hud.show_toast(msg, 2.6)
	)

	if _hud != null:
		_hud.bind_network_manager(_network_manager)
		_hud.mp_connect_requested.connect(func(addr: String, prt: int, nm: String) -> void:
			_network_manager.connect_to_server(addr, prt, nm)
		)
		_hud.mp_disconnect_requested.connect(func() -> void:
			_network_manager.disconnect_from_server("User disconnected")
		)

func _on_race_reposition(world_pos: Vector3, yaw_rad: float) -> void:
	if _vehicle == null:
		return
	var start_xz := Vector2(world_pos.x, world_pos.z)
	if _city_streamer != null:
		_city_streamer.force_load_neighborhood(start_xz, 1)
	if _road_net != null:
		_road_net.set_reference_elevation(world_pos.y)
	var car_node: Node3D = _vehicle.get_car_node()
	if car_node != null:
		var exact_y: float = _road_net.sample_support_height(world_pos.x, world_pos.z) if _road_net != null else world_pos.y
		car_node.position = Vector3(world_pos.x, exact_y, world_pos.z)
		car_node.rotation = Vector3(0.0, yaw_rad, 0.0)
		if car_node is DrivableCar:
			var dc := car_node as DrivableCar
			dc.vehicle_yaw = yaw_rad
			dc.velocity_xz = Vector2.ZERO
			dc.signed_speed = 0.0
			dc.steer_angle = 0.0
	if _hud != null:
		_hud.release_all_touch_inputs()
	_cam_look_yaw = 0.0
	_cam_look_pitch = 0.0
	_update_camera(0.016, true)

func _on_camera_cycle() -> void:
	_cam_mode = (_cam_mode + 1) % VehiclePresentation.CAMERA_LABELS.size()
	_cam_look_yaw = 0.0
	_cam_look_pitch = 0.0
	_hud.show_toast("Camera: %s" % VehiclePresentation.CAMERA_LABELS[_cam_mode], 1.4)

func _on_zoom_delta(delta_zoom: float) -> void:
	_cam_zoom = clampf(_cam_zoom + delta_zoom, 4.4, 12.2)

func _on_camera_look_drag(delta_px: Vector2) -> void:
	_cam_look_yaw = wrapf(_cam_look_yaw - delta_px.x * 0.0052, -PI, PI)
	_cam_look_pitch = clampf(_cam_look_pitch - delta_px.y * 0.0038, -0.35, 0.55)
	_cam_drag_idle_t = 0.0

func _on_weather_cycle() -> void:
	if _weather != null:
		_weather.cycle_weather(4.0)
		_hud.show_toast("Weather: %s" % _weather.get_short_label(), 1.8)

func _on_time_cycle() -> void:
	_time_preset_idx = (_time_preset_idx + 1) % TIME_PRESETS.size()
	_day_progress = TIME_PRESETS[_time_preset_idx]
	_apply_day_night(_day_progress, true)
	_hud.show_toast("Time: %s" % _format_clock(_day_progress), 1.6)

func _on_open_garage() -> void:
	if _hud != null:
		_hud.release_all_touch_inputs()
	var garage_scene: String = "res://scenes/development/car_lab/car_preview.tscn"
	if ResourceLoader.exists(garage_scene):
		get_tree().change_scene_to_file(garage_scene)
	elif _hud != null:
		_hud.show_toast("Garage scene not available", 2.0)

func _on_quality_cycle() -> void:
	_quality_idx = (_quality_idx + 1) % QUALITY_LABELS.size()
	_apply_quality_preset(_quality_idx, true)

func _apply_quality_preset(idx: int, notify: bool) -> void:
	_quality_idx = clampi(idx, 0, 2)
	var allow_spots: bool = (_quality_idx != 0)
	var fx_on: bool = (_quality_idx != 0)
	if _sun != null:
		_sun.shadow_enabled = (_quality_idx != 0)
		_sun.directional_shadow_max_distance = 48.0 if _quality_idx == 1 else 74.0
	if _camera != null:
		_camera.far = 780.0 if _quality_idx == 0 else (1150.0 if _quality_idx == 1 else 1650.0)
	if _reflection_probe != null:
		_reflection_probe.visible = (_quality_idx != 0)
		_reflection_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	if _env != null:
		_env.glow_enabled = (_quality_idx == 2)
	if _weather != null:
		_weather.apply_quality_preset(_quality_idx)
	if _city_streamer != null:
		# Keep load_radius lean on mobile LOW/MED (3x3 = 9 sectors max); HIGH uses 2 (1 sector/frame budget)
		_city_streamer.load_radius = 2 if _quality_idx == 2 else 1
		_city_streamer.unload_radius = 3 if _quality_idx == 2 else 2
	if _vehicle != null and _vehicle.presentation != null:
		_vehicle.presentation.apply_quality(allow_spots, fx_on)
	if notify and _hud != null:
		_hud.show_toast("Graphics: %s" % QUALITY_LABELS[_quality_idx], 1.6)

func _apply_day_night(progress: float, force: bool = false) -> void:
	var sun_dim_now: float = _weather.sun_dim if _weather != null else 1.0
	var fog_now: float = _weather.fog_amount if _weather != null else 0.0
	if not force:
		if absf(progress - _last_env_day) < 0.002 and absf(sun_dim_now - _last_env_sun_dim) < 0.01 and absf(fog_now - _last_env_fog) < 0.01:
			return
	_last_env_day = progress
	_last_env_sun_dim = sun_dim_now
	_last_env_fog = fog_now

	var sun_ang: float = (progress - 0.25) * TAU
	var elev: float = sin(sun_ang)
	_day_factor = clampf((elev + 0.14) / 0.42, 0.0, 1.0)
	_twilight_w = clampf(1.0 - absf(elev) / 0.28, 0.0, 1.0)

	if _sun != null:
		var pitch_deg: float = clampf(rad_to_deg(asin(clampf(elev, -1.0, 1.0))), -80.0, 78.0)
		_sun.rotation_degrees = Vector3(-maxf(pitch_deg, 12.0), -36.0 + progress * 44.0, 0.0)
		var base_col: Color = Color(1.0, 0.97, 0.90).lerp(Color(1.0, 0.66, 0.36), _twilight_w * 0.72)
		_sun.light_color = base_col
		_sun.light_energy = lerpf(0.24, 1.55, _day_factor) * sun_dim_now

	if _sky_mat != null:
		var sky_top: Color = Color(0.03, 0.05, 0.12).lerp(Color(0.16, 0.46, 0.86), _day_factor)
		var horizon: Color = Color(0.08, 0.12, 0.20).lerp(Color(0.74, 0.87, 0.96), _day_factor)
		horizon = horizon.lerp(Color(0.96, 0.58, 0.30), _twilight_w * 0.68)
		_sky_mat.sky_top_color = sky_top
		_sky_mat.sky_horizon_color = horizon
		_sky_mat.ground_horizon_color = horizon.darkened(0.16)

	if _env != null:
		var amb_mul: float = _weather.ambient_mul if _weather != null else 1.0
		_env.ambient_light_color = Color(0.16, 0.22, 0.34).lerp(Color(0.62, 0.74, 0.84), _day_factor)
		_env.ambient_light_energy = lerpf(0.28, 0.76, _day_factor) * amb_mul
		_env.fog_light_color = _sky_mat.sky_horizon_color if _sky_mat != null else Color(0.74, 0.86, 0.94)
		_env.fog_density = lerpf(0.00056, 0.0048, fog_now)

	if _city_assets != null:
		_city_assets.apply_day_factor(_day_factor)
	if _vehicle != null and _vehicle.presentation != null:
		_vehicle.presentation.set_day_factor(_day_factor)

func _format_clock(progress: float) -> String:
	var total_min: int = int(fposmod(progress, 1.0) * 1440.0)
	return "%02d:%02d" % [total_min / 60, total_min % 60]

func _physics_process(delta: float) -> void:
	if _vehicle == null or _hud == null:
		return

	# Feed current vehicle Y into CityRoadNetwork BEFORE step() so layered tunnel/overpass
	# queries keep unmodified DrivableCar locked to the correct vertical road deck.
	if _road_net != null:
		_road_net.set_reference_elevation(_vehicle.get_world_position().y)

	var input: VehicleInputState = _hud.collect_vehicle_input(delta)
	if _race_manager != null and _race_manager.is_input_locked():
		input.throttle = 0.0
		input.reverse = 0.0
		input.steer = 0.0
		input.brake = 1.0
		input.handbrake = 0.0
	if _city_layout != null:
		_city_layout.last_collision_hit = false
	_vehicle.step(delta, input)

	var car_pos: Vector3 = _vehicle.get_world_position()
	var car_xz: Vector2 = Vector2(car_pos.x, car_pos.z)

	if _city_streamer != null:
		_city_streamer.update_focus(car_xz)

	if _race_manager != null:
		var ground_y: float = _road_net.sample_support_height(car_pos.x, car_pos.z) if _road_net != null else car_pos.y
		var hit_now: bool = _city_layout.last_collision_hit if _city_layout != null else false
		var vs: VehicleVisualState = _vehicle.get_visual_state()
		_race_manager.step(
			delta,
			car_pos,
			vs.rotation_euler,
			_vehicle.get_yaw(),
			_vehicle.get_velocity_xz(),
			absf(_vehicle.get_signed_speed_ms()),
			vs.gear_label,
			ground_y,
			vs.surface_type,
			hit_now,
			vs.handbrake_active
		)

	if _network_manager != null:
		_network_manager.step(delta, _vehicle.get_visual_state())

	var cur_sec: Vector2i = CityRoadNetwork.world_to_city_sector(car_xz.x, car_xz.y)
	if cur_sec != _last_sector:
		_last_sector = cur_sec

	var zone_name: String = _road_net.get_road_or_district_name(car_xz)
	if _weather != null:
		_weather.step(delta, car_pos, zone_name, true, _day_factor, _twilight_w)
		if _city_assets != null:
			_city_assets.apply_wind(_weather.wind_strength, _weather.wind_dir)
		if _vehicle.presentation != null:
			_vehicle.presentation.apply_weather(_weather.wetness, _weather.rain_intensity)
		_apply_day_night(_day_progress, false)

	if _audio_mgr != null:
		_audio_mgr.update_state(
			delta,
			car_pos,
			absf(_vehicle.get_signed_speed_ms()),
			true,
			_cam_mode == VehiclePresentation.CameraMode.CABIN,
			true,
			_vehicle.get_rpm_ratio(),
			input.throttle,
			_vehicle.get_surface_type(),
			zone_name,
			_day_factor,
			_weather.wetness if _weather != null else 0.0,
			_weather.rain_intensity if _weather != null else 0.0
		)

	_update_camera(delta, false)

	var cam_lbl: String = VehiclePresentation.CAMERA_LABELS[_cam_mode]
	_hud.update_hud(delta, zone_name, cam_lbl)

	_status_timer += delta
	if _status_timer >= 0.35:
		_status_timer = 0.0
		var w_lbl: String = _weather.get_short_label() if _weather != null else "CLEAR"
		var t_inf: Dictionary = _road_net.get_tunnel_info(car_xz.x, car_xz.y, car_pos.y)
		var surf_lbl: String = "TUNNEL" if bool(t_inf["in_tunnel"]) else _vehicle.get_surface_type().to_upper()
		_hud.set_environment_status(_format_clock(_day_progress), w_lbl, QUALITY_LABELS[_quality_idx], Engine.get_frames_per_second(), surf_lbl)

func _update_camera(delta: float, snap: bool) -> void:
	if _camera == null or _vehicle == null or _vehicle.presentation == null:
		return

	_cam_drag_idle_t += delta
	if _cam_drag_idle_t > 2.2 and absf(_vehicle.get_signed_speed_ms()) > 2.0:
		_cam_look_yaw = lerpf(_cam_look_yaw, 0.0, minf(1.0, delta * 2.4))
		_cam_look_pitch = lerpf(_cam_look_pitch, 0.0, minf(1.0, delta * 2.4))

	var anchor: Dictionary = _vehicle.presentation.get_camera_anchor(_cam_mode, _cam_zoom, _cam_look_yaw, _cam_look_pitch, 64.0)
	var target_pos: Vector3 = anchor["pos"] as Vector3
	var look_target: Vector3 = anchor["target"] as Vector3
	var target_fov: float = float(anchor["fov"])

	if snap or not _cam_initialized or _cam_mode == VehiclePresentation.CameraMode.CABIN or _cam_mode == VehiclePresentation.CameraMode.HOOD:
		_cam_pos_smooth = target_pos
		_cam_look_smooth = look_target
		_camera.fov = target_fov
		_cam_initialized = true
	else:
		var spd_r: float = clampf(absf(_vehicle.get_signed_speed_ms()) / 24.5, 0.0, 1.0)
		var xz_alpha: float = minf(1.0, delta * lerpf(8.5, 13.0, spd_r))
		var y_alpha: float = minf(1.0, delta * 7.2)
		_cam_pos_smooth.x = lerpf(_cam_pos_smooth.x, target_pos.x, xz_alpha)
		_cam_pos_smooth.z = lerpf(_cam_pos_smooth.z, target_pos.z, xz_alpha)
		_cam_pos_smooth.y = lerpf(_cam_pos_smooth.y, target_pos.y, y_alpha)
		_cam_look_smooth = _cam_look_smooth.lerp(look_target, minf(1.0, delta * 14.0))
		_camera.fov = lerpf(_camera.fov, target_fov, minf(1.0, delta * 5.8))

	_camera.global_position = _cam_pos_smooth
	_camera.look_at(_cam_look_smooth, Vector3.UP)
