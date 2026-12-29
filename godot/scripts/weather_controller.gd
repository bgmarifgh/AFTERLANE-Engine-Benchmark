class_name WeatherController
extends Node

## AFTERLANE E5 — Centralized Dynamic Weather & Environmental Atmosphere Controller
## Manages 4 grounded survival weather states (CLEAR, CLOUDY, RAIN, FOG) with smooth transitions,
## single-draw GPU-wrapped rain streaks, 0-sampler procedural cloud dome, wet surface modulation,
## wind uniforms for vegetation/water, distant thunder/lightning flashes, and crossfaded ambient audio.
## Strictly preserves DayNightController: outputs modifiers applied on top of day/night base lighting.

enum WeatherState { CLEAR = 0, CLOUDY = 1, RAIN = 2, FOG = 3 }

const STATE_NAMES: Array[String] = ["CLEAR", "CLOUDY", "RAIN", "FOG"]
const STATE_SHORT: Array[String] = ["Clr", "Cld", "Rain", "Fog"]

const STATE_PROFILES: Array[Dictionary] = [
	{
		"cloud_cover": 0.14,
		"fog_amount": 0.0,
		"rain_intensity": 0.0,
		"wind_strength": 0.22,
		"sun_dim": 1.0,
		"ambient_mul": 1.0,
		"sky_desat": 0.0,
		"min_dur": 55.0,
		"max_dur": 85.0
	},
	{
		"cloud_cover": 0.80,
		"fog_amount": 0.24,
		"rain_intensity": 0.0,
		"wind_strength": 0.56,
		"sun_dim": 0.56,
		"ambient_mul": 0.92,
		"sky_desat": 0.62,
		"min_dur": 40.0,
		"max_dur": 65.0
	},
	{
		"cloud_cover": 0.92,
		"fog_amount": 0.42,
		"rain_intensity": 1.0,
		"wind_strength": 0.78,
		"sun_dim": 0.46,
		"ambient_mul": 0.88,
		"sky_desat": 0.78,
		"min_dur": 36.0,
		"max_dur": 56.0
	},
	{
		"cloud_cover": 0.58,
		"fog_amount": 1.0,
		"rain_intensity": 0.0,
		"wind_strength": 0.18,
		"sun_dim": 0.52,
		"ambient_mul": 0.96,
		"sky_desat": 0.82,
		"min_dur": 36.0,
		"max_dur": 52.0
	}
]

const RAIN_PRESET_COUNTS: Array[int] = [140, 260, 380]
const RAIN_PRESET_WIDTHS: Array[float] = [20.0, 28.0, 34.0]
const RAIN_PRESET_HEIGHTS: Array[float] = [13.0, 15.0, 17.0]
const WIND_PRESET_DISTS: Array[float] = [55.0, 82.0, 105.0]

var current_state: WeatherState = WeatherState.CLEAR
var target_state: WeatherState = WeatherState.CLEAR
var auto_cycle: bool = true

# Smoothed live atmosphere parameters [0..1]
var cloud_cover: float = 0.14
var fog_amount: float = 0.0
var rain_intensity: float = 0.0
var wetness: float = 0.0
var wind_strength: float = 0.22
var wind_dir: Vector2 = Vector2(0.85, 0.52).normalized()
var sun_dim: float = 1.0
var ambient_mul: float = 1.0
var sky_desat: float = 0.0
var thunder_flash: float = 0.0
var is_sheltered: bool = false

var _blend_start: Dictionary = {}
var _blend_elapsed: float = 0.0
var _blend_dur: float = 1.0
var _blending: bool = false
var _state_timer: float = 65.0
var _time_acc: float = 0.0
var _uniform_timer: float = 0.0
var _audio_timer: float = 0.0
var _quality_idx: int = 1

var _thunder_cooldown: float = 18.0
var _thunder_delay_timer: float = -1.0
var _thunder_pending_db: float = -10.0

var _rng := RandomNumberGenerator.new()

# Visual scene references
var _cloud_dome: MeshInstance3D
var _cloud_mat: ShaderMaterial
var _rain_node: MultiMeshInstance3D
var _rain_mm: MultiMesh
var _rain_mat: ShaderMaterial
var _terrain_mat: ShaderMaterial
var _water_mat: ShaderMaterial
var _foliage_wind_mats: Array[ShaderMaterial] = []
var _bark_wind_mats: Array[ShaderMaterial] = []
var _wet_mats: Array[Dictionary] = [] # {mat: StandardMaterial3D, base_rough: float, wet_rough: float, base_col: Color, darken: float}
var _layout: WorldLayout

