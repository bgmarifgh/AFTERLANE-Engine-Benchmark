class_name E4WorldBuilder
extends RefCounted

## AFTERLANE E4 — Industrial Zone ("Westgate Depot"), Farmland ("Oakridge Farms"),
## River ("Millbrook Creek") with 3 Bridges, and Interconnected District Roads.
## Optimized for Redmi Note 7 Pro (Adreno 612, GL Compatibility / OpenGL ES 3.0):
## - Batched SurfaceTool static meshes (low draw call count)
## - Zero-sampler animated procedural water shader (water_e4.gdshader)
## - Reuses existing CC0 PBR textures (0 extra VRAM for materials!)
## - MultiMeshInstance3D for riverbank rocks, reeds & reclaiming yard weeds
## - Registers all buildings in WorldLayout.buildings_meta for minimap & diagnostics

const TOWN_TEX_DIR: String = "res://assets/town/textures/"

# Minimal 5x7 uppercase bitmap glyphs for crisp zero-VRAM procedural signboards
const GLYPHS: Dictionary = {
	" ": ["00000","00000","00000","00000","00000","00000","00000"],
	"A": ["01110","10001","10001","11111","10001","10001","10001"],
	"B": ["11110","10001","10001","11110","10001","10001","11110"],
	"C": ["01111","10000","10000","10000","10000","10000","01111"],
	"D": ["11110","10001","10001","10001","10001","10001","11110"],
	"E": ["11111","10000","10000","11110","10000","10000","11111"],
	"F": ["11111","10000","10000","11110","10000","10000","10000"],
	"G": ["01111","10000","10000","10111","10001","10001","01110"],
	"H": ["10001","10001","10001","11111","10001","10001","10001"],
	"I": ["11111","00100","00100","00100","00100","00100","11111"],
	"J": ["00111","00010","00010","00010","10010","10010","01100"],
	"K": ["10001","10010","10100","11000","10100","10010","10001"],
	"L": ["10000","10000","10000","10000","10000","10000","11111"],
	"M": ["10001","11011","10101","10101","10001","10001","10001"],
	"N": ["10001","11001","10101","10011","10001","10001","10001"],
	"O": ["01110","10001","10001","10001","10001","10001","01110"],
	"P": ["11110","10001","10001","11110","10000","10000","10000"],
	"R": ["11110","10001","10001","11110","10100","10010","10001"],
	"S": ["01111","10000","10000","01110","00001","00001","11110"],
	"T": ["11111","00100","00100","00100","00100","00100","00100"],
	"U": ["10001","10001","10001","10001","10001","10001","01110"],
	"V": ["10001","10001","10001","10001","01010","01010","00100"],
	"W": ["10001","10001","10001","10101","10101","11011","10001"],
	"Y": ["10001","10001","01010","00100","00100","00100","00100"],
	"-": ["00000","00000","00000","11111","00000","00000","00000"]
}

static func _load_town_tex(file_name: String) -> Texture2D:
	var path: String = TOWN_TEX_DIR + file_name
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path) as Texture2D
	return null

