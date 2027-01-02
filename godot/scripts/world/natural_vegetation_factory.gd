class_name NaturalVegetationFactory
extends RefCounted

## AFTERLANE Phase 9 — Dense Multi-Layer Natural Vegetation & Ground-Detail Factory
## Built for Godot 4.4.1 gl_compatibility (ES 3.0) on Redmi Note 7 Pro / Adreno 612:
## - Bushes (leafy crossed shrub sprays, NOT puff spheres)
## - Ferns (arched pinnate frond clumps with alpha-scissor cutout texture)
## - Grass tufts (crossed tapered wild grass blades with root AO & wind sway)
## - Wildflower patches (grass blades + white/gold/lavender/coral blossoms)
## - Boulders & rock outcrops (displaced granite/limestone with moss-top vertex color)
## - Fallen mossy logs (bark log + stub branches for forest floor realism)
## - Forest-floor litter patches (moss & fallen leaf decals breaking flat ground)

var bush_mesh: ArrayMesh
var fern_mesh: ArrayMesh
var grass_tuft_mesh: ArrayMesh
var wildflower_mesh: ArrayMesh
var rock_boulder_mesh: ArrayMesh
var rock_outcrop_mesh: ArrayMesh
var fallen_log_mesh: ArrayMesh
var forest_litter_mesh: ArrayMesh

var mat_rock: StandardMaterial3D
var mat_log: StandardMaterial3D
var _sway_shaders: Array[ShaderMaterial] = []

func _init(bark_mat: Material = null) -> void:
	var sway_shader := Shader.new()
	sway_shader.code = _get_ground_sway_shader_code()

	var bush_tex: ImageTexture = _make_bush_tex(7103)
	var fern_tex: ImageTexture = _make_fern_tex(7207)
	var grass_tex: ImageTexture = _make_grass_tex(7309, false)
	var flower_tex: ImageTexture = _make_grass_tex(7411, true)
	var litter_tex: ImageTexture = _make_litter_tex(7517)
	var rock_tex: ImageTexture = _make_rock_tex(7621)

	var mat_bush := _make_ground_mat(sway_shader, bush_tex, 0.42, 0.10, Color(0.24, 0.44, 0.16))
	var mat_fern := _make_ground_mat(sway_shader, fern_tex, 0.40, 0.14, Color(0.28, 0.50, 0.18))
	var mat_grass := _make_ground_mat(sway_shader, grass_tex, 0.40, 0.20, Color(0.32, 0.52, 0.18))
	var mat_flower := _make_ground_mat(sway_shader, flower_tex, 0.40, 0.20, Color(0.38, 0.52, 0.22))
	var mat_litter := _make_litter_mat(litter_tex)

	_sway_shaders = [mat_bush, mat_fern, mat_grass, mat_flower]

	mat_rock = StandardMaterial3D.new()
	mat_rock.albedo_texture = rock_tex
	mat_rock.vertex_color_use_as_albedo = true
	mat_rock.roughness = 0.91
	mat_rock.metallic = 0.02

	if bark_mat is StandardMaterial3D:
		mat_log = bark_mat as StandardMaterial3D
	else:
		mat_log = StandardMaterial3D.new()
		mat_log.albedo_color = Color(0.28, 0.21, 0.14)
		mat_log.roughness = 0.94

	bush_mesh = _build_bush_mesh(mat_bush)
	fern_mesh = _build_fern_mesh(mat_fern)
	grass_tuft_mesh = _build_grass_tuft_mesh(mat_grass, 0.92, 0.72)
	wildflower_mesh = _build_grass_tuft_mesh(mat_flower, 1.02, 0.80)
	rock_boulder_mesh = _build_rock_mesh(mat_rock, 1.0, 0.74, 8111, 2)
	rock_outcrop_mesh = _build_rock_mesh(mat_rock, 2.2, 1.15, 8221, 3)
	fallen_log_mesh = _build_fallen_log_mesh(mat_log)
	forest_litter_mesh = _build_litter_mesh(mat_litter)

