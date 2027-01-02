class_name CitySectorBuilder
extends RefCounted

## AFTERLANE Phase 9 — Natural Open-World Builder for All 64 Sectors (256 m x 256 m)
## Preserves Phase 2 sectors (0,0), (1,0), (0,1), (1,1) architecture & all 60 outer districts.
## Upgrades:
## - World-space analytic terrain normals (ZERO visible square sector lighting seams)
## - Biome-encoded vertex cues driving world-space slope/elevation rock/grass/shore shader
## - Subdivided river/lake meshes with shoreline proximity vertex color for water shader
## - Continuous world-space biome scatter for 5 botanical tree species (LOD0/LOD1/LOD2)
## - Dense MultiMesh understory: bushes, ferns, grass tufts, wildflowers, boulders,
##   outcrops, fallen logs, and forest-floor litter (NO floating trees, NO trees on roads)
## - Elevation-scoped circle colliders only on tree trunks & boulders (pass-through grass/ferns)

static func build_sector(coord: Vector2i, net: CityRoadNetwork, assets: CityAssetFactory) -> Dictionary:
	var root := Node3D.new()
	root.name = "CitySector_%d_%d" % [coord.x, coord.y]
	var rect: Rect2 = CityRoadNetwork.sector_rect(coord)
	var colliders_aabb: Array[Dictionary] = []
	var colliders_circle: Array[Dictionary] = []
	var d_info: Dictionary = net.get_district_info(coord)
	var district_name: String = str(d_info.get("name", "Afterlane Sector"))
	var d_type: int = int(d_info.get("type", CityRoadNetwork.DistrictType.COUNTRYSIDE))

	# 1. Seamless terrain mesh (analytic world normals + biome cues) + real trimesh collider
	_build_sector_terrain(root, rect, net, assets)

	# 2. Real 3D roads, sidewalks, lane markings, bridges, tunnels & guardrails
	_build_sector_roads(root, rect, net, assets, colliders_aabb)

	# 3. Roundabouts
	for rb in net.get_roundabouts_in_rect(rect):
		var rc: Vector2 = rb["center"]
		if rect.has_point(rc):
			_build_roundabout(root, rb, assets, colliders_circle)

	# 4. Parking & scenic viewpoint lots
	for pz in net.get_parking_in_rect(rect):
		var pc: Vector2 = (pz["rect"] as Rect2).get_center()
		if rect.has_point(pc):
			_build_parking_lot(root, pz, assets)

	# 5. Water bodies with shoreline proximity vertex data
	_build_sector_water(root, coord, rect, net, assets)

	# 6. Collect multi-species trees & understory ecosystem in compact MultiMesh arrays
	var veg_buf: Dictionary = _create_veg_buffer()

	if coord == Vector2i(0, 0):
		_populate_central_park_civic(root, net, assets, colliders_aabb, colliders_circle, veg_buf)
	elif coord == Vector2i(1, 0):
		_populate_midtown_skyline(root, net, assets, colliders_aabb, colliders_circle, veg_buf)
	elif coord == Vector2i(0, 1):
		_populate_greenview_residential(root, net, assets, colliders_aabb, colliders_circle, veg_buf)
	elif coord == Vector2i(1, 1):
		_populate_riverside_harbor(root, net, assets, colliders_aabb, colliders_circle, veg_buf)
	else:
		var seed_val: int = (coord.x * 73856093) ^ (coord.y * 19349663) ^ 0x5A3B
		match d_type:
			CityRoadNetwork.DistrictType.CENTRAL:
				_populate_central_ext(root, rect, seed_val, net, assets, colliders_aabb, colliders_circle, veg_buf)
			CityRoadNetwork.DistrictType.COMMERCIAL:
				_populate_commercial_ext(root, rect, seed_val, net, assets, colliders_aabb, colliders_circle, veg_buf)
			CityRoadNetwork.DistrictType.RESIDENTIAL:
				_populate_residential_ext(root, rect, seed_val, net, assets, colliders_aabb, colliders_circle, veg_buf)
			CityRoadNetwork.DistrictType.PARK:
				_populate_park_reserve(root, rect, seed_val, net, assets, colliders_aabb, colliders_circle, veg_buf)
			CityRoadNetwork.DistrictType.INDUSTRIAL:
				_populate_industrial_clean(root, rect, seed_val, net, assets, colliders_aabb, colliders_circle, veg_buf)
			CityRoadNetwork.DistrictType.COUNTRYSIDE:
				_populate_countryside(root, rect, seed_val, net, assets, colliders_aabb, colliders_circle, veg_buf)
			CityRoadNetwork.DistrictType.MOUNTAIN:
				_populate_mountain_touge(root, rect, seed_val, net, assets, colliders_aabb, colliders_circle, veg_buf)

	# Continuous world-space biome ecosystem pass (eliminates any square sector cutoffs!)
	_scatter_continuous_biome_ecosystem(rect, d_type, net, veg_buf, colliders_circle)

	# 7. Emit MultiMeshInstance3D batches with LOD0/LOD1/LOD2 & Adreno-friendly shadows
	_emit_vegetation_multimeshes(root, coord, assets, veg_buf)

	return {
		"coord": coord,
		"district_name": district_name,
		"district_type": d_type,
		"root": root,
		"colliders_aabb": colliders_aabb,
		"colliders_circle": colliders_circle
	}

static func _create_veg_buffer() -> Dictionary:
	var trees: Array = []
	for _i in range(NaturalTreeFactory.SPECIES_COUNT):
		trees.append([])
	return {
		"trees": trees,
		"bushes": [],
		"ferns": [],
		"grass": [],
		"flowers": [],
		"boulders": [],
		"outcrops": [],
		"logs": [],
		"litter": []
	}

static func _build_sector_terrain(parent: Node3D, rect: Rect2, net: CityRoadNetwork, assets: CityAssetFactory) -> void:
	const RES: int = 32
	var x0: float = rect.position.x
	var z0: float = rect.position.y
	var step: float = rect.size.x / float(RES)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Sample padded (RES + 3) x (RES + 3) height grid once so vertex normals reuse
	# neighbor heights directly across sector boundaries (1,225 samples vs 5,445, 0.0000 deg seam error).
	var h_pad: Array = []
	for pz in range(RES + 3):
		var p_row: Array = []
		var wz: float = z0 + float(pz - 1) * step
		for px in range(RES + 3):
			var wx: float = x0 + float(px - 1) * step
			p_row.append(net.sample_terrain_height(wx, wz))
		h_pad.append(p_row)

	var h_grid: Array = []
	var n_grid: Array = []
	var c_grid: Array = []
	var two_step: float = 2.0 * step
	for rz in range(RES + 1):
		var h_row: Array = []
		var n_row: Array = []
		var c_row: Array = []
		var wz: float = z0 + float(rz) * step
		var iz: int = rz + 1
		for rx in range(RES + 1):
			var wx: float = x0 + float(rx) * step
			var ix: int = rx + 1
			var hy: float = float(h_pad[iz][ix])
			var h_l: float = float(h_pad[iz][ix - 1])
			var h_r: float = float(h_pad[iz][ix + 1])
			var h_u: float = float(h_pad[iz - 1][ix])
			var h_d: float = float(h_pad[iz + 1][ix])
			h_row.append(hy)
			n_row.append(Vector3(h_l - h_r, two_step, h_u - h_d).normalized())
			c_row.append(_terrain_biome_cue(wx, wz, hy, net))
		h_grid.append(h_row)
		n_grid.append(n_row)
		c_grid.append(c_row)

	for rz in range(RES):
		for rx in range(RES):
			var wx0: float = x0 + float(rx) * step
			var wx1: float = wx0 + step
			var wz0: float = z0 + float(rz) * step
			var wz1: float = wz0 + step

			var p00 := Vector3(wx0, float(h_grid[rz][rx]), wz0)
			var p10 := Vector3(wx1, float(h_grid[rz][rx + 1]), wz0)
			var p01 := Vector3(wx0, float(h_grid[rz + 1][rx]), wz1)
			var p11 := Vector3(wx1, float(h_grid[rz + 1][rx + 1]), wz1)

			var n00: Vector3 = n_grid[rz][rx] as Vector3
			var n10: Vector3 = n_grid[rz][rx + 1] as Vector3
			var n01: Vector3 = n_grid[rz + 1][rx] as Vector3
			var n11: Vector3 = n_grid[rz + 1][rx + 1] as Vector3

			var c00: Color = c_grid[rz][rx] as Color
			var c10: Color = c_grid[rz][rx + 1] as Color
			var c01: Color = c_grid[rz + 1][rx] as Color
			var c11: Color = c_grid[rz + 1][rx + 1] as Color

			st.set_normal(n00); st.set_color(c00); st.add_vertex(p00)
			st.set_normal(n10); st.set_color(c10); st.add_vertex(p10)
			st.set_normal(n11); st.set_color(c11); st.add_vertex(p11)

			st.set_normal(n00); st.set_color(c00); st.add_vertex(p00)
			st.set_normal(n11); st.set_color(c11); st.add_vertex(p11)
			st.set_normal(n01); st.set_color(c01); st.add_vertex(p01)

	var mi := MeshInstance3D.new()
	mi.name = "SectorTerrain"
	mi.mesh = st.commit()
	mi.material_override = assets.mat_grass
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.create_trimesh_collision()