static func _make_tex_mat(tex: Texture2D, normal_tex: Texture2D = null, rough: float = 0.90, metal: float = 0.0, orm_tex: Texture2D = null, enable_spec: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	if tex != null:
		mat.albedo_texture = tex
	if normal_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = normal_tex
		mat.normal_scale = 0.80
	if orm_tex != null:
		mat.orm_texture = orm_tex
		mat.ao_enabled = true
		mat.ao_light_affect = 0.45
		mat.roughness = 1.0
		mat.metallic = 1.0
	else:
		mat.roughness = rough
		mat.metallic = metal
	mat.vertex_color_use_as_albedo = true
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX if (enable_spec or orm_tex != null) else BaseMaterial3D.SPECULAR_DISABLED
	return mat

static func _add_box(st: SurfaceTool, xf: Transform3D, center: Vector3, size: Vector3, col: Color, uv_tile: float = 2.4) -> void:
	TownBuilder._add_oriented_box(st, xf, center, size, col, uv_tile)

static func _add_wall_box(layout: WorldLayout, xf: Transform3D, lcx: float, lcz: float, hx: float, hz: float) -> void:
	TownBuilder._add_wall_box_world(layout, xf, lcx, lcz, hx, hz)

static func _add_cyl(
	st: SurfaceTool,
	center_base: Vector3,
	radius_bot: float,
	radius_top: float,
	height: float,
	sides: int,
	col: Color
) -> void:
	var step: float = TAU / float(sides)
	for i in range(sides):
		var a0: float = float(i) * step
		var a1: float = float(i + 1) * step
		var b0 := center_base + Vector3(cos(a0) * radius_bot, 0.0, sin(a0) * radius_bot)
		var b1 := center_base + Vector3(cos(a1) * radius_bot, 0.0, sin(a1) * radius_bot)
		var t0 := center_base + Vector3(cos(a0) * radius_top, height, sin(a0) * radius_top)
		var t1 := center_base + Vector3(cos(a1) * radius_top, height, sin(a1) * radius_top)
		var nrm := Vector3(cos((a0 + a1) * 0.5), 0.0, sin((a0 + a1) * 0.5))
		var u0: float = float(i) / float(sides) * 2.0
		var u1: float = float(i + 1) / float(sides) * 2.0
		MeshFactory._add_tri_uv(st, t0, Vector2(u0, 1.0), b1, Vector2(u1, 0.0), t1, Vector2(u1, 1.0), nrm, col)
		MeshFactory._add_tri_uv(st, t0, Vector2(u0, 1.0), b0, Vector2(u0, 0.0), b1, Vector2(u1, 0.0), nrm, col)
		# Top cap
		var tc := center_base + Vector3(0.0, height, 0.0)
		MeshFactory._add_tri_uv(st, tc, Vector2(0.5, 0.5), t0, Vector2(cos(a0), sin(a0)), t1, Vector2(cos(a1), sin(a1)), Vector3.UP, col.lightened(0.06))

static func _add_cone_roof(st: SurfaceTool, center_base: Vector3, radius: float, height: float, sides: int, col: Color) -> void:
	var apex := center_base + Vector3(0.0, height, 0.0)
	var step: float = TAU / float(sides)
	for i in range(sides):
		var a0: float = float(i) * step
		var a1: float = float(i + 1) * step
		var p0 := center_base + Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var p1 := center_base + Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		var mid_a: float = (a0 + a1) * 0.5
		var nrm := Vector3(cos(mid_a) * height, radius * 0.6, sin(mid_a) * height).normalized()
		MeshFactory._add_tri_uv(st, apex, Vector2(0.5, 0.0), p0, Vector2(0.0, 1.0), p1, Vector2(1.0, 1.0), nrm, col)

static func _add_committed(parent: Node3D, node_name: String, st: SurfaceTool, mat: Material, cast_shadow: bool, needs_tangents: bool = true, vis_end: float = 0.0) -> int:
	if needs_tangents:
		st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		push_warning("E4WorldBuilder: empty mesh skipped: " + node_name)
		return 0
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = vis_end # 0.0 = never cull major district structures by origin distance
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	return 1

static func build_e4(parent: Node3D, layout: WorldLayout) -> Dictionary:
	var root := Node3D.new()
	root.name = "E4_Industrial_Farm_River"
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
	var dirt_tex := MeshFactory.load_tex("dirt_albedo.jpg")
	var rock_tex := MeshFactory.load_tex("rock_albedo.jpg")
	var rock_n := MeshFactory.load_tex("rock_normal.jpg")
	var rock_orm := MeshFactory.load_tex("rock_orm.png")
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

	var mat_conc := _make_tex_mat(concrete_tex, concrete_n, 0.94, 0.0, concrete_orm)
	var mat_asph := _make_tex_mat(asphalt_tex, asphalt_n, 0.90, 0.0, asphalt_orm)
	var mat_metal := _make_tex_mat(rust_tex, rust_n, 0.72, 0.34, rust_orm, true)
	var mat_wood := _make_tex_mat(wood_tex, wood_n, 0.92, 0.0, wood_orm)
	var mat_side := _make_tex_mat(siding_tex, siding_n if siding_n != null else wood_n, 0.92, 0.0, siding_orm)
	var mat_brick := _make_tex_mat(brick_tex, brick_n if brick_n != null else concrete_n, 0.94, 0.0, brick_orm)
	var mat_trim := _make_tex_mat(trim_tex, trim_n, 0.76, 0.28, trim_orm, true)
	var mat_atlas := _make_tex_mat(atlas_tex, atlas_n, 0.80, 0.22, atlas_orm, true)
	var mat_paint := MeshFactory.make_matte_vertex_material()
	mat_paint.roughness = 0.68
	mat_paint.metallic = 0.22
	mat_paint.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	var mat_field := _make_tex_mat(dirt_tex, null, 0.96, 0.0)
	var mat_glass := StandardMaterial3D.new()
	mat_glass.albedo_color = Color(0.22, 0.27, 0.29, 0.54)
	mat_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_glass.roughness = 0.24
	mat_glass.metallic = 0.20
	mat_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mat_cable := MeshFactory.make_unshaded_color_material(Color(0.08, 0.08, 0.09))

	var st_conc := SurfaceTool.new(); st_conc.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_asph := SurfaceTool.new(); st_asph.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_metal := SurfaceTool.new(); st_metal.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_wood := SurfaceTool.new(); st_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_side := SurfaceTool.new(); st_side.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_brick := SurfaceTool.new(); st_brick.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_paint := SurfaceTool.new(); st_paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_field := SurfaceTool.new(); st_field.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_glass := SurfaceTool.new(); st_glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_cable := SurfaceTool.new(); st_cable.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_trim := SurfaceTool.new(); st_trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_atlas := SurfaceTool.new(); st_atlas.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. River & Irrigation Ditch Water Surface (0-sampler shader, 1 draw call!)
	var water_mat: Material = _build_water_surface(root)
	var water_ok: bool = water_mat != null

	# 2. Bridges (Main drivable concrete, Pedestrian timber footbridge, Farm drivable timber bridge + Ditch culvert)
	_build_bridges(layout, st_conc, st_asph, st_metal, st_wood)

	# 3. Industrial Zone — Westgate Depot (x=-104..-44, z=-42..6)
	var ind_count: int = _build_industrial_zone(layout, st_conc, st_asph, st_metal, st_brick, st_wood, st_paint, st_glass, st_cable)

	# 4. Farmland — Oakridge Farms (x=-102..-42, z=26..90)
	var farm_count: int = _build_farmland(layout, st_conc, st_side, st_wood, st_metal, st_paint, st_field, st_glass)

	# 4b. E4 Roadside & environmental detail (abandoned roadside vehicles, damaged asphalt, utility poles + cables, culvert pipe, debris)
	_build_e4_roadside_details(layout, st_conc, st_asph, st_metal, st_wood, st_paint, st_glass, st_cable)

	# 4c. Architectural trim sheet (structural steel I-beams, pipe collars, hazard loading frames, fascias) & prop atlas
	_build_e4_trim_and_atlas(layout, st_trim, st_atlas)

	# Commit static batched district meshes (shadow casting limited to primary structures!)
	var meshes_created: int = 0
	meshes_created += _add_committed(root, "E4Concrete", st_conc, mat_conc, false, true)
	meshes_created += _add_committed(root, "E4Asphalt", st_asph, mat_asph, false, true)
	meshes_created += _add_committed(root, "E4IndustrialMetal", st_metal, mat_metal, true, true)
	meshes_created += _add_committed(root, "E4TimberStructures", st_wood, mat_wood, true, true)
	meshes_created += _add_committed(root, "E4FarmSiding", st_side, mat_side, true, true)
	meshes_created += _add_committed(root, "E4BrickWork", st_brick, mat_brick, true, true)
	meshes_created += _add_committed(root, "E4ArchTrim", st_trim, mat_trim, false, true)
	meshes_created += _add_committed(root, "E4AtlasProps", st_atlas, mat_atlas, true, true)
	meshes_created += _add_committed(root, "E4PaintedProps", st_paint, mat_paint, true, false)
	meshes_created += _add_committed(root, "E4CropFields", st_field, mat_field, false, false)
	meshes_created += _add_committed(root, "E4GlassWindows", st_glass, mat_glass, false, false, 115.0)
	meshes_created += _add_committed(root, "E4UtilityCables", st_cable, mat_cable, false, false, 115.0)

	# 5. MultiMesh riverbank boulders & reclaiming reeds/weeds (visibility-capped for Adreno 612!)
	var bank_info: Dictionary = _build_river_banks_and_weeds(root, layout, rock_tex, rock_n, rock_orm)
	var bank_nodes: Array = bank_info["nodes"]
	var weed_wind_mat: Material = bank_info["weed_mat"]

	# 6. Crisp procedural weathered signs (0 external PNG bloat)
	_add_proc_sign(root, "SignWestgate", "WESTGATE DEPOT", Vector3(-60.8, WorldLayout.sample_height(-60.8, 6.5) + 1.85, 6.5), Vector2(3.6, 1.0), 0.0, Color(0.18, 0.24, 0.26), Color(0.92, 0.80, 0.36))
	_add_proc_sign(root, "SignOakridge", "OAKRIDGE FARMS", Vector3(-62.5, WorldLayout.sample_height(-62.5, 19.6) + 1.75, 19.6), Vector2(3.4, 0.95), PI, Color(0.30, 0.16, 0.12), Color(0.95, 0.89, 0.72))
	_add_proc_sign(root, "SignBridge", "BRIDGE", Vector3(-13.8, WorldLayout.sample_height(-13.8, 9.4) + 1.65, 9.4), Vector2(2.2, 0.75), -PI * 0.5, Color(0.76, 0.56, 0.16), Color(0.10, 0.10, 0.10))
	_add_proc_sign(root, "SignDepotDir", "DEPOT", Vector3(-62.0, WorldLayout.sample_height(-62.0, 15.6) + 1.55, 15.6), Vector2(1.9, 0.65), PI * 0.5, Color(0.18, 0.32, 0.24), Color(0.92, 0.92, 0.88))

	# 7. Selective static BoxOccluder3D instances (never seal open factory/barn doorways!)
	var iy: float = WorldLayout.IND_TARGET_ELEV
	var fy: float = WorldLayout.FARM_TARGET_ELEV
	var occ_count: int = 0
	occ_count += TownBuilder._add_box_occluder(root, "Occ_WarehouseNorth", Vector3(-56.0, iy + 2.75, -28.0), Vector3(13.4, 4.9, 8.4))
	occ_count += TownBuilder._add_box_occluder(root, "Occ_FactoryBackWall", Vector3(-82.0, iy + 3.0, -30.0), Vector3(19.6, 5.8, 0.35))
	occ_count += TownBuilder._add_box_occluder(root, "Occ_FactoryWestWall", Vector3(-92.0, iy + 3.0, -24.0), Vector3(0.35, 5.8, 11.6))
	occ_count += TownBuilder._add_box_occluder(root, "Occ_BarnBackWall", Vector3(-87.0, fy + 2.4, 48.0), Vector3(0.35, 4.6, 9.6))

	# 8. Red industrial aviation/hazard warning beacons (Westgate silos & gantry crane)
	var warn_mat := StandardMaterial3D.new()
	warn_mat.albedo_color = Color(0.95, 0.22, 0.16)
	warn_mat.emission_enabled = true
	warn_mat.emission = Color(1.0, 0.18, 0.10)
	warn_mat.emission_energy_multiplier = 0.25
	warn_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var beacon_mesh := SphereMesh.new()
	beacon_mesh.radius = 0.24; beacon_mesh.height = 0.48; beacon_mesh.radial_segments = 6; beacon_mesh.rings = 3
	var beacon_pts: Array[Vector3] = [
		Vector3(-97.5, iy + 7.2 + 1.40, -18.0),
		Vector3(-97.5, iy + 8.4 + 1.40, -11.5),
		Vector3(-97.5, iy + 7.2 + 1.40, -5.0),
		Vector3(-52.2, iy + 9.65, -13.0)
	]
	for bi in range(beacon_pts.size()):
		var b_mi := MeshInstance3D.new()
		b_mi.name = "WarningBeacon_%d" % bi
		b_mi.mesh = beacon_mesh
		b_mi.material_override = warn_mat
		b_mi.position = beacon_pts[bi]
		b_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(b_mi)

	# 9. Shadowless warm interior fill lights inside enterable Main Factory Hall & Red Barn
	var fac_light := OmniLight3D.new()
	fac_light.name = "FactoryInteriorFillLight"
	fac_light.position = Vector3(-82.0, iy + 4.8, -24.0)
	fac_light.light_color = Color(1.0, 0.78, 0.48)
	fac_light.light_energy = 0.0
	fac_light.omni_range = 14.5
	fac_light.omni_attenuation = 1.35
	fac_light.shadow_enabled = false
	fac_light.visible = false
	root.add_child(fac_light)

	var barn_light := OmniLight3D.new()
	barn_light.name = "BarnInteriorFillLight"
	barn_light.position = Vector3(-80.0, fy + 3.6, 48.0)
	barn_light.light_color = Color(1.0, 0.74, 0.44)
	barn_light.light_energy = 0.0
	barn_light.omni_range = 11.5
	barn_light.omni_attenuation = 1.4
	barn_light.shadow_enabled = false
	barn_light.visible = false
	root.add_child(barn_light)

	# 10. Lightweight ES 3.0 additive volumetric-style skylight sun-shaft quads inside Factory Hall & Red Barn
	var shaft_mat := StandardMaterial3D.new()
	shaft_mat.albedo_color = Color(1.0, 0.94, 0.78, 0.11)
	shaft_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shaft_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shaft_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shaft_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shaft_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var shaft_nodes: Array[MeshInstance3D] = []
	var shaft_mesh := QuadMesh.new()
	shaft_mesh.size = Vector2(2.6, 6.4)
	var shaft_pts: Array[Vector3] = [
		Vector3(-86.0, iy + 3.1, -24.0),
		Vector3(-78.0, iy + 3.1, -24.0),
		Vector3(-80.0, fy + 2.8, 48.0)
	]
	for si in range(shaft_pts.size()):
		var smi := MeshInstance3D.new()
		smi.name = "SkylightShaft_%d" % si
		smi.mesh = shaft_mesh
		smi.material_override = shaft_mat
		smi.position = shaft_pts[si]
		smi.rotation = Vector3(0.0, 0.48 + float(si) * 0.65, 0.24)
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smi.visibility_range_end = 95.0
		root.add_child(smi)
		shaft_nodes.append(smi)

	return {
		"instantiated": meshes_created >= 10 and water_ok,
		"meshes_created": meshes_created,
		"water_ok": water_ok,
		"water_mat": water_mat,
		"industrial_buildings": ind_count,
		"farm_buildings": farm_count,
		"bridges": 3,
		"bank_detail_nodes": bank_nodes,
		"total_e4_buildings": ind_count + farm_count,
		"occluder_count": occ_count,
		"warn_light_mat": warn_mat,
		"interior_lights": [fac_light, barn_light],
		"light_shaft_nodes": shaft_nodes,
		"light_shaft_mat": shaft_mat,
		"wind_foliage_mats": [weed_wind_mat] if weed_wind_mat is ShaderMaterial else [],
		"wet_mats": [
			{"mat": mat_asph, "wet_rough": 0.24, "darken": 0.64},
			{"mat": mat_conc, "wet_rough": 0.36, "darken": 0.72},
			{"mat": mat_metal, "wet_rough": 0.28, "darken": 0.76},
			{"mat": mat_side, "wet_rough": 0.44, "darken": 0.78},
			{"mat": mat_trim, "wet_rough": 0.30, "darken": 0.76},
			{"mat": mat_atlas, "wet_rough": 0.34, "darken": 0.76}
		]
	}

static func _build_e4_trim_and_atlas(layout: WorldLayout, st_trim: SurfaceTool, st_atlas: SurfaceTool) -> void:
	var iy: float = WorldLayout.IND_TARGET_ELEV
	var fy: float = WorldLayout.FARM_TARGET_ELEV

	# Structural steel I-beams (band 4), galvanized fascia (band 3), hazard dock stripes (band 6), pipe collars (band 5)
	var fac_xf := Transform3D(Basis.IDENTITY, Vector3(-82.0, iy, -24.0))
	TownBuilder._add_trim_box(st_trim, fac_xf, Vector3(0.0, 5.95, 6.18), Vector3(20.6, 0.34, 0.26), 4, 2.4)
	TownBuilder._add_trim_box(st_trim, fac_xf, Vector3(0.0, 5.95, -6.18), Vector3(20.6, 0.34, 0.26), 3, 2.4)
	for hx in [-3.4, 3.4]:
		TownBuilder._add_trim_box(st_trim, fac_xf, Vector3(hx, 1.85, 6.24), Vector3(0.36, 3.6, 0.20), 6, 1.4)
	# Overhead pipe collars along gantry line
	for px in [-94.0, -86.0, -78.0, -70.0]:
		TownBuilder._add_trim_box(st_trim, Transform3D.IDENTITY, Vector3(px, iy + 5.2, -13.0), Vector3(0.45, 0.72, 0.72), 5, 1.2)

	# Warehouse loading dock hazard bumpers & Red Barn cornice trim
	var wh_xf := Transform3D(Basis.IDENTITY, Vector3(-56.0, iy, -28.0))
	TownBuilder._add_trim_box(st_trim, wh_xf, Vector3(0.0, 5.15, 4.46), Vector3(13.8, 0.30, 0.24), 3, 2.6)
	TownBuilder._add_trim_box(st_trim, wh_xf, Vector3(0.0, 0.85, 4.48), Vector3(5.6, 0.28, 0.20), 6, 1.8)
	var barn_xf := Transform3D(Basis.IDENTITY, Vector3(-80.0, fy, 48.0))
	TownBuilder._add_trim_box(st_trim, barn_xf, Vector3(7.16, 4.35, 0.0), Vector3(0.24, 0.28, 10.6), 2, 2.2)

	# Corrugated shipping containers (atlas quad 1 tinted olive/oxide/slate) in Westgate Depot yard
	var cont_specs: Array = [
		[Vector3(-64.2, iy + 1.28, -11.5), 0.12, Color(0.26, 0.38, 0.44)],
		[Vector3(-74.0, iy + 1.28, -10.2), -0.06, Color(0.50, 0.28, 0.22)],
		[Vector3(-87.5, iy + 1.28, -8.8), 0.04, Color(0.32, 0.40, 0.28)]
	]
	for cs in cont_specs:
		var cp: Vector3 = cs[0]
		TownBuilder._add_atlas_box(st_atlas, Transform3D(Basis(Vector3.UP, float(cs[1])), cp), Vector3.ZERO, Vector3(6.0, 2.52, 2.42), 1, cs[2])
		layout.add_prop_collider(cp.x, cp.z, 2.1)

	# Wood crates (quad 0), jersey barriers (quad 2), and industrial electrical cabinets (quad 3)
	for crp in [Vector3(-75.2, iy + 0.42, -23.0), Vector3(-76.1, iy + 0.42, -23.2), Vector3(-75.6, iy + 1.22, -23.1), Vector3(-76.8, fy + 0.42, 43.2)]:
		TownBuilder._add_atlas_box(st_atlas, Transform3D(Basis(Vector3.UP, crp.x * 0.25), crp), Vector3.ZERO, Vector3(0.90, 0.82, 0.90), 0, Color(0.96, 0.92, 0.86))
	for jb in [Vector3(-62.5, iy + 0.44, 0.8), Vector3(-55.8, iy + 0.44, -19.8), Vector3(-44.0, WorldLayout.sample_height(-44.0, 12.2) + 0.44, 12.2)]:
		TownBuilder._add_atlas_box(st_atlas, Transform3D(Basis(Vector3.UP, 0.08), jb), Vector3.ZERO, Vector3(2.4, 0.88, 0.58), 2, Color(0.92, 0.90, 0.86))
	for ec in [Vector3(-71.8, iy + 1.35, -24.0), Vector3(-62.9, iy + 1.35, -28.0)]:
		TownBuilder._add_atlas_box(st_atlas, Transform3D(Basis(Vector3.UP, PI * 0.5), ec), Vector3.ZERO, Vector3(0.84, 1.15, 0.36), 3, Color.WHITE)

static func _build_water_surface(root: Node3D) -> Material:
	var sh_path := "res://shaders/water_e4.gdshader"
	if not ResourceLoader.exists(sh_path):
		push_warning("E4WorldBuilder: missing water_e4.gdshader")
		return null
	var mat := ShaderMaterial.new()
	mat.shader = ResourceLoader.load(sh_path) as Shader

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wy: float = WorldLayout.WATER_LEVEL

	# Main meandering river ribbon (z = -126..126, 84 segments, 4 strips across width for smooth alpha bank fade)
	var segs: int = 84
	var z_min: float = -126.0
	var z_max: float = 126.0
	var dz: float = (z_max - z_min) / float(segs)
	var across: Array[float] = [-1.20, -0.62, 0.0, 0.62, 1.20]
	var alphas: Array[float] = [0.0, 0.72, 1.0, 0.72, 0.0]

	for i in range(segs):
		var z0: float = z_min + float(i) * dz
		var z1: float = z0 + dz
		var x0: float = WorldLayout.river_center_x(z0)
		var x1: float = WorldLayout.river_center_x(z1)
		var w0: float = WorldLayout.river_half_width(z0)
		var w1: float = WorldLayout.river_half_width(z1)
		for k in range(across.size() - 1):
			var p00 := Vector3(x0 + across[k] * w0, wy, z0)
			var p10 := Vector3(x0 + across[k + 1] * w0, wy, z0)
			var p01 := Vector3(x1 + across[k] * w1, wy, z1)
			var p11 := Vector3(x1 + across[k + 1] * w1, wy, z1)
			var c0 := Color(0.0, 0.0, 0.0, alphas[k])
			var c1 := Color(0.0, 0.0, 0.0, alphas[k + 1])
			MeshFactory._add_tri_vcols(st, p00, Vector2(0, 0), c0, p10, Vector2(1, 0), c1, p11, Vector2(1, 1), c1, Vector3.UP)
			MeshFactory._add_tri_vcols(st, p00, Vector2(0, 0), c0, p11, Vector2(1, 1), c1, p01, Vector2(0, 1), c0, Vector3.UP)

	# Farm irrigation drainage ditch ribbon (x = -100..-24.2, z = 57.5)
	var d_segs: int = 18
	var dx: float = (WorldLayout.DITCH_MAX_X - WorldLayout.DITCH_MIN_X) / float(d_segs)
	var dhw: float = WorldLayout.DITCH_HALF_W * 1.15
	var dy: float = WorldLayout.WATER_LEVEL - 0.02
	for i in range(d_segs):
		var xa: float = WorldLayout.DITCH_MIN_X + float(i) * dx
		var xb: float = xa + dx
		var zc: float = WorldLayout.DITCH_Z
		var c_edge := Color(1.0, 0.0, 0.0, 0.15)
		var c_mid := Color(1.0, 0.0, 0.0, 0.85)
		var p00 := Vector3(xa, dy, zc - dhw); var p10 := Vector3(xb, dy, zc - dhw)
		var p0m := Vector3(xa, dy, zc);       var p1m := Vector3(xb, dy, zc)
		var p01 := Vector3(xa, dy, zc + dhw); var p11 := Vector3(xb, dy, zc + dhw)
		MeshFactory._add_tri_vcols(st, p00, Vector2(0, 0), c_edge, p10, Vector2(1, 0), c_edge, p1m, Vector2(1, 1), c_mid, Vector3.UP)
		MeshFactory._add_tri_vcols(st, p00, Vector2(0, 0), c_edge, p1m, Vector2(1, 1), c_mid, p0m, Vector2(0, 1), c_mid, Vector3.UP)
		MeshFactory._add_tri_vcols(st, p0m, Vector2(0, 0), c_mid, p1m, Vector2(1, 0), c_mid, p11, Vector2(1, 1), c_edge, Vector3.UP)
		MeshFactory._add_tri_vcols(st, p0m, Vector2(0, 0), c_mid, p11, Vector2(1, 1), c_edge, p01, Vector2(0, 1), c_edge, Vector3.UP)

	var mi := MeshInstance3D.new()
	mi.name = "E4WaterSurface"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 0.0
	root.add_child(mi)
	return mat if mi.mesh != null else null

static func _build_bridges(
	layout: WorldLayout,
	st_conc: SurfaceTool,
	st_asph: SurfaceTool,
	st_metal: SurfaceTool,
	st_wood: SurfaceTool
) -> void:
	# 1. MAIN DRIVABLE CONCRETE & STEEL GIRDER BRIDGE (x=-24.27, z=13.58)
	var mx: float = WorldLayout.BRIDGE_MAIN_X
	var mz: float = WorldLayout.BRIDGE_MAIN_Z
	var my: float = WorldLayout.BRIDGE_MAIN_Y
	var mhl: float = WorldLayout.BRIDGE_MAIN_HALF_L
	var mfhl: float = WorldLayout.BRIDGE_MAIN_FLAT_HALF_L
	var mhw: float = WorldLayout.BRIDGE_MAIN_HALF_W

	# Main flat concrete deck slab + asphalt top wearing course
	_add_box(st_conc, Transform3D.IDENTITY, Vector3(mx, my - 0.30, mz), Vector3(mfhl * 2.0, 0.58, mhw * 2.0 + 0.5), Color(0.80, 0.78, 0.74), 2.4)
	_add_box(st_asph, Transform3D.IDENTITY, Vector3(mx, my + 0.015, mz), Vector3(mfhl * 2.0 + 0.2, 0.05, mhw * 2.0 - 0.2), Color(0.90, 0.88, 0.84), 3.0)
	# Dashed yellow centerline on bridge
	for dx in [-4.5, 0.0, 4.5]:
		_add_box(st_conc, Transform3D.IDENTITY, Vector3(mx + dx, my + 0.042, mz), Vector3(2.2, 0.015, 0.16), Color(0.92, 0.78, 0.30), 1.0)
	# Sloped concrete approach ramps matching WorldLayout.bridge_deck_height exactly!
	for side in [-1.0, 1.0]:
		var x_in: float = mx + side * mfhl
		var x_out: float = mx + side * mhl
		var y_out: float = WorldLayout.sample_height(x_out, mz)
		var ramp_mid := Vector3((x_in + x_out) * 0.5, (my + y_out) * 0.5 - 0.22, mz)
		var ramp_len: float = sqrt(pow(x_out - x_in, 2.0) + pow(my - y_out, 2.0))
		var tilt_z: float = atan2(my - y_out, x_in - x_out)
		var rxf := Transform3D(Basis(Vector3.BACK, tilt_z), ramp_mid)
		_add_box(st_conc, rxf, Vector3.ZERO, Vector3(ramp_len + 0.4, 0.44, mhw * 2.0 + 0.4), Color(0.76, 0.74, 0.70), 2.4)
		_add_box(st_asph, rxf, Vector3(0.0, 0.23, 0.0), Vector3(ramp_len + 0.3, 0.04, mhw * 2.0 - 0.2), Color(0.84, 0.82, 0.78), 3.0)
		# Concrete abutment piers descending into riverbed
		_add_box(st_conc, Transform3D.IDENTITY, Vector3(mx + side * 6.4, -0.55, mz), Vector3(1.1, 2.8, mhw * 2.0 + 0.3), Color(0.68, 0.67, 0.64), 2.2)

	# Steel underside I-beams + solid concrete side parapet guardrails (guides vehicle safely!)
	for sz in [-1.0, 1.0]:
		var rz: float = mz + sz * (mhw + 0.05)
		_add_box(st_metal, Transform3D.IDENTITY, Vector3(mx, my - 0.62, mz + sz * (mhw - 0.4)), Vector3(mfhl * 2.0 + 1.0, 0.38, 0.30), Color(0.46, 0.38, 0.34), 2.0)
		_add_box(st_conc, Transform3D.IDENTITY, Vector3(mx, my + 0.56, rz), Vector3(mfhl * 2.0 + 1.2, 1.08, 0.44), Color(0.82, 0.80, 0.76), 2.2)
		# Parapet guardrail colliders — prevents car from ever slipping off bridge into creek!
		layout.add_wall_box(mx, rz + sz * 0.12, mfhl + 1.8, 0.28)
		# Bridge corner reflector bollards
		for bx in [-mfhl - 0.8, mfhl + 0.8]:
			_add_box(st_metal, Transform3D.IDENTITY, Vector3(mx + bx, my + 0.58, rz), Vector3(0.24, 1.16, 0.24), Color(0.76, 0.58, 0.20), 1.0)

	# 2. PEDESTRIAN TIMBER FOOTBRIDGE (x=-32.71, z=-18.0)
	var px: float = WorldLayout.BRIDGE_PED_X
	var pz: float = WorldLayout.BRIDGE_PED_Z
	var py: float = WorldLayout.BRIDGE_PED_Y
	var phl: float = WorldLayout.BRIDGE_PED_HALF_L
	var pfhl: float = WorldLayout.BRIDGE_PED_FLAT_HALF_L
	var phw: float = WorldLayout.BRIDGE_PED_HALF_W

	_add_box(st_wood, Transform3D.IDENTITY, Vector3(px, py - 0.12, pz), Vector3(pfhl * 2.0, 0.24, phw * 2.0 + 0.2), Color(0.62, 0.52, 0.40), 2.0)
	for side in [-1.0, 1.0]:
		var x_in_p: float = px + side * pfhl
		var x_out_p: float = px + side * phl
		var y_out_p: float = WorldLayout.sample_height(x_out_p, pz)
		var r_mid := Vector3((x_in_p + x_out_p) * 0.5, (py + y_out_p) * 0.5 - 0.10, pz)
		var r_len: float = sqrt(pow(x_out_p - x_in_p, 2.0) + pow(py - y_out_p, 2.0))
		var r_tilt: float = atan2(py - y_out_p, x_in_p - x_out_p)
		_add_box(st_wood, Transform3D(Basis(Vector3.BACK, r_tilt), r_mid), Vector3.ZERO, Vector3(r_len + 0.2, 0.20, phw * 2.0 + 0.1), Color(0.58, 0.48, 0.36), 2.0)
		# Timber piles into riverbed
		for sz_p in [-1.0, 1.0]:
			_add_box(st_wood, Transform3D.IDENTITY, Vector3(px + side * 4.4, -0.55, pz + sz_p * (phw - 0.15)), Vector3(0.28, 2.6, 0.28), Color(0.42, 0.34, 0.26), 1.6)
		# Side wooden handrails + collider
		var hr_z: float = pz + side * phw
		_add_box(st_wood, Transform3D.IDENTITY, Vector3(px, py + 0.94, hr_z), Vector3(pfhl * 2.0 + 0.6, 0.10, 0.10), Color(0.68, 0.58, 0.46), 1.8)
		_add_box(st_wood, Transform3D.IDENTITY, Vector3(px, py + 0.50, hr_z), Vector3(pfhl * 2.0 + 0.6, 0.08, 0.08), Color(0.64, 0.54, 0.42), 1.8)
		for post_x in [-6.0, -3.0, 0.0, 3.0, 6.0]:
			_add_box(st_wood, Transform3D.IDENTITY, Vector3(px + post_x, py + 0.50, hr_z), Vector3(0.14, 1.08, 0.14), Color(0.54, 0.44, 0.34), 1.4)
		layout.add_wall_box(px, hr_z + side * 0.08, pfhl + 0.8, 0.16)
		# Center entrance timber bollard (player walks past easily; car stays out!)
		_add_box(st_metal, Transform3D.IDENTITY, Vector3(px + side * (phl - 0.2), WorldLayout.sample_support_height(px + side * (phl - 0.2), pz) + 0.48, pz), Vector3(0.20, 0.96, 0.20), Color(0.72, 0.56, 0.22), 1.0)
		layout.add_prop_collider(px + side * (phl - 0.2), pz, 0.22)

	# 3. SOUTHERN FARM TIMBER BRIDGE (drivable, x=-23.76, z=54.0)
	var fx: float = WorldLayout.BRIDGE_FARM_X
	var fz: float = WorldLayout.BRIDGE_FARM_Z
	var fy: float = WorldLayout.BRIDGE_FARM_Y
	var fhl: float = WorldLayout.BRIDGE_FARM_HALF_L
	var ffhl: float = WorldLayout.BRIDGE_FARM_FLAT_HALF_L
	var fhw: float = WorldLayout.BRIDGE_FARM_HALF_W

	_add_box(st_wood, Transform3D.IDENTITY, Vector3(fx, fy - 0.18, fz), Vector3(ffhl * 2.0, 0.36, fhw * 2.0 + 0.3), Color(0.60, 0.50, 0.38), 2.2)
	for side in [-1.0, 1.0]:
		var xf_in: float = fx + side * ffhl
		var xf_out: float = fx + side * fhl
		var yf_out: float = WorldLayout.sample_height(xf_out, fz)
		var rf_mid := Vector3((xf_in + xf_out) * 0.5, (fy + yf_out) * 0.5 - 0.16, fz)
		var rf_len: float = sqrt(pow(xf_out - xf_in, 2.0) + pow(fy - yf_out, 2.0))
		var rf_tilt: float = atan2(fy - yf_out, xf_in - xf_out)
		_add_box(st_wood, Transform3D(Basis(Vector3.BACK, rf_tilt), rf_mid), Vector3.ZERO, Vector3(rf_len + 0.3, 0.30, fhw * 2.0 + 0.2), Color(0.56, 0.46, 0.35), 2.2)
		for sz_f in [-1.0, 1.0]:
			_add_box(st_wood, Transform3D.IDENTITY, Vector3(fx + side * 4.8, -0.55, fz + sz_f * (fhw - 0.35)), Vector3(0.42, 2.6, 0.42), Color(0.42, 0.34, 0.26), 1.6)
		var gr_z: float = fz + side * fhw
		_add_box(st_wood, Transform3D.IDENTITY, Vector3(fx, fy + 0.48, gr_z), Vector3(ffhl * 2.0 + 0.8, 0.24, 0.22), Color(0.68, 0.56, 0.42), 2.0)
		_add_box(st_wood, Transform3D.IDENTITY, Vector3(fx, fy + 0.86, gr_z), Vector3(ffhl * 2.0 + 0.8, 0.14, 0.18), Color(0.72, 0.60, 0.46), 2.0)
		layout.add_wall_box(fx, gr_z + side * 0.10, ffhl + 1.4, 0.24)

	# 4. Farm road timber culvert deck over irrigation ditch (-68.0, 57.5)
	_add_box(st_wood, Transform3D.IDENTITY, Vector3(WorldLayout.FARM_ROAD_X, WorldLayout.FARM_TARGET_ELEV - 0.04, WorldLayout.DITCH_Z), Vector3(6.6, 0.22, 4.9), Color(0.60, 0.50, 0.38), 2.0)
	for side_c in [-1.0, 1.0]:
		_add_box(st_conc, Transform3D.IDENTITY, Vector3(WorldLayout.FARM_ROAD_X + side_c * 3.35, WorldLayout.FARM_TARGET_ELEV + 0.22, WorldLayout.DITCH_Z), Vector3(0.32, 0.52, 4.9), Color(0.74, 0.72, 0.68), 1.6)

static func _build_industrial_zone(
	layout: WorldLayout,
	st_conc: SurfaceTool,
	st_asph: SurfaceTool,
	st_metal: SurfaceTool,
	st_brick: SurfaceTool,
	st_wood: SurfaceTool,
	st_paint: SurfaceTool,
	st_glass: SurfaceTool,
	st_cable: SurfaceTool
) -> int:
	var y: float = WorldLayout.IND_TARGET_ELEV
	# Paved Depot Access Road connecting Main Road (z=14) -> Security Gate -> Loading Yard
	_add_box(st_asph, Transform3D.IDENTITY, Vector3(WorldLayout.IND_ROAD_X, y - 0.02, 1.0), Vector3(WorldLayout.IND_ROAD_HALF_W * 2.0 + 0.8, 0.08, 25.0), Color(0.88, 0.86, 0.82), 3.4)
	# Smooth transition slope joining road at z=14
	var y_main: float = WorldLayout.sample_height(WorldLayout.IND_ROAD_X, WorldLayout.road_center_z(WorldLayout.IND_ROAD_X))
	_add_box(st_asph, Transform3D.IDENTITY, Vector3(WorldLayout.IND_ROAD_X, lerpf(y, y_main, 0.5), 11.8), Vector3(7.4, 0.08, 6.2), Color(0.82, 0.80, 0.76), 3.4)
	# Large weathered concrete industrial yard apron
	_add_box(st_conc, Transform3D.IDENTITY, Vector3(-74.0, y - 0.04, -18.0), Vector3(58.0, 0.14, 46.0), Color(0.72, 0.72, 0.70), 3.6)

	# --- A. ENTERABLE MAIN FACTORY HALL (-82.0, -24.0), 20m x 12m ---
	var fxf := Transform3D(Basis.IDENTITY, Vector3(-82.0, y, -24.0))
	var fh: float = 6.2
	var ft: float = 0.36
	var c_wall := Color(0.56, 0.58, 0.58)
	var c_roof := Color(0.46, 0.38, 0.33)
	# Concrete floor slab inside factory
	_add_box(st_conc, fxf, Vector3(0.0, 0.08, 0.0), Vector3(19.8, 0.16, 11.8), Color(0.64, 0.63, 0.60), 2.8)
	# Back wall (-Z)
	_add_box(st_metal, fxf, Vector3(0.0, fh * 0.5, -6.0), Vector3(20.0, fh, ft), c_wall, 3.0)
	_add_wall_box(layout, fxf, 0.0, -6.0, 10.0, 0.25)
	# West wall (-X) with high broken window band
	_add_box(st_metal, fxf, Vector3(-10.0, fh * 0.5, 0.0), Vector3(ft, fh, 12.0), c_wall.darkened(0.05), 3.0)
	_add_wall_box(layout, fxf, -10.0, 0.0, 0.25, 6.0)
	# East wall (+X) with 2.2 m pedestrian side door
	_add_box(st_metal, fxf, Vector3(10.0, fh * 0.5, -3.55), Vector3(ft, fh, 4.9), c_wall, 3.0)
	_add_wall_box(layout, fxf, 10.0, -3.55, 0.25, 2.45)
	_add_box(st_metal, fxf, Vector3(10.0, fh * 0.5, 3.55), Vector3(ft, fh, 4.9), c_wall, 3.0)
	_add_wall_box(layout, fxf, 10.0, 3.55, 0.25, 2.45)
	_add_box(st_metal, fxf, Vector3(10.0, 4.6, 0.0), Vector3(ft, 3.2, 2.2), c_wall.darkened(0.06), 2.2)
	# South front wall (+Z) with WIDE 5.6 m open roll-up loading bay + broken side glass
	_add_box(st_metal, fxf, Vector3(-6.4, fh * 0.5, 6.0), Vector3(7.2, fh, ft), c_wall, 3.0)
	_add_wall_box(layout, fxf, -6.4, 6.0, 3.6, 0.25)
	_add_box(st_metal, fxf, Vector3(6.4, fh * 0.5, 6.0), Vector3(7.2, fh, ft), c_wall, 3.0)
	_add_wall_box(layout, fxf, 6.4, 6.0, 3.6, 0.25)
	_add_box(st_metal, fxf, Vector3(0.0, 5.2, 6.0), Vector3(5.6, 2.0, ft), c_wall.darkened(0.08), 2.4)
	_add_box(st_glass, fxf, Vector3(-6.4, 3.8, 6.18), Vector3(4.2, 1.2, 0.06), Color.WHITE, 1.0)
	_add_box(st_glass, fxf, Vector3(6.4, 3.8, 6.18), Vector3(4.2, 1.2, 0.06), Color.WHITE, 1.0)
	# Slightly damaged sloped corrugated roof (left/right sections w/ small skylight gap)
	_add_box(st_metal, fxf, Vector3(-4.2, fh + 0.35, 0.0), Vector3(12.2, 0.24, 12.8), c_roof, 3.2)
	_add_box(st_metal, fxf, Vector3(6.2, fh + 0.35, 0.0), Vector3(8.2, 0.24, 12.8), c_roof.darkened(0.08), 3.2)
	# Interior steel trusses, machinery blocks, office partition, pallet racks & crates
	for tx in [-5.0, 0.0, 5.0]:
		_add_box(st_metal, fxf, Vector3(tx, fh - 0.5, 0.0), Vector3(0.28, 0.45, 11.4), Color(0.32, 0.26, 0.22), 2.0)
	_add_box(st_brick, fxf, Vector3(-6.6, 1.6, -2.5), Vector3(5.8, 3.2, 0.26), Color(0.76, 0.72, 0.68), 2.2)
	_add_wall_box(layout, fxf, -6.6, -2.5, 2.9, 0.20)
	_add_box(st_metal, fxf, Vector3(-7.0, 1.1, -4.4), Vector3(2.8, 2.0, 1.8), Color(0.36, 0.42, 0.42), 1.8)
	_add_wall_box(layout, fxf, -7.0, -4.4, 1.4, 0.9)
	_add_box(st_wood, fxf, Vector3(7.0, 0.95, -4.2), Vector3(4.2, 1.9, 1.1), Color(0.64, 0.54, 0.42), 1.6)
	_add_wall_box(layout, fxf, 7.0, -4.2, 2.1, 0.6)
	_add_box(st_wood, fxf, Vector3(6.4, 0.55, 2.8), Vector3(1.4, 1.0, 1.4), Color(0.68, 0.56, 0.40), 1.2)
	layout.add_prop_collider(-82.0 + 6.4, -24.0 + 2.8, 0.9)
	layout.register_building_meta("factory_hall", "Factory", -82.0, -24.0, 20.0, 12.0, "industrial", true)

	# --- B. EXTERIOR SIDE WAREHOUSE (-56.0, -28.0), 14m x 9m ---
	var wxf := Transform3D(Basis.IDENTITY, Vector3(-56.0, y, -28.0))
	_add_box(st_conc, wxf, Vector3(0.0, 0.25, 0.5), Vector3(14.4, 0.50, 10.6), Color(0.70, 0.69, 0.66), 2.6)
	_add_box(st_metal, wxf, Vector3(0.0, 2.8, 0.0), Vector3(13.8, 5.2, 8.8), Color(0.52, 0.54, 0.50), 3.0)
	_add_box(st_metal, wxf, Vector3(-3.2, 2.1, 4.46), Vector3(3.6, 3.6, 0.14), Color(0.38, 0.36, 0.34), 2.0) # Closed bay shutter
	_add_box(st_metal, wxf, Vector3(3.0, 2.1, 4.46), Vector3(3.6, 3.6, 0.14), Color(0.42, 0.32, 0.28), 2.0)
	_add_box(st_metal, wxf, Vector3(0.0, 5.65, 0.0), Vector3(14.8, 0.36, 9.8), Color(0.44, 0.36, 0.30), 3.2)
	_add_wall_box(layout, wxf, 0.0, 0.0, 7.0, 4.5)
	layout.register_building_meta("warehouse_north", "Warehouse", -56.0, -28.0, 14.0, 9.0, "industrial", false)

	# --- C. SECURITY GATEHOUSE (-60.5, 2.0), 4.2m x 3.8m ---
	var gxf := Transform3D(Basis.IDENTITY, Vector3(-60.5, y, 2.0))
	_add_box(st_brick, gxf, Vector3(0.0, 1.45, 0.0), Vector3(4.2, 2.9, 3.8), Color(0.72, 0.66, 0.62), 2.0)
	_add_box(st_conc, gxf, Vector3(0.0, 3.0, 0.0), Vector3(4.9, 0.28, 4.5), Color(0.76, 0.74, 0.72), 2.0)
	_add_box(st_glass, gxf, Vector3(-2.12, 1.65, 0.0), Vector3(0.06, 1.1, 2.2), Color.WHITE, 1.0)
	_add_box(st_glass, gxf, Vector3(0.0, 1.65, 1.92), Vector3(2.4, 1.1, 0.06), Color.WHITE, 1.0)
	_add_wall_box(layout, gxf, 0.0, 0.0, 2.1, 1.9)
	layout.register_building_meta("ind_gatehouse", "Gatehouse", -60.5, 2.0, 4.2, 3.8, "industrial", false)

	# --- D. 3 VERTICAL STORAGE SILOS / TANKS + OVERHEAD PIPES ---
	for i in range(3):
		var tz: float = -18.0 + float(i) * 6.5
		var th: float = 8.4 if i == 1 else 7.2
		_add_cyl(st_metal, Vector3(-97.5, y, tz), 2.15, 2.15, th, 12, Color(0.58, 0.56, 0.52) if i != 2 else Color(0.52, 0.36, 0.28))
		_add_cone_roof(st_metal, Vector3(-97.5, y + th, tz), 2.28, 1.25, 12, Color(0.42, 0.36, 0.32))
		layout.add_prop_collider(-97.5, tz, 2.35)
	# Overhead connecting pipe bridge from tanks to Factory_Hall
	_add_box(st_metal, Transform3D.IDENTITY, Vector3(-97.5, y + 6.0, -11.5), Vector3(0.55, 0.55, 14.5), Color(0.46, 0.48, 0.48), 2.0)
	_add_box(st_metal, Transform3D.IDENTITY, Vector3(-93.0, y + 5.2, -20.5), Vector3(9.5, 0.46, 0.46), Color(0.48, 0.40, 0.34), 2.0)

	# --- E. 6 RUSTED SHIPPING CONTAINERS ---
	var containers := [
		[Vector3(-52.0, y, -10.0), 0.0, Color(0.24, 0.40, 0.42), true],
		[Vector3(-52.0, y + 2.55, -10.0), 0.05, Color(0.48, 0.24, 0.20), false], # Stacked upper
		[Vector3(-55.2, y, -10.0), 0.0, Color(0.58, 0.46, 0.24), true],
		[Vector3(-52.0, y, -16.5), PI * 0.5, Color(0.48, 0.24, 0.20), true],
		[Vector3(-86.0, y, -5.5), 0.0, Color(0.26, 0.32, 0.44), true],
		[Vector3(-79.5, y, -5.5), 0.0, Color(0.56, 0.44, 0.26), true]
	]
	for ct in containers:
		var cxf := Transform3D(Basis(Vector3.UP, float(ct[1])), ct[0])
		_add_box(st_paint, cxf, Vector3(0.0, 1.28, 0.0), Vector3(2.45, 2.55, 6.0), ct[2], 2.0)
		if bool(ct[3]):
			_add_wall_box(layout, cxf, 0.0, 0.0, 1.25, 3.0)

	# --- F. 2 STATIC ABANDONED FREIGHT TRUCKS / TRAILERS ---
	_add_freight_truck(layout, st_paint, st_glass, Vector3(-82.5, y, -14.2), PI * 0.5, Color(0.68, 0.68, 0.66), Color(0.32, 0.38, 0.42))
	_add_freight_truck(layout, st_paint, st_glass, Vector3(-56.0, y, -20.5), PI * 0.5, Color(0.52, 0.32, 0.24), Color(0.58, 0.56, 0.50))

	# --- G. PERIMETER FENCING (open south drive gate x=-72..-64, open east ped gate z=-20..-16) ---
	var fence_spans := [
		[Vector3(-103.0, y, 5.0), Vector3(-72.5, y, 5.0)],
		[Vector3(-63.5, y, 5.0), Vector3(-45.0, y, 5.0)],
		[Vector3(-103.0, y, -41.0), Vector3(-45.0, y, -41.0)],
		[Vector3(-103.0, y, -41.0), Vector3(-103.0, y, 5.0)],
		[Vector3(-45.0, y, -41.0), Vector3(-45.0, y, -20.5)],
		[Vector3(-45.0, y, -15.5), Vector3(-45.0, y, 5.0)]
	]
	for sp in fence_spans:
		var a: Vector3 = sp[0]; var b: Vector3 = sp[1]
		var ab: Vector3 = b - a
		var length: float = ab.length()
		var yaw: float = atan2(ab.x, ab.z)
		var f_posts: int = maxi(2, int(round(length / 4.5)) + 1)
		for p in range(f_posts):
			var pt: Vector3 = a.lerp(b, float(p) / float(f_posts - 1))
			_add_box(st_metal, Transform3D.IDENTITY, pt + Vector3(0.0, 1.2, 0.0), Vector3(0.14, 2.4, 0.14), Color(0.42, 0.44, 0.44), 1.4)
			layout.add_prop_collider(pt.x, pt.z, 0.18)
		var mid: Vector3 = (a + b) * 0.5
		var rxf := Transform3D(Basis(Vector3.UP, yaw), mid)
		_add_box(st_cable, rxf, Vector3(0.0, 2.25, 0.0), Vector3(0.06, 0.06, length), Color.BLACK, 1.0)
		_add_box(st_cable, rxf, Vector3(0.0, 1.15, 0.0), Vector3(0.06, 0.06, length), Color.BLACK, 1.0)
		# Collide fence line cleanly against vehicles & player
		var half_len: float = length * 0.5
		if absf(ab.x) > absf(ab.z):
			layout.add_wall_box(mid.x, mid.z, half_len, 0.16)
		else:
			layout.add_wall_box(mid.x, mid.z, 0.16, half_len)

	# Yard light poles & bollards flanking drive gate
	for bx in [-72.5, -63.5]:
		_add_box(st_metal, Transform3D.IDENTITY, Vector3(bx, y + 0.55, 6.2), Vector3(0.28, 1.1, 0.28), Color(0.76, 0.58, 0.18), 1.0)
		layout.add_prop_collider(bx, 6.2, 0.22)
	for lp in [Vector3(-73.0, y, -16.0), Vector3(-61.0, y, -4.0), Vector3(-48.0, y, -34.0)]:
		_add_box(st_metal, Transform3D.IDENTITY, lp + Vector3(0.0, 4.2, 0.0), Vector3(0.20, 8.4, 0.20), Color(0.38, 0.40, 0.40), 2.0)
		_add_box(st_metal, Transform3D.IDENTITY, lp + Vector3(0.9, 8.3, 0.0), Vector3(1.8, 0.16, 0.34), Color(0.56, 0.56, 0.54), 1.0)
		layout.add_prop_collider(lp.x, lp.z, 0.22)

	# --- H. E4+ OVERHAUL EXPANSION: Loading Canopy, Gantry Crane, Tank Cluster, Annex Shed & Extra Containers ---
	# Loading dock raised canopy on south face of north warehouse
	_add_box(st_metal, Transform3D.IDENTITY, Vector3(-56.0, y + 4.3, -21.8), Vector3(13.6, 0.18, 3.2), Color(0.46, 0.38, 0.32), 2.4)
	for lx in [-61.8, -50.2]:
		_add_box(st_metal, Transform3D.IDENTITY, Vector3(lx, y + 2.15, -20.4), Vector3(0.22, 4.3, 0.22), Color(0.38, 0.40, 0.40), 1.4)
		layout.add_prop_collider(lx, -20.4, 0.22)

	# Overhead Steel Yard Gantry Crane spanning container yard (-53.5, -13.0)
	var gc_col := Color(0.68, 0.46, 0.16)
	for gx in [-59.0, -48.0]:
		for gz in [-16.2, -9.8]:
			_add_box(st_metal, Transform3D.IDENTITY, Vector3(gx, y + 4.4, gz), Vector3(0.48, 8.8, 0.48), gc_col, 2.0)
			layout.add_prop_collider(gx, gz, 0.36)
	_add_box(st_metal, Transform3D.IDENTITY, Vector3(-53.5, y + 8.6, -16.2), Vector3(11.6, 0.72, 0.60), gc_col, 2.4)
	_add_box(st_metal, Transform3D.IDENTITY, Vector3(-53.5, y + 8.6, -9.8), Vector3(11.6, 0.72, 0.60), gc_col, 2.4)
	_add_box(st_metal, Transform3D.IDENTITY, Vector3(-52.2, y + 9.2, -13.0), Vector3(1.6, 0.55, 7.2), Color(0.34, 0.36, 0.38), 2.0)

	# Maintenance Annex Shed (-69.5, -36.0)
	var axf := Transform3D(Basis.IDENTITY, Vector3(-69.5, y, -36.0))
	_add_box(st_conc, axf, Vector3(0.0, -0.05, 0.0), Vector3(9.8, 0.36, 6.2), Color(0.70, 0.68, 0.64), 2.2)
	_add_box(st_metal, axf, Vector3(0.0, 1.95, 0.0), Vector3(9.4, 3.8, 5.8), Color(0.48, 0.50, 0.48), 2.6)
	_add_box(st_metal, axf, Vector3(0.0, 3.98, 0.0), Vector3(9.9, 0.24, 6.3), Color(0.42, 0.34, 0.28), 2.4)
	_add_box(st_metal, axf, Vector3(0.0, 1.35, 2.94), Vector3(2.8, 2.5, 0.12), Color(0.36, 0.32, 0.30), 1.6)
	_add_wall_box(layout, axf, 0.0, 0.0, 4.8, 3.0)
	layout.register_building_meta("ind_annex", "Annex", -69.5, -36.0, 9.4, 5.8, "industrial", false)

	# Northern Tank Farm Cluster (4 vertical tanks + connecting rack)
	for ti in range(4):
		var tx: float = -96.5 + float(ti) * 4.4
		_add_cyl(st_metal, Vector3(tx, y, -35.8), 1.6, 1.6, 5.6 + float(ti % 2) * 1.4, 10, Color(0.60, 0.60, 0.58) if ti % 2 == 0 else Color(0.50, 0.44, 0.36))
		_add_cone_roof(st_metal, Vector3(tx, y + 5.6 + float(ti % 2) * 1.4, -35.8), 1.72, 0.9, 10, Color(0.42, 0.38, 0.36))
		layout.add_prop_collider(tx, -35.8, 1.8)
	_add_box(st_metal, Transform3D.IDENTITY, Vector3(-89.9, y + 4.2, -35.8), Vector3(13.8, 0.38, 0.42), Color(0.44, 0.46, 0.46), 2.0)

	# Extra shipping containers & Jersey barriers framing loading yard
	var extra_c := [
		[Vector3(-96.0, y, -3.5), 0.0, Color(0.38, 0.28, 0.22), true],
		[Vector3(-89.5, y + 2.55, -5.5), -0.06, Color(0.24, 0.38, 0.34), false],
		[Vector3(-48.5, y, -1.5), 0.08, Color(0.52, 0.42, 0.22), true]
	]
	for ect in extra_c:
		var ecxf := Transform3D(Basis(Vector3.UP, float(ect[1])), ect[0])
		_add_box(st_paint, ecxf, Vector3(0.0, 1.28, 0.0), Vector3(2.45, 2.55, 6.0), ect[2], 2.0)
		if bool(ect[3]):
			_add_wall_box(layout, ecxf, 0.0, 0.0, 1.25, 3.0)
	for jx in [-76.0, -73.6, -61.8, -59.4]:
		_add_box(st_conc, Transform3D.IDENTITY, Vector3(jx, y + 0.46, 7.6), Vector3(2.1, 0.92, 0.56), Color(0.72, 0.70, 0.66), 1.4)
		layout.add_wall_box(jx, 7.6, 1.05, 0.30)

	return 4

static func _add_freight_truck(layout: WorldLayout, st_paint: SurfaceTool, st_glass: SurfaceTool, pos: Vector3, rot_y: float, trailer_col: Color, cab_col: Color) -> void:
	var xf := Transform3D(Basis(Vector3.UP, rot_y), pos)
	# Cargo box trailer + tractor cab
	_add_box(st_paint, xf, Vector3(0.0, 2.25, -1.5), Vector3(2.45, 2.75, 6.8), trailer_col, 2.4)
	_add_box(st_paint, xf, Vector3(0.0, 1.65, 3.1), Vector3(2.25, 2.0, 2.2), cab_col, 2.0)
	_add_box(st_glass, xf, Vector3(0.0, 1.95, 4.22), Vector3(1.92, 0.72, 0.06), Color.WHITE, 1.0)
	var tire_c := Color(0.10, 0.10, 0.11)
	for sx in [-1.15, 1.15]:
		for wz in [-4.0, -2.8, 2.2, 3.6]:
			_add_box(st_paint, xf, Vector3(sx, 0.45, wz), Vector3(0.34, 0.90, 0.90), tire_c, 1.0)
	_add_wall_box(layout, xf, 0.0, -0.3, 1.30, 4.6)

static func _build_farmland(
	layout: WorldLayout,
	st_conc: SurfaceTool,
	st_side: SurfaceTool,
	st_wood: SurfaceTool,
	st_metal: SurfaceTool,
	st_paint: SurfaceTool,
	st_field: SurfaceTool,
	st_glass: SurfaceTool
) -> int:
	var y: float = WorldLayout.FARM_TARGET_ELEV

	# --- 4 DISTINCT AGRICULTURAL FIELDS (no identical repeating patterns!) ---
	# Field A (-99..-85, 29..42): Dark plowed soil furrows running E-W
	for r in range(7):
		var fz: float = 30.0 + float(r) * 1.8
		var gy: float = WorldLayout.sample_height(-92.0, fz)
		_add_box(st_field, Transform3D.IDENTITY, Vector3(-92.0, gy + 0.06, fz), Vector3(13.0, 0.20, 0.95), Color(0.46, 0.36, 0.26), 2.4)
		_add_box(st_paint, Transform3D.IDENTITY, Vector3(-92.0, gy + 0.22, fz), Vector3(12.2, 0.18, 0.24), Color(0.28, 0.36, 0.20), 1.8)
	# Field B (-61..-45, 43..52): Golden overgrown wheat rows running N-S
	for c in range(8):
		var fx: float = -60.5 + float(c) * 2.1
		var gy: float = WorldLayout.sample_height(fx, 47.5)
		_add_box(st_paint, Transform3D.IDENTITY, Vector3(fx, gy + 0.32, 47.5), Vector3(0.95, 0.72, 9.2), Color(0.58, 0.50, 0.26).lerp(Color(0.44, 0.42, 0.22), float(c % 3) * 0.25), 2.4)
	# Field C (-98..-74, 62..85): Raised vegetable mound beds + stakes
	for r in range(8):
		var fz_c: float = 63.5 + float(r) * 2.9
		var gy_c: float = WorldLayout.sample_height(-86.0, fz_c)
		_add_box(st_field, Transform3D.IDENTITY, Vector3(-86.0, gy_c + 0.10, fz_c), Vector3(22.0, 0.28, 1.35), Color(0.44, 0.34, 0.24), 2.4)
		if r % 2 == 0:
			_add_box(st_wood, Transform3D.IDENTITY, Vector3(-95.0, gy_c + 0.55, fz_c), Vector3(0.10, 0.90, 0.10), Color(0.62, 0.52, 0.40), 1.0)
			_add_box(st_wood, Transform3D.IDENTITY, Vector3(-77.0, gy_c + 0.55, fz_c), Vector3(0.10, 0.90, 0.10), Color(0.62, 0.52, 0.40), 1.0)
	# Field D (-61..-44, 62..84): Harvested hay stubble + 8 weathered hay bales
	var bale_pts := [
		Vector2(-56.0, 64.5), Vector2(-49.0, 66.0), Vector2(-58.5, 72.0), Vector2(-51.5, 74.0),
		Vector2(-46.5, 75.5), Vector2(-57.0, 76.2), Vector2(-48.5, 70.5), Vector2(-59.5, 79.5)
	]
	for bp in bale_pts:
		var by: float = WorldLayout.sample_height(bp.x, bp.y)
		_add_cyl(st_paint, Vector3(bp.x, by, bp.y), 0.72, 0.72, 1.25, 10, Color(0.66, 0.56, 0.32))
		layout.add_prop_collider(bp.x, bp.y, 0.78)

	# --- A. ENTERABLE RED TIMBER BARN (-80.0, 48.0), 14m x 10m (facing east toward farm road!) ---
	var bxf := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-80.0, y, 48.0))
	var b_red := Color(0.56, 0.24, 0.20)
	_add_box(st_conc, bxf, Vector3(0.0, -0.05, 0.0), Vector3(10.6, 0.36, 14.6), Color(0.70, 0.68, 0.64), 2.4)
	# Back wall (-Z local = west)
	_add_box(st_wood, bxf, Vector3(0.0, 2.5, -7.0), Vector3(10.0, 5.0, 0.32), b_red, 2.4)
	_add_wall_box(layout, bxf, 0.0, -7.0, 5.0, 0.22)
	# Left & right side walls
	_add_box(st_wood, bxf, Vector3(-5.0, 2.5, 0.0), Vector3(0.32, 5.0, 14.0), b_red.darkened(0.05), 2.4)
	_add_wall_box(layout, bxf, -5.0, 0.0, 0.22, 7.0)
	_add_box(st_wood, bxf, Vector3(5.0, 2.5, 0.0), Vector3(0.32, 5.0, 14.0), b_red, 2.4)
	_add_wall_box(layout, bxf, 5.0, 0.0, 0.22, 7.0)
	# Front wall (+Z local = east) with WIDE 4.0 m open barn door
	_add_box(st_wood, bxf, Vector3(-3.5, 2.5, 7.0), Vector3(3.0, 5.0, 0.32), b_red, 2.2)
	_add_wall_box(layout, bxf, -3.5, 7.0, 1.5, 0.22)
	_add_box(st_wood, bxf, Vector3(3.5, 2.5, 7.0), Vector3(3.0, 5.0, 0.32), b_red, 2.2)
	_add_wall_box(layout, bxf, 3.5, 7.0, 1.5, 0.22)
	_add_box(st_wood, bxf, Vector3(0.0, 4.3, 7.0), Vector3(4.0, 1.4, 0.32), b_red.darkened(0.06), 2.0)
	# Barn gable roof + interior stall divider & hay stack
	TownBuilder._add_gable_roof(st_metal, bxf, 10.6, 14.6, 5.0, 2.5, 0.5, Color(0.46, 0.38, 0.34))
	_add_box(st_wood, bxf, Vector3(-2.6, 0.9, -2.5), Vector3(4.2, 1.8, 0.22), Color(0.62, 0.52, 0.40), 1.8)
	_add_wall_box(layout, bxf, -2.6, -2.5, 2.1, 0.16)
	_add_box(st_paint, bxf, Vector3(2.8, 0.72, -4.4), Vector3(2.4, 1.4, 2.2), Color(0.68, 0.58, 0.32), 1.6)
	layout.add_prop_collider(-80.0 - 4.4, 48.0 - 2.8, 1.1)
	layout.register_building_meta("barn_main", "Barn", -80.0, 48.0, 14.0, 10.0, "farm", true)

	# --- B. GRAIN SILO (-91.5, 48.0) ---
	_add_cyl(st_metal, Vector3(-91.5, y, 48.0), 2.6, 2.6, 9.6, 12, Color(0.64, 0.64, 0.60))
	_add_cone_roof(st_metal, Vector3(-91.5, y + 9.6, 48.0), 2.8, 1.9, 12, Color(0.48, 0.44, 0.40))
	layout.add_prop_collider(-91.5, 48.0, 2.8)

	# --- C. FARM STORAGE SHED (-80.0, 35.0) ---
	var sxf := Transform3D(Basis.IDENTITY, Vector3(-80.0, y, 35.0))
	_add_box(st_conc, sxf, Vector3(0.0, -0.06, 0.0), Vector3(6.2, 0.32, 4.8), Color(0.72, 0.70, 0.66), 2.0)
	_add_box(st_wood, sxf, Vector3(0.0, 1.35, 0.0), Vector3(5.8, 2.7, 4.4), Color(0.60, 0.52, 0.42), 2.0)
	TownBuilder._add_gable_roof(st_metal, sxf, 6.0, 4.6, 2.7, 1.0, 0.4, Color(0.48, 0.40, 0.34))
	_add_wall_box(layout, sxf, 0.0, 0.0, 3.0, 2.3)
	layout.register_building_meta("farm_shed", "Farm Shed", -80.0, 35.0, 6.0, 4.6, "farm", false)

	# --- D. ABANDONED FARMHOUSE (-56.0, 36.0), facing west toward road ---
	var hxf := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-56.0, y, 36.0))
	_add_box(st_conc, hxf, Vector3(0.0, -0.08, 0.5), Vector3(10.0, 0.38, 9.2), Color(0.74, 0.72, 0.68), 2.2)
	_add_box(st_side, hxf, Vector3(0.0, 1.9, 0.0), Vector3(9.4, 3.6, 7.4), Color(0.84, 0.80, 0.72), 2.4)
	TownBuilder._add_gable_roof(st_metal, hxf, 9.6, 7.6, 3.7, 2.1, 0.5, Color(0.46, 0.38, 0.34))
	_add_box(st_wood, hxf, Vector3(0.0, 1.1, 3.78), Vector3(1.2, 2.2, 0.14), Color(0.48, 0.38, 0.28), 1.4)
	_add_box(st_glass, hxf, Vector3(-2.6, 1.8, 3.75), Vector3(1.4, 1.2, 0.06), Color.WHITE, 1.0)
	_add_box(st_glass, hxf, Vector3(2.6, 1.8, 3.75), Vector3(1.4, 1.2, 0.06), Color.WHITE, 1.0)
	_add_wall_box(layout, hxf, 0.0, 0.0, 4.8, 3.8)
	layout.register_building_meta("farmhouse", "Farmhouse", -56.0, 36.0, 7.6, 9.6, "farm", false)

	# --- E. 2 STATIC OLD TRACTORS ---
	_add_tractor(layout, st_paint, st_metal, Vector3(-73.5, WorldLayout.sample_height(-73.5, 40.5), 40.5), 0.35, Color(0.24, 0.38, 0.24))
	_add_tractor(layout, st_paint, st_metal, Vector3(-58.0, WorldLayout.sample_height(-58.0, 68.0), 68.0), -0.65, Color(0.48, 0.20, 0.18))

	# --- F. SPLIT-RAIL FARM FENCES (wide open drive gates along x=-68 and z=54) ---
	var farm_spans := [
		[Vector3(-100.0, y, 27.5), Vector3(-73.0, y, 27.5)],
		[Vector3(-63.0, y, 27.5), Vector3(-44.0, y, 27.5)],
		[Vector3(-100.0, y, 27.5), Vector3(-100.0, y, 54.0)],
		[Vector3(-100.0, y, 61.0), Vector3(-100.0, y, 87.0)],
		[Vector3(-100.0, y, 87.0), Vector3(-44.0, y, 87.0)],
		[Vector3(-44.0, y, 27.5), Vector3(-44.0, y, 50.0)],
		[Vector3(-44.0, y, 58.0), Vector3(-44.0, y, 87.0)]
	]
	for sp in farm_spans:
		var a: Vector3 = sp[0]; var b: Vector3 = sp[1]
		var ab: Vector3 = b - a
		var length: float = ab.length()
		var yaw: float = atan2(ab.x, ab.z)
		var posts: int = maxi(2, int(round(length / 4.2)) + 1)
		for p in range(posts):
			var pt: Vector3 = a.lerp(b, float(p) / float(posts - 1))
			var gy: float = WorldLayout.sample_height(pt.x, pt.z)
			_add_box(st_wood, Transform3D.IDENTITY, Vector3(pt.x, gy + 0.56, pt.z), Vector3(0.14, 1.18, 0.14), Color(0.62, 0.52, 0.40), 1.2)
			layout.add_prop_collider(pt.x, pt.z, 0.16)
		var mid: Vector3 = (a + b) * 0.5
		mid.y = WorldLayout.sample_height(mid.x, mid.z)
		var rxf := Transform3D(Basis(Vector3.UP, yaw), mid)
		_add_box(st_wood, rxf, Vector3(0.0, 0.42, 0.0), Vector3(0.08, 0.11, length), Color(0.66, 0.56, 0.44), 2.2)
		_add_box(st_wood, rxf, Vector3(0.0, 0.88, 0.0), Vector3(0.08, 0.11, length), Color(0.64, 0.54, 0.42), 2.2)
		var half_len: float = length * 0.5
		if absf(ab.x) > absf(ab.z):
			layout.add_wall_box(mid.x, mid.z, half_len, 0.16)
		else:
			layout.add_wall_box(mid.x, mid.z, 0.16, half_len)

	# --- G. E4+ OVERHAUL EXPANSION: Second Silo, Windmill, Open Hay Barn, Coop & Abandoned Farm Truck ---
	# Second grain silo + connecting chute beside main barn silo
	_add_cyl(st_metal, Vector3(-91.5, y, 42.2), 2.2, 2.2, 8.2, 12, Color(0.60, 0.58, 0.54))
	_add_cone_roof(st_metal, Vector3(-91.5, y + 8.2, 42.2), 2.38, 1.6, 12, Color(0.46, 0.42, 0.38))
	_add_box(st_metal, Transform3D.IDENTITY, Vector3(-91.5, y + 7.2, 45.1), Vector3(0.45, 0.45, 3.8), Color(0.42, 0.42, 0.40), 1.4)
	layout.add_prop_collider(-91.5, 42.2, 2.35)

	# Tall lattice steel farm windmill (13.5 m landmark visible across fields & bridge!)
	var wm_p := Vector3(-93.2, WorldLayout.sample_height(-93.2, 53.5), 53.5)
	var wm_c := Color(0.46, 0.48, 0.48)
	for lx in [-1.05, 1.05]:
		for lz in [-1.05, 1.05]:
			_add_box(st_metal, Transform3D.IDENTITY, wm_p + Vector3(lx * 0.65, 6.2, lz * 0.65), Vector3(0.16, 12.6, 0.16), wm_c, 1.6)
	for by in [3.2, 6.4, 9.6, 12.0]:
		_add_box(st_metal, Transform3D.IDENTITY, wm_p + Vector3(0.0, by, 0.0), Vector3(1.5, 0.12, 1.5), wm_c, 1.4)
	# Turbine wheel (octagonal multi-blade cross-plate) + tail vane
	_add_box(st_metal, Transform3D.IDENTITY, wm_p + Vector3(0.0, 12.9, 0.55), Vector3(0.32, 3.4, 0.08), Color(0.66, 0.66, 0.64), 1.0)
	_add_box(st_metal, Transform3D.IDENTITY, wm_p + Vector3(0.0, 12.9, 0.55), Vector3(3.4, 0.32, 0.08), Color(0.66, 0.66, 0.64), 1.0)
	_add_box(st_metal, Transform3D(Basis(Vector3.BACK, 0.785), wm_p + Vector3(0.0, 12.9, 0.55)), Vector3.ZERO, Vector3(3.2, 0.28, 0.08), Color(0.62, 0.62, 0.60), 1.0)
	_add_box(st_metal, Transform3D(Basis(Vector3.BACK, -0.785), wm_p + Vector3(0.0, 12.9, 0.55)), Vector3.ZERO, Vector3(3.2, 0.28, 0.08), Color(0.62, 0.62, 0.60), 1.0)
	_add_box(st_metal, Transform3D.IDENTITY, wm_p + Vector3(0.0, 12.9, -1.6), Vector3(0.08, 0.85, 2.2), Color(0.56, 0.34, 0.24), 1.0)
	layout.add_prop_collider(wm_p.x, wm_p.z, 1.25)

	# Open-sided Timber Hay Barn (-52.5, 81.5) sheltering golden stacked bales
	var hb_p := Vector3(-52.5, WorldLayout.sample_height(-52.5, 81.5), 81.5)
	var hb_xf := Transform3D(Basis.IDENTITY, hb_p)
	_add_box(st_conc, hb_xf, Vector3(0.0, -0.06, 0.0), Vector3(10.6, 0.28, 6.8), Color(0.68, 0.66, 0.62), 2.2)
	for hx in [-4.8, 0.0, 4.8]:
		for hz in [-2.9, 2.9]:
			_add_box(st_wood, hb_xf, Vector3(hx, 2.1, hz), Vector3(0.24, 4.2, 0.24), Color(0.52, 0.42, 0.32), 1.4)
			var wph := hb_xf * Vector3(hx, 0.0, hz)
			layout.add_prop_collider(wph.x, wph.z, 0.24)
	TownBuilder._add_gable_roof(st_metal, hb_xf, 10.8, 7.2, 4.1, 1.5, 0.45, Color(0.48, 0.40, 0.34))
	_add_box(st_paint, hb_xf, Vector3(-2.4, 0.9, 0.0), Vector3(3.8, 1.75, 4.2), Color(0.66, 0.56, 0.30), 1.8)
	_add_box(st_paint, hb_xf, Vector3( 2.2, 0.65, -0.4), Vector3(3.2, 1.25, 3.6), Color(0.62, 0.52, 0.28), 1.8)
	layout.register_building_meta("hay_barn", "Hay Barn", hb_p.x, hb_p.z, 10.4, 6.8, "farm", false)

	# Small Chicken Coop / Tool Shed (-48.5, 34.0) beside farmhouse
	var cp_p := Vector3(-48.5, WorldLayout.sample_height(-48.5, 34.0), 34.0)
	var cp_xf := Transform3D(Basis.IDENTITY, cp_p)
	_add_box(st_wood, cp_xf, Vector3(0.0, 1.05, 0.0), Vector3(4.6, 2.1, 3.0), Color(0.68, 0.58, 0.46), 1.8)
	TownBuilder._add_gable_roof(st_metal, cp_xf, 4.9, 3.3, 2.1, 0.72, 0.35, Color(0.50, 0.38, 0.32))
	_add_wall_box(layout, cp_xf, 0.0, 0.0, 2.4, 1.6)
	layout.register_building_meta("farm_coop", "Coop", cp_p.x, cp_p.z, 4.6, 3.0, "farm", false)

	# Abandoned flatbed pickup truck parked beside Field C (-74.8, 63.0)
	_add_roadside_wreck(layout, st_paint, st_glass, Vector3(-74.8, WorldLayout.sample_height(-74.8, 63.0), 63.0), 0.14, Color(0.32, 0.40, 0.36), true)

	return 5