func apply_wind(strength: float, dir_xz: Vector2) -> void:
	var d: Vector2 = dir_xz.normalized() if dir_xz.length_squared() > 0.001 else Vector2(0.85, 0.52).normalized()
	for sm in _sway_shaders:
		sm.set_shader_parameter("wind_strength", clampf(strength, 0.05, 1.35))
		sm.set_shader_parameter("wind_dir", Vector3(d.x, 0.0, d.y))

func apply_day_factor(day_f: float) -> void:
	var bl: float = lerpf(0.04, 0.34, clampf(day_f, 0.0, 1.0))
	for sm in _sway_shaders:
		sm.set_shader_parameter("backlight_amount", bl)

func _make_ground_mat(shader: Shader, tex: ImageTexture, scissor: float, sway_amp: float, bl_col: Color) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = shader
	sm.set_shader_parameter("plant_tex", tex)
	sm.set_shader_parameter("alpha_cut", scissor)
	sm.set_shader_parameter("sway_amp", sway_amp)
	sm.set_shader_parameter("wind_strength", 0.28)
	sm.set_shader_parameter("wind_dir", Vector3(0.85, 0.0, 0.52))
	sm.set_shader_parameter("backlight_col", bl_col)
	sm.set_shader_parameter("backlight_amount", 0.30)
	return sm

func _make_litter_mat(tex: ImageTexture) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;

uniform sampler2D litter_tex : source_color, filter_linear_mipmap, repeat_disable;

