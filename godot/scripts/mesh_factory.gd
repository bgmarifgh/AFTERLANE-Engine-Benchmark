class_name MeshFactory
extends RefCounted

## Builds E1/E2 grounded environment meshes and shared GL Compatibility / ES 3.0 PBR materials.
## All triangles use Godot 4 CW front-face orientation enforced mathematically by _add_tri_uv().

const TEX_DIR: String = "res://assets/environment/textures/"

static func make_matte_vertex_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.96
	mat.metallic = 0.0
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return mat

static func make_unshaded_color_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat

static func load_tex(file_name: String) -> Texture2D:
	var path: String = TEX_DIR + file_name
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path) as Texture2D
	return null

static func make_terrain_shader_material() -> Material:
	var sh_path: String = "res://shaders/terrain_e1.gdshader"
	if not ResourceLoader.exists(sh_path):
		return make_matte_vertex_material()
	var mat := ShaderMaterial.new()
	mat.shader = ResourceLoader.load(sh_path) as Shader
	var t_grass := load_tex("grass_albedo.jpg")
	var t_forest := load_tex("forest_albedo.jpg")
	var t_dirt := load_tex("dirt_albedo.jpg")
	var t_road := load_tex("road_albedo.jpg")
	var t_rock := load_tex("rock_albedo.jpg")
	var t_grass_n := load_tex("grass_normal.jpg")
	var t_road_n := load_tex("road_normal.jpg")
	if t_grass != null:
		mat.set_shader_parameter("grass_tex", t_grass)
	if t_forest != null:
		mat.set_shader_parameter("forest_tex", t_forest)
	if t_dirt != null:
		mat.set_shader_parameter("dirt_tex", t_dirt)
	if t_road != null:
		mat.set_shader_parameter("road_tex", t_road)
	if t_rock != null:
		mat.set_shader_parameter("rock_tex", t_rock)
	if t_grass_n != null:
		mat.set_shader_parameter("grass_normal_tex", t_grass_n)
	if t_road_n != null:
		mat.set_shader_parameter("road_normal_tex", t_road_n)
	mat.set_shader_parameter("road_center_z", WorldLayout.ROAD_CENTER_Z)
	mat.set_shader_parameter("road_half_width", WorldLayout.ROAD_HALF_WIDTH)
	return mat

