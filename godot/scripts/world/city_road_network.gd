class_name CityRoadNetwork
extends RefCounted

## AFTERLANE Phase 3 — Full 2,048 m x 2,048 m Open-World Road, Bridge, Tunnel & Elevation Network
## Grid: 8 x 8 = 64 sectors, each 256 m x 256 m.
## Preserves Phase 2 sectors (0,0), (1,0), (0,1), (1,1) identically inside [0..512, 0..512].
## Supports all 8 modern green open-world archetypes:
##   CENTRAL, COMMERCIAL, RESIDENTIAL, PARK, INDUSTRIAL, COUNTRYSIDE, MOUNTAIN
##   connected by multi-lane highways, bridges, viaducts, and real 2-level tunnels.
## Includes layered road height queries so tunnels and overpasses never collide in (x, z).

const SECTOR_SIZE: float = 256.0
const GRID_COUNT: int = 8
const WORLD_SIZE: float = SECTOR_SIZE * float(GRID_COUNT) # 2048.0 m
const ACTIVE_MIN_X: float = 0.0
const ACTIVE_MAX_X: float = WORLD_SIZE
const ACTIVE_MIN_Z: float = 0.0
const ACTIVE_MAX_Z: float = WORLD_SIZE

# Safe primary spawn on wide 15 m Grand Parkway facing East toward Midtown skyline.
const SPAWN_POS_XZ: Vector2 = Vector2(128.0, 224.0)
const SPAWN_YAW: float = -PI * 0.5 # Godot -Z forward rotated -90° around Y => +X (East)

const WATER_LEVEL_Y: float = -0.65
const CHANNEL_FLOOR_Y: float = -2.85

# District archetypes (all 64 sectors assigned disjointly)
enum DistrictType {
	CENTRAL = 0,
	COMMERCIAL = 1,
	RESIDENTIAL = 2,
	PARK = 3,
	INDUSTRIAL = 4,
	COUNTRYSIDE = 5,
	MOUNTAIN = 6
}

# Road classes
enum RoadClass {
	HIGHWAY = 0,
	ARTERIAL = 1,
	SECONDARY = 2,
	RESIDENTIAL = 3,
	BRIDGE = 4,
	TUNNEL = 5,
	MOUNTAIN = 6,
	RURAL = 7
}

# Each segment: {id, name, a, b, width, sidewalk_w, road_class, lanes, y_a, y_b,
#                is_bridge, is_tunnel, has_median, has_guardrail, layer, tunnel_clearance_h}
var segments: Array[Dictionary] = []
const SEG_BUCKET_SIZE: float = 64.0
var _seg_buckets: Dictionary = {} # Vector2i -> Array[Dictionary]

# Each roundabout: {id, name, center, outer_r, inner_r, y}
var roundabouts: Array[Dictionary] = []

# Each district: {coord: Vector2i, name: String, type: int, rect: Rect2}
var districts: Array[Dictionary] = []
var _district_lookup: Dictionary = {} # Vector2i -> Dictionary

# Parking & scenic viewpoint pullouts
var parking_zones: Array[Dictionary] = []

# Major park & water landmarks
const PARK_LAKE_CENTER: Vector2 = Vector2(96.0, 108.0)
const PARK_LAKE_RX: float = 28.0
const PARK_LAKE_RZ: float = 20.0
const PARK_RECT: Rect2 = Rect2(60.0, 62.0, 118.0, 146.0)

const BOTANICAL_LAKE_CENTER: Vector2 = Vector2(1240.0, 128.0)
const BOTANICAL_LAKE_RX: float = 68.0
const BOTANICAL_LAKE_RZ: float = 42.0
const BOTANICAL_PARK_RECT: Rect2 = Rect2(1024.0, 0.0, 512.0, 256.0)

const MEADOW_PARK_RECT: Rect2 = Rect2(512.0, 1024.0, 512.0, 256.0)

# Grand Civic Roundabout (preserved)
const ROUNDABOUT_CENTER: Vector2 = Vector2(192.0, 128.0)
const ROUNDABOUT_OUTER_R: float = 23.0
const ROUNDABOUT_INNER_R: float = 10.5

# Secondary East Gateway Roundabout (Botanical Lake / Midtown East)
const EAST_ROUNDABOUT_CENTER: Vector2 = Vector2(896.0, 128.0)
const EAST_ROUNDABOUT_OUTER_R: float = 23.0
const EAST_ROUNDABOUT_INNER_R: float = 10.0

# Key tunnel & ridge centers for analytic terrain shaping
const MIDTOWN_TUNNEL_X0: float = 1052.0
const MIDTOWN_TUNNEL_X1: float = 1244.0
const MIDTOWN_TUNNEL_Z: float = 384.0
const MIDTOWN_TUNNEL_CLEARANCE: float = 6.4

const SUMMIT_TUNNEL_X: float = 1680.0
const SUMMIT_TUNNEL_Z0: float = 896.0
const SUMMIT_TUNNEL_Z1: float = 1120.0
const SUMMIT_TUNNEL_Y: float = 14.0
const SUMMIT_TUNNEL_CLEARANCE: float = 6.4

# Current vehicle elevation reference used by WorldLayout layered queries (keeps DrivableCar untouched)
var _reference_y: float = 0.0

var _curved_loop_pts: PackedVector2Array = PackedVector2Array()
var _touge_pts: Array[Vector3] = [] # (x, y, z)
var _mountain_crest_pts: Array[Vector3] = []

func _init() -> void:
	_build_districts()
	_build_roads()
	_build_segment_buckets()
	_build_roundabouts()
	_build_parking_zones()

func _build_segment_buckets() -> void:
	_seg_buckets.clear()
	const PAD: float = 24.0
	for seg in segments:
		if bool(seg["is_bridge"]) or bool(seg["is_tunnel"]):
			continue
		var a: Vector2 = seg["a"]
		var b: Vector2 = seg["b"]
		var hw: float = float(seg["width"]) * 0.5 + float(seg["sidewalk_w"])
		var pad: float = maxf(PAD, hw + 12.0)
		var min_x: float = minf(a.x, b.x) - pad
		var max_x: float = maxf(a.x, b.x) + pad
		var min_z: float = minf(a.y, b.y) - pad
		var max_z: float = maxf(a.y, b.y) + pad
		var bx0: int = int(floor(min_x / SEG_BUCKET_SIZE))
		var bx1: int = int(floor(max_x / SEG_BUCKET_SIZE))
		var bz0: int = int(floor(min_z / SEG_BUCKET_SIZE))
		var bz1: int = int(floor(max_z / SEG_BUCKET_SIZE))
		for bz in range(bz0, bz1 + 1):
			for bx in range(bx0, bx1 + 1):
				var key := Vector2i(bx, bz)
				if not _seg_buckets.has(key):
					_seg_buckets[key] = []
				(_seg_buckets[key] as Array).append(seg)

func set_reference_elevation(y: float) -> void:
	_reference_y = y

func get_reference_elevation() -> float:
	return _reference_y

func _build_districts() -> void:
	districts.clear()
	_district_lookup.clear()
	for sz in range(GRID_COUNT):
		for sx in range(GRID_COUNT):
			var c := Vector2i(sx, sz)
			var dt: int = _classify_sector(sx, sz)
			var dname: String = _name_for_sector(sx, sz, dt)
			var entry: Dictionary = {
				"coord": c,
				"name": dname,
				"type": dt,
				"rect": sector_rect(c)
			}
			districts.append(entry)
			_district_lookup[c] = entry

func _classify_sector(sx: int, sz: int) -> int:
	# Exact 64-sector disjoint assignment covering all 8 archetypes
	if sx == 0:
		if sz == 0: return DistrictType.CENTRAL
		if sz <= 4: return DistrictType.RESIDENTIAL
		return DistrictType.COUNTRYSIDE
	if sx == 1:
		if sz == 0: return DistrictType.CENTRAL
		if sz <= 2: return DistrictType.COMMERCIAL
		if sz <= 4: return DistrictType.RESIDENTIAL
		return DistrictType.COUNTRYSIDE
	if sx == 2:
		if sz <= 1: return DistrictType.CENTRAL
		if sz == 2: return DistrictType.COMMERCIAL
		if sz == 3: return DistrictType.RESIDENTIAL
		if sz == 4: return DistrictType.PARK
		return DistrictType.COUNTRYSIDE
	if sx == 3:
		if sz <= 1: return DistrictType.COMMERCIAL
		if sz <= 3: return DistrictType.INDUSTRIAL
		if sz == 4: return DistrictType.PARK
		return DistrictType.COUNTRYSIDE
	if sx == 4:
		if sz == 0: return DistrictType.PARK
		if sz == 1: return DistrictType.MOUNTAIN
		if sz <= 3: return DistrictType.INDUSTRIAL
		return DistrictType.COUNTRYSIDE
	if sx == 5:
		if sz == 0: return DistrictType.PARK
		if sz <= 3: return DistrictType.MOUNTAIN
		return DistrictType.COUNTRYSIDE
	# sx == 6 or sx == 7: Full Eastern Mountain & Touge Range
	return DistrictType.MOUNTAIN

