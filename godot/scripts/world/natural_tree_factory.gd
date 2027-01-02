class_name NaturalTreeFactory
extends RefCounted

## AFTERLANE Phase 9 — High-Detail Multi-Species Procedural Botanical Tree Generator
## Built for Godot 4.4.1 gl_compatibility (ES 3.0) on Redmi Note 7 Pro / Adreno 612:
## - 5 distinct tree species (Oak, Mountain Pine, Silver Birch, Alpine Cedar, Golden Maple)
## - Curved root-flared trunks + primary angled limbs + secondary twigs
## - Layered V-folded crossed alpha-scissor leaf/needle spray cards (NO blocks, NO cones, NO spheres!)
## - Procedural 128x128 RGBA leaf/needle spray textures with individual leaflet/needle detail
## - Procedural bark & peeling birch bark textures
## - ES 3.0 wind-sway & warm canopy backlight foliage ShaderMaterial (alpha_scissor, 2 draw calls/batch!)
## - 3 LOD tiers per species (LOD0 hero, LOD1 mid-distance, LOD2 distant crossed crown)

enum Species {
	OAK = 0,
	PINE = 1,
	BIRCH = 2,
	CEDAR = 3,
	MAPLE = 4
}

const SPECIES_COUNT: int = 5
const SPECIES_NAMES: Array[String] = ["Oak", "Pine", "Birch", "Cedar", "Maple"]

var mat_bark_dark: StandardMaterial3D
var mat_bark_pine: StandardMaterial3D
var mat_bark_birch: StandardMaterial3D

var mat_leaf_broad: ShaderMaterial
var mat_leaf_pine: ShaderMaterial
var mat_leaf_birch: ShaderMaterial
var mat_leaf_cedar: ShaderMaterial
var mat_leaf_maple: ShaderMaterial

var _foliage_shaders: Array[ShaderMaterial] = []

# Arrays indexed by Species (0..4): each entry holds [lod0_mesh, lod1_mesh, lod2_mesh]
var species_lods: Array = []

func _init() -> void:
	_build_materials()
	species_lods.clear()
	for sp in range(SPECIES_COUNT):
		var lod0: ArrayMesh = _build_species_mesh(sp, 0)
		var lod1: ArrayMesh = _build_species_mesh(sp, 1)
		var lod2: ArrayMesh = _build_species_mesh(sp, 2)
		species_lods.append([lod0, lod1, lod2])

func get_mesh(species: int, lod: int) -> ArrayMesh:
	var s_idx: int = clampi(species, 0, SPECIES_COUNT - 1)
	var l_idx: int = clampi(lod, 0, 2)
	var arr: Array = species_lods[s_idx] as Array
	return arr[l_idx] as ArrayMesh

func apply_wind(strength: float, dir_xz: Vector2) -> void:
	var d: Vector2 = dir_xz.normalized() if dir_xz.length_squared() > 0.001 else Vector2(0.85, 0.52).normalized()
	for sm in _foliage_shaders:
		sm.set_shader_parameter("wind_strength", clampf(strength, 0.05, 1.35))
		sm.set_shader_parameter("wind_dir", Vector3(d.x, 0.0, d.y))

func apply_day_factor(day_f: float) -> void:
	var bl: float = lerpf(0.05, 0.42, clampf(day_f, 0.0, 1.0))
	for sm in _foliage_shaders:
		sm.set_shader_parameter("backlight_amount", bl)

func _build_materials() -> void:
	var bark_tex: ImageTexture = _make_bark_texture(Color(0.30, 0.23, 0.17), Color(0.16, 0.12, 0.08), 5101)
	var pine_bark_tex: ImageTexture = _make_bark_texture(Color(0.34, 0.21, 0.14), Color(0.17, 0.10, 0.07), 5209)
	var birch_bark_tex: ImageTexture = _make_birch_bark_texture(5303)

	mat_bark_dark = StandardMaterial3D.new()
	mat_bark_dark.albedo_texture = bark_tex
	mat_bark_dark.vertex_color_use_as_albedo = true
	mat_bark_dark.roughness = 0.94
	mat_bark_dark.metallic = 0.0

	mat_bark_pine = StandardMaterial3D.new()
	mat_bark_pine.albedo_texture = pine_bark_tex
	mat_bark_pine.vertex_color_use_as_albedo = true
	mat_bark_pine.roughness = 0.93
	mat_bark_pine.metallic = 0.0

	mat_bark_birch = StandardMaterial3D.new()
	mat_bark_birch.albedo_texture = birch_bark_tex
	mat_bark_birch.vertex_color_use_as_albedo = true
	mat_bark_birch.roughness = 0.86
	mat_bark_birch.metallic = 0.0

	var fol_shader := Shader.new()
	fol_shader.code = _get_foliage_shader_code()

	var tex_broad: ImageTexture = _make_broadleaf_spray_tex(Color(0.20, 0.48, 0.16), Color(0.38, 0.68, 0.24), 6011)
	var tex_maple: ImageTexture = _make_broadleaf_spray_tex(Color(0.28, 0.49, 0.15), Color(0.56, 0.64, 0.18), 6029)
	var tex_pine: ImageTexture = _make_pine_spray_tex(Color(0.11, 0.30, 0.15), Color(0.22, 0.46, 0.22), 6043)
	var tex_birch: ImageTexture = _make_birch_spray_tex(Color(0.30, 0.57, 0.19), Color(0.50, 0.76, 0.28), 6079)
	var tex_cedar: ImageTexture = _make_cypress_spray_tex(Color(0.10, 0.27, 0.14), Color(0.20, 0.42, 0.20), 6101)

	mat_leaf_broad = _make_foliage_mat(fol_shader, tex_broad, 0.42, 0.16, Color(0.28, 0.48, 0.18))
	mat_leaf_pine = _make_foliage_mat(fol_shader, tex_pine, 0.40, 0.09, Color(0.16, 0.34, 0.16))
	mat_leaf_birch = _make_foliage_mat(fol_shader, tex_birch, 0.42, 0.24, Color(0.36, 0.56, 0.22))
	mat_leaf_cedar = _make_foliage_mat(fol_shader, tex_cedar, 0.42, 0.08, Color(0.15, 0.32, 0.16))
	mat_leaf_maple = _make_foliage_mat(fol_shader, tex_maple, 0.42, 0.18, Color(0.42, 0.48, 0.16))

	_foliage_shaders = [mat_leaf_broad, mat_leaf_pine, mat_leaf_birch, mat_leaf_cedar, mat_leaf_maple]