static func _build_e4_roadside_details(
	layout: WorldLayout,
	st_conc: SurfaceTool,
	st_asph: SurfaceTool,
	st_metal: SurfaceTool,
	st_wood: SurfaceTool,
	st_paint: SurfaceTool,
	st_glass: SurfaceTool,
	st_cable: SurfaceTool
) -> void:
	# 1. Abandoned roadside vehicles (pulled cleanly off driving lanes!)
	var w1_z: float = WorldLayout.road_center_z(-42.0) + 5.8
	_add_roadside_wreck(layout, st_paint, st_glass, Vector3(-42.0, WorldLayout.sample_height(-42.0, w1_z), w1_z), PI * 0.5 + 0.14, Color(0.42, 0.40, 0.34), false)
	var w2_x: float = WorldLayout.FARM_ROAD_X + 5.4
	_add_roadside_wreck(layout, st_paint, st_glass, Vector3(w2_x, WorldLayout.sample_height(w2_x, 75.0), 75.0), -0.18, Color(0.36, 0.28, 0.24), true)

	# 2. Damaged road surface patches & cracked slabs (west bridge approach + depot access spur)
	var patches := [
		Vector3(-42.0, 0.0, WorldLayout.road_center_z(-42.0) - 1.1),
		Vector3(-53.5, 0.0, WorldLayout.road_center_z(-53.5) + 0.9),
		Vector3(-68.0 - 1.2, 0.0, 6.2),
		Vector3(-68.0 + 1.1, 0.0, -3.5)
	]
	for pp in patches:
		var gy: float = WorldLayout.sample_height(pp.x, pp.z)
		_add_box(st_asph, Transform3D(Basis(Vector3.UP, 0.18), Vector3(pp.x, gy + 0.025, pp.z)), Vector3.ZERO, Vector3(2.8, 0.05, 1.9), Color(0.36, 0.34, 0.32), 1.6)
		_add_box(st_conc, Transform3D(Basis(Vector3.UP, -0.12), Vector3(pp.x + 0.8, gy + 0.032, pp.z + 0.3)), Vector3.ZERO, Vector3(1.1, 0.04, 0.85), Color(0.60, 0.58, 0.54), 1.2)

	# 3. Drainage culvert concrete headwall & corrugated pipe at ditch crossing + depot spur ditch grate
	var d_y: float = WorldLayout.WATER_LEVEL + 0.10
	_add_box(st_conc, Transform3D.IDENTITY, Vector3(WorldLayout.FARM_ROAD_X - 3.6, d_y + 0.15, WorldLayout.DITCH_Z), Vector3(0.45, 0.95, 2.2), Color(0.66, 0.65, 0.62), 1.6)
	_add_box(st_conc, Transform3D.IDENTITY, Vector3(WorldLayout.FARM_ROAD_X + 3.6, d_y + 0.15, WorldLayout.DITCH_Z), Vector3(0.45, 0.95, 2.2), Color(0.66, 0.65, 0.62), 1.6)
	_add_box(st_metal, Transform3D.IDENTITY, Vector3(WorldLayout.FARM_ROAD_X, d_y + 0.05, WorldLayout.DITCH_Z), Vector3(7.6, 0.62, 0.62), Color(0.38, 0.34, 0.32), 1.8)
	_add_box(st_conc, Transform3D.IDENTITY, Vector3(-63.6, WorldLayout.sample_height(-63.6, 6.8) + 0.06, 6.8), Vector3(1.2, 0.14, 1.8), Color(0.62, 0.60, 0.58), 1.2)

	# 4. Utility poles & drooping overhead cables linking Main Bridge -> Westgate Depot -> Oakridge Farms
	var pole_pts: Array[Vector2] = [
		Vector2(-38.0, WorldLayout.road_center_z(-38.0) - 5.2),
		Vector2(-52.5, WorldLayout.road_center_z(-52.5) - 5.2),
		Vector2(-62.0, 5.8),
		Vector2(-63.0, -4.5),
		Vector2(-63.0, -18.5)
	]
	var farm_poles: Array[Vector2] = [
		Vector2(-62.0, 5.8),
		Vector2(-63.0, 24.5),
		Vector2(-63.0, 40.0),
		Vector2(-63.0, 52.0)
	]
	var drawn_poles: Dictionary = {}
	for group in [pole_pts, farm_poles]:
		for i in range(group.size()):
			var pp: Vector2 = group[i]
			var key := "%d_%d" % [int(pp.x), int(pp.y)]
			var gy: float = WorldLayout.sample_height(pp.x, pp.y)
			if not drawn_poles.has(key):
				drawn_poles[key] = true
				_add_box(st_wood, Transform3D.IDENTITY, Vector3(pp.x, gy + 3.6, pp.y), Vector3(0.24, 7.6, 0.24), Color(0.48, 0.40, 0.32), 2.0)
				_add_box(st_wood, Transform3D.IDENTITY, Vector3(pp.x, gy + 6.9, pp.y), Vector3(1.9, 0.16, 0.16), Color(0.44, 0.36, 0.28), 1.4)
				layout.add_prop_collider(pp.x, pp.y, 0.24)
			if i > 0:
				var prev: Vector2 = group[i - 1]
				var pgy: float = WorldLayout.sample_height(prev.x, prev.y)
				var a := Vector3(prev.x, pgy + 6.95, prev.y)
				var b := Vector3(pp.x, gy + 6.95, pp.y)
				for seg in range(3):
					var t0: float = float(seg) / 3.0
					var t1: float = float(seg + 1) / 3.0
					var q0: Vector3 = a.lerp(b, t0) - Vector3(0.0, sin(t0 * PI) * 0.55, 0.0)
					var q1: Vector3 = a.lerp(b, t1) - Vector3(0.0, sin(t1 * PI) * 0.55, 0.0)
					var ab: Vector3 = q1 - q0
					var mid: Vector3 = (q0 + q1) * 0.5
					var yaw: float = atan2(ab.x, ab.z)
					var pitch: float = -atan2(ab.y, Vector2(ab.x, ab.z).length())
					var cxf := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch), mid)
					_add_box(st_cable, cxf, Vector3.ZERO, Vector3(0.045, 0.045, ab.length() + 0.05), Color.BLACK, 1.0)

	# 5. Scattered weathered industrial yard debris (pallets & oil drums, well clear of driving lanes)
	var iy: float = WorldLayout.IND_TARGET_ELEV
	for drum_pt in [Vector2(-58.2, -11.5), Vector2(-58.8, -12.1), Vector2(-76.2, -17.0), Vector2(-91.2, -18.5)]:
		var col_d := Color(0.46, 0.22, 0.18) if int(drum_pt.x) % 2 == 0 else Color(0.24, 0.34, 0.40)
		_add_cyl(st_metal, Vector3(drum_pt.x, iy, drum_pt.y), 0.30, 0.30, 0.88, 8, col_d)
		layout.add_prop_collider(drum_pt.x, drum_pt.y, 0.34)
	for pal_pt in [Vector3(-60.0, iy + 0.08, -15.2), Vector3(-73.5, iy + 0.08, -22.2), Vector3(-73.5, iy + 0.24, -22.2)]:
		_add_box(st_wood, Transform3D(Basis(Vector3.UP, 0.22), pal_pt), Vector3.ZERO, Vector3(1.25, 0.15, 1.05), Color(0.62, 0.52, 0.38), 1.2)

	# 6. Highway Guardrails & Roadside Utility Poles bridging spawn -> Millbrook -> Westgate Depot
	# East & west approach guardrails flanking the Main Bridge (x=-44..-36.5 and x=-12..-4.5)
	for gr_seg in [[-44.0, -36.5, -1.0], [-44.0, -36.5, 1.0], [-12.0, -4.5, -1.0], [-12.0, -4.5, 1.0]]:
		var x0: float = float(gr_seg[0]); var x1: float = float(gr_seg[1]); var s_side: float = float(gr_seg[2])
		var xm: float = (x0 + x1) * 0.5
		var zm: float = WorldLayout.road_center_z(xm) + s_side * (WorldLayout.ROAD_HALF_WIDTH + 1.15)
		var ym: float = WorldLayout.sample_height(xm, zm)
		_add_box(st_metal, Transform3D.IDENTITY, Vector3(xm, ym + 0.62, zm), Vector3(absf(x1 - x0), 0.24, 0.12), Color(0.68, 0.70, 0.70), 2.0)
		for px in [x0, xm, x1]:
			var pz: float = WorldLayout.road_center_z(px) + s_side * (WorldLayout.ROAD_HALF_WIDTH + 1.15)
			var py: float = WorldLayout.sample_height(px, pz)
			_add_box(st_wood, Transform3D.IDENTITY, Vector3(px, py + 0.42, pz), Vector3(0.14, 0.90, 0.14), Color(0.46, 0.38, 0.30), 1.2)

	# Roadside mileposts & south-shoulder utility poles connecting spawn to town entrance
	var hwy_poles := [-9.0, 2.0, 12.5]
	var prev_top := Vector3.ZERO
	for hi in range(hwy_poles.size()):
		var hx: float = hwy_poles[hi]
		var hz: float = WorldLayout.road_center_z(hx) + 5.8
		var hy: float = WorldLayout.sample_height(hx, hz)
		_add_box(st_wood, Transform3D.IDENTITY, Vector3(hx, hy + 3.55, hz), Vector3(0.22, 7.4, 0.22), Color(0.48, 0.40, 0.32), 2.0)
		_add_box(st_wood, Transform3D.IDENTITY, Vector3(hx, hy + 6.75, hz), Vector3(0.14, 0.14, 1.8), Color(0.46, 0.38, 0.30), 1.4)
		layout.add_prop_collider(hx, hz, 0.22)
		var cur_top := Vector3(hx, hy + 6.80, hz)
		if hi > 0:
			for s in range(3):
				var t0: float = float(s) / 3.0; var t1: float = float(s + 1) / 3.0
				var q0: Vector3 = prev_top.lerp(cur_top, t0) - Vector3(0.0, sin(t0 * PI) * 0.48, 0.0)
				var q1: Vector3 = prev_top.lerp(cur_top, t1) - Vector3(0.0, sin(t1 * PI) * 0.48, 0.0)
				var ab: Vector3 = q1 - q0
				var cxf := Transform3D(Basis(Vector3.UP, atan2(ab.x, ab.z)), (q0 + q1) * 0.5)
				_add_box(st_cable, cxf, Vector3.ZERO, Vector3(0.045, 0.045, ab.length() + 0.04), Color.BLACK, 1.0)
		prev_top = cur_top

	# White highway delineator / mile marker posts west & east of town
	for mx in [-58.0, -48.0, 20.0, 90.0, 106.0, 118.0]:
		var mz: float = WorldLayout.road_center_z(mx) - 4.4
		var my: float = WorldLayout.sample_height(mx, mz)
		_add_box(st_conc, Transform3D.IDENTITY, Vector3(mx, my + 0.50, mz), Vector3(0.12, 1.02, 0.12), Color(0.86, 0.84, 0.80), 1.0)
		_add_box(st_paint, Transform3D.IDENTITY, Vector3(mx, my + 0.86, mz), Vector3(0.14, 0.14, 0.14), Color(0.82, 0.46, 0.14), 1.0)

