class_name CityAssetFactory
extends RefCounted

## AFTERLANE Phase 2 — Shared Modern City Material Palette & Lightweight Mesh Builders
## Engineered for gl_compatibility (OpenGL ES 3.0) on Redmi Note 7 Pro / Adreno 612:
## - Shared StandardMaterial3D palette (minimizes state changes & draw overhead)
## - Crisp procedural window curtain-wall & asphalt textures generated once
## - Zero heavy transparency stacks; clean opaque architecture with night emission hooks
## - Real StaticBody3D / CollisionShape3D generated alongside visual geometry

var mat_asphalt: StandardMaterial3D
var mat_lane_white: StandardMaterial3D
var mat_lane_yellow: StandardMaterial3D
var mat_sidewalk: StandardMaterial3D
var mat_concrete: StandardMaterial3D
var mat_grass: Material
var mat_water: Material
var _terrain_shader_mat: ShaderMaterial
var _water_shader_mat: ShaderMaterial
var mat_glass_tower_a: StandardMaterial3D
var mat_glass_tower_b: StandardMaterial3D
var mat_glass_tower_c: StandardMaterial3D
var mat_commercial: StandardMaterial3D
var mat_stucco_light: StandardMaterial3D
var mat_stucco_warm: StandardMaterial3D
var mat_wood_accent: StandardMaterial3D
var mat_roof_dark: StandardMaterial3D
var mat_metal_dark: StandardMaterial3D
var mat_lamp_glow: StandardMaterial3D
var mat_sign_green: StandardMaterial3D
var mat_sign_blue: StandardMaterial3D
var mat_sign_red: StandardMaterial3D
var mat_bark: StandardMaterial3D
var mat_foliage_a: StandardMaterial3D
var mat_foliage_b: StandardMaterial3D
var mat_foliage_hedge: StandardMaterial3D
var mat_flower: StandardMaterial3D

var night_mats: Array[StandardMaterial3D] = []
var wet_mats: Array[Dictionary] = []

var tree_factory: NaturalTreeFactory
var veg_factory: NaturalVegetationFactory

var tree_mesh_broad: ArrayMesh
var tree_mesh_tall: ArrayMesh
var shrub_mesh: ArrayMesh

func _init() -> void:
	_build_materials()
	_build_shared_foliage_meshes()

func _make_window_tex(base_col: Color, glass_col: Color, glow_col: Color, cols: int, rows: int, seed_val: int) -> Dictionary:
	var w: int = 128
	var h: int = 128
	var alb := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var emi := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var cell_w: int = maxi(1, w / cols)
	var cell_h: int = maxi(1, h / rows)
	alb.fill(base_col)
	emi.fill(Color(0, 0, 0, 1))
	for r in range(rows):
		for c in range(cols):
			var lit: bool = rng.randf() < 0.36
			var tint: float = rng.randf_range(0.86, 1.14)
			var gc := Color(clampf(glass_col.r * tint, 0.0, 1.0), clampf(glass_col.g * tint, 0.0, 1.0), clampf(glass_col.b * tint, 0.0, 1.0), 1.0)
			var x0: int = c * cell_w + 2
			var x1: int = mini(w - 1, (c + 1) * cell_w - 2)
			var y0: int = r * cell_h + 2
			var y1: int = mini(h - 1, (r + 1) * cell_h - 3)
			for yy in range(y0, y1):
				for xx in range(x0, x1):
					alb.set_pixel(xx, yy, gc)
					if lit:
						emi.set_pixel(xx, yy, glow_col)
	return {
		"albedo": ImageTexture.create_from_image(alb),
		"emission": ImageTexture.create_from_image(emi)
	}

func _make_asphalt_tex() -> ImageTexture:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 44219
	for y in range(sz):
		var wy: float = sin(float(y) / float(sz) * TAU) * 0.008
		for x in range(sz):
			var n: float = rng.randf_range(-0.028, 0.028)
			var coarse: float = sin(float(x) * 0.24) * cos(float(y) * 0.19) * 0.010
			var b: float = clampf(0.168 + n + coarse + wy, 0.11, 0.24)
			img.set_pixel(x, y, Color(b, b * 1.02, b * 1.07))
	return ImageTexture.create_from_image(img)