static func make_pbr_material(
	albedo_file: String,
	normal_file: String = "",
	roughness_val: float = 0.90,
	uv_scale: float = 1.0,
	normal_scale: float = 0.85,
	metallic_val: float = 0.0,
	orm_file: String = ""
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var a_tex := load_tex(albedo_file)
	if a_tex != null:
		mat.albedo_texture = a_tex
	if normal_file != "":
		var n_tex := load_tex(normal_file)
		if n_tex != null:
			mat.normal_enabled = true
			mat.normal_texture = n_tex
			mat.normal_scale = normal_scale
	if orm_file != "":
		var o_tex := load_tex(orm_file)
		if o_tex != null:
			mat.orm_texture = o_tex
			mat.ao_enabled = true
			mat.ao_light_affect = 0.45
			mat.roughness = 1.0
			mat.metallic = 1.0
	else:
		mat.roughness = roughness_val
		mat.metallic = metallic_val
	mat.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX if orm_file != "" else BaseMaterial3D.SPECULAR_DISABLED
	return mat

static func make_foliage_material(albedo_file: String, scissor_threshold: float = 0.42) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var tex := load_tex(albedo_file)
	if tex != null:
		mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = scissor_threshold
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.92
	mat.metallic = 0.0
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return mat

static func make_wind_foliage_material(
	albedo_file: String,
	scissor_threshold: float = 0.42,
	sway_amp: float = 0.14,
	ref_height: float = 4.0
) -> Material:
	var sh_path := "res://shaders/foliage_wind_e5.gdshader"
	if not ResourceLoader.exists(sh_path):
		return make_foliage_material(albedo_file, scissor_threshold)
	var mat := ShaderMaterial.new()
	mat.shader = ResourceLoader.load(sh_path) as Shader
	var tex := load_tex(albedo_file)
	if tex != null:
		mat.set_shader_parameter("albedo_tex", tex)
	mat.set_shader_parameter("alpha_scissor_threshold", scissor_threshold)
	mat.set_shader_parameter("sway_amp", sway_amp)
	mat.set_shader_parameter("ref_height", ref_height)
	mat.set_shader_parameter("use_scissor", 1.0)
	return mat

static func make_wind_bark_material(
	albedo_file: String,
	normal_file: String,
	tint: Color = Color.WHITE,
	normal_scale: float = 0.90,
	sway_amp: float = 0.14,
	ref_height: float = 6.5,
	orm_file: String = "bark_orm.png"
) -> Material:
	var sh_path := "res://shaders/bark_wind_e5.gdshader"
	if not ResourceLoader.exists(sh_path):
		var fallback := make_pbr_material(albedo_file, normal_file, 0.94, 1.0, normal_scale, 0.0, orm_file)
		fallback.albedo_color = tint
		return fallback
	var mat := ShaderMaterial.new()
	mat.shader = ResourceLoader.load(sh_path) as Shader
	var a_tex := load_tex(albedo_file)
	if a_tex != null:
		mat.set_shader_parameter("albedo_tex", a_tex)
	var n_tex := load_tex(normal_file)
	if n_tex != null:
		mat.set_shader_parameter("normal_tex", n_tex)
	if orm_file != "":
		var o_tex := load_tex(orm_file)
		if o_tex != null:
			mat.set_shader_parameter("orm_tex", o_tex)
			mat.set_shader_parameter("use_orm", 1.0)
	mat.set_shader_parameter("normal_scale", normal_scale)
	mat.set_shader_parameter("tint_color", tint)
	mat.set_shader_parameter("sway_amp", sway_amp)
	mat.set_shader_parameter("ref_height", ref_height)
	return mat

static func _add_tri_uv(
	st: SurfaceTool,
	a: Vector3, ua: Vector2,
	b: Vector3, ub: Vector2,
	c: Vector3, uc: Vector2,
	out_dir: Vector3,
	color: Color
) -> void:
	var n: Vector3 = (c - a).cross(b - a)
	var v1: Vector3 = b
	var u1: Vector2 = ub
	var v2: Vector3 = c
	var u2: Vector2 = uc
	if n.dot(out_dir) < 0.0:
		v1 = c
		u1 = uc
		v2 = b
		u2 = ub
		n = (v2 - a).cross(v1 - a)
	var norm: Vector3 = n.normalized() if n.length_squared() > 0.0000001 else out_dir.normalized()
	st.set_color(color)
	st.set_normal(norm)
	st.set_uv(ua)
	st.add_vertex(a)
	st.set_color(color)
	st.set_normal(norm)
	st.set_uv(u1)
	st.add_vertex(v1)
	st.set_color(color)
	st.set_normal(norm)
	st.set_uv(u2)
	st.add_vertex(v2)

static func _add_tri_vcols(
	st: SurfaceTool,
	a: Vector3, ua: Vector2, ca: Color,
	b: Vector3, ub: Vector2, cb: Color,
	c: Vector3, uc: Vector2, cc: Color,
	out_dir: Vector3
) -> void:
	var n: Vector3 = (c - a).cross(b - a)
	var v1: Vector3 = b
	var u1: Vector2 = ub
	var c1: Color = cb
	var v2: Vector3 = c
	var u2: Vector2 = uc
	var c2: Color = cc
	if n.dot(out_dir) < 0.0:
		v1 = c; u1 = uc; c1 = cc
		v2 = b; u2 = ub; c2 = cb
		n = (v2 - a).cross(v1 - a)
	var norm: Vector3 = n.normalized() if n.length_squared() > 0.0000001 else out_dir.normalized()
	st.set_color(ca); st.set_normal(norm); st.set_uv(ua); st.add_vertex(a)
	st.set_color(c1); st.set_normal(norm); st.set_uv(u1); st.add_vertex(v1)
	st.set_color(c2); st.set_normal(norm); st.set_uv(u2); st.add_vertex(v2)

static func _add_box(st: SurfaceTool, center: Vector3, size: Vector3, color: Color, uv_tile: float = 2.4) -> void:
	var h: Vector3 = size * 0.5
	var p000 := center + Vector3(-h.x, -h.y, -h.z)
	var p100 := center + Vector3( h.x, -h.y, -h.z)
	var p010 := center + Vector3(-h.x,  h.y, -h.z)
	var p110 := center + Vector3( h.x,  h.y, -h.z)
	var p001 := center + Vector3(-h.x, -h.y,  h.z)
	var p101 := center + Vector3( h.x, -h.y,  h.z)
	var p011 := center + Vector3(-h.x,  h.y,  h.z)
	var p111 := center + Vector3( h.x,  h.y,  h.z)

	var ux: float = size.x / uv_tile
	var uy: float = size.y / uv_tile
	var uz: float = size.z / uv_tile
	var u00 := Vector2(0.0, 0.0)
	var u10_x := Vector2(ux, 0.0); var u01_z := Vector2(0.0, uz); var u11_xz := Vector2(ux, uz)
	var u01_y := Vector2(0.0, uy); var u11_xy := Vector2(ux, uy)
	var u10_z := Vector2(uz, 0.0); var u11_zy := Vector2(uz, uy)

	# +Y top
	_add_tri_uv(st, p010, u00, p110, u10_x, p111, u11_xz, Vector3.UP, color.lightened(0.04))
	_add_tri_uv(st, p010, u00, p111, u11_xz, p011, u01_z, Vector3.UP, color.lightened(0.04))
	# -Y bottom
	_add_tri_uv(st, p000, u00, p101, u11_xz, p100, u10_x, Vector3.DOWN, color.darkened(0.16))
	_add_tri_uv(st, p000, u00, p001, u01_z, p101, u11_xz, Vector3.DOWN, color.darkened(0.16))
	# +Z front
	_add_tri_uv(st, p011, u00, p111, u10_x, p101, u11_xy, Vector3.BACK, color)
	_add_tri_uv(st, p011, u00, p101, u11_xy, p001, u01_y, Vector3.BACK, color)
	# -Z back
	_add_tri_uv(st, p110, u00, p010, u10_x, p000, u11_xy, Vector3.FORWARD, color.darkened(0.04))
	_add_tri_uv(st, p110, u00, p000, u11_xy, p100, u01_y, Vector3.FORWARD, color.darkened(0.04))
	# +X right
	_add_tri_uv(st, p111, u00, p110, u10_z, p100, u11_zy, Vector3.RIGHT, color.darkened(0.04))
	_add_tri_uv(st, p111, u00, p100, u11_zy, p101, u01_y, Vector3.RIGHT, color.darkened(0.04))
	# -X left
	_add_tri_uv(st, p010, u00, p011, u10_z, p001, u11_zy, Vector3.LEFT, color)
	_add_tri_uv(st, p010, u00, p001, u11_zy, p000, u01_y, Vector3.LEFT, color)

static func _add_bark_segment(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	r0: float,
	r1: float,
	sides: int,
	v0: float,
	v1: float
) -> void:
	var axis: Vector3 = (p1 - p0).normalized()
	var ref: Vector3 = Vector3.RIGHT if absf(axis.x) < 0.85 else Vector3.BACK
	var u_vec: Vector3 = axis.cross(ref).normalized()
	var w_vec: Vector3 = axis.cross(u_vec).normalized()
	var step: float = TAU / float(sides)
	for i in range(sides):
		var a0: float = float(i) * step
		var a1: float = float(i + 1) * step
		var u0: float = float(i) / float(sides)
		var u1: float = float(i + 1) / float(sides)
		var d0: Vector3 = u_vec * cos(a0) + w_vec * sin(a0)
		var d1: Vector3 = u_vec * cos(a1) + w_vec * sin(a1)
		var b0: Vector3 = p0 + d0 * r0
		var b1: Vector3 = p0 + d1 * r0
		var t0: Vector3 = p1 + d0 * r1
		var t1: Vector3 = p1 + d1 * r1
		var out_d: Vector3 = (d0 + d1).normalized()
		_add_tri_uv(st, t0, Vector2(u0, v1), t1, Vector2(u1, v1), b1, Vector2(u1, v0), out_d, Color.WHITE)
		_add_tri_uv(st, t0, Vector2(u0, v1), b1, Vector2(u1, v0), b0, Vector2(u0, v0), out_d, Color.WHITE)

static func _add_bough_card(
	st: SurfaceTool,
	center: Vector3,
	yaw: float,
	tilt_x: float,
	width: float,
	height: float,
	arch: float,
	col_bot: Color,
	col_top: Color
) -> void:
	# Slightly arched 2-segment quad so silhouette holds nicely from oblique & overhead angles
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt_x)
	var hw: float = width * 0.5
	var hh: float = height * 0.5
	var bl := center + basis * Vector3(-hw, -hh, arch * 0.4)
	var br := center + basis * Vector3( hw, -hh, arch * 0.4)
	var ml := center + basis * Vector3(-hw,  0.0, -arch)
	var mr := center + basis * Vector3( hw,  0.0, -arch)
	var tl := center + basis * Vector3(-hw,  hh, arch * 0.65)
	var tr := center + basis * Vector3( hw,  hh, arch * 0.65)
	var col_mid := col_bot.lerp(col_top, 0.5)
	var fwd: Vector3 = (basis * Vector3.BACK).normalized()
	_add_tri_vcols(st, ml, Vector2(0.0, 0.5), col_mid, mr, Vector2(1.0, 0.5), col_mid, br, Vector2(1.0, 1.0), col_bot, fwd)
	_add_tri_vcols(st, ml, Vector2(0.0, 0.5), col_mid, br, Vector2(1.0, 1.0), col_bot, bl, Vector2(0.0, 1.0), col_bot, fwd)
	_add_tri_vcols(st, tl, Vector2(0.0, 0.0), col_top, tr, Vector2(1.0, 0.0), col_top, mr, Vector2(1.0, 0.5), col_mid, fwd)
	_add_tri_vcols(st, tl, Vector2(0.0, 0.0), col_top, mr, Vector2(1.0, 0.5), col_mid, ml, Vector2(0.0, 0.5), col_mid, fwd)