func _make_foliage_mat(shader: Shader, tex: ImageTexture, scissor: float, sway_amp: float, tint_bl: Color) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = shader
	sm.set_shader_parameter("leaf_tex", tex)
	sm.set_shader_parameter("alpha_cut", scissor)
	sm.set_shader_parameter("sway_amp", sway_amp)
	sm.set_shader_parameter("wind_strength", 0.28)
	sm.set_shader_parameter("wind_dir", Vector3(0.85, 0.0, 0.52))
	sm.set_shader_parameter("backlight_col", tint_bl)
	sm.set_shader_parameter("backlight_amount", 0.36)
	return sm

func _get_foliage_shader_code() -> String:
	return """shader_type spatial;
render_mode cull_disabled;

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float alpha_cut : hint_range(0.1, 0.9) = 0.42;
uniform float sway_amp : hint_range(0.0, 0.6) = 0.16;
uniform float wind_strength : hint_range(0.0, 1.5) = 0.28;
uniform vec3 wind_dir = vec3(0.85, 0.0, 0.52);
uniform vec3 backlight_col : source_color = vec3(0.30, 0.48, 0.18);
uniform float backlight_amount : hint_range(0.0, 1.0) = 0.36;

varying float v_height_ao;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w_sway = COLOR.a;
	float phase = world_pos.x * 0.31 + world_pos.z * 0.27 + world_pos.y * 0.18;
	float gust = sin(TIME * 1.45 + phase) * 0.65 + sin(TIME * 2.9 + phase * 1.7) * 0.35;
	float flutter = cos(TIME * 4.2 + world_pos.x * 1.3 + world_pos.z * 1.1) * 0.18;
	float disp = (gust + flutter) * sway_amp * wind_strength * w_sway;
	VERTEX += wind_dir * disp;
	VERTEX.y += sin(TIME * 2.1 + phase) * disp * 0.16;
	v_height_ao = clamp(0.42 + (VERTEX.y * 0.065), 0.42, 1.0);
}

void fragment() {
	vec4 tex = texture(leaf_tex, UV);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	vec3 leaf_col = tex.rgb * COLOR.rgb;
	ALBEDO = leaf_col * mix(0.82, 1.10, v_height_ao);
	ROUGHNESS = 0.72;
	SPECULAR = 0.20;
	BACKLIGHT = backlight_col * backlight_amount;
}
"""

# =========================================================================
# PROCEDURAL BARK & ALPHA-CUTOUT LEAF SPRAY TEXTURES (128 x 128)
# =========================================================================

