class_name TownBuilder
extends RefCounted

## Builds the E3 abandoned rural town ("Millbrook Crossing") seamlessly attached to the eastern road.
## Uses modular low-draw-call merged SurfaceTool geometry and shared PBR textures for Adreno 612.
## Includes 3 fully enterable buildings (2 residential houses + 1 grocery shop) with furniture & collision,
## 4 exterior-only town buildings, paved/damaged roads, curbs, sidewalks, utility poles, streetlights,
## drooping overhead cables, fences, gates, weathered signs, and 3 abandoned parked vehicle wrecks.

const TOWN_TEX_DIR: String = "res://assets/town/textures/"

static func _load_town_tex(file_name: String) -> Texture2D:
	var path: String = TOWN_TEX_DIR + file_name
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path) as Texture2D
	return null

static func _make_tex_mat(
	tex: Texture2D,
	normal_tex: Texture2D = null,
	roughness_val: float = 0.92,
	metallic_val: float = 0.0,
	uv_scale: float = 1.0,
	tint: Color = Color.WHITE,
	orm_tex: Texture2D = null,
	enable_spec: bool = false
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	if tex != null:
		mat.albedo_texture = tex
	if normal_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = normal_tex
		mat.normal_scale = 0.85
	if orm_tex != null:
		mat.orm_texture = orm_tex
		mat.ao_enabled = true
		mat.ao_light_affect = 0.45
		mat.roughness = 1.0
		mat.metallic = 1.0
	else:
		mat.roughness = roughness_val
		mat.metallic = metallic_val
	mat.albedo_color = tint
	mat.vertex_color_use_as_albedo = true
	mat.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX if (enable_spec or orm_tex != null) else BaseMaterial3D.SPECULAR_DISABLED
	return mat

static func _add_trim_box(
	st: SurfaceTool,
	xform: Transform3D,
	center: Vector3,
	size: Vector3,
	band_idx: int,
	u_tile: float = 2.0,
	color: Color = Color.WHITE
) -> void:
	## Maps every face horizontally along one band of the 8-band 512x512 arch_trim sheet.
	var v0: float = (float(band_idx) + 0.08) / 8.0
	var v1: float = (float(band_idx) + 0.92) / 8.0
	var h: Vector3 = size * 0.5
	var local_pts: Array[Vector3] = [
		center + Vector3(-h.x, -h.y, -h.z), center + Vector3( h.x, -h.y, -h.z),
		center + Vector3(-h.x,  h.y, -h.z), center + Vector3( h.x,  h.y, -h.z),
		center + Vector3(-h.x, -h.y,  h.z), center + Vector3( h.x, -h.y,  h.z),
		center + Vector3(-h.x,  h.y,  h.z), center + Vector3( h.x,  h.y,  h.z)
	]
	var pts: Array[Vector3] = []
	for lp in local_pts:
		pts.append(xform * lp)
	var b := xform.basis.orthonormalized()
	var ux: float = maxf(0.2, size.x / maxf(u_tile, 0.2))
	var uz: float = maxf(0.2, size.z / maxf(u_tile, 0.2))
	var uy: float = maxf(0.2, size.y / maxf(u_tile, 0.2))
	var vx_u: float = ux if size.x >= size.z else uz
	# +Y / -Y
	MeshFactory._add_tri_uv(st, pts[2], Vector2(0.0, v0), pts[3], Vector2(vx_u, v0), pts[7], Vector2(vx_u, v1), b * Vector3.UP, color.lightened(0.04))
	MeshFactory._add_tri_uv(st, pts[2], Vector2(0.0, v0), pts[7], Vector2(vx_u, v1), pts[6], Vector2(0.0, v1), b * Vector3.UP, color.lightened(0.04))
	MeshFactory._add_tri_uv(st, pts[0], Vector2(0.0, v0), pts[5], Vector2(vx_u, v1), pts[1], Vector2(vx_u, v0), b * Vector3.DOWN, color.darkened(0.14))
	MeshFactory._add_tri_uv(st, pts[0], Vector2(0.0, v0), pts[4], Vector2(0.0, v1), pts[5], Vector2(vx_u, v1), b * Vector3.DOWN, color.darkened(0.14))
	# +Z / -Z
	var u_fb: float = ux if size.x >= size.y else uy
	MeshFactory._add_tri_uv(st, pts[6], Vector2(0.0, v0), pts[7], Vector2(u_fb, v0), pts[5], Vector2(u_fb, v1), b * Vector3.BACK, color)
	MeshFactory._add_tri_uv(st, pts[6], Vector2(0.0, v0), pts[5], Vector2(u_fb, v1), pts[4], Vector2(0.0, v1), b * Vector3.BACK, color)
	MeshFactory._add_tri_uv(st, pts[3], Vector2(0.0, v0), pts[2], Vector2(u_fb, v0), pts[0], Vector2(u_fb, v1), b * Vector3.FORWARD, color.darkened(0.04))
	MeshFactory._add_tri_uv(st, pts[3], Vector2(0.0, v0), pts[0], Vector2(u_fb, v1), pts[1], Vector2(0.0, v1), b * Vector3.FORWARD, color.darkened(0.04))
	# +X / -X
	var u_lr: float = uz if size.z >= size.y else uy
	MeshFactory._add_tri_uv(st, pts[7], Vector2(0.0, v0), pts[3], Vector2(u_lr, v0), pts[1], Vector2(u_lr, v1), b * Vector3.RIGHT, color.darkened(0.04))
	MeshFactory._add_tri_uv(st, pts[7], Vector2(0.0, v0), pts[1], Vector2(u_lr, v1), pts[5], Vector2(0.0, v1), b * Vector3.RIGHT, color.darkened(0.04))
	MeshFactory._add_tri_uv(st, pts[2], Vector2(0.0, v0), pts[6], Vector2(u_lr, v0), pts[4], Vector2(u_lr, v1), b * Vector3.LEFT, color)
	MeshFactory._add_tri_uv(st, pts[2], Vector2(0.0, v0), pts[4], Vector2(u_lr, v1), pts[0], Vector2(0.0, v1), b * Vector3.LEFT, color)

static func _add_atlas_box(
	st: SurfaceTool,
	xform: Transform3D,
	center: Vector3,
	size: Vector3,
	quad_idx: int,
	color: Color = Color.WHITE
) -> void:
	## Maps every face into the safe inner region of one quadrant of the 512x512 2x2 env_props_atlas.
	var qx: int = quad_idx % 2
	var qy: int = quad_idx / 2
	var u0: float = 0.04 + float(qx) * 0.50
	var u1: float = 0.46 + float(qx) * 0.50
	var v0: float = 0.04 + float(qy) * 0.50
	var v1: float = 0.46 + float(qy) * 0.50
	var h: Vector3 = size * 0.5
	var local_pts: Array[Vector3] = [
		center + Vector3(-h.x, -h.y, -h.z), center + Vector3( h.x, -h.y, -h.z),
		center + Vector3(-h.x,  h.y, -h.z), center + Vector3( h.x,  h.y, -h.z),
		center + Vector3(-h.x, -h.y,  h.z), center + Vector3( h.x, -h.y,  h.z),
		center + Vector3(-h.x,  h.y,  h.z), center + Vector3( h.x,  h.y,  h.z)
	]
	var pts: Array[Vector3] = []
	for lp in local_pts:
		pts.append(xform * lp)
	var b := xform.basis.orthonormalized()
	var uv00 := Vector2(u0, v0); var uv10 := Vector2(u1, v0)
	var uv01 := Vector2(u0, v1); var uv11 := Vector2(u1, v1)
	MeshFactory._add_tri_uv(st, pts[2], uv00, pts[3], uv10, pts[7], uv11, b * Vector3.UP, color.lightened(0.04))
	MeshFactory._add_tri_uv(st, pts[2], uv00, pts[7], uv11, pts[6], uv01, b * Vector3.UP, color.lightened(0.04))
	MeshFactory._add_tri_uv(st, pts[0], uv00, pts[5], uv11, pts[1], uv10, b * Vector3.DOWN, color.darkened(0.14))
	MeshFactory._add_tri_uv(st, pts[0], uv00, pts[4], uv01, pts[5], uv11, b * Vector3.DOWN, color.darkened(0.14))
	MeshFactory._add_tri_uv(st, pts[6], uv00, pts[7], uv10, pts[5], uv11, b * Vector3.BACK, color)
	MeshFactory._add_tri_uv(st, pts[6], uv00, pts[5], uv11, pts[4], uv01, b * Vector3.BACK, color)
	MeshFactory._add_tri_uv(st, pts[3], uv00, pts[2], uv10, pts[0], uv11, b * Vector3.FORWARD, color.darkened(0.04))
	MeshFactory._add_tri_uv(st, pts[3], uv00, pts[0], uv11, pts[1], uv01, b * Vector3.FORWARD, color.darkened(0.04))
	MeshFactory._add_tri_uv(st, pts[7], uv00, pts[3], uv10, pts[1], uv11, b * Vector3.RIGHT, color.darkened(0.04))
	MeshFactory._add_tri_uv(st, pts[7], uv00, pts[1], uv11, pts[5], uv01, b * Vector3.RIGHT, color.darkened(0.04))
	MeshFactory._add_tri_uv(st, pts[2], uv00, pts[6], uv10, pts[4], uv11, b * Vector3.LEFT, color)
	MeshFactory._add_tri_uv(st, pts[2], uv00, pts[4], uv11, pts[0], uv01, b * Vector3.LEFT, color)

static func _make_glass_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.29, 0.30, 0.56)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.25
	mat.metallic = 0.20
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

static func _add_oriented_box(
	st: SurfaceTool,
	xform: Transform3D,
	center: Vector3,
	size: Vector3,
	color: Color,
	uv_tile: float = 2.4
) -> void:
	var h: Vector3 = size * 0.5
	var local_pts: Array[Vector3] = [
		center + Vector3(-h.x, -h.y, -h.z),
		center + Vector3( h.x, -h.y, -h.z),
		center + Vector3(-h.x,  h.y, -h.z),
		center + Vector3( h.x,  h.y, -h.z),
		center + Vector3(-h.x, -h.y,  h.z),
		center + Vector3( h.x, -h.y,  h.z),
		center + Vector3(-h.x,  h.y,  h.z),
		center + Vector3( h.x,  h.y,  h.z)
	]
	var pts: Array[Vector3] = []
	for lp in local_pts:
		pts.append(xform * lp)
	var b := xform.basis.orthonormalized()
	var ux: float = size.x / uv_tile
	var uy: float = size.y / uv_tile
	var uz: float = size.z / uv_tile
	var u00 := Vector2.ZERO
	var u_x := Vector2(ux, 0.0); var u_z := Vector2(0.0, uz); var u_xz := Vector2(ux, uz)
	var u_y := Vector2(0.0, uy); var u_xy := Vector2(ux, uy)
	var u_zl := Vector2(uz, 0.0); var u_zy := Vector2(uz, uy)

	# +Y top
	MeshFactory._add_tri_uv(st, pts[2], u00, pts[3], u_x, pts[7], u_xz, b * Vector3.UP, color.lightened(0.04))
	MeshFactory._add_tri_uv(st, pts[2], u00, pts[7], u_xz, pts[6], u_z, b * Vector3.UP, color.lightened(0.04))
	# -Y bottom
	MeshFactory._add_tri_uv(st, pts[0], u00, pts[5], u_xz, pts[1], u_x, b * Vector3.DOWN, color.darkened(0.14))
	MeshFactory._add_tri_uv(st, pts[0], u00, pts[4], u_z, pts[5], u_xz, b * Vector3.DOWN, color.darkened(0.14))
	# +Z
	MeshFactory._add_tri_uv(st, pts[6], u00, pts[7], u_x, pts[5], u_xy, b * Vector3.BACK, color)
	MeshFactory._add_tri_uv(st, pts[6], u00, pts[5], u_xy, pts[4], u_y, b * Vector3.BACK, color)
	# -Z
	MeshFactory._add_tri_uv(st, pts[3], u00, pts[2], u_x, pts[0], u_xy, b * Vector3.FORWARD, color.darkened(0.04))
	MeshFactory._add_tri_uv(st, pts[3], u00, pts[0], u_xy, pts[1], u_y, b * Vector3.FORWARD, color.darkened(0.04))
	# +X
	MeshFactory._add_tri_uv(st, pts[7], u00, pts[3], u_zl, pts[1], u_zy, b * Vector3.RIGHT, color.darkened(0.04))
	MeshFactory._add_tri_uv(st, pts[7], u00, pts[1], u_zy, pts[5], u_y, b * Vector3.RIGHT, color.darkened(0.04))
	# -X
	MeshFactory._add_tri_uv(st, pts[2], u00, pts[6], u_zl, pts[4], u_zy, b * Vector3.LEFT, color)
	MeshFactory._add_tri_uv(st, pts[2], u00, pts[4], u_zy, pts[0], u_y, b * Vector3.LEFT, color)