static func _terrain_biome_cue(wx: float, wz: float, y: float, net: CityRoadNetwork) -> Color:
	# R = forest moss / canopy floor, G = sunlit warm meadow bias, B = shoreline dampness
	var grove_n: float = NaturalNoise.warped_fbm_2d(wx * 0.0046 - 4.2, wz * 0.0046 + 2.3, 0.65, 3, 509)
	var warm_n: float = NaturalNoise.fbm_2d(wx * 0.0032 + 1.1, wz * 0.0032 - 2.9, 2, 317)
	var water_d: float = net.distance_to_water_edge(wx, wz)
	var shore: float = clampf(1.0 - water_d / 7.5, 0.0, 1.0)
	if y < -0.35:
		shore = 1.0
	var mtn_t: float = clampf((wx - 1380.0) / 360.0, 0.0, 1.0)
	var forest_moss: float = clampf((grove_n - 0.34) * 1.45 + mtn_t * 0.28, 0.0, 1.0)
	var warm_meadow: float = clampf(warm_n * 0.85 + 0.10, 0.0, 1.0)
	return Color(forest_moss, warm_meadow, shore, 1.0)

static func _build_sector_roads(parent: Node3D, rect: Rect2, net: CityRoadNetwork, assets: CityAssetFactory, colliders_aabb: Array[Dictionary]) -> void:
	var segs: Array[Dictionary] = net.get_segments_in_rect(rect)
	var road_root := Node3D.new()
	road_root.name = "RoadNetwork"
	parent.add_child(road_root)

	for seg in segs:
		var a: Vector2 = seg["a"]
		var b: Vector2 = seg["b"]
		var mid: Vector2 = (a + b) * 0.5
		if not rect.has_point(mid):
			continue

		var ab: Vector2 = b - a
		var horiz_len: float = ab.length()
		if horiz_len < 0.5:
			continue
		var ya: float = float(seg["y_a"])
		var yb: float = float(seg["y_b"])
		var dy: float = yb - ya
		var total_len: float = sqrt(horiz_len * horiz_len + dy * dy)
		var w: float = float(seg["width"])
		var sw: float = float(seg["sidewalk_w"])
		var is_bridge: bool = bool(seg["is_bridge"])
		var is_tunnel: bool = bool(seg["is_tunnel"])
		var has_median: bool = bool(seg["has_median"])
		var has_guardrail: bool = bool(seg.get("has_guardrail", is_bridge))
		var yaw: float = atan2(ab.x, ab.y)
		var pitch: float = -atan2(dy, horiz_len)
		var center3 := Vector3(mid.x, (ya + yb) * 0.5 + 0.04, mid.y)

		var seg_node := Node3D.new()
		seg_node.name = "Road_%s" % str(seg["id"])
		seg_node.position = center3
		seg_node.rotation = Vector3(pitch, yaw, 0.0)
		road_root.add_child(seg_node)

		var deck_h: float = 0.40 if is_bridge else 0.16
		var bm := BoxMesh.new()
		bm.size = Vector3(w, deck_h, total_len + 1.0)
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = assets.mat_asphalt
		mi.position = Vector3(0.0, -deck_h * 0.5, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		seg_node.add_child(mi)

		var sb := StaticBody3D.new()
		sb.position = Vector3(0.0, -deck_h * 0.5, 0.0)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(w, deck_h, total_len + 1.0)
		cs.shape = sh
		sb.add_child(cs)
		seg_node.add_child(sb)

		if sw > 0.2 and not is_tunnel:
			for side in [-1.0, 1.0]:
				var s_mesh := BoxMesh.new()
				s_mesh.size = Vector3(sw, 0.22, total_len + 0.4)
				var s_mi := MeshInstance3D.new()
				s_mi.mesh = s_mesh
				s_mi.material_override = assets.mat_sidewalk
				s_mi.position = Vector3(side * (w * 0.5 + sw * 0.5), 0.04, 0.0)
				s_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				seg_node.add_child(s_mi)

		if has_median and not is_tunnel:
			var med_m := BoxMesh.new()
			med_m.size = Vector3(0.55, 0.18, maxf(1.0, total_len - 4.0))
			var med_mi := MeshInstance3D.new()
			med_mi.mesh = med_m
			med_mi.material_override = assets.mat_foliage_hedge
			med_mi.position = Vector3(0.0, 0.09, 0.0)
			med_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			seg_node.add_child(med_mi)
		else:
			var ln_m := BoxMesh.new()
			ln_m.size = Vector3(0.18, 0.02, maxf(1.0, total_len - 2.0))
			var ln_mi := MeshInstance3D.new()
			ln_mi.mesh = ln_m
			ln_mi.material_override = assets.mat_lane_yellow
			ln_mi.position = Vector3(0.0, 0.015, 0.0)
			ln_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			seg_node.add_child(ln_mi)

		for side in [-1.0, 1.0]:
			var ed_m := BoxMesh.new()
			ed_m.size = Vector3(0.14, 0.02, total_len)
			var ed_mi := MeshInstance3D.new()
			ed_mi.mesh = ed_m
			ed_mi.material_override = assets.mat_lane_white
			ed_mi.position = Vector3(side * (w * 0.5 - 0.35), 0.015, 0.0)
			ed_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			seg_node.add_child(ed_mi)

		if is_tunnel:
			assets.add_tunnel_structure(road_root, seg_node, w, float(seg.get("tunnel_clearance_h", 6.4)), total_len, colliders_aabb, ab)
		elif has_guardrail:
			assets.add_guardrail_span(seg_node, w, total_len, is_bridge, colliders_aabb, ab)

		if is_bridge and (ya > 1.0 or yb > 1.0):
			var pier_h: float = maxf(6.0, maxf(ya, yb) + 4.0)
			for p_off in [-0.30, 0.30]:
				var pier_m := BoxMesh.new()
				pier_m.size = Vector3(w * 0.68, pier_h, 1.5)
				var pier_mi := MeshInstance3D.new()
				pier_mi.mesh = pier_m
				pier_mi.material_override = assets.mat_concrete
				pier_mi.position = Vector3(0.0, -pier_h * 0.5 - 0.25, p_off * total_len)
				pier_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				seg_node.add_child(pier_mi)

		var rc_val: int = int(seg["road_class"])
		if float(seg["width"]) >= 11.5 and horiz_len >= 48.0 and not is_bridge and not is_tunnel and rc_val != CityRoadNetwork.RoadClass.RURAL:
			var count: int = mini(5, int(floor(horiz_len / 40.0)))
			var dir2: Vector2 = ab.normalized()
			var right2 := Vector2(dir2.y, -dir2.x)
			for li in range(1, count):
				var frac: float = float(li) / float(count)
				var lp2: Vector2 = a.lerp(b, frac)
				var side_sgn: float = 1.0 if (li % 2 == 0) else -1.0
				var sp: Vector2 = lp2 + right2 * (side_sgn * (w * 0.5 + 1.5))
				var sy: float = lerpf(ya, yb, frac)
				assets.add_streetlight(road_root, Vector3(sp.x, sy, sp.y), atan2(right2.x * side_sgn, right2.y * side_sgn))

static func _build_roundabout(parent: Node3D, rb: Dictionary, assets: CityAssetFactory, colliders_circle: Array[Dictionary]) -> void:
	var c: Vector2 = rb["center"]
	var outer_r: float = float(rb["outer_r"])
	var inner_r: float = float(rb["inner_r"])
	var y: float = float(rb["y"]) + 0.04

	var node := Node3D.new()
	node.name = "Roundabout_%s" % str(rb["id"])
	node.position = Vector3(c.x, y, c.y)
	parent.add_child(node)

	var disc_m := CylinderMesh.new()
	disc_m.top_radius = outer_r; disc_m.bottom_radius = outer_r; disc_m.height = 0.14; disc_m.radial_segments = 28
	var disc_mi := MeshInstance3D.new()
	disc_mi.mesh = disc_m; disc_mi.material_override = assets.mat_asphalt; disc_mi.position = Vector3(0.0, -0.07, 0.0)
	disc_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(disc_mi)

	var island_m := CylinderMesh.new()
	island_m.top_radius = inner_r; island_m.bottom_radius = inner_r + 0.25; island_m.height = 0.42; island_m.radial_segments = 24
	var island_mi := MeshInstance3D.new()
	island_mi.mesh = island_m; island_mi.material_override = assets.mat_sidewalk; island_mi.position = Vector3(0.0, 0.21, 0.0)
	island_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(island_mi)

	var grass_top := CylinderMesh.new()
	grass_top.top_radius = inner_r - 0.8; grass_top.bottom_radius = inner_r - 0.8; grass_top.height = 0.12; grass_top.radial_segments = 20
	var gt_mi := MeshInstance3D.new()
	gt_mi.mesh = grass_top; gt_mi.material_override = assets.mat_foliage_b; gt_mi.position = Vector3(0.0, 0.44, 0.0)
	gt_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(gt_mi)

	var spire_m := CylinderMesh.new()
	spire_m.top_radius = 0.35; spire_m.bottom_radius = 1.65; spire_m.height = 9.5; spire_m.radial_segments = 8
	var sp_mi := MeshInstance3D.new()
	sp_mi.mesh = spire_m; sp_mi.material_override = assets.mat_glass_tower_b; sp_mi.position = Vector3(0.0, 5.1, 0.0)
	node.add_child(sp_mi)

	var sb := StaticBody3D.new()
	sb.position = Vector3(0.0, 1.0, 0.0)
	var cs := CollisionShape3D.new()
	var cyl_sh := CylinderShape3D.new()
	cyl_sh.radius = inner_r; cyl_sh.height = 2.0
	cs.shape = cyl_sh
	sb.add_child(cs)
	node.add_child(sb)
	colliders_circle.append({"x": c.x, "z": c.y, "r": inner_r, "y_min": y - 0.5, "y_max": y + 3.0})

static func _build_parking_lot(parent: Node3D, pz: Dictionary, assets: CityAssetFactory) -> void:
	var r: Rect2 = pz["rect"]
	var center: Vector2 = r.get_center()
	var y: float = float(pz["y"]) + 0.03
	assets.add_static_box(parent, "ParkingPad_%s" % str(pz["name"]).replace(" ", "_"), Vector3(center.x, y - 0.04, center.y), Vector3(r.size.x, 0.08, r.size.y), assets.mat_asphalt, false)
	var stalls: int = int(floor(r.size.x / 6.0))
	for i in range(1, stalls):
		var sx: float = r.position.x + float(i) * 6.0
		assets.add_static_box(parent, "Stall_%d" % i, Vector3(sx, y + 0.01, r.position.y + 4.8), Vector3(0.16, 0.02, 7.2), assets.mat_lane_white, false)
		assets.add_static_box(parent, "StallB_%d" % i, Vector3(sx, y + 0.01, r.end.y - 4.8), Vector3(0.16, 0.02, 7.2), assets.mat_lane_white, false)

static func _build_lake_mesh(center: Vector2, rx: float, rz: float, y: float, segs: int = 28) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = 3
	for r in range(rings):
		var t0: float = float(r) / float(rings)
		var t1: float = float(r + 1) / float(rings)
		var c0 := Color(t0, 0.0, 0.0, 1.0)
		var c1 := Color(t1, 0.0, 0.0, 1.0)
		for s in range(segs):
			var a0: float = (float(s) / float(segs)) * TAU
			var a1: float = (float(s + 1) / float(segs)) * TAU
			var p00 := Vector3(center.x + cos(a0) * rx * t0, y, center.y + sin(a0) * rz * t0)
			var p10 := Vector3(center.x + cos(a1) * rx * t0, y, center.y + sin(a1) * rz * t0)
			var p11 := Vector3(center.x + cos(a1) * rx * t1, y, center.y + sin(a1) * rz * t1)
			var p01 := Vector3(center.x + cos(a0) * rx * t1, y, center.y + sin(a0) * rz * t1)
			st.set_normal(Vector3.UP); st.set_color(c0); st.add_vertex(p00)
			st.set_normal(Vector3.UP); st.set_color(c0); st.add_vertex(p10)
			st.set_normal(Vector3.UP); st.set_color(c1); st.add_vertex(p11)
			st.set_normal(Vector3.UP); st.set_color(c0); st.add_vertex(p00)
			st.set_normal(Vector3.UP); st.set_color(c1); st.add_vertex(p11)
			st.set_normal(Vector3.UP); st.set_color(c1); st.add_vertex(p01)
	var out := ArrayMesh.new()
	st.commit(out)
	return out

static func _build_sector_water(parent: Node3D, coord: Vector2i, rect: Rect2, net: CityRoadNetwork, assets: CityAssetFactory) -> void:
	if coord == Vector2i(0, 0):
		var lake_mi := MeshInstance3D.new()
		lake_mi.name = "CentralParkLake"
		lake_mi.mesh = _build_lake_mesh(CityRoadNetwork.PARK_LAKE_CENTER, CityRoadNetwork.PARK_LAKE_RX + 4.0, CityRoadNetwork.PARK_LAKE_RZ + 4.0, -0.52, 28)
		lake_mi.material_override = assets.mat_water
		lake_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(lake_mi)
	elif coord == Vector2i(1, 1):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var steps: int = 32
		var across: int = 4
		var z0: float = rect.position.y
		var dz: float = rect.size.y / float(steps)
		for i in range(steps):
			var za: float = z0 + float(i) * dz
			var zb: float = za + dz
			var xa: float = net.river_center_x(za)
			var xb: float = net.river_center_x(zb)
			var wa: float = net.river_half_width(za) + 6.0
			var wb: float = net.river_half_width(zb) + 6.0
			for j in range(across):
				var u0: float = lerpf(-1.0, 1.0, float(j) / float(across))
				var u1: float = lerpf(-1.0, 1.0, float(j + 1) / float(across))
				var s0 := Color(absf(u0), 0.0, 0.0, 1.0)
				var s1 := Color(absf(u1), 0.0, 0.0, 1.0)
				var p0 := Vector3(xa + u0 * wa, CityRoadNetwork.WATER_LEVEL_Y, za)
				var p1 := Vector3(xa + u1 * wa, CityRoadNetwork.WATER_LEVEL_Y, za)
				var p2 := Vector3(xb + u1 * wb, CityRoadNetwork.WATER_LEVEL_Y, zb)
				var p3 := Vector3(xb + u0 * wb, CityRoadNetwork.WATER_LEVEL_Y, zb)
				st.set_normal(Vector3.UP); st.set_color(s0); st.add_vertex(p0)
				st.set_normal(Vector3.UP); st.set_color(s1); st.add_vertex(p1)
				st.set_normal(Vector3.UP); st.set_color(s1); st.add_vertex(p2)
				st.set_normal(Vector3.UP); st.set_color(s0); st.add_vertex(p0)
				st.set_normal(Vector3.UP); st.set_color(s1); st.add_vertex(p2)
				st.set_normal(Vector3.UP); st.set_color(s0); st.add_vertex(p3)
		var wm := MeshInstance3D.new()
		wm.name = "RiversideChannelWater"; wm.mesh = st.commit(); wm.material_override = assets.mat_water
		wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(wm)
	elif coord == Vector2i(4, 0) or coord == Vector2i(5, 0):
		var bl_mi := MeshInstance3D.new()
		bl_mi.name = "BotanicalParkLake"
		bl_mi.mesh = _build_lake_mesh(CityRoadNetwork.BOTANICAL_LAKE_CENTER, CityRoadNetwork.BOTANICAL_LAKE_RX + 6.0, CityRoadNetwork.BOTANICAL_LAKE_RZ + 6.0, -0.58, 32)
		bl_mi.material_override = assets.mat_water
		bl_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(bl_mi)

# =========================================================================
# PRESERVED PHASE 2 SECTOR BUILDERS — (0,0), (1,0), (0,1), (1,1)
# =========================================================================

static func _populate_central_park_civic(root: Node3D, net: CityRoadNetwork, assets: CityAssetFactory, colliders_aabb: Array[Dictionary], colliders_circle: Array[Dictionary], veg_buf: Dictionary) -> void:
	assets.add_skyscraper(root, "CivicTowerNorth", 232.0, 82.0, 22.0, 20.0, 42.0, 0, colliders_aabb)
	assets.add_commercial_building(root, "CivicGalleryWest", 20.0, 90.0, 16.0, 26.0, 11.0, colliders_aabb)
	assets.add_commercial_building(root, "CivicLibrarySouth", 232.0, 178.0, 22.0, 18.0, 14.0, colliders_aabb)
	assets.add_skyscraper(root, "EmeraldHeightsNW", 118.0, 20.0, 20.0, 16.0, 32.0, 1, colliders_aabb)
	assets.add_commercial_building(root, "ParkPavilion", 142.0, 108.0, 11.0, 11.0, 4.8, colliders_aabb)
	assets.add_traffic_sign(root, Vector3(156.0, 0.0, 213.5), -PI * 0.5, assets.mat_sign_green)
	assets.add_traffic_sign(root, Vector3(184.0, 0.0, 152.0), 0.0, assets.mat_sign_blue)
	_scatter_trees(net, Rect2(56.0, 56.0, 120.0, 156.0), 86, 7701, veg_buf, colliders_circle, false)
	_scatter_trees(net, Rect2(8.0, 8.0, 240.0, 240.0), 42, 7702, veg_buf, colliders_circle, false)

static func _populate_midtown_skyline(root: Node3D, net: CityRoadNetwork, assets: CityAssetFactory, colliders_aabb: Array[Dictionary], colliders_circle: Array[Dictionary], veg_buf: Dictionary) -> void:
	assets.add_skyscraper(root, "SkylineOne", 288.0, 88.0, 26.0, 24.0, 68.0, 0, colliders_aabb)
	assets.add_skyscraper(root, "ApexTower", 368.0, 86.0, 28.0, 26.0, 84.0, 1, colliders_aabb)
	assets.add_skyscraper(root, "MidtownPoint", 428.0, 88.0, 24.0, 22.0, 54.0, 2, colliders_aabb)
	assets.add_skyscraper(root, "VerdeExchange", 428.0, 176.0, 24.0, 22.0, 48.0, 0, colliders_aabb)
	assets.add_commercial_building(root, "PlazaMarket", 288.0, 176.0, 22.0, 20.0, 13.0, colliders_aabb)
	assets.add_skyscraper(root, "NorthgateTower", 392.0, 22.0, 26.0, 16.0, 52.0, 1, colliders_aabb)
	assets.add_commercial_building(root, "SkylineRetailEast", 494.0, 152.0, 16.0, 32.0, 15.0, colliders_aabb)
	assets.add_traffic_sign(root, Vector3(310.0, 0.0, 118.0), -PI * 0.5, assets.mat_sign_green)
	assets.add_traffic_sign(root, Vector3(330.0, 0.0, 213.5), -PI * 0.5, assets.mat_sign_blue)
	_scatter_trees(net, Rect2(262.0, 12.0, 242.0, 236.0), 56, 8801, veg_buf, colliders_circle, false)

static func _populate_greenview_residential(root: Node3D, net: CityRoadNetwork, assets: CityAssetFactory, colliders_aabb: Array[Dictionary], colliders_circle: Array[Dictionary], veg_buf: Dictionary) -> void:
	var houses: Array = [
		[84.0, 294.0, 0.0, false], [118.0, 294.0, 0.0, true], [152.0, 294.0, 0.0, false],
		[224.0, 294.0, 0.0, true], [88.0, 418.0, PI, true], [122.0, 422.0, PI, false],
		[156.0, 418.0, PI, true], [226.0, 386.0, -PI * 0.5, false], [226.0, 418.0, -PI * 0.5, true],
		[24.0, 368.0, PI * 0.5, false], [24.0, 412.0, PI * 0.5, true]
	]
	for i in range(houses.size()):
		var h: Array = houses[i] as Array
		var hx: float = float(h[0]); var hz: float = float(h[1])
		assets.add_modern_house(root, "ModernHouse_%d" % i, hx, hz, net.sample_terrain_height(hx, hz), float(h[2]), bool(h[3]), colliders_aabb)
	assets.add_traffic_sign(root, Vector3(58.0, 0.0, 319.0), 0.0, assets.mat_sign_red)
	_scatter_trees(net, Rect2(10.0, 266.0, 236.0, 236.0), 96, 9901, veg_buf, colliders_circle, false)

static func _populate_riverside_harbor(root: Node3D, net: CityRoadNetwork, assets: CityAssetFactory, colliders_aabb: Array[Dictionary], colliders_circle: Array[Dictionary], veg_buf: Dictionary) -> void:
	assets.add_commercial_building(root, "HarborCafe", 346.0, 294.0, 18.0, 14.0, 7.5, colliders_aabb)
	assets.add_commercial_building(root, "WaterfrontBoutique", 346.0, 408.0, 20.0, 16.0, 9.2, colliders_aabb)
	assets.add_skyscraper(root, "RiversideSuites", 288.0, 294.0, 20.0, 18.0, 26.0, 2, colliders_aabb)
	assets.add_commercial_building(root, "MarinaCommons", 288.0, 412.0, 22.0, 18.0, 10.5, colliders_aabb)
	assets.add_commercial_building(root, "EastBankStudio", 492.0, 378.0, 16.0, 28.0, 12.0, colliders_aabb)
	assets.add_traffic_sign(root, Vector3(346.0, 0.0, 319.0), -PI * 0.5, assets.mat_sign_green)
	assets.add_traffic_sign(root, Vector3(346.0, 0.0, 439.0), -PI * 0.5, assets.mat_sign_blue)
	_scatter_trees(net, Rect2(264.0, 264.0, 240.0, 240.0), 82, 11101, veg_buf, colliders_circle, false)

# =========================================================================
# PHASE 3–9 DETERMINISTIC DISTRICT GENERATORS — Remaining 60 Sectors
# =========================================================================

static func _can_place_footprint(net: CityRoadNetwork, cx: float, cz: float, radius: float) -> bool:
	if net.is_point_near_any_road(cx, cz, radius + 4.5):
		return false
	if net.is_in_riverside_channel(cx, cz, radius + 4.0):
		return false
	if net.is_in_park_lake(cx, cz) or net.is_in_botanical_lake(cx, cz):
		return false
	return true

static func _populate_central_ext(root: Node3D, rect: Rect2, seed_val: int, net: CityRoadNetwork, assets: CityAssetFactory, aabb: Array[Dictionary], colliders_circle: Array[Dictionary], veg_buf: Dictionary) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	for gx in range(3):
		for gz in range(3):
			var cx: float = rect.position.x + 42.0 + float(gx) * 82.0 + rng.randf_range(-8.0, 8.0)
			var cz: float = rect.position.y + 42.0 + float(gz) * 82.0 + rng.randf_range(-8.0, 8.0)
			if not _can_place_footprint(net, cx, cz, 15.0):
				continue
			assets.add_skyscraper(root, "Tower_%d_%d" % [gx, gz], cx, cz, rng.randf_range(18.0, 26.0), rng.randf_range(18.0, 24.0), rng.randf_range(34.0, 76.0), rng.randi_range(0, 2), aabb)
	_scatter_trees(net, rect.grow(-10.0), 46, seed_val + 17, veg_buf, colliders_circle, false)

static func _populate_commercial_ext(root: Node3D, rect: Rect2, seed_val: int, net: CityRoadNetwork, assets: CityAssetFactory, aabb: Array[Dictionary], colliders_circle: Array[Dictionary], veg_buf: Dictionary) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	for gx in range(4):
		for gz in range(4):
			var cx: float = rect.position.x + 34.0 + float(gx) * 62.0 + rng.randf_range(-6.0, 6.0)
			var cz: float = rect.position.y + 34.0 + float(gz) * 62.0 + rng.randf_range(-6.0, 6.0)
			if not _can_place_footprint(net, cx, cz, 13.0):
				continue
			var gy: float = net.sample_terrain_height(cx, cz)
			if rng.randf() < 0.35:
				assets.add_skyscraper(root, "CommMid_%d_%d" % [gx, gz], cx, cz, rng.randf_range(16.0, 22.0), rng.randf_range(16.0, 20.0), rng.randf_range(20.0, 38.0), rng.randi_range(0, 2), aabb)
			elif rng.randf() < 0.72:
				assets.add_commercial_building(root, "Shop_%d_%d" % [gx, gz], cx, cz, rng.randf_range(16.0, 22.0), rng.randf_range(12.0, 18.0), rng.randf_range(7.5, 13.5), aabb)
			else:
				assets.add_apartment_block(root, "Loft_%d_%d" % [gx, gz], cx, cz, gy, 18.0, 14.0, rng.randf_range(11.0, 18.0), rng.randf_range(0.0, 1.0) * PI * 0.5, rng.randf() < 0.5, aabb)
	_scatter_trees(net, rect.grow(-10.0), 52, seed_val + 29, veg_buf, colliders_circle, false)

static func _populate_residential_ext(root: Node3D, rect: Rect2, seed_val: int, net: CityRoadNetwork, assets: CityAssetFactory, aabb: Array[Dictionary], colliders_circle: Array[Dictionary], veg_buf: Dictionary) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	for gx in range(5):
		for gz in range(5):
			var cx: float = rect.position.x + 28.0 + float(gx) * 48.0 + rng.randf_range(-5.0, 5.0)
			var cz: float = rect.position.y + 28.0 + float(gz) * 48.0 + rng.randf_range(-5.0, 5.0)
			if not _can_place_footprint(net, cx, cz, 9.5):
				continue
			var gy: float = net.sample_terrain_height(cx, cz)
			if rng.randf() < 0.22:
				assets.add_apartment_block(root, "ResApt_%d_%d" % [gx, gz], cx, cz, gy, 16.0, 11.0, rng.randf_range(9.5, 14.0), float(rng.randi_range(0, 3)) * PI * 0.5, rng.randf() < 0.5, aabb)
			else:
				assets.add_modern_house(root, "ResHome_%d_%d" % [gx, gz], cx, cz, gy, float(rng.randi_range(0, 3)) * PI * 0.5, rng.randf() < 0.5, aabb)
	_scatter_trees(net, rect.grow(-8.0), 78, seed_val + 41, veg_buf, colliders_circle, false)

static func _populate_park_reserve(root: Node3D, rect: Rect2, seed_val: int, net: CityRoadNetwork, assets: CityAssetFactory, aabb: Array[Dictionary], colliders_circle: Array[Dictionary], veg_buf: Dictionary) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	for i in range(2):
		var cx: float = rect.position.x + rng.randf_range(44.0, 212.0)
		var cz: float = rect.position.y + rng.randf_range(44.0, 212.0)
		if _can_place_footprint(net, cx, cz, 11.0):
			assets.add_commercial_building(root, "ParkPav_%d" % i, cx, cz, 12.0, 10.0, 5.0, aabb)
	_scatter_trees(net, rect.grow(-6.0), 120, seed_val + 53, veg_buf, colliders_circle, false)

static func _populate_industrial_clean(root: Node3D, rect: Rect2, seed_val: int, net: CityRoadNetwork, assets: CityAssetFactory, aabb: Array[Dictionary], colliders_circle: Array[Dictionary], veg_buf: Dictionary) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	for gx in range(3):
		for gz in range(3):
			var cx: float = rect.position.x + 44.0 + float(gx) * 80.0 + rng.randf_range(-6.0, 6.0)
			var cz: float = rect.position.y + 44.0 + float(gz) * 80.0 + rng.randf_range(-6.0, 6.0)
			if not _can_place_footprint(net, cx, cz, 19.0):
				continue
			var gy: float = net.sample_terrain_height(cx, cz)
			assets.add_warehouse_clean(root, "Logistics_%d_%d" % [gx, gz], cx, cz, gy, rng.randf_range(24.0, 34.0), rng.randf_range(16.0, 24.0), rng.randf_range(9.0, 13.5), float(rng.randi_range(0, 1)) * PI * 0.5, aabb)
	_scatter_trees(net, rect.grow(-10.0), 42, seed_val + 67, veg_buf, colliders_circle, false)

static func _populate_countryside(root: Node3D, rect: Rect2, seed_val: int, net: CityRoadNetwork, assets: CityAssetFactory, aabb: Array[Dictionary], colliders_circle: Array[Dictionary], veg_buf: Dictionary) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	for i in range(4):
		var cx: float = rect.position.x + rng.randf_range(34.0, 222.0)
		var cz: float = rect.position.y + rng.randf_range(34.0, 222.0)
		if not _can_place_footprint(net, cx, cz, 13.5):
			continue
		var gy: float = net.sample_terrain_height(cx, cz)
		assets.add_rural_farmstead(root, "Farmstead_%d" % i, cx, cz, gy, rng.randf_range(0.0, TAU), (i % 2 == 0), aabb)
	_scatter_trees(net, rect.grow(-6.0), 75, seed_val + 79, veg_buf, colliders_circle, false)

static func _populate_mountain_touge(root: Node3D, rect: Rect2, seed_val: int, net: CityRoadNetwork, assets: CityAssetFactory, aabb: Array[Dictionary], colliders_circle: Array[Dictionary], veg_buf: Dictionary) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	for i in range(2):
		var cx: float = rect.position.x + rng.randf_range(40.0, 216.0)
		var cz: float = rect.position.y + rng.randf_range(40.0, 216.0)
		if _can_place_footprint(net, cx, cz, 14.0):
			var gy: float = net.sample_terrain_height(cx, cz)
			if gy >= 2.0 and gy <= 20.0:
				assets.add_modern_house(root, "AlpineChalet_%d" % i, cx, cz, gy, rng.randf_range(0.0, TAU), true, aabb)
	_scatter_trees(net, rect.grow(-4.0), 110, seed_val + 97, veg_buf, colliders_circle, true)

# =========================================================================
# BIOME-DRIVEN TREE & UNDERSTORY PLACEMENT (SEAMLESS ACROSS SECTORS!)
# =========================================================================

static func _is_inside_tunnel_corridor(tx: float, tz: float) -> bool:
	# Keep Midtown East Tunnel & Summit Ridge Tunnel portals and roof approach cleanly clear of trees
	if absf(tz - CityRoadNetwork.MIDTOWN_TUNNEL_Z) < 16.0 and tx >= CityRoadNetwork.MIDTOWN_TUNNEL_X0 - 24.0 and tx <= CityRoadNetwork.MIDTOWN_TUNNEL_X1 + 24.0:
		return true
	if absf(tx - CityRoadNetwork.SUMMIT_TUNNEL_X) < 16.0 and tz >= CityRoadNetwork.SUMMIT_TUNNEL_Z0 - 28.0 and tz <= CityRoadNetwork.SUMMIT_TUNNEL_Z1 + 28.0:
		return true
	return false

static func _is_valid_vegetation_spot(net: CityRoadNetwork, tx: float, tz: float, road_margin: float, water_margin: float) -> bool:
	if net.sample_surface_type(tx, tz) != "grass":
		return false
	if Vector2(tx, tz).distance_to(CityRoadNetwork.ROUNDABOUT_CENTER) < CityRoadNetwork.ROUNDABOUT_OUTER_R + road_margin:
		return false
	if Vector2(tx, tz).distance_to(CityRoadNetwork.EAST_ROUNDABOUT_CENTER) < CityRoadNetwork.EAST_ROUNDABOUT_OUTER_R + road_margin:
		return false
	if net.is_point_near_any_road(tx, tz, road_margin):
		return false
	if net.distance_to_water_edge(tx, tz) < water_margin:
		return false
	if _is_inside_tunnel_corridor(tx, tz):
		return false
	return true

static func _pick_species_for_biome(biome: Dictionary, h_roll: float, prefer_pines: bool) -> int:
	var elev: float = float(biome["elevation"])
	var mtn_t: float = float(biome["mountain_t"])
	var near_w: float = float(biome["near_water"])
	var moist: float = float(biome["moisture"])
	if prefer_pines or elev > 12.0 or mtn_t > 0.35:
		if h_roll < 0.56:
			return NaturalTreeFactory.Species.PINE
		if h_roll < 0.80:
			return NaturalTreeFactory.Species.CEDAR
		if h_roll < 0.93:
			return NaturalTreeFactory.Species.BIRCH
		return NaturalTreeFactory.Species.OAK
	if near_w > 0.25 or moist > 0.62:
		if h_roll < 0.36:
			return NaturalTreeFactory.Species.BIRCH
		if h_roll < 0.68:
			return NaturalTreeFactory.Species.OAK
		if h_roll < 0.88:
			return NaturalTreeFactory.Species.MAPLE
		return NaturalTreeFactory.Species.CEDAR
	# Rolling green countryside & parks
	if h_roll < 0.38:
		return NaturalTreeFactory.Species.OAK
	if h_roll < 0.62:
		return NaturalTreeFactory.Species.MAPLE
	if h_roll < 0.78:
		return NaturalTreeFactory.Species.BIRCH
	if h_roll < 0.90:
		return NaturalTreeFactory.Species.PINE
	return NaturalTreeFactory.Species.CEDAR

static func _tree_instance_color(species: int, h_var: float, moisture: float) -> Color:
	# ALWAYS keep alpha = 1.0 so vertex sway weight COLOR.a is preserved in foliage shader!
	var lum: float = lerpf(0.84, 1.12, h_var)
	if species == NaturalTreeFactory.Species.MAPLE and h_var > 0.66:
		# Subtle sunlit olive-gold tip variation
		return Color(minf(1.16, 1.06 * lum), minf(1.06, 0.96 * lum), 0.76 * lum, 1.0)
	if species == NaturalTreeFactory.Species.PINE or species == NaturalTreeFactory.Species.CEDAR:
		return Color(0.88 * lum, lerpf(0.92, 1.04, moisture) * lum, 0.92 * lum, 1.0)
	return Color(lerpf(0.92, 1.04, 1.0 - moisture) * lum, lerpf(0.96, 1.08, moisture) * lum, 0.88 * lum, 1.0)

static func _append_tree(net: CityRoadNetwork, tx: float, tz: float, species: int, sc: float, yaw: float, lean_x: float, lean_z: float, col: Color, veg_buf: Dictionary, colliders_circle: Array[Dictionary], register_collider: bool = true) -> void:
	var ty_raw: float = net.sample_terrain_height(tx, tz)
	if ty_raw < -0.20:
		return
	var n: Vector3 = net.sample_terrain_normal(tx, tz, 2.5)
	var slope: float = clampf(1.0 - n.y, 0.0, 1.0)
	# Seat trunk firmly into slopes so uphill/downhill sides NEVER float!
	var root_sink: float = 0.16 + slope * 1.15
	var ty: float = ty_raw - root_sink
	var basis: Basis = Basis.from_euler(Vector3(lean_x, yaw, lean_z)).scaled(Vector3(sc, sc * lerpf(0.92, 1.12, absf(sin(yaw * 3.0))), sc))
	var xf := Transform3D(basis, Vector3(tx, ty, tz))
	var trees_all: Array = veg_buf["trees"] as Array
	var sp_arr: Array = trees_all[species] as Array
	sp_arr.append({"xf": xf, "col": col})
	if register_collider and sc >= 0.92:
		colliders_circle.append({"x": tx, "z": tz, "r": 0.36 * sc, "y_min": ty_raw - 0.5, "y_max": ty_raw + 3.4})

static func _scatter_trees(net: CityRoadNetwork, area: Rect2, count: int, seed_val: int, veg_buf: Dictionary, colliders_circle: Array[Dictionary], prefer_pines: bool = false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for _i in range(count):
		var tx: float = rng.randf_range(area.position.x, area.end.x)
		var tz: float = rng.randf_range(area.position.y, area.end.y)
		if not _is_valid_vegetation_spot(net, tx, tz, 5.2, 1.9):
			continue
		var biome: Dictionary = net.sample_biome_info(tx, tz)
		if float(biome["rockiness"]) > 0.72:
			continue
		var species: int = _pick_species_for_biome(biome, rng.randf(), prefer_pines)
		var sc: float = rng.randf_range(0.84, 1.44)
		var col: Color = _tree_instance_color(species, rng.randf(), float(biome["moisture"]))
		_append_tree(net, tx, tz, species, sc, rng.randf_range(0.0, TAU), rng.randf_range(-0.045, 0.045), rng.randf_range(-0.045, 0.045), col, veg_buf, colliders_circle)

static func _scatter_continuous_biome_ecosystem(rect: Rect2, d_type: int, net: CityRoadNetwork, veg_buf: Dictionary, colliders_circle: Array[Dictionary]) -> void:
	## World-space deterministic jittered scatter (keyed to world cell index, NOT sector coord!)
	## so forests, shrubs, ferns, meadows, wildflowers, and rocky outcrops transition seamlessly.
	var is_dense_urban: bool = (d_type == CityRoadNetwork.DistrictType.CENTRAL or d_type == CityRoadNetwork.DistrictType.COMMERCIAL or d_type == CityRoadNetwork.DistrictType.INDUSTRIAL)
	var bush_arr: Array = veg_buf["bushes"] as Array
	var fern_arr: Array = veg_buf["ferns"] as Array
	var grass_arr: Array = veg_buf["grass"] as Array
	var flower_arr: Array = veg_buf["flowers"] as Array
	var rock_arr: Array = veg_buf["boulders"] as Array
	var outcrop_arr: Array = veg_buf["outcrops"] as Array
	var log_arr: Array = veg_buf["logs"] as Array
	var litter_arr: Array = veg_buf["litter"] as Array

	# 1. Organic grove trees, bushes, fallen logs & forest-floor litter (22 m world grid)
	var tree_cell: float = 24.0 if is_dense_urban else 18.0
	var cx0: int = int(floor(rect.position.x / tree_cell))
	var cx1: int = int(floor((rect.end.x - 0.01) / tree_cell))
	var cz0: int = int(floor(rect.position.y / tree_cell))
	var cz1: int = int(floor((rect.end.y - 0.01) / tree_cell))
	for iz in range(cz0, cz1 + 1):
		for ix in range(cx0, cx1 + 1):
			var jx: float = (NaturalNoise.hash_2d(ix, iz, 4101) - 0.5) * tree_cell * 0.85
			var jz: float = (NaturalNoise.hash_2d(ix, iz, 4201) - 0.5) * tree_cell * 0.85
			var wx: float = (float(ix) + 0.5) * tree_cell + jx
			var wz: float = (float(iz) + 0.5) * tree_cell + jz
			if not rect.has_point(Vector2(wx, wz)):
				continue
			var r_roll: float = NaturalNoise.hash_2d(ix, iz, 4301)
			var biome: Dictionary = net.sample_biome_info(wx, wz)
			var f_den: float = float(biome["forest_density"])
			var rock_k: float = float(biome["rockiness"])
			var near_w: float = float(biome["near_water"])
			var moist: float = float(biome["moisture"])
			var ty_raw: float = float(biome["elevation"])
			if ty_raw < -0.25:
				continue

			# Extra natural forest-edge trees across non-urban terrain
			var extra_tree_prob: float = f_den * (0.14 if is_dense_urban else 0.42)
			if r_roll < extra_tree_prob and rock_k < 0.68 and _is_valid_vegetation_spot(net, wx, wz, 5.5, 2.2):
				var sp: int = _pick_species_for_biome(biome, NaturalNoise.hash_2d(ix, iz, 4401), float(biome["mountain_t"]) > 0.35)
				var sc: float = lerpf(0.78, 1.48, NaturalNoise.hash_2d(ix, iz, 4501))
				var col: Color = _tree_instance_color(sp, NaturalNoise.hash_2d(ix, iz, 4601), moist)
				var yaw: float = NaturalNoise.hash_2d(ix, iz, 4701) * TAU
				_append_tree(net, wx, wz, sp, sc, yaw, (NaturalNoise.hash_2d(ix, iz, 4751) - 0.5) * 0.08, (NaturalNoise.hash_2d(ix, iz, 4761) - 0.5) * 0.08, col, veg_buf, colliders_circle)
				# Forest-floor leaf litter & moss patch beneath canopy
				if NaturalNoise.hash_2d(ix, iz, 4801) < 0.72:
					var l_sc: float = lerpf(0.9, 1.65, NaturalNoise.hash_2d(ix, iz, 4851))
					litter_arr.append({"xf": Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(l_sc, 1.0, l_sc)), Vector3(wx, ty_raw + 0.01, wz)), "col": Color(0.92, 0.96, 0.88, 1.0)})

			# Rocks & outcrops on rocky slopes, mountain passes & riverbanks
			var rock_prob: float = maxf(rock_k * 0.44, near_w * 0.24)
			if NaturalNoise.hash_2d(ix, iz, 5101) < rock_prob and _is_valid_vegetation_spot(net, wx, wz, 4.4, 0.6):
				var yaw_r: float = NaturalNoise.hash_2d(ix, iz, 5201) * TAU
				var is_outcrop: bool = rock_k > 0.52 and NaturalNoise.hash_2d(ix, iz, 5251) < 0.42
				var r_sc: float = lerpf(0.75, 1.55, NaturalNoise.hash_2d(ix, iz, 5301))
				var r_tint: float = lerpf(0.84, 1.12, NaturalNoise.hash_2d(ix, iz, 5351))
				var xf_r := Transform3D(Basis.from_euler(Vector3((NaturalNoise.hash_2d(ix, iz, 5371) - 0.5) * 0.2, yaw_r, (NaturalNoise.hash_2d(ix, iz, 5381) - 0.5) * 0.2)).scaled(Vector3(r_sc, r_sc * lerpf(0.72, 1.18, NaturalNoise.hash_2d(ix, iz, 5391)), r_sc)), Vector3(wx, ty_raw - 0.18 * r_sc, wz))
				if is_outcrop:
					outcrop_arr.append({"xf": xf_r, "col": Color(r_tint, r_tint, r_tint * 0.97, 1.0)})
					colliders_circle.append({"x": wx, "z": wz, "r": 1.6 * r_sc, "y_min": ty_raw - 0.5, "y_max": ty_raw + 3.2})
				else:
					rock_arr.append({"xf": xf_r, "col": Color(r_tint, r_tint, r_tint * 0.97, 1.0)})
					if r_sc > 0.95:
						colliders_circle.append({"x": wx, "z": wz, "r": 0.85 * r_sc, "y_min": ty_raw - 0.5, "y_max": ty_raw + 2.2})

			# Fallen mossy logs inside forest interiors
			if not is_dense_urban and f_den > 0.46 and NaturalNoise.hash_2d(ix, iz, 5401) < 0.085 and _is_valid_vegetation_spot(net, wx, wz, 5.2, 2.2):
				var yaw_l: float = NaturalNoise.hash_2d(ix, iz, 5451) * TAU
				var lsc: float = lerpf(0.85, 1.35, NaturalNoise.hash_2d(ix, iz, 5481))
				log_arr.append({"xf": Transform3D(Basis(Vector3.UP, yaw_l).scaled(Vector3(lsc, lsc, lsc)), Vector3(wx, ty_raw - 0.08, wz)), "col": Color(0.88, 0.94, 0.84, 1.0)})

	# 2. Dense Understory: Bushes, Ferns, Grass Tufts & Wildflowers (13 m world grid)
	var u_cell: float = 18.0 if is_dense_urban else 12.5
	var ux0: int = int(floor(rect.position.x / u_cell))
	var ux1: int = int(floor((rect.end.x - 0.01) / u_cell))
	var uz0: int = int(floor(rect.position.y / u_cell))
	var uz1: int = int(floor((rect.end.y - 0.01) / u_cell))
	for iz in range(uz0, uz1 + 1):
		for ix in range(ux0, ux1 + 1):
			var jx: float = (NaturalNoise.hash_2d(ix, iz, 6101) - 0.5) * u_cell * 0.90
			var jz: float = (NaturalNoise.hash_2d(ix, iz, 6201) - 0.5) * u_cell * 0.90
			var wx: float = (float(ix) + 0.5) * u_cell + jx
			var wz: float = (float(iz) + 0.5) * u_cell + jz
			if not rect.has_point(Vector2(wx, wz)):
				continue
			if not _is_valid_vegetation_spot(net, wx, wz, 2.7, 0.8):
				continue
			var biome: Dictionary = net.sample_biome_info(wx, wz)
			var ty_raw: float = float(biome["elevation"])
			if ty_raw < -0.25 or float(biome["rockiness"]) > 0.78:
				continue
			var f_den: float = float(biome["forest_density"])
			var meadow: float = float(biome["meadow_factor"])
			var near_w: float = float(biome["near_water"])
			var moist: float = float(biome["moisture"])
			var pick: float = NaturalNoise.hash_2d(ix, iz, 6301)
			var yaw_u: float = NaturalNoise.hash_2d(ix, iz, 6401) * TAU
			var tint: float = lerpf(0.86, 1.12, NaturalNoise.hash_2d(ix, iz, 6501))
			var col_u := Color(tint * lerpf(0.95, 1.04, 1.0 - moist), tint * lerpf(0.96, 1.08, moist), tint * 0.90, 1.0)

			# Leafy bushes along forest edges, parks, roadsides & riverbanks
			if pick < clampf(f_den * 0.45 + near_w * 0.28, 0.08, 0.58) and not net.is_point_near_any_road(wx, wz, 3.8):
				var bsc: float = lerpf(0.75, 1.48, NaturalNoise.hash_2d(ix, iz, 6601))
				bush_arr.append({"xf": Transform3D(Basis(Vector3.UP, yaw_u).scaled(Vector3(bsc, bsc * lerpf(0.82, 1.15, NaturalNoise.hash_2d(ix, iz, 6611)), bsc)), Vector3(wx, ty_raw - 0.06, wz)), "col": col_u})
			# Lush ferns under canopies & near damp water edges
			if NaturalNoise.hash_2d(ix, iz, 6701) < clampf(f_den * 0.55 + near_w * 0.45, 0.0, 0.68):
				var fsc: float = lerpf(0.75, 1.38, NaturalNoise.hash_2d(ix, iz, 6711))
				fern_arr.append({"xf": Transform3D(Basis(Vector3.UP, yaw_u + 1.1).scaled(Vector3(fsc, fsc, fsc)), Vector3(wx + 0.6, ty_raw - 0.03, wz - 0.5)), "col": col_u})
			# Grass tufts across meadows, parks, hills & roadsides
			if NaturalNoise.hash_2d(ix, iz, 6801) < (0.48 if is_dense_urban else 0.88):
				var gsc: float = lerpf(0.82, 1.45, NaturalNoise.hash_2d(ix, iz, 6811))
				grass_arr.append({"xf": Transform3D(Basis(Vector3.UP, yaw_u + 2.3).scaled(Vector3(gsc, gsc, gsc)), Vector3(wx - 0.7, ty_raw - 0.02, wz + 0.6)), "col": col_u})
			# Wildflower patches in sunlit meadows, parks & countryside
			if not is_dense_urban and meadow > 0.24 and NaturalNoise.hash_2d(ix, iz, 6901) < meadow * 0.62:
				var flsc: float = lerpf(0.78, 1.28, NaturalNoise.hash_2d(ix, iz, 6911))
				flower_arr.append({"xf": Transform3D(Basis(Vector3.UP, yaw_u + 0.7).scaled(Vector3(flsc, flsc, flsc)), Vector3(wx + 0.9, ty_raw - 0.02, wz + 0.9)), "col": Color(1.0, 1.0, 1.0, 1.0)})