func _build_materials() -> void:
	mat_asphalt = StandardMaterial3D.new()
	mat_asphalt.albedo_texture = _make_asphalt_tex()
	mat_asphalt.albedo_color = Color(0.96, 0.97, 1.0)
	mat_asphalt.uv1_scale = Vector3(0.16, 0.16, 0.16)
	mat_asphalt.uv1_triplanar = true
	mat_asphalt.roughness = 0.80
	mat_asphalt.metallic = 0.04
	wet_mats.append({"mat": mat_asphalt, "base_rough": 0.80, "wet_rough": 0.22, "base_col": mat_asphalt.albedo_color, "darken": 0.72})

	mat_lane_white = _simple_mat(Color(0.96, 0.97, 0.98), 0.72, 0.0)
	mat_lane_yellow = _simple_mat(Color(0.98, 0.76, 0.16), 0.72, 0.0)
	mat_sidewalk = _simple_mat(Color(0.77, 0.78, 0.76), 0.86, 0.0)
	mat_concrete = _simple_mat(Color(0.68, 0.70, 0.69), 0.86, 0.04)

	_terrain_shader_mat = _build_terrain_shader_mat()
	mat_grass = _terrain_shader_mat

	_water_shader_mat = _build_water_shader_mat()
	mat_water = _water_shader_mat

	mat_glass_tower_a = _make_tower_mat(Color(0.18, 0.24, 0.30), Color(0.32, 0.56, 0.74), Color(0.95, 0.86, 0.62), 6, 10, 101)
	mat_glass_tower_b = _make_tower_mat(Color(0.22, 0.26, 0.29), Color(0.26, 0.48, 0.58), Color(0.78, 0.92, 1.0), 8, 12, 202)
	mat_glass_tower_c = _make_tower_mat(Color(0.30, 0.33, 0.36), Color(0.38, 0.54, 0.68), Color(1.0, 0.88, 0.68), 5, 8, 303)
	mat_commercial = _make_tower_mat(Color(0.82, 0.80, 0.76), Color(0.26, 0.42, 0.52), Color(1.0, 0.85, 0.54), 4, 4, 404)

	mat_stucco_light = _simple_mat(Color(0.91, 0.90, 0.86), 0.82, 0.0)
	mat_stucco_warm = _simple_mat(Color(0.85, 0.79, 0.71), 0.84, 0.0)
	mat_wood_accent = _simple_mat(Color(0.56, 0.37, 0.22), 0.76, 0.0)
	mat_roof_dark = _simple_mat(Color(0.21, 0.24, 0.27), 0.72, 0.14)
	mat_metal_dark = _simple_mat(Color(0.18, 0.20, 0.23), 0.42, 0.72)

	mat_lamp_glow = StandardMaterial3D.new()
	mat_lamp_glow.albedo_color = Color(1.0, 0.95, 0.82)
	mat_lamp_glow.emission_enabled = true
	mat_lamp_glow.emission = Color(1.0, 0.88, 0.64)
	mat_lamp_glow.emission_energy_multiplier = 0.6
	night_mats.append(mat_lamp_glow)

	mat_sign_green = _simple_mat(Color(0.08, 0.48, 0.26), 0.55, 0.1)
	mat_sign_blue = _simple_mat(Color(0.10, 0.36, 0.74), 0.55, 0.1)
	mat_sign_red = _simple_mat(Color(0.76, 0.14, 0.14), 0.55, 0.1)

	mat_bark = _simple_mat(Color(0.32, 0.24, 0.17), 0.94, 0.0)
	mat_foliage_a = _simple_mat(Color(0.17, 0.47, 0.16), 0.82, 0.0)
	mat_foliage_b = _simple_mat(Color(0.24, 0.56, 0.19), 0.82, 0.0)
	mat_foliage_hedge = _simple_mat(Color(0.14, 0.41, 0.14), 0.85, 0.0)
	mat_flower = _simple_mat(Color(0.95, 0.45, 0.54), 0.80, 0.0)