static func _add_gable_roof(
	st: SurfaceTool,
	xform: Transform3D,
	w: float,
	d: float,
	eave_y: float,
	peak_h: float,
	overhang: float,
	color: Color
) -> void:
	var hx: float = w * 0.5 + overhang
	var hz: float = d * 0.5 + overhang
	var ridge_y: float = eave_y + peak_h
	var fl := xform * Vector3(-hx, eave_y, hz)
	var fr := xform * Vector3( hx, eave_y, hz)
	var bl := xform * Vector3(-hx, eave_y, -hz)
	var br := xform * Vector3( hx, eave_y, -hz)
	var rl := xform * Vector3(-hx, ridge_y, 0.0)
	var rr := xform * Vector3( hx, ridge_y, 0.0)
	var b := xform.basis.orthonormalized()
	var uv_w: float = (hx * 2.0) / 2.6
	var uv_s: float = sqrt(hz * hz + peak_h * peak_h) / 2.2
	# Front slope
	var n_f: Vector3 = (b * Vector3(0.0, hz, peak_h)).normalized()
	MeshFactory._add_tri_uv(st, rl, Vector2(0, 0), rr, Vector2(uv_w, 0), fr, Vector2(uv_w, uv_s), n_f, color)
	MeshFactory._add_tri_uv(st, rl, Vector2(0, 0), fr, Vector2(uv_w, uv_s), fl, Vector2(0, uv_s), n_f, color)
	# Back slope
	var n_b: Vector3 = (b * Vector3(0.0, hz, -peak_h)).normalized()
	MeshFactory._add_tri_uv(st, rr, Vector2(0, 0), rl, Vector2(uv_w, 0), bl, Vector2(uv_w, uv_s), n_b, color.darkened(0.06))
	MeshFactory._add_tri_uv(st, rr, Vector2(0, 0), bl, Vector2(uv_w, uv_s), br, Vector2(0, uv_s), n_b, color.darkened(0.06))
	# Undersides so looking up from porch never looks hollow
	MeshFactory._add_tri_uv(st, rl, Vector2(0, 0), fl, Vector2(0, uv_s), fr, Vector2(uv_w, uv_s), b * Vector3.DOWN, color.darkened(0.28))
	MeshFactory._add_tri_uv(st, rl, Vector2(0, 0), fr, Vector2(uv_w, uv_s), rr, Vector2(uv_w, 0), b * Vector3.DOWN, color.darkened(0.28))
	MeshFactory._add_tri_uv(st, rr, Vector2(0, 0), br, Vector2(0, uv_s), bl, Vector2(uv_w, uv_s), b * Vector3.DOWN, color.darkened(0.28))
	MeshFactory._add_tri_uv(st, rr, Vector2(0, 0), bl, Vector2(uv_w, uv_s), rl, Vector2(uv_w, 0), b * Vector3.DOWN, color.darkened(0.28))
	# Gable end triangles
	MeshFactory._add_tri_uv(st, fl, Vector2(0, 0), bl, Vector2(1.8, 0), rl, Vector2(0.9, 1.0), b * Vector3.LEFT, color.darkened(0.14))
	MeshFactory._add_tri_uv(st, br, Vector2(0, 0), fr, Vector2(1.8, 0), rr, Vector2(0.9, 1.0), b * Vector3.RIGHT, color.darkened(0.14))

static func _add_wall_box_world(layout: WorldLayout, xform: Transform3D, local_cx: float, local_cz: float, hx: float, hz: float) -> void:
	var wc: Vector3 = xform * Vector3(local_cx, 0.0, local_cz)
	# Axis-aligned buildings (rotations are multiples of 90 deg)
	var fx: Vector3 = xform.basis * Vector3(hx, 0.0, 0.0)
	var fz: Vector3 = xform.basis * Vector3(0.0, 0.0, hz)
	var whx: float = absf(fx.x) + absf(fz.x)
	var whz: float = absf(fx.z) + absf(fz.z)
	layout.add_wall_box(wc.x, wc.z, whx, whz)