# =========================================================================
# MULTIMESH EMITTERS (3-TIER TREE LOD + UNDERSTORY VISIBILITY RANGES)
# =========================================================================

static func _emit_vegetation_multimeshes(parent: Node3D, coord: Vector2i, assets: CityAssetFactory, veg_buf: Dictionary) -> void:
	var tag: String = "%d_%d" % [coord.x, coord.y]
	var trees_all: Array = veg_buf["trees"] as Array

	if assets.tree_factory != null:
		for sp in range(NaturalTreeFactory.SPECIES_COUNT):
			var items: Array = trees_all[sp] as Array
			if items.is_empty():
				continue
			var sp_name: String = NaturalTreeFactory.SPECIES_NAMES[sp]
			# LOD0: High-detail branching + dense leaf sprays (close-up hero shadows ON)
			_spawn_multimesh_colored(parent, "Tree_%s_L0_%s" % [sp_name, tag], assets.tree_factory.get_mesh(sp, 0), items, 0.0, 102.0, true)
			# LOD1: Mid-distance branching + fuller cards
			_spawn_multimesh_colored(parent, "Tree_%s_L1_%s" % [sp_name, tag], assets.tree_factory.get_mesh(sp, 1), items, 90.0, 226.0, false)
			# LOD2: Distant organic crossed-card crown cluster (no abrupt pop-in, no cones!)
			_spawn_multimesh_colored(parent, "Tree_%s_L2_%s" % [sp_name, tag], assets.tree_factory.get_mesh(sp, 2), items, 212.0, 460.0, false)

	if assets.veg_factory != null:
		_spawn_multimesh_colored(parent, "Bushes_%s" % tag, assets.veg_factory.bush_mesh, veg_buf["bushes"] as Array, 0.0, 140.0, false)
		_spawn_multimesh_colored(parent, "Ferns_%s" % tag, assets.veg_factory.fern_mesh, veg_buf["ferns"] as Array, 0.0, 88.0, false)
		_spawn_multimesh_colored(parent, "GrassTufts_%s" % tag, assets.veg_factory.grass_tuft_mesh, veg_buf["grass"] as Array, 0.0, 76.0, false)
		_spawn_multimesh_colored(parent, "Wildflowers_%s" % tag, assets.veg_factory.wildflower_mesh, veg_buf["flowers"] as Array, 0.0, 68.0, false)
		_spawn_multimesh_colored(parent, "Boulders_%s" % tag, assets.veg_factory.rock_boulder_mesh, veg_buf["boulders"] as Array, 0.0, 225.0, false)
		_spawn_multimesh_colored(parent, "RockOutcrops_%s" % tag, assets.veg_factory.rock_outcrop_mesh, veg_buf["outcrops"] as Array, 0.0, 320.0, false)
		_spawn_multimesh_colored(parent, "FallenLogs_%s" % tag, assets.veg_factory.fallen_log_mesh, veg_buf["logs"] as Array, 0.0, 110.0, false)
		_spawn_multimesh_colored(parent, "ForestLitter_%s" % tag, assets.veg_factory.forest_litter_mesh, veg_buf["litter"] as Array, 0.0, 96.0, false)

static func _spawn_multimesh_colored(parent: Node3D, mname: String, mesh: Mesh, items: Array, vis_begin: float, vis_end: float, cast_shadows: bool) -> void:
	if mesh == null or items.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in range(items.size()):
		var entry: Dictionary = items[i] as Dictionary
		mm.set_instance_transform(i, entry["xf"] as Transform3D)
		mm.set_instance_color(i, entry["col"] as Color)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = mname
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_begin = vis_begin
	mmi.visibility_range_end = vis_end
	parent.add_child(mmi)
