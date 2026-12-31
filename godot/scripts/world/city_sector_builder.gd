class_name CitySectorBuilder
extends RefCounted

## AFTERLANE Phase 3 — Procedural Builder for All 64 Modern City Sectors (256 m x 256 m)
## Preserves Phase 2 sectors (0,0), (1,0), (0,1), (1,1) identically.
## Generates all remaining 60 sectors deterministically by DistrictType:
##   CENTRAL, COMMERCIAL, RESIDENTIAL, PARK, INDUSTRIAL, COUNTRYSIDE, MOUNTAIN
## Includes real 3D tunnels (walls, roof, portals, LED strips), bridges, piers,
## guardrails, lakes, MultiMesh vegetation, and StaticBody3D colliders.

static func build_sector(coord: Vector2i, net: CityRoadNetwork, assets: CityAssetFactory) -> Dictionary:
	var root := Node3D.new()
	root.name = "CitySector_%d_%d" % [coord.x, coord.y]
	var rect: Rect2 = CityRoadNetwork.sector_rect(coord)
	var colliders_aabb: Array[Dictionary] = []
	var colliders_circle: Array[Dictionary] = []
	var d_info: Dictionary = net.get_district_info(coord)
	var district_name: String = str(d_info.get("name", "Afterlane Sector"))
	var d_type: int = int(d_info.get("type", CityRoadNetwork.DistrictType.COUNTRYSIDE))

	# 1. Seamless terrain mesh + real ConcavePolygonShape3D ground collider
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

	# 5. Water bodies (Central Park Lake, Riverside Channel, Botanical Park Lake)
	_build_sector_water(root, coord, rect, net, assets)

	# 6. District Architecture & Landscaped Props
	var tb: Array[Transform3D] = []
	var tt: Array[Transform3D] = []
	var sh: Array[Transform3D] = []

	if coord == Vector2i(0, 0):
		_populate_central_park_civic(root, net, assets, colliders_aabb, colliders_circle, tb, tt, sh)
	elif coord == Vector2i(1, 0):
		_populate_midtown_skyline(root, net, assets, colliders_aabb, tb, tt, sh)
	elif coord == Vector2i(0, 1):
		_populate_greenview_residential(root, net, assets, colliders_aabb, tb, tt, sh)
	elif coord == Vector2i(1, 1):
		_populate_riverside_harbor(root, net, assets, colliders_aabb, tb, tt, sh)
	else:
		var seed_val: int = (coord.x * 73856093) ^ (coord.y * 19349663) ^ 0x5A3B
		match d_type:
			CityRoadNetwork.DistrictType.CENTRAL:
				_populate_central_ext(root, rect, seed_val, net, assets, colliders_aabb, tb, tt, sh)
			CityRoadNetwork.DistrictType.COMMERCIAL:
				_populate_commercial_ext(root, rect, seed_val, net, assets, colliders_aabb, tb, tt, sh)
			CityRoadNetwork.DistrictType.RESIDENTIAL:
				_populate_residential_ext(root, rect, seed_val, net, assets, colliders_aabb, tb, tt, sh)
			CityRoadNetwork.DistrictType.PARK:
				_populate_park_reserve(root, rect, seed_val, net, assets, colliders_aabb, tb, tt, sh)
			CityRoadNetwork.DistrictType.INDUSTRIAL:
				_populate_industrial_clean(root, rect, seed_val, net, assets, colliders_aabb, tb, tt, sh)
			CityRoadNetwork.DistrictType.COUNTRYSIDE:
				_populate_countryside(root, rect, seed_val, net, assets, colliders_aabb, tb, tt, sh)
			CityRoadNetwork.DistrictType.MOUNTAIN:
				_populate_mountain_touge(root, rect, seed_val, net, assets, colliders_aabb, tb, tt, sh)

	# 7. Batch foliage into MultiMeshInstance3D (minimal draw calls on Adreno 612)
	_spawn_multimesh(root, "TreesBroad_%d_%d" % [coord.x, coord.y], assets.tree_mesh_broad, tb, 235.0)
	_spawn_multimesh(root, "TreesTall_%d_%d" % [coord.x, coord.y], assets.tree_mesh_tall, tt, 260.0)
	_spawn_multimesh(root, "Shrubs_%d_%d" % [coord.x, coord.y], assets.shrub_mesh, sh, 130.0)

	return {
		"coord": coord,
		"district_name": district_name,
		"district_type": d_type,
		"root": root,
		"colliders_aabb": colliders_aabb,
		"colliders_circle": colliders_circle
	}