static func build_town(parent: Node3D, layout: WorldLayout) -> Dictionary:
	var root := Node3D.new()
	root.name = "AbandonedTown_Millbrook"
	parent.add_child(root)

	var concrete_tex := MeshFactory.load_tex("concrete_albedo.jpg")
	var concrete_n := MeshFactory.load_tex("concrete_normal.jpg")
	var concrete_orm := MeshFactory.load_tex("concrete_orm.png")
	var wood_tex := MeshFactory.load_tex("wood_albedo.jpg")
	var wood_n := MeshFactory.load_tex("wood_normal.jpg")
	var wood_orm := MeshFactory.load_tex("wood_orm.png")
	var rust_tex := MeshFactory.load_tex("rust_roof_albedo.jpg")
	var rust_n := MeshFactory.load_tex("rust_roof_normal.jpg")
	var rust_orm := MeshFactory.load_tex("rust_roof_orm.png")
	var road_n := MeshFactory.load_tex("road_normal.jpg")
	var asphalt_tex := _load_town_tex("asphalt_town_albedo.jpg")
	var asphalt_n := _load_town_tex("asphalt_town_normal.jpg")
	var asphalt_orm := _load_town_tex("asphalt_town_orm.png")
	var siding_tex := _load_town_tex("siding_albedo.jpg")
	var siding_n := _load_town_tex("siding_normal.jpg")
	var siding_orm := _load_town_tex("siding_orm.png")
	var brick_tex := _load_town_tex("brick_albedo.jpg")
	var brick_n := _load_town_tex("brick_normal.jpg")
	var brick_orm := _load_town_tex("brick_orm.png")
	var trim_tex := _load_town_tex("arch_trim_albedo.png")
	var trim_n := _load_town_tex("arch_trim_normal.png")
	var trim_orm := _load_town_tex("arch_trim_orm.png")
	var atlas_tex := _load_town_tex("env_props_atlas_albedo.png")
	var atlas_n := _load_town_tex("env_props_atlas_normal.png")
	var atlas_orm := _load_town_tex("env_props_atlas_orm.png")

	var mat_concrete := _make_tex_mat(concrete_tex, concrete_n, 0.94, 0.0, 1.0, Color.WHITE, concrete_orm)
	var mat_siding := _make_tex_mat(siding_tex, siding_n if siding_n != null else wood_n, 0.92, 0.0, 1.0, Color.WHITE, siding_orm)
	var mat_brick := _make_tex_mat(brick_tex, brick_n if brick_n != null else concrete_n, 0.94, 0.0, 1.0, Color.WHITE, brick_orm)
	var mat_wood := _make_tex_mat(wood_tex, wood_n, 0.91, 0.0, 1.0, Color.WHITE, wood_orm)
	var mat_roof := _make_tex_mat(rust_tex, rust_n, 0.80, 0.25, 1.0, Color.WHITE, rust_orm, true)
	var mat_asphalt := _make_tex_mat(asphalt_tex, asphalt_n if asphalt_n != null else road_n, 0.90, 0.0, 1.0, Color.WHITE, asphalt_orm)
	var mat_trim := _make_tex_mat(trim_tex, trim_n, 0.78, 0.22, 1.0, Color.WHITE, trim_orm, true)
	var mat_atlas := _make_tex_mat(atlas_tex, atlas_n, 0.82, 0.18, 1.0, Color.WHITE, atlas_orm, true)
	var mat_glass := _make_glass_mat()
	var mat_cable := MeshFactory.make_unshaded_color_material(Color(0.08, 0.08, 0.09))
	var mat_paint := MeshFactory.make_matte_vertex_material()
	mat_paint.roughness = 0.62
	mat_paint.metallic = 0.24
	mat_paint.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX

	# Shared town geometry buckets (minimizes draw calls drastically!)
	var st_conc := SurfaceTool.new(); st_conc.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_side := SurfaceTool.new(); st_side.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_brick := SurfaceTool.new(); st_brick.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_wood := SurfaceTool.new(); st_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_roof := SurfaceTool.new(); st_roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_asph := SurfaceTool.new(); st_asph.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_glass := SurfaceTool.new(); st_glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_cable := SurfaceTool.new(); st_cable.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_paint := SurfaceTool.new(); st_paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_trim := SurfaceTool.new(); st_trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_atlas := SurfaceTool.new(); st_atlas.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Paved Main Street, Cross-Street, Sidewalks, Curbs & Damaged Asphalt Patches
	_build_roads_and_sidewalks(st_asph, st_conc)

	# 2. Enterable Residential House A — Colonial Cottage (38.5, 3.2, facing +Z south)
	var ty: float = WorldLayout.TOWN_TARGET_ELEV
	_build_enterable_house_a(layout, st_side, st_conc, st_wood, st_roof, st_glass, Vector3(38.5, ty, 3.2), 0.0)
	layout.register_building_meta("house_a", "House A", 38.5, 3.2, 10.0, 8.0, "house", true)

	# 3. Enterable Residential House B — Weathered Farmhouse (63.0, 30.0, facing -Z north)
	_build_enterable_house_b(layout, st_side, st_conc, st_wood, st_roof, st_glass, Vector3(63.0, ty, 30.0), PI)
	layout.register_building_meta("house_b", "House B", 63.0, 30.0, 11.0, 8.5, "house", true)

	# 4. Enterable Commercial Shop — Millbrook Grocery (63.0, 3.5, facing +Z south)
	_build_enterable_shop(layout, st_brick, st_conc, st_wood, st_roof, st_glass, Vector3(63.0, ty, 3.5), 0.0)
	layout.register_building_meta("shop_main", "Grocery", 63.0, 3.5, 12.0, 8.5, "shop", true)

	# 5. Exterior Town Buildings (larger public building + garage workshop + cottage + shed)
	_build_exterior_community_hall(layout, st_brick, st_conc, st_wood, st_roof, st_glass, Vector3(36.0, ty, 30.5), PI)
	layout.register_building_meta("community_hall", "Hall", 36.0, 30.5, 14.0, 10.0, "public", false)

	_build_exterior_garage(layout, st_conc, st_roof, st_wood, st_glass, Vector3(77.5, ty, 4.2), 0.0)
	layout.register_building_meta("garage_workshop", "Garage", 77.5, 4.2, 10.0, 8.4, "garage", false)

	_build_exterior_house_c(layout, st_side, st_conc, st_wood, st_roof, st_glass, Vector3(78.0, ty, 28.0), PI)
	layout.register_building_meta("house_c", "House C", 78.0, 28.0, 8.4, 7.4, "house", false)

	_build_exterior_shed(layout, st_wood, st_roof, st_conc, Vector3(28.0, ty, 5.0), 0.0)
	layout.register_building_meta("shed_store", "Shed", 28.0, 5.0, 5.8, 4.8, "shed", false)

	# 5b. Expanded Millbrook District — fills out the town silhouette & highway corridor (zero extra draw calls!)
	_build_town_expansion(layout, root, st_conc, st_asph, st_side, st_brick, st_wood, st_roof, st_glass, st_paint, st_cable)

	# 6. Yard Fences, Garden Walls & Open Driveway Gates
	_build_fences_and_walls(layout, st_wood, st_conc)

	# 7. Utility Poles, Streetlight Hoods & Overhead Catenary Cables
	_build_poles_and_cables(layout, st_wood, st_roof, st_cable)

	# 8. Abandoned Parked Vehicle Wrecks along town curbs, garage apron & expanded blocks
	_build_parked_wreck(layout, st_paint, st_glass, Vector3(32.5, ty, 10.6), -0.18, Color(0.32, 0.36, 0.28), false) # Rusted olive sedan
	_build_parked_wreck(layout, st_paint, st_glass, Vector3(73.0, ty, 21.8), PI + 0.10, Color(0.24, 0.29, 0.38), false) # Faded navy hatchback
	_build_parked_wreck(layout, st_paint, st_glass, Vector3(77.5, ty, 11.45), 0.24, Color(0.42, 0.22, 0.20), true) # Oxidized maroon pickup
	_build_parked_wreck(layout, st_paint, st_glass, Vector3(60.2, WorldLayout.sample_height(60.2, -5.6), -5.6), -0.35, Color(0.44, 0.40, 0.30), false) # Motel alley beige sedan
	_build_parked_wreck(layout, st_paint, st_glass, Vector3(95.2, WorldLayout.sample_height(95.2, 22.8), 22.8), PI * 0.5 + 0.12, Color(0.26, 0.34, 0.32), true) # Service station pickup
	_build_parked_wreck(layout, st_paint, st_glass, Vector3(38.0, WorldLayout.sample_height(38.0, 38.8), 38.8), 0.42, Color(0.38, 0.26, 0.24), false) # South lane rusted coupe

	# 8b. Architectural Trim Sheet dressing & 2x2 Prop Atlas instances (curb lips, fascias, frames, crates, dumpsters, barriers, utility boxes)
	_build_town_trim_and_atlas(layout, ty, st_trim, st_atlas)

	# Commit batched town meshes (11 static draws for the ENTIRE town; no origin-distance culling!)
	var mesh_count: int = 0
	mesh_count += _add_committed_mesh(root, "TownRoadsAsphalt", st_asph, mat_asphalt, false, true)
	mesh_count += _add_committed_mesh(root, "TownConcrete", st_conc, mat_concrete, true, true)
	mesh_count += _add_committed_mesh(root, "TownSiding", st_side, mat_siding, true, true)
	mesh_count += _add_committed_mesh(root, "TownBrick", st_brick, mat_brick, true, true)
	mesh_count += _add_committed_mesh(root, "TownTimberProps", st_wood, mat_wood, false, true)
	mesh_count += _add_committed_mesh(root, "TownRoofsMetal", st_roof, mat_roof, true, true)
	mesh_count += _add_committed_mesh(root, "TownArchTrim", st_trim, mat_trim, false, true)
	mesh_count += _add_committed_mesh(root, "TownAtlasProps", st_atlas, mat_atlas, true, true)
	mesh_count += _add_committed_mesh(root, "TownWindowsGlass", st_glass, mat_glass, false, false)
	mesh_count += _add_committed_mesh(root, "TownOverheadCables", st_cable, mat_cable, false, false)
	mesh_count += _add_committed_mesh(root, "TownWreckedVehicles", st_paint, mat_paint, true, false)

	# 9. Weathered Signs (separate crisp textured panels)
	_add_sign_board(root, "SignMillbrook", "sign_millbrook.png", Vector3(21.5, WorldLayout.sample_height(21.5, 9.8) + 1.85, 9.8), Vector2(2.6, 1.3), -PI * 0.5)
	_add_sign_board(root, "SignGrocery", "sign_grocery.png", Vector3(63.0, ty + 3.85, 7.92), Vector2(5.6, 1.4), 0.0)
	_add_sign_board(root, "SignCommunity", "sign_community.png", Vector3(36.0, ty + 4.35, 25.32), Vector2(5.8, 1.45), PI)
	_add_stop_sign(root, layout, "StopSign_NW", Vector3(45.8, ty, 12.0), -PI * 0.5)
	_add_stop_sign(root, layout, "StopSign_SE", Vector3(54.4, ty, 21.8), PI * 0.5)

	# 10. Selective static BoxOccluder3D instances on major solid opaque town buildings
	#     (enterable houses/shop intentionally excluded so doorways & interiors never clip out)
	var occ_count: int = 0
	occ_count += _add_box_occluder(root, "Occ_CommunityHall", Vector3(36.0, ty + 2.75, 30.5), Vector3(13.6, 5.5, 9.6))
	occ_count += _add_box_occluder(root, "Occ_GarageWorkshop", Vector3(77.5, ty + 1.80, 4.2), Vector3(9.6, 3.6, 8.0))
	var my_motel: float = WorldLayout.sample_height(66.0, -12.2)
	occ_count += _add_box_occluder(root, "Occ_MotelRow", Vector3(66.0, my_motel + 2.60, -12.2), Vector3(15.6, 5.2, 6.4))
	var my_hw: float = WorldLayout.sample_height(34.0, -13.0)
	occ_count += _add_box_occluder(root, "Occ_HardwareStore", Vector3(34.0, my_hw + 1.90, -13.0), Vector3(11.6, 3.8, 7.2))

	# 11. Emissive streetlight globes + subtle additive ground light cones (6 key poles)
	var lamp_emit_mat := StandardMaterial3D.new()
	lamp_emit_mat.albedo_color = Color(1.0, 0.86, 0.62)
	lamp_emit_mat.emission_enabled = true
	lamp_emit_mat.emission = Color(1.0, 0.78, 0.44)
	lamp_emit_mat.emission_energy_multiplier = 0.15
	lamp_emit_mat.roughness = 0.35
	lamp_emit_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var cone_mat := StandardMaterial3D.new()
	cone_mat.albedo_color = Color(1.0, 0.82, 0.48, 0.14)
	cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cone_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cone_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var globe_mesh := SphereMesh.new()
	globe_mesh.radius = 0.22; globe_mesh.height = 0.24; globe_mesh.radial_segments = 6; globe_mesh.rings = 3
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.22; cone_mesh.bottom_radius = 2.85; cone_mesh.height = 5.4; cone_mesh.radial_segments = 8; cone_mesh.rings = 1
	cone_mesh.cap_top = false; cone_mesh.cap_bottom = false

	var key_poles: Array[Vector2] = [
		Vector2(35.0, 10.6), Vector2(45.5, 11.4), Vector2(56.0, 11.4),
		Vector2(69.5, 11.4), Vector2(45.5, 23.0), Vector2(56.0, 23.2)
	]
	var light_cones: Array[MeshInstance3D] = []
	for kpi in range(key_poles.size()):
		var pc: Vector2 = key_poles[kpi]
		var gy: float = WorldLayout.sample_height(pc.x, pc.y)
		var arm_dir: float = 1.0 if pc.y < 16.0 else -1.0
		var lx: float = pc.x
		var lz: float = pc.y + arm_dir * 1.42
		var g_mi := MeshInstance3D.new()
		g_mi.name = "StreetLampGlobe_%d" % kpi
		g_mi.mesh = globe_mesh
		g_mi.material_override = lamp_emit_mat
		g_mi.position = Vector3(lx, gy + 5.52, lz)
		g_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(g_mi)
		var c_mi := MeshInstance3D.new()
		c_mi.name = "StreetLampCone_%d" % kpi
		c_mi.mesh = cone_mesh
		c_mi.material_override = cone_mat
		c_mi.position = Vector3(lx, gy + 2.80, lz)
		c_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c_mi.visible = false
		root.add_child(c_mi)
		light_cones.append(c_mi)

	# 12. Shadowless warm interior fill lights inside all 3 enterable town buildings (Grocery, House A, House B)
	var shop_light := OmniLight3D.new()
	shop_light.name = "ShopInteriorFillLight"
	shop_light.position = Vector3(63.0, ty + 3.0, 3.5)
	shop_light.light_color = Color(1.0, 0.80, 0.52)
	shop_light.light_energy = 0.0
	shop_light.omni_range = 10.5
	shop_light.omni_attenuation = 1.4
	shop_light.shadow_enabled = false
	shop_light.visible = false
	root.add_child(shop_light)

	var ha_light := OmniLight3D.new()
	ha_light.name = "HouseAInteriorFillLight"
	ha_light.position = Vector3(38.5, ty + 2.7, 3.2)
	ha_light.light_color = Color(1.0, 0.78, 0.48)
	ha_light.light_energy = 0.0
	ha_light.omni_range = 8.5
	ha_light.omni_attenuation = 1.45
	ha_light.shadow_enabled = false
	ha_light.visible = false
	root.add_child(ha_light)

	var hb_light := OmniLight3D.new()
	hb_light.name = "HouseBInteriorFillLight"
	hb_light.position = Vector3(63.0, ty + 2.7, 30.0)
	hb_light.light_color = Color(1.0, 0.76, 0.46)
	hb_light.light_energy = 0.0
	hb_light.omni_range = 9.0
	hb_light.omni_attenuation = 1.45
	hb_light.shadow_enabled = false
	hb_light.visible = false
	root.add_child(hb_light)

	var tex_loaded: int = 0
	for t in [concrete_tex, wood_tex, rust_tex, asphalt_tex, siding_tex, brick_tex, trim_tex, atlas_tex]:
		if t != null:
			tex_loaded += 1

	return {
		"instantiated": mesh_count >= 8,
		"meshes_created": mesh_count,
		"textures_loaded": tex_loaded,
		"enterable_buildings": 3,
		"exterior_buildings": 12,
		"total_buildings": layout.buildings_meta.size(),
		"parked_wrecks": 6,
		"utility_poles": 10,
		"occluder_count": occ_count,
		"night_light_mats": [lamp_emit_mat],
		"light_cones": light_cones,
		"interior_lights": [shop_light, ha_light, hb_light],
		"wet_mats": [
			{"mat": mat_asphalt, "wet_rough": 0.24, "darken": 0.64},
			{"mat": mat_concrete, "wet_rough": 0.36, "darken": 0.72},
			{"mat": mat_roof, "wet_rough": 0.28, "darken": 0.74},
			{"mat": mat_trim, "wet_rough": 0.30, "darken": 0.76},
			{"mat": mat_atlas, "wet_rough": 0.34, "darken": 0.76}
		]
	}