func _name_for_sector(sx: int, sz: int, dt: int) -> String:
	# Preserve exact Phase 2 names for (0,0), (1,0), (0,1), (1,1)
	if sx == 0 and sz == 0: return "Central Park & Civic Core"
	if sx == 1 and sz == 0: return "Midtown Skyline District"
	if sx == 0 and sz == 1: return "Greenview Residential Hills"
	if sx == 1 and sz == 1: return "Riverside Commercial Harbor"

	match dt:
		DistrictType.CENTRAL:
			return "Civic Uptown Core" if sz == 0 else "Central Metro Plaza"
		DistrictType.COMMERCIAL:
			if sz == 0: return "North Commerce Quarter"
			if sz == 1: return "East Midtown Exchange"
			if sx == 1: return "Harbor Retail Row"
			return "Southgate Commercial Plaza"
		DistrictType.RESIDENTIAL:
			if sx == 0: return "Westview Estates"
			if sx == 1: return "Oakridge Terraces"
			return "Maple Heights"
		DistrictType.PARK:
			if sz == 0: return "Botanical Lake Park"
			return "Grand Meadow Reserve"
		DistrictType.INDUSTRIAL:
			if sz == 2: return "Horizon Logistics Hub"
			return "CleanTech Freight Park"
		DistrictType.COUNTRYSIDE:
			if sx <= 1: return "West Valley Farmlands"
			if sx <= 3: return "Emerald Plains"
			return "Sunlit Meadow Foothills"
		DistrictType.MOUNTAIN:
			if sx == 4: return "Tunnel Ridge Gateway"
			if sx == 5: return "Pinecrest Touge"
			if sz <= 2: return "North Summit Ridge"
			if sz <= 5: return "Eagle Pass Hairpins"
			return "South Alpine Overlook"
	return "Afterlane Sector"

func get_district_info(coord: Vector2i) -> Dictionary:
	return _district_lookup.get(coord, {}) as Dictionary

func get_district_type(coord: Vector2i) -> int:
	var d: Dictionary = get_district_info(coord)
	return int(d.get("type", DistrictType.COUNTRYSIDE))

func _add_seg(
	id: String,
	road_name: String,
	a: Vector2,
	b: Vector2,
	width: float,
	road_class: int,
	lanes: int,
	sidewalk_w: float = 3.0,
	y_a: float = 0.0,
	y_b: float = 0.0,
	is_bridge: bool = false,
	has_median: bool = false,
	is_tunnel: bool = false,
	layer: int = 0,
	tunnel_clearance_h: float = 6.4,
	has_guardrail: bool = false
) -> void:
	segments.append({
		"id": id,
		"name": road_name,
		"a": a,
		"b": b,
		"width": width,
		"sidewalk_w": sidewalk_w,
		"road_class": road_class,
		"lanes": lanes,
		"y_a": y_a,
		"y_b": y_b,
		"is_bridge": is_bridge,
		"is_tunnel": is_tunnel,
		"has_median": has_median,
		"has_guardrail": has_guardrail or is_bridge,
		"layer": layer,
		"tunnel_clearance_h": tunnel_clearance_h
	})

func _add_chain(prefix: String, road_name: String, pts: Array[Vector2], width: float, road_class: int, lanes: int, sidewalk_w: float, has_median: bool = false, layer: int = 0, has_guardrail: bool = false) -> void:
	for i in range(pts.size() - 1):
		var pa: Vector2 = pts[i]
		var pb: Vector2 = pts[i + 1]
		var ya: float = _road_grade_y(pa, road_class)
		var yb: float = _road_grade_y(pb, road_class)
		_add_seg("%s_%d" % [prefix, i], road_name, pa, pb, width, road_class, lanes, sidewalk_w, ya, yb, false, has_median, false, layer, 6.4, has_guardrail)

func _add_chain_3d(prefix: String, road_name: String, pts: Array[Vector3], width: float, road_class: int, lanes: int, sidewalk_w: float, is_bridge: bool = false, is_tunnel: bool = false, layer: int = 0, has_guardrail: bool = false) -> void:
	for i in range(pts.size() - 1):
		var pa: Vector3 = pts[i]
		var pb: Vector3 = pts[i + 1]
		_add_seg(
			"%s_%d" % [prefix, i],
			road_name,
			Vector2(pa.x, pa.z),
			Vector2(pb.x, pb.z),
			width,
			road_class,
			lanes,
			sidewalk_w,
			pa.y,
			pb.y,
			is_bridge,
			false,
			is_tunnel,
			layer,
			SUMMIT_TUNNEL_CLEARANCE,
			has_guardrail or is_bridge
		)

func _road_grade_y(p: Vector2, _road_class: int) -> float:
	# Smooth elevation profile guaranteed single-valued across ALL road classes so intersecting
	# roads never create vertical step discontinuities.
	if p.x <= 1408.0 and p.y <= 1280.0:
		return 0.0
	# Northview Boulevard East runs flat along the northern perimeter into Hwy 100 East Crest (y=0)
	if absf(p.y - 48.0) < 0.5:
		return 0.0
	# Exact junction anchors matching explicit 3D mountain/perimeter chains
	if absf(p.x - 1680.0) < 0.5 and absf(p.y - 1408.0) < 0.5:
		return 6.2
	if absf(p.x - 1968.0) < 0.5:
		if absf(p.y - 1408.0) < 0.5:
			return 6.5
		if absf(p.y - 1664.0) < 0.5:
			return 2.5
		if absf(p.y - 1968.0) < 0.5:
			return 0.0
	return _compute_base_hill_height(p.x, p.y) * 0.45