# Ambient audio players
var _aud_wind_light: AudioStreamPlayer
var _aud_wind_strong: AudioStreamPlayer
var _aud_rain: AudioStreamPlayer
var _aud_rain_roof: AudioStreamPlayer
var _aud_thunder: AudioStreamPlayer
var _aud_forest: AudioStreamPlayer
var _aud_town_ind: AudioStreamPlayer
var _shelter_blend: float = 0.0
var _forest_blend: float = 0.0
var _town_ind_blend: float = 0.0
var _audio_ready: bool = false

func setup(
	world_parent: Node3D,
	layout: WorldLayout,
	terrain_mat: Material,
	water_mat: Material,
	foliage_mats: Array,
	bark_mats: Array,
	wet_surface_entries: Array
) -> void:
	_rng.seed = 90517
	_layout = layout
	if terrain_mat is ShaderMaterial:
		_terrain_mat = terrain_mat as ShaderMaterial
	if water_mat is ShaderMaterial:
		_water_mat = water_mat as ShaderMaterial
	for fm in foliage_mats:
		if fm is ShaderMaterial:
			_foliage_wind_mats.append(fm as ShaderMaterial)
	for bm in bark_mats:
		if bm is ShaderMaterial:
			_bark_wind_mats.append(bm as ShaderMaterial)
	for entry in wet_surface_entries:
		if entry is Dictionary and entry.get("mat", null) is StandardMaterial3D:
			var sm := entry["mat"] as StandardMaterial3D
			_wet_mats.append({
				"mat": sm,
				"base_rough": sm.roughness,
				"wet_rough": float(entry.get("wet_rough", 0.28)),
				"base_col": sm.albedo_color,
				"darken": float(entry.get("darken", 0.72))
			})

	_build_cloud_dome(world_parent)
	_build_rain_field(world_parent)
	_setup_audio()
	_state_timer = _rng.randf_range(55.0, 80.0)
	_push_shader_uniforms(Vector3.ZERO)

func _build_cloud_dome(parent: Node3D) -> void:
	var sh_path := "res://shaders/clouds_e5.gdshader"
	if not ResourceLoader.exists(sh_path):
		return
	_cloud_mat = ShaderMaterial.new()
	_cloud_mat.shader = ResourceLoader.load(sh_path) as Shader

	var sphere := SphereMesh.new()
	sphere.radius = 250.0
	sphere.height = 250.0
	sphere.radial_segments = 24
	sphere.rings = 10
	sphere.is_hemisphere = true

	_cloud_dome = MeshInstance3D.new()
	_cloud_dome.name = "WeatherCloudDome"
	_cloud_dome.mesh = sphere
	_cloud_dome.material_override = _cloud_mat
	_cloud_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cloud_dome.position = Vector3(0.0, -14.0, 0.0)
	parent.add_child(_cloud_dome)

func _build_rain_field(parent: Node3D) -> void:
	var sh_path := "res://shaders/rain_e5.gdshader"
	if not ResourceLoader.exists(sh_path):
		return
	_rain_mat = ShaderMaterial.new()
	_rain_mat.shader = ResourceLoader.load(sh_path) as Shader

	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)

	_rain_mm = MultiMesh.new()
	_rain_mm.transform_format = MultiMesh.TRANSFORM_3D
	_rain_mm.use_colors = true
	_rain_mm.mesh = quad
	_rain_mm.instance_count = RAIN_PRESET_COUNTS[1]

	var local_rng := RandomNumberGenerator.new()
	local_rng.seed = 42055
	for i in range(RAIN_PRESET_COUNTS[2]):
		if i < _rain_mm.instance_count:
			_rain_mm.set_instance_transform(i, Transform3D.IDENTITY)
			_rain_mm.set_instance_color(i, Color(local_rng.randf(), local_rng.randf(), local_rng.randf(), local_rng.randf()))

	_rain_node = MultiMeshInstance3D.new()
	_rain_node.name = "WeatherRainField"
	_rain_node.multimesh = _rain_mm
	_rain_node.material_override = _rain_mat
	_rain_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain_node.custom_aabb = AABB(Vector3(-28.0, -12.0, -28.0), Vector3(56.0, 32.0, 56.0))
	_rain_node.visible = false
	parent.add_child(_rain_node)