static func _build_town_trim_and_atlas(layout: WorldLayout, ty: float, st_trim: SurfaceTool, st_atlas: SurfaceTool) -> void:
	# 1. Curb lips & concrete cornice borders (trim band 7 = curb, band 0 = cornice, band 3 = fascia, band 1/2 = frames, band 6 = hazard)
	for cx in [34.0, 56.0, 74.0]:
		_add_trim_box(st_trim, Transform3D.IDENTITY, Vector3(cx, ty + 0.14, 12.18), Vector3(16.0, 0.24, 0.22), 7, 2.4)
		_add_trim_box(st_trim, Transform3D.IDENTITY, Vector3(cx, ty + 0.14, 21.82), Vector3(16.0, 0.24, 0.22), 7, 2.4)

	# House A facade cornice, roof fascia, door frame & window trims
	var ha_xf := Transform3D(Basis.IDENTITY, Vector3(38.5, ty, 3.2))
	_add_trim_box(st_trim, ha_xf, Vector3(0.0, 0.22, 4.04), Vector3(10.1, 0.36, 0.14), 0, 2.2)
	_add_trim_box(st_trim, ha_xf, Vector3(0.0, 3.55, 4.18), Vector3(10.6, 0.24, 0.16), 3, 2.6)
	_add_trim_box(st_trim, ha_xf, Vector3(0.0, 2.38, 4.06), Vector3(1.55, 0.18, 0.18), 2, 1.4)
	for wx in [-2.6, 2.6]:
		_add_trim_box(st_trim, ha_xf, Vector3(wx, 1.05, 4.06), Vector3(1.65, 0.14, 0.16), 1, 1.4)
		_add_trim_box(st_trim, ha_xf, Vector3(wx, 2.30, 4.06), Vector3(1.65, 0.14, 0.16), 1, 1.4)

	# Grocery Shop concrete coping, galvanized fascia, storefront window trims & door casing
	var sh_xf := Transform3D(Basis.IDENTITY, Vector3(63.0, ty, 3.5))
	_add_trim_box(st_trim, sh_xf, Vector3(0.0, 4.55, 4.30), Vector3(12.3, 0.34, 0.22), 0, 2.4)
	_add_trim_box(st_trim, sh_xf, Vector3(0.0, 3.12, 4.86), Vector3(12.4, 0.24, 0.18), 3, 2.6)
	_add_trim_box(st_trim, sh_xf, Vector3(0.0, 2.42, 4.32), Vector3(1.9, 0.20, 0.18), 2, 1.4)
	for sx in [-3.4, 3.4]:
		_add_trim_box(st_trim, sh_xf, Vector3(sx, 0.90, 4.32), Vector3(3.1, 0.16, 0.18), 1, 2.0)

	# Garage workshop hazard stripe threshold + steel roof beam header
	var ga_xf := Transform3D(Basis.IDENTITY, Vector3(77.5, ty, 4.2))
	_add_trim_box(st_trim, ga_xf, Vector3(0.0, 3.66, 4.24), Vector3(10.3, 0.28, 0.20), 4, 2.2)
	_add_trim_box(st_trim, ga_xf, Vector3(-3.8, 0.85, 4.28), Vector3(0.32, 1.65, 0.18), 6, 1.4)
	_add_trim_box(st_trim, ga_xf, Vector3( 3.8, 0.85, 4.28), Vector3(0.32, 1.65, 0.18), 6, 1.4)

	# Community Hall facade cornice & fascia + Motel fascia beam
	var ch_xf := Transform3D(Basis(Vector3.UP, PI), Vector3(36.0, ty, 30.5))
	_add_trim_box(st_trim, ch_xf, Vector3(0.0, 5.10, 5.08), Vector3(14.3, 0.36, 0.22), 0, 2.4)
	var mt_y: float = WorldLayout.sample_height(66.0, -12.2)
	var mt_xf := Transform3D(Basis.IDENTITY, Vector3(66.0, mt_y, -12.2))
	_add_trim_box(st_trim, mt_xf, Vector3(0.0, 5.72, 4.24), Vector3(16.6, 0.28, 0.20), 3, 2.8)

	# 2. Atlas-mapped street & yard props (quad 0 = wood crate, 1 = corrugated metal dumpster, 2 = concrete jersey barrier, 3 = utility electrical cabinet)
	var atlas_crates: Array[Vector3] = [
		Vector3(69.2, 0.38, 7.6), Vector3(70.1, 0.38, 7.6), Vector3(69.65, 1.12, 7.6),
		Vector3(56.8, 0.38, 8.2), Vector3(82.8, 0.38, 8.4)
	]
	for ac in atlas_crates:
		var gy: float = WorldLayout.sample_height(ac.x, ac.z)
		_add_atlas_box(st_atlas, Transform3D(Basis(Vector3.UP, ac.x * 0.22), Vector3(ac.x, gy + ac.y, ac.z)), Vector3.ZERO, Vector3(0.84, 0.76, 0.84), 0, Color(0.96, 0.94, 0.90))

	# Corrugated metal dumpsters (quad 1 tinted muted olive/rust/slate)
	var dump_pts: Array[Vector3] = [Vector3(55.0, 0.72, 1.8), Vector3(83.4, 0.72, 1.8)]
	for di in range(dump_pts.size()):
		var dp: Vector3 = dump_pts[di]
		var gy: float = WorldLayout.sample_height(dp.x, dp.z)
		var dc: Color = Color(0.36, 0.48, 0.40) if di == 0 else Color(0.38, 0.44, 0.50)
		_add_atlas_box(st_atlas, Transform3D.IDENTITY, Vector3(dp.x, gy + dp.y, dp.z), Vector3(1.92, 1.38, 1.24), 1, dc)

	# Concrete jersey road barriers framing east highway entrance & garage apron (quad 2)
	for bp in [Vector3(24.0, 0.0, 12.6), Vector3(86.2, 0.0, 12.6), Vector3(86.2, 0.0, 21.6)]:
		var gy: float = WorldLayout.sample_height(bp.x, bp.z)
		_add_atlas_box(st_atlas, Transform3D(Basis(Vector3.UP, 0.08 if bp.x < 50.0 else -0.06), Vector3(bp.x, gy + 0.44, bp.z)), Vector3.ZERO, Vector3(2.2, 0.88, 0.56), 2, Color(0.92, 0.90, 0.86))
		layout.add_prop_collider(bp.x, bp.z, 0.95)

	# Electrical utility cabinets mounted on Grocery, Garage & Post Office side walls (quad 3)
	for ub in [Vector3(69.16, 1.35, 3.5), Vector3(72.34, 1.35, 5.2), Vector3(98.76, 1.35, 6.8)]:
		var gy: float = WorldLayout.sample_height(ub.x, ub.z)
		_add_atlas_box(st_atlas, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(ub.x, gy + ub.y, ub.z)), Vector3.ZERO, Vector3(0.76, 1.05, 0.34), 3, Color.WHITE)

static func _add_box_occluder(parent: Node3D, name_str: String, center: Vector3, size: Vector3) -> int:
	var occ := OccluderInstance3D.new()
	occ.name = name_str
	var box := BoxOccluder3D.new()
	box.size = size
	occ.occluder = box
	occ.position = center
	parent.add_child(occ)
	return 1

static func _add_committed_mesh(
	parent: Node3D,
	name_str: String,
	st: SurfaceTool,
	mat: Material,
	cast_shadow: bool,
	needs_tangents: bool = true
) -> int:
	if needs_tangents:
		st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		push_warning("TownBuilder: empty mesh skipped: " + name_str)
		return 0
	var mi := MeshInstance3D.new()
	mi.name = name_str
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	mi.visibility_range_end = 0.0 # Never cull town geometry based on origin distance
	parent.add_child(mi)
	return 1

static func _build_roads_and_sidewalks(st_asph: SurfaceTool, st_conc: SurfaceTool) -> void:
	var y_road: float = WorldLayout.TOWN_TARGET_ELEV + 0.04
	var segs: int = 26
	var x_start: float = WorldLayout.PAVED_ROAD_START_X
	var x_end: float = WorldLayout.PAVED_ROAD_END_X
	var dx: float = (x_end - x_start) / float(segs)
	var hw: float = WorldLayout.ROAD_HALF_WIDTH + 0.85

	for i in range(segs):
		var x0: float = x_start + float(i) * dx
		var x1: float = x0 + dx
		var z0: float = WorldLayout.road_center_z(x0)
		var z1: float = WorldLayout.road_center_z(x1)
		var h0: float = WorldLayout.sample_height(x0, z0) + (0.015 if i == 0 else 0.045)
		var h1: float = WorldLayout.sample_height(x1, z1) + (0.015 if i == segs - 1 else 0.045)
		var c := Color(0.95, 0.93, 0.90) if (i % 5 != 2) else Color(0.76, 0.75, 0.72) # Damaged/patched slabs
		var p00 := Vector3(x0, h0, z0 - hw)
		var p10 := Vector3(x1, h1, z1 - hw)
		var p01 := Vector3(x0, h0, z0 + hw)
		var p11 := Vector3(x1, h1, z1 + hw)
		MeshFactory._add_tri_uv(st_asph, p00, Vector2(x0 * 0.22, 0.0), p10, Vector2(x1 * 0.22, 0.0), p11, Vector2(x1 * 0.22, 1.8), Vector3.UP, c)
		MeshFactory._add_tri_uv(st_asph, p00, Vector2(x0 * 0.22, 0.0), p11, Vector2(x1 * 0.22, 1.8), p01, Vector2(x0 * 0.22, 1.8), Vector3.UP, c)

		# Faded yellow/cream dashed centerline inside town limits
		if i % 2 == 0 and i >= 2 and i <= segs - 3:
			var xm: float = (x0 + x1) * 0.5
			var zm: float = (z0 + z1) * 0.5
			_add_oriented_box(st_conc, Transform3D.IDENTITY, Vector3(xm, (h0 + h1) * 0.5 + 0.012, zm), Vector3(dx * 0.68, 0.015, 0.14), Color(0.84, 0.74, 0.44), 1.0)

		# Concrete curbs & footpaths along both sides (skip cross-street intersection)
		var xm2: float = (x0 + x1) * 0.5
		if xm2 > 22.0 and xm2 < 83.0 and absf(xm2 - WorldLayout.CROSS_STREET_X) > WorldLayout.CROSS_STREET_HALF_W + 0.8:
			var y_walk: float = (h0 + h1) * 0.5
			var zm2: float = (z0 + z1) * 0.5
			_add_oriented_box(st_conc, Transform3D.IDENTITY, Vector3(xm2, y_walk + 0.04, zm2 - hw - 1.05), Vector3(dx + 0.08, 0.14, 1.9), Color(0.86, 0.84, 0.80), 2.2)
			_add_oriented_box(st_conc, Transform3D.IDENTITY, Vector3(xm2, y_walk + 0.04, zm2 + hw + 1.05), Vector3(dx + 0.08, 0.14, 1.9), Color(0.84, 0.82, 0.78), 2.2)

	# Cross-street running north-south through Millbrook Crossing (x = 50.0)
	_add_oriented_box(st_asph, Transform3D.IDENTITY, Vector3(WorldLayout.CROSS_STREET_X, y_road - 0.01, 15.0), Vector3(WorldLayout.CROSS_STREET_HALF_W * 2.0, 0.06, 50.0), Color(0.92, 0.90, 0.86), 4.2)
	# Damaged patch near intersection
	_add_oriented_box(st_asph, Transform3D.IDENTITY, Vector3(48.6, y_road + 0.025, 16.5), Vector3(2.8, 0.02, 2.2), Color(0.62, 0.62, 0.60), 2.0)
	# Garage driveway apron connecting Workshop bays to Main Street
	_add_oriented_box(st_asph, Transform3D.IDENTITY, Vector3(77.5, y_road - 0.012, 11.4), Vector3(8.6, 0.05, 6.2), Color(0.88, 0.86, 0.82), 3.0)

static func _add_room_box(
	layout: WorldLayout,
	st: SurfaceTool,
	xform: Transform3D,
	center: Vector3,
	size: Vector3,
	color: Color,
	uv_tile: float = 2.4,
	register_col: bool = true
) -> void:
	_add_oriented_box(st, xform, center, size, color, uv_tile)
	if register_col:
		_add_wall_box_world(layout, xform, center.x, center.z, size.x * 0.5, size.z * 0.5)

static func _build_enterable_house_a(
	layout: WorldLayout,
	st_side: SurfaceTool,
	st_conc: SurfaceTool,
	st_wood: SurfaceTool,
	st_roof: SurfaceTool,
	st_glass: SurfaceTool,
	pos: Vector3,
	rot_y: float
) -> void:
	## Enterable residential house A: 10 m x 8 m, gable roof, porch, room divider, table, chairs, bed & kitchen counter.
	var xf := Transform3D(Basis(Vector3.UP, rot_y), pos)
	var h: float = 3.25
	var t: float = 0.28
	var c_side := Color(0.86, 0.85, 0.78)
	var c_trim := Color(0.72, 0.66, 0.58)
	# Foundation slab & front porch steps
	_add_oriented_box(st_conc, xf, Vector3(0.0, -0.14, 0.4), Vector3(10.6, 0.44, 10.0), Color(0.80, 0.78, 0.74), 2.2)
	_add_oriented_box(st_wood, xf, Vector3(0.0, 0.10, 0.0), Vector3(9.8, 0.06, 7.8), Color(0.78, 0.69, 0.56), 2.0)
	# Front wall (+Z) with 2.0m doorway + side windows
	_add_room_box(layout, st_side, xf, Vector3(-3.0, h * 0.5, 4.0), Vector3(4.0, h, t), c_side)
	_add_room_box(layout, st_side, xf, Vector3( 3.0, h * 0.5, 4.0), Vector3(4.0, h, t), c_side)
	_add_oriented_box(st_side, xf, Vector3(0.0, h - 0.52, 4.0), Vector3(2.0, 1.04, t), c_side)
	# Back wall (-Z)
	_add_room_box(layout, st_side, xf, Vector3(0.0, h * 0.5, -4.0), Vector3(10.0, h, t), c_side.darkened(0.05))
	# Side walls (-X, +X)
	_add_room_box(layout, st_side, xf, Vector3(-5.0, h * 0.5, 0.0), Vector3(t, h, 8.0), c_side)
	_add_room_box(layout, st_side, xf, Vector3( 5.0, h * 0.5, 0.0), Vector3(t, h, 8.0), c_side.darkened(0.04))
	# Interior room partition with open walkthrough
	_add_room_box(layout, st_wood, xf, Vector3(-0.2, h * 0.5, -1.6), Vector3(0.20, h, 4.6), Color(0.84, 0.80, 0.72))
	# Front porch posts, doorframe & window glass panes
	for px in [-2.6, 2.6, -4.8, 4.8]:
		_add_oriented_box(st_wood, xf, Vector3(px, 1.50, 5.1), Vector3(0.18, 2.9, 0.18), c_trim)
	_add_oriented_box(st_wood, xf, Vector3(-1.0, 1.15, 4.0), Vector3(0.14, 2.25, 0.36), c_trim)
	_add_oriented_box(st_wood, xf, Vector3( 1.0, 1.15, 4.0), Vector3(0.14, 2.25, 0.36), c_trim)
	_add_oriented_box(st_glass, xf, Vector3(-3.0, 1.65, 4.16), Vector3(1.5, 1.1, 0.05), Color.WHITE, 1.0)
	_add_oriented_box(st_glass, xf, Vector3( 3.0, 1.65, 4.16), Vector3(1.5, 1.1, 0.05), Color.WHITE, 1.0)
	# Gable roof + porch overhang
	_add_gable_roof(st_roof, xf, 10.2, 8.4, h, 1.85, 0.55, Color(0.86, 0.78, 0.72))
	_add_oriented_box(st_roof, xf, Vector3(0.0, 2.95, 4.85), Vector3(10.6, 0.14, 1.9), Color(0.82, 0.74, 0.68), 2.2)
	# Interior furniture (table, chairs, kitchen counter, bed frame, crate)
	_add_room_box(layout, st_wood, xf, Vector3(-2.6, 0.42, 0.4), Vector3(1.8, 0.80, 1.0), Color(0.76, 0.64, 0.50), 1.4, true)
	_add_oriented_box(st_wood, xf, Vector3(-2.6, 0.25, 1.3), Vector3(0.55, 0.46, 0.55), c_trim, 1.2)
	_add_room_box(layout, st_wood, xf, Vector3(2.8, 0.46, -2.9), Vector3(3.4, 0.88, 0.85), Color(0.74, 0.72, 0.66), 1.5, true)
	_add_room_box(layout, st_wood, xf, Vector3(-3.2, 0.30, -2.7), Vector3(2.1, 0.52, 1.25), Color(0.68, 0.62, 0.58), 1.6, true)
	_add_room_box(layout, st_wood, xf, Vector3(3.2, 0.36, 1.8), Vector3(0.95, 0.70, 0.95), Color(0.78, 0.66, 0.52), 1.2, true)

