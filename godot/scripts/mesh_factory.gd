class_name MeshFactory
extends RefCounted

## Builds lightweight vertex-colored procedural ArrayMeshes and shared ES 3.0-friendly materials.
## All triangles use Godot 4 CW front-face orientation enforced mathematically by _add_tri().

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

static func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out_dir: Vector3, color: Color) -> void:
	# In Godot 4 (CW front face), (c - a) x (b - a) points along the front face normal.
	var n: Vector3 = (c - a).cross(b - a)
	var v1: Vector3 = b
	var v2: Vector3 = c
	if n.dot(out_dir) < 0.0:
		v1 = c
		v2 = b
		n = (v2 - a).cross(v1 - a)
	var norm: Vector3 = n.normalized() if n.length_squared() > 0.0000001 else out_dir.normalized()
	st.set_color(color)
	st.set_normal(norm)
	st.add_vertex(a)
	st.set_color(color)
	st.set_normal(norm)
	st.add_vertex(v1)
	st.set_color(color)
	st.set_normal(norm)
	st.add_vertex(v2)

static func _add_box(st: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	var h: Vector3 = size * 0.5
	var p000 := center + Vector3(-h.x, -h.y, -h.z)
	var p100 := center + Vector3( h.x, -h.y, -h.z)
	var p010 := center + Vector3(-h.x,  h.y, -h.z)
	var p110 := center + Vector3( h.x,  h.y, -h.z)
	var p001 := center + Vector3(-h.x, -h.y,  h.z)
	var p101 := center + Vector3( h.x, -h.y,  h.z)
	var p011 := center + Vector3(-h.x,  h.y,  h.z)
	var p111 := center + Vector3( h.x,  h.y,  h.z)

	var top_c := color.lightened(0.06)
	var bot_c := color.darkened(0.18)
	var side_c := color.darkened(0.04)

	# +Y top
	_add_tri(st, p010, p110, p111, Vector3.UP, top_c)
	_add_tri(st, p010, p111, p011, Vector3.UP, top_c)
	# -Y bottom
	_add_tri(st, p000, p101, p100, Vector3.DOWN, bot_c)
	_add_tri(st, p000, p001, p101, Vector3.DOWN, bot_c)
	# +Z front
	_add_tri(st, p011, p111, p101, Vector3.BACK, color)
	_add_tri(st, p011, p101, p001, Vector3.BACK, color)
	# -Z back
	_add_tri(st, p110, p010, p000, Vector3.FORWARD, side_c)
	_add_tri(st, p110, p000, p100, Vector3.FORWARD, side_c)
	# +X right
	_add_tri(st, p111, p110, p100, Vector3.RIGHT, side_c)
	_add_tri(st, p111, p100, p101, Vector3.RIGHT, side_c)
	# -X left
	_add_tri(st, p010, p011, p001, Vector3.LEFT, color)
	_add_tri(st, p010, p001, p000, Vector3.LEFT, color)

static func _add_prism(
	st: SurfaceTool,
	y_bot: float,
	y_top: float,
	r_bot: float,
	r_top: float,
	sides: int,
	col_bot: Color,
	col_top: Color,
	include_bottom: bool = false
) -> void:
	var step: float = TAU / float(sides)
	for i in range(sides):
		var a0: float = float(i) * step
		var a1: float = float(i + 1) * step
		var c0: float = cos(a0)
		var s0: float = sin(a0)
		var c1: float = cos(a1)
		var s1: float = sin(a1)
		var b0 := Vector3(c0 * r_bot, y_bot, s0 * r_bot)
		var b1 := Vector3(c1 * r_bot, y_bot, s1 * r_bot)
		var mid_a: float = a0 + step * 0.5
		var out_dir := Vector3(cos(mid_a), 0.25 if r_top < r_bot else 0.0, sin(mid_a)).normalized()
		var shade_col: Color = col_bot.lerp(col_top, 0.35 + 0.3 * (0.5 + 0.5 * cos(mid_a + 0.7)))
		if r_top <= 0.001:
			var apex := Vector3(0.0, y_top, 0.0)
			_add_tri(st, b0, b1, apex, out_dir, shade_col)
		else:
			var t0 := Vector3(c0 * r_top, y_top, s0 * r_top)
			var t1 := Vector3(c1 * r_top, y_top, s1 * r_top)
			_add_tri(st, t0, t1, b1, out_dir, shade_col)
			_add_tri(st, t0, b1, b0, out_dir, shade_col)
		if include_bottom:
			_add_tri(st, Vector3(0.0, y_bot, 0.0), b0, b1, Vector3.DOWN, col_bot.darkened(0.22))

static func _terrain_color(x: float, z: float, h: float) -> Color:
	var rf: float = WorldLayout.road_factor(x, z)
	var noise: float = sin(x * 0.14 + z * 0.09) * 0.5 + cos(x * 0.07 - z * 0.17) * 0.5
	var grass := Color(0.26, 0.29, 0.22)
	var dry := Color(0.33, 0.31, 0.24)
	var hill := Color(0.35, 0.34, 0.30)
	var asphalt := Color(0.20, 0.21, 0.22)
	var lane_mark := Color(0.50, 0.45, 0.32)

	var base: Color = grass.lerp(dry, clampf(0.45 + noise * 0.35, 0.0, 1.0))
	base = base.lerp(hill, clampf((h - 2.4) / 4.2, 0.0, 1.0))

	if rf > 0.0:
		var road_col: Color = asphalt.lightened(clampf(noise * 0.05, -0.03, 0.04))
		# Subtle faded dashed center stripe
		var curve: float = sin(x * 0.022) * 3.5 * clampf((absf(x) - 16.0) / 35.0, 0.0, 1.0)
		var dz: float = absf(z - (WorldLayout.ROAD_CENTER_Z + curve))
		if dz < 0.18 and fposmod(x + 200.0, 8.0) < 3.6:
			road_col = lane_mark
		base = base.lerp(road_col, rf)

	# Slightly darkened earth around shelter clearing
	var shelter_d: float = Vector2(x, z).length()
	if shelter_d < 13.0 and rf < 0.3:
		base = base.lerp(Color(0.30, 0.28, 0.24), clampf(1.0 - shelter_d / 13.0, 0.0, 0.65))

	return base

static func build_terrain_mesh(grid_res: int = 56) -> ArrayMesh:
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

			var h00: float = WorldLayout.sample_height(x0, z0)
			var h10: float = WorldLayout.sample_height(x1, z0)
			var h01: float = WorldLayout.sample_height(x0, z1)
			var h11: float = WorldLayout.sample_height(x1, z1)

			var p00 := Vector3(x0, h00, z0)
			var p10 := Vector3(x1, h10, z0)
			var p01 := Vector3(x0, h01, z1)
			var p11 := Vector3(x1, h11, z1)

			var mx: float = (x0 + x1) * 0.5
			var mz: float = (z0 + z1) * 0.5
			var mh: float = (h00 + h10 + h01 + h11) * 0.25
			var c: Color = _terrain_color(mx, mz, mh)

			_add_tri(st, p00, p10, p11, Vector3.UP, c)
			_add_tri(st, p00, p11, p01, Vector3.UP, c)

	st.generate_normals()
	return st.commit()

static func build_building_mesh() -> ArrayMesh:
	## Single merged vertex-colored mesh: cuts ~24 draw calls down to 1 main + 1 shadow pass.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var concrete := Color(0.47, 0.46, 0.43)
	var concrete_dark := Color(0.32, 0.31, 0.29)
	var rust := Color(0.39, 0.23, 0.16)
	var wood := Color(0.43, 0.31, 0.20)
	var trim := Color(0.24, 0.25, 0.26)

	var h: float = 3.6
	var t: float = WorldLayout.WALL_THICKNESS
	var hw: float = WorldLayout.BUILDING_HALF_W
	var hd: float = WorldLayout.BUILDING_HALF_D

	# Floor slab
	_add_box(st, Vector3(0.0, 0.06, 0.0), Vector3(hw * 2.0 + 0.5, 0.14, hd * 2.0 + 0.5), concrete_dark)
	# Back wall (-Z) with central window cutout
	_add_box(st, Vector3(-3.2, h * 0.5, -hd), Vector3(3.6, h, t), concrete)
	_add_box(st, Vector3(3.2, h * 0.5, -hd), Vector3(3.6, h, t), concrete)
	_add_box(st, Vector3(0.0, 0.55, -hd), Vector3(2.8, 1.1, t), concrete)
	_add_box(st, Vector3(0.0, h - 0.5, -hd), Vector3(2.8, 1.0, t), concrete)
	# Window sill
	_add_box(st, Vector3(0.0, 1.12, -hd), Vector3(2.9, 0.08, t + 0.14), trim)
	# Side walls (-X, +X)
	_add_box(st, Vector3(-hw, h * 0.5, 0.0), Vector3(t, h, hd * 2.0), concrete)
	_add_box(st, Vector3(hw, h * 0.5, 0.0), Vector3(t, h, hd * 2.0), concrete)
	# Front wall (+Z) around open doorway
	var seg_w: float = hw - WorldLayout.DOOR_HALF_W
	_add_box(st, Vector3(-(WorldLayout.DOOR_HALF_W + seg_w * 0.5), h * 0.5, hd), Vector3(seg_w, h, t), concrete)
	_add_box(st, Vector3((WorldLayout.DOOR_HALF_W + seg_w * 0.5), h * 0.5, hd), Vector3(seg_w, h, t), concrete)
	_add_box(st, Vector3(0.0, h - 0.65, hd), Vector3(WorldLayout.DOOR_HALF_W * 2.0, 1.3, t), concrete)
	# Door frame trim
	_add_box(st, Vector3(-WorldLayout.DOOR_HALF_W, 1.15, hd), Vector3(0.12, 2.3, t + 0.08), trim)
	_add_box(st, Vector3(WorldLayout.DOOR_HALF_W, 1.15, hd), Vector3(0.12, 2.3, t + 0.08), trim)
	# Rusted roof overhang
	_add_box(st, Vector3(0.0, h + 0.12, 0.0), Vector3(11.4, 0.24, 9.4), rust)
	# Interior workbench / crate
	_add_box(st, Vector3(0.0, 0.44, -2.5), Vector3(1.9, 0.76, 0.9), wood)
	_add_box(st, Vector3(-3.4, 0.36, 2.3), Vector3(0.7, 0.68, 0.7), wood.darkened(0.12))

	return st.commit()

static func build_tree_lod0_mesh() -> ArrayMesh:
	## Near-LOD pine tree: single merged vertex-colored mesh (6-sided trunk + 2 foliage cones).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var bark_b := Color(0.30, 0.22, 0.16)
	var bark_t := Color(0.39, 0.29, 0.21)
	var leaf_b := Color(0.17, 0.27, 0.19)
	var leaf_t := Color(0.24, 0.36, 0.23)

	_add_prism(st, -0.35, 3.6, 0.30, 0.17, 6, bark_b, bark_t, false)
	_add_prism(st, 2.3, 6.2, 2.15, 0.0, 6, leaf_b, leaf_t, true)
	_add_prism(st, 4.4, 8.1, 1.50, 0.0, 6, leaf_b.lightened(0.04), leaf_t.lightened(0.08), true)
	return st.commit()

static func build_tree_lod1_mesh() -> ArrayMesh:
	## Far-LOD pine tree: ultra-light silhouette (4-sided trunk + 1 cone, ~16 tris total).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var bark := Color(0.31, 0.23, 0.17)
	var leaf := Color(0.19, 0.29, 0.20)

	_add_prism(st, -0.35, 3.2, 0.28, 0.18, 4, bark, bark, false)
	_add_prism(st, 2.4, 7.8, 2.05, 0.0, 4, leaf, leaf.lightened(0.08), false)
	return st.commit()

static func build_rock_lod0_mesh() -> ArrayMesh:
	## Faceted low-poly angular rock (~20 tris).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var c_low := Color(0.36, 0.37, 0.38)
	var c_high := Color(0.50, 0.50, 0.49)
	_add_prism(st, -0.18, 0.46, 0.72, 0.56, 6, c_low, c_high, false)
	_add_prism(st, 0.46, 0.88, 0.56, 0.18, 6, c_high, c_high.lightened(0.06), false)
	# Cap top
	var top := Vector3(0.0, 0.96, 0.0)
	var step: float = TAU / 6.0
	for i in range(6):
		var a0: float = float(i) * step
		var a1: float = float(i + 1) * step
		var p0 := Vector3(cos(a0) * 0.18, 0.88, sin(a0) * 0.18)
		var p1 := Vector3(cos(a1) * 0.18, 0.88, sin(a1) * 0.18)
		_add_tri(st, p0, p1, top, Vector3.UP, c_high.lightened(0.08))
	return st.commit()

static func build_rock_lod1_mesh() -> ArrayMesh:
	## Far-LOD rock (~8 tris).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c_low := Color(0.38, 0.39, 0.40)
	var c_high := Color(0.49, 0.49, 0.48)
	_add_prism(st, -0.18, 0.86, 0.70, 0.0, 4, c_low, c_high, false)
	return st.commit()

static func build_pickup_mesh() -> ArrayMesh:
	## Compact supply bundle / crate batched across all 50 pickups in 1 MultiMesh draw call.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Neutral white vertex color so MultiMesh instance color fully tints each pickup type
	_add_box(st, Vector3(0.0, 0.28, 0.0), Vector3(0.56, 0.44, 0.56), Color(1.0, 1.0, 1.0))
	_add_box(st, Vector3(0.0, 0.53, 0.0), Vector3(0.42, 0.08, 0.42), Color(0.82, 0.82, 0.82))
	return st.commit()

static func build_campfire_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := Color(0.42, 0.41, 0.39)
	var log_col := Color(0.31, 0.21, 0.14)
	for i in range(6):
		var a: float = float(i) * (TAU / 6.0)
		_add_box(st, Vector3(cos(a) * 0.58, 0.11, sin(a) * 0.58), Vector3(0.28, 0.22, 0.26), stone)
	_add_box(st, Vector3(0.0, 0.14, 0.0), Vector3(0.76, 0.14, 0.16), log_col)
	_add_box(st, Vector3(0.0, 0.16, 0.0), Vector3(0.16, 0.14, 0.76), log_col.darkened(0.12))
	return st.commit()

static func build_player_mesh() -> ArrayMesh:
	## Single merged survivor character silhouette (1 draw call + 1 shadow pass).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var jacket := Color(0.24, 0.34, 0.41)
	var pants := Color(0.20, 0.20, 0.22)
	var pack := Color(0.44, 0.34, 0.22)
	var skin := Color(0.74, 0.65, 0.56)
	var visor := Color(0.92, 0.64, 0.18)

	# Boots / legs
	_add_box(st, Vector3(-0.13, 0.36, 0.0), Vector3(0.19, 0.72, 0.21), pants)
	_add_box(st, Vector3( 0.13, 0.36, 0.0), Vector3(0.19, 0.72, 0.21), pants)
	# Torso
	_add_box(st, Vector3(0.0, 1.06, 0.0), Vector3(0.48, 0.68, 0.28), jacket)
	# Backpack (+Z back)
	_add_box(st, Vector3(0.0, 1.08, 0.20), Vector3(0.36, 0.48, 0.16), pack)
	# Arms
	_add_box(st, Vector3(-0.33, 1.02, 0.0), Vector3(0.15, 0.58, 0.18), jacket.darkened(0.08))
	_add_box(st, Vector3( 0.33, 1.02, 0.0), Vector3(0.15, 0.58, 0.18), jacket.darkened(0.08))
	# Head + forward visor (-Z forward)
	_add_box(st, Vector3(0.0, 1.62, 0.0), Vector3(0.34, 0.34, 0.34), skin)
	_add_box(st, Vector3(0.0, 1.66, -0.17), Vector3(0.28, 0.09, 0.06), visor)
	return st.commit()