func _make_loop_player(file_name: String, expected_frames: int, init_db: float = -60.0) -> AudioStreamPlayer:
	var path := "res://assets/audio/" + file_name
	if not ResourceLoader.exists(path):
		return null
	var stream := ResourceLoader.load(path)
	if stream is AudioStreamWAV and expected_frames > 0:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = expected_frames
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = init_db
	add_child(p)
	if expected_frames > 0:
		p.play()
	return p

func _setup_audio() -> void:
	_aud_wind_light = _make_loop_player("ambience_wind_light.wav", 66150, -34.0)
	_aud_wind_strong = _make_loop_player("ambience_wind_strong.wav", 66150, -60.0)
	_aud_rain = _make_loop_player("ambience_rain.wav", 66150, -60.0)
	_aud_rain_roof = _make_loop_player("ambience_rain_roof.wav", 66150, -60.0)
	_aud_thunder = _make_loop_player("thunder_distant.wav", 0, -12.0)
	_aud_forest = _make_loop_player("ambience_forest.wav", 88200, -40.0)
	_aud_town_ind = _make_loop_player("ambience_town_ind.wav", 66150, -60.0)
	_audio_ready = (_aud_wind_light != null or _aud_rain != null)

func apply_quality_preset(idx: int) -> void:
	_quality_idx = clampi(idx, 0, 2)
	if _rain_mm != null and _rain_mat != null:
		var target_cnt: int = RAIN_PRESET_COUNTS[_quality_idx]
		if _rain_mm.instance_count != target_cnt:
			_rain_mm.instance_count = target_cnt
			var local_rng := RandomNumberGenerator.new()
			local_rng.seed = 42055
			for i in range(target_cnt):
				_rain_mm.set_instance_transform(i, Transform3D.IDENTITY)
				_rain_mm.set_instance_color(i, Color(local_rng.randf(), local_rng.randf(), local_rng.randf(), local_rng.randf()))
		_rain_mat.set_shader_parameter("box_width", RAIN_PRESET_WIDTHS[_quality_idx])
		_rain_mat.set_shader_parameter("box_height", RAIN_PRESET_HEIGHTS[_quality_idx])
	var w_dist: float = WIND_PRESET_DISTS[_quality_idx]
	for fm in _foliage_wind_mats:
		fm.set_shader_parameter("wind_max_dist", w_dist)
	for bm in _bark_wind_mats:
		bm.set_shader_parameter("wind_max_dist", w_dist)

func set_weather(new_state: WeatherState, transition_sec: float = 14.0, keep_auto: bool = true) -> void:
	target_state = new_state
	auto_cycle = keep_auto
	_blend_start = {
		"cloud_cover": cloud_cover,
		"fog_amount": fog_amount,
		"rain_intensity": rain_intensity,
		"wind_strength": wind_strength,
		"sun_dim": sun_dim,
		"ambient_mul": ambient_mul,
		"sky_desat": sky_desat
	}
	_blend_elapsed = 0.0
	_blend_dur = maxf(transition_sec, 0.25)
	_blending = true
	var prof: Dictionary = STATE_PROFILES[int(new_state)]
	_state_timer = _rng.randf_range(float(prof["min_dur"]), float(prof["max_dur"]))

func cycle_weather(transition_sec: float = 4.5) -> WeatherState:
	var nxt: int = (int(target_state) + 1) % 4
	set_weather(nxt as WeatherState, transition_sec, false)
	return nxt as WeatherState

func toggle_auto_cycle() -> bool:
	auto_cycle = not auto_cycle
	if auto_cycle:
		var prof: Dictionary = STATE_PROFILES[int(target_state)]
		_state_timer = _rng.randf_range(float(prof["min_dur"]), float(prof["max_dur"]))
	return auto_cycle

func get_state_name() -> String:
	return STATE_NAMES[int(current_state)]

func get_target_name() -> String:
	return STATE_NAMES[int(target_state)]

func get_short_label() -> String:
	return STATE_SHORT[int(target_state)]

func is_transitioning() -> bool:
	return _blending