func _make_tower_mat(frame_c: Color, glass_c: Color, glow_c: Color, cols: int, rows: int, seed_val: int) -> StandardMaterial3D:
	var tx: Dictionary = _make_window_tex(frame_c, glass_c, glow_c, cols, rows, seed_val)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tx["albedo"] as ImageTexture
	m.emission_enabled = true
	m.emission_texture = tx["emission"] as ImageTexture
	m.emission_energy_multiplier = 0.12
	m.uv1_scale = Vector3(0.08, 0.08, 0.08)
	m.uv1_triplanar = true
	m.roughness = 0.28
	m.metallic = 0.36
	night_mats.append(m)
	return m

func _simple_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func apply_day_factor(day_f: float) -> void:
	var night_f: float = clampf(1.0 - day_f, 0.0, 1.0)
	for m in night_mats:
		if m == mat_lamp_glow:
			m.emission_energy_multiplier = lerpf(0.25, 3.8, night_f)
		else:
			m.emission_energy_multiplier = lerpf(0.08, 1.45, night_f)
	if _water_shader_mat != null:
		var sky_tint := Color(0.08, 0.14, 0.24).lerp(Color(0.56, 0.78, 0.92), clampf(day_f, 0.0, 1.0))
		_water_shader_mat.set_shader_parameter("sky_col", sky_tint)
		_water_shader_mat.set_shader_parameter("day_amount", clampf(day_f, 0.0, 1.0))
	if tree_factory != null:
		tree_factory.apply_day_factor(day_f)
	if veg_factory != null:
		veg_factory.apply_day_factor(day_f)

func apply_wind(wind_strength: float, wind_dir: Vector2) -> void:
	if tree_factory != null:
		tree_factory.apply_wind(wind_strength, wind_dir)
	if veg_factory != null:
		veg_factory.apply_wind(wind_strength, wind_dir)
	if _water_shader_mat != null:
		_water_shader_mat.set_shader_parameter("wave_speed", lerpf(0.55, 1.85, clampf(wind_strength, 0.0, 1.0)))