static func _build_sector_terrain(parent: Node3D, rect: Rect2, net: CityRoadNetwork, assets: CityAssetFactory) -> void:
	const RES: int = 24
	var x0: float = rect.position.x
	var z0: float = rect.position.y
	var step: float = rect.size.x / float(RES)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var h_grid: Array = []
	for rz in range(RES + 1):
		var row: Array = []
		var wz: float = z0 + float(rz) * step
		for rx in range(RES + 1):
			var wx: float = x0 + float(rx) * step
			row.append(net.sample_terrain_height(wx, wz))
		h_grid.append(row)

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

			var c00: Color = _terrain_col(wx0, wz0, p00.y)
			var c10: Color = _terrain_col(wx1, wz0, p10.y)
			var c01: Color = _terrain_col(wx0, wz1, p01.y)
			var c11: Color = _terrain_col(wx1, wz1, p11.y)

			st.set_color(c00); st.add_vertex(p00)
			st.set_color(c10); st.add_vertex(p10)
			st.set_color(c11); st.add_vertex(p11)

			st.set_color(c00); st.add_vertex(p00)
			st.set_color(c11); st.add_vertex(p11)
			st.set_color(c01); st.add_vertex(p01)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "SectorTerrain"
	mi.mesh = st.commit()
	mi.material_override = assets.mat_grass
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.create_trimesh_collision()

static func _terrain_col(wx: float, wz: float, y: float) -> Color:
	if y < -0.55:
		return Color(0.24, 0.34, 0.28)
	if y > 18.0:
		var rock_t: float = clampf((y - 18.0) / 14.0, 0.0, 1.0)
		return Color(0.18, 0.39, 0.17).lerp(Color(0.42, 0.44, 0.40), rock_t)
	if CityRoadNetwork.PARK_RECT.has_point(Vector2(wx, wz)) or CityRoadNetwork.BOTANICAL_PARK_RECT.has_point(Vector2(wx, wz)) or CityRoadNetwork.MEADOW_PARK_RECT.has_point(Vector2(wx, wz)):
		var wave: float = 0.5 + 0.5 * sin(wx * 0.07) * cos(wz * 0.07)
		return Color(0.19, 0.49, 0.18).lerp(Color(0.27, 0.58, 0.23), wave)
	var macro: float = 0.5 + 0.5 * sin(wx * 0.032 + 0.6) * cos(wz * 0.030 - 0.3)
	return Color(0.21, 0.44, 0.18).lerp(Color(0.30, 0.54, 0.22), macro)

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

		# Asphalt road deck + real StaticBody3D collision slab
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

		# Sidewalks / curbs (omit thick curb inside rural tunnels)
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

		# Center median or yellow lane stripe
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

		# White shoulder lines
		for side in [-1.0, 1.0]:
			var ed_m := BoxMesh.new()
			ed_m.size = Vector3(0.14, 0.02, total_len)
			var ed_mi := MeshInstance3D.new()
			ed_mi.mesh = ed_m
			ed_mi.material_override = assets.mat_lane_white
			ed_mi.position = Vector3(side * (w * 0.5 - 0.35), 0.015, 0.0)
			ed_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			seg_node.add_child(ed_mi)

		# Tunnel structure (walls, vaulted concrete roof, portals, overhead lights)
		if is_tunnel:
			assets.add_tunnel_structure(road_root, seg_node, w, float(seg.get("tunnel_clearance_h", 6.4)), total_len, colliders_aabb, ab)
		elif has_guardrail:
			assets.add_guardrail_span(seg_node, w, total_len, is_bridge, colliders_aabb, ab)

		# Concrete support piers under elevated bridges & overpasses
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

		# Streetlights spaced cleanly along wide non-tunnel, non-rural roads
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
	colliders_circle.append({"x": c.x, "z": c.y, "r": inner_r})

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