static func _add_conifer_tier_disc(
	st: SurfaceTool,
	y_center: float,
	radius: float,
	droop: float,
	bough_count: int,
	yaw_offset: float,
	col_inner: Color,
	col_outer: Color
) -> void:
	# Angled bough cards radiating around trunk (real spruce/pine silhouette — zero cone primitives!)
	var step: float = TAU / float(bough_count)
	for i in range(bough_count):
		var a: float = yaw_offset + float(i) * step
		var dir := Vector3(cos(a), 0.0, sin(a))
		var tan_v := Vector3(-sin(a), 0.0, cos(a))
		var hw: float = radius * 0.72
		var inner_l := Vector3(0.0, y_center + droop * 0.45, 0.0) - tan_v * (hw * 0.52)
		var inner_r := Vector3(0.0, y_center + droop * 0.45, 0.0) + tan_v * (hw * 0.52)
		var tip_l := dir * (radius * 1.12) + Vector3(0.0, y_center - droop, 0.0) - tan_v * hw
		var tip_r := dir * (radius * 1.12) + Vector3(0.0, y_center - droop, 0.0) + tan_v * hw
		var out_n: Vector3 = (Vector3.UP + dir * 0.35).normalized()
		_add_tri_vcols(st, tip_l, Vector2(0.0, 0.0), col_outer, tip_r, Vector2(1.0, 0.0), col_outer, inner_r, Vector2(1.0, 1.0), col_inner, out_n)
		_add_tri_vcols(st, tip_l, Vector2(0.0, 0.0), col_outer, inner_r, Vector2(1.0, 1.0), col_inner, inner_l, Vector2(0.0, 1.0), col_inner, out_n)

static func _terrain_splat_color(x: float, z: float) -> Color:
	return Color(
		WorldLayout.road_factor(x, z),
		WorldLayout.dirt_path_factor(x, z),
		WorldLayout.forest_floor_factor(x, z),
		WorldLayout.rock_slope_factor(x, z)
	)

static func build_terrain_mesh(grid_res: int = 72) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var step: float = WorldLayout.GROUND_SIZE / float(grid_res)
	var half: float = WorldLayout.HALF_WORLD

	for gz in range(grid_res):
		var z0: float = -half + float(gz) * step
		var z1: float = z0 + step
		for gx in range(grid_res):
			var x0: float = -half + float(gx) * step
			var x1: float = x0 + step

			var p00 := Vector3(x0, WorldLayout.sample_height(x0, z0), z0)
			var p10 := Vector3(x1, WorldLayout.sample_height(x1, z0), z0)
			var p01 := Vector3(x0, WorldLayout.sample_height(x0, z1), z1)
			var p11 := Vector3(x1, WorldLayout.sample_height(x1, z1), z1)

			var c00: Color = _terrain_splat_color(x0, z0)
			var c10: Color = _terrain_splat_color(x1, z0)
			var c01: Color = _terrain_splat_color(x0, z1)
			var c11: Color = _terrain_splat_color(x1, z1)

			var u00 := Vector2(x0 * 0.16, z0 * 0.16)
			var u10 := Vector2(x1 * 0.16, z0 * 0.16)
			var u01 := Vector2(x0 * 0.16, z1 * 0.16)
			var u11 := Vector2(x1 * 0.16, z1 * 0.16)

			_add_tri_vcols(st, p00, u00, c00, p10, u10, c10, p11, u11, c11, Vector3.UP)
			_add_tri_vcols(st, p00, u00, c00, p11, u11, c11, p01, u01, c01, Vector3.UP)

	st.generate_normals()
	st.generate_tangents()
	return st.commit()

static func build_distant_hills_mesh() -> ArrayMesh:
	## Dramatic layered mountain skyline ring surrounding the 2,048 m x 2,048 m E6 sector grid (0 shadows, low draw cost).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var segs: int = 80
	var radii: Array[float] = [1014.0, 1140.0, 1300.0, 1480.0, 1680.0]
	var forest_col := Color(0.14, 0.21, 0.13)
	var mid_col := Color(0.24, 0.27, 0.22)
	var cliff_col := Color(0.36, 0.35, 0.34)
	var peak_col := Color(0.50, 0.50, 0.49)

	for r_i in range(radii.size() - 1):
		var r0: float = radii[r_i]
		var r1: float = radii[r_i + 1]
		for s in range(segs):
			var a0: float = float(s) * TAU / float(segs)
			var a1: float = float(s + 1) * TAU / float(segs)
			var p00 := _hill_ring_point(r0, a0, r_i)
			var p10 := _hill_ring_point(r0, a1, r_i)
			var p01 := _hill_ring_point(r1, a0, r_i + 1)
			var p11 := _hill_ring_point(r1, a1, r_i + 1)

			var c00 := forest_col.lerp(mid_col, clampf((p00.y - 26.0) / 48.0, 0.0, 1.0)).lerp(cliff_col, clampf((p00.y - 68.0) / 56.0, 0.0, 1.0)).lerp(peak_col, clampf((p00.y - 135.0) / 72.0, 0.0, 1.0))
			var c10 := forest_col.lerp(mid_col, clampf((p10.y - 26.0) / 48.0, 0.0, 1.0)).lerp(cliff_col, clampf((p10.y - 68.0) / 56.0, 0.0, 1.0)).lerp(peak_col, clampf((p10.y - 135.0) / 72.0, 0.0, 1.0))
			var c01 := forest_col.lerp(mid_col, clampf((p01.y - 26.0) / 48.0, 0.0, 1.0)).lerp(cliff_col, clampf((p01.y - 68.0) / 56.0, 0.0, 1.0)).lerp(peak_col, clampf((p01.y - 135.0) / 72.0, 0.0, 1.0))
			var c11 := forest_col.lerp(mid_col, clampf((p11.y - 26.0) / 48.0, 0.0, 1.0)).lerp(cliff_col, clampf((p11.y - 68.0) / 56.0, 0.0, 1.0)).lerp(peak_col, clampf((p11.y - 135.0) / 72.0, 0.0, 1.0))

			_add_tri_vcols(st, p00, Vector2.ZERO, c00, p10, Vector2.ZERO, c10, p11, Vector2.ZERO, c11, Vector3.UP)
			_add_tri_vcols(st, p00, Vector2.ZERO, c00, p11, Vector2.ZERO, c11, p01, Vector2.ZERO, c01, Vector3.UP)

	st.generate_normals()
	return st.commit()

static func _hill_ring_point(radius: float, angle: float, ring_idx: int) -> Vector3:
	var x: float = cos(angle) * radius
	var z: float = sin(angle) * radius
	if ring_idx == 0:
		# Tuck inner rim softly beneath outer 2 km playable border to prevent sky seams
		var cx: float = clampf(x, -WorldLayout.WORLD_OUTER_HALF + 2.0, WorldLayout.WORLD_OUTER_HALF - 2.0)
		var cz: float = clampf(z, -WorldLayout.WORLD_OUTER_HALF + 2.0, WorldLayout.WORLD_OUTER_HALF - 2.0)
		return Vector3(x, WorldLayout.sample_height(cx, cz) - 4.0, z)
	var t: float = float(ring_idx) / 4.0
	var ridged_a: float = 1.0 - absf(sin(angle * 3.0 + 0.55))
	var ridged_b: float = 1.0 - absf(sin(angle * 7.0 - 1.15 + radius * 0.002))
	var ridged_c: float = 0.5 + 0.5 * cos(angle * 13.0 + radius * 0.006)
	var ridge_wave: float = ridged_a * 0.48 + ridged_b * 0.34 + ridged_c * 0.18
	var base_h: float = 38.0 + t * t * 116.0
	var y: float = maxf(18.0, base_h + (ridge_wave - 0.35) * (36.0 + t * 92.0))
	return Vector3(x, y, z)