static func _add_roadside_wreck(layout: WorldLayout, st_paint: SurfaceTool, st_glass: SurfaceTool, pos: Vector3, rot_y: float, body_col: Color, is_pickup: bool) -> void:
	var xf := Transform3D(Basis(Vector3.UP, rot_y), pos)
	_add_box(st_paint, xf, Vector3(0.0, 0.56, 0.0), Vector3(1.78, 0.58, 4.15 if is_pickup else 3.90), body_col, 2.0)
	_add_box(st_paint, xf, Vector3(0.0, 1.12, -0.35 if is_pickup else 0.10), Vector3(1.52, 0.54, 1.55 if is_pickup else 2.05), body_col.darkened(0.08), 1.8)
	_add_box(st_glass, xf, Vector3(0.0, 1.14, 0.45 if is_pickup else 1.14), Vector3(1.38, 0.42, 0.05), Color.WHITE, 1.0)
	if is_pickup:
		_add_box(st_paint, xf, Vector3(0.0, 0.72, 1.18), Vector3(1.56, 0.22, 1.58), Color(0.32, 0.22, 0.16), 1.6)
	var tire_c := Color(0.10, 0.10, 0.11)
	for sx in [-0.88, 0.88]:
		for wz in [-1.25, 1.25]:
			_add_box(st_paint, xf, Vector3(sx, 0.30, wz), Vector3(0.24, 0.60, 0.60), tire_c, 1.0)
	_add_wall_box(layout, xf, 0.0, 0.0, 0.96, 2.15)