func _make_bark_texture(light_col: Color, dark_col: Color, seed_val: int) -> ImageTexture:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for y in range(sz):
		for x in range(sz):
			var furrow: float = 0.5 + 0.5 * sin(float(x) * 0.48 + sin(float(y) * 0.095) * 1.8)
			var ridge: float = 0.5 + 0.5 * sin(float(x) * 1.12 - float(y) * 0.06)
			var grain: float = rng.randf_range(-0.08, 0.08)
			var t: float = clampf(furrow * 0.62 + ridge * 0.30 + grain, 0.0, 1.0)
			img.set_pixel(x, y, dark_col.lerp(light_col, t))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _make_birch_bark_texture(seed_val: int) -> ImageTexture:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var white_b := Color(0.84, 0.82, 0.77)
	var cream_b := Color(0.72, 0.69, 0.63)
	var mark_b := Color(0.16, 0.14, 0.12)
	for y in range(sz):
		for x in range(sz):
			var band: float = 0.5 + 0.5 * sin(float(y) * 0.34 + sin(float(x) * 0.08) * 1.4)
			var c: Color = cream_b.lerp(white_b, band * 0.8 + rng.randf_range(-0.06, 0.06))
			img.set_pixel(x, y, c)
	# Horizontal dark lenticels & papery bark knots
	for _i in range(46):
		var cy: int = rng.randi_range(2, sz - 3)
		var cx: int = rng.randi_range(0, sz - 1)
		var half_w: int = rng.randi_range(5, 18)
		var half_h: int = rng.randi_range(1, 2)
		for dy in range(-half_h, half_h + 1):
			for dx in range(-half_w, half_w + 1):
				var px: int = (cx + dx + sz) % sz
				var py: int = clampi(cy + dy, 0, sz - 1)
				var fall: float = 1.0 - absf(float(dx)) / float(half_w + 1)
				if fall > 0.15 and rng.randf() < 0.88:
					img.set_pixel(px, py, mark_b.lerp(cream_b, rng.randf_range(0.0, 0.25)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _paint_leaflet(img: Image, cx: float, cy: float, angle: float, len_px: float, wid_px: float, base_c: Color, tip_c: Color, serrate: float = 0.12) -> void:
	var sz: int = img.get_width()
	var ca: float = cos(angle)
	var sa: float = sin(angle)
	var bound: int = int(ceil(maxf(len_px, wid_px) * 1.25))
	var x0: int = maxi(0, int(floor(cx)) - bound)
	var x1: int = mini(sz - 1, int(ceil(cx)) + bound)
	var y0: int = maxi(0, int(floor(cy)) - bound)
	var y1: int = mini(sz - 1, int(ceil(cy)) + bound)
	for py in range(y0, y1 + 1):
		for px in range(x0, x1 + 1):
			var dx: float = float(px) - cx
			var dy: float = float(py) - cy
			var u: float = (dx * ca + dy * sa) / len_px  # 0 at stem, 1 at tip
			var v: float = (-dx * sa + dy * ca) / wid_px
			if u < -0.05 or u > 1.05:
				continue
			var ut: float = clampf(u, 0.0, 1.0)
			# Natural ovate leaflet width curve with subtle serration lobes
			var profile: float = sin(ut * PI) * (1.0 - ut * 0.18)
			if serrate > 0.0:
				profile *= (1.0 + sin(ut * PI * 7.0) * serrate)
			if absf(v) <= profile:
				var vein: float = 1.0 - clampf(absf(v) / 0.14, 0.0, 1.0)
				var shade: float = clampf(ut * 0.72 + absf(v) * 0.25, 0.0, 1.0)
				var col: Color = base_c.lerp(tip_c, shade)
				col = col.lerp(tip_c.lightened(0.18), vein * 0.28 * (1.0 - ut * 0.5))
				col.a = 1.0
				img.set_pixel(px, py, col)

func _paint_twig(img: Image, p0: Vector2, p1: Vector2, thick: float, col: Color) -> void:
	var sz: int = img.get_width()
	var steps: int = maxi(4, int(ceil(p0.distance_to(p1) * 1.6)))
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var p: Vector2 = p0.lerp(p1, t)
		var r: float = thick * lerpf(1.0, 0.45, t)
		var ir: int = int(ceil(r))
		for dy in range(-ir, ir + 1):
			for dx in range(-ir, ir + 1):
				var px: int = int(round(p.x)) + dx
				var py: int = int(round(p.y)) + dy
				if px >= 0 and px < sz and py >= 0 and py < sz:
					if dx * dx + dy * dy <= r * r:
						img.set_pixel(px, py, Color(col.r, col.g, col.b, 1.0))

func _make_broadleaf_spray_tex(dark_c: Color, light_c: Color, seed_val: int) -> ImageTexture:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(dark_c.r * 0.85, dark_c.g * 0.85, dark_c.b * 0.85, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var twig_c := Color(0.24, 0.19, 0.12)
	# Central woody shoot + 2 sub-twigs
	_paint_twig(img, Vector2(64, 120), Vector2(64, 24), 2.3, twig_c)
	_paint_twig(img, Vector2(64, 88), Vector2(28, 52), 1.6, twig_c)
	_paint_twig(img, Vector2(64, 84), Vector2(100, 48), 1.6, twig_c)
	# Rich overlapping spray of 24 distinct lobed leaves
	var nodes: Array = [
		[64, 96, -2.4, 24, 13], [64, 94, -0.75, 25, 13],
		[48, 76, -2.6, 26, 14], [80, 76, -0.55, 26, 14],
		[34, 60, -2.85, 24, 12], [94, 58, -0.30, 24, 12],
		[46, 56, -1.95, 28, 15], [82, 54, -1.15, 28, 15],
		[64, 66, -1.57, 27, 15], [64, 48, -2.25, 26, 14],
		[64, 46, -0.90, 26, 14], [38, 46, -2.15, 22, 12],
		[90, 46, -0.98, 22, 12], [54, 34, -1.85, 24, 13],
		[74, 34, -1.28, 24, 13], [64, 26, -1.57, 22, 12],
		[28, 74, -2.45, 21, 11], [100, 72, -0.68, 21, 11],
		[52, 86, -1.95, 20, 11], [76, 86, -1.18, 20, 11],
		[64, 102, -1.85, 18, 10], [64, 102, -1.28, 18, 10]
	]
	for n in nodes:
		var shade_bias: float = rng.randf_range(0.0, 0.25)
		var dc: Color = dark_c.lerp(light_c, shade_bias * 0.65)
		var lc: Color = light_c.lerp(Color(0.68, 0.80, 0.30), rng.randf_range(0.0, 0.22))
		_paint_leaflet(
			img,
			float(n[0]) + rng.randf_range(-2.5, 2.5),
			float(n[1]) + rng.randf_range(-2.5, 2.5),
			float(n[2]) + rng.randf_range(-0.16, 0.16),
			float(n[3]) * rng.randf_range(0.9, 1.12),
			float(n[4]) * rng.randf_range(0.88, 1.14),
			dc, lc, 0.16
		)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _make_birch_spray_tex(dark_c: Color, light_c: Color, seed_val: int) -> ImageTexture:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(dark_c.r, dark_c.g, dark_c.b, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var twig_c := Color(0.28, 0.24, 0.18)
	_paint_twig(img, Vector2(64, 122), Vector2(64, 18), 1.4, twig_c)
	_paint_twig(img, Vector2(64, 92), Vector2(30, 44), 1.1, twig_c)
	_paint_twig(img, Vector2(64, 86), Vector2(98, 42), 1.1, twig_c)
	# Airy spaced diamond-oval birch leaves letting sunlight filter through
	for i in range(26):
		var ang: float = rng.randf_range(-PI * 0.92, -0.08)
		var r_pos: float = rng.randf_range(12.0, 46.0)
		var cx: float = 64.0 + cos(ang) * r_pos * 0.95
		var cy: float = 98.0 + sin(ang) * r_pos * 1.45
		var leaf_ang: float = ang + rng.randf_range(-0.45, 0.45)
		_paint_leaflet(
			img, cx, cy, leaf_ang,
			rng.randf_range(13.0, 20.0),
			rng.randf_range(7.0, 11.0),
			dark_c.lerp(light_c, rng.randf_range(0.0, 0.35)),
			light_c.lightened(0.12),
			0.10
		)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _make_pine_spray_tex(dark_c: Color, light_c: Color, seed_val: int) -> ImageTexture:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(dark_c.r, dark_c.g, dark_c.b, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var twig_c := Color(0.28, 0.18, 0.11)
	var shoots: Array = [
		[Vector2(64, 120), Vector2(64, 18), 2.2],
		[Vector2(64, 102), Vector2(22, 62), 1.6],
		[Vector2(64, 100), Vector2(106, 60), 1.6],
		[Vector2(64, 72), Vector2(26, 36), 1.4],
		[Vector2(64, 70), Vector2(102, 34), 1.4],
		[Vector2(64, 46), Vector2(44, 18), 1.2],
		[Vector2(64, 46), Vector2(84, 18), 1.2]
	]
	for sh in shoots:
		var p0: Vector2 = sh[0] as Vector2
		var p1: Vector2 = sh[1] as Vector2
		_paint_twig(img, p0, p1, float(sh[2]), twig_c)
		var dir: Vector2 = (p1 - p0).normalized()
		var base_ang: float = atan2(dir.y, dir.x)
		var seg_len: float = p0.distance_to(p1)
		var n_needles: int = int(seg_len * 0.72)
		for ni in range(n_needles):
			var t: float = float(ni) / float(maxi(1, n_needles - 1))
			var np: Vector2 = p0.lerp(p1, t)
			for side in [-1.0, 1.0]:
				var na: float = base_ang + side * rng.randf_range(0.55, 1.05)
				var nl: float = rng.randf_range(11.0, 20.0) * lerpf(1.05, 0.65, t)
				_paint_leaflet(
					img, np.x, np.y, na, nl, rng.randf_range(2.2, 3.3),
					dark_c.lerp(light_c, t * 0.35),
					light_c.lerp(Color(0.32, 0.56, 0.25), rng.randf_range(0.0, 0.25)),
					0.0
				)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _make_cypress_spray_tex(dark_c: Color, light_c: Color, seed_val: int) -> ImageTexture:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(dark_c.r, dark_c.g, dark_c.b, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var twig_c := Color(0.22, 0.16, 0.11)
	_paint_twig(img, Vector2(64, 122), Vector2(64, 14), 2.0, twig_c)
	# Tight upward aromatic conifer scale fans
	for i in range(18):
		var t: float = float(i) / 17.0
		var py: float = lerpf(110.0, 24.0, t)
		var spread: float = lerpf(32.0, 12.0, t)
		for side in [-1.0, 1.0]:
			var ang: float = -PI * 0.5 + side * rng.randf_range(0.22, 0.62)
			_paint_leaflet(
				img,
				64.0 + side * rng.randf_range(2.0, spread * 0.45),
				py,
				ang,
				rng.randf_range(16.0, 28.0) * lerpf(1.05, 0.7, t),
				rng.randf_range(6.5, 10.5),
				dark_c.lerp(light_c, t * 0.35),
				light_c,
				0.20
			)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# =========================================================================
# GEOMETRY BUILDERS — BRANCHING TRUNKS + V-FOLDED CROSSED LEAF SPRAY CARDS
# =========================================================================

func _add_tapered_limb(st: SurfaceTool, p0: Vector3, p1: Vector3, r0: float, r1: float, segs: int, ao0: float, ao1: float, bend: Vector3 = Vector3.ZERO) -> void:
	var rings: int = 2 if bend.length_squared() > 0.001 else 1
	var dir: Vector3 = (p1 - p0).normalized()
	var up_ref: Vector3 = Vector3.UP if absf(dir.y) < 0.92 else Vector3.RIGHT
	var side_x: Vector3 = dir.cross(up_ref).normalized()
	var side_z: Vector3 = side_x.cross(dir).normalized()

	var ring_pts: Array = []
	var ring_aos: Array[float] = []
	for ri in range(rings + 1):
		var t: float = float(ri) / float(rings)
		var curve: float = sin(t * PI)
		var center: Vector3 = p0.lerp(p1, t) + bend * curve
		var rad: float = lerpf(r0, r1, t)
		var row: Array[Vector3] = []
		for si in range(segs + 1):
			var ang: float = (float(si) / float(segs)) * TAU
			var offset: Vector3 = (side_x * cos(ang) + side_z * sin(ang)) * rad
			row.append(center + offset)
		ring_pts.append(row)
		ring_aos.append(lerpf(ao0, ao1, t))

	for ri in range(rings):
		var v0: float = float(ri) / float(rings)
		var v1: float = float(ri + 1) / float(rings)
		var row0: Array = ring_pts[ri] as Array
		var row1: Array = ring_pts[ri + 1] as Array
		var c0 := Color(ring_aos[ri], ring_aos[ri], ring_aos[ri], 1.0)
		var c1 := Color(ring_aos[ri + 1], ring_aos[ri + 1], ring_aos[ri + 1], 1.0)
		for si in range(segs):
			var u0: float = float(si) / float(segs)
			var u1: float = float(si + 1) / float(segs)
			var a: Vector3 = row0[si] as Vector3
			var b: Vector3 = row0[si + 1] as Vector3
			var c: Vector3 = row1[si + 1] as Vector3
			var d: Vector3 = row1[si] as Vector3
			st.set_color(c0); st.set_uv(Vector2(u0, v0)); st.add_vertex(a)
			st.set_color(c0); st.set_uv(Vector2(u1, v0)); st.add_vertex(b)
			st.set_color(c1); st.set_uv(Vector2(u1, v1)); st.add_vertex(c)
			st.set_color(c0); st.set_uv(Vector2(u0, v0)); st.add_vertex(a)
			st.set_color(c1); st.set_uv(Vector2(u1, v1)); st.add_vertex(c)
			st.set_color(c1); st.set_uv(Vector2(u0, v1)); st.add_vertex(d)

func _add_curved_leaf_card(st: SurfaceTool, center: Vector3, basis_rot: Basis, w: float, h: float, cup: float, shade_rgb: Color, sway_w: float) -> void:
	## 2-quad V-folded / arched botanical spray card catches sunlight from multiple angles
	## (unlike a flat plane sticker) while using only 4 triangles per spray!
	var hw: float = w * 0.5
	var hh: float = h * 0.5
	var p_bl: Vector3 = center + basis_rot * Vector3(-hw, -hh, cup)
	var p_bm: Vector3 = center + basis_rot * Vector3(0.0, -hh, -cup * 0.35)
	var p_br: Vector3 = center + basis_rot * Vector3(hw, -hh, cup)
	var p_tl: Vector3 = center + basis_rot * Vector3(-hw, hh, cup * 1.15)
	var p_tm: Vector3 = center + basis_rot * Vector3(0.0, hh, -cup * 0.45)
	var p_tr: Vector3 = center + basis_rot * Vector3(hw, hh, cup * 1.15)

	var c_base := Color(shade_rgb.r * 0.80, shade_rgb.g * 0.82, shade_rgb.b * 0.80, sway_w * 0.55)
	var c_tip := Color(clampf(shade_rgb.r * 1.10, 0.0, 1.0), clampf(shade_rgb.g * 1.10, 0.0, 1.0), clampf(shade_rgb.b * 1.06, 0.0, 1.0), sway_w)

	var n_l: Vector3 = (basis_rot * Vector3(-0.28, 0.25, 0.92)).normalized()
	var n_r: Vector3 = (basis_rot * Vector3(0.28, 0.25, 0.92)).normalized()

	# Left half quad
	st.set_normal(n_l); st.set_color(c_base); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p_bl)
	st.set_normal(n_l); st.set_color(c_base); st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(p_bm)
	st.set_normal(n_l); st.set_color(c_tip);  st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_tm)
	st.set_normal(n_l); st.set_color(c_base); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p_bl)
	st.set_normal(n_l); st.set_color(c_tip);  st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_tm)
	st.set_normal(n_l); st.set_color(c_tip);  st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p_tl)

	# Right half quad
	st.set_normal(n_r); st.set_color(c_base); st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(p_bm)
	st.set_normal(n_r); st.set_color(c_base); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p_br)
	st.set_normal(n_r); st.set_color(c_tip);  st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p_tr)
	st.set_normal(n_r); st.set_color(c_base); st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(p_bm)
	st.set_normal(n_r); st.set_color(c_tip);  st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p_tr)
	st.set_normal(n_r); st.set_color(c_tip);  st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_tm)