static func build_building_mesh() -> ArrayMesh:
	## 3-surface weathered roadside shelter (Concrete + Timber/Boards + Sloped Rusted Roof = 3 draws total).
	## Exact collision footprint preserved: 10 m x 8 m, front doorway [-1.1, +1.1].
	var mesh := ArrayMesh.new()
	var h: float = 3.55
	var t: float = WorldLayout.WALL_THICKNESS
	var hw: float = WorldLayout.BUILDING_HALF_W
	var hd: float = WorldLayout.BUILDING_HALF_D
	var seg_w: float = hw - WorldLayout.DOOR_HALF_W

	# --- Surface 0: Weathered Concrete walls & floor slab ---
	var st_c := SurfaceTool.new()
	st_c.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c_wall := Color(0.92, 0.90, 0.87)
	var c_slab := Color(0.76, 0.75, 0.72)
	# Floor slab with deep foundation skirt so corners never float on subtle terrain slopes
	_add_box(st_c, Vector3(0.0, -0.18, 0.0), Vector3(hw * 2.0 + 0.55, 0.60, hd * 2.0 + 0.55), c_slab, 2.2)
	# Back wall (-Z) with central window cutout
	_add_box(st_c, Vector3(-3.2, h * 0.5, -hd), Vector3(3.6, h, t), c_wall, 2.5)
	_add_box(st_c, Vector3( 3.2, h * 0.5, -hd), Vector3(3.6, h, t), c_wall, 2.5)
	_add_box(st_c, Vector3(0.0, 0.55, -hd), Vector3(2.8, 1.1, t), c_wall, 2.5)
	_add_box(st_c, Vector3(0.0, h - 0.5, -hd), Vector3(2.8, 1.0, t), c_wall, 2.5)
	# Side walls (-X, +X)
	_add_box(st_c, Vector3(-hw, h * 0.5, 0.0), Vector3(t, h, hd * 2.0), c_wall, 2.5)
	_add_box(st_c, Vector3( hw, h * 0.5, 0.0), Vector3(t, h, hd * 2.0), c_wall, 2.5)
	# Front wall (+Z) around open doorway
	_add_box(st_c, Vector3(-(WorldLayout.DOOR_HALF_W + seg_w * 0.5), h * 0.5, hd), Vector3(seg_w, h, t), c_wall, 2.5)
	_add_box(st_c, Vector3( (WorldLayout.DOOR_HALF_W + seg_w * 0.5), h * 0.5, hd), Vector3(seg_w, h, t), c_wall, 2.5)
	_add_box(st_c, Vector3(0.0, h - 0.65, hd), Vector3(WorldLayout.DOOR_HALF_W * 2.0, 1.3, t), c_wall, 2.5)
	# Concrete corner buttresses for believable weathered structure
	_add_box(st_c, Vector3(-hw - 0.06, h * 0.5, hd + 0.06), Vector3(0.46, h + 0.04, 0.46), c_slab, 2.0)
	_add_box(st_c, Vector3( hw + 0.06, h * 0.5, hd + 0.06), Vector3(0.46, h + 0.04, 0.46), c_slab, 2.0)
	_add_box(st_c, Vector3(-hw - 0.06, h * 0.5, -hd - 0.06), Vector3(0.46, h + 0.04, 0.46), c_slab, 2.0)
	_add_box(st_c, Vector3( hw + 0.06, h * 0.5, -hd - 0.06), Vector3(0.46, h + 0.04, 0.46), c_slab, 2.0)
	st_c.generate_tangents()
	st_c.commit(mesh)
	mesh.surface_set_material(0, make_pbr_material("concrete_albedo.jpg", "concrete_normal.jpg", 0.94, 1.0, 0.92))

	# --- Surface 1: Weathered Timber framing, workbench, porch posts & window boards ---
	var st_w := SurfaceTool.new()
	st_w.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w_col := Color(0.88, 0.84, 0.78)
	# Doorframe + sill
	_add_box(st_w, Vector3(-WorldLayout.DOOR_HALF_W, 1.15, hd), Vector3(0.14, 2.3, t + 0.10), w_col, 1.8)
	_add_box(st_w, Vector3( WorldLayout.DOOR_HALF_W, 1.15, hd), Vector3(0.14, 2.3, t + 0.10), w_col, 1.8)
	_add_box(st_w, Vector3(0.0, 2.30, hd), Vector3(WorldLayout.DOOR_HALF_W * 2.0 + 0.24, 0.16, t + 0.10), w_col, 1.8)
	_add_box(st_w, Vector3(0.0, 1.12, -hd), Vector3(2.96, 0.10, t + 0.16), w_col, 1.8)
	# Partially boarded rear window slats
	_add_box(st_w, Vector3(0.0, 1.56, -hd - 0.06), Vector3(3.05, 0.16, 0.08), w_col.darkened(0.06), 1.6)
	_add_box(st_w, Vector3(0.0, 2.02, -hd - 0.06), Vector3(3.05, 0.16, 0.08), w_col, 1.6)
	# Front porch lean-to timber support posts
	_add_box(st_w, Vector3(-2.6, 1.65, hd + 1.15), Vector3(0.18, 3.30, 0.18), w_col.darkened(0.08), 1.5)
	_add_box(st_w, Vector3( 2.6, 1.65, hd + 1.15), Vector3(0.18, 3.30, 0.18), w_col.darkened(0.08), 1.5)
	_add_box(st_w, Vector3(0.0, 3.24, hd + 1.15), Vector3(6.2, 0.18, 0.20), w_col.darkened(0.06), 1.8)
	# Interior workbench & shelf
	_add_box(st_w, Vector3(0.0, 0.72, -2.5), Vector3(2.1, 0.10, 0.95), w_col, 1.5)
	_add_box(st_w, Vector3(-0.92, 0.35, -2.5), Vector3(0.14, 0.70, 0.85), w_col.darkened(0.10), 1.5)
	_add_box(st_w, Vector3( 0.92, 0.35, -2.5), Vector3(0.14, 0.70, 0.85), w_col.darkened(0.10), 1.5)
	_add_box(st_w, Vector3(-3.4, 0.36, 2.3), Vector3(0.75, 0.70, 0.75), w_col.darkened(0.12), 1.4)
	st_w.generate_tangents()
	st_w.commit(mesh)
	mesh.surface_set_material(1, make_pbr_material("wood_albedo.jpg", "wood_normal.jpg", 0.92, 1.0, 0.85))

	# --- Surface 2: Sloped rusted corrugated metal roof + front porch awning ---
	var st_r := SurfaceTool.new()
	st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r_col := Color(0.95, 0.90, 0.86)
	var rx0: float = -5.75
	var rx1: float = 5.75
	var rz_b: float = -4.75
	var rz_f: float = 5.45
	var ry_b: float = h + 0.62
	var ry_f: float = h - 0.18
	var rt: float = 0.16
	# Top & bottom faces of sloped roof slab
	_add_tri_uv(st_r, Vector3(rx0, ry_b, rz_b), Vector2(0, 0), Vector3(rx1, ry_b, rz_b), Vector2(4.0, 0), Vector3(rx1, ry_f, rz_f), Vector2(4.0, 3.6), Vector3.UP, r_col)
	_add_tri_uv(st_r, Vector3(rx0, ry_b, rz_b), Vector2(0, 0), Vector3(rx1, ry_f, rz_f), Vector2(4.0, 3.6), Vector3(rx0, ry_f, rz_f), Vector2(0, 3.6), Vector3.UP, r_col)
	_add_tri_uv(st_r, Vector3(rx0, ry_b - rt, rz_b), Vector2(0, 0), Vector3(rx1, ry_f - rt, rz_f), Vector2(4.0, 3.6), Vector3(rx1, ry_b - rt, rz_b), Vector2(4.0, 0), Vector3.DOWN, r_col.darkened(0.25))
	_add_tri_uv(st_r, Vector3(rx0, ry_b - rt, rz_b), Vector2(0, 0), Vector3(rx0, ry_f - rt, rz_f), Vector2(0, 3.6), Vector3(rx1, ry_f - rt, rz_f), Vector2(4.0, 3.6), Vector3.DOWN, r_col.darkened(0.25))
	# Fascia edges
	_add_tri_uv(st_r, Vector3(rx0, ry_f, rz_f), Vector2(0, 0), Vector3(rx1, ry_f, rz_f), Vector2(4, 0), Vector3(rx1, ry_f - rt, rz_f), Vector2(4, 0.2), Vector3.BACK, r_col.darkened(0.15))
	_add_tri_uv(st_r, Vector3(rx0, ry_f, rz_f), Vector2(0, 0), Vector3(rx1, ry_f - rt, rz_f), Vector2(4, 0.2), Vector3(rx0, ry_f - rt, rz_f), Vector2(0, 0.2), Vector3.BACK, r_col.darkened(0.15))
	_add_tri_uv(st_r, Vector3(rx1, ry_b, rz_b), Vector2(0, 0), Vector3(rx0, ry_b, rz_b), Vector2(4, 0), Vector3(rx0, ry_b - rt, rz_b), Vector2(4, 0.2), Vector3.FORWARD, r_col.darkened(0.15))
	_add_tri_uv(st_r, Vector3(rx1, ry_b, rz_b), Vector2(0, 0), Vector3(rx0, ry_b - rt, rz_b), Vector2(4, 0.2), Vector3(rx1, ry_b - rt, rz_b), Vector2(0, 0.2), Vector3.FORWARD, r_col.darkened(0.15))
	_add_tri_uv(st_r, Vector3(rx1, ry_f, rz_f), Vector2(0, 0), Vector3(rx1, ry_b, rz_b), Vector2(3.6, 0), Vector3(rx1, ry_b - rt, rz_b), Vector2(3.6, 0.2), Vector3.RIGHT, r_col.darkened(0.15))
	_add_tri_uv(st_r, Vector3(rx1, ry_f, rz_f), Vector2(0, 0), Vector3(rx1, ry_b - rt, rz_b), Vector2(3.6, 0.2), Vector3(rx1, ry_f - rt, rz_f), Vector2(0, 0.2), Vector3.RIGHT, r_col.darkened(0.15))
	_add_tri_uv(st_r, Vector3(rx0, ry_b, rz_b), Vector2(0, 0), Vector3(rx0, ry_f, rz_f), Vector2(3.6, 0), Vector3(rx0, ry_f - rt, rz_f), Vector2(3.6, 0.2), Vector3.LEFT, r_col.darkened(0.15))
	_add_tri_uv(st_r, Vector3(rx0, ry_b, rz_b), Vector2(0, 0), Vector3(rx0, ry_f - rt, rz_f), Vector2(3.6, 0.2), Vector3(rx0, ry_b - rt, rz_b), Vector2(0, 0.2), Vector3.LEFT, r_col.darkened(0.15))
	st_r.generate_tangents()
	st_r.commit(mesh)
	mesh.surface_set_material(2, make_pbr_material("rust_roof_albedo.jpg", "rust_roof_normal.jpg", 0.78, 1.0, 1.05, 0.28))

	return mesh