func _build_roads() -> void:
	segments.clear()

	# =========================================================================
	# 1. PRESERVED PHASE 2 ROAD NETWORK — Sectors (0,0), (1,0), (0,1), (1,1)
	# =========================================================================
	_add_seg("ew_north_w", "Northview Boulevard", Vector2(48.0, 48.0), Vector2(256.0, 48.0), 12.0, RoadClass.ARTERIAL, 2, 3.2)
	_add_seg("ew_north_e", "Northview Boulevard", Vector2(256.0, 48.0), Vector2(468.0, 48.0), 12.0, RoadClass.ARTERIAL, 2, 3.2)

	_add_seg("ew_park_w", "Park Avenue", Vector2(48.0, 128.0), Vector2(172.0, 128.0), 13.0, RoadClass.ARTERIAL, 4, 3.4, 0.0, 0.0, false, false)
	_add_seg("ew_sky_e", "Skyway Boulevard", Vector2(212.0, 128.0), Vector2(256.0, 128.0), 14.0, RoadClass.ARTERIAL, 4, 3.4, 0.0, 0.0, false, true)
	_add_seg("ew_sky_m", "Skyway Boulevard", Vector2(256.0, 128.0), Vector2(468.0, 128.0), 14.0, RoadClass.ARTERIAL, 4, 3.4, 0.0, 0.0, false, true)

	_add_seg("hwy_west", "Grand Parkway", Vector2(48.0, 224.0), Vector2(228.0, 224.0), 15.0, RoadClass.HIGHWAY, 4, 2.8, 0.0, 0.0, false, true)
	_add_seg("hwy_ramp_w", "Grand Parkway Viaduct", Vector2(228.0, 224.0), Vector2(248.0, 224.0), 15.0, RoadClass.BRIDGE, 4, 1.8, 0.0, 1.6, true, true, false, 1)
	_add_seg("hwy_bridge_mid", "Grand Parkway Viaduct", Vector2(248.0, 224.0), Vector2(280.0, 224.0), 15.0, RoadClass.BRIDGE, 4, 1.8, 1.6, 1.6, true, true, false, 1)
	_add_seg("hwy_ramp_e", "Grand Parkway Viaduct", Vector2(280.0, 224.0), Vector2(300.0, 224.0), 15.0, RoadClass.BRIDGE, 4, 1.8, 1.6, 0.0, true, true, false, 1)
	_add_seg("hwy_east", "Grand Parkway", Vector2(300.0, 224.0), Vector2(468.0, 224.0), 15.0, RoadClass.HIGHWAY, 4, 2.8, 0.0, 0.0, false, true)

	_add_seg("ew_gv_w", "Greenview Avenue", Vector2(48.0, 328.0), Vector2(256.0, 328.0), 11.5, RoadClass.SECONDARY, 2, 3.0)
	_add_seg("ew_gv_e1", "Riverside Promenade", Vector2(256.0, 328.0), Vector2(364.0, 328.0), 12.0, RoadClass.ARTERIAL, 2, 3.2)
	_add_seg("ew_gv_ramp_w", "Riverside North Bridge", Vector2(364.0, 328.0), Vector2(382.0, 328.0), 12.0, RoadClass.BRIDGE, 2, 2.0, 0.0, 1.8, true, false, false, 1)
	_add_seg("ew_gv_deck", "Riverside North Bridge", Vector2(382.0, 328.0), Vector2(436.0, 328.0), 12.0, RoadClass.BRIDGE, 2, 2.0, 1.8, 1.8, true, false, false, 1)
	_add_seg("ew_gv_ramp_e", "Riverside North Bridge", Vector2(436.0, 328.0), Vector2(454.0, 328.0), 12.0, RoadClass.BRIDGE, 2, 2.0, 1.8, 0.0, true, false, false, 1)
	_add_seg("ew_gv_end", "Riverside Promenade", Vector2(454.0, 328.0), Vector2(468.0, 328.0), 12.0, RoadClass.ARTERIAL, 2, 3.0)

	_add_seg("ew_sh_w", "South Harbor Drive", Vector2(48.0, 448.0), Vector2(256.0, 448.0), 12.0, RoadClass.ARTERIAL, 2, 3.0)
	_add_seg("ew_sh_e1", "South Harbor Drive", Vector2(256.0, 448.0), Vector2(356.0, 448.0), 12.0, RoadClass.ARTERIAL, 2, 3.2)
	_add_seg("ew_sh_ramp_w", "Harbor Arch Bridge", Vector2(356.0, 448.0), Vector2(374.0, 448.0), 12.0, RoadClass.BRIDGE, 2, 2.0, 0.0, 2.0, true, false, false, 1)
	_add_seg("ew_sh_deck", "Harbor Arch Bridge", Vector2(374.0, 448.0), Vector2(428.0, 448.0), 12.0, RoadClass.BRIDGE, 2, 2.0, 2.0, 2.0, true, false, false, 1)
	_add_seg("ew_sh_ramp_e", "Harbor Arch Bridge", Vector2(428.0, 448.0), Vector2(446.0, 448.0), 12.0, RoadClass.BRIDGE, 2, 2.0, 2.0, 0.0, true, false, false, 1)
	_add_seg("ew_sh_end", "South Harbor Drive", Vector2(446.0, 448.0), Vector2(468.0, 448.0), 12.0, RoadClass.ARTERIAL, 2, 3.0)

	_add_seg("ns_west_n", "West Park Drive", Vector2(48.0, 48.0), Vector2(48.0, 256.0), 11.5, RoadClass.SECONDARY, 2, 3.0)
	_add_seg("ns_west_s", "West Park Drive", Vector2(48.0, 256.0), Vector2(48.0, 448.0), 11.5, RoadClass.SECONDARY, 2, 3.0)

	_add_seg("ns_civic_n", "Civic Meridian Avenue", Vector2(192.0, 48.0), Vector2(192.0, 108.0), 13.5, RoadClass.ARTERIAL, 4, 3.4)
	_add_seg("ns_civic_s", "Civic Meridian Avenue", Vector2(192.0, 148.0), Vector2(192.0, 256.0), 13.5, RoadClass.ARTERIAL, 4, 3.4)
	_add_seg("ns_civic_gv", "Civic Meridian Avenue", Vector2(192.0, 256.0), Vector2(192.0, 448.0), 12.5, RoadClass.ARTERIAL, 2, 3.0)

	_add_seg("ns_mid_n", "Midtown Plaza Way", Vector2(320.0, 48.0), Vector2(320.0, 256.0), 13.0, RoadClass.ARTERIAL, 4, 3.4, 0.0, 0.0, false, true)
	_add_seg("ns_mid_s", "Midtown Plaza Way", Vector2(320.0, 256.0), Vector2(320.0, 448.0), 12.5, RoadClass.ARTERIAL, 2, 3.2)

	_add_seg("ns_east_n", "East Skyline Boulevard", Vector2(468.0, 48.0), Vector2(468.0, 256.0), 12.0, RoadClass.ARTERIAL, 2, 3.0)
	_add_seg("ns_east_s", "East Harbor Boulevard", Vector2(468.0, 256.0), Vector2(468.0, 448.0), 12.0, RoadClass.ARTERIAL, 2, 3.0)

	_curved_loop_pts.clear()
	var curve_steps: int = 10
	var cx: float = 120.0
	var cz: float = 388.0
	var rx: float = 44.0
	var rz: float = 34.0
	for i in range(curve_steps + 1):
		var ang: float = lerpf(PI, TAU, float(i) / float(curve_steps))
		_curved_loop_pts.append(Vector2(cx + cos(ang) * rx, cz + sin(ang) * rz))
	for i in range(curve_steps):
		_add_seg("res_loop_%d" % i, "Hillside Crest Lane", _curved_loop_pts[i], _curved_loop_pts[i + 1], 9.0, RoadClass.RESIDENTIAL, 2, 2.2)
	_add_seg("res_spur_w", "Hillside Crest Lane", Vector2(76.0, 388.0), Vector2(48.0, 388.0), 9.0, RoadClass.RESIDENTIAL, 2, 2.2)
	_add_seg("res_spur_e", "Hillside Crest Lane", Vector2(164.0, 388.0), Vector2(192.0, 388.0), 9.0, RoadClass.RESIDENTIAL, 2, 2.2)
	_add_seg("res_spur_s", "Meadow Court", Vector2(120.0, 354.0), Vector2(120.0, 328.0), 8.5, RoadClass.RESIDENTIAL, 2, 2.0)

	# =========================================================================
	# 2. PHASE 3 EXPANDED EAST-WEST ARTERIALS & MULTI-LANE HIGHWAYS (0..2048 m)
	# =========================================================================
	# Northview Boulevard extended East to North Botanical Lake Park & Hwy 100 E
	_add_chain("ew_north_ext", "Northview Boulevard", [
		Vector2(468.0, 48.0), Vector2(640.0, 48.0), Vector2(896.0, 48.0),
		Vector2(1152.0, 48.0), Vector2(1408.0, 48.0), Vector2(1664.0, 48.0), Vector2(1968.0, 48.0)
	], 13.5, RoadClass.HIGHWAY, 4, 2.6, true)

	# Skyway Boulevard extended East around Botanical Lake Park via East Roundabout (896, 128)
	_add_chain("ew_sky_ext_w", "Skyway Boulevard", [
		Vector2(468.0, 128.0), Vector2(640.0, 128.0), Vector2(876.0, 128.0)
	], 14.0, RoadClass.ARTERIAL, 4, 3.2, true)
	_add_chain("ew_sky_ext_e", "Botanical Promenade", [
		Vector2(916.0, 128.0), Vector2(1080.0, 128.0), Vector2(1140.0, 198.0),
		Vector2(1340.0, 198.0), Vector2(1408.0, 128.0)
	], 12.0, RoadClass.SECONDARY, 2, 2.8)

	# Grand Parkway (z = 224) — full cross-world 4-lane highway + East Valley Highway Bridge
	_add_chain("hwy_gp_ext_w", "Grand Parkway", [
		Vector2(468.0, 224.0), Vector2(640.0, 224.0), Vector2(896.0, 224.0),
		Vector2(1152.0, 224.0), Vector2(1264.0, 224.0)
	], 15.0, RoadClass.HIGHWAY, 4, 2.4, true)
	_add_seg("hwy_ev_ramp_w", "East Valley Bridge", Vector2(1264.0, 224.0), Vector2(1296.0, 224.0), 15.0, RoadClass.BRIDGE, 4, 1.8, 0.0, 4.4, true, true, false, 1)
	_add_seg("hwy_ev_deck", "East Valley Bridge", Vector2(1296.0, 224.0), Vector2(1376.0, 224.0), 15.0, RoadClass.BRIDGE, 4, 1.8, 4.4, 4.4, true, true, false, 1)
	_add_seg("hwy_ev_ramp_e", "East Valley Bridge", Vector2(1376.0, 224.0), Vector2(1408.0, 224.0), 15.0, RoadClass.BRIDGE, 4, 1.8, 4.4, 0.0, true, true, false, 1)
	_add_chain_3d("hwy_gp_ext_e", "East Mountain Highway", [
		Vector3(1408.0, 0.0, 224.0), Vector3(1536.0, 2.2, 224.0),
		Vector3(1680.0, 4.2, 224.0), Vector3(1824.0, 5.5, 224.0), Vector3(1968.0, 6.0, 224.0)
	], 15.0, RoadClass.HIGHWAY, 4, 2.0, false, false, 0, true)

	# East Ridge Tunnel Corridor (z = 384) — TRUE 2-LEVEL CROSSING under Parkway East Expressway (x=1152, y=10.5)!
	_add_chain("ew_mid_freight", "Midtown Ridge Boulevard", [
		Vector2(468.0, 384.0), Vector2(640.0, 384.0), Vector2(896.0, 384.0), Vector2(MIDTOWN_TUNNEL_X0, MIDTOWN_TUNNEL_Z)
	], 13.0, RoadClass.ARTERIAL, 4, 2.6, true)
	_add_seg("tunnel_midtown_east", "Midtown East Tunnel", Vector2(MIDTOWN_TUNNEL_X0, MIDTOWN_TUNNEL_Z), Vector2(MIDTOWN_TUNNEL_X1, MIDTOWN_TUNNEL_Z), 13.0, RoadClass.TUNNEL, 4, 1.2, 0.0, 0.0, false, false, true, 0, MIDTOWN_TUNNEL_CLEARANCE, true)
	_add_chain("ew_mid_ridge_out", "Ridge Foothill Way", [
		Vector2(MIDTOWN_TUNNEL_X1, MIDTOWN_TUNNEL_Z), Vector2(1408.0, 384.0), Vector2(1548.0, 384.0)
	], 12.5, RoadClass.ARTERIAL, 2, 2.4)

	# Greenview / Industrial North Blvd (z = 328)
	_add_chain("ew_ind_n", "Harbor Freight Avenue", [
		Vector2(468.0, 328.0), Vector2(640.0, 328.0), Vector2(896.0, 328.0)
	], 12.5, RoadClass.ARTERIAL, 2, 2.8)

	# South Harbor / Industrial South Blvd (z = 448)
	_add_chain("ew_ind_s", "South Harbor Boulevard", [
		Vector2(468.0, 448.0), Vector2(640.0, 448.0), Vector2(896.0, 448.0)
	], 12.5, RoadClass.ARTERIAL, 2, 2.8)

	# Mid-City Parkway (z = 640) — spans Residential -> Commercial -> Industrial -> Foothills
	_add_chain("ew_midcity", "Mid-City Parkway", [
		Vector2(48.0, 640.0), Vector2(192.0, 640.0), Vector2(320.0, 640.0),
		Vector2(468.0, 640.0), Vector2(640.0, 640.0), Vector2(896.0, 640.0),
		Vector2(1152.0, 640.0), Vector2(1408.0, 640.0)
	], 13.5, RoadClass.ARTERIAL, 4, 2.8, true)

	# Meadow Crossway (z = 928)
	_add_chain("ew_meadow_n", "Oakridge Crossway", [
		Vector2(48.0, 928.0), Vector2(192.0, 928.0), Vector2(320.0, 928.0),
		Vector2(468.0, 928.0), Vector2(640.0, 928.0), Vector2(896.0, 928.0),
		Vector2(1152.0, 928.0), Vector2(1408.0, 928.0)
	], 12.5, RoadClass.ARTERIAL, 2, 2.6)

	# Grand Meadow Reserve South Edge (z = 1152)
	_add_chain("ew_meadow_s", "Grand Meadow Drive", [
		Vector2(48.0, 1152.0), Vector2(192.0, 1152.0), Vector2(320.0, 1152.0),
		Vector2(468.0, 1152.0), Vector2(640.0, 1152.0), Vector2(896.0, 1152.0),
		Vector2(1152.0, 1152.0), Vector2(1408.0, 1152.0)
	], 12.0, RoadClass.SECONDARY, 2, 2.4)

	# South Countryside Arterial (z = 1408)
	_add_chain("ew_country_main", "Valley Green Arterial", [
		Vector2(48.0, 1408.0), Vector2(192.0, 1408.0), Vector2(320.0, 1408.0),
		Vector2(468.0, 1408.0), Vector2(640.0, 1408.0), Vector2(896.0, 1408.0),
		Vector2(1152.0, 1408.0), Vector2(1408.0, 1408.0), Vector2(1680.0, 1408.0), Vector2(1968.0, 1408.0)
	], 13.0, RoadClass.RURAL, 2, 2.0)

	# Scenic Rural Ridge Road (z = 1664)
	_add_chain("ew_rural_s", "Cloverfield Lane", [
		Vector2(48.0, 1664.0), Vector2(192.0, 1664.0), Vector2(468.0, 1664.0),
		Vector2(640.0, 1664.0), Vector2(896.0, 1664.0), Vector2(1152.0, 1664.0),
		Vector2(1408.0, 1664.0), Vector2(1680.0, 1664.0), Vector2(1968.0, 1664.0)
	], 11.0, RoadClass.RURAL, 2, 1.8)

	# South Perimeter Ring Highway (Hwy 100 South, z = 1968)
	_add_chain("hwy_south_ring", "Hwy 100 South", [
		Vector2(48.0, 1968.0), Vector2(192.0, 1968.0), Vector2(468.0, 1968.0),
		Vector2(640.0, 1968.0), Vector2(896.0, 1968.0), Vector2(1152.0, 1968.0),
		Vector2(1408.0, 1968.0), Vector2(1680.0, 1968.0), Vector2(1968.0, 1968.0)
	], 15.0, RoadClass.HIGHWAY, 4, 2.2, true, 0, true)

	# =========================================================================
	# 3. PHASE 3 EXPANDED NORTH-SOUTH CORRIDORS & OVERPASSES
	# =========================================================================
	_add_chain("ns_west_ring", "Hwy 100 West", [
		Vector2(48.0, 448.0), Vector2(48.0, 640.0), Vector2(48.0, 928.0),
		Vector2(48.0, 1152.0), Vector2(48.0, 1408.0), Vector2(48.0, 1664.0), Vector2(48.0, 1968.0)
	], 14.5, RoadClass.HIGHWAY, 4, 2.2, true, 0, true)

	_add_chain("ns_civic_ext", "Civic Meridian Avenue", [
		Vector2(192.0, 448.0), Vector2(192.0, 640.0), Vector2(192.0, 928.0),
		Vector2(192.0, 1152.0), Vector2(192.0, 1408.0), Vector2(192.0, 1664.0), Vector2(192.0, 1968.0)
	], 12.5, RoadClass.ARTERIAL, 2, 2.6)

	_add_chain("ns_mid_ext", "Midtown Plaza Way", [
		Vector2(320.0, 448.0), Vector2(320.0, 640.0), Vector2(320.0, 928.0),
		Vector2(320.0, 1152.0), Vector2(320.0, 1408.0)
	], 12.0, RoadClass.ARTERIAL, 2, 2.6)

	_add_chain("ns_east_ext", "East Harbor Boulevard", [
		Vector2(468.0, 448.0), Vector2(468.0, 640.0), Vector2(468.0, 928.0),
		Vector2(468.0, 1152.0), Vector2(468.0, 1408.0), Vector2(468.0, 1664.0), Vector2(468.0, 1968.0)
	], 12.5, RoadClass.ARTERIAL, 2, 2.6)

	_add_chain("ns_central_comm", "Central Commercial Avenue", [
		Vector2(640.0, 48.0), Vector2(640.0, 128.0), Vector2(640.0, 224.0),
		Vector2(640.0, 328.0), Vector2(640.0, 384.0), Vector2(640.0, 448.0),
		Vector2(640.0, 640.0), Vector2(640.0, 928.0), Vector2(640.0, 1152.0),
		Vector2(640.0, 1408.0), Vector2(640.0, 1664.0), Vector2(640.0, 1968.0)
	], 13.0, RoadClass.ARTERIAL, 4, 2.8, true)

	# East Expressway (x = 896) connects to East Roundabout (896, 128)
	_add_seg("ns_eexp_n", "East Expressway", Vector2(896.0, 48.0), Vector2(896.0, 108.0), 14.5, RoadClass.HIGHWAY, 4, 2.4, 0.0, 0.0, false, true)
	_add_seg("ns_eexp_m", "East Expressway", Vector2(896.0, 148.0), Vector2(896.0, 224.0), 14.5, RoadClass.HIGHWAY, 4, 2.4, 0.0, 0.0, false, true)
	_add_chain("ns_eexp_s", "East Expressway", [
		Vector2(896.0, 224.0), Vector2(896.0, 328.0), Vector2(896.0, 384.0), Vector2(896.0, 448.0),
		Vector2(896.0, 640.0), Vector2(896.0, 928.0), Vector2(896.0, 1152.0),
		Vector2(896.0, 1408.0), Vector2(896.0, 1664.0), Vector2(896.0, 1968.0)
	], 14.5, RoadClass.HIGHWAY, 4, 2.2, true)

	# Parkway East Expressway (x = 1152) — ELEVATED OVER Midtown East Tunnel (z = 384, y = 10.5)!
	_add_chain("ns_pe_n", "Parkway East Expressway", [
		Vector2(1152.0, 48.0), Vector2(1152.0, 198.0), Vector2(1152.0, 224.0), Vector2(1152.0, 260.0)
	], 13.5, RoadClass.HIGHWAY, 4, 2.2, true)
	_add_chain_3d("ns_pe_overpass", "Ridge Crest Overpass", [
		Vector3(1152.0, 0.0, 260.0),
		Vector3(1152.0, 10.4, 344.0),
		Vector3(1152.0, 10.4, 424.0),
		Vector3(1152.0, 0.0, 512.0)
	], 13.5, RoadClass.BRIDGE, 4, 1.8, true, false, 1, true)
	_add_chain("ns_pe_s", "Parkway East Expressway", [
		Vector2(1152.0, 512.0), Vector2(1152.0, 640.0), Vector2(1152.0, 928.0),
		Vector2(1152.0, 1152.0), Vector2(1152.0, 1408.0), Vector2(1152.0, 1664.0), Vector2(1152.0, 1968.0)
	], 13.5, RoadClass.HIGHWAY, 4, 2.2, true)

	_add_chain("ns_foothill", "Foothill Parkway", [
		Vector2(1408.0, 48.0), Vector2(1408.0, 128.0), Vector2(1408.0, 224.0),
		Vector2(1408.0, 384.0), Vector2(1408.0, 640.0), Vector2(1408.0, 928.0),
		Vector2(1408.0, 1152.0), Vector2(1408.0, 1408.0), Vector2(1408.0, 1664.0), Vector2(1408.0, 1968.0)
	], 12.5, RoadClass.ARTERIAL, 2, 2.2)

	# =========================================================================
	# 4. MOUNTAIN & TOUGE REGION (Hairpins, Gorge Bridge, Summit Ridge Tunnel)
	# =========================================================================
	_touge_pts = [
		Vector3(1548.0, 0.0, 384.0),
		Vector3(1630.0, 3.8, 430.0),
		Vector3(1748.0, 7.2, 485.0),
		Vector3(1838.0, 10.5, 560.0), # Hairpin 1
		Vector3(1735.0, 12.0, 640.0),
		Vector3(1585.0, 12.8, 705.0), # Hairpin 2
		Vector3(1610.0, 13.4, 795.0),
		Vector3(SUMMIT_TUNNEL_X, SUMMIT_TUNNEL_Y, SUMMIT_TUNNEL_Z0)
	]
	_add_chain_3d("touge_n", "Pinecrest Touge Pass", _touge_pts, 10.5, RoadClass.MOUNTAIN, 2, 1.4, false, false, 0, true)

	# Summit Ridge Mountain Tunnel (cuts cleanly through +30m eastern mountain massif!)
	_add_seg(
		"tunnel_summit_ridge",
		"Summit Ridge Tunnel",
		Vector2(SUMMIT_TUNNEL_X, SUMMIT_TUNNEL_Z0),
		Vector2(SUMMIT_TUNNEL_X, SUMMIT_TUNNEL_Z1),
		12.0,
		RoadClass.TUNNEL,
		2,
		1.2,
		SUMMIT_TUNNEL_Y,
		SUMMIT_TUNNEL_Y,
		false,
		false,
		true,
		0,
		SUMMIT_TUNNEL_CLEARANCE,
		true
	)

	# South Touge descent with dramatic Mountain Gorge Bridge
	var touge_south: Array[Vector3] = [
		Vector3(SUMMIT_TUNNEL_X, SUMMIT_TUNNEL_Y, SUMMIT_TUNNEL_Z1),
		Vector3(1760.0, 13.2, 1188.0),
		Vector3(1840.0, 11.4, 1272.0),
		Vector3(1740.0, 8.8, 1344.0),
		Vector3(1680.0, 6.2, 1408.0)
	]
	_add_chain_3d("touge_s", "Eagle Pass Descent", touge_south, 10.5, RoadClass.MOUNTAIN, 2, 1.4, false, false, 0, true)

	# Mountain Gorge Bridge connecting Foothill Parkway (1408, 928) across deep pine ravine to Touge!
	_add_chain_3d("touge_gorge_conn", "Mountain Gorge Bridge", [
		Vector3(1408.0, 0.0, 928.0),
		Vector3(1480.0, 7.6, 868.0),
		Vector3(1548.0, 11.2, 818.0),
		Vector3(1610.0, 13.4, 795.0)
	], 11.0, RoadClass.BRIDGE, 2, 1.5, true, false, 1, true)

	# East Perimeter Crest Highway (Hwy 100 East, x = 1968) with high scenic viewpoints
	_mountain_crest_pts = [
		Vector3(1968.0, 0.0, 48.0),
		Vector3(1968.0, 6.0, 224.0),
		Vector3(1968.0, 12.0, 560.0),
		Vector3(1968.0, 16.5, 928.0),
		Vector3(1968.0, 12.5, 1188.0),
		Vector3(1968.0, 6.5, 1408.0),
		Vector3(1968.0, 2.5, 1664.0),
		Vector3(1968.0, 0.0, 1968.0)
	]
	_add_chain_3d("hwy_east_ring", "Hwy 100 East Crest", _mountain_crest_pts, 14.0, RoadClass.HIGHWAY, 4, 2.0, false, false, 0, true)

	# Connector from East Crest to Hairpin 1 viewpoint
	_add_chain_3d("touge_east_link", "Alpine View Spur", [
		Vector3(1838.0, 10.5, 560.0),
		Vector3(1968.0, 12.0, 560.0)
	], 10.5, RoadClass.MOUNTAIN, 2, 1.4, false, false, 0, true)