func _add_leaf_cluster(st: SurfaceTool, center: Vector3, radius: float, card_size: float, card_count: int, rng: RandomNumberGenerator, tint_base: Color, sway_w: float) -> void:
	for i in range(card_count):
		var yaw: float = (float(i) / float(maxi(1, card_count))) * TAU + rng.randf_range(-0.35, 0.35)
		var pitch: float = rng.randf_range(-0.78, 0.52)
		var roll: float = rng.randf_range(-0.55, 0.55)
		var off := Vector3(
			rng.randf_range(-radius, radius) * 0.65,
			rng.randf_range(-radius * 0.45, radius * 0.55),
			rng.randf_range(-radius, radius) * 0.65
		)
		var b := Basis.from_euler(Vector3(pitch, yaw, roll))
		var sun_boost: float = clampf(0.84 + (off.y / maxf(radius, 0.5)) * 0.24, 0.72, 1.12)
		var col := Color(
			clampf(tint_base.r * sun_boost * rng.randf_range(0.92, 1.08), 0.0, 1.0),
			clampf(tint_base.g * sun_boost * rng.randf_range(0.92, 1.08), 0.0, 1.0),
			clampf(tint_base.b * sun_boost * rng.randf_range(0.90, 1.08), 0.0, 1.0)
		)
		var w: float = card_size * rng.randf_range(0.84, 1.18)
		var h: float = card_size * rng.randf_range(0.86, 1.16)
		_add_curved_leaf_card(st, center + off, b, w, h, w * 0.14, col, sway_w)