static func _build_sector_water(parent: Node3D, coord: Vector2i, rect: Rect2, net: CityRoadNetwork, assets: CityAssetFactory) -> void:
	if coord == Vector2i(0, 0):
		var lake_m := CylinderMesh.new()
		lake_m.top_radius = 1.0; lake_m.bottom_radius = 1.0; lake_m.height = 0.06; lake_m.radial_segments = 24
		var lake_mi := MeshInstance3D.new()
		lake_mi.name = "CentralParkLake"; lake_mi.mesh = lake_m; lake_mi.material_override = assets.mat_water
		lake_mi.position = Vector3(CityRoadNetwork.PARK_LAKE_CENTER.x, -0.52, CityRoadNetwork.PARK_LAKE_CENTER.y)
		lake_mi.scale = Vector3(CityRoadNetwork.PARK_LAKE_RX + 4.0, 1.0, CityRoadNetwork.PARK_LAKE_RZ + 4.0)
		lake_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(lake_mi)
	elif coord == Vector2i(1, 1):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var steps: int = 24
		var z0: float = rect.position.y
		var dz: float = rect.size.y / float(steps)
		for i in range(steps):
			var za: float = z0 + float(i) * dz
			var zb: float = za + dz
			var xa: float = net.river_center_x(za)
			var xb: float = net.river_center_x(zb)
			var wa: float = net.river_half_width(za) + 6.0
			var wb: float = net.river_half_width(zb) + 6.0
			var p0 := Vector3(xa - wa, CityRoadNetwork.WATER_LEVEL_Y, za)
			var p1 := Vector3(xa + wa, CityRoadNetwork.WATER_LEVEL_Y, za)
			var p2 := Vector3(xb + wb, CityRoadNetwork.WATER_LEVEL_Y, zb)
			var p3 := Vector3(xb - wb, CityRoadNetwork.WATER_LEVEL_Y, zb)
			st.add_vertex(p0); st.add_vertex(p1); st.add_vertex(p2)
			st.add_vertex(p0); st.add_vertex(p2); st.add_vertex(p3)
		st.generate_normals()
		var wm := MeshInstance3D.new()
		wm.name = "RiversideChannelWater"; wm.mesh = st.commit(); wm.material_override = assets.mat_water
		wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(wm)
	elif coord == Vector2i(4, 0) or coord == Vector2i(5, 0):
		var bl_m := CylinderMesh.new()
		bl_m.top_radius = 1.0; bl_m.bottom_radius = 1.0; bl_m.height = 0.08; bl_m.radial_segments = 28
		var bl_mi := MeshInstance3D.new()
		bl_mi.name = "BotanicalParkLake"; bl_mi.mesh = bl_m; bl_mi.material_override = assets.mat_water
		bl_mi.position = Vector3(CityRoadNetwork.BOTANICAL_LAKE_CENTER.x, -0.58, CityRoadNetwork.BOTANICAL_LAKE_CENTER.y)
		bl_mi.scale = Vector3(CityRoadNetwork.BOTANICAL_LAKE_RX + 6.0, 1.0, CityRoadNetwork.BOTANICAL_LAKE_RZ + 6.0)
		bl_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(bl_mi)

# =========================================================================
# PRESERVED PHASE 2 SECTOR BUILDERS — (0,0), (1,0), (0,1), (1,1)
# =========================================================================

static func _populate_central_park_civic(root: Node3D, net: CityRoadNetwork, assets: CityAssetFactory, colliders_aabb: Array[Dictionary], _colliders_circle: Array[Dictionary], tb: Array[Transform3D], tt: Array[Transform3D], sh: Array[Transform3D]) -> void:
	assets.add_skyscraper(root, "CivicTowerNorth", 232.0, 82.0, 22.0, 20.0, 42.0, 0, colliders_aabb)
	assets.add_commercial_building(root, "CivicGalleryWest", 20.0, 90.0, 16.0, 26.0, 11.0, colliders_aabb)
	assets.add_commercial_building(root, "CivicLibrarySouth", 232.0, 178.0, 22.0, 18.0, 14.0, colliders_aabb)
	assets.add_skyscraper(root, "EmeraldHeightsNW", 118.0, 20.0, 20.0, 16.0, 32.0, 1, colliders_aabb)
	assets.add_commercial_building(root, "ParkPavilion", 142.0, 108.0, 11.0, 11.0, 4.8, colliders_aabb)
	assets.add_traffic_sign(root, Vector3(156.0, 0.0, 213.5), -PI * 0.5, assets.mat_sign_green)
	assets.add_traffic_sign(root, Vector3(184.0, 0.0, 152.0), 0.0, assets.mat_sign_blue)
	_scatter_trees(net, Rect2(56.0, 56.0, 120.0, 156.0), 96, 7701, tb, tt, sh)
	_scatter_trees(net, Rect2(8.0, 8.0, 240.0, 240.0), 58, 7702, tb, tt, sh)