func _build_roundabouts() -> void:
	roundabouts = [
		{
			"id": "civic_roundabout",
			"name": "Civic Plaza Roundabout",
			"center": ROUNDABOUT_CENTER,
			"outer_r": ROUNDABOUT_OUTER_R,
			"inner_r": ROUNDABOUT_INNER_R,
			"y": 0.0
		},
		{
			"id": "east_roundabout",
			"name": "Botanical Plaza Roundabout",
			"center": EAST_ROUNDABOUT_CENTER,
			"outer_r": EAST_ROUNDABOUT_OUTER_R,
			"inner_r": EAST_ROUNDABOUT_INNER_R,
			"y": 0.0
		}
	]

func _build_parking_zones() -> void:
	parking_zones = [
		{"name": "Midtown Public Parking", "rect": Rect2(342.0, 152.0, 52.0, 44.0), "y": 0.0},
		{"name": "Waterfront Plaza Lot", "rect": Rect2(268.0, 352.0, 36.0, 34.0), "y": 0.0},
		{"name": "Commercial Exchange Lot", "rect": Rect2(688.0, 148.0, 54.0, 44.0), "y": 0.0},
		{"name": "Horizon Logistics Yard", "rect": Rect2(928.0, 672.0, 66.0, 52.0), "y": 0.0},
		{"name": "Alpine Crest Overlook", "rect": Rect2(1916.0, 898.0, 32.0, 52.0), "y": 16.5}
	]