func step(delta: float, focus_pos: Vector3, zone: String, in_vehicle: bool, day_f: float, twilight_w: float) -> void:
	var dt: float = minf(delta, 0.1)
	_time_acc += dt

	# Automatic grounded weather sequence (Clear -> Cloudy -> Rain/Fog -> Clear)
	if auto_cycle and not _blending:
		_state_timer -= dt
		if _state_timer <= 0.0:
			var nxt: WeatherState = WeatherState.CLEAR
			var roll: float = _rng.randf()
			match target_state:
				WeatherState.CLEAR:
					nxt = WeatherState.CLOUDY if roll < 0.72 else WeatherState.FOG
				WeatherState.CLOUDY:
					nxt = WeatherState.RAIN if roll < 0.58 else (WeatherState.FOG if roll < 0.78 else WeatherState.CLEAR)
				WeatherState.RAIN:
					nxt = WeatherState.CLOUDY if roll < 0.65 else WeatherState.FOG
				WeatherState.FOG:
					nxt = WeatherState.CLEAR if roll < 0.68 else WeatherState.CLOUDY
			set_weather(nxt, 14.0, true)

	# Smoothstate parameter transition (smoothstep curve — zero popping)
	if _blending:
		_blend_elapsed += dt
		var u: float = clampf(_blend_elapsed / _blend_dur, 0.0, 1.0)
		var s: float = u * u * (3.0 - 2.0 * u)
		var dst: Dictionary = STATE_PROFILES[int(target_state)]
		cloud_cover = lerpf(float(_blend_start["cloud_cover"]), float(dst["cloud_cover"]), s)
		fog_amount = lerpf(float(_blend_start["fog_amount"]), float(dst["fog_amount"]), s)
		rain_intensity = lerpf(float(_blend_start["rain_intensity"]), float(dst["rain_intensity"]), s)
		wind_strength = lerpf(float(_blend_start["wind_strength"]), float(dst["wind_strength"]), s)
		sun_dim = lerpf(float(_blend_start["sun_dim"]), float(dst["sun_dim"]), s)
		ambient_mul = lerpf(float(_blend_start["ambient_mul"]), float(dst["ambient_mul"]), s)
		sky_desat = lerpf(float(_blend_start["sky_desat"]), float(dst["sky_desat"]), s)
		if u >= 1.0:
			_blending = false
			current_state = target_state
	elif rain_intensity > 0.5:
		current_state = WeatherState.RAIN
	elif fog_amount > 0.7:
		current_state = WeatherState.FOG
	elif cloud_cover > 0.55:
		current_state = WeatherState.CLOUDY
	else:
		current_state = WeatherState.CLEAR

	# Wetness rises relatively fast in rain (~18s), dries gradually after rain (~45s)
	if rain_intensity > 0.04:
		wetness = minf(1.0, wetness + (rain_intensity / 18.0) * dt)
	else:
		var dry_rate: float = (1.0 / 42.0) * (0.75 + day_f * 0.55)
		wetness = maxf(0.0, wetness - dry_rate * dt)

	# Slow natural wind direction drift + subtle gusts
	var w_ang: float = 0.55 + sin(_time_acc * 0.045) * 0.42
	wind_dir = Vector2(cos(w_ang), sin(w_ang)).normalized()

	# Distant thunder & soft sheet-lightning flash during rain
	if thunder_flash > 0.0:
		thunder_flash = maxf(0.0, thunder_flash - dt * 1.45)
	if _thunder_delay_timer > 0.0:
		_thunder_delay_timer -= dt
		if _thunder_delay_timer <= 0.0 and _aud_thunder != null:
			_aud_thunder.volume_db = _thunder_pending_db + (-4.0 if is_sheltered else 0.0)
			_aud_thunder.pitch_scale = _rng.randf_range(0.84, 1.08)
			_aud_thunder.play()
			_thunder_delay_timer = -1.0
	if rain_intensity > 0.62:
		_thunder_cooldown -= dt
		if _thunder_cooldown <= 0.0:
			_thunder_cooldown = _rng.randf_range(14.0, 28.0)
			var dist_delay: float = _rng.randf_range(1.6, 4.2)
			_thunder_delay_timer = dist_delay
			_thunder_pending_db = lerpf(-6.5, -16.5, (dist_delay - 1.6) / 2.6)
			thunder_flash = _rng.randf_range(0.20, 0.38)

	# Shelter detection (inside car or any roofed enterable building / E1 shelter)
	is_sheltered = in_vehicle or _is_under_roof(focus_pos)
	var target_sh: float = 1.0 if is_sheltered else 0.0
	_shelter_blend = lerpf(_shelter_blend, target_sh, minf(1.0, dt * 4.5))

	# Keep sky dome & rain box centered around player/camera XZ
	if _cloud_dome != null:
		_cloud_dome.position = Vector3(focus_pos.x, -14.0, focus_pos.z)
	if _rain_node != null:
		_rain_node.visible = rain_intensity >= 0.015
		if _rain_node.visible:
			_rain_node.position = focus_pos

	# Throttled shader uniform updates (~12 Hz prevents unnecessary GLES3 uniform churn)
	_uniform_timer += dt
	if _uniform_timer >= 0.08:
		_uniform_timer = 0.0
		_push_shader_uniforms(focus_pos)
		_update_cloud_colors(day_f, twilight_w)

	_audio_timer += dt
	if _audio_timer >= 0.1:
		_audio_timer = 0.0
		_update_audio(zone, 0.1)