static func _add_root_flares(st: SurfaceTool, count: int, base_r: float, reach: float, height: float) -> void:
	## Low flared buttress roots so mature trunks visually grip sloped woodland terrain.
	for i in range(count):
		var a: float = float(i) * (TAU / float(count)) + 0.35
		var dir := Vector3(cos(a), 0.0, sin(a))
		var p_top := dir * (base_r * 0.48) + Vector3(0.0, height, 0.0)
		var p_tip := dir * (base_r + reach) + Vector3(0.0, -0.26, 0.0)
		_add_bark_segment(st, p_top, p_tip, base_r * 0.46, base_r * 0.14, 4, 0.0, 0.9)

static func build_tree_mesh(variant: int, lod: int, bark_mat: Material, leaf_mat: Material) -> ArrayMesh:
	## E2 mixed wilderness trees across 6 variants and 3 LOD tiers (ZERO cone primitives!).
	## variant: 0=mature spruce, 1=Scots pine, 2=mature broadleaf, 3=young conifer, 4=young broadleaf, 5=dead standing snag.
	## lod: 0=near (root flares + limbs + layered boughs), 1=mid (4-sided trunk + reduced canopy), 2=far silhouette.
	var mesh := ArrayMesh.new()
	var st_b := SurfaceTool.new()
	st_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_l := SurfaceTool.new()
	st_l.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_leaves: bool = variant != 5
	var sides: int = 6 if lod == 0 else (4 if lod == 1 else 3)

	if variant == 0:
		# Mature European spruce / fir with root flares & drooping bough whorls
		if lod == 0:
			_add_root_flares(st_b, 5, 0.30, 0.68, 0.64)
			var sp_pts: Array[Vector3] = [Vector3(0.0, -0.35, 0.0), Vector3(0.04, 1.4, -0.02), Vector3(0.09, 3.2, -0.06), Vector3(0.05, 5.1, -0.01), Vector3(0.02, 7.6, 0.03)]
			var sp_rads: Array[float] = [0.34, 0.25, 0.19, 0.12, 0.045]
			MicroGeometrySystem.add_tapered_tube(st_b, sp_pts, sp_rads, 9, 0.72, 0.14, 5, 0.9, Color(0.76, 0.84, 0.66), Color.WHITE, 1.2)
		else:
			_add_bark_segment(st_b, Vector3(0.0, -0.35, 0.0), Vector3(0.08, 3.2, -0.05), 0.30, 0.19, sides, 0.0, 2.2)
			_add_bark_segment(st_b, Vector3(0.08, 3.2, -0.05), Vector3(0.02, 7.6, 0.03), 0.19, 0.05, sides, 2.2, 5.2)
		if lod == 0:
			_add_conifer_tier_disc(st_l, 2.55, 2.55, 0.62, 5, 0.0, Color(0.76, 0.80, 0.74), Color(0.95, 0.96, 0.92))
			_add_conifer_tier_disc(st_l, 4.05, 2.05, 0.50, 5, 0.62, Color(0.80, 0.84, 0.78), Color(1.0, 1.0, 0.96))
			_add_conifer_tier_disc(st_l, 5.45, 1.50, 0.38, 4, 0.25, Color(0.84, 0.88, 0.82), Color(1.02, 1.02, 0.98))
			_add_bough_card(st_l, Vector3(0.02, 6.9, 0.02), 0.0, 0.0, 2.1, 2.7, 0.16, Color(0.84, 0.86, 0.82), Color(1.04, 1.04, 1.0))
			_add_bough_card(st_l, Vector3(0.02, 6.9, 0.02), PI * 0.5, 0.0, 2.1, 2.7, 0.16, Color(0.84, 0.86, 0.82), Color(1.04, 1.04, 1.0))
		elif lod == 1:
			_add_conifer_tier_disc(st_l, 3.2, 2.35, 0.54, 4, 0.2, Color(0.76, 0.80, 0.74), Color(0.96, 0.96, 0.92))
			_add_bough_card(st_l, Vector3(0.02, 5.4, 0.0), 0.0, 0.0, 4.2, 5.2, 0.18, Color(0.78, 0.82, 0.76), Color(1.0, 1.0, 0.96))
			_add_bough_card(st_l, Vector3(0.02, 5.4, 0.0), PI * 0.5, 0.0, 4.2, 5.2, 0.18, Color(0.78, 0.82, 0.76), Color(1.0, 1.0, 0.96))
		else:
			_add_bough_card(st_l, Vector3(0.02, 4.9, 0.0), 0.0, 0.0, 4.3, 6.0, 0.0, Color(0.72, 0.76, 0.70), Color(0.94, 0.94, 0.90))
			_add_bough_card(st_l, Vector3(0.02, 4.9, 0.0), PI * 0.5, 0.0, 4.3, 6.0, 0.0, Color(0.72, 0.76, 0.70), Color(0.94, 0.94, 0.90))
	elif variant == 1:
		# Mature Scots pine: taller bare curved trunk with asymmetrical upper canopy clusters
		if lod == 0:
			_add_root_flares(st_b, 3, 0.26, 0.58, 0.52)
		_add_bark_segment(st_b, Vector3(0.0, -0.35, 0.0), Vector3(-0.18, 3.8, 0.10), 0.28, 0.20, sides, 0.0, 2.6)
		_add_bark_segment(st_b, Vector3(-0.18, 3.8, 0.10), Vector3(0.14, 7.1, -0.08), 0.20, 0.08, sides, 2.6, 5.0)
		if lod == 0:
			_add_bark_segment(st_b, Vector3(-0.08, 4.6, 0.02), Vector3(1.15, 5.4, 0.45), 0.10, 0.04, 4, 0.0, 1.0)
			_add_bark_segment(st_b, Vector3(-0.12, 4.9, 0.06), Vector3(-1.05, 5.8, -0.35), 0.10, 0.04, 4, 0.0, 1.0)
			_add_conifer_tier_disc(st_l, 5.45, 2.25, 0.26, 4, 0.2, Color(0.78, 0.82, 0.76), Color(0.98, 0.98, 0.94))
			_add_bough_card(st_l, Vector3(0.85, 5.95, 0.32), 0.4, -0.55, 2.8, 2.4, 0.24, Color(0.84, 0.86, 0.82), Color(1.04, 1.02, 0.96))
			_add_bough_card(st_l, Vector3(-0.78, 6.25, -0.22), 1.9, -0.45, 2.7, 2.3, 0.22, Color(0.84, 0.86, 0.82), Color(1.04, 1.02, 0.96))
			_add_bough_card(st_l, Vector3(0.08, 7.15, -0.04), 0.9, -0.20, 3.0, 2.7, 0.28, Color(0.86, 0.88, 0.84), Color(1.05, 1.04, 0.98))
			_add_bough_card(st_l, Vector3(0.08, 7.15, -0.04), 2.45, -0.20, 3.0, 2.7, 0.28, Color(0.86, 0.88, 0.84), Color(1.05, 1.04, 0.98))
		elif lod == 1:
			_add_bough_card(st_l, Vector3(0.05, 6.1, 0.0), 0.2, 0.0, 4.6, 3.8, 0.22, Color(0.80, 0.84, 0.78), Color(1.0, 1.0, 0.96))
			_add_bough_card(st_l, Vector3(0.05, 6.1, 0.0), 1.77, 0.0, 4.6, 3.8, 0.22, Color(0.80, 0.84, 0.78), Color(1.0, 1.0, 0.96))
		else:
			_add_bough_card(st_l, Vector3(0.04, 6.0, 0.0), 0.0, 0.0, 4.5, 3.8, 0.0, Color(0.74, 0.78, 0.72), Color(0.94, 0.94, 0.90))
			_add_bough_card(st_l, Vector3(0.04, 6.0, 0.0), PI * 0.5, 0.0, 4.5, 3.8, 0.0, Color(0.74, 0.78, 0.72), Color(0.94, 0.94, 0.90))
	elif variant == 2:
		# Mature broadleaf oak/alder with root flares & forked limbs
		if lod == 0:
			_add_root_flares(st_b, 4, 0.25, 0.55, 0.48)
		_add_bark_segment(st_b, Vector3(0.0, -0.35, 0.0), Vector3(0.12, 2.7, 0.06), 0.27, 0.19, sides, 0.0, 1.8)
		_add_bark_segment(st_b, Vector3(0.12, 2.7, 0.06), Vector3(-0.22, 4.8, -0.18), 0.16, 0.07, 4 if lod < 2 else 3, 1.8, 3.2)
		if lod == 0:
			_add_bark_segment(st_b, Vector3(0.12, 2.7, 0.06), Vector3(0.82, 4.5, 0.42), 0.13, 0.06, 4, 1.8, 3.2)
			_add_bough_card(st_l, Vector3(0.0, 4.9, 0.0), 0.0, -0.18, 4.2, 3.6, 0.36, Color(0.76, 0.78, 0.72), Color(1.02, 1.0, 0.94))
			_add_bough_card(st_l, Vector3(0.0, 4.9, 0.0), 1.05, -0.22, 4.1, 3.5, 0.34, Color(0.78, 0.80, 0.74), Color(1.04, 1.0, 0.94))
			_add_bough_card(st_l, Vector3(0.0, 4.9, 0.0), 2.10, -0.16, 4.0, 3.4, 0.34, Color(0.76, 0.78, 0.72), Color(1.0, 0.98, 0.92))
			_add_bough_card(st_l, Vector3(0.15, 5.75, 0.12), 0.55, -0.68, 3.6, 3.2, 0.28, Color(0.84, 0.86, 0.80), Color(1.05, 1.04, 0.96))
			_add_bough_card(st_l, Vector3(-0.32, 4.35, -0.28), 2.65, -0.52, 3.2, 2.8, 0.26, Color(0.78, 0.80, 0.74), Color(1.0, 0.98, 0.92))
		elif lod == 1:
			_add_bough_card(st_l, Vector3(0.0, 4.85, 0.0), 0.0, 0.0, 4.6, 4.0, 0.26, Color(0.78, 0.80, 0.74), Color(1.0, 0.98, 0.92))
			_add_bough_card(st_l, Vector3(0.0, 4.85, 0.0), PI * 0.5, 0.0, 4.6, 4.0, 0.26, Color(0.78, 0.80, 0.74), Color(1.0, 0.98, 0.92))
		else:
			_add_bough_card(st_l, Vector3(0.0, 4.8, 0.0), 0.0, 0.0, 4.4, 3.9, 0.0, Color(0.72, 0.74, 0.68), Color(0.92, 0.90, 0.84))
			_add_bough_card(st_l, Vector3(0.0, 4.8, 0.0), PI * 0.5, 0.0, 4.4, 3.9, 0.0, Color(0.72, 0.74, 0.68), Color(0.92, 0.90, 0.84))
	elif variant == 3:
		# Young conifer sapling (slender shorter silhouette)
		_add_bark_segment(st_b, Vector3(0.0, -0.28, 0.0), Vector3(0.05, 4.2, -0.04), 0.13, 0.035, sides, 0.0, 2.8)
		if lod == 0:
			_add_conifer_tier_disc(st_l, 1.85, 1.48, 0.36, 4, 0.1, Color(0.78, 0.86, 0.76), Color(1.0, 1.02, 0.94))
			_add_conifer_tier_disc(st_l, 2.90, 1.10, 0.26, 4, 0.85, Color(0.84, 0.90, 0.80), Color(1.02, 1.04, 0.96))
			_add_bough_card(st_l, Vector3(0.03, 3.85, -0.02), 0.0, 0.0, 1.35, 1.75, 0.12, Color(0.86, 0.90, 0.82), Color(1.04, 1.04, 0.98))
		else:
			_add_bough_card(st_l, Vector3(0.03, 2.95, 0.0), 0.0, 0.0, 2.45, 3.15, 0.08 if lod == 1 else 0.0, Color(0.80, 0.86, 0.78), Color(1.0, 1.02, 0.94))
			_add_bough_card(st_l, Vector3(0.03, 2.95, 0.0), PI * 0.5, 0.0, 2.45, 3.15, 0.08 if lod == 1 else 0.0, Color(0.80, 0.86, 0.78), Color(1.0, 1.02, 0.94))
	elif variant == 4:
		# Young broadleaf sapling (slim forked stem + airy olive crown)
		_add_bark_segment(st_b, Vector3(0.0, -0.28, 0.0), Vector3(0.08, 2.1, 0.05), 0.12, 0.07, sides, 0.0, 1.5)
		_add_bark_segment(st_b, Vector3(0.08, 2.1, 0.05), Vector3(-0.18, 3.6, -0.10), 0.06, 0.03, 3, 1.5, 2.6)
		if lod == 0:
			_add_bark_segment(st_b, Vector3(0.08, 2.1, 0.05), Vector3(0.42, 3.4, 0.22), 0.05, 0.025, 3, 1.5, 2.5)
			_add_bough_card(st_l, Vector3(0.0, 3.25, 0.0), 0.0, -0.18, 2.55, 2.25, 0.20, Color(0.80, 0.86, 0.74), Color(1.04, 1.04, 0.94))
			_add_bough_card(st_l, Vector3(0.0, 3.25, 0.0), 1.55, -0.22, 2.50, 2.20, 0.20, Color(0.80, 0.86, 0.74), Color(1.04, 1.04, 0.94))
			_add_bough_card(st_l, Vector3(0.10, 3.85, 0.06), 0.75, -0.60, 2.10, 1.95, 0.16, Color(0.86, 0.90, 0.78), Color(1.06, 1.06, 0.96))
		else:
			_add_bough_card(st_l, Vector3(0.0, 3.25, 0.0), 0.0, 0.0, 2.65, 2.40, 0.10 if lod == 1 else 0.0, Color(0.80, 0.84, 0.74), Color(1.0, 1.0, 0.92))
			_add_bough_card(st_l, Vector3(0.0, 3.25, 0.0), PI * 0.5, 0.0, 2.65, 2.40, 0.10 if lod == 1 else 0.0, Color(0.80, 0.84, 0.74), Color(1.0, 1.0, 0.92))
	else:
		# Dead standing snag / damaged tree (weathered bark only — zero leaf overdraw!)
		if lod == 0:
			_add_root_flares(st_b, 3, 0.24, 0.50, 0.44)
		_add_bark_segment(st_b, Vector3(0.0, -0.35, 0.0), Vector3(-0.14, 3.1, 0.08), 0.27, 0.18, sides, 0.0, 2.2)
		_add_bark_segment(st_b, Vector3(-0.14, 3.1, 0.08), Vector3(0.12, 6.2, -0.10), 0.18, 0.07, sides, 2.2, 4.4)
		if lod < 2:
			_add_bark_segment(st_b, Vector3(-0.08, 2.9, 0.05), Vector3(0.95, 3.65, 0.35), 0.09, 0.03, 4 if lod == 0 else 3, 0.0, 1.0)
			_add_bark_segment(st_b, Vector3(-0.02, 4.1, 0.0), Vector3(-0.88, 4.95, -0.28), 0.08, 0.025, 4 if lod == 0 else 3, 0.0, 1.0)
		if lod == 0:
			_add_bark_segment(st_b, Vector3(0.08, 5.1, -0.06), Vector3(0.62, 5.85, -0.38), 0.06, 0.02, 3, 0.0, 0.7)

	st_b.generate_tangents()
	st_b.commit(mesh)
	mesh.surface_set_material(0, bark_mat)
	if has_leaves:
		st_l.commit(mesh)
		mesh.surface_set_material(1, leaf_mat)
	return mesh