func _build_species_mesh(species: int, lod: int) -> ArrayMesh:
	var st_bark := SurfaceTool.new()
	st_bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_leaf := SurfaceTool.new()
	st_leaf.begin(Mesh.PRIMITIVE_TRIANGLES)

	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + species * 337

	var bark_mat: Material = mat_bark_dark
	var leaf_mat: Material = mat_leaf_broad

	match species:
		Species.OAK:
			bark_mat = mat_bark_dark
			leaf_mat = mat_leaf_broad
			_gen_oak(st_bark, st_leaf, lod, rng)
		Species.PINE:
			bark_mat = mat_bark_pine
			leaf_mat = mat_leaf_pine
			_gen_pine(st_bark, st_leaf, lod, rng)
		Species.BIRCH:
			bark_mat = mat_bark_birch
			leaf_mat = mat_leaf_birch
			_gen_birch(st_bark, st_leaf, lod, rng)
		Species.CEDAR:
			bark_mat = mat_bark_pine
			leaf_mat = mat_leaf_cedar
			_gen_cedar(st_bark, st_leaf, lod, rng)
		Species.MAPLE:
			bark_mat = mat_bark_dark
			leaf_mat = mat_leaf_maple
			_gen_maple(st_bark, st_leaf, lod, rng)

	var out := ArrayMesh.new()
	st_bark.generate_normals()
	st_bark.commit(out)
	out.surface_set_material(0, bark_mat)
	st_leaf.commit(out)
	out.surface_set_material(1, leaf_mat)
	return out