static func _populate_midtown_skyline(root: Node3D, net: CityRoadNetwork, assets: CityAssetFactory, colliders_aabb: Array[Dictionary], tb: Array[Transform3D], tt: Array[Transform3D], sh: Array[Transform3D]) -> void:
	assets.add_skyscraper(root, "SkylineOne", 288.0, 88.0, 26.0, 24.0, 68.0, 0, colliders_aabb)
	assets.add_skyscraper(root, "ApexTower", 368.0, 86.0, 28.0, 26.0, 84.0, 1, colliders_aabb)
	assets.add_skyscraper(root, "MidtownPoint", 428.0, 88.0, 24.0, 22.0, 54.0, 2, colliders_aabb)
	assets.add_skyscraper(root, "VerdeExchange", 428.0, 176.0, 24.0, 22.0, 48.0, 0, colliders_aabb)
	assets.add_commercial_building(root, "PlazaMarket", 288.0, 176.0, 22.0, 20.0, 13.0, colliders_aabb)
	assets.add_skyscraper(root, "NorthgateTower", 392.0, 22.0, 26.0, 16.0, 52.0, 1, colliders_aabb)
	assets.add_commercial_building(root, "SkylineRetailEast", 494.0, 152.0, 16.0, 32.0, 15.0, colliders_aabb)
	assets.add_traffic_sign(root, Vector3(310.0, 0.0, 118.0), -PI * 0.5, assets.mat_sign_green)
	assets.add_traffic_sign(root, Vector3(330.0, 0.0, 213.5), -PI * 0.5, assets.mat_sign_blue)
	_scatter_trees(net, Rect2(262.0, 12.0, 242.0, 236.0), 74, 8801, tb, tt, sh)

static func _populate_greenview_residential(root: Node3D, net: CityRoadNetwork, assets: CityAssetFactory, colliders_aabb: Array[Dictionary], tb: Array[Transform3D], tt: Array[Transform3D], sh: Array[Transform3D]) -> void:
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
	_scatter_trees(net, Rect2(10.0, 266.0, 236.0, 236.0), 125, 9901, tb, tt, sh)

static func _populate_riverside_harbor(root: Node3D, net: CityRoadNetwork, assets: CityAssetFactory, colliders_aabb: Array[Dictionary], tb: Array[Transform3D], tt: Array[Transform3D], sh: Array[Transform3D]) -> void:
	assets.add_commercial_building(root, "HarborCafe", 346.0, 294.0, 18.0, 14.0, 7.5, colliders_aabb)
	assets.add_commercial_building(root, "WaterfrontBoutique", 346.0, 408.0, 20.0, 16.0, 9.2, colliders_aabb)
	assets.add_skyscraper(root, "RiversideSuites", 288.0, 294.0, 20.0, 18.0, 26.0, 2, colliders_aabb)
	assets.add_commercial_building(root, "MarinaCommons", 288.0, 412.0, 22.0, 18.0, 10.5, colliders_aabb)
	assets.add_commercial_building(root, "EastBankStudio", 492.0, 378.0, 16.0, 28.0, 12.0, colliders_aabb)
	assets.add_traffic_sign(root, Vector3(346.0, 0.0, 319.0), -PI * 0.5, assets.mat_sign_green)
	assets.add_traffic_sign(root, Vector3(346.0, 0.0, 439.0), -PI * 0.5, assets.mat_sign_blue)
	_scatter_trees(net, Rect2(264.0, 264.0, 240.0, 240.0), 110, 11101, tb, tt, sh)