func _is_under_roof(pos: Vector3) -> bool:
	# E1 roadside shelter centered at (0, 0)
	if absf(pos.x) < WorldLayout.BUILDING_HALF_W and absf(pos.z) < WorldLayout.BUILDING_HALF_D:
		return true
	if _layout != null:
		for bm in _layout.buildings_meta:
			if not bool(bm.get("enterable", false)):
				continue
			var cx: float = float(bm["cx"])
			var cz: float = float(bm["cz"])
			var hw: float = float(bm["w"]) * 0.5
			var hd: float = float(bm["d"]) * 0.5
			if absf(pos.x - cx) < hw and absf(pos.z - cz) < hd:
				return true
	return false

func _push_shader_uniforms(focus_pos: Vector3) -> void:
	var gust_mod: float = wind_strength * (0.86 + sin(_time_acc * 0.65) * 0.14)
	if _cloud_mat != null:
		_cloud_mat.set_shader_parameter("cloud_cover", cloud_cover)
		_cloud_mat.set_shader_parameter("wind_speed", gust_mod)
		_cloud_mat.set_shader_parameter("wind_dir", wind_dir)
	if _rain_mat != null:
		_rain_mat.set_shader_parameter("rain_intensity", rain_intensity)
		_rain_mat.set_shader_parameter("wind_strength", gust_mod)
		_rain_mat.set_shader_parameter("wind_dir", wind_dir)
		_rain_mat.set_shader_parameter("focus_pos", focus_pos)
		_rain_mat.set_shader_parameter("shelter_fade", lerpf(1.0, 0.12, _shelter_blend))
	if _terrain_mat != null:
		_terrain_mat.set_shader_parameter("wetness", wetness)
		_terrain_mat.set_shader_parameter("rain_intensity", rain_intensity)
		_terrain_mat.set_shader_parameter("cloud_cover", cloud_cover)
		_terrain_mat.set_shader_parameter("wind_strength", gust_mod)
	if _water_mat != null:
		_water_mat.set_shader_parameter("rain_intensity", rain_intensity)
		_water_mat.set_shader_parameter("wind_strength", gust_mod)
	for fm in _foliage_wind_mats:
		fm.set_shader_parameter("wind_strength", gust_mod)
		fm.set_shader_parameter("wind_dir", wind_dir)
		fm.set_shader_parameter("wetness", wetness)
	for bm in _bark_wind_mats:
		bm.set_shader_parameter("wind_strength", gust_mod)
		bm.set_shader_parameter("wind_dir", wind_dir)
		bm.set_shader_parameter("wetness", wetness)
	# Wet darkening & subtle sheen on town/industrial asphalt, concrete, and roofs
	var wet_spec_on: bool = wetness > 0.04
	for wm in _wet_mats:
		var mat := wm["mat"] as StandardMaterial3D
		if mat == null:
			continue
		var bc: Color = wm["base_col"]
		var d: float = lerpf(1.0, float(wm["darken"]), wetness)
		mat.albedo_color = Color(bc.r * d, bc.g * d, bc.b * d, bc.a)
		if mat.orm_texture == null:
			mat.roughness = lerpf(float(wm["base_rough"]), float(wm["wet_rough"]), wetness)
		mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX if (wet_spec_on or mat.orm_texture != null or mat.metallic > 0.1) else BaseMaterial3D.SPECULAR_DISABLED