static func _build_enterable_house_b(
	layout: WorldLayout,
	st_side: SurfaceTool,
	st_conc: SurfaceTool,
	st_wood: SurfaceTool,
	st_roof: SurfaceTool,
	st_glass: SurfaceTool,
	pos: Vector3,
	rot_y: float
) -> void:
	## Enterable weathered farmhouse B: 11 m x 8.5 m, olive-tinted siding, boarded window, shelf, table, cot.
	var xf := Transform3D(Basis(Vector3.UP, rot_y), pos)
	var h: float = 3.35
	var t: float = 0.28
	var c_side := Color(0.74, 0.77, 0.68)
	_add_oriented_box(st_conc, xf, Vector3(0.0, -0.14, 0.35), Vector3(11.6, 0.46, 10.2), Color(0.76, 0.75, 0.72), 2.2)
	_add_oriented_box(st_wood, xf, Vector3(0.0, 0.10, 0.0), Vector3(10.8, 0.06, 8.3), Color(0.70, 0.64, 0.54), 2.0)
	_add_room_box(layout, st_side, xf, Vector3(-3.3, h * 0.5, 4.25), Vector3(4.4, h, t), c_side)
	_add_room_box(layout, st_side, xf, Vector3( 3.3, h * 0.5, 4.25), Vector3(4.4, h, t), c_side)
	_add_oriented_box(st_side, xf, Vector3(0.0, h - 0.55, 4.25), Vector3(2.2, 1.10, t), c_side)
	_add_room_box(layout, st_side, xf, Vector3(0.0, h * 0.5, -4.25), Vector3(11.0, h, t), c_side.darkened(0.05))
	_add_room_box(layout, st_side, xf, Vector3(-5.5, h * 0.5, 0.0), Vector3(t, h, 8.5), c_side)
	_add_room_box(layout, st_side, xf, Vector3( 5.5, h * 0.5, 0.0), Vector3(t, h, 8.5), c_side.darkened(0.04))
	# Partially boarded front window
	_add_oriented_box(st_glass, xf, Vector3(-3.2, 1.65, 4.42), Vector3(1.6, 1.15, 0.05), Color.WHITE, 1.0)
	_add_oriented_box(st_wood, xf, Vector3(-3.2, 1.50, 4.46), Vector3(1.85, 0.18, 0.08), Color(0.68, 0.58, 0.46), 1.4)
	_add_oriented_box(st_wood, xf, Vector3(-3.2, 1.92, 4.46), Vector3(1.85, 0.18, 0.08), Color(0.62, 0.52, 0.42), 1.4)
	_add_oriented_box(st_wood, xf, Vector3(-2.6, 1.50, 5.2), Vector3(0.18, 2.9, 0.18), Color(0.68, 0.62, 0.54))
	_add_oriented_box(st_wood, xf, Vector3( 2.6, 1.50, 5.2), Vector3(0.18, 2.9, 0.18), Color(0.68, 0.62, 0.54))
	_add_gable_roof(st_roof, xf, 11.2, 8.9, h, 2.0, 0.60, Color(0.76, 0.72, 0.68))
	_add_oriented_box(st_roof, xf, Vector3(0.0, 3.00, 4.95), Vector3(6.6, 0.14, 1.9), Color(0.74, 0.68, 0.64), 2.2)
	# Interior furniture
	_add_room_box(layout, st_wood, xf, Vector3(3.6, 0.95, -3.4), Vector3(2.8, 1.85, 0.65), Color(0.68, 0.60, 0.48), 1.4, true)
	_add_room_box(layout, st_wood, xf, Vector3(-2.8, 0.42, 0.2), Vector3(2.2, 0.80, 1.0), Color(0.72, 0.62, 0.48), 1.4, true)
	_add_room_box(layout, st_wood, xf, Vector3(-3.8, 0.28, -2.9), Vector3(2.1, 0.50, 1.15), Color(0.62, 0.58, 0.54), 1.5, true)
	_add_room_box(layout, st_wood, xf, Vector3(3.2, 0.36, 1.6), Vector3(1.1, 0.72, 0.85), Color(0.72, 0.62, 0.48), 1.3, true)

static func _build_enterable_shop(
	layout: WorldLayout,
	st_brick: SurfaceTool,
	st_conc: SurfaceTool,
	st_wood: SurfaceTool,
	st_roof: SurfaceTool,
	st_glass: SurfaceTool,
	pos: Vector3,
	rot_y: float
) -> void:
	## Enterable commercial shop ("MILLBROOK GROCERY"): 12 m x 8.5 m, flat parapet, wide doorway, checkout & aisles.
	var xf := Transform3D(Basis(Vector3.UP, rot_y), pos)
	var h: float = 3.85
	var t: float = 0.32
	var c_brick := Color(0.92, 0.88, 0.84)
	_add_oriented_box(st_conc, xf, Vector3(0.0, -0.14, 0.4), Vector3(12.8, 0.44, 10.6), Color(0.84, 0.82, 0.78), 2.4)
	_add_oriented_box(st_conc, xf, Vector3(0.0, 0.10, 0.0), Vector3(11.8, 0.05, 8.3), Color(0.76, 0.74, 0.70), 2.2)
	# Storefront wall (+Z) with wide 2.6m entrance & cracked display windows
	_add_room_box(layout, st_brick, xf, Vector3(-3.65, h * 0.5, 4.25), Vector3(4.7, h, t), c_brick)
	_add_room_box(layout, st_brick, xf, Vector3( 3.65, h * 0.5, 4.25), Vector3(4.7, h, t), c_brick)
	_add_oriented_box(st_brick, xf, Vector3(0.0, h - 0.68, 4.25), Vector3(2.6, 1.36, t), c_brick)
	# Tall parapet fascia above awning
	_add_oriented_box(st_conc, xf, Vector3(0.0, h + 0.45, 4.25), Vector3(12.4, 0.90, 0.42), Color(0.80, 0.78, 0.74), 2.4)
	_add_room_box(layout, st_brick, xf, Vector3(0.0, h * 0.5, -4.25), Vector3(12.0, h, t), c_brick.darkened(0.06))
	_add_room_box(layout, st_brick, xf, Vector3(-6.0, h * 0.5, 0.0), Vector3(t, h, 8.5), c_brick)
	_add_room_box(layout, st_brick, xf, Vector3( 6.0, h * 0.5, 0.0), Vector3(t, h, 8.5), c_brick.darkened(0.04))
	# Flat roof & rusted storefront awning
	_add_oriented_box(st_roof, xf, Vector3(0.0, h + 0.08, 0.0), Vector3(12.4, 0.20, 8.8), Color(0.76, 0.70, 0.66), 2.8)
	_add_oriented_box(st_roof, xf, Vector3(0.0, 2.95, 5.15), Vector3(12.2, 0.14, 1.9), Color(0.72, 0.66, 0.62), 2.4)
	# Cracked display window panes
	_add_oriented_box(st_glass, xf, Vector3(-3.65, 1.72, 4.44), Vector3(3.1, 1.65, 0.05), Color.WHITE, 1.0)
	_add_oriented_box(st_glass, xf, Vector3( 3.65, 1.72, 4.44), Vector3(3.1, 1.65, 0.05), Color.WHITE, 1.0)
	# Shop interior: checkout counter + 2 metal/wood shelving aisles + crates
	_add_room_box(layout, st_wood, xf, Vector3(-3.4, 0.50, 1.8), Vector3(3.2, 0.96, 0.95), Color(0.72, 0.66, 0.56), 1.6, true)
	_add_room_box(layout, st_wood, xf, Vector3( 1.6, 0.95, -1.6), Vector3(0.70, 1.85, 3.6), Color(0.76, 0.72, 0.64), 1.6, true)
	_add_room_box(layout, st_wood, xf, Vector3( 4.1, 0.95, -1.6), Vector3(0.70, 1.85, 3.6), Color(0.74, 0.70, 0.62), 1.6, true)
	_add_room_box(layout, st_wood, xf, Vector3(-4.2, 0.40, -2.8), Vector3(1.2, 0.76, 1.0), Color(0.78, 0.64, 0.48), 1.2, true)

static func _build_exterior_community_hall(
	layout: WorldLayout,
	st_brick: SurfaceTool,
	st_conc: SurfaceTool,
	st_wood: SurfaceTool,
	st_roof: SurfaceTool,
	st_glass: SurfaceTool,
	pos: Vector3,
	rot_y: float
) -> void:
	## Larger 2-story public brick building (exterior detail + solid collider).
	var xf := Transform3D(Basis(Vector3.UP, rot_y), pos)
	_add_oriented_box(st_conc, xf, Vector3(0.0, -0.16, 0.0), Vector3(14.8, 0.48, 10.8), Color(0.82, 0.80, 0.76), 2.6)
	_add_oriented_box(st_brick, xf, Vector3(0.0, 2.95, 0.0), Vector3(14.0, 5.9, 10.0), Color(0.92, 0.88, 0.84), 2.8)
	_add_oriented_box(st_conc, xf, Vector3(0.0, 6.05, 0.0), Vector3(14.5, 0.40, 10.5), Color(0.84, 0.82, 0.78), 2.4)
	_add_oriented_box(st_roof, xf, Vector3(0.0, 6.32, 0.0), Vector3(14.4, 0.22, 10.4), Color(0.70, 0.66, 0.62), 2.8)
	# Entry concrete steps, vestibule awning & recessed doors
	_add_oriented_box(st_conc, xf, Vector3(0.0, 0.24, 5.6), Vector3(4.6, 0.48, 1.4), Color(0.82, 0.80, 0.76), 2.0)
	_add_oriented_box(st_wood, xf, Vector3(0.0, 1.35, 5.04), Vector3(2.4, 2.3, 0.14), Color(0.56, 0.48, 0.40), 1.6)
	for wx in [-4.6, -2.6, 2.6, 4.6]:
		_add_oriented_box(st_glass, xf, Vector3(wx, 1.95, 5.05), Vector3(1.2, 1.5, 0.06), Color.WHITE, 1.0)
		_add_oriented_box(st_glass, xf, Vector3(wx, 4.45, 5.05), Vector3(1.2, 1.4, 0.06), Color.WHITE, 1.0)
	_add_wall_box_world(layout, xf, 0.0, 0.0, 7.2, 5.2)

static func _build_exterior_garage(
	layout: WorldLayout,
	st_conc: SurfaceTool,
	st_roof: SurfaceTool,
	st_wood: SurfaceTool,
	st_glass: SurfaceTool,
	pos: Vector3,
	rot_y: float
) -> void:
	var xf := Transform3D(Basis(Vector3.UP, rot_y), pos)
	_add_oriented_box(st_conc, xf, Vector3(0.0, -0.14, 0.0), Vector3(10.6, 0.44, 9.0), Color(0.76, 0.75, 0.72), 2.4)
	_add_oriented_box(st_conc, xf, Vector3(0.0, 1.95, 0.0), Vector3(10.0, 3.9, 8.4), Color(0.78, 0.77, 0.72), 2.6)
	_add_oriented_box(st_roof, xf, Vector3(0.0, 4.02, 0.0), Vector3(10.6, 0.24, 9.0), Color(0.68, 0.62, 0.58), 2.6)
	# Roll-up bay door & small boarded office window
	_add_oriented_box(st_roof, xf, Vector3(-1.8, 1.45, 4.24), Vector3(3.6, 2.7, 0.14), Color(0.62, 0.64, 0.62), 1.8)
	_add_oriented_box(st_glass, xf, Vector3(2.8, 1.75, 4.24), Vector3(1.6, 1.1, 0.06), Color.WHITE, 1.0)
	_add_oriented_box(st_wood, xf, Vector3(2.8, 1.75, 4.30), Vector3(1.8, 0.20, 0.08), Color(0.64, 0.56, 0.44), 1.2)
	_add_wall_box_world(layout, xf, 0.0, 0.0, 5.2, 4.4)