static func _add_tractor(layout: WorldLayout, st_paint: SurfaceTool, st_metal: SurfaceTool, pos: Vector3, rot_y: float, body_col: Color) -> void:
	var xf := Transform3D(Basis(Vector3.UP, rot_y), pos)
	_add_box(st_paint, xf, Vector3(0.0, 0.92, -0.35), Vector3(1.15, 0.72, 2.2), body_col, 1.6)
	_add_box(st_paint, xf, Vector3(0.0, 1.38, 0.65), Vector3(1.30, 0.24, 0.95), Color(0.28, 0.24, 0.20), 1.2) # Seat deck
	_add_box(st_metal, xf, Vector3(0.32, 1.72, -1.0), Vector3(0.10, 0.95, 0.10), Color(0.24, 0.22, 0.20), 1.0) # Exhaust
	var tire_c := Color(0.10, 0.10, 0.11)
	for sx in [-0.78, 0.78]:
		_add_box(st_paint, xf, Vector3(sx, 0.62, 0.72), Vector3(0.40, 1.24, 1.24), tire_c, 1.0) # Big rear wheels
		_add_box(st_paint, xf, Vector3(sx * 0.86, 0.36, -1.05), Vector3(0.26, 0.72, 0.72), tire_c, 1.0) # Small front wheels
	layout.add_prop_collider(pos.x, pos.z, 1.35)