func river_center_x(z: float) -> float:
	return 406.0 + sin((z - 256.0) * 0.017) * 16.0

func river_half_width(z: float) -> float:
	return 20.0 + sin(z * 0.031) * 2.5

func is_in_riverside_channel(x: float, z: float, margin: float = 0.0) -> bool:
	if z < 248.0 or z > 540.0:
		return false
	return absf(x - river_center_x(z)) <= river_half_width(z) + margin

func is_in_park_lake(x: float, z: float) -> bool:
	var dx: float = (x - PARK_LAKE_CENTER.x) / PARK_LAKE_RX
	var dz: float = (z - PARK_LAKE_CENTER.y) / PARK_LAKE_RZ
	return (dx * dx + dz * dz) <= 1.0

func is_in_botanical_lake(x: float, z: float) -> bool:
	var dx: float = (x - BOTANICAL_LAKE_CENTER.x) / BOTANICAL_LAKE_RX
	var dz: float = (z - BOTANICAL_LAKE_CENTER.y) / BOTANICAL_LAKE_RZ
	return (dx * dx + dz * dz) <= 1.0

func distance_to_water_edge(x: float, z: float) -> float:
	var best: float = 9999.0
	# Riverside channel edge distance
	if z >= 230.0 and z <= 558.0:
		var dz_ch: float = maxf(maxf(248.0 - z, z - 540.0), 0.0)
		var dx_ch: float = absf(x - river_center_x(z)) - river_half_width(z)
		var d_ch: float = sqrt(maxf(dx_ch, 0.0) * maxf(dx_ch, 0.0) + dz_ch * dz_ch)
		if dx_ch < 0.0 and dz_ch <= 0.0:
			d_ch = dx_ch
		best = minf(best, d_ch)
	# Central Park lake ellipse approximate signed distance
	var ldx: float = (x - PARK_LAKE_CENTER.x) / PARK_LAKE_RX
	var ldz: float = (z - PARK_LAKE_CENTER.y) / PARK_LAKE_RZ
	var lr: float = sqrt(ldx * ldx + ldz * ldz)
	best = minf(best, (lr - 1.0) * minf(PARK_LAKE_RX, PARK_LAKE_RZ))
	# Botanical Park lake ellipse approximate signed distance
	var bdx: float = (x - BOTANICAL_LAKE_CENTER.x) / BOTANICAL_LAKE_RX
	var bdz: float = (z - BOTANICAL_LAKE_CENTER.y) / BOTANICAL_LAKE_RZ
	var br: float = sqrt(bdx * bdx + bdz * bdz)
	best = minf(best, (br - 1.0) * minf(BOTANICAL_LAKE_RX, BOTANICAL_LAKE_RZ))
	return best