static func _build_exterior_house_c(
	layout: WorldLayout,
	st_side: SurfaceTool,
	st_conc: SurfaceTool,
	st_wood: SurfaceTool,
	st_roof: SurfaceTool,
	st_glass: SurfaceTool,
	pos: Vector3,
	rot_y: float
) -> void:
	var xf := Transform3D(Basis(Vector3.UP, rot_y), pos)
	_add_oriented_box(st_conc, xf, Vector3(0.0, -0.14, 0.0), Vector3(9.0, 0.42, 8.0), Color(0.78, 0.76, 0.72), 2.2)
	_add_oriented_box(st_side, xf, Vector3(0.0, 1.55, 0.0), Vector3(8.4, 3.1, 7.4), Color(0.80, 0.78, 0.74), 2.4)
	_add_gable_roof(st_roof, xf, 8.6, 7.8, 3.1, 1.55, 0.50, Color(0.78, 0.70, 0.64))
	_add_oriented_box(st_wood, xf, Vector3(0.0, 1.10, 3.74), Vector3(1.2, 2.1, 0.12), Color(0.58, 0.50, 0.42), 1.4)
	_add_oriented_box(st_glass, xf, Vector3(-2.4, 1.65, 3.74), Vector3(1.3, 1.0, 0.05), Color.WHITE, 1.0)
	_add_oriented_box(st_glass, xf, Vector3( 2.4, 1.65, 3.74), Vector3(1.3, 1.0, 0.05), Color.WHITE, 1.0)
	_add_wall_box_world(layout, xf, 0.0, 0.0, 4.4, 3.9)

static func _build_exterior_shed(
	layout: WorldLayout,
	st_wood: SurfaceTool,
	st_roof: SurfaceTool,
	st_conc: SurfaceTool,
	pos: Vector3,
	rot_y: float
) -> void:
	var xf := Transform3D(Basis(Vector3.UP, rot_y), pos)
	_add_oriented_box(st_conc, xf, Vector3(0.0, -0.10, 0.0), Vector3(5.8, 0.36, 4.8), Color(0.76, 0.74, 0.70), 2.0)
	_add_oriented_box(st_wood, xf, Vector3(0.0, 1.25, 0.0), Vector3(5.4, 2.5, 4.4), Color(0.68, 0.60, 0.50), 1.8)
	_add_gable_roof(st_roof, xf, 5.6, 4.8, 2.5, 0.95, 0.40, Color(0.72, 0.64, 0.58))
	_add_wall_box_world(layout, xf, 0.0, 0.0, 2.9, 2.4)

static func _build_fences_and_walls(layout: WorldLayout, st_wood: SurfaceTool, st_conc: SurfaceTool) -> void:
	var y: float = WorldLayout.TOWN_TARGET_ELEV
	# Wooden split-rail fences bordering residential lots (leaving wide driveway/footpath gates open)
	var fence_spans := [
		[Vector3(24.0, y, 8.8), Vector3(33.5, y, 8.8)],
		[Vector3(41.5, y, 8.8), Vector3(45.5, y, 8.8)],
		[Vector3(55.0, y, 24.4), Vector3(60.0, y, 24.4)],
		[Vector3(67.5, y, 24.4), Vector3(82.5, y, 24.4)],
		[Vector3(23.5, y, -1.5), Vector3(23.5, y, 8.8)],
		[Vector3(82.5, y, 24.4), Vector3(82.5, y, 36.0)]
	]
	for span in fence_spans:
		var a: Vector3 = span[0]
		var b: Vector3 = span[1]
		var ab: Vector3 = b - a
		var length: float = ab.length()
		var yaw: float = atan2(ab.x, ab.z)
		var posts: int = maxi(2, int(round(length / 3.2)) + 1)
		for p in range(posts):
			var pt: Vector3 = a.lerp(b, float(p) / float(posts - 1))
			_add_oriented_box(st_wood, Transform3D.IDENTITY, pt + Vector3(0.0, 0.56, 0.0), Vector3(0.14, 1.16, 0.14), Color(0.66, 0.58, 0.48), 1.2)
			layout.add_prop_collider(pt.x, pt.z, 0.16)
		var mid: Vector3 = (a + b) * 0.5
		var rxf := Transform3D(Basis(Vector3.UP, yaw), mid)
		_add_oriented_box(st_wood, rxf, Vector3(0.0, 0.42, 0.0), Vector3(0.08, 0.11, length), Color(0.70, 0.62, 0.52), 2.0)
		_add_oriented_box(st_wood, rxf, Vector3(0.0, 0.88, 0.0), Vector3(0.08, 0.11, length), Color(0.68, 0.60, 0.50), 2.0)
	# Low concrete wall fronting Community Hall courtyard
	_add_oriented_box(st_conc, Transform3D.IDENTITY, Vector3(29.0, y + 0.42, 24.4), Vector3(7.0, 0.84, 0.40), Color(0.78, 0.76, 0.72), 2.2)
	layout.add_wall_box(29.0, 24.4, 3.5, 0.24)
	_add_oriented_box(st_conc, Transform3D.IDENTITY, Vector3(42.5, y + 0.42, 24.4), Vector3(6.0, 0.84, 0.40), Color(0.78, 0.76, 0.72), 2.2)
	layout.add_wall_box(42.5, 24.4, 3.0, 0.24)

static func _build_poles_and_cables(layout: WorldLayout, st_wood: SurfaceTool, st_roof: SurfaceTool, st_cable: SurfaceTool) -> void:
	var pole_coords: Array[Vector2] = [
		Vector2(23.5, 9.8), Vector2(35.0, 10.6), Vector2(45.5, 11.4),
		Vector2(56.0, 11.4), Vector2(69.5, 11.4), Vector2(83.0, 11.0),
		Vector2(31.0, 22.8), Vector2(45.5, 23.0), Vector2(56.0, 23.2),
		Vector2(70.5, 23.4)
	]
	var top_pts: Array[Vector3] = []
	for pc in pole_coords:
		var gy: float = WorldLayout.sample_height(pc.x, pc.y)
		var p_top := Vector3(pc.x, gy + 6.9, pc.y)
		top_pts.append(p_top)
		_add_oriented_box(st_wood, Transform3D.IDENTITY, Vector3(pc.x, gy + 3.45, pc.y), Vector3(0.24, 7.1, 0.24), Color(0.56, 0.48, 0.40), 2.0)
		_add_oriented_box(st_wood, Transform3D.IDENTITY, Vector3(pc.x, gy + 6.45, pc.y), Vector3(0.14, 0.14, 1.85), Color(0.54, 0.46, 0.38), 1.4)
		# Streetlight arm + weathered lamp hood over road
		var arm_dir: float = 1.0 if pc.y < 16.0 else -1.0
		_add_oriented_box(st_roof, Transform3D.IDENTITY, Vector3(pc.x, gy + 5.75, pc.y + arm_dir * 0.72), Vector3(0.08, 0.08, 1.45), Color(0.52, 0.54, 0.54), 1.0)
		_add_oriented_box(st_roof, Transform3D.IDENTITY, Vector3(pc.x, gy + 5.65, pc.y + arm_dir * 1.42), Vector3(0.42, 0.16, 0.58), Color(0.62, 0.62, 0.60), 1.0)
		layout.add_prop_collider(pc.x, pc.y, 0.24)

	# Drooping catenary overhead cables (single lightweight ribbon strip)
	var wire_pairs := [[0,1],[1,2],[2,3],[3,4],[4,5],[6,7],[7,8],[8,9],[2,7],[3,8]]
	for pair in wire_pairs:
		var a: Vector3 = top_pts[pair[0]] + Vector3(0.0, -0.45, 0.0)
		var b: Vector3 = top_pts[pair[1]] + Vector3(0.0, -0.45, 0.0)
		for s in range(6):
			var t0: float = float(s) / 6.0
			var t1: float = float(s + 1) / 6.0
			var p0: Vector3 = a.lerp(b, t0) - Vector3(0.0, sin(t0 * PI) * 0.62, 0.0)
			var p1: Vector3 = a.lerp(b, t1) - Vector3(0.0, sin(t1 * PI) * 0.62, 0.0)
			var off := Vector3(0.0, 0.04, 0.0)
			MeshFactory._add_tri_uv(st_cable, p0, Vector2.ZERO, p1, Vector2.ONE, p1 + off, Vector2.ONE, Vector3.UP, Color.BLACK)
			MeshFactory._add_tri_uv(st_cable, p0, Vector2.ZERO, p1 + off, Vector2.ONE, p0 + off, Vector2.ZERO, Vector3.UP, Color.BLACK)

static func _build_parked_wreck(
	layout: WorldLayout,
	st_paint: SurfaceTool,
	st_glass: SurfaceTool,
	pos: Vector3,
	rot_y: float,
	paint_col: Color,
	is_pickup: bool
) -> void:
	var xf := Transform3D(Basis(Vector3.UP, rot_y), pos)
	var body_len: float = 4.65 if is_pickup else 4.25
	var rust_col := paint_col.lerp(Color(0.36, 0.22, 0.14), 0.32)
	# Lower chassis body
	_add_oriented_box(st_paint, xf, Vector3(0.0, 0.64, 0.0), Vector3(1.78, 0.62, body_len), rust_col, 2.0)
	if is_pickup:
		_add_oriented_box(st_paint, xf, Vector3(0.0, 1.24, -0.35), Vector3(1.66, 0.62, 1.75), paint_col, 1.8)
		_add_oriented_box(st_glass, xf, Vector3(0.0, 1.24, 0.56), Vector3(1.50, 0.46, 0.06), Color.WHITE, 1.0)
	else:
		_add_oriented_box(st_paint, xf, Vector3(0.0, 1.18, 0.15), Vector3(1.58, 0.54, 2.25), paint_col, 1.8)
		_add_oriented_box(st_glass, xf, Vector3(0.0, 1.18, 1.28), Vector3(1.42, 0.44, 0.06), Color.WHITE, 1.0)
		_add_oriented_box(st_glass, xf, Vector3(0.0, 1.18, -0.98), Vector3(1.42, 0.42, 0.06), Color.WHITE, 1.0)
	# 4 darkened flat wheels
	var tire_col := Color(0.11, 0.11, 0.12)
	for wx in [-0.88, 0.88]:
		for wz in [-1.32, 1.32]:
			_add_oriented_box(st_paint, xf, Vector3(wx, 0.30, wz), Vector3(0.24, 0.60, 0.60), tire_col, 1.0)
	# 2-circle wreck collision proxy
	var fwd := Vector2(sin(rot_y), cos(rot_y))
	layout.add_prop_collider(pos.x - fwd.x * 1.1, pos.z - fwd.y * 1.1, 1.02)
	layout.add_prop_collider(pos.x + fwd.x * 1.1, pos.z + fwd.y * 1.1, 1.02)

static func _add_sign_board(parent: Node3D, node_name: String, tex_file: String, pos: Vector3, size: Vector2, rot_y: float) -> void:
	var tex := _load_town_tex(tex_file)
	var mat := StandardMaterial3D.new()
	if tex != null:
		mat.albedo_texture = tex
	mat.roughness = 0.88
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var board := MeshInstance3D.new()
	board.name = node_name
	var qm := QuadMesh.new()
	qm.size = size
	board.mesh = qm
	board.material_override = mat
	board.position = pos
	board.rotation.y = rot_y
	board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(board)

	# Supporting wooden posts for freestanding Millbrook welcome sign
	if node_name == "SignMillbrook":
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color(0.32, 0.27, 0.22)
		pm.roughness = 0.94
		for sx in [-0.95, 0.95]:
			var post := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.14, 2.2, 0.14)
			post.mesh = bm
			post.material_override = pm
			post.position = pos + Basis(Vector3.UP, rot_y) * Vector3(sx, -1.0, 0.0)
			post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(post)