# =========================================================================
# PHASE 3 DETERMINISTIC DISTRICT GENERATORS — Remaining 60 Sectors
# Every placement validates road/water/tunnel clearance BEFORE spawning!
# =========================================================================

static func _can_place_footprint(net: CityRoadNetwork, cx: float, cz: float, radius: float) -> bool:
	if net.is_point_near_any_road(cx, cz, radius + 4.5):
		return false
	if net.is_in_riverside_channel(cx, cz, radius + 4.0):
		return false
	if net.is_in_park_lake(cx, cz) or net.is_in_botanical_lake(cx, cz):
		return false
	return true

static func _populate_central_ext(root: Node3D, rect: Rect2, seed_val: int, net: CityRoadNetwork, assets: CityAssetFactory, aabb: Array[Dictionary], tb: Array[Transform3D], tt: Array[Transform3D], sh: Array[Transform3D]) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	for gx in range(3):
		for gz in range(3):
			var cx: float = rect.position.x + 42.0 + float(gx) * 82.0 + rng.randf_range(-8.0, 8.0)
			var cz: float = rect.position.y + 42.0 + float(gz) * 82.0 + rng.randf_range(-8.0, 8.0)
			if not _can_place_footprint(net, cx, cz, 15.0):
				continue
			var w: float = rng.randf_range(18.0, 26.0)
			var d: float = rng.randf_range(18.0, 24.0)
			var h: float = rng.randf_range(34.0, 76.0)
			assets.add_skyscraper(root, "Tower_%d_%d" % [gx, gz], cx, cz, w, d, h, rng.randi_range(0, 2), aabb)
	_scatter_trees(net, rect.grow(-10.0), 58, seed_val + 17, tb, tt, sh)

static func _populate_commercial_ext(root: Node3D, rect: Rect2, seed_val: int, net: CityRoadNetwork, assets: CityAssetFactory, aabb: Array[Dictionary], tb: Array[Transform3D], tt: Array[Transform3D], sh: Array[Transform3D]) -> void:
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
	_scatter_trees(net, rect.grow(-10.0), 66, seed_val + 29, tb, tt, sh)

static func _populate_residential_ext(root: Node3D, rect: Rect2, seed_val: int, net: CityRoadNetwork, assets: CityAssetFactory, aabb: Array[Dictionary], tb: Array[Transform3D], tt: Array[Transform3D], sh: Array[Transform3D]) -> void:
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
	_scatter_trees(net, rect.grow(-8.0), 108, seed_val + 41, tb, tt, sh)

static func _populate_park_reserve(root: Node3D, rect: Rect2, seed_val: int, net: CityRoadNetwork, assets: CityAssetFactory, aabb: Array[Dictionary], tb: Array[Transform3D], tt: Array[Transform3D], sh: Array[Transform3D]) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	# Occasional modern park pavilion keeping vast green open lawns intact
	for i in range(2):
		var cx: float = rect.position.x + rng.randf_range(44.0, 212.0)
		var cz: float = rect.position.y + rng.randf_range(44.0, 212.0)
		if _can_place_footprint(net, cx, cz, 11.0):
			assets.add_commercial_building(root, "ParkPav_%d" % i, cx, cz, 12.0, 10.0, 5.0, aabb)
	_scatter_trees(net, rect.grow(-8.0), 175, seed_val + 53, tb, tt, sh)

static func _populate_industrial_clean(root: Node3D, rect: Rect2, seed_val: int, net: CityRoadNetwork, assets: CityAssetFactory, aabb: Array[Dictionary], tb: Array[Transform3D], tt: Array[Transform3D], sh: Array[Transform3D]) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	for gx in range(3):
		for gz in range(3):
			var cx: float = rect.position.x + 44.0 + float(gx) * 80.0 + rng.randf_range(-6.0, 6.0)
			var cz: float = rect.position.y + 44.0 + float(gz) * 80.0 + rng.randf_range(-6.0, 6.0)
			if not _can_place_footprint(net, cx, cz, 19.0):
				continue
			var gy: float = net.sample_terrain_height(cx, cz)
			assets.add_warehouse_clean(root, "Logistics_%d_%d" % [gx, gz], cx, cz, gy, rng.randf_range(24.0, 34.0), rng.randf_range(16.0, 24.0), rng.randf_range(9.0, 13.5), float(rng.randi_range(0, 1)) * PI * 0.5, aabb)
	_scatter_trees(net, rect.grow(-10.0), 54, seed_val + 67, tb, tt, sh)