static func _build_river_banks_and_weeds(root: Node3D, layout: WorldLayout, rock_tex: Texture2D, rock_n: Texture2D = null, rock_orm: Texture2D = null) -> Dictionary:
	var rng := SeededRng.new(WorldLayout.WORLD_SEED + 404)
	var nodes: Array[MultiMeshInstance3D] = []

	# 1. Riverbank rocks (42 MultiMesh instances — zero extra draw calls!)
	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 0.55; rock_mesh.height = 0.72; rock_mesh.radial_segments = 6; rock_mesh.rings = 4
	var rock_mat := StandardMaterial3D.new()
	if rock_tex != null:
		rock_mat.albedo_texture = rock_tex
	if rock_n != null:
		rock_mat.normal_enabled = true
		rock_mat.normal_texture = rock_n
		rock_mat.normal_scale = 0.85
	if rock_orm != null:
		rock_mat.orm_texture = rock_orm
		rock_mat.ao_enabled = true
		rock_mat.ao_light_affect = 0.45
		rock_mat.roughness = 1.0
		rock_mat.metallic = 1.0
	else:
		rock_mat.roughness = 0.94
	rock_mat.albedo_color = Color(0.76, 0.74, 0.70)
	rock_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	rock_mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX if rock_orm != null else BaseMaterial3D.SPECULAR_DISABLED

	var rock_mm := MultiMesh.new()
	rock_mm.transform_format = MultiMesh.TRANSFORM_3D
	rock_mm.mesh = rock_mesh
	var rock_pts: Array[Transform3D] = []
	for i in range(42):
		var z: float = rng.range_float(-108.0, 108.0)
		var side: float = -1.0 if (i % 2 == 0) else 1.0
		var x: float = WorldLayout.river_center_x(z) + side * (WorldLayout.river_half_width(z) + rng.range_float(-0.4, 1.4))
		if WorldLayout.is_on_bridge(x, z) or WorldLayout.road_factor(x, z) > 0.2:
			continue
		var gy: float = WorldLayout.sample_height(x, z)
		var sc := Vector3(rng.range_float(0.65, 1.45), rng.range_float(0.50, 1.10), rng.range_float(0.65, 1.40))
		rock_pts.append(Transform3D(Basis(Vector3.UP, rng.range_float(0.0, TAU)).scaled(sc), Vector3(x, gy - 0.08, z)))
	rock_mm.instance_count = rock_pts.size()
	for i in range(rock_pts.size()):
		rock_mm.set_instance_transform(i, rock_pts[i])
	var r_mmi := MultiMeshInstance3D.new()
	r_mmi.name = "E4RiverBankRocks"
	r_mmi.multimesh = rock_mm
	r_mmi.material_override = rock_mat
	r_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r_mmi.visibility_range_end = 90.0
	root.add_child(r_mmi)
	nodes.append(r_mmi)

	# 2. Riverbank reeds & overgrown industrial/farm weeds (140 zero-collision MultiMesh crossed cards!)
	var weed_st := SurfaceTool.new(); weed_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ang_d in [0.0, 60.0, 120.0]:
		var b := Basis(Vector3.UP, deg_to_rad(ang_d))
		var bl := b * Vector3(-0.34, 0.0, 0.0); var br := b * Vector3(0.34, 0.0, 0.0)
		var tl := b * Vector3(-0.28, 0.96, 0.0); var tr := b * Vector3(0.28, 0.96, 0.0)
		var n := b * Vector3.BACK
		MeshFactory._add_tri_uv(weed_st, tl, Vector2(0, 0), tr, Vector2(1, 0), br, Vector2(1, 1), n, Color(0.52, 0.56, 0.34))
		MeshFactory._add_tri_uv(weed_st, tl, Vector2(0, 0), br, Vector2(1, 1), bl, Vector2(0, 1), n, Color(0.52, 0.56, 0.34))
	var weed_mat: Material = MeshFactory.make_wind_foliage_material("foliage_grass.png", 0.38, 0.16, 0.96)
	var weed_mm := MultiMesh.new()
	weed_mm.transform_format = MultiMesh.TRANSFORM_3D
	weed_mm.mesh = weed_st.commit()
	var w_pts: Array[Transform3D] = []
	for i in range(180):
		var x: float = 0.0; var z: float = 0.0; var sy: float = 1.0
		if i < 95:
			# Riverbank & ditch reeds
			z = rng.range_float(-105.0, 105.0)
			var s_dir: float = -1.0 if (i % 2 == 0) else 1.0
			x = WorldLayout.river_center_x(z) + s_dir * (WorldLayout.river_half_width(z) + rng.range_float(-0.5, 1.8))
			sy = rng.range_float(0.85, 1.55)
		elif i < 140:
			# Reclaiming weeds along industrial yard edges (avoiding building interiors)
			x = rng.range_float(-102.0, -45.0)
			z = rng.range_float(-40.0, 4.0)
			if x > -93.0 and x < -71.0 and z > -31.0 and z < -17.0:
				continue
			if x > -64.0 and x < -48.0 and z > -33.5 and z < -22.5:
				continue
			sy = rng.range_float(0.65, 1.15)
		else:
			# Wild grass patches reclaiming farm fence corners & field margins
			x = rng.range_float(-99.0, -45.0)
			z = rng.range_float(28.5, 86.0)
			if absf(x - WorldLayout.FARM_ROAD_X) < 4.5 or absf(z - WorldLayout.FARM_EAST_LINK_Z) < 4.0:
				continue
			if x > -89.0 and x < -71.0 and z > 41.0 and z < 55.0:
				continue
			sy = rng.range_float(0.70, 1.25)
		if WorldLayout.is_on_bridge(x, z) or WorldLayout.road_factor(x, z) > 0.25:
			continue
		var gy: float = WorldLayout.sample_height(x, z)
		var sc := Vector3(rng.range_float(0.85, 1.35), sy, rng.range_float(0.85, 1.35))
		w_pts.append(Transform3D(Basis(Vector3.UP, rng.range_float(0.0, TAU)).scaled(sc), Vector3(x, gy - 0.04, z)))
	weed_mm.instance_count = w_pts.size()
	for i in range(w_pts.size()):
		weed_mm.set_instance_transform(i, w_pts[i])
	var w_mmi := MultiMeshInstance3D.new()
	w_mmi.name = "E4ReedsAndWeeds"
	w_mmi.multimesh = weed_mm
	w_mmi.material_override = weed_mat
	w_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w_mmi.visibility_range_end = 56.0
	root.add_child(w_mmi)
	nodes.append(w_mmi)

	return {"nodes": nodes, "weed_mat": weed_mat}