func sample_biome_info(x: float, z: float) -> Dictionary:
	## Continuous world-space biome fields with zero square sector borders.
	var elev: float = sample_terrain_height(x, z)
	var n: Vector3 = sample_terrain_normal(x, z, 3.0)
	var slope: float = clampf(1.0 - n.y, 0.0, 1.0)
	var moisture: float = NaturalNoise.warped_fbm_2d(x * 0.0024 + 3.1, z * 0.0024 - 1.7, 0.55, 3, 211)
	var grove_n: float = NaturalNoise.warped_fbm_2d(x * 0.0046 - 4.2, z * 0.0046 + 2.3, 0.65, 3, 509)
	var rock_n: float = NaturalNoise.fbm_2d(x * 0.0082 + 7.5, z * 0.0082 - 3.9, 3, 811)
	var water_d: float = distance_to_water_edge(x, z)
	var near_water: float = clampf(1.0 - water_d / 28.0, 0.0, 1.0)
	var is_park: bool = PARK_RECT.has_point(Vector2(x, z)) or BOTANICAL_PARK_RECT.has_point(Vector2(x, z)) or MEADOW_PARK_RECT.has_point(Vector2(x, z))
	var mtn_t: float = clampf((x - 1340.0) / 360.0, 0.0, 1.0)
	var country_t: float = clampf((z - 1180.0) / 340.0, 0.0, 1.0)
	var rockiness: float = clampf((slope - 0.14) * 3.8 + clampf((elev - 16.0) / 22.0, 0.0, 0.72) + (rock_n - 0.48) * 0.45, 0.0, 1.0)
	var forest_base: float = lerpf(0.32, 0.78, maxf(country_t * 0.85, mtn_t))
	if is_park:
		forest_base = maxf(forest_base, 0.64)
	var forest_density: float = clampf(forest_base * (0.45 + 0.95 * grove_n) * (1.0 - rockiness * 0.65), 0.0, 1.0)
	var meadow_factor: float = clampf((1.0 - forest_density * 0.85) * (1.0 - rockiness * 0.9) * (0.55 + 0.45 * moisture), 0.0, 1.0)
	return {
		"elevation": elev,
		"slope": slope,
		"moisture": clampf(moisture + near_water * 0.35, 0.0, 1.0),
		"forest_density": forest_density,
		"rockiness": rockiness,
		"meadow_factor": meadow_factor,
		"near_water": near_water,
		"water_dist": water_d,
		"is_park": is_park,
		"mountain_t": mtn_t,
		"country_t": country_t
	}

func sample_terrain_normal(x: float, z: float, eps: float = 2.0) -> Vector3:
	## World-space analytic central-difference normal eliminates sector edge lighting seams.
	var h_l: float = sample_terrain_height(x - eps, z)
	var h_r: float = sample_terrain_height(x + eps, z)
	var h_d: float = sample_terrain_height(x, z - eps)
	var h_u: float = sample_terrain_height(x, z + eps)
	return Vector3(h_l - h_r, 2.0 * eps, h_d - h_u).normalized()