static func build_bush_mesh(variant: int, leaf_mat: Material) -> ArrayMesh:
	## Woodland shrubs sharing foliage_broadleaf.png (0 = rounded shrub, 1 = sparser dead bramble/bush).
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c_low: Color = Color(0.68, 0.70, 0.64) if variant == 0 else Color(0.64, 0.56, 0.44)
	var c_hi: Color = Color(0.96, 0.94, 0.88) if variant == 0 else Color(0.86, 0.76, 0.62)
	if variant == 0:
		_add_bough_card(st, Vector3(0.0, 0.48, 0.0), 0.00, -0.22, 1.32, 0.98, 0.24, c_low, c_hi)
		_add_bough_card(st, Vector3(0.0, 0.46, 0.0), 1.05, -0.26, 1.28, 0.96, 0.24, c_low, c_hi)
		_add_bough_card(st, Vector3(0.0, 0.48, 0.0), 2.10, -0.20, 1.24, 0.94, 0.22, c_low, c_hi)
		_add_bough_card(st, Vector3(0.18, 0.66, 0.10), 0.55, -0.78, 1.05, 0.86, 0.18, c_low.lightened(0.06), c_hi)
		_add_bough_card(st, Vector3(-0.20, 0.62, -0.12), 2.65, -0.74, 1.02, 0.82, 0.18, c_low.lightened(0.04), c_hi)
		_add_bough_card(st, Vector3(0.04, 0.42, 0.22), 1.55, -0.35, 1.12, 0.82, 0.16, c_low, c_hi)
		_add_bough_card(st, Vector3(-0.08, 0.40, -0.22), 4.65, -0.35, 1.10, 0.80, 0.16, c_low, c_hi)
	else:
		# Sparser dry/damaged woodland bush
		_add_bough_card(st, Vector3(0.0, 0.44, 0.0), 0.35, -0.32, 1.22, 0.92, 0.26, c_low, c_hi)
		_add_bough_card(st, Vector3(0.0, 0.42, 0.0), 1.92, -0.28, 1.16, 0.86, 0.24, c_low, c_hi)
		_add_bough_card(st, Vector3(0.12, 0.56, -0.10), 3.45, -0.62, 0.96, 0.78, 0.20, c_low.lightened(0.04), c_hi)
		_add_bough_card(st, Vector3(-0.14, 0.38, 0.14), 5.05, -0.45, 0.92, 0.72, 0.18, c_low, c_hi)
	st.commit(mesh)
	mesh.surface_set_material(0, leaf_mat)
	return mesh