static func _make_sign_texture(label: String, bg: Color, fg: Color) -> ImageTexture:
	var w: int = 192; var h: int = 48
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(bg)
	# Subtle weathered border frame
	var brd := fg.lerp(bg, 0.28)
	for x in range(w):
		for y in [2, 3, h - 4, h - 3]:
			img.set_pixel(x, y, brd)
	for y in range(h):
		for x in [2, 3, w - 4, w - 3]:
			img.set_pixel(x, y, brd)
	var upper := label.to_upper()
	var scale: int = 2
	var adv: int = 6 * scale
	var total_w: int = upper.length() * adv - scale
	var sx: int = maxi(6, (w - total_w) / 2)
	var sy: int = (h - 7 * scale) / 2
	for i in range(upper.length()):
		var ch := upper.substr(i, 1)
		var rows: Array = GLYPHS.get(ch, GLYPHS[" "])
		for ry in range(7):
			var r_str: String = rows[ry]
			for rx in range(5):
				if r_str.substr(rx, 1) == "1":
					for dy in range(scale):
						for dx in range(scale):
							var px: int = sx + i * adv + rx * scale + dx
							var py: int = sy + ry * scale + dy
							if px >= 0 and px < w and py >= 0 and py < h:
								img.set_pixel(px, py, fg)
	return ImageTexture.create_from_image(img)

static func _add_proc_sign(parent: Node3D, node_name: String, text: String, pos: Vector3, size: Vector2, rot_y: float, bg: Color, fg: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _make_sign_texture(text, bg, fg)
	mat.roughness = 0.86
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var board := MeshInstance3D.new()
	board.name = node_name
	var qm := QuadMesh.new(); qm.size = size
	board.mesh = qm
	board.material_override = mat
	board.position = pos
	board.rotation.y = rot_y
	board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(board)

	var pm := StandardMaterial3D.new(); pm.albedo_color = Color(0.28, 0.26, 0.24); pm.roughness = 0.94
	for ox in [-size.x * 0.36, size.x * 0.36]:
		var post := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(0.12, 2.1, 0.12)
		post.mesh = bm
		post.material_override = pm
		post.position = pos + Basis(Vector3.UP, rot_y) * Vector3(ox, -0.95, 0.0)
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(post)