func _make_terrain_detail_tex() -> ImageTexture:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 24809
	for y in range(sz):
		var vy: float = float(y) / float(sz) * TAU
		for x in range(sz):
			var vx: float = float(x) / float(sz) * TAU
			var macro: float = 0.5 + 0.5 * sin(vx * 2.0 + cos(vy * 3.0) * 0.7) * cos(vy * 2.0 - sin(vx * 2.0) * 0.5)
			var tuft: float = 0.5 + 0.5 * sin(vx * 7.0 + vy * 5.0) * cos(vx * 6.0 - vy * 8.0)
			var speck: float = rng.randf_range(-0.08, 0.08)
			var luma: float = clampf(0.84 + (macro - 0.5) * 0.22 + (tuft - 0.5) * 0.14 + speck, 0.62, 1.15)
			var warm: float = clampf((macro - 0.5) * 0.08 + rng.randf_range(-0.02, 0.02), -0.05, 0.05)
			img.set_pixel(x, y, Color(clampf(luma + warm, 0.0, 1.0), clampf(luma, 0.0, 1.0), clampf(luma - warm * 0.8, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _build_terrain_shader_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;

uniform sampler2D detail_tex : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 v_world_pos;
varying vec3 v_world_n;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv_a = v_world_pos.xz * 0.085;
	vec2 uv_b = vec2(v_world_pos.x * 0.019 - v_world_pos.z * 0.011, v_world_pos.x * 0.011 + v_world_pos.z * 0.019);
	vec3 det_a = texture(detail_tex, uv_a).rgb;
	vec3 det_b = texture(detail_tex, uv_b).rgb;
	float grain = mix(det_a.g, det_b.g, 0.45);

	float slope = clamp(1.0 - v_world_n.y, 0.0, 1.0);
	float elev = v_world_pos.y;
	float macro_var = 0.5 + 0.5 * sin(v_world_pos.x * 0.017 + cos(v_world_pos.z * 0.013) * 1.6) * cos(v_world_pos.z * 0.015);

	// Natural biome palette driven smoothly by world coordinates & vertex cues
	vec3 grass_lush = vec3(0.19, 0.43, 0.14);
	vec3 grass_warm = vec3(0.30, 0.47, 0.17);
	vec3 forest_moss = vec3(0.14, 0.29, 0.12);
	vec3 shore_sand = vec3(0.49, 0.44, 0.32);
	vec3 shore_wet = vec3(0.28, 0.27, 0.21);
	vec3 rock_base = vec3(0.36, 0.37, 0.35);
	vec3 rock_dark = vec3(0.24, 0.26, 0.25);

	vec3 col = mix(grass_lush, grass_warm, clamp(macro_var * 0.65 + (COLOR.g - 0.5) * 0.5, 0.0, 1.0));
	// Forest floor moss tint where vertex cue R indicates canopy/grove floor
	col = mix(col, forest_moss, clamp(COLOR.r * 0.85, 0.0, 0.85));

	// Stratified rock on steeper slopes & high alpine ridges (eliminates stretched green cliffs)
	float rock_slope = smoothstep(0.14, 0.36, slope);
	float rock_elev = smoothstep(18.0, 34.0, elev) * 0.62;
	float rock_mask = clamp(max(rock_slope, rock_elev), 0.0, 1.0);
	float strata = 0.5 + 0.5 * sin(elev * 1.55 + sin(v_world_pos.x * 0.09 + v_world_pos.z * 0.08) * 1.8);
	vec3 rock_col = mix(rock_dark, rock_base, strata * 0.72 + (det_a.r - 0.5) * 0.4);
	col = mix(col, rock_col, rock_mask);

	// Shoreline pebble / damp soil banks along lakes & Riverside channel
	float shore_mask = max(1.0 - smoothstep(-0.65, 0.45, elev), COLOR.b);
	vec3 bank_col = mix(shore_sand, shore_wet, 1.0 - smoothstep(-0.75, -0.15, elev));
	col = mix(col, bank_col, clamp(shore_mask * (1.0 - rock_mask * 0.55), 0.0, 0.92));

	ALBEDO = col * mix(0.76, 1.24, grain);
	ROUGHNESS = mix(0.93, 0.82, rock_mask * 0.5 + (1.0 - smoothstep(-0.65, 0.0, elev)) * 0.5);
	SPECULAR = mix(0.10, 0.24, rock_mask);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("detail_tex", _make_terrain_detail_tex())
	return sm

func _build_water_shader_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;

uniform vec3 shallow_col : source_color = vec3(0.12, 0.48, 0.46);
uniform vec3 deep_col : source_color = vec3(0.05, 0.23, 0.34);
uniform vec3 sky_col : source_color = vec3(0.56, 0.78, 0.92);
uniform float wave_speed : hint_range(0.2, 2.5) = 0.85;
uniform float day_amount : hint_range(0.0, 1.0) = 1.0;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = sin(v_world_pos.x * 0.45 + TIME * wave_speed) * cos(v_world_pos.z * 0.38 - TIME * wave_speed * 0.82) * 0.035;
	VERTEX.y += w;
}

void fragment() {
	float t = TIME * wave_speed;
	float p1 = sin(v_world_pos.x * 0.65 + v_world_pos.z * 0.42 + t * 1.4);
	float p2 = cos(v_world_pos.x * 0.48 - v_world_pos.z * 0.72 - t * 1.1);
	float p3 = sin((v_world_pos.x + v_world_pos.z) * 1.35 + t * 2.1);
	float rip = (p1 + p2) * 0.35 + p3 * 0.18;

	// Vertex COLOR.r encodes shoreline proximity (0 = center deep, 1 = shore edge)
	float shore = clamp(COLOR.r, 0.0, 1.0);
	float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);

	vec3 water_c = mix(deep_col, shallow_col, shore * 0.85);
	water_c = mix(water_c, sky_col, clamp(fresnel * 0.62 + max(rip, 0.0) * 0.10, 0.0, 0.68));
	// Gentle shoreline foam shimmer
	float foam = smoothstep(0.76, 0.96, shore + sin(v_world_pos.x * 0.9 + v_world_pos.z * 0.9 + t * 1.6) * 0.08);
	vec3 foam_c = mix(vec3(0.45, 0.54, 0.58), vec3(0.86, 0.93, 0.95), day_amount);
	ALBEDO = mix(water_c, foam_c, foam * 0.55);
	ALPHA = mix(0.74, 0.92, clamp(fresnel * 0.7 + (1.0 - shore) * 0.3, 0.0, 1.0));
	ROUGHNESS = mix(0.11, 0.04, clamp(rip * 0.5 + 0.5, 0.0, 1.0));
	SPECULAR = 0.65;
	NORMAL = normalize(NORMAL + vec3(p1 * 0.045, 0.0, p2 * 0.045));
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	return sm

func _build_shared_foliage_meshes() -> void:
	tree_factory = NaturalTreeFactory.new()
	veg_factory = NaturalVegetationFactory.new(tree_factory.mat_bark_dark)
	# Keep legacy field references populated with high-detail Phase 9 botanical meshes
	tree_mesh_broad = tree_factory.get_mesh(NaturalTreeFactory.Species.OAK, 0)
	tree_mesh_tall = tree_factory.get_mesh(NaturalTreeFactory.Species.PINE, 0)
	shrub_mesh = veg_factory.bush_mesh

func add_static_box(parent: Node3D, box_name: String, center: Vector3, sz: Vector3, mat: Material, with_collider: bool = true, rot_y: float = 0.0) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.name = box_name
	mi.mesh = bm
	mi.material_override = mat
	mi.position = center
	mi.rotation.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sz.y >= 4.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

	if with_collider:
		var sb := StaticBody3D.new()
		sb.position = center
		sb.rotation.y = rot_y
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = sz
		cs.shape = shape
		sb.add_child(cs)
		parent.add_child(sb)
	return mi

func add_skyscraper(parent: Node3D, bname: String, cx: float, cz: float, w: float, d: float, h: float, style_idx: int, colliders_aabb: Array[Dictionary]) -> void:
	var root := Node3D.new()
	root.name = bname
	var base_y: float = 0.0
	root.position = Vector3(cx, base_y, cz)
	parent.add_child(root)

	var facade_mat: StandardMaterial3D = mat_glass_tower_a if (style_idx % 3 == 0) else (mat_glass_tower_b if (style_idx % 3 == 1) else mat_glass_tower_c)

	# Podium lobby base
	var pod_h: float = minf(6.5, h * 0.20)
	add_static_box(root, "Podium", Vector3(0.0, pod_h * 0.5, 0.0), Vector3(w + 2.0, pod_h, d + 2.0), mat_concrete, true)
	# Main glass shaft
	add_static_box(root, "MainShaft", Vector3(0.0, pod_h + (h - pod_h) * 0.5, 0.0), Vector3(w, h - pod_h, d), facade_mat, false)
	# Setback upper crown tier
	var crown_h: float = maxf(6.0, h * 0.22)
	add_static_box(root, "Crown", Vector3(0.0, h + crown_h * 0.5, 0.0), Vector3(w * 0.72, crown_h, d * 0.72), facade_mat, false)
	# Rooftop mechanical cap & architectural accent rim
	add_static_box(root, "RoofCap", Vector3(0.0, h + crown_h + 0.9, 0.0), Vector3(w * 0.76, 1.8, d * 0.76), mat_roof_dark, false)
	add_static_box(root, "RoofFin", Vector3(0.0, h + crown_h + 3.4, 0.0), Vector3(w * 0.42, 3.2, 1.1), mat_metal_dark, false)

	# Register ground footprint AABB for CityWorldLayout
	colliders_aabb.append({"cx": cx, "cz": cz, "hx": (w + 2.2) * 0.5, "hz": (d + 2.2) * 0.5})

func add_commercial_building(parent: Node3D, bname: String, cx: float, cz: float, w: float, d: float, h: float, colliders_aabb: Array[Dictionary]) -> void:
	var root := Node3D.new()
	root.name = bname
	root.position = Vector3(cx, 0.0, cz)
	parent.add_child(root)

	add_static_box(root, "Body", Vector3(0.0, h * 0.5, 0.0), Vector3(w, h, d), mat_commercial, true)
	add_static_box(root, "Canopy", Vector3(0.0, 3.6, d * 0.5 + 1.1), Vector3(w + 0.6, 0.45, 2.2), mat_metal_dark, false)
	add_static_box(root, "Parapet", Vector3(0.0, h + 0.45, 0.0), Vector3(w + 0.5, 0.9, d + 0.5), mat_roof_dark, false)
	colliders_aabb.append({"cx": cx, "cz": cz, "hx": w * 0.5, "hz": d * 0.5})

func add_modern_house(parent: Node3D, hname: String, cx: float, cz: float, ground_y: float, rot_y: float, warm_variant: bool, colliders_aabb: Array[Dictionary]) -> void:
	var root := Node3D.new()
	root.name = hname
	root.position = Vector3(cx, ground_y, cz)
	root.rotation.y = rot_y
	parent.add_child(root)

	var wall_m: StandardMaterial3D = mat_stucco_warm if warm_variant else mat_stucco_light
	# Foundation skirt prevents floating on rolling hills
	add_static_box(root, "Plinth", Vector3(0.0, -0.45, 0.0), Vector3(11.6, 1.3, 9.6), mat_concrete, false)
	# Ground floor volume + recessed modern timber porch
	add_static_box(root, "GroundFloor", Vector3(0.0, 1.8, 0.0), Vector3(10.8, 3.2, 8.6), wall_m, true)
	add_static_box(root, "WoodAccent", Vector3(-2.8, 1.8, 4.38), Vector3(3.4, 3.1, 0.28), mat_wood_accent, false)
	# Cantilevered upper floor volume
	add_static_box(root, "UpperFloor", Vector3(1.1, 4.8, 0.6), Vector3(8.8, 2.9, 7.6), wall_m, false)
	# Flat overhanging modern roof slab
	add_static_box(root, "Roof", Vector3(1.1, 6.45, 0.6), Vector3(9.8, 0.42, 8.8), mat_roof_dark, false)
	# Front glass picture window band
	add_static_box(root, "UpperGlass", Vector3(1.1, 4.8, 4.46), Vector3(6.2, 1.5, 0.14), mat_glass_tower_a, false)
	# Driveway pad
	var drv := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(4.0, 0.08, 6.0)
	drv.mesh = dm
	drv.material_override = mat_sidewalk
	drv.position = Vector3(-3.0, 0.04, 7.2)
	drv.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(drv)

	colliders_aabb.append({"cx": cx, "cz": cz, "hx": 5.8, "hz": 5.0})

func add_streetlight(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.08
	pm.bottom_radius = 0.12
	pm.height = 6.2
	pm.radial_segments = 5
	pole.mesh = pm
	pole.material_override = mat_metal_dark
	pole.position = pos + Vector3(0.0, 3.1, 0.0)
	pole.rotation.y = yaw
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pole.visibility_range_end = 135.0
	parent.add_child(pole)

	var arm := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(0.14, 0.12, 1.45)
	arm.mesh = am
	arm.material_override = mat_metal_dark
	arm.position = pos + Basis(Vector3.UP, yaw) * Vector3(0.0, 6.1, -0.65)
	arm.rotation.y = yaw
	arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm.visibility_range_end = 135.0
	parent.add_child(arm)

	var lamp := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.45, 0.10, 0.28)
	lamp.mesh = lm
	lamp.material_override = mat_lamp_glow
	lamp.position = pos + Basis(Vector3.UP, yaw) * Vector3(0.0, 6.0, -1.25)
	lamp.rotation.y = yaw
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.visibility_range_end = 155.0
	parent.add_child(lamp)

func add_traffic_sign(parent: Node3D, pos: Vector3, yaw: float, sign_mat: Material) -> void:
	var post := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.04
	pm.bottom_radius = 0.045
	pm.height = 2.6
	pm.radial_segments = 5
	post.mesh = pm
	post.material_override = mat_metal_dark
	post.position = pos + Vector3(0.0, 1.3, 0.0)
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	post.visibility_range_end = 95.0
	parent.add_child(post)

	var panel := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.75, 0.75, 0.06)
	panel.mesh = bm
	panel.material_override = sign_mat
	panel.position = pos + Vector3(0.0, 2.45, 0.0)
	panel.rotation.y = yaw
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.visibility_range_end = 95.0
	parent.add_child(panel)

func add_apartment_block(parent: Node3D, aname: String, cx: float, cz: float, ground_y: float, w: float, d: float, h: float, rot_y: float, warm_variant: bool, colliders_aabb: Array[Dictionary]) -> void:
	var root := Node3D.new()
	root.name = aname
	root.position = Vector3(cx, ground_y, cz)
	root.rotation.y = rot_y
	parent.add_child(root)

	var wall_m: StandardMaterial3D = mat_stucco_warm if warm_variant else mat_stucco_light
	add_static_box(root, "Plinth", Vector3(0.0, -0.5, 0.0), Vector3(w + 0.8, 1.4, d + 0.8), mat_concrete, false)
	add_static_box(root, "Body", Vector3(0.0, h * 0.5, 0.0), Vector3(w, h, d), wall_m, true)
	add_static_box(root, "GlassStrip", Vector3(0.0, h * 0.56, d * 0.5 + 0.08), Vector3(w * 0.82, h * 0.58, 0.16), mat_glass_tower_a, false)
	add_static_box(root, "BalconyBand", Vector3(0.0, h * 0.42, d * 0.5 + 0.55), Vector3(w * 0.88, 0.35, 1.0), mat_wood_accent, false)
	add_static_box(root, "Roof", Vector3(0.0, h + 0.45, 0.0), Vector3(w + 0.6, 0.9, d + 0.6), mat_roof_dark, false)
	colliders_aabb.append({"cx": cx, "cz": cz, "hx": maxf(w, d) * 0.5, "hz": maxf(w, d) * 0.5})

func add_warehouse_clean(parent: Node3D, wname: String, cx: float, cz: float, ground_y: float, w: float, d: float, h: float, rot_y: float, colliders_aabb: Array[Dictionary]) -> void:
	## Clean modern logistics / tech freight hub (NOT ruined or abandoned)
	var root := Node3D.new()
	root.name = wname
	root.position = Vector3(cx, ground_y, cz)
	root.rotation.y = rot_y
	parent.add_child(root)

	add_static_box(root, "Hall", Vector3(0.0, h * 0.5, 0.0), Vector3(w, h, d), mat_concrete, true)
	add_static_box(root, "AccentBand", Vector3(0.0, h - 1.1, d * 0.5 + 0.12), Vector3(w * 0.96, 1.1, 0.24), mat_sign_blue, false)
	add_static_box(root, "OfficeBay", Vector3(-w * 0.3, minf(5.5, h * 0.65) * 0.5, d * 0.5 + 2.4), Vector3(w * 0.32, minf(5.5, h * 0.65), 4.6), mat_glass_tower_b, false)
	add_static_box(root, "Roof", Vector3(0.0, h + 0.35, 0.0), Vector3(w + 0.8, 0.7, d + 0.8), mat_roof_dark, false)
	colliders_aabb.append({"cx": cx, "cz": cz, "hx": maxf(w, d) * 0.5, "hz": maxf(w, d) * 0.5})

func add_rural_farmstead(parent: Node3D, fname: String, cx: float, cz: float, ground_y: float, rot_y: float, is_barn: bool, colliders_aabb: Array[Dictionary]) -> void:
	if not is_barn:
		add_modern_house(parent, "%s_Villa" % fname, cx, cz, ground_y, rot_y, true, colliders_aabb)
		return
	var root := Node3D.new()
	root.name = fname
	root.position = Vector3(cx, ground_y, cz)
	root.rotation.y = rot_y
	parent.add_child(root)

	add_static_box(root, "Plinth", Vector3(0.0, -0.6, 0.0), Vector3(16.8, 1.6, 11.4), mat_concrete, false)
	add_static_box(root, "BarnBody", Vector3(0.0, 3.2, 0.0), Vector3(16.0, 6.4, 10.6), mat_wood_accent, true)
	add_static_box(root, "BarnRoof", Vector3(0.0, 6.9, 0.0), Vector3(17.2, 1.0, 11.8), mat_roof_dark, false)
	# Modern clean cylindrical grain silo
	var silo := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 2.1
	sm.bottom_radius = 2.2
	sm.height = 10.5
	sm.radial_segments = 10
	silo.mesh = sm
	silo.material_override = mat_concrete
	silo.position = Vector3(10.2, 5.2, -1.5)
	silo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(silo)
	colliders_aabb.append({"cx": cx, "cz": cz, "hx": 8.5, "hz": 5.8})

func add_tunnel_structure(parent: Node3D, seg_node: Node3D, w: float, clearance_h: float, total_len: float, colliders_aabb: Array[Dictionary], ab: Vector2) -> void:
	## Builds concrete tunnel walls, vaulted roof ceiling, emissive ceiling light strips,
	## and bold entrance/exit portals with real StaticBody3D colliders.
	var wall_t: float = 0.85
	var hw: float = w * 0.5
	var roof_t: float = 1.25

	for side in [-1.0, 1.0]:
		var wall_c := Vector3(side * (hw + wall_t * 0.5), clearance_h * 0.5, 0.0)
		add_static_box(seg_node, "TunnelWall_%s" % ("L" if side < 0.0 else "R"), wall_c, Vector3(wall_t, clearance_h + roof_t, total_len + 0.8), mat_concrete, true)
		var rw: Vector3 = seg_node.transform * wall_c
		var wy_min: float = seg_node.position.y - 0.5
		var wy_max: float = seg_node.position.y + clearance_h + roof_t
		if absf(ab.x) >= absf(ab.y):
			colliders_aabb.append({"cx": rw.x, "cz": rw.z, "hx": total_len * 0.5, "hz": wall_t * 0.6, "y_min": wy_min, "y_max": wy_max})
		else:
			colliders_aabb.append({"cx": rw.x, "cz": rw.z, "hx": wall_t * 0.6, "hz": total_len * 0.5, "y_min": wy_min, "y_max": wy_max})

	# Thick concrete ceiling deck (prevents terrain daylight bleed)
	add_static_box(seg_node, "TunnelRoof", Vector3(0.0, clearance_h + roof_t * 0.5, 0.0), Vector3(w + wall_t * 2.0 + 0.8, roof_t, total_len + 0.8), mat_roof_dark, true)

	# Architectural entrance & exit portal frames
	for end_sgn in [-1.0, 1.0]:
		var pz: float = end_sgn * (total_len * 0.5)
		add_static_box(seg_node, "PortalBeam_%s" % ("A" if end_sgn < 0.0 else "B"), Vector3(0.0, clearance_h + 1.15, pz), Vector3(w + 3.4, 2.2, 1.4), mat_concrete, false)
		add_static_box(seg_node, "PortalTrim_%s" % ("A" if end_sgn < 0.0 else "B"), Vector3(0.0, clearance_h + 0.15, pz + end_sgn * 0.72), Vector3(w + 0.8, 0.35, 0.16), mat_lamp_glow, false)

	# Warm LED overhead light strips spaced every 22 m inside the tunnel
	var light_n: int = maxi(2, int(floor(total_len / 22.0)))
	for i in range(1, light_n):
		var lz: float = -total_len * 0.5 + (float(i) / float(light_n)) * total_len
		add_static_box(seg_node, "TunnelLight_%d" % i, Vector3(0.0, clearance_h - 0.12, lz), Vector3(2.8, 0.14, 1.2), mat_lamp_glow, false)
	# Keep reference alive so unused parent param stays clean
	if parent == null:
		return

func add_guardrail_span(seg_node: Node3D, w: float, total_len: float, is_bridge: bool, colliders_aabb: Array[Dictionary], ab: Vector2) -> void:
	for side in [-1.0, 1.0]:
		var rail_c := Vector3(side * (w * 0.5 + 0.28), 0.48, 0.0)
		var rail_m := BoxMesh.new()
		rail_m.size = Vector3(0.36, 0.90 if is_bridge else 0.72, total_len + 0.6)
		var rail_mi := MeshInstance3D.new()
		rail_mi.mesh = rail_m
		rail_mi.material_override = mat_concrete if is_bridge else mat_metal_dark
		rail_mi.position = rail_c
		rail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rail_mi.visibility_range_end = 210.0
		seg_node.add_child(rail_mi)

		# Register elevation-scoped AABB collider for axis-aligned bridge/mountain rails
		if is_bridge and (absf(ab.x) < 1.0 or absf(ab.y) < 1.0):
			var r_world: Vector3 = seg_node.transform * Vector3(side * (w * 0.5 + 0.35), 0.0, 0.0)
			var ry_min: float = seg_node.position.y - 1.2
			var ry_max: float = seg_node.position.y + 2.4
			if absf(ab.x) >= absf(ab.y):
				colliders_aabb.append({"cx": r_world.x, "cz": r_world.z, "hx": total_len * 0.5, "hz": 0.42, "y_min": ry_min, "y_max": ry_max})
			else:
				colliders_aabb.append({"cx": r_world.x, "cz": r_world.z, "hx": 0.42, "hz": total_len * 0.5, "y_min": ry_min, "y_max": ry_max})