static func build_fern_mesh() -> ArrayMesh:
	## Arched 5-frond woodland fern rosette using real photographed Poly Haven fern_02 cutout.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c_bot := Color(0.68, 0.70, 0.60)
	var c_top := Color(1.0, 1.0, 0.94)
	for i in range(5):
		var a: float = float(i) * (TAU / 5.0)
		var out_d := Vector3(cos(a), 0.0, sin(a))
		var tan_v := Vector3(-sin(a), 0.0, cos(a))
		var hw: float = 0.38
		var r_mid: float = 0.44
		var r_tip: float = 0.92
		var p_bl := -tan_v * (hw * 0.42) + Vector3(0.0, 0.02, 0.0)
		var p_br :=  tan_v * (hw * 0.42) + Vector3(0.0, 0.02, 0.0)
		var p_ml := out_d * r_mid - tan_v * hw + Vector3(0.0, 0.46, 0.0)
		var p_mr := out_d * r_mid + tan_v * hw + Vector3(0.0, 0.46, 0.0)
		var p_tl := out_d * r_tip - tan_v * (hw * 0.72) + Vector3(0.0, 0.34, 0.0)
		var p_tr := out_d * r_tip + tan_v * (hw * 0.72) + Vector3(0.0, 0.34, 0.0)
		var n := (Vector3.UP + out_d * 0.28).normalized()
		var c_mid := c_bot.lerp(c_top, 0.55)
		_add_tri_vcols(st, p_ml, Vector2(0.0, 0.45), c_mid, p_mr, Vector2(1.0, 0.45), c_mid, p_br, Vector2(1.0, 1.0), c_bot, n)
		_add_tri_vcols(st, p_ml, Vector2(0.0, 0.45), c_mid, p_br, Vector2(1.0, 1.0), c_bot, p_bl, Vector2(0.0, 1.0), c_bot, n)
		_add_tri_vcols(st, p_tl, Vector2(0.0, 0.0), c_top, p_tr, Vector2(1.0, 0.0), c_top, p_mr, Vector2(1.0, 0.45), c_mid, n)
		_add_tri_vcols(st, p_tl, Vector2(0.0, 0.0), c_top, p_mr, Vector2(1.0, 0.45), c_mid, p_ml, Vector2(0.0, 0.45), c_mid, n)
	return st.commit()