func _update_cloud_colors(day_f: float, twilight_w: float) -> void:
	if _cloud_mat == null:
		return
	var lit_day := Color(0.92, 0.91, 0.88).lerp(Color(0.56, 0.59, 0.63), clampf(cloud_cover * 0.65, 0.0, 1.0))
	var lit_twi := Color(0.84, 0.58, 0.42).lerp(Color(0.46, 0.39, 0.42), cloud_cover * 0.55)
	var lit_night := Color(0.14, 0.17, 0.23)
	var lit: Color = lit_night.lerp(lit_day, day_f).lerp(lit_twi, twilight_w * (1.0 - cloud_cover * 0.45) * 0.65)
	lit = lit.lerp(Color(0.88, 0.92, 1.0), thunder_flash * 0.55)
	var shd_day := Color(0.40, 0.45, 0.52).lerp(Color(0.24, 0.27, 0.31), cloud_cover * 0.55)
	var shd: Color = Color(0.05, 0.07, 0.11).lerp(shd_day, day_f)
	_cloud_mat.set_shader_parameter("cloud_lit_color", lit)
	_cloud_mat.set_shader_parameter("cloud_shadow_color", shd)

func _lin_to_db_safe(gain: float) -> float:
	if gain <= 0.001:
		return -60.0
	return clampf(linear_to_db(gain), -60.0, 2.0)

func _update_audio(zone: String, dt: float) -> void:
	if not _audio_ready:
		return
	var target_forest: float = 1.0 if zone == "dense_forest" else (0.55 if zone == "open_clearing" or zone == "river" else 0.18)
	var target_ti: float = 1.0 if (zone == "town" or zone == "industrial") else (0.35 if zone == "farm" else 0.05)
	_forest_blend = lerpf(_forest_blend, target_forest, minf(1.0, dt * 1.4))
	_town_ind_blend = lerpf(_town_ind_blend, target_ti, minf(1.0, dt * 1.4))

	var indoor_damp: float = lerpf(1.0, 0.42, _shelter_blend)
	if _aud_wind_light != null:
		var g_wl: float = clampf(0.14 + (1.0 - wind_strength) * 0.12, 0.0, 0.30) * indoor_damp
		_aud_wind_light.volume_db = _lin_to_db_safe(g_wl)
	if _aud_wind_strong != null:
		var g_ws: float = clampf((wind_strength - 0.34) * 0.62, 0.0, 0.46) * indoor_damp
		_aud_wind_strong.volume_db = _lin_to_db_safe(g_ws)
	if _aud_rain != null:
		var g_ro: float = rain_intensity * 0.56 * (1.0 - _shelter_blend * 0.80)
		_aud_rain.volume_db = _lin_to_db_safe(g_ro)
	if _aud_rain_roof != null:
		var g_rr: float = rain_intensity * 0.52 * _shelter_blend
		_aud_rain_roof.volume_db = _lin_to_db_safe(g_rr)
	if _aud_forest != null:
		var g_fo: float = _forest_blend * 0.24 * (1.0 - rain_intensity * 0.65) * indoor_damp
		_aud_forest.volume_db = _lin_to_db_safe(g_fo)
	if _aud_town_ind != null:
		var g_ti: float = _town_ind_blend * 0.22 * indoor_damp
		_aud_town_ind.volume_db = _lin_to_db_safe(g_ti)

func get_fog_density_for_preset(quality_idx: int) -> float:
	var base: float = 0.0018 if quality_idx == 0 else (0.0012 if quality_idx == 1 else 0.00095)
	var extra_max: float = 0.019 if quality_idx == 0 else (0.022 if quality_idx == 1 else 0.024)
	return base + fog_amount * extra_max

func get_stats() -> Dictionary:
	return {
		"state": get_state_name(),
		"target": get_target_name(),
		"auto_cycle": auto_cycle,
		"transitioning": _blending,
		"rain_intensity": rain_intensity,
		"wetness": wetness,
		"cloud_cover": cloud_cover,
		"fog_amount": fog_amount,
		"wind_strength": wind_strength,
		"sheltered": is_sheltered,
		"rain_particles": _rain_mm.instance_count if (_rain_mm != null and rain_intensity >= 0.015) else 0
	}