func _gen_oak(st_bark: SurfaceTool, st_leaf: SurfaceTool, lod: int, rng: RandomNumberGenerator) -> void:
	var trunk_segs: int = 7 if lod == 0 else (5 if lod == 1 else 4)
	# Root flare + sturdy slightly curved main trunk
	_add_tapered_limb(st_bark, Vector3(0.0, -0.35, 0.0), Vector3(0.06, 2.3, 0.04), 0.56, 0.36, trunk_segs, 0.62, 0.85, Vector3(0.08, 0.0, -0.05))
	_add_tapered_limb(st_bark, Vector3(0.06, 2.2, 0.04), Vector3(0.0, 4.4, -0.04), 0.36, 0.24, trunk_segs, 0.85, 0.96, Vector3(-0.08, 0.0, 0.06))

	var boughs: Array = [
		Vector3(2.3, 5.4, 1.3),
		Vector3(-2.4, 5.1, 1.1),
		Vector3(1.5, 5.6, -2.2),
		Vector3(-1.8, 5.2, -1.9),
		Vector3(0.2, 7.2, 0.2)
	]
	if lod == 2:
		# Distant crossed crown cluster (still organic silhouette, zero spheres/blocks)
		_add_leaf_cluster(st_leaf, Vector3(0.0, 5.8, 0.0), 2.3, 4.6, 10, rng, Color(0.95, 1.0, 0.94), 0.45)
		return

	for i in range(boughs.size()):
		var tip: Vector3 = boughs[i] as Vector3
		var base_p := Vector3(0.0, 3.6 if i < 4 else 4.2, 0.0)
		var b_bend := Vector3(rng.randf_range(-0.35, 0.35), 0.28, rng.randf_range(-0.35, 0.35))
		_add_tapered_limb(st_bark, base_p, tip, 0.21 if i < 4 else 0.19, 0.08, 5 if lod == 0 else 4, 0.82, 0.96, b_bend)

		if lod == 0:
			# Secondary forked sub-branches
			var sub_dir := (tip - base_p).normalized()
			for s in [-1.0, 1.0]:
				var side_vec: Vector3 = sub_dir.cross(Vector3.UP).normalized() * s
				var sub_tip: Vector3 = tip + side_vec * rng.randf_range(0.85, 1.45) + Vector3(0.0, rng.randf_range(0.45, 0.95), 0.0)
				_add_tapered_limb(st_bark, tip.lerp(base_p, 0.28), sub_tip, 0.09, 0.04, 4, 0.88, 1.0)
				_add_leaf_cluster(st_leaf, sub_tip, 1.45, 2.35, 8, rng, Color(0.96, 1.0, 0.92), 0.85)
			_add_leaf_cluster(st_leaf, tip, 1.65, 2.55, 10, rng, Color(0.92, 0.98, 0.90), 0.78)
		else:
			_add_leaf_cluster(st_leaf, tip, 1.85, 3.05, 8, rng, Color(0.94, 0.99, 0.92), 0.72)

	# Upper crown apex fullness
	_add_leaf_cluster(st_leaf, Vector3(0.0, 6.9, 0.0), 1.9, 2.65 if lod == 0 else 3.2, 12 if lod == 0 else 6, rng, Color(1.0, 1.0, 0.94), 0.95)