static func build_branch_mesh() -> ArrayMesh:
	## Low fallen forked branch cluster reusing existing bark PBR texture (0 extra VRAM).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_bark_segment(st, Vector3(-0.78, 0.02, -0.06), Vector3(0.74, 0.06, 0.08), 0.055, 0.028, 4, 0.0, 1.6)
	_add_bark_segment(st, Vector3(0.08, 0.04, 0.02), Vector3(0.48, 0.14, -0.34), 0.032, 0.015, 3, 0.0, 0.8)
	_add_bark_segment(st, Vector3(-0.22, 0.03, -0.02), Vector3(-0.56, 0.10, 0.28), 0.028, 0.014, 3, 0.0, 0.7)
	st.generate_tangents()
	return st.commit()

static func build_stone_patch_mesh() -> ArrayMesh:
	## Small cluster of low flat weathered fieldstones reusing rock_albedo.jpg (0 extra VRAM).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(st, Vector3(0.0, 0.05, 0.0), Vector3(0.44, 0.12, 0.36), Color(0.88, 0.86, 0.82), 1.0)
	_add_box(st, Vector3(0.32, 0.035, 0.18), Vector3(0.28, 0.09, 0.24), Color(0.78, 0.77, 0.74), 1.0)
	_add_box(st, Vector3(-0.28, 0.03, -0.20), Vector3(0.24, 0.08, 0.20), Color(0.82, 0.79, 0.75), 1.0)
	return st.commit()

static func build_debris_mesh() -> ArrayMesh:
	## Low ground-hugging fallen leaf/litter scatter cards sharing foliage_broadleaf.png (0 extra VRAM).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := Color(0.86, 0.82, 0.76)
	var q_offsets := [
		Vector3(0.0, 0.015, 0.0),
		Vector3(0.36, 0.02, -0.22),
		Vector3(-0.34, 0.018, 0.24)
	]
	for i in range(q_offsets.size()):
		var o: Vector3 = q_offsets[i]
		var yaw: float = float(i) * 1.9
		var b := Basis(Vector3.UP, yaw)
		var sz: float = 0.48 if i == 0 else 0.38
		var p0 := o + b * Vector3(-sz, 0.0, -sz)
		var p1 := o + b * Vector3( sz, 0.0, -sz)
		var p2 := o + b * Vector3( sz, 0.02,  sz)
		var p3 := o + b * Vector3(-sz, 0.02,  sz)
		_add_tri_uv(st, p0, Vector2(0.0, 0.0), p1, Vector2(1.0, 0.0), p2, Vector2(1.0, 1.0), Vector3.UP, col)
		_add_tri_uv(st, p0, Vector2(0.0, 0.0), p2, Vector2(1.0, 1.0), p3, Vector2(0.0, 1.0), Vector3.UP, col)
	return st.commit()

static func build_grass_tuft_mesh() -> ArrayMesh:
	## 3 crossed grass cards (6 tris total) for subtle clearing & road-verge depth.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c_bot := Color(0.68, 0.68, 0.64)
	var c_top := Color(1.0, 0.98, 0.94)
	for i in range(3):
		var a: float = float(i) * (PI / 3.0)
		var dir := Vector3(cos(a) * 0.52, 0.0, sin(a) * 0.52)
		var h: float = 0.68
		var bl := -dir
		var br := dir
		var tl := -dir + Vector3(0.0, h, 0.0)
		var tr := dir + Vector3(0.0, h, 0.0)
		var n: Vector3 = Vector3(-sin(a), 0.25, cos(a)).normalized()
		_add_tri_vcols(st, tl, Vector2(0.0, 0.0), c_top, tr, Vector2(1.0, 0.0), c_top, br, Vector2(1.0, 1.0), c_bot, n)
		_add_tri_vcols(st, tl, Vector2(0.0, 0.0), c_top, br, Vector2(1.0, 1.0), c_bot, bl, Vector2(0.0, 1.0), c_bot, n)
	return st.commit()

static func build_pickup_mesh() -> ArrayMesh:
	## Compact supply bundle / crate batched across all 50 pickups in 1 MultiMesh draw call.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(st, Vector3(0.0, 0.26, 0.0), Vector3(0.56, 0.44, 0.50), Color(1.0, 1.0, 1.0), 1.0)
	_add_box(st, Vector3(0.0, 0.51, 0.0), Vector3(0.46, 0.08, 0.42), Color(0.84, 0.84, 0.84), 1.0)
	return st.commit()

static func build_campfire_mesh() -> ArrayMesh:
	## Fallback campfire mesh used only if stone_fire_pit.glb is unavailable.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := Color(0.42, 0.41, 0.39)
	var log_col := Color(0.31, 0.21, 0.14)
	for i in range(6):
		var a: float = float(i) * (TAU / 6.0)
		_add_box(st, Vector3(cos(a) * 0.58, 0.11, sin(a) * 0.58), Vector3(0.28, 0.22, 0.26), stone, 1.0)
	_add_box(st, Vector3(0.0, 0.14, 0.0), Vector3(0.76, 0.14, 0.16), log_col, 1.0)
	_add_box(st, Vector3(0.0, 0.16, 0.0), Vector3(0.16, 0.14, 0.76), log_col.darkened(0.12), 1.0)
	return st.commit()