func _compute_base_hill_height(x: float, z: float) -> float:
	var h: float = 0.0

	# Preserve Greenview gentle hillside in (0, 1) with softer organic rolling detail
	var gv_hill: float = clampf((z - 280.0) / 160.0, 0.0, 1.0) * clampf((190.0 - x) / 150.0, 0.0, 1.0)
	var gv_noise: float = NaturalNoise.fbm_2d(x * 0.0085 + 2.1, z * 0.0085 - 1.3, 3, 107)
	h += gv_hill * (gv_noise * 2.8 + sin(x * 0.022) * cos(z * 0.022) * 0.55)

	# Subtle natural ground swell across park & meadow zones (keeps urban core flat)
	if x > 500.0 or z > 520.0:
		var swell_mask: float = clampf(maxf((x - 500.0) / 220.0, (z - 520.0) / 220.0), 0.0, 1.0)
		var park_swell: float = NaturalNoise.fbm_2d(x * 0.0042 - 3.7, z * 0.0042 + 4.9, 3, 313)
		h += swell_mask * (park_swell - 0.42) * 1.9

	# Rolling green countryside hills & shallow natural valleys south of z = 1180
	if z > 1180.0:
		var ct: float = clampf((z - 1180.0) / 360.0, 0.0, 1.0)
		ct = ct * ct * (3.0 - 2.0 * ct)
		var macro_hill: float = NaturalNoise.warped_fbm_2d(x * 0.0018 + 1.4, z * 0.0019 - 2.6, 0.55, 4, 419)
		var valley_carve: float = NaturalNoise.fbm_2d(x * 0.0038 - 6.1, z * 0.0036 + 1.9, 3, 617)
		var roll_h: float = (macro_hill * 13.5 - 2.4) + (valley_carve - 0.5) * 4.2
		# Gentle scenic valley pass running around x = 640..896 for panoramic views
		var pass_t: float = exp(-pow((x - 760.0) / 240.0, 2.0))
		roll_h *= lerpf(1.0, 0.52, pass_t)
		h += ct * roll_h

	# Eastern Mountain Massif (x > 1360): foothills -> ridged alpine crests & scenic valleys
	if x > 1360.0:
		var mt: float = clampf((x - 1360.0) / 380.0, 0.0, 1.0)
		var mt_s: float = mt * mt * (3.0 - 2.0 * mt)
		var peak_fade: float = clampf(1.0 - absf(z - 980.0) / 1040.0, 0.30, 1.0)
		var ridge: float = NaturalNoise.ridged_2d(x * 0.0024 + 5.2, z * 0.0023 - 1.8, 4, 727)
		var foothill: float = NaturalNoise.warped_fbm_2d(x * 0.0035 - 2.3, z * 0.0032 + 3.1, 0.45, 3, 829)
		var detail: float = NaturalNoise.signed_2d(x * 0.011, z * 0.011, 941) * 1.4
		# Natural alpine height: 22..44 m ridged massif fading gently north/south
		var mtn_h: float = (14.0 + foothill * 16.0 + ridge * 22.0) * peak_fade + detail * mt_s
		h += mt_s * mtn_h

	# Ridge hill directly OVER Midtown East Tunnel (x = 1052..1244, z = 384)
	# Peaks at 9.6 m: safely covers tunnel roof (7.65 m) AND stays below Ridge Crest Overpass deck (10.4 m)!
	var tdx: float = (x - 1148.0) / 88.0
	var tdz: float = (z - MIDTOWN_TUNNEL_Z) / 64.0
	var tr2: float = tdx * tdx + tdz * tdz
	if tr2 < 1.0:
		var tw: float = 1.0 - tr2
		var mid_noise: float = NaturalNoise.signed_2d(x * 0.02, z * 0.02, 1103) * 0.45
		var ridge_mid: float = clampf(tw * tw * 9.6 + mid_noise * tw, 0.0, 9.75)
		h = maxf(h, ridge_mid)
		# Guarantee clearance beneath Ridge Crest Overpass deck (x=1152, z=320..448, y=10.4 m)
		if absf(x - 1152.0) < 18.0 and z >= 320.0 and z <= 448.0:
			h = minf(h, 9.65)

	# High mountain cap directly OVER Summit Ridge Tunnel interior (z = 928..1088),
	# leaving both portals at z=896 and z=1120 cleanly open!
	var sdx: float = (x - SUMMIT_TUNNEL_X) / 86.0
	var sdz: float = (z - 1008.0) / 102.0
	var sr2: float = sdx * sdx + sdz * sdz
	if sr2 < 1.0:
		var sw: float = 1.0 - sr2
		var cap_n: float = NaturalNoise.ridged_2d(x * 0.012, z * 0.012, 3, 1217) * 4.5
		var ridge_y: float = lerpf(SUMMIT_TUNNEL_Y + 0.2, SUMMIT_TUNNEL_Y + 20.5 + cap_n, sw * sw)
		h = maxf(h, ridge_y)

	# Clean portal approach cuts just outside Summit Ridge Tunnel N/S portals so entrances never clip terrain
	var ap_dx: float = absf(x - SUMMIT_TUNNEL_X)
	if ap_dx < 18.0:
		var ap_wx: float = 1.0 - clampf((ap_dx - 9.5) / 8.5, 0.0, 1.0)
		var d_n: float = absf(z - (SUMMIT_TUNNEL_Z0 - 4.0))
		var d_s: float = absf(z - (SUMMIT_TUNNEL_Z1 + 4.0))
		var ap_wz: float = maxf(
			1.0 - clampf((d_n - 11.0) / 19.0, 0.0, 1.0),
			1.0 - clampf((d_s - 11.0) / 19.0, 0.0, 1.0)
		)
		var ap_w: float = ap_wx * ap_wz
		if ap_w > 0.001:
			h = lerpf(h, SUMMIT_TUNNEL_Y, ap_w * ap_w * (3.0 - 2.0 * ap_w))

	# Carve dramatic East Valley ravine under East Valley Highway Bridge (x = 1280..1396, z = 224)
	var edx: float = absf(x - 1336.0)
	var edz: float = absf(z - 224.0)
	if edx < 74.0 and edz < 58.0:
		var ew: float = (1.0 - clampf((edx - 34.0) / 40.0, 0.0, 1.0)) * (1.0 - clampf((edz - 24.0) / 34.0, 0.0, 1.0))
		ew = ew * ew * (3.0 - 2.0 * ew)
		h = lerpf(h, -2.4, ew)

	# Natural sculpted outer mountain rim beyond [0..2048] (zero harsh artificial edge drop)
	var edge_d: float = maxf(maxf(-x, x - WORLD_SIZE), maxf(-z, z - WORLD_SIZE))
	if edge_d > 0.0:
		var out_t: float = clampf(edge_d / 220.0, 0.0, 1.0)
		var rim_ridge: float = NaturalNoise.ridged_2d(x * 0.0028 + 9.4, z * 0.0028 - 4.1, 3, 1361)
		h += out_t * out_t * (24.0 + rim_ridge * 38.0)

	return h

func sample_terrain_height(x: float, z: float) -> float:
	var h: float = _compute_base_hill_height(x, z)

	# Carve smooth Riverside Channel in Sector (1, 1)
	if z >= 238.0 and z <= 548.0:
		var rz_fade: float = clampf((z - 238.0) / 28.0, 0.0, 1.0) * (1.0 - clampf((z - 504.0) / 44.0, 0.0, 1.0))
		var d_rv: float = absf(x - river_center_x(z))
		var rw: float = river_half_width(z)
		if d_rv < rw + 14.0:
			var t_rv: float = 1.0 - clampf((d_rv - (rw - 4.0)) / 18.0, 0.0, 1.0)
			t_rv = t_rv * t_rv * (3.0 - 2.0 * t_rv)
			h = lerpf(h, CHANNEL_FLOOR_Y, t_rv * rz_fade)

	# Carve Central Park lake basin
	var ldx: float = (x - PARK_LAKE_CENTER.x) / (PARK_LAKE_RX + 10.0)
	var ldz: float = (z - PARK_LAKE_CENTER.y) / (PARK_LAKE_RZ + 10.0)
	var lr: float = sqrt(ldx * ldx + ldz * ldz)
	if lr < 1.0:
		var t_lk: float = 1.0 - clampf((lr - 0.55) / 0.45, 0.0, 1.0)
		h = lerpf(h, -1.65, t_lk * t_lk * (3.0 - 2.0 * t_lk))

	# Carve Botanical Park Lake basin
	var bdx: float = (x - BOTANICAL_LAKE_CENTER.x) / (BOTANICAL_LAKE_RX + 14.0)
	var bdz: float = (z - BOTANICAL_LAKE_CENTER.y) / (BOTANICAL_LAKE_RZ + 12.0)
	var br: float = sqrt(bdx * bdx + bdz * bdz)
	if br < 1.0:
		var t_bl: float = 1.0 - clampf((br - 0.58) / 0.42, 0.0, 1.0)
		h = lerpf(h, -1.9, t_bl * t_bl * (3.0 - 2.0 * t_bl))

	# Carve slight green sunken garden depression under Grand Parkway Viaduct
	var vdx: float = absf(x - 264.0)
	var vdz: float = absf(z - 224.0)
	if vdx < 28.0 and vdz < 22.0:
		var tv: float = (1.0 - clampf((vdx - 16.0) / 12.0, 0.0, 1.0)) * (1.0 - clampf((vdz - 10.0) / 12.0, 0.0, 1.0))
		h = lerpf(h, -0.55, tv)

	# Grade terrain cleanly around ground-level non-tunnel, non-bridge segments ONLY
	# (tunnel roofs stay elevated above the tunnel so portals cut straight into the ridge!)
	var best_w: float = 0.0
	var target_y: float = h
	var p := Vector2(x, z)
	var bkey := Vector2i(int(floor(x / SEG_BUCKET_SIZE)), int(floor(z / SEG_BUCKET_SIZE)))
	var bucket: Array = _seg_buckets.get(bkey, []) as Array
	for seg in bucket:
		var a: Vector2 = seg["a"]
		var b: Vector2 = seg["b"]
		var ab: Vector2 = b - a
		var len_sq: float = maxf(ab.length_squared(), 0.0001)
		var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
		var closest: Vector2 = a + ab * t
		var hw: float = float(seg["width"]) * 0.5 + float(seg["sidewalk_w"])
		var d: float = p.distance_to(closest)
		if d < hw + 10.0:
			var w: float = 1.0 - clampf((d - hw) / 10.0, 0.0, 1.0)
			w = w * w * (3.0 - 2.0 * w)
			if w > best_w:
				best_w = w
				target_y = lerpf(float(seg["y_a"]), float(seg["y_b"]), t)

	for rb in roundabouts:
		var rc: Vector2 = rb["center"]
		var orad: float = float(rb["outer_r"])
		var dr: float = p.distance_to(rc)
		if dr < orad + 14.0:
			var wr: float = 1.0 - clampf((dr - orad) / 14.0, 0.0, 1.0)
			wr = wr * wr * (3.0 - 2.0 * wr)
			if wr > best_w:
				best_w = wr
				target_y = float(rb["y"])

	for pz in parking_zones:
		var r: Rect2 = pz["rect"]
		if r.grow(10.0).has_point(p):
			best_w = 1.0
			target_y = float(pz["y"])

	return lerpf(h, target_y, best_w)