void fragment() {
	vec4 tex = texture(litter_tex, UV);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.40;
	ALBEDO = tex.rgb * COLOR.rgb;
	ROUGHNESS = 0.94;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("litter_tex", tex)
	return sm

func _get_ground_sway_shader_code() -> String:
	return """shader_type spatial;
render_mode cull_disabled;

uniform sampler2D plant_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float alpha_cut : hint_range(0.1, 0.9) = 0.40;
uniform float sway_amp : hint_range(0.0, 0.4) = 0.16;
uniform float wind_strength : hint_range(0.0, 1.5) = 0.28;
uniform vec3 wind_dir = vec3(0.85, 0.0, 0.52);
uniform vec3 backlight_col : source_color = vec3(0.30, 0.50, 0.18);
uniform float backlight_amount : hint_range(0.0, 1.0) = 0.30;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = COLOR.a;
	float phase = world_pos.x * 0.55 + world_pos.z * 0.49;
	float wave = sin(TIME * 2.1 + phase) * 0.72 + sin(TIME * 3.8 + phase * 1.9) * 0.28;
	VERTEX += wind_dir * (wave * sway_amp * wind_strength * w);
}

void fragment() {
	vec4 tex = texture(plant_tex, UV);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ALBEDO = tex.rgb * COLOR.rgb;
	ROUGHNESS = 0.78;
	SPECULAR = 0.14;
	BACKLIGHT = backlight_col * backlight_amount;
}
"""

# =========================================================================
# PROCEDURAL TEXTURES (128 x 128)
# =========================================================================

func _make_bush_tex(seed_val: int) -> ImageTexture:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.14, 0.30, 0.12, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	# Woody twigs at base
	for i in range(4):
		var tx: float = lerpf(40.0, 88.0, float(i) / 3.0)
		for step in range(40):
			var t: float = float(step) / 39.0
			var px: int = clampi(int(round(lerpf(64.0, tx, t))), 0, sz - 1)
			var py: int = clampi(int(round(lerpf(124.0, 56.0, t))), 0, sz - 1)
			img.set_pixel(px, py, Color(0.24, 0.18, 0.11, 1.0))
			if px + 1 < sz:
				img.set_pixel(px + 1, py, Color(0.20, 0.15, 0.09, 1.0))
	# Dense overlapping leafy shrub sprays
	for _i in range(42):
		var ang: float = rng.randf_range(-PI * 0.95, -0.05)
		var dist: float = rng.randf_range(8.0, 48.0)
		var cx: float = 64.0 + cos(ang) * dist * 1.08
		var cy: float = 114.0 + sin(ang) * dist * 1.72
		var len_px: float = rng.randf_range(12.0, 21.0)
		var wid_px: float = rng.randf_range(7.0, 12.0)
		var dark_c := Color(0.13, 0.33, 0.12)
		var light_c := Color(0.30, 0.56, 0.19)
		var ca: float = cos(ang)
		var sa: float = sin(ang)
		var br: int = int(ceil(len_px)) + 2
		for py in range(maxi(0, int(cy) - br), mini(sz, int(cy) + br)):
			for px in range(maxi(0, int(cx) - br), mini(sz, int(cx) + br)):
				var dx: float = float(px) - cx
				var dy: float = float(py) - cy
				var u: float = (dx * ca + dy * sa) / len_px
				var v: float = (-dx * sa + dy * ca) / wid_px
				if u >= 0.0 and u <= 1.0:
					if absf(v) <= sin(u * PI) * 0.95:
						var c: Color = dark_c.lerp(light_c, clampf(u * 0.72 + (1.0 - float(py) / 128.0) * 0.45, 0.0, 1.0))
						c.a = 1.0
						img.set_pixel(px, py, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _make_fern_tex(seed_val: int) -> ImageTexture:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.15, 0.38, 0.14, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	# Central rachis stem
	for py in range(14, 124):
		var t: float = float(124 - py) / 110.0
		var sway: float = sin(t * 2.2) * 3.0
		var sx: int = clampi(int(round(64.0 + sway)), 0, sz - 1)
		img.set_pixel(sx, py, Color(0.18, 0.36, 0.11, 1.0))
		if sx + 1 < sz and t < 0.7:
			img.set_pixel(sx + 1, py, Color(0.16, 0.32, 0.10, 1.0))
	# Pinnate side leaflets tapering gracefully toward the tip
	var pairs: int = 14
	for i in range(pairs):
		var t: float = float(i) / float(pairs - 1)
		var py: float = lerpf(114.0, 22.0, t)
		var sway: float = sin(t * 2.2) * 3.0
		var len_p: float = sin(clampf(t * 0.85 + 0.15, 0.0, 1.0) * PI) * 44.0 + 7.0
		var wid_p: float = lerpf(5.2, 2.2, t)
		for side in [-1.0, 1.0]:
			var ang: float = (0.0 if side > 0.0 else PI) - side * lerpf(0.26, 0.58, t)
			var ca: float = cos(ang)
			var sa: float = sin(ang)
			var x0: int = maxi(0, int(64.0 + sway - len_p - 4.0))
			var x1: int = mini(sz - 1, int(64.0 + sway + len_p + 4.0))
			var y0: int = maxi(0, int(py - wid_p * 2.6))
			var y1: int = mini(sz - 1, int(py + wid_p * 2.6))
			for yy in range(y0, y1 + 1):
				for xx in range(x0, x1 + 1):
					var dx: float = float(xx) - (64.0 + sway)
					var dy: float = float(yy) - py
					var u: float = (dx * ca + dy * sa) / len_p
					var v: float = (-dx * sa + dy * ca) / wid_p
					if u >= 0.0 and u <= 1.0 and absf(v) <= (1.0 - u * 0.72) * (1.0 + sin(u * 14.0) * 0.15):
						var dark_c := Color(0.14, 0.36, 0.12)
						var light_c := Color(0.35, 0.65, 0.21)
						var c: Color = dark_c.lerp(light_c, clampf(u * 0.6 + t * 0.4 + rng.randf_range(-0.04, 0.04), 0.0, 1.0))
						c.a = 1.0
						img.set_pixel(xx, yy, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _make_grass_tex(seed_val: int, with_flowers: bool) -> ImageTexture:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.20, 0.44, 0.15, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var blade_count: int = 18
	for bi in range(blade_count):
		var bx: float = lerpf(10.0, 118.0, float(bi) / float(blade_count - 1)) + rng.randf_range(-4.0, 4.0)
		var bh: float = rng.randf_range(58.0, 108.0)
		var lean: float = rng.randf_range(-22.0, 22.0)
		var base_w: float = rng.randf_range(3.2, 5.2)
		var dark_g := Color(0.15, 0.34, 0.11).lerp(Color(0.22, 0.42, 0.14), rng.randf())
		var tip_g := Color(0.42, 0.68, 0.22).lerp(Color(0.56, 0.72, 0.24), rng.randf())
		for py_i in range(int(bh)):
			var t: float = float(py_i) / bh
			var py: int = 127 - py_i
			if py < 0:
				break
			var cx: float = bx + lean * (t * t)
			var hw: float = base_w * (1.0 - t * 0.92)
			for dx in range(-int(ceil(hw)), int(ceil(hw)) + 1):
				var px: int = int(round(cx)) + dx
				if px >= 0 and px < sz:
					var c: Color = dark_g.lerp(tip_g, t)
					c.a = 1.0
					img.set_pixel(px, py, c)
		if with_flowers and bi % 3 == 0:
			var fx: float = clampf(bx + lean, 12.0, 116.0)
			var fy: float = clampf(127.0 - bh, 12.0, 62.0)
			var palettes: Array[Color] = [
				Color(0.98, 0.97, 0.88),
				Color(0.98, 0.80, 0.20),
				Color(0.76, 0.62, 0.96),
				Color(0.96, 0.48, 0.56)
			]
			var pc: Color = palettes[rng.randi_range(0, palettes.size() - 1)]
			var petals: int = 5
			for p in range(petals):
				var pa: float = (float(p) / float(petals)) * TAU
				var pcx: float = fx + cos(pa) * 4.5
				var pcy: float = fy + sin(pa) * 4.5
				for dy in range(-4, 5):
					for dx in range(-4, 5):
						if dx * dx + dy * dy <= 14:
							var px2: int = int(round(pcx)) + dx
							var py2: int = int(round(pcy)) + dy
							if px2 >= 0 and px2 < sz and py2 >= 0 and py2 < sz:
								img.set_pixel(px2, py2, Color(pc.r, pc.g, pc.b, 1.0))
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					if dx * dx + dy * dy <= 5:
						var px3: int = int(round(fx)) + dx
						var py3: int = int(round(fy)) + dy
						if px3 >= 0 and px3 < sz and py3 >= 0 and py3 < sz:
							img.set_pixel(px3, py3, Color(0.96, 0.72, 0.14, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _make_litter_tex(seed_val: int) -> ImageTexture:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.24, 0.22, 0.13, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	# Organic moss & fallen-leaf cluster patch
	for _i in range(64):
		var ang: float = rng.randf_range(0.0, TAU)
		var rad: float = sqrt(rng.randf()) * 46.0
		var cx: float = 64.0 + cos(ang) * rad
		var cy: float = 64.0 + sin(ang) * rad
		var r_p: float = rng.randf_range(4.0, 10.0)
		var is_leaf: bool = rng.randf() < 0.48
		var col: Color = (Color(0.42, 0.31, 0.16) if rng.randf() < 0.5 else Color(0.32, 0.23, 0.12)) if is_leaf else Color(0.20, 0.36, 0.14)
		for dy in range(-int(ceil(r_p)), int(ceil(r_p)) + 1):
			for dx in range(-int(ceil(r_p)), int(ceil(r_p)) + 1):
				var px: int = int(round(cx)) + dx
				var py: int = int(round(cy)) + dy
				if px >= 0 and px < sz and py >= 0 and py < sz and dx * dx + dy * dy <= r_p * r_p:
					img.set_pixel(px, py, Color(col.r, col.g, col.b, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _make_rock_tex(seed_val: int) -> ImageTexture:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for y in range(sz):
		for x in range(sz):
			var strata: float = 0.5 + 0.5 * sin(float(y) * 0.22 + sin(float(x) * 0.11) * 2.1)
			var grit: float = rng.randf_range(-0.08, 0.08)
			var v: float = clampf(0.46 + strata * 0.20 + grit, 0.26, 0.78)
			img.set_pixel(x, y, Color(v * 0.98, v, v * 0.96))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# =========================================================================
# MESH BUILDERS
# =========================================================================

func _add_crossed_card(st: SurfaceTool, yaw: float, tilt: float, w: float, h: float, base_y: float, offset: Vector3, sway_top: float, col_base: Color, col_tip: Color) -> void:
	var b := Basis.from_euler(Vector3(tilt, yaw, 0.0))
	var hw: float = w * 0.5
	var p0: Vector3 = offset + Vector3(0.0, base_y, 0.0) + b * Vector3(-hw, 0.0, 0.0)
	var p1: Vector3 = offset + Vector3(0.0, base_y, 0.0) + b * Vector3(hw, 0.0, 0.0)
	var p2: Vector3 = offset + Vector3(0.0, base_y, 0.0) + b * Vector3(hw, h, 0.0)
	var p3: Vector3 = offset + Vector3(0.0, base_y, 0.0) + b * Vector3(-hw, h, 0.0)
	var n: Vector3 = (b * Vector3(0.0, 0.45, 0.89)).normalized()
	var cb := Color(col_base.r, col_base.g, col_base.b, 0.04)
	var ct := Color(col_tip.r, col_tip.g, col_tip.b, sway_top)
	st.set_normal(n); st.set_color(cb); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p0)
	st.set_normal(n); st.set_color(cb); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p1)
	st.set_normal(n); st.set_color(ct); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p2)
	st.set_normal(n); st.set_color(cb); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p0)
	st.set_normal(n); st.set_color(ct); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p2)
	st.set_normal(n); st.set_color(ct); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p3)

func _build_bush_mesh(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(5):
		var yaw: float = float(i) * (TAU / 5.0)
		var tilt: float = -0.22 + (0.14 if i % 2 == 0 else -0.06)
		var off := Vector3(cos(yaw) * 0.22, 0.0, sin(yaw) * 0.22)
		_add_crossed_card(st, yaw, tilt, 1.75, 1.25, -0.08, off, 0.72, Color(0.76, 0.80, 0.74), Color(1.0, 1.0, 0.94))
	_add_crossed_card(st, 0.6, -0.78, 1.55, 1.35, 0.05, Vector3(0.0, 0.1, 0.0), 0.85, Color(0.84, 0.88, 0.82), Color(1.0, 1.0, 0.94))
	var out := ArrayMesh.new()
	st.commit(out)
	out.surface_set_material(0, mat)
	return out

func _build_fern_mesh(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fronds: int = 7
	for i in range(fronds):
		var yaw: float = (float(i) / float(fronds)) * TAU + (0.18 if i % 2 == 0 else -0.14)
		var tilt: float = 0.72 + (0.18 if i % 2 == 0 else -0.06)
		var off := Vector3(sin(yaw) * 0.08, 0.0, cos(yaw) * 0.08)
		_add_crossed_card(st, yaw, tilt, 0.78, 1.22, -0.04, off, 0.90, Color(0.76, 0.82, 0.74), Color(1.0, 1.0, 0.92))
	var out := ArrayMesh.new()
	st.commit(out)
	out.surface_set_material(0, mat)
	return out

func _build_grass_tuft_mesh(mat: Material, w: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(3):
		var yaw: float = float(i) * (PI / 3.0)
		_add_crossed_card(st, yaw, 0.0, w, h, -0.04, Vector3.ZERO, 1.0, Color(0.72, 0.76, 0.68), Color(1.0, 1.0, 0.94))
	var out := ArrayMesh.new()
	st.commit(out)
	out.surface_set_material(0, mat)
	return out

func _build_rock_mesh(mat: Material, rad_xz: float, rad_y: float, seed_val: int, subdiv_rings: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = 4 + subdiv_rings
	var segs: int = 9 + subdiv_rings * 2
	var pts: Array = []
	for r in range(rings + 1):
		var phi: float = (float(r) / float(rings)) * PI
		var row: Array[Vector3] = []
		for s in range(segs + 1):
			var theta: float = (float(s) / float(segs)) * TAU
			var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
			var n: float = NaturalNoise.fbm_2d(dir.x * 2.1 + dir.y * 1.3 + float(seed_val) * 0.01, dir.z * 2.1 - dir.y * 0.9, 3, seed_val)
			var disp: float = 0.72 + n * 0.56
			var p := Vector3(dir.x * rad_xz * disp, dir.y * rad_y * disp, dir.z * rad_xz * disp)
			# Flatten underside slightly so boulders seat securely into slopes
			if p.y < -rad_y * 0.35:
				p.y = -rad_y * 0.35 + (p.y + rad_y * 0.35) * 0.25
			row.append(p)
		pts.append(row)

	for r in range(rings):
		var row0: Array = pts[r] as Array
		var row1: Array = pts[r + 1] as Array
		for s in range(segs):
			var p00: Vector3 = row0[s] as Vector3
			var p10: Vector3 = row0[s + 1] as Vector3
			var p11: Vector3 = row1[s + 1] as Vector3
			var p01: Vector3 = row1[s] as Vector3
			var c_top := _rock_vert_col(p00, rad_y)
			var c_10 := _rock_vert_col(p10, rad_y)
			var c_11 := _rock_vert_col(p11, rad_y)
			var c_01 := _rock_vert_col(p01, rad_y)
			var u0: float = float(s) / float(segs)
			var u1: float = float(s + 1) / float(segs)
			var v0: float = float(r) / float(rings)
			var v1: float = float(r + 1) / float(rings)
			st.set_color(c_top); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_color(c_10);  st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_color(c_11);  st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_color(c_top); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_color(c_11);  st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_color(c_01);  st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)

	st.generate_normals()
	var out := ArrayMesh.new()
	st.commit(out)
	out.surface_set_material(0, mat)
	return out

func _rock_vert_col(p: Vector3, rad_y: float) -> Color:
	var h_t: float = clampf((p.y + rad_y * 0.35) / maxf(rad_y * 1.4, 0.2), 0.0, 1.0)
	var base_stone := Color(0.54, 0.56, 0.53)
	var moss_top := Color(0.32, 0.48, 0.24)
	var dark_crevice := Color(0.32, 0.34, 0.32)
	var c: Color = dark_crevice.lerp(base_stone, clampf(h_t * 1.4, 0.0, 1.0))
	if h_t > 0.62:
		c = c.lerp(moss_top, clampf((h_t - 0.62) * 1.8, 0.0, 0.68))
	return c

func _build_fallen_log_mesh(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.22
	cyl.bottom_radius = 0.30
	cyl.height = 4.2
	cyl.radial_segments = 7
	cyl.rings = 2
	st.append_from(cyl, 0, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.0, 0.14, 0.0)))
	var stub := CylinderMesh.new()
	stub.top_radius = 0.05
	stub.bottom_radius = 0.10
	stub.height = 0.95
	stub.radial_segments = 5
	st.append_from(stub, 0, Transform3D(Basis.from_euler(Vector3(0.45, 0.3, 0.55)), Vector3(0.8, 0.38, 0.22)))
	st.generate_normals()
	var out := ArrayMesh.new()
	st.commit(out)
	out.surface_set_material(0, mat)
	return out

func _build_litter_mesh(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s: float = 1.9
	st.set_normal(Vector3.UP); st.set_color(Color.WHITE); st.set_uv(Vector2(0, 0)); st.add_vertex(Vector3(-s, 0.03, -s))
	st.set_normal(Vector3.UP); st.set_color(Color.WHITE); st.set_uv(Vector2(1, 0)); st.add_vertex(Vector3(s, 0.03, -s))
	st.set_normal(Vector3.UP); st.set_color(Color.WHITE); st.set_uv(Vector2(1, 1)); st.add_vertex(Vector3(s, 0.03, s))
	st.set_normal(Vector3.UP); st.set_color(Color.WHITE); st.set_uv(Vector2(0, 0)); st.add_vertex(Vector3(-s, 0.03, -s))
	st.set_normal(Vector3.UP); st.set_color(Color.WHITE); st.set_uv(Vector2(1, 1)); st.add_vertex(Vector3(s, 0.03, s))
	st.set_normal(Vector3.UP); st.set_color(Color.WHITE); st.set_uv(Vector2(0, 1)); st.add_vertex(Vector3(-s, 0.03, s))
	var out := ArrayMesh.new()
	st.commit(out)
	out.surface_set_material(0, mat)
	return out