static func _populate_countryside(root: Node3D, rect: Rect2, seed_val: int, net: CityRoadNetwork, assets: CityAssetFactory, aabb: Array[Dictionary], tb: Array[Transform3D], tt: Array[Transform3D], sh: Array[Transform3D]) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	for i in range(4):
		var cx: float = rect.position.x + rng.randf_range(34.0, 222.0)
		var cz: float = rect.position.y + rng.randf_range(34.0, 222.0)
		if not _can_place_footprint(net, cx, cz, 13.5):
			continue
		var gy: float = net.sample_terrain_height(cx, cz)
		assets.add_rural_farmstead(root, "Farmstead_%d" % i, cx, cz, gy, rng.randf_range(0.0, TAU), (i % 2 == 0), aabb)
	_scatter_trees(net, rect.grow(-8.0), 115, seed_val + 79, tb, tt, sh)

static func _populate_mountain_touge(root: Node3D, rect: Rect2, seed_val: int, net: CityRoadNetwork, assets: CityAssetFactory, aabb: Array[Dictionary], tb: Array[Transform3D], tt: Array[Transform3D], sh: Array[Transform3D]) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_val
	# Occasional alpine overlook lodge / rest station on flatter ledges
	for i in range(2):
		var cx: float = rect.position.x + rng.randf_range(40.0, 216.0)
		var cz: float = rect.position.y + rng.randf_range(40.0, 216.0)
		if _can_place_footprint(net, cx, cz, 14.0):
			var gy: float = net.sample_terrain_height(cx, cz)
			if gy >= 2.0 and gy <= 20.0:
				assets.add_modern_house(root, "AlpineChalet_%d" % i, cx, cz, gy, rng.randf_range(0.0, TAU), true, aabb)
	# Dense tall pine forests across mountain slopes
	_scatter_trees(net, rect.grow(-6.0), 165, seed_val + 97, tb, tt, sh, true)

static func _scatter_trees(net: CityRoadNetwork, area: Rect2, count: int, seed_val: int, tb: Array[Transform3D], tt: Array[Transform3D], sh: Array[Transform3D], prefer_pines: bool = false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for _i in range(count):
		var tx: float = rng.randf_range(area.position.x, area.end.x)
		var tz: float = rng.randf_range(area.position.y, area.end.y)
		var surf: String = net.sample_surface_type(tx, tz)
		if surf != "grass":
			continue
		if Vector2(tx, tz).distance_to(CityRoadNetwork.ROUNDABOUT_CENTER) < CityRoadNetwork.ROUNDABOUT_OUTER_R + 5.0:
			continue
		if Vector2(tx, tz).distance_to(CityRoadNetwork.EAST_ROUNDABOUT_CENTER) < CityRoadNetwork.EAST_ROUNDABOUT_OUTER_R + 5.0:
			continue
		if net.is_point_near_any_road(tx, tz, 4.2):
			continue
		var ty: float = net.sample_terrain_height(tx, tz)
		if ty < -0.25:
			continue
		var sc: float = rng.randf_range(0.84, 1.48)
		var rot: float = rng.randf_range(0.0, TAU)
		var xf := Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(sc, sc, sc)), Vector3(tx, ty, tz))
		var pick: float = rng.randf()
		if prefer_pines:
			if pick < 0.72:
				tt.append(xf)
			elif pick < 0.88:
				tb.append(xf)
			else:
				sh.append(xf)
		else:
			if pick < 0.45:
				tb.append(xf)
			elif pick < 0.78:
				tt.append(xf)
			else:
				sh.append(xf)

static func _spawn_multimesh(parent: Node3D, mname: String, mesh: Mesh, transforms: Array[Transform3D], vis_end: float) -> void:
	if mesh == null or transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = mname
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = vis_end
	parent.add_child(mmi)