func sample_layered_road_height(x: float, z: float, ref_y: float) -> float:
	## Layered height query: picks the road/bridge/tunnel surface vertically closest to ref_y
	## so vehicles driving INSIDE a tunnel NEVER snap up onto the ridge/overpass above!
	var p := Vector2(x, z)
	var best_y: float = -1000.0
	var best_dy: float = 999999.0

	for rb in roundabouts:
		var c: Vector2 = rb["center"]
		var d: float = p.distance_to(c)
		if d <= float(rb["outer_r"]) + 0.5 and d >= float(rb["inner_r"]) - 0.5:
			var ry: float = float(rb["y"])
			var dy: float = absf(ry - ref_y)
			if dy < best_dy:
				best_dy = dy
				best_y = ry

	for seg in segments:
		var a: Vector2 = seg["a"]
		var b: Vector2 = seg["b"]
		var ab: Vector2 = b - a
		var len_sq: float = maxf(ab.length_squared(), 0.0001)
		var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
		var closest: Vector2 = a + ab * t
		var hw: float = float(seg["width"]) * 0.5 + 0.45
		if p.distance_to(closest) <= hw:
			var sy: float = lerpf(float(seg["y_a"]), float(seg["y_b"]), t)
			var dy2: float = absf(sy - ref_y)
			if dy2 < best_dy:
				best_dy = dy2
				best_y = sy

	for pz in parking_zones:
		var r: Rect2 = pz["rect"]
		if r.has_point(p):
			var py: float = float(pz["y"])
			var dy3: float = absf(py - ref_y)
			if dy3 < best_dy:
				best_dy = dy3
				best_y = py

	return best_y

func sample_road_height(x: float, z: float) -> float:
	return sample_layered_road_height(x, z, _reference_y)

func get_tunnel_info(x: float, z: float, y: float) -> Dictionary:
	var p := Vector2(x, z)
	for seg in segments:
		if not bool(seg["is_tunnel"]):
			continue
		var a: Vector2 = seg["a"]
		var b: Vector2 = seg["b"]
		var ab: Vector2 = b - a
		var len_sq: float = maxf(ab.length_squared(), 0.0001)
		var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
		var closest: Vector2 = a + ab * t
		var hw: float = float(seg["width"]) * 0.5 + 1.0
		if p.distance_to(closest) <= hw:
			var floor_y: float = lerpf(float(seg["y_a"]), float(seg["y_b"]), t)
			var ceil_y: float = floor_y + float(seg["tunnel_clearance_h"])
			if y >= floor_y - 1.5 and y <= ceil_y + 0.8:
				return {"in_tunnel": true, "ceiling_y": ceil_y, "floor_y": floor_y, "name": str(seg["name"])}
	return {"in_tunnel": false, "ceiling_y": 9999.0, "floor_y": 0.0, "name": ""}

func sample_support_height(x: float, z: float) -> float:
	## Unified height query for unmodified DrivableCar wheels & camera ground clamping.
	## Uses layered resolution against _reference_y so tunnels stay cleanly under overpasses.
	var rh: float = sample_layered_road_height(x, z, _reference_y)
	if rh > -500.0:
		return rh
	return sample_terrain_height(x, z)

func is_on_paved_road(x: float, z: float) -> bool:
	return sample_layered_road_height(x, z, _reference_y) > -500.0

func sample_surface_type(x: float, z: float) -> String:
	var t_info: Dictionary = get_tunnel_info(x, z, _reference_y)
	if bool(t_info["in_tunnel"]):
		return "asphalt"
	if is_on_paved_road(x, z):
		return "asphalt"
	if is_in_riverside_channel(x, z, -1.5) or is_in_park_lake(x, z) or is_in_botanical_lake(x, z):
		return "water"
	var p := Vector2(x, z)
	for seg in segments:
		var hw: float = float(seg["width"]) * 0.5
		var sw: float = float(seg["sidewalk_w"])
		if _dist_to_seg(p, seg["a"], seg["b"]) <= hw + sw:
			return "gravel"
	return "grass"

func get_road_or_district_name(pos_xz: Vector2) -> String:
	var t_info: Dictionary = get_tunnel_info(pos_xz.x, pos_xz.y, _reference_y)
	if bool(t_info["in_tunnel"]):
		return str(t_info["name"])
	for rb in roundabouts:
		var d: float = pos_xz.distance_to(rb["center"])
		if d <= float(rb["outer_r"]) + 2.0 and d >= float(rb["inner_r"]) - 1.0:
			return str(rb["name"])
	for pz in parking_zones:
		if (pz["rect"] as Rect2).has_point(pos_xz):
			return str(pz["name"])
	var best_name: String = ""
	var best_score: float = 99999.0
	for seg in segments:
		var hw: float = float(seg["width"]) * 0.5 + 2.0
		var a: Vector2 = seg["a"]
		var b: Vector2 = seg["b"]
		var ab: Vector2 = b - a
		var len_sq: float = maxf(ab.length_squared(), 0.0001)
		var t: float = clampf((pos_xz - a).dot(ab) / len_sq, 0.0, 1.0)
		var d2: float = pos_xz.distance_to(a + ab * t)
		if d2 <= hw:
			var sy: float = lerpf(float(seg["y_a"]), float(seg["y_b"]), t)
			var score: float = d2 + absf(sy - _reference_y) * 4.0
			if score < best_score:
				best_score = score
				best_name = str(seg["name"])
	if not best_name.is_empty():
		return best_name
	var coord: Vector2i = world_to_city_sector(pos_xz.x, pos_xz.y)
	var d_info: Dictionary = get_district_info(coord)
	if not d_info.is_empty():
		return str(d_info["name"])
	return ""

func find_nearest_road_point(pos_xz: Vector2) -> Dictionary:
	var best_pt: Vector2 = SPAWN_POS_XZ
	var best_yaw: float = SPAWN_YAW
	var best_d: float = 999999.0
	for seg in segments:
		var a: Vector2 = seg["a"]
		var b: Vector2 = seg["b"]
		var ab: Vector2 = b - a
		var len_sq: float = maxf(ab.length_squared(), 0.0001)
		var t: float = clampf((pos_xz - a).dot(ab) / len_sq, 0.0, 1.0)
		var pt: Vector2 = a + ab * t
		var d: float = pos_xz.distance_to(pt)
		if d < best_d:
			best_d = d
			best_pt = pt
			var dir: Vector2 = ab.normalized()
			best_yaw = atan2(-dir.x, -dir.y)
	return {"pos": best_pt, "yaw": best_yaw, "dist": best_d}

func is_point_near_any_road(x: float, z: float, margin: float = 6.0) -> bool:
	var p := Vector2(x, z)
	for rb in roundabouts:
		if p.distance_to(rb["center"]) <= float(rb["outer_r"]) + margin:
			return true
	for pz in parking_zones:
		if (pz["rect"] as Rect2).grow(margin).has_point(p):
			return true
	for seg in segments:
		var hw: float = float(seg["width"]) * 0.5 + float(seg["sidewalk_w"]) + margin
		if _dist_to_seg(p, seg["a"], seg["b"]) <= hw:
			return true
	return false

func get_segments_in_rect(rect: Rect2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for seg in segments:
		var a: Vector2 = seg["a"]
		var b: Vector2 = seg["b"]
		var pad: float = float(seg["width"]) + float(seg["sidewalk_w"]) + 2.0
		var seg_rect := Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), Vector2(absf(b.x - a.x), absf(b.y - a.y))).grow(pad)
		if rect.intersects(seg_rect):
			out.append(seg)
	return out

func get_roundabouts_in_rect(rect: Rect2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rb in roundabouts:
		var c: Vector2 = rb["center"]
		var r: float = float(rb["outer_r"]) + 4.0
		var rb_rect := Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0))
		if rect.intersects(rb_rect):
			out.append(rb)
	return out

func get_parking_in_rect(rect: Rect2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pz in parking_zones:
		if rect.intersects(pz["rect"] as Rect2):
			out.append(pz)
	return out

func get_all_road_segments_for_map() -> Array[Dictionary]:
	return segments

func get_all_roundabouts_for_map() -> Array[Dictionary]:
	return roundabouts

func get_all_districts_for_map() -> Array[Dictionary]:
	return districts

static func world_to_city_sector(x: float, z: float) -> Vector2i:
	return Vector2i(int(floor(x / SECTOR_SIZE)), int(floor(z / SECTOR_SIZE)))

static func sector_rect(coord: Vector2i) -> Rect2:
	return Rect2(Vector2(float(coord.x) * SECTOR_SIZE, float(coord.y) * SECTOR_SIZE), Vector2(SECTOR_SIZE, SECTOR_SIZE))

static func _dist_to_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var len_sq: float = maxf(ab.length_squared(), 0.0001)
	var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)