static func _add_stop_sign(parent: Node3D, layout: WorldLayout, node_name: String, base_pos: Vector3, rot_y: float) -> void:
	var pole := MeshInstance3D.new()
	pole.name = node_name + "_Pole"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.045; cm.bottom_radius = 0.05; cm.height = 2.6; cm.radial_segments = 6
	pole.mesh = cm
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.34, 0.35, 0.34)
	pm.roughness = 0.85
	pole.material_override = pm
	pole.position = base_pos + Vector3(0.0, 1.3, 0.0)
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(pole)

	var tex := _load_town_tex("sign_stop.png")
	var smat := StandardMaterial3D.new()
	if tex != null:
		smat.albedo_texture = tex
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	smat.alpha_scissor_threshold = 0.5
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smat.roughness = 0.84
	var sign_m := MeshInstance3D.new()
	sign_m.name = node_name
	var qm := QuadMesh.new()
	qm.size = Vector2(0.76, 0.76)
	sign_m.mesh = qm
	sign_m.material_override = smat
	sign_m.position = base_pos + Vector3(0.0, 2.55, 0.0)
	sign_m.rotation.y = rot_y
	sign_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sign_m)
	layout.add_prop_collider(base_pos.x, base_pos.z, 0.14)

static func _build_town_expansion(
	layout: WorldLayout,
	_root: Node3D,
	st_conc: SurfaceTool,
	st_asph: SurfaceTool,
	st_side: SurfaceTool,
	st_brick: SurfaceTool,
	st_wood: SurfaceTool,
	st_roof: SurfaceTool,
	st_glass: SurfaceTool,
	st_paint: SurfaceTool,
	st_cable: SurfaceTool
) -> void:
	## Adds 8 exterior landmark structures, elevated water tower, bus stop shelter,
	## and grounded street props (dumpsters, benches, crates, mailboxes, planters, shrubs).
	## Every footprint sits strictly outside main/cross road lanes and registers colliders + minimap meta.

	# 1. Hardware Store (brick storefront north-west block, facing south toward House A lane)
	var hw_p := Vector3(34.0, WorldLayout.sample_height(34.0, -13.0), -13.0)
	var hw_xf := Transform3D(Basis.IDENTITY, hw_p)
	_add_oriented_box(st_conc, hw_xf, Vector3(0.0, -0.55, 0.0), Vector3(12.8, 1.5, 8.2), Color(0.76, 0.74, 0.70), 2.4)
	_add_oriented_box(st_brick, hw_xf, Vector3(0.0, 2.1, 0.0), Vector3(12.0, 4.1, 7.6), Color(0.84, 0.76, 0.72), 2.6)
	_add_oriented_box(st_conc, hw_xf, Vector3(0.0, 4.45, 3.85), Vector3(12.3, 0.85, 0.36), Color(0.78, 0.76, 0.72), 2.4)
	_add_oriented_box(st_roof, hw_xf, Vector3(0.0, 4.22, 0.0), Vector3(12.4, 0.22, 8.0), Color(0.62, 0.56, 0.52), 2.8)
	_add_oriented_box(st_roof, hw_xf, Vector3(0.0, 2.75, 4.55), Vector3(11.6, 0.14, 1.6), Color(0.56, 0.38, 0.30), 2.2)
	_add_oriented_box(st_wood, hw_xf, Vector3(0.0, 1.15, 3.84), Vector3(1.8, 2.25, 0.12), Color(0.52, 0.44, 0.36), 1.4)
	_add_oriented_box(st_glass, hw_xf, Vector3(-3.4, 1.68, 3.84), Vector3(3.2, 1.5, 0.05), Color.WHITE, 1.0)
	_add_oriented_box(st_glass, hw_xf, Vector3( 3.4, 1.68, 3.84), Vector3(3.2, 1.5, 0.05), Color.WHITE, 1.0)
	_add_oriented_box(st_paint, hw_xf, Vector3(-4.2, 2.55, 4.35), Vector3(2.8, 0.60, 0.12), Color(0.24, 0.36, 0.42), 1.4)
	_add_wall_box_world(layout, hw_xf, 0.0, 0.0, 6.2, 4.0)
	layout.register_building_meta("hardware_store", "Hardware", hw_p.x, hw_p.z, 12.0, 7.6, "shop", false)

	# 2. Pineview Motel (2-story weathered wing north-east block)
	var mt_p := Vector3(66.0, WorldLayout.sample_height(66.0, -12.2), -12.2)
	var mt_xf := Transform3D(Basis.IDENTITY, mt_p)
	_add_oriented_box(st_conc, mt_xf, Vector3(0.0, -0.58, 0.4), Vector3(16.8, 1.56, 8.6), Color(0.76, 0.75, 0.72), 2.8)
	_add_oriented_box(st_side, mt_xf, Vector3(0.0, 2.85, 0.0), Vector3(16.0, 5.6, 6.8), Color(0.82, 0.80, 0.74), 2.8)
	_add_oriented_box(st_roof, mt_xf, Vector3(0.0, 5.82, 0.35), Vector3(16.6, 0.28, 7.9), Color(0.56, 0.50, 0.46), 3.0)
	# Second-story walkway balcony + posts + rails
	_add_oriented_box(st_conc, mt_xf, Vector3(0.0, 2.85, 4.05), Vector3(16.0, 0.18, 1.5), Color(0.74, 0.72, 0.68), 2.6)
	_add_oriented_box(st_cable, mt_xf, Vector3(0.0, 3.82, 4.72), Vector3(16.0, 0.08, 0.08), Color.BLACK, 1.0)
	for mx in [-7.2, -3.6, 0.0, 3.6, 7.2]:
		_add_oriented_box(st_wood, mt_xf, Vector3(mx, 2.85, 4.72), Vector3(0.16, 5.7, 0.16), Color(0.52, 0.46, 0.40), 1.4)
		# Room doors & windows on both levels
		if absf(mx) < 6.0:
			_add_oriented_box(st_paint, mt_xf, Vector3(mx + 1.1, 1.12, 3.44), Vector3(0.95, 2.1, 0.10), Color(0.32, 0.44, 0.42), 1.2)
			_add_oriented_box(st_paint, mt_xf, Vector3(mx + 1.1, 4.02, 3.44), Vector3(0.95, 2.1, 0.10), Color(0.32, 0.44, 0.42), 1.2)
			_add_oriented_box(st_glass, mt_xf, Vector3(mx + 2.35, 1.55, 3.44), Vector3(1.1, 1.05, 0.05), Color.WHITE, 1.0)
			_add_oriented_box(st_glass, mt_xf, Vector3(mx + 2.35, 4.45, 3.44), Vector3(1.1, 1.05, 0.05), Color.WHITE, 1.0)
	_add_wall_box_world(layout, mt_xf, 0.0, 0.0, 8.2, 3.8)
	layout.register_building_meta("motel_row", "Motel", mt_p.x, mt_p.z, 16.0, 6.8, "public", false)

	# 3. Post Office / Clinic (east highway north shoulder, facing south to road)
	var po_p := Vector3(93.5, WorldLayout.sample_height(93.5, 6.8), 6.8)
	var po_xf := Transform3D(Basis.IDENTITY, po_p)
	_add_oriented_box(st_conc, po_xf, Vector3(0.0, -0.58, 0.4), Vector3(11.0, 1.56, 8.6), Color(0.80, 0.78, 0.74), 2.4)
	_add_oriented_box(st_brick, po_xf, Vector3(0.0, 2.05, 0.0), Vector3(10.2, 3.9, 7.6), Color(0.88, 0.84, 0.80), 2.6)
	_add_oriented_box(st_conc, po_xf, Vector3(0.0, 4.16, 0.0), Vector3(10.8, 0.34, 8.2), Color(0.80, 0.78, 0.74), 2.4)
	_add_oriented_box(st_roof, po_xf, Vector3(0.0, 4.38, 0.0), Vector3(10.4, 0.20, 7.8), Color(0.58, 0.56, 0.54), 2.6)
	_add_oriented_box(st_conc, po_xf, Vector3(0.0, 0.16, 4.3), Vector3(3.6, 0.32, 1.2), Color(0.76, 0.74, 0.70), 1.8)
	_add_oriented_box(st_wood, po_xf, Vector3(0.0, 1.22, 3.84), Vector3(1.6, 2.2, 0.12), Color(0.42, 0.38, 0.34), 1.4)
	for wx in [-3.1, 3.1]:
		_add_oriented_box(st_glass, po_xf, Vector3(wx, 1.75, 3.84), Vector3(2.0, 1.25, 0.05), Color.WHITE, 1.0)
	_add_oriented_box(st_paint, po_xf, Vector3(0.0, 3.25, 3.88), Vector3(3.8, 0.62, 0.10), Color(0.22, 0.30, 0.44), 1.2)
	_add_wall_box_world(layout, po_xf, 0.0, 0.0, 5.3, 4.0)
	layout.register_building_meta("clinic_post", "Post Office", po_p.x, po_p.z, 10.2, 7.6, "public", false)

	# 4. Abandoned Service Station & Canopy (east highway south shoulder)
	var gs_p := Vector3(95.0, WorldLayout.sample_height(95.0, 29.8), 29.8)
	var gs_xf := Transform3D(Basis(Vector3.UP, PI), gs_p) # Faces north toward road
	# Apron pad extending toward road
	_add_oriented_box(st_asph, gs_xf, Vector3(0.0, -0.05, 4.2), Vector3(14.5, 0.24, 13.5), Color(0.78, 0.76, 0.72), 3.2)
	# Station kiosk building
	_add_oriented_box(st_conc, gs_xf, Vector3(0.0, -0.58, -1.6), Vector3(10.8, 1.56, 6.2), Color(0.80, 0.78, 0.74), 2.4)
	_add_oriented_box(st_conc, gs_xf, Vector3(0.0, 1.85, -1.6), Vector3(10.2, 3.5, 5.6), Color(0.86, 0.84, 0.80), 2.6)
	_add_oriented_box(st_paint, gs_xf, Vector3(0.0, 3.45, -1.6), Vector3(10.45, 0.42, 5.85), Color(0.62, 0.24, 0.20), 2.0)
	_add_oriented_box(st_glass, gs_xf, Vector3(-2.6, 1.65, 1.24), Vector3(3.4, 1.6, 0.05), Color.WHITE, 1.0)
	_add_oriented_box(st_glass, gs_xf, Vector3( 2.8, 1.65, 1.24), Vector3(2.8, 1.6, 0.05), Color.WHITE, 1.0)
	_add_wall_box_world(layout, gs_xf, 0.0, -1.6, 5.2, 2.9)
	# Tall detached fuel canopy + 4 steel columns + 2 pump islands
	_add_oriented_box(st_roof, gs_xf, Vector3(0.0, 4.55, 5.6), Vector3(12.6, 0.46, 6.4), Color(0.78, 0.76, 0.72), 2.6)
	_add_oriented_box(st_paint, gs_xf, Vector3(0.0, 4.56, 8.85), Vector3(12.7, 0.44, 0.16), Color(0.64, 0.22, 0.18), 1.6)
	_add_oriented_box(st_paint, gs_xf, Vector3(0.0, 4.56, 2.35), Vector3(12.7, 0.44, 0.16), Color(0.64, 0.22, 0.18), 1.6)
	for cx in [-4.8, 4.8]:
		for cz in [3.4, 7.6]:
			_add_oriented_box(st_conc, gs_xf, Vector3(cx, 2.25, cz), Vector3(0.38, 4.5, 0.38), Color(0.72, 0.70, 0.68), 1.4)
			var wcol := gs_xf * Vector3(cx, 0.0, cz)
			layout.add_prop_collider(wcol.x, wcol.z, 0.28)
	for px in [-2.0, 2.0]:
		_add_oriented_box(st_conc, gs_xf, Vector3(px, 0.14, 5.6), Vector3(0.95, 0.26, 2.6), Color(0.76, 0.74, 0.70), 1.2)
		_add_oriented_box(st_paint, gs_xf, Vector3(px, 0.92, 5.6), Vector3(0.56, 1.38, 0.72), Color(0.66, 0.28, 0.20), 1.2)
		var wpump := gs_xf * Vector3(px, 0.0, 5.6)
		layout.add_prop_collider(wpump.x, wpump.z, 0.56)
	layout.register_building_meta("service_station", "Gas Station", gs_p.x, gs_p.z, 12.6, 11.2, "shop", false)

	# 5. Residential Cottage D (west side opposite Community Hall)
	var hd_p := Vector3(22.0, WorldLayout.sample_height(22.0, 30.0), 30.0)
	_build_exterior_house_c(layout, st_side, st_conc, st_wood, st_roof, st_glass, hd_p, PI)
	layout.register_building_meta("house_d", "House D", hd_p.x, hd_p.z, 8.4, 7.4, "house", false)

	# 6. Residential Cottage E (south of Community Hall)
	var he_p := Vector3(38.0, WorldLayout.sample_height(38.0, 44.5), 44.5)
	_build_exterior_house_c(layout, st_side, st_conc, st_wood, st_roof, st_glass, he_p, 0.0)
	layout.register_building_meta("house_e", "House E", he_p.x, he_p.z, 8.4, 7.4, "house", false)

	# 7. Residential Cottage F (south of House B)
	var hf_p := Vector3(63.0, WorldLayout.sample_height(63.0, 44.5), 44.5)
	_build_exterior_house_c(layout, st_side, st_conc, st_wood, st_roof, st_glass, hf_p, 0.0)
	layout.register_building_meta("house_f", "House F", hf_p.x, hf_p.z, 8.4, 7.4, "house", false)

	# 8. Small Rural Chapel w/ Steeple Spire (south-east corner landmark silhouette)
	var ch_p := Vector3(80.5, WorldLayout.sample_height(80.5, 44.0), 44.0)
	var ch_xf := Transform3D(Basis(Vector3.UP, PI), ch_p)
	_add_oriented_box(st_conc, ch_xf, Vector3(0.0, -0.58, 0.0), Vector3(8.8, 1.56, 12.6), Color(0.78, 0.76, 0.72), 2.4)
	_add_oriented_box(st_side, ch_xf, Vector3(0.0, 2.15, 0.0), Vector3(8.0, 4.3, 11.6), Color(0.88, 0.86, 0.80), 2.4)
	_add_gable_roof(st_roof, ch_xf, 8.4, 12.0, 4.3, 2.4, 0.55, Color(0.54, 0.46, 0.42))
	_add_oriented_box(st_side, ch_xf, Vector3(0.0, 6.2, 4.2), Vector3(2.5, 3.6, 2.5), Color(0.86, 0.84, 0.78), 1.8)
	_add_oriented_box(st_roof, ch_xf, Vector3(0.0, 9.2, 4.2), Vector3(2.7, 0.4, 2.7), Color(0.46, 0.42, 0.40), 1.6)
	_add_oriented_box(st_roof, ch_xf, Vector3(0.0, 11.0, 4.2), Vector3(1.5, 3.4, 1.5), Color(0.42, 0.40, 0.38), 1.4)
	_add_oriented_box(st_roof, ch_xf, Vector3(0.0, 13.7, 4.2), Vector3(0.55, 2.2, 0.55), Color(0.38, 0.36, 0.34), 1.0)
	_add_oriented_box(st_wood, ch_xf, Vector3(0.0, 1.25, 5.84), Vector3(1.7, 2.4, 0.14), Color(0.46, 0.34, 0.26), 1.4)
	for wz in [-3.2, 0.0, 3.0]:
		_add_oriented_box(st_glass, ch_xf, Vector3(-4.04, 2.15, wz), Vector3(0.06, 1.7, 0.9), Color.WHITE, 1.0)
		_add_oriented_box(st_glass, ch_xf, Vector3( 4.04, 2.15, wz), Vector3(0.06, 1.7, 0.9), Color.WHITE, 1.0)
	_add_wall_box_world(layout, ch_xf, 0.0, 0.0, 4.2, 6.0)
	layout.register_building_meta("chapel_small", "Chapel", ch_p.x, ch_p.z, 8.0, 11.6, "public", false)

	# 9. Elevated Steel Town Water Tower (16.5 m skyline landmark visible across whole valley!)
	var wt_p := Vector3(87.5, WorldLayout.sample_height(87.5, -3.5), -3.5)
	var leg_c := Color(0.42, 0.45, 0.46)
	var tank_c := Color(0.56, 0.58, 0.56)
	for lx in [-2.2, 2.2]:
		for lz in [-2.2, 2.2]:
			_add_oriented_box(st_roof, Transform3D.IDENTITY, wt_p + Vector3(lx, 5.2, lz), Vector3(0.34, 11.2, 0.34), leg_c, 2.0)
			layout.add_prop_collider(wt_p.x + lx, wt_p.z + lz, 0.30)
	# Cross-bracing tiers
	for by in [3.2, 6.4, 9.6]:
		_add_oriented_box(st_roof, Transform3D.IDENTITY, wt_p + Vector3(0.0, by, -2.2), Vector3(4.4, 0.16, 0.16), leg_c, 1.6)
		_add_oriented_box(st_roof, Transform3D.IDENTITY, wt_p + Vector3(0.0, by,  2.2), Vector3(4.4, 0.16, 0.16), leg_c, 1.6)
		_add_oriented_box(st_roof, Transform3D.IDENTITY, wt_p + Vector3(-2.2, by, 0.0), Vector3(0.16, 0.16, 4.4), leg_c, 1.6)
		_add_oriented_box(st_roof, Transform3D.IDENTITY, wt_p + Vector3( 2.2, by, 0.0), Vector3(0.16, 0.16, 4.4), leg_c, 1.6)
	# Center riser pipe + elevated cylindrical-octagonal water tank + cone cap
	_add_oriented_box(st_roof, Transform3D.IDENTITY, wt_p + Vector3(0.0, 5.4, 0.0), Vector3(0.75, 11.0, 0.75), Color(0.38, 0.40, 0.40), 2.0)
	_add_oriented_box(st_conc, Transform3D.IDENTITY, wt_p + Vector3(0.0, 10.6, 0.0), Vector3(5.6, 0.35, 5.6), Color(0.50, 0.50, 0.48), 2.0)
	_add_oriented_box(st_roof, Transform3D.IDENTITY, wt_p + Vector3(0.0, 12.9, 0.0), Vector3(5.0, 4.2, 5.0), tank_c, 2.2)
	_add_oriented_box(st_paint, Transform3D.IDENTITY, wt_p + Vector3(0.0, 13.0, 0.0), Vector3(5.08, 0.55, 5.08), Color(0.58, 0.36, 0.24), 1.8)
	_add_oriented_box(st_roof, Transform3D.IDENTITY, wt_p + Vector3(0.0, 15.6, 0.0), Vector3(3.8, 1.2, 3.8), tank_c.darkened(0.14), 2.0)
	_add_oriented_box(st_roof, Transform3D.IDENTITY, wt_p + Vector3(0.0, 16.5, 0.0), Vector3(1.6, 0.9, 1.6), tank_c.darkened(0.22), 1.4)

	# 10. Roadside Timber Bus Stop Shelter (south sidewalk near town entry)
	var bs_p := Vector3(26.5, WorldLayout.sample_height(26.5, 22.8), 22.8)
	var bs_xf := Transform3D(Basis(Vector3.UP, PI), bs_p)
	_add_oriented_box(st_conc, bs_xf, Vector3(0.0, 0.04, 0.0), Vector3(3.8, 0.16, 2.0), Color(0.76, 0.74, 0.70), 1.8)
	_add_oriented_box(st_wood, bs_xf, Vector3(0.0, 1.25, -0.85), Vector3(3.6, 2.2, 0.12), Color(0.56, 0.48, 0.38), 1.6)
	_add_oriented_box(st_wood, bs_xf, Vector3(-1.72, 1.25, 0.0), Vector3(0.14, 2.2, 1.8), Color(0.56, 0.48, 0.38), 1.4)
	_add_oriented_box(st_wood, bs_xf, Vector3( 1.72, 1.25, 0.0), Vector3(0.14, 2.2, 1.8), Color(0.56, 0.48, 0.38), 1.4)
	_add_oriented_box(st_roof, bs_xf, Vector3(0.0, 2.40, 0.05), Vector3(4.1, 0.14, 2.3), Color(0.46, 0.42, 0.38), 1.8)
	_add_oriented_box(st_wood, bs_xf, Vector3(0.0, 0.50, -0.52), Vector3(2.8, 0.12, 0.46), Color(0.64, 0.54, 0.42), 1.4)
	_add_wall_box_world(layout, bs_xf, 0.0, -0.82, 1.8, 0.16)

	# 11. Storytelling Street & Yard Props (dumpsters, park benches, crates, mailboxes, concrete planters)
	var dumpsters := [
		Vector3(55.2, WorldLayout.sample_height(55.2, 1.8), 1.8),
		Vector3(83.2, WorldLayout.sample_height(83.2, 1.8), 1.8),
		Vector3(41.2, WorldLayout.sample_height(41.2, -13.0), -13.0)
	]
	for dp in dumpsters:
		_add_oriented_box(st_paint, Transform3D.IDENTITY, dp + Vector3(0.0, 0.72, 0.0), Vector3(1.9, 1.4, 1.25), Color(0.20, 0.34, 0.28), 1.6)
		_add_oriented_box(st_roof, Transform3D.IDENTITY, dp + Vector3(0.0, 1.45, 0.0), Vector3(1.96, 0.10, 1.32), Color(0.18, 0.18, 0.19), 1.4)
		layout.add_prop_collider(dp.x, dp.z, 1.0)

	# Benches & picnic tables in Community Hall plaza
	for bx in [31.5, 40.5]:
		var bp := Vector3(bx, WorldLayout.sample_height(bx, 23.6), 23.6)
		_add_oriented_box(st_wood, Transform3D.IDENTITY, bp + Vector3(0.0, 0.46, 0.0), Vector3(1.9, 0.10, 0.50), Color(0.58, 0.48, 0.36), 1.2)
		_add_oriented_box(st_wood, Transform3D.IDENTITY, bp + Vector3(0.0, 0.78, 0.20), Vector3(1.9, 0.40, 0.08), Color(0.54, 0.44, 0.34), 1.2)
		_add_oriented_box(st_roof, Transform3D.IDENTITY, bp + Vector3(-0.78, 0.24, 0.0), Vector3(0.10, 0.46, 0.46), Color(0.24, 0.24, 0.24), 1.0)
		_add_oriented_box(st_roof, Transform3D.IDENTITY, bp + Vector3( 0.78, 0.24, 0.0), Vector3(0.10, 0.46, 0.46), Color(0.24, 0.24, 0.24), 1.0)

	# Crates stacked along Grocery & Garage side walls
	var crates := [
		Vector3(69.8, 0.36, 4.2), Vector3(69.8, 0.36, 5.4), Vector3(69.8, 1.04, 4.8),
		Vector3(72.0, 0.38, 6.2), Vector3(83.2, 0.38, 6.8), Vector3(56.5, 0.38, 6.8)
	]
	for cp in crates:
		var gy: float = WorldLayout.sample_height(cp.x, cp.z)
		_add_oriented_box(st_wood, Transform3D(Basis(Vector3.UP, cp.x * 0.3), Vector3(cp.x, gy + cp.y, cp.z)), Vector3.ZERO, Vector3(0.82, 0.72, 0.82), Color(0.68, 0.56, 0.40), 1.2)

	# Mailboxes fronting residential houses
	for mb in [Vector2(34.6, 8.9), Vector2(60.2, 24.4), Vector2(74.8, 24.4), Vector2(22.0, 24.4), Vector2(36.0, 40.2)]:
		var gy: float = WorldLayout.sample_height(mb.x, mb.y)
		_add_oriented_box(st_wood, Transform3D.IDENTITY, Vector3(mb.x, gy + 0.55, mb.y), Vector3(0.10, 1.12, 0.10), Color(0.52, 0.44, 0.36), 1.0)
		_add_oriented_box(st_paint, Transform3D.IDENTITY, Vector3(mb.x, gy + 1.16, mb.y), Vector3(0.24, 0.24, 0.46), Color(0.22, 0.30, 0.44), 1.0)

	# Low decorative shrub/hedge planters reclaiming abandoned town lots
	var hedge_pts := [
		Vector2(31.8, 7.6), Vector2(44.2, 7.6), Vector2(56.5, 25.0), Vector2(69.5, 25.0),
		Vector2(83.0, 24.8), Vector2(88.0, 9.6), Vector2(27.0, 32.5), Vector2(43.5, 32.5),
		Vector2(57.5, -6.5), Vector2(74.5, -6.5), Vector2(31.5, -6.5), Vector2(76.0, 38.0)
	]
	for hp in hedge_pts:
		var gy: float = WorldLayout.sample_height(hp.x, hp.y)
		var gcol := Color(0.24, 0.32, 0.18).lerp(Color(0.32, 0.36, 0.20), fposmod(hp.x * 0.17, 1.0))
		_add_oriented_box(st_paint, Transform3D(Basis(Vector3.UP, hp.x * 0.4), Vector3(hp.x, gy + 0.38, hp.y)), Vector3.ZERO, Vector3(1.8, 0.78, 1.15), gcol, 1.4)