func _gen_pine(st_bark: SurfaceTool, st_leaf: SurfaceTool, lod: int, rng: RandomNumberGenerator) -> void:
	var trunk_segs: int = 7 if lod == 0 else (5 if lod == 1 else 4)
	_add_tapered_limb(st_bark, Vector3(0.0, -0.35, 0.0), Vector3(0.05, 6.4, -0.04), 0.42, 0.22, trunk_segs, 0.65, 0.92, Vector3(0.05, 0.0, 0.03))
	_add_tapered_limb(st_bark, Vector3(0.05, 6.3, -0.04), Vector3(0.0, 12.6, 0.0), 0.22, 0.05, trunk_segs, 0.92, 1.0)

	if lod == 2:
		# Layered crossed vertical boughs (zero solid cones!)
		for tier in range(3):
			var ty: float = lerpf(4.8, 10.6, float(tier) / 2.0)
			var tw: float = lerpf(4.4, 2.1, float(tier) / 2.0)
			for ci in range(3):
				var yaw: float = float(ci) * (PI / 3.0) + float(tier) * 0.4
				_add_curved_leaf_card(st_leaf, Vector3(0.0, ty, 0.0), Basis.from_euler(Vector3(-0.22, yaw, 0.0)), tw, 3.6, 0.25, Color(0.92, 1.0, 0.94), 0.45)
		return

	var tier_count: int = 6 if lod == 0 else 4
	for ti in range(tier_count):
		var frac: float = float(ti) / float(maxi(1, tier_count - 1))
		var ty: float = lerpf(3.4, 11.4, frac)
		var branch_r: float = lerpf(3.15, 0.78, frac)
		var b_count: int = 5 if (lod == 0 and ti < 4) else (4 if ti < tier_count - 1 else 3)
		for bi in range(b_count):
			var ang: float = (float(bi) / float(b_count)) * TAU + float(ti) * 0.72 + rng.randf_range(-0.22, 0.22)
			var tip := Vector3(cos(ang) * branch_r, ty - lerpf(0.75, 0.12, frac), sin(ang) * branch_r)
			_add_tapered_limb(st_bark, Vector3(0.0, ty + 0.18, 0.0), tip, lerpf(0.11, 0.04, frac), 0.03, 4, 0.85, 1.0)
			# Feathery downward-swept needle fan cards along branch
			var mid_p: Vector3 = Vector3(0.0, ty + 0.08, 0.0).lerp(tip, 0.62)
			var card_w: float = lerpf(2.35, 1.25, frac) * (1.0 if lod == 0 else 1.22)
			var card_h: float = lerpf(2.45, 1.35, frac) * (1.0 if lod == 0 else 1.18)
			var sway: float = lerpf(0.32, 0.92, frac)
			var yaw: float = atan2(tip.x, tip.z)
			_add_curved_leaf_card(st_leaf, mid_p, Basis.from_euler(Vector3(-1.12 + rng.randf_range(-0.18, 0.14), yaw, rng.randf_range(-0.15, 0.15))), card_w, card_h, 0.22, Color(0.92, 0.98, 0.92), sway)
			if lod == 0:
				_add_curved_leaf_card(st_leaf, tip, Basis.from_euler(Vector3(-0.92, yaw + rng.randf_range(-0.35, 0.35), 0.2)), card_w * 0.82, card_h * 0.84, 0.18, Color(1.0, 1.0, 0.96), sway * 1.1)
				if ti < 4:
					_add_curved_leaf_card(st_leaf, mid_p + Vector3(0.0, 0.25, 0.0), Basis.from_euler(Vector3(-0.45, yaw + 0.7, -0.15)), card_w * 0.72, card_h * 0.72, 0.14, Color(0.84, 0.92, 0.86), sway)

	# Leader tip sprays
	_add_leaf_cluster(st_leaf, Vector3(0.0, 12.1, 0.0), 0.55, 1.55, 5 if lod == 0 else 3, rng, Color(1.0, 1.0, 0.95), 1.0)

func _gen_birch(st_bark: SurfaceTool, st_leaf: SurfaceTool, lod: int, rng: RandomNumberGenerator) -> void:
	var segs: int = 6 if lod == 0 else 4
	# Graceful slender twin/forked silver birch stems
	_add_tapered_limb(st_bark, Vector3(-0.08, -0.32, 0.0), Vector3(-0.32, 6.4, 0.22), 0.22, 0.08, segs, 0.86, 0.98, Vector3(-0.16, 0.0, 0.12))
	if lod < 2:
		_add_tapered_limb(st_bark, Vector3(0.08, -0.30, -0.05), Vector3(0.45, 5.2, -0.28), 0.17, 0.06, segs, 0.86, 0.98, Vector3(0.18, 0.0, -0.10))

	if lod == 2:
		_add_leaf_cluster(st_leaf, Vector3(0.0, 6.4, 0.0), 2.1, 3.8, 8, rng, Color(0.98, 1.0, 0.94), 0.55)
		return

	var crowns: Array = [
		Vector3(-0.35, 7.6, 0.18),
		Vector3(0.55, 6.8, -0.32),
		Vector3(-1.35, 5.8, -0.45),
		Vector3(1.15, 5.3, 0.65),
		Vector3(-0.20, 8.8, -0.05)
	]
	for i in range(crowns.size()):
		var c: Vector3 = crowns[i] as Vector3
		var start: Vector3 = Vector3(-0.2, 4.4, 0.1) if i % 2 == 0 else Vector3(0.3, 4.0, -0.15)
		_add_tapered_limb(st_bark, start, c, 0.075, 0.025, 4, 0.90, 1.0)
		_add_leaf_cluster(st_leaf, c, 1.25, 2.05 if lod == 0 else 2.55, 11 if lod == 0 else 6, rng, Color(1.0, 1.0, 0.92), 0.95)

func _gen_cedar(st_bark: SurfaceTool, st_leaf: SurfaceTool, lod: int, rng: RandomNumberGenerator) -> void:
	var segs: int = 6 if lod == 0 else 4
	_add_tapered_limb(st_bark, Vector3(0.0, -0.35, 0.0), Vector3(0.0, 11.2, 0.0), 0.30, 0.05, segs, 0.68, 0.98)

	if lod == 2:
		for ci in range(4):
			var yaw: float = float(ci) * (PI * 0.25)
			_add_curved_leaf_card(st_leaf, Vector3(0.0, 6.2, 0.0), Basis.from_euler(Vector3(0.0, yaw, 0.0)), 3.0, 9.6, 0.24, Color(0.92, 0.98, 0.94), 0.45)
		return

	var tiers: int = 7 if lod == 0 else 4
	for ti in range(tiers):
		var frac: float = float(ti) / float(maxi(1, tiers - 1))
		var ty: float = lerpf(2.2, 10.2, frac)
		var rad: float = sin(clampf(frac * 0.92 + 0.12, 0.12, 1.0) * PI * 0.85) * 1.42
		var n_cards: int = 7 if lod == 0 else 5
		for ci in range(n_cards):
			var ang: float = (float(ci) / float(n_cards)) * TAU + float(ti) * 0.85
			var off := Vector3(cos(ang) * rad * 0.55, 0.0, sin(ang) * rad * 0.55)
			var b := Basis.from_euler(Vector3(rng.randf_range(-0.32, 0.12), -ang + PI * 0.5, rng.randf_range(-0.18, 0.18)))
			_add_curved_leaf_card(st_leaf, Vector3(0.0, ty, 0.0) + off, b, lerpf(1.9, 1.15, frac), lerpf(2.3, 1.6, frac), 0.20, Color(0.90, 0.98, 0.92), lerpf(0.28, 0.88, frac))

func _gen_maple(st_bark: SurfaceTool, st_leaf: SurfaceTool, lod: int, rng: RandomNumberGenerator) -> void:
	var segs: int = 7 if lod == 0 else (5 if lod == 1 else 4)
	_add_tapered_limb(st_bark, Vector3(0.0, -0.35, 0.0), Vector3(-0.06, 2.8, 0.05), 0.44, 0.28, segs, 0.65, 0.88, Vector3(-0.06, 0.0, 0.04))

	if lod == 2:
		_add_leaf_cluster(st_leaf, Vector3(0.0, 5.4, 0.0), 2.4, 4.4, 9, rng, Color(1.0, 0.98, 0.90), 0.50)
		return

	var limbs: Array = [
		Vector3(1.9, 5.2, 0.9),
		Vector3(-2.0, 4.9, 0.8),
		Vector3(1.1, 5.5, -1.8),
		Vector3(-1.3, 5.0, -1.6),
		Vector3(0.0, 6.6, 0.0)
	]
	for i in range(limbs.size()):
		var tip: Vector3 = limbs[i] as Vector3
		_add_tapered_limb(st_bark, Vector3(-0.04, 2.6, 0.04), tip, 0.16, 0.06, 4, 0.84, 0.98, Vector3(0.0, 0.22, 0.0))
		_add_leaf_cluster(st_leaf, tip, 1.55, 2.35 if lod == 0 else 2.85, 14 if lod == 0 else 7, rng, Color(1.0, 0.98, 0.90), 0.82)
	_add_leaf_cluster(st_leaf, Vector3(0.1, 6.2, -0.1), 1.85, 2.55 if lod == 0 else 3.1, 14 if lod == 0 else 6, rng, Color(1.0, 1.0, 0.92), 0.94)
