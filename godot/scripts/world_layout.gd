class_name WorldLayout
extends RefCounted

# E6 World Sector Architecture: 8 x 8 sectors (64 total), 256 m each = 2,048 m grid
# Centered 2,000 m x 2,000 m playable boundary inside [-1024, +1024].
# Origin sector (0, 0) spans [-128, +128] preserving all E1-E5 placements untouched.
const TARGET_WORLD_SIZE: float = 2000.0
const TARGET_SECTOR_SIZE: float = 256.0
const TARGET_SECTOR_GRID: int = 8 # 8 x 8 sectors = 2,048 m grid, centered 2,000 m playable boundary
const SECTOR_SIZE: float = 256.0
const SECTOR_HALF: float = 128.0
const SECTOR_GRID_MIN: int = -4
const SECTOR_GRID_MAX: int = 3
const PLAYABLE_HALF: float = 1000.0
const WORLD_OUTER_HALF: float = 1024.0
const WORLD_PLAYER_BOUND: float = 996.0
const ACTIVE_SECTOR: Vector2i = Vector2i(0, 0)

const WORLD_SEED: int = 133742
const GROUND_SIZE: float = 256.0
const HALF_WORLD: float = 128.0
const PLAYER_BOUND: float = 122.0 # Legacy origin-sector inner rim constant (preserved for E1-E5 references)

# Opt-in Phase 2 city provider hooks (inactive by default — legacy survival scenes untouched).
static var _city_height_cb: Callable = Callable()
static var _city_surface_cb: Callable = Callable()
static var _city_paved_cb: Callable = Callable()
static var _city_nearest_road_cb: Callable = Callable()

static func set_city_provider(height_cb: Callable, surface_cb: Callable, paved_cb: Callable, nearest_road_cb: Callable) -> void:
	_city_height_cb = height_cb
	_city_surface_cb = surface_cb
	_city_paved_cb = paved_cb
	_city_nearest_road_cb = nearest_road_cb

static func clear_city_provider() -> void:
	_city_height_cb = Callable()
	_city_surface_cb = Callable()
	_city_paved_cb = Callable()
	_city_nearest_road_cb = Callable()

# E2/Overhaul Wilderness Expansion counts (all instanced via MultiMeshInstance3D)
const TREE_COUNT: int = 1280
const ROCK_COUNT: int = 220
const BUSH_COUNT: int = 320
const FALLEN_LOG_COUNT: int = 54
const STUMP_COUNT: int = 68
const FERN_COUNT: int = 380
const GRASS_TUFT_COUNT: int = 680
const BRANCH_COUNT: int = 260
const STONE_PATCH_COUNT: int = 180
const DEBRIS_COUNT: int = 360
const TARGET_COUNT: int = 50

const CHUNK_GRID: int = 4
const CHUNK_SIZE: float = GROUND_SIZE / float(CHUNK_GRID) # 64 m chunks for trees, rocks, bushes, logs, stumps

const DETAIL_CHUNK_GRID: int = 8
const DETAIL_CHUNK_SIZE: float = GROUND_SIZE / float(DETAIL_CHUNK_GRID) # 32 m micro-chunks for near ground detail

const COLLISION_GRID: int = 8
const COLLISION_CELL_SIZE: float = GROUND_SIZE / float(COLLISION_GRID)

const BUILDING_HALF_W: float = 5.0
const BUILDING_HALF_D: float = 4.0
const WALL_THICKNESS: float = 0.35
const DOOR_HALF_W: float = 1.1
const ROAD_CENTER_Z: float = 14.0
const ROAD_HALF_WIDTH: float = 3.2

const PLAYER_RADIUS: float = 0.38
const INTERACT_RANGE: float = 3.6

const CAMPFIRE_POS: Vector2 = Vector2(3.5, 7.6)
const CAMPFIRE_INTERACT_RANGE: float = 3.4
const CAMPFIRE_WARMTH_RANGE: float = 5.5

const SPAWN_POS: Vector2 = Vector2(-2.2, 10.6)

# E3 Abandoned Town ("Millbrook Crossing") connected directly to the eastern road near spawn
const TOWN_CENTER: Vector2 = Vector2(50.0, 16.0)
const TOWN_MIN_X: float = 22.0
const TOWN_MAX_X: float = 84.0
const TOWN_MIN_Z: float = -10.0
const TOWN_MAX_Z: float = 39.0
const TOWN_BLEND_DIST: float = 12.0
const CROSS_STREET_X: float = 50.0
const CROSS_STREET_HALF_W: float = 3.6
const CROSS_STREET_MIN_Z: float = -10.0
const CROSS_STREET_MAX_Z: float = 40.0
const PAVED_ROAD_START_X: float = 16.0
const PAVED_ROAD_END_X: float = 86.0
const TOWN_TARGET_ELEV: float = 0.85
const CAR_SPAWN_X: float = 14.8
const CAR_SPAWN_Z: float = 14.1
const CAR_SPAWN_YAW: float = -PI * 0.5 + 0.16 # Angled slightly across road facing town entrance

# E4 River ("Millbrook Creek"), 3 Bridges, Industrial Zone ("Westgate Depot") & Farmland ("Oakridge Farms")
const WATER_LEVEL: float = -0.35
const DITCH_Z: float = 57.5
const DITCH_MIN_X: float = -100.0
const DITCH_MAX_X: float = -24.2
const DITCH_HALF_W: float = 1.35

const IND_CENTER: Vector2 = Vector2(-74.0, -18.0)
const IND_MIN_X: float = -104.0
const IND_MAX_X: float = -44.0
const IND_MIN_Z: float = -42.0
const IND_MAX_Z: float = 6.0
const IND_BLEND_DIST: float = 10.0
const IND_TARGET_ELEV: float = 0.90
const IND_ROAD_X: float = -68.0
const IND_ROAD_HALF_W: float = 3.2
const IND_ROAD_MIN_Z: float = -12.0
const IND_ROAD_MAX_Z: float = 14.0

const FARM_CENTER: Vector2 = Vector2(-72.0, 56.0)
const FARM_MIN_X: float = -102.0
const FARM_MAX_X: float = -42.0
const FARM_MIN_Z: float = 26.0
const FARM_MAX_Z: float = 90.0
const FARM_BLEND_DIST: float = 12.0
const FARM_TARGET_ELEV: float = 0.65
const FARM_ROAD_X: float = -68.0
const FARM_ROAD_MIN_Z: float = 14.0
const FARM_ROAD_MAX_Z: float = 82.0
const FARM_EAST_LINK_Z: float = 54.0

# Bridge deck constants (support heights queried by BOTH player and drivable car!)
const BRIDGE_MAIN_X: float = -24.27
const BRIDGE_MAIN_Z: float = 13.58
const BRIDGE_MAIN_HALF_L: float = 11.8 # Deck spans -36.07 .. -12.47 (gentle ~10.8 deg concrete ramps)
const BRIDGE_MAIN_FLAT_HALF_L: float = 7.4
const BRIDGE_MAIN_HALF_W: float = 4.4
const BRIDGE_MAIN_Y: float = 0.85

const BRIDGE_PED_X: float = -32.71
const BRIDGE_PED_Z: float = -18.0
const BRIDGE_PED_HALF_L: float = 8.6
const BRIDGE_PED_FLAT_HALF_L: float = 6.2
const BRIDGE_PED_HALF_W: float = 1.35
const BRIDGE_PED_Y: float = 0.72

const BRIDGE_FARM_X: float = -23.76
const BRIDGE_FARM_Z: float = 54.0
const BRIDGE_FARM_HALF_L: float = 10.0
const BRIDGE_FARM_FLAT_HALF_L: float = 6.2
const BRIDGE_FARM_HALF_W: float = 2.85
const BRIDGE_FARM_Y: float = 0.90

const PICKUP_NAMES: Array[String] = ["Wood Scrap", "Salvage Metal", "Ration Pack", "Water Canteen", "Medkit"]

# 6 tree variants for E2 natural forest silhouette variety
const TREE_SPECIES_NAMES: Array[String] = [
	"spruce",
	"scots_pine",
	"broadleaf",
	"sapling_conifer",
	"sapling_broadleaf",
	"dead_snag"
]

# Deterministic grove centers (dense forest clusters) & small sunlit woodland glades
const GROVE_CENTERS: Array[Vector3] = [
	Vector3(-56.0, -48.0, 48.0), # Dense NW conifer/mixed stand
	Vector3( 12.0, -64.0, 52.0), # North ridge old-growth timber
	Vector3( 66.0, -34.0, 46.0), # NE mixed ridge woods
	Vector3(-72.0,  34.0, 44.0), # SW woodland beyond road
	Vector3( 58.0,  58.0, 52.0), # SE deep pine & hollow woods
	Vector3(-12.0,  76.0, 44.0), # South hollow margin stand
	Vector3( 96.0, -86.0, 44.0), # Far NE ridge pines
	Vector3(-98.0, -88.0, 46.0), # Far NW slope timber
	Vector3( 96.0,  86.0, 46.0)  # Far SE deep woodland
]

const GLADE_CLEARINGS: Array[Vector3] = [
	Vector3(-32.0, -24.0, 14.0), # NW sunlit trail glade
	Vector3( 36.0, -14.0, 12.5), # East woodland meadow opening
	Vector3( 16.0,  46.0, 14.5)  # South swale open grassy clearing
]

# Deterministic outer settlements spanning all quadrants of the 2 km x 2 km world.
# Shared identically by SectorManager (3D buildings), Minimap, and WorldMapScreen!
const OUTER_SETTLEMENTS: Array[Dictionary] = [
	{"id": "pinecrest", "name": "Pinecrest Village", "x": -256.0, "z": -256.0, "radius": 58.0, "style": "village", "sx": -1, "sz": -1, "count": 6, "link": Vector2(-256.0, 12.0)},
	{"id": "northgate", "name": "Northgate Outpost", "x": 16.0, "z": -508.0, "radius": 58.0, "style": "outpost", "sx": 0, "sz": -2, "count": 6, "link": Vector2(16.0, 14.0)},
	{"id": "cedar_hollow", "name": "Cedar Hollow", "x": 284.0, "z": -274.0, "radius": 54.0, "style": "hamlet", "sx": 1, "sz": -1, "count": 5, "link": Vector2(284.0, 14.0)},
	{"id": "ridgeview", "name": "Ridgeview Crossing", "x": 512.0, "z": -38.0, "radius": 64.0, "style": "town", "sx": 2, "sz": 0, "count": 7, "link": Vector2(512.0, 14.0)},
	{"id": "ashford", "name": "Ashford Station", "x": -512.0, "z": 36.0, "radius": 64.0, "style": "town", "sx": -2, "sz": 0, "count": 7, "link": Vector2(-512.0, 14.0)},
	{"id": "westfork", "name": "Westfork Farms", "x": -278.0, "z": 282.0, "radius": 60.0, "style": "farm", "sx": -1, "sz": 1, "count": 5, "link": Vector2(-278.0, 14.0)},
	{"id": "millpond", "name": "Millpond Landing", "x": 22.0, "z": 484.0, "radius": 58.0, "style": "village", "sx": 0, "sz": 2, "count": 6, "link": Vector2(22.0, 14.0)},
	{"id": "brambleton", "name": "Brambleton Ruins", "x": 506.0, "z": 476.0, "radius": 60.0, "style": "ruins", "sx": 2, "sz": 2, "count": 6, "link": Vector2(506.0, 14.0)},
	{"id": "ironworks", "name": "Old Ironworks", "x": -754.0, "z": -282.0, "radius": 66.0, "style": "industrial", "sx": -3, "sz": -1, "count": 5, "link": Vector2(-754.0, 14.0)},
	{"id": "highpass", "name": "Highpass Watch", "x": 748.0, "z": -506.0, "radius": 52.0, "style": "watch", "sx": 3, "sz": -2, "count": 4, "link": Vector2(512.0, -38.0)}
]

var trees: Array[Dictionary] = []
var rocks: Array[Dictionary] = []
var bushes: Array[Dictionary] = []
var fallen_logs: Array[Dictionary] = []
var stumps: Array[Dictionary] = []
var ferns: Array[Dictionary] = []
var grass_tufts: Array[Dictionary] = []
var branches: Array[Dictionary] = []
var stone_patches: Array[Dictionary] = []
var debris_items: Array[Dictionary] = []
var targets: Array[Dictionary] = []
var wall_boxes: Array[Dictionary] = []
var hero_props: Array[Dictionary] = []
var buildings_meta: Array[Dictionary] = []
var trees_by_variant: Array[int] = [0, 0, 0, 0, 0, 0]

var tree_chunks: Array = []
var rock_chunks: Array = []
var bush_chunks: Array = []
var log_chunks: Array = []
var stump_chunks: Array = []

var fern_chunks: Array = []
var grass_chunks: Array = []
var branch_chunks: Array = []
var stone_chunks: Array = []
var debris_chunks: Array = []

var _collision_cells: Array = []
var _tree_meta_cells: Array = []

func _init() -> void:
	var total_chunks: int = CHUNK_GRID * CHUNK_GRID
	for _i in range(total_chunks):
		tree_chunks.append([])
		rock_chunks.append([])
		bush_chunks.append([])
		log_chunks.append([])
		stump_chunks.append([])

	var total_detail: int = DETAIL_CHUNK_GRID * DETAIL_CHUNK_GRID
	for _i in range(total_detail):
		fern_chunks.append([])
		grass_chunks.append([])
		branch_chunks.append([])
		stone_chunks.append([])
		debris_chunks.append([])

	for _i in range(COLLISION_GRID * COLLISION_GRID):
		_collision_cells.append([])
		_tree_meta_cells.append([])

	_build_wall_colliders()
	_generate_world()

static func road_center_z(x: float) -> float:
	var curve: float = sin(x * 0.022) * 3.5 * clampf((absf(x) - 16.0) / 35.0, 0.0, 1.0)
	return ROAD_CENTER_Z + curve

static func sample_height(x: float, z: float) -> float:
	# Flat cleared pad around the roadside shelter, campfire & spawn clearing (preserved from E1)
	var dx_b: float = maxf(0.0, absf(x + 0.5) - 11.5)
	var dz_b: float = maxf(0.0, absf(z - 4.5) - 11.5)
	var dist_pad: float = sqrt(dx_b * dx_b + dz_b * dz_b)
	var rc_z: float = road_center_z(x)
	var road_d: float = maxf(0.0, absf(z - rc_z) - (ROAD_HALF_WIDTH + 3.0))
	var pad_blend: float = clampf(minf(dist_pad, road_d) / 24.0, 0.0, 1.0)
	pad_blend = pad_blend * pad_blend * (3.0 - 2.0 * pad_blend)

	# Varied countryside elevation: rolling swells, shallow southern creek hollow, rising woodland flanks
	var h: float = 0.0
	h += sin(x * 0.028 + 0.45) * cos(z * 0.024 - 0.25) * 3.1
	h += sin(x * 0.062 - z * 0.048) * 1.10
	h += cos((x + z) * 0.017 - 0.6) * 1.45

	# Gentle drainage swale / dry valley hollow south of the road
	var south_hollow: float = clampf((z - 30.0) / 28.0, 0.0, 1.0) * (1.0 - clampf((z - 92.0) / 32.0, 0.0, 1.0))
	var valley_x: float = exp(-pow((x - 14.0) / 56.0, 2.0))
	h -= south_hollow * valley_x * 2.1

	# Higher wooded ridge behind the shelter (north flank — stronger mountain backdrop)
	var north_ridge: float = clampf((-z - 22.0) / 48.0, 0.0, 1.0)
	h += north_ridge * north_ridge * 7.8

	# Preserve exact E1-E5 origin sector rim inside [-128, +128], then smoothly transition
	# into dramatic mountain ranges, rocky ridges, valleys & foothills across the 2 km world!
	var edge_d: float = maxf(absf(x), absf(z))
	var rim: float = clampf((edge_d - 84.0) / 44.0, 0.0, 1.0)
	var rim_fade_out: float = 1.0 - clampf((edge_d - 128.0) / 68.0, 0.0, 1.0)
	rim_fade_out = rim_fade_out * rim_fade_out * (3.0 - 2.0 * rim_fade_out)
	h += rim * rim * 8.4 * rim_fade_out

	# Dramatic multi-range mountains, ridges, cliffs & alpine valleys in outer sectors (seamless at ±128 m)
	if edge_d > 128.0:
		var outer_w: float = clampf((edge_d - 128.0) / 118.0, 0.0, 1.0)
		outer_w = outer_w * outer_w * (3.0 - 2.0 * outer_w)

		# Broad valley / ridge structure (ridged multifractal-like sine folds)
		var r1: float = 1.0 - absf(sin(x * 0.0044 + z * 0.0019 + 0.55))
		var r2: float = 1.0 - absf(sin(x * 0.0022 - z * 0.0048 + 1.35))
		var r3: float = 0.5 + 0.5 * sin(x * 0.0115 - z * 0.0092 + 0.7)
		var ridged: float = pow(r1 * 0.60 + r2 * 0.40, 1.45)

		# Rolling countryside hills + mid-scale ridges
		var macro_hill: float = sin(x * 0.0078 + 0.9) * cos(z * 0.0072 - 0.4) * 14.5
		macro_hill += sin((x - z) * 0.0048 + 1.3) * 9.5
		macro_hill += (r3 - 0.5) * 8.5

		# Dramatic outer mountain massifs (clearly visible from spawn across all 4 horizons)
		var mtn_ring: float = clampf((edge_d - 220.0) / 520.0, 0.0, 1.0)
		mtn_ring = mtn_ring * mtn_ring * (2.4 - 1.4 * mtn_ring)
		var north_range: float = clampf((-z - 190.0) / 420.0, 0.0, 1.0)
		var east_range: float = clampf((x - 290.0) / 480.0, 0.0, 1.0)
		var west_range: float = clampf((-x - 310.0) / 480.0, 0.0, 1.0)
		var south_range: float = clampf((z - 280.0) / 460.0, 0.0, 1.0)
		var range_boost: float = maxf(maxf(north_range * 1.15, east_range * 0.96), maxf(west_range * 0.92, south_range * 0.84))
		var peak_h: float = (ridged * (38.0 + 54.0 * range_boost) + mtn_ring * 24.0)

		# Carve gentle highway valley pass so main E-W road stays scenic and drivable
		var road_pass_d: float = absf(z - rc_z)
		var pass_carve: float = 1.0 - clampf((road_pass_d - 18.0) / 96.0, 0.0, 1.0)
		pass_carve = pass_carve * pass_carve * (3.0 - 2.0 * pass_carve)

		# Carve broad river valley along sx == 0 so Millbrook Creek winds through natural gorges
		var rv_d: float = absf(x - river_center_x(z))
		var rv_carve: float = 1.0 - clampf((rv_d - 22.0) / 88.0, 0.0, 1.0)
		rv_carve = rv_carve * rv_carve * (3.0 - 2.0 * rv_carve)

		var valley_atten: float = (1.0 - pass_carve * 0.84) * (1.0 - rv_carve * 0.72)
		h += (macro_hill * 0.55 + (macro_hill * 0.45 + peak_h) * valley_atten) * outer_w

		# Dramatic outer perimeter mountain walls framing the 2,000 m x 2,000 m world boundary
		var world_rim: float = clampf((edge_d - 840.0) / 184.0, 0.0, 1.0)
		h += world_rim * world_rim * (38.0 + 26.0 * ridged)

	# Keep road subtly banked/flat across terrain swells & mountain passes
	var base_elev: float = maxf(0.0, (h + 1.85) * pad_blend)
	var road_bank: float = clampf(1.0 - maxf(0.0, absf(z - rc_z) - ROAD_HALF_WIDTH) / 11.0, 0.0, 1.0)
	var road_elev: float = maxf(0.0, (sin(x * 0.015) * 1.45 + 0.55 + sin(x * 0.0042) * 3.8) * clampf((absf(x) - 18.0) / 48.0, 0.0, 1.0))
	var elev: float = lerpf(base_elev, road_elev, road_bank * 0.90)

	# Smooth flat graded pads under each outer settlement so buildings sit cleanly on terrain
	if edge_d > 140.0:
		for st_info in OUTER_SETTLEMENTS:
			var sdx: float = x - float(st_info["x"])
			var sdz: float = z - float(st_info["z"])
			var sr: float = float(st_info["radius"])
			var sd: float = sqrt(sdx * sdx + sdz * sdz)
			if sd < sr + 32.0:
				var sw: float = 1.0 - clampf((sd - sr * 0.72) / (sr * 0.28 + 32.0), 0.0, 1.0)
				sw = sw * sw * (3.0 - 2.0 * sw)
				var s_target: float = clampf(elev * 0.35 + 2.6, 1.4, 18.0)
				if str(st_info["style"]) == "watch":
					s_target = clampf(elev * 0.55 + 10.0, 8.0, 34.0)
				elev = lerpf(elev, s_target, sw * 0.92)

	# E3: Gently grade the abandoned town plateau so streets, curbs, and foundations never float
	var tdx: float = maxf(0.0, maxf(TOWN_MIN_X - x, x - TOWN_MAX_X))
	var tdz: float = maxf(0.0, maxf(TOWN_MIN_Z - z, z - TOWN_MAX_Z))
	var t_dist: float = sqrt(tdx * tdx + tdz * tdz)
	if t_dist < TOWN_BLEND_DIST:
		var tw: float = 1.0 - clampf(t_dist / TOWN_BLEND_DIST, 0.0, 1.0)
		tw = tw * tw * (3.0 - 2.0 * tw)
		elev = lerpf(elev, TOWN_TARGET_ELEV, tw)

	# E4: Grade Westgate Depot industrial yard plateau
	var idx_d: float = maxf(0.0, maxf(IND_MIN_X - x, x - IND_MAX_X))
	var idz_d: float = maxf(0.0, maxf(IND_MIN_Z - z, z - IND_MAX_Z))
	var i_dist: float = sqrt(idx_d * idx_d + idz_d * idz_d)
	if i_dist < IND_BLEND_DIST:
		var iw: float = 1.0 - clampf(i_dist / IND_BLEND_DIST, 0.0, 1.0)
		iw = iw * iw * (3.0 - 2.0 * iw)
		elev = lerpf(elev, IND_TARGET_ELEV, iw)

	# E4: Grade Oakridge Farms gently rolling agricultural plateau
	var fdx_d: float = maxf(0.0, maxf(FARM_MIN_X - x, x - FARM_MAX_X))
	var fdz_d: float = maxf(0.0, maxf(FARM_MIN_Z - z, z - FARM_MAX_Z))
	var f_dist: float = sqrt(fdx_d * fdx_d + fdz_d * fdz_d)
	if f_dist < FARM_BLEND_DIST:
		var fw: float = 1.0 - clampf(f_dist / FARM_BLEND_DIST, 0.0, 1.0)
		fw = fw * fw * (3.0 - 2.0 * fw)
		var farm_ripple: float = sin(x * 0.04) * cos(z * 0.035) * 0.14
		elev = lerpf(elev, FARM_TARGET_ELEV + farm_ripple, fw)

	# E4: Gently grade the southern farm-to-east dirt link corridor so both bridge ramps stay low-pitch
	if x >= -48.0 and x <= 2.0:
		var fld_z: float = absf(z - FARM_EAST_LINK_Z)
		if fld_z < 14.0:
			var ftw_z: float = 1.0 - clampf((fld_z - 3.0) / 11.0, 0.0, 1.0)
			ftw_z = ftw_z * ftw_z * (3.0 - 2.0 * ftw_z)
			var end_fade: float = clampf(minf(x + 48.0, 2.0 - x) / 10.0, 0.0, 1.0)
			elev = lerpf(elev, BRIDGE_FARM_Y, ftw_z * end_fade)

	# E4: Carve Millbrook Creek riverbed cleanly below WATER_LEVEL (-0.35 m)
	var r_cx: float = river_center_x(z)
	var r_hw: float = river_half_width(z)
	var r_abs: float = absf(x - r_cx)
	if r_abs < r_hw + 5.5:
		var bank_t: float = 1.0 - clampf(r_abs / (r_hw + 5.5), 0.0, 1.0)
		var carve: float = bank_t * bank_t * (3.0 - 2.0 * bank_t)
		var bed_y: float = WATER_LEVEL - 0.92 if r_abs < r_hw * 0.68 else WATER_LEVEL - 0.25
		elev = lerpf(elev, bed_y, carve)

	# E4: Carve shallow east-west farm irrigation drainage ditch draining into the river
	if x >= DITCH_MIN_X - 2.0 and x <= DITCH_MAX_X + 3.0:
		var dd: float = absf(z - DITCH_Z)
		if dd < DITCH_HALF_W + 2.0:
			var dt: float = 1.0 - clampf(dd / (DITCH_HALF_W + 2.0), 0.0, 1.0)
			dt = dt * dt * (3.0 - 2.0 * dt)
			var ditch_y: float = WATER_LEVEL - 0.42
			elev = lerpf(elev, ditch_y, dt * 0.92)
	return elev

static func river_center_x(z: float) -> float:
	return -28.0 + sin(z * 0.045) * 6.5

static func river_half_width(z: float) -> float:
	return 4.8 + sin(z * 0.08 + 1.2) * 0.7

static func is_in_river(x: float, z: float, margin: float = 0.0) -> bool:
	return absf(x - river_center_x(z)) <= river_half_width(z) + margin

static func is_in_ditch(x: float, z: float, margin: float = 0.0) -> bool:
	return x >= DITCH_MIN_X - margin and x <= DITCH_MAX_X + margin and absf(z - DITCH_Z) <= DITCH_HALF_W + margin

static func bridge_deck_height(x: float, z: float) -> float:
	## Returns exact walkable/drivable bridge deck elevation at (x, z), or -99.0 if off all bridges.
	var h: float = -99.0
	# 1. Main concrete road bridge (drivable)
	var mdx: float = absf(x - BRIDGE_MAIN_X)
	if mdx <= BRIDGE_MAIN_HALF_L and absf(z - BRIDGE_MAIN_Z) <= BRIDGE_MAIN_HALF_W:
		if mdx <= BRIDGE_MAIN_FLAT_HALF_L:
			h = maxf(h, BRIDGE_MAIN_Y)
		else:
			var end_x: float = BRIDGE_MAIN_X + (BRIDGE_MAIN_HALF_L if x >= BRIDGE_MAIN_X else -BRIDGE_MAIN_HALF_L)
			var end_y: float = sample_height(end_x, BRIDGE_MAIN_Z)
			var t: float = 1.0 - clampf((mdx - BRIDGE_MAIN_FLAT_HALF_L) / (BRIDGE_MAIN_HALF_L - BRIDGE_MAIN_FLAT_HALF_L), 0.0, 1.0)
			h = maxf(h, lerpf(end_y, BRIDGE_MAIN_Y, t))
	# 2. Pedestrian timber footbridge
	var pdx: float = absf(x - BRIDGE_PED_X)
	if pdx <= BRIDGE_PED_HALF_L and absf(z - BRIDGE_PED_Z) <= BRIDGE_PED_HALF_W:
		if pdx <= BRIDGE_PED_FLAT_HALF_L:
			h = maxf(h, BRIDGE_PED_Y)
		else:
			var end_px: float = BRIDGE_PED_X + (BRIDGE_PED_HALF_L if x >= BRIDGE_PED_X else -BRIDGE_PED_HALF_L)
			var end_py: float = sample_height(end_px, BRIDGE_PED_Z)
			var pt: float = 1.0 - clampf((pdx - BRIDGE_PED_FLAT_HALF_L) / (BRIDGE_PED_HALF_L - BRIDGE_PED_FLAT_HALF_L), 0.0, 1.0)
			h = maxf(h, lerpf(end_py, BRIDGE_PED_Y, pt))
	# 3. Southern farm timber bridge (drivable)
	var fdx: float = absf(x - BRIDGE_FARM_X)
	if fdx <= BRIDGE_FARM_HALF_L and absf(z - BRIDGE_FARM_Z) <= BRIDGE_FARM_HALF_W:
		if fdx <= BRIDGE_FARM_FLAT_HALF_L:
			h = maxf(h, BRIDGE_FARM_Y)
		else:
			var end_fx: float = BRIDGE_FARM_X + (BRIDGE_FARM_HALF_L if x >= BRIDGE_FARM_X else -BRIDGE_FARM_HALF_L)
			var end_fy: float = sample_height(end_fx, BRIDGE_FARM_Z)
			var ft: float = 1.0 - clampf((fdx - BRIDGE_FARM_FLAT_HALF_L) / (BRIDGE_FARM_HALF_L - BRIDGE_FARM_FLAT_HALF_L), 0.0, 1.0)
			h = maxf(h, lerpf(end_fy, BRIDGE_FARM_Y, ft))
	# 4. Farm road wooden culvert deck crossing irrigation ditch
	if absf(x - FARM_ROAD_X) <= 3.2 and absf(z - DITCH_Z) <= 2.4:
		h = maxf(h, FARM_TARGET_ELEV + 0.06)
	return h

static func is_on_bridge(x: float, z: float) -> bool:
	return bridge_deck_height(x, z) > -50.0

static func sample_support_height(x: float, z: float) -> float:
	## Unified height query for player feet & vehicle wheels so bridges support movement smoothly!
	if _city_height_cb.is_valid():
		return float(_city_height_cb.call(x, z))
	return maxf(sample_height(x, z), bridge_deck_height(x, z))

static func road_factor(x: float, z: float) -> float:
	var dist: float = absf(z - road_center_z(x))
	var main_f: float = 0.0
	if dist < ROAD_HALF_WIDTH + 1.35:
		main_f = 1.0 if dist <= ROAD_HALF_WIDTH - 0.35 else 1.0 - clampf((dist - (ROAD_HALF_WIDTH - 0.35)) / 1.7, 0.0, 1.0)
	# E4 Secondary paved Industrial access spur (x = -68, z = -12..14)
	var ind_f: float = 0.0
	if z >= IND_ROAD_MIN_Z - 2.0 and z <= IND_ROAD_MAX_Z + 1.0:
		var id: float = absf(x - IND_ROAD_X)
		if id < IND_ROAD_HALF_W + 1.2:
			ind_f = 1.0 if id <= IND_ROAD_HALF_W - 0.3 else 1.0 - clampf((id - (IND_ROAD_HALF_W - 0.3)) / 1.5, 0.0, 1.0)
	# E4 Dirt Farm main lane (x = -68, z = 14..82)
	var farm_f: float = 0.0
	if z >= FARM_ROAD_MIN_Z - 1.0 and z <= FARM_ROAD_MAX_Z + 1.0:
		var fd: float = absf(x - FARM_ROAD_X)
		if fd < 3.4:
			farm_f = 1.0 if fd <= 2.1 else 1.0 - clampf((fd - 2.1) / 1.3, 0.0, 1.0)
	# E4 East farm dirt connector crossing South Farm Bridge (z = 54, x = -68..16)
	var flink_f: float = 0.0
	if x >= FARM_ROAD_X - 1.0 and x <= 18.0:
		var fld: float = absf(z - FARM_EAST_LINK_Z)
		if fld < 3.4:
			flink_f = (1.0 if fld <= 2.0 else 1.0 - clampf((fld - 2.0) / 1.4, 0.0, 1.0)) * 0.96
	# Outer settlement connecting dirt/gravel tracks so all villages link to the highway
	var track_f: float = secondary_road_factor(x, z)
	return clampf(maxf(maxf(maxf(main_f, ind_f), maxf(farm_f, flink_f)), track_f), 0.0, 1.0)

static func secondary_road_factor(x: float, z: float) -> float:
	if maxf(absf(x), absf(z)) < 118.0:
		return 0.0
	var p := Vector2(x, z)
	var best: float = 0.0
	for st_info in OUTER_SETTLEMENTS:
		var a := Vector2(float(st_info["x"]), float(st_info["z"]))
		var b: Vector2 = st_info["link"]
		var d: float = _dist_to_segment(p, a, b)
		if d < 4.4:
			var w: float = (1.0 if d <= 2.2 else 1.0 - clampf((d - 2.2) / 2.2, 0.0, 1.0)) * 0.88
			best = maxf(best, w)
	return best

static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var denom: float = maxf(ab.length_squared(), 0.0001)
	var t: float = clampf((p - a).dot(ab) / denom, 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func dirt_path_factor(x: float, z: float) -> float:
	var p := Vector2(x, z)
	# E1 entry trail connecting curving road -> spawn -> campfire -> shelter doorway
	var d_entry: float = _dist_to_segment(p, Vector2(0.0, 12.6), Vector2(0.0, 3.6))
	var d_fire: float = _dist_to_segment(p, Vector2(0.0, 7.6), CAMPFIRE_POS)
	var d_spawn: float = _dist_to_segment(p, Vector2(-3.6, 11.4), Vector2(0.5, 7.4))

	# E1 branching NW trail past fallen log & mossy stump -> E2 sunlit NW glade
	var d_nw1: float = _dist_to_segment(p, Vector2(-3.2, 8.2), Vector2(-11.0, 3.2))
	var d_nw2: float = _dist_to_segment(p, Vector2(-11.0, 3.2), Vector2(-20.0, -8.5))
	var d_nw3: float = _dist_to_segment(p, Vector2(-20.0, -8.5), Vector2(-32.0, -24.0))

	# E2 North Ridge loop trail connecting NW glade up through dense north stand to East glade
	var d_nr1: float = _dist_to_segment(p, Vector2(-32.0, -24.0), Vector2(-14.0, -44.0))
	var d_nr2: float = _dist_to_segment(p, Vector2(-14.0, -44.0), Vector2(14.0, -46.0))
	var d_nr3: float = _dist_to_segment(p, Vector2(14.0, -46.0), Vector2(36.0, -14.0))

	# E2 East Woodland path connecting shelter clearing -> mossy boulders -> East glade
	var d_e1: float = _dist_to_segment(p, Vector2(6.5, 6.2), Vector2(18.0, 1.5))
	var d_e2: float = _dist_to_segment(p, Vector2(18.0, 1.5), Vector2(36.0, -14.0))

	# E2 South Hollow track crossing dirt road into southern valley pine glade & linking to South Farm Bridge
	var d_s1: float = _dist_to_segment(p, Vector2(4.0, 15.6), Vector2(10.5, 29.0))
	var d_s2: float = _dist_to_segment(p, Vector2(10.5, 29.0), Vector2(16.0, 46.0))
	var d_s3: float = _dist_to_segment(p, Vector2(16.0, 46.0), Vector2(14.0, FARM_EAST_LINK_Z))

	# E4 Pedestrian footpath linking Industrial east gate across timber footbridge to NW trail
	var d_ped: float = _dist_to_segment(p, Vector2(-46.0, BRIDGE_PED_Z), Vector2(-18.0, BRIDGE_PED_Z))
	var d_ped2: float = _dist_to_segment(p, Vector2(-18.0, BRIDGE_PED_Z), Vector2(-20.0, -8.5))

	var d_main_path: float = minf(minf(d_entry, d_fire), d_spawn)
	var d_forest_trail: float = minf(
		minf(minf(d_nw1, d_nw2), minf(d_nw3, d_nr1)),
		minf(minf(d_nr2, d_nr3), minf(minf(d_e1, d_e2), minf(minf(d_s1, d_s2), minf(d_s3, minf(d_ped, d_ped2)))))
	)
	var main_w: float = 1.0 - clampf((d_main_path - 1.15) / 2.25, 0.0, 1.0)
	var trail_w: float = (1.0 - clampf((d_forest_trail - 0.85) / 1.85, 0.0, 1.0)) * 0.84

	# Worn earth pad directly around shelter & fire pit clearing
	var shelter_d: float = p.distance_to(Vector2(0.2, 5.2))
	var pad_w: float = (1.0 - clampf((shelter_d - 4.2) / 7.8, 0.0, 1.0)) * 0.85
	var fire_pad: float = (1.0 - clampf((p.distance_to(CAMPFIRE_POS) - 1.4) / 2.6, 0.0, 1.0)) * 0.92
	return clampf(maxf(maxf(main_w, trail_w), maxf(pad_w, fire_pad)), 0.0, 1.0)

static func woodland_density(x: float, z: float) -> float:
	## Smooth analytical forest clustering value in [0..1] shared by placement, terrain splat & telemetry.
	var p := Vector2(x, z)
	var grove_w: float = 0.0
	for g in GROVE_CENTERS:
		var d: float = p.distance_to(Vector2(g.x, g.y)) / g.z
		if d < 1.35:
			var t: float = clampf(1.0 - d / 1.35, 0.0, 1.0)
			grove_w = maxf(grove_w, t * t * (3.0 - 2.0 * t))

	# Organic wave breakup so groves never form geometric circles
	var breakup: float = 0.5 + 0.5 * (sin(x * 0.048 + 0.8) * cos(z * 0.042 - 0.5))
	var edge_forest: float = clampf((maxf(absf(x), absf(z)) - 52.0) / 44.0, 0.0, 1.0) * 0.68
	var density: float = clampf(0.32 + grove_w * 0.64 + (breakup - 0.5) * 0.24 + edge_forest, 0.0, 1.0)

	# E6 outer sector macro biome modulation — lush forests sweeping hills, valleys & mountain flanks
	var edge_d: float = maxf(absf(x), absf(z))
	if edge_d > 128.0:
		var blend_out: float = clampf((edge_d - 128.0) / 64.0, 0.0, 1.0)
		var macro_bio: float = 0.5 + 0.5 * sin(x * 0.0068 + 0.5) * cos(z * 0.0064 - 0.9)
		var detail_bio: float = 0.5 + 0.5 * sin(x * 0.022 - z * 0.018 + 1.4)
		var elev_here: float = sample_height(x, z)
		var treeline_fade: float = 1.0 - clampf((elev_here - 56.0) / 40.0, 0.0, 0.72)
		var outer_d: float = clampf((0.36 + macro_bio * 0.54 + (detail_bio - 0.5) * 0.28) * treeline_fade, 0.14, 0.98)
		# Keep settlement yards lightly open around buildings
		for st_info in OUTER_SETTLEMENTS:
			var sdx: float = x - float(st_info["x"])
			var sdz: float = z - float(st_info["z"])
			var sr: float = float(st_info["radius"]) * 0.72
			var sd: float = sqrt(sdx * sdx + sdz * sdz)
			if sd < sr:
				outer_d *= lerpf(0.18, 1.0, clampf(sd / sr, 0.0, 1.0))
		density = lerpf(density, outer_d, blend_out)

	# Carve natural small sunlit glades between clusters
	for cl in GLADE_CLEARINGS:
		var gd: float = p.distance_to(Vector2(cl.x, cl.y))
		var cut: float = 1.0 - clampf((gd - cl.z * 0.45) / (cl.z * 0.65), 0.0, 1.0)
		density *= (1.0 - cut * 0.86)

	# Keep main shelter clearing & road corridor open
	var sh_d: float = p.distance_to(Vector2(0.0, 4.0))
	var sh_cut: float = 1.0 - clampf((sh_d - 11.5) / 10.5, 0.0, 1.0)
	density *= (1.0 - sh_cut * 0.96)
	density *= (1.0 - clampf(road_factor(x, z) * 1.4, 0.0, 1.0))
	return clampf(density, 0.0, 1.0)

static func is_in_town(x: float, z: float, margin: float = 0.0) -> bool:
	return x >= TOWN_MIN_X - margin and x <= TOWN_MAX_X + margin and z >= TOWN_MIN_Z - margin and z <= TOWN_MAX_Z + margin

static func is_in_industrial(x: float, z: float, margin: float = 0.0) -> bool:
	return x >= IND_MIN_X - margin and x <= IND_MAX_X + margin and z >= IND_MIN_Z - margin and z <= IND_MAX_Z + margin

static func is_in_farm(x: float, z: float, margin: float = 0.0) -> bool:
	return x >= FARM_MIN_X - margin and x <= FARM_MAX_X + margin and z >= FARM_MIN_Z - margin and z <= FARM_MAX_Z + margin

static func is_in_any_district(x: float, z: float, margin: float = 0.0) -> bool:
	return is_in_town(x, z, margin) or is_in_industrial(x, z, margin) or is_in_farm(x, z, margin) or is_in_river(x, z, margin) or is_in_ditch(x, z, margin)

static func is_in_spawn_sightline(x: float, z: float) -> bool:
	## Keeps the natural roadside view corridor from spawn -> parked car -> town entrance unobstructed.
	return x >= 5.0 and x <= TOWN_MIN_X + 2.0 and z >= 4.0 and z <= 25.0

static func is_on_paved_road(x: float, z: float) -> bool:
	if _city_paved_cb.is_valid():
		return bool(_city_paved_cb.call(x, z))
	if x >= PAVED_ROAD_START_X and x <= PAVED_ROAD_END_X:
		if absf(z - road_center_z(x)) <= ROAD_HALF_WIDTH + 0.9:
			return true
	if z >= CROSS_STREET_MIN_Z and z <= CROSS_STREET_MAX_Z:
		if absf(x - CROSS_STREET_X) <= CROSS_STREET_HALF_W + 0.6:
			return true
	# E4 paved main road west bridge & industrial depot access spur
	if absf(x - BRIDGE_MAIN_X) <= BRIDGE_MAIN_HALF_L and absf(z - BRIDGE_MAIN_Z) <= BRIDGE_MAIN_HALF_W:
		return true
	if z >= IND_ROAD_MIN_Z and z <= IND_ROAD_MAX_Z and absf(x - IND_ROAD_X) <= IND_ROAD_HALF_W + 0.6:
		return true
	if is_in_industrial(x, z, -2.0):
		return true
	return false

static func sample_surface_type(x: float, z: float) -> String:
	if _city_surface_cb.is_valid():
		return str(_city_surface_cb.call(x, z))
	if is_on_paved_road(x, z):
		return "asphalt"
	if is_on_bridge(x, z):
		return "gravel"
	if is_in_river(x, z, -0.5) and not is_on_bridge(x, z):
		return "water"
	if road_factor(x, z) > 0.25 or dirt_path_factor(x, z) > 0.32:
		return "gravel"
	return "grass"

static func find_nearest_road_point(pos: Vector2) -> Dictionary:
	## Returns nearest clear main-road (across full 2 km E-W corridor), town cross-street, depot spur, or farm lane point.
	if _city_nearest_road_cb.is_valid():
		return _city_nearest_road_cb.call(pos) as Dictionary
	var cx: float = clampf(pos.x, -WORLD_PLAYER_BOUND + 6.0, WORLD_PLAYER_BOUND - 6.0)
	var main_pt := Vector2(cx, road_center_z(cx))
	var best_pt: Vector2 = main_pt
	var best_yaw: float = PI * 0.5
	var best_d: float = pos.distance_to(main_pt)

	var cz: float = clampf(pos.y, CROSS_STREET_MIN_Z + 3.0, CROSS_STREET_MAX_Z - 3.0)
	var cross_pt := Vector2(CROSS_STREET_X, cz)
	var d_cross: float = pos.distance_to(cross_pt)
	if d_cross < best_d:
		best_pt = cross_pt; best_yaw = 0.0; best_d = d_cross

	var iz: float = clampf(pos.y, IND_ROAD_MIN_Z + 4.0, FARM_ROAD_MAX_Z - 4.0)
	var ind_pt := Vector2(IND_ROAD_X, iz)
	var d_ind: float = pos.distance_to(ind_pt)
	if d_ind < best_d:
		best_pt = ind_pt; best_yaw = 0.0; best_d = d_ind

	var fx: float = clampf(pos.x, FARM_ROAD_X + 2.0, 12.0)
	var link_pt := Vector2(fx, FARM_EAST_LINK_Z)
	var d_link: float = pos.distance_to(link_pt)
	if d_link < best_d:
		best_pt = link_pt; best_yaw = PI * 0.5; best_d = d_link

	return {"pos": best_pt, "yaw": best_yaw, "dist": best_d}

static func classify_forest_zone(x: float, z: float) -> String:
	if is_in_town(x, z, 2.0):
		return "town"
	if is_in_industrial(x, z, 2.0):
		return "industrial"
	if is_in_farm(x, z, 2.0):
		return "farm"
	if is_in_river(x, z, 4.0):
		return "river"
	if road_factor(x, z) > 0.35:
		return "roadside"
	if Vector2(x, z - 4.5).length() < 15.5:
		return "open_clearing"
	var d: float = woodland_density(x, z)
	if d >= 0.64:
		return "dense_forest"
	if d >= 0.34:
		return "woodland"
	return "open_clearing"

static func forest_floor_factor(x: float, z: float) -> float:
	# Fallen leaf litter & woodland loam tied directly to actual grove density
	var d: float = woodland_density(x, z)
	var patch_noise: float = 0.5 + 0.5 * (sin(x * 0.055 + 1.1) * cos(z * 0.049 - 0.7))
	var road_clear: float = 1.0 - clampf(road_factor(x, z) * 1.4, 0.0, 1.0)
	var trail_clear: float = 1.0 - clampf(dirt_path_factor(x, z) * 0.72, 0.0, 1.0)
	return clampf((d * 0.88 + patch_noise * 0.22 * d) * road_clear * trail_clear, 0.0, 0.94)

static func rock_slope_factor(x: float, z: float) -> float:
	var h0: float = sample_height(x, z)
	var hx: float = sample_height(x + 2.0, z) - h0
	var hz: float = sample_height(x, z + 2.0) - h0
	var slope: float = sqrt(hx * hx + hz * hz) / 2.0
	var slope_w: float = clampf((slope - 0.19) / 0.24, 0.0, 1.0)
	var ridge_w: float = clampf((h0 - 16.0) / 24.0, 0.0, 1.0) * 0.88
	var cliff_w: float = clampf((h0 - 42.0) / 18.0, 0.0, 1.0) * 0.95
	var origin_ridge: float = clampf((h0 - 5.2) / 4.0, 0.0, 1.0) * 0.55 if maxf(absf(x), absf(z)) < 140.0 else 0.0
	# Subtle rocky outcrops along woodland flanks
	var outcrop: float = maxf(0.0, sin(x * 0.095 + 0.7) * cos(z * 0.088 - 1.3) - 0.72) * 1.5
	return clampf(maxf(maxf(slope_w, ridge_w), maxf(maxf(cliff_w, origin_ridge), outcrop)), 0.0, 0.96)

static func chunk_index_for(x: float, z: float) -> int:
	var cx: int = clampi(int((x + HALF_WORLD) / CHUNK_SIZE), 0, CHUNK_GRID - 1)
	var cz: int = clampi(int((z + HALF_WORLD) / CHUNK_SIZE), 0, CHUNK_GRID - 1)
	return cz * CHUNK_GRID + cx

static func detail_chunk_index_for(x: float, z: float) -> int:
	var cx: int = clampi(int((x + HALF_WORLD) / DETAIL_CHUNK_SIZE), 0, DETAIL_CHUNK_GRID - 1)
	var cz: int = clampi(int((z + HALF_WORLD) / DETAIL_CHUNK_SIZE), 0, DETAIL_CHUNK_GRID - 1)
	return cz * DETAIL_CHUNK_GRID + cx

static func world_to_sector(x: float, z: float) -> Vector2i:
	## Origin (0,0) covers [-128, +128]; 8x8 grid spans [-4..3, -4..3] = [-1024, +1024].
	var sx: int = clampi(int(floor((x + SECTOR_HALF) / SECTOR_SIZE)), SECTOR_GRID_MIN, SECTOR_GRID_MAX)
	var sz: int = clampi(int(floor((z + SECTOR_HALF) / SECTOR_SIZE)), SECTOR_GRID_MIN, SECTOR_GRID_MAX)
	return Vector2i(sx, sz)

static func is_valid_sector(c: Vector2i) -> bool:
	return c.x >= SECTOR_GRID_MIN and c.x <= SECTOR_GRID_MAX and c.y >= SECTOR_GRID_MIN and c.y <= SECTOR_GRID_MAX

static func sector_id(c: Vector2i) -> String:
	return "sec_%d_%d" % [c.x, c.y]

static func sector_center(c: Vector2i) -> Vector2:
	return Vector2(float(c.x) * SECTOR_SIZE, float(c.y) * SECTOR_SIZE)

static func sector_bounds(c: Vector2i) -> Rect2:
	var ctr: Vector2 = sector_center(c)
	return Rect2(ctr.x - SECTOR_HALF, ctr.y - SECTOR_HALF, SECTOR_SIZE, SECTOR_SIZE)

static func get_settlement_in_sector(sx: int, sz: int) -> Dictionary:
	for st_info in OUTER_SETTLEMENTS:
		if int(st_info["sx"]) == sx and int(st_info["sz"]) == sz:
			return st_info
	return {}

static func get_sector_buildings(sx: int, sz: int) -> Array[Dictionary]:
	## Single deterministic source of truth for outer-sector buildings shared by SectorManager, Minimap & WorldMapScreen!
	var out: Array[Dictionary] = []
	if sx == 0 and sz == 0:
		return out
	var biome: String = sector_biome(sx, sz)
	var ctr: Vector2 = sector_center(Vector2i(sx, sz))
	var rng := SeededRng.new(SeededRng.hash_sector_seed(WORLD_SEED + 7, sx, sz))
	var st_info: Dictionary = get_settlement_in_sector(sx, sz)
	if not st_info.is_empty():
		var scx: float = float(st_info["x"])
		var scz: float = float(st_info["z"])
		var style: String = str(st_info["style"])
		var count: int = int(st_info["count"])
		var placed: Array[Vector2] = []
		var ring_ang0: float = rng.range_float(0.0, TAU)
		for i in range(count):
			var dist_r: float = rng.range_float(12.0, 26.0) if i < 2 else rng.range_float(22.0, 44.0)
			var ang: float = ring_ang0 + float(i) * (TAU / float(count)) + rng.range_float(-0.24, 0.24)
			var bx: float = scx + cos(ang) * dist_r
			var bz: float = scz + sin(ang) * dist_r
			# Keep buildings off main highway & secondary tracks
			for _k in range(6):
				if road_factor(bx, bz) < 0.08:
					var ok_sp: bool = true
					for prev in placed:
						if prev.distance_to(Vector2(bx, bz)) < 14.5:
							ok_sp = false
							break
					if ok_sp:
						break
				ang += 0.42
				bx = scx + cos(ang) * (dist_r + 5.0)
				bz = scz + sin(ang) * (dist_r + 5.0)
			var by: float = sample_height(bx, bz)
			var yaw: float = atan2(scx - bx, scz - bz) + rng.range_float(-0.22, 0.22)
			var kind: String = "cottage"
			var bw: float = rng.range_float(8.2, 10.6)
			var bd: float = rng.range_float(6.6, 8.2)
			var bh: float = rng.range_float(3.4, 4.1)
			if style == "industrial":
				var ind_kinds: Array[String] = ["warehouse", "warehouse", "shop", "ruin", "shed"]
				kind = ind_kinds[i % ind_kinds.size()]
				if kind == "warehouse":
					bw = rng.range_float(14.0, 18.0); bd = rng.range_float(9.5, 12.0); bh = rng.range_float(5.6, 6.8)
			elif style == "farm":
				var frm_kinds: Array[String] = ["barn", "two_storey", "shed", "cottage", "ruin"]
				kind = frm_kinds[i % frm_kinds.size()]
				if kind == "barn":
					bw = 12.6; bd = 9.2; bh = 4.9
				elif kind == "two_storey":
					bw = 10.4; bd = 8.4; bh = 6.2
			elif style == "watch":
				var wt_kinds: Array[String] = ["watchtower", "cottage", "shed", "ruin"]
				kind = wt_kinds[i % wt_kinds.size()]
				if kind == "watchtower":
					bw = 5.4; bd = 5.4; bh = 11.2
			elif style == "ruins":
				var rn_kinds: Array[String] = ["ruin", "two_storey", "cottage", "shop", "ruin", "shed"]
				kind = rn_kinds[i % rn_kinds.size()]
				if kind == "two_storey":
					bw = 10.2; bd = 8.0; bh = 6.2
			elif style == "town":
				var tn_kinds: Array[String] = ["shop", "two_storey", "gas_canopy", "cottage", "ruin", "barn", "shed"]
				kind = tn_kinds[i % tn_kinds.size()]
				if kind == "two_storey":
					bw = 10.6; bd = 8.2; bh = 6.2
				elif kind == "shop":
					bw = 11.2; bd = 8.0; bh = 4.2
			else:
				var vg_kinds: Array[String] = ["two_storey", "cottage", "shop", "shed", "ruin", "barn"]
				kind = vg_kinds[i % vg_kinds.size()]
				if kind == "two_storey":
					bw = 10.2; bd = 8.0; bh = 6.1
				elif kind == "barn":
					bw = 11.8; bd = 8.6; bh = 4.6
			placed.append(Vector2(bx, bz))
			out.append({
				"id": "%s_%d" % [str(st_info["id"]), i],
				"settlement": str(st_info["name"]),
				"kind": kind,
				"x": bx, "y": by, "z": bz,
				"w": bw, "d": bd, "h": bh,
				"rot_y": yaw,
				"enterable": (i == 0 and (kind == "cottage" or kind == "barn" or kind == "shed"))
			})
		# Add 2-3 utility/fence poles around settlement entry road
		for pi in range(3):
			var px: float = scx + (-32.0 + float(pi) * 32.0)
			var pz: float = scz - 22.0 + rng.range_float(-4.0, 4.0)
			out.append({"kind": "pole", "x": px, "y": sample_height(px, pz), "z": pz, "w": 0.28, "d": 0.28, "h": 7.6, "rot_y": 0.0})
		return out

	# Non-settlement sectors: utility poles on highway + scattered rural homesteads/cabins/ruins
	var hseed: int = SeededRng.hash_sector_seed(WORLD_SEED + 7, sx, sz)
	if biome == "highway_corridor" and abs(sx) >= 1:
		for pi in range(5):
			var px: float = ctr.x - SECTOR_HALF + 26.0 + float(pi) * 51.0
			var pz: float = road_center_z(px) - 7.8
			out.append({"kind": "pole", "x": px, "y": sample_height(px, pz), "z": pz, "w": 0.28, "d": 0.28, "h": 7.6, "rot_y": 0.0})
		for li in range(3):
			var side: float = -1.0 if ((hseed + li) % 2 == 0) else 1.0
			var ux: float = ctr.x + (-72.0 + float(li) * 72.0) + rng.range_float(-18.0, 18.0)
			var uz: float = road_center_z(ux) + side * rng.range_float(18.0, 38.0)
			var kinds_hw: Array[String] = ["gas_canopy", "barn", "cottage", "shop", "ruin", "two_storey"]
			var k_hw: String = kinds_hw[abs(hseed + li * 3) % kinds_hw.size()]
			out.append({"kind": k_hw, "x": ux, "y": sample_height(ux, uz), "z": uz, "w": rng.range_float(8.6, 11.4), "d": rng.range_float(6.6, 8.6), "h": (6.1 if k_hw == "two_storey" else rng.range_float(3.6, 4.8)), "rot_y": rng.range_float(-0.22, 0.22)})
	elif biome == "rolling_countryside" or biome == "river_valley" or biome == "mixed_woodland":
		var home_n: int = 2 if (abs(hseed) % 2 == 0) else 1
		for hi in range(home_n):
			var hx: float = ctr.x + rng.range_float(-82.0, 82.0)
			var hz: float = ctr.y + rng.range_float(-82.0, 82.0)
			if road_factor(hx, hz) <= 0.06 and not (sx == 0 and is_in_river(hx, hz, 9.0)):
				var kinds_r: Array[String] = ["barn", "cottage", "two_storey", "ruin", "shed"]
				var kr: String = kinds_r[abs(hseed + hi * 5) % kinds_r.size()]
				out.append({"kind": kr, "x": hx, "y": sample_height(hx, hz), "z": hz, "w": (11.6 if kr == "barn" else 9.4), "d": 7.8, "h": (6.0 if kr == "two_storey" else 4.2), "rot_y": rng.range_float(0.0, TAU)})
	elif biome == "mountain_range" and (abs(hseed) % 3 == 0):
		var mx: float = ctr.x + rng.range_float(-60.0, 60.0)
		var mz: float = ctr.y + rng.range_float(-60.0, 60.0)
		out.append({"kind": "watchtower" if (abs(hseed) % 2 == 0) else "shed", "x": mx, "y": sample_height(mx, mz), "z": mz, "w": 5.6, "d": 5.6, "h": (10.5 if (abs(hseed) % 2 == 0) else 3.4), "rot_y": rng.range_float(0.0, TAU)})
	elif biome == "dense_forest" and (abs(hseed) % 2 == 0):
		var fx: float = ctr.x + rng.range_float(-72.0, 72.0)
		var fz: float = ctr.y + rng.range_float(-72.0, 72.0)
		if road_factor(fx, fz) <= 0.06:
			out.append({"kind": "cottage" if (abs(hseed) % 4 == 0) else "ruin", "x": fx, "y": sample_height(fx, fz), "z": fz, "w": 8.2, "d": 6.6, "h": 3.5, "rot_y": rng.range_float(0.0, TAU)})
	return out

static func sector_biome(sx: int, sz: int) -> String:
	if sx == 0 and sz == 0:
		return "origin_hub"
	for st_info in OUTER_SETTLEMENTS:
		if int(st_info["sx"]) == sx and int(st_info["sz"]) == sz:
			if str(st_info["style"]) == "industrial":
				return "industrial"
			return "settlement"
	if sz == 0:
		return "highway_corridor"
	if sx == 0:
		return "river_valley"
	if sx == -3 and sz == -2:
		return "industrial"
	var ctr: Vector2 = sector_center(Vector2i(sx, sz))
	var h_ctr: float = sample_height(ctr.x, ctr.y)
	if h_ctr >= 44.0 or (sz == -4 and abs(sx) >= 2) or (sz == 3 and abs(sx) >= 3):
		return "mountain_range"
	var h: int = SeededRng.hash_sector_seed(WORLD_SEED, sx, sz)
	var pick: int = abs(h) % 5
	if pick == 0 or pick == 1:
		return "dense_forest"
	if pick == 2 or pick == 3:
		return "mixed_woodland"
	return "rolling_countryside"

static func _cell_coords(x: float, z: float) -> Vector2i:
	var cx: int = clampi(int((x + HALF_WORLD) / COLLISION_CELL_SIZE), 0, COLLISION_GRID - 1)
	var cz: int = clampi(int((z + HALF_WORLD) / COLLISION_CELL_SIZE), 0, COLLISION_GRID - 1)
	return Vector2i(cx, cz)

func add_wall_box(cx: float, cz: float, hx: float, hz: float) -> void:
	wall_boxes.append({"cx": cx, "cz": cz, "hx": hx, "hz": hz})

func register_building_meta(id: String, display_name: String, cx: float, cz: float, w: float, d: float, kind: String, enterable: bool) -> void:
	buildings_meta.append({
		"id": id,
		"name": display_name,
		"cx": cx,
		"cz": cz,
		"w": w,
		"d": d,
		"kind": kind,
		"enterable": enterable
	})

func add_prop_collider(x: float, z: float, radius: float) -> void:
	_register_collider(x, z, radius)

func _register_collider(x: float, z: float, radius: float) -> void:
	var c: Vector2i = _cell_coords(x, z)
	var idx: int = c.y * COLLISION_GRID + c.x
	var bucket: Array = _collision_cells[idx]
	bucket.append({"x": x, "z": z, "r": radius})

func _register_tree_meta(tree: Dictionary) -> void:
	var c: Vector2i = _cell_coords(float(tree["x"]), float(tree["z"]))
	var idx: int = c.y * COLLISION_GRID + c.x
	var bucket: Array = _tree_meta_cells[idx]
	bucket.append(tree)

func find_nearest_tree_meta(pos: Vector2, max_dist: float = 3.2) -> Dictionary:
	## Read-only query preparing future harvesting/chopping systems (no chopping action in E2).
	var cell: Vector2i = _cell_coords(pos.x, pos.y)
	var best_d2: float = max_dist * max_dist
	var best: Dictionary = {}
	for dz in range(-1, 2):
		var nz: int = cell.y + dz
		if nz < 0 or nz >= COLLISION_GRID:
			continue
		for dx in range(-1, 2):
			var nx: int = cell.x + dx
			if nx < 0 or nx >= COLLISION_GRID:
				continue
			var bucket: Array = _tree_meta_cells[nz * COLLISION_GRID + nx]
			for t in bucket:
				var ox: float = pos.x - float(t["x"])
				var oz: float = pos.y - float(t["z"])
				var d2: float = ox * ox + oz * oz
				if d2 < best_d2:
					best_d2 = d2
					best = t
	return best

func _build_wall_colliders() -> void:
	var t: float = WALL_THICKNESS
	var hw: float = BUILDING_HALF_W
	var hd: float = BUILDING_HALF_D
	wall_boxes.append({"cx": 0.0, "cz": -hd, "hx": hw, "hz": t * 0.5})
	wall_boxes.append({"cx": -hw, "cz": 0.0, "hx": t * 0.5, "hz": hd})
	wall_boxes.append({"cx": hw, "cz": 0.0, "hx": t * 0.5, "hz": hd})
	var seg_w: float = hw - DOOR_HALF_W
	wall_boxes.append({"cx": -(DOOR_HALF_W + seg_w * 0.5), "cz": hd, "hx": seg_w * 0.5, "hz": t * 0.5})
	wall_boxes.append({"cx": (DOOR_HALF_W + seg_w * 0.5), "cz": hd, "hx": seg_w * 0.5, "hz": t * 0.5})

func _add_hero_prop(asset: String, x: float, z: float, y_offset: float, rot_y: float, scale_v: Vector3, col_points: Array) -> void:
	hero_props.append({
		"asset": asset,
		"x": x,
		"y": sample_height(x, z) + y_offset,
		"z": z,
		"rot_y": rot_y,
		"scale": scale_v
	})
	for cp in col_points:
		_register_collider(float(cp["x"]), float(cp["z"]), float(cp["r"]))

func _generate_world() -> void:
	var rng := SeededRng.new(WORLD_SEED)

	# 1. Hero clearing props (real CC0 Poly Haven photogrammetry GLBs — preserved from E1)
	_add_hero_prop("dead_tree_trunk", -9.2, 4.8, 0.01, 0.62, Vector3(1.12, 1.12, 1.12), [
		{"x": -10.1, "z": 5.4, "r": 0.42},
		{"x": -9.2, "z": 4.8, "r": 0.42},
		{"x": -8.3, "z": 4.2, "r": 0.42}
	])
	_add_hero_prop("tree_stump_01", -7.4, -2.0, 0.06, 1.25, Vector3(1.05, 1.05, 1.05), [
		{"x": -7.4, "z": -2.0, "r": 0.72}
	])
	_add_hero_prop("barrel_02", 6.2, 1.9, 0.0, 0.4, Vector3(1.0, 1.0, 1.0), [
		{"x": 6.2, "z": 1.9, "r": 0.34}
	])
	_add_hero_prop("barrel_02", 6.9, 2.35, 0.0, 2.1, Vector3(0.96, 1.02, 0.96), [
		{"x": 6.9, "z": 2.35, "r": 0.33}
	])
	_add_hero_prop("wooden_crate_02", -6.2, 0.8, 0.0, 0.28, Vector3(1.0, 1.0, 1.0), [
		{"x": -6.2, "z": 0.8, "r": 0.56}
	])
	_add_hero_prop("wooden_crate_02", -6.5, 2.05, 0.0, -0.52, Vector3(0.92, 0.92, 0.92), [
		{"x": -6.5, "z": 2.05, "r": 0.52}
	])
	_add_hero_prop("boulder_01", 9.8, 7.2, -0.04, 0.92, Vector3(1.38, 1.15, 1.25), [
		{"x": 9.8, "z": 7.2, "r": 1.05}
	])
	_add_hero_prop("boulder_01", -12.6, 10.6, -0.04, 2.45, Vector3(1.18, 0.95, 1.15), [
		{"x": -12.6, "z": 10.6, "r": 0.92}
	])
	_add_hero_prop("boulder_01", -14.2, -6.2, -0.05, 4.1, Vector3(1.52, 1.28, 1.40), [
		{"x": -14.2, "z": -6.2, "r": 1.15}
	])

	# 2. 760 clustered wilderness trees across 6 variants (natural groves + glades + harvest metadata)
	var tree_positions: Array[Vector2] = []
	for i in range(TREE_COUNT):
		var x: float = 0.0
		var z: float = 0.0
		var tries: int = 0
		var placed: bool = false
		while tries < 56:
			var cx: float = rng.range_float(-120.0, 120.0)
			var cz: float = rng.range_float(-120.0, 120.0)
			var dens: float = woodland_density(cx, cz)
			# Natural rejection sampling: dense stands inside groves, sparse open woodland outside
			if rng.range_float(0.0, 1.0) > pow(maxf(dens, 0.04), 0.72):
				tries += 1
				continue
			var clear_building: bool = Vector2(cx, cz - 4.0).length() > 16.5
			var clear_town: bool = not is_in_any_district(cx, cz, 2.5) and not is_in_spawn_sightline(cx, cz)
			var clear_road: bool = road_factor(cx, cz) < 0.04
			var clear_trail: bool = dirt_path_factor(cx, cz) < 0.30
			if not (clear_building and clear_town and clear_road and clear_trail):
				tries += 1
				continue
			# Soft minimum trunk spacing prevents fused/overlapping trees while allowing snug clusters
			var spaced: bool = true
			var min_gap_sq: float = 2.6 * 2.6 if dens > 0.6 else 3.6 * 3.6
			if tries < 40:
				var check_start: int = maxi(0, tree_positions.size() - 60)
				for k in range(check_start, tree_positions.size()):
					if tree_positions[k].distance_squared_to(Vector2(cx, cz)) < min_gap_sq:
						spaced = false
						break
			if spaced:
				x = cx
				z = cz
				placed = true
				break
			tries += 1
		if not placed:
			x = clampf(rng.range_float(-118.0, 28.0), -118.0, 28.0)
			z = clampf(rng.range_float(30.0, 118.0) if (i % 2 == 0) else rng.range_float(-118.0, -24.0), -118.0, 118.0)

		var local_d: float = woodland_density(x, z)
		var sp_roll: float = rng.range_float(0.0, 1.0)
		var species: int = 0
		# Bias conifers slightly higher on north ridge & dense groves, broadleaf/saplings near edges
		if z < -18.0 and local_d > 0.50:
			if sp_roll < 0.38:
				species = 0 # mature spruce
			elif sp_roll < 0.64:
				species = 1 # Scots pine
			elif sp_roll < 0.72:
				species = 2 # mature broadleaf
			elif sp_roll < 0.86:
				species = 3 # young conifer sapling
			elif sp_roll < 0.91:
				species = 4 # young broadleaf sapling
			else:
				species = 5 # dead standing snag
		else:
			if sp_roll < 0.24:
				species = 0
			elif sp_roll < 0.44:
				species = 1
			elif sp_roll < 0.64:
				species = 2
			elif sp_roll < 0.78:
				species = 3
			elif sp_roll < 0.90:
				species = 4
			else:
				species = 5

		var scale_u: float = rng.range_float(0.78, 1.42)
		if species == 3 or species == 4:
			scale_u = rng.range_float(0.72, 1.18) # Young trees stay distinctly smaller
		elif species == 5:
			scale_u = rng.range_float(0.80, 1.32)

		var rot_y: float = rng.range_float(0.0, TAU)
		var tilt_x: float = rng.range_float(-0.045, 0.045)
		var tilt_z: float = rng.range_float(-0.045, 0.045)
		var age_tint: float = rng.range_float(0.0, 1.0)
		var y: float = sample_height(x, z)
		var maturity: String = "dead" if species == 5 else ("young" if (species == 3 or species == 4) else "mature")
		var trunk_r: float = (0.14 if maturity == "young" else (0.24 if maturity == "dead" else 0.30)) * scale_u
		var wood_yield: int = (1 + (i % 2)) if maturity == "young" else ((2 + (i % 2)) if maturity == "dead" else (4 + (i % 3)))
		var chop_hp: int = 45 if maturity == "young" else (65 if maturity == "dead" else 100)

		var tree := {
			"id": "sec0_0_t_%04d" % i,
			"x": x,
			"y": y,
			"z": z,
			"scale": scale_u,
			"rot_y": rot_y,
			"tilt_x": tilt_x,
			"tilt_z": tilt_z,
			"age_tint": age_tint,
			"species": species,
			"species_name": TREE_SPECIES_NAMES[species],
			"maturity": maturity,
			"harvestable": true,
			"wood_yield": wood_yield,
			"chop_hp": chop_hp,
			"stump_variant": "tree_stump_01",
			"state": "intact",
			"radius": trunk_r
		}
		trees.append(tree)
		trees_by_variant[species] = int(trees_by_variant[species]) + 1
		tree_positions.append(Vector2(x, z))
		var t_bucket: Array = tree_chunks[chunk_index_for(x, z)]
		t_bucket.append(tree)
		_register_collider(x, z, trunk_r)
		_register_tree_meta(tree)

	# 3. 145 instanced CC0 boulder_01 rocks (clustered outcrops on slopes & woodland flanks)
	for i in range(ROCK_COUNT):
		var x: float = 0.0
		var z: float = 0.0
		var tries: int = 0
		while tries < 40:
			x = rng.range_float(-120.0, 120.0)
			z = rng.range_float(-120.0, 120.0)
			var clear_building: bool = Vector2(x, z - 3.5).length() > 14.5
			var clear_town: bool = not is_in_any_district(x, z, 2.0) and not is_in_spawn_sightline(x, z)
			var clear_road: bool = road_factor(x, z) < 0.04
			var clear_trail: bool = dirt_path_factor(x, z) < 0.42
			if clear_building and clear_town and clear_road and clear_trail:
				break
			tries += 1
		var sx: float = rng.range_float(0.58, 1.92)
		var sy: float = rng.range_float(0.52, 1.32)
		var sz: float = rng.range_float(0.58, 1.92)
		var rot_y: float = rng.range_float(0.0, TAU)
		var shade: float = rng.range_float(0.80, 1.08)
		var y: float = sample_height(x, z)
		var r: float = maxf(sx, sz) * 0.72
		var rock := {
			"x": x, "y": y, "z": z,
			"sx": sx, "sy": sy, "sz": sz,
			"rot_y": rot_y, "shade": shade, "radius": r
		}
		rocks.append(rock)
		var r_bucket: Array = rock_chunks[chunk_index_for(x, z)]
		r_bucket.append(rock)
		_register_collider(x, z, r)

	# 4. 34 fallen logs (real CC0 dead_tree_trunk.glb pitched to local slope w/ 3-point collision)
	for i in range(FALLEN_LOG_COUNT):
		var x: float = 0.0
		var z: float = 0.0
		var tries: int = 0
		while tries < 45:
			var cx: float = rng.range_float(-112.0, 112.0)
			var cz: float = rng.range_float(-112.0, 112.0)
			var in_grove: bool = woodland_density(cx, cz) > 0.34 or tries > 28
			var clear_main: bool = Vector2(cx, cz - 4.0).length() > 17.0
			var clear_town: bool = not is_in_any_district(cx, cz, 2.0)
			var clear_road: bool = road_factor(cx, cz) < 0.02
			var clear_trail: bool = dirt_path_factor(cx, cz) < 0.28
			if in_grove and clear_main and clear_town and clear_road and clear_trail:
				x = cx; z = cz
				break
			tries += 1
		var s: float = rng.range_float(0.85, 1.38)
		var rot_y: float = rng.range_float(0.0, TAU)
		var dir := Vector2(cos(rot_y), -sin(rot_y))
		var h1: float = sample_height(x + dir.x * 1.4, z + dir.y * 1.4)
		var h2: float = sample_height(x - dir.x * 1.4, z - dir.y * 1.4)
		var pitch_z: float = clampf(atan2(h1 - h2, 2.8), -0.35, 0.35)
		var log_item := {
			"x": x,
			"y": (h1 + h2) * 0.5 - 0.03,
			"z": z,
			"scale": s,
			"rot_y": rot_y,
			"pitch": pitch_z,
			"shade": rng.range_float(0.76, 1.02)
		}
		fallen_logs.append(log_item)
		var l_bucket: Array = log_chunks[chunk_index_for(x, z)]
		l_bucket.append(log_item)
		# Lightweight 3-circle trunk collision proxy
		for off in [-0.95, 0.0, 0.95]:
			_register_collider(x + dir.x * off * s, z + dir.y * off * s, 0.34 * s)

	# 5. 44 forest stumps (real CC0 tree_stump_01.glb near logs, snags & woodland clearings)
	for i in range(STUMP_COUNT):
		var x: float = 0.0
		var z: float = 0.0
		if i < fallen_logs.size() and i % 2 == 0:
			var lg: Dictionary = fallen_logs[i]
			var a: float = rng.range_float(0.0, TAU)
			x = clampf(float(lg["x"]) + cos(a) * rng.range_float(2.2, 4.4), -116.0, 116.0)
			z = clampf(float(lg["z"]) + sin(a) * rng.range_float(2.2, 4.4), -116.0, 116.0)
		else:
			var tries: int = 0
			while tries < 36:
				x = rng.range_float(-114.0, 114.0)
				z = rng.range_float(-114.0, 114.0)
				if Vector2(x, z - 4.0).length() > 14.0 and not is_in_any_district(x, z, 2.0) and road_factor(x, z) < 0.04 and dirt_path_factor(x, z) < 0.36:
					break
				tries += 1
		var s: float = rng.range_float(0.78, 1.28)
		var r: float = 0.56 * s
		var stump := {
			"x": x, "y": sample_height(x, z) + 0.04, "z": z,
			"scale": s, "rot_y": rng.range_float(0.0, TAU),
			"shade": rng.range_float(0.78, 1.04), "radius": r
		}
		stumps.append(stump)
		var st_bucket: Array = stump_chunks[chunk_index_for(x, z)]
		st_bucket.append(stump)
		_register_collider(x, z, r)

	# 6. 185 woodland bushes (variant 0 = lush broadleaf shrub, variant 1 = dry bramble/dead bush)
	for i in range(BUSH_COUNT):
		var x: float = 0.0
		var z: float = 0.0
		var tries: int = 0
		while tries < 36:
			x = rng.range_float(-116.0, 116.0)
			z = rng.range_float(-116.0, 116.0)
			var in_shelter: bool = absf(x) < BUILDING_HALF_W + 2.2 and absf(z) < BUILDING_HALF_D + 2.2
			var in_town_core: bool = (is_in_town(x, z, -2.0) and not is_on_paved_road(x, z)) or is_in_industrial(x, z, -1.0) or is_in_farm(x, z, -1.0) or is_in_river(x, z, 0.5) or is_in_spawn_sightline(x, z)
			var on_road: bool = road_factor(x, z) > 0.06 or is_on_paved_road(x, z)
			var on_trail: bool = dirt_path_factor(x, z) > 0.38
			var near_fire: bool = Vector2(x, z).distance_to(CAMPFIRE_POS) < 2.2
			var near_spawn: bool = Vector2(x, z).distance_to(SPAWN_POS) < 2.4
			if not in_shelter and not in_town_core and not on_road and not on_trail and not near_fire and not near_spawn:
				break
			tries += 1
		var s: float = rng.range_float(0.72, 1.42)
		var r: float = 0.44 * s
		var variant: int = 1 if rng.range_float(0.0, 1.0) < 0.24 else 0
		var bush := {
			"x": x, "y": sample_height(x, z) - 0.04, "z": z,
			"scale": s, "rot_y": rng.range_float(0.0, TAU),
			"tint": rng.range_float(0.0, 1.0), "variant": variant, "radius": r
		}
		bushes.append(bush)
		var b_bucket: Array = bush_chunks[chunk_index_for(x, z)]
		b_bucket.append(bush)
		_register_collider(x, z, r)

	# 7. 260 woodland ferns (8x8 micro-chunks, visual only — NO collision, shaded understory & log edges)
	for i in range(FERN_COUNT):
		var x: float = 0.0
		var z: float = 0.0
		var tries: int = 0
		while tries < 36:
			if i < 120:
				# Concentrate near player-accessible woodland trails, logs & clearing fringe
				var ang: float = rng.range_float(0.0, TAU)
				var rad: float = rng.range_float(8.5, 58.0)
				x = clampf(cos(ang) * rad, -116.0, 116.0)
				z = clampf(2.0 + sin(ang) * rad, -116.0, 116.0)
			else:
				x = rng.range_float(-112.0, 112.0)
				z = rng.range_float(-112.0, 112.0)
			var in_shelter: bool = absf(x) < BUILDING_HALF_W + 1.5 and absf(z) < BUILDING_HALF_D + 1.5
			var in_town: bool = is_in_town(x, z, 0.0) or is_in_industrial(x, z, 0.0) or is_in_farm(x, z, 0.0) or is_in_river(x, z, 0.2)
			var on_road: bool = road_factor(x, z) > 0.08
			var on_trail: bool = dirt_path_factor(x, z) > 0.56
			var shade_ok: bool = woodland_density(x, z) > 0.22 or tries > 22
			if not in_shelter and not in_town and not on_road and not on_trail and shade_ok:
				break
			tries += 1
		var fern := {
			"x": x, "y": sample_height(x, z) - 0.03, "z": z,
			"rot_y": rng.range_float(0.0, TAU),
			"sx": rng.range_float(0.76, 1.38),
			"sy": rng.range_float(0.68, 1.24),
			"tint": rng.range_float(0.0, 1.0)
		}
		ferns.append(fern)
		var f_bucket: Array = fern_chunks[detail_chunk_index_for(x, z)]
		f_bucket.append(fern)

	# 8. 460 grass/weed tufts (8x8 micro-chunks, visual only — concentrated near clearings, glades & road verges)
	for i in range(GRASS_TUFT_COUNT):
		var x: float = 0.0
		var z: float = 0.0
		var tries: int = 0
		while tries < 30:
			var rad: float = rng.range_float(5.5, 52.0) if i < 290 else rng.range_float(44.0, 114.0)
			var ang: float = rng.range_float(0.0, TAU)
			x = clampf(cos(ang) * rad, -118.0, 118.0)
			z = clampf(4.0 + sin(ang) * rad, -118.0, 118.0)
			var in_shelter: bool = absf(x) < BUILDING_HALF_W + 0.9 and absf(z) < BUILDING_HALF_D + 0.9
			var on_road: bool = road_factor(x, z) > 0.14 or is_on_paved_road(x, z) or is_in_river(x, z, 0.2) or is_in_ditch(x, z, 0.1)
			var near_fire: bool = Vector2(x, z).distance_to(CAMPFIRE_POS) < 1.35
			if not in_shelter and not on_road and not near_fire:
				break
			tries += 1
		var tuft := {
			"x": x, "y": sample_height(x, z) - 0.03, "z": z,
			"rot_y": rng.range_float(0.0, TAU),
			"sx": rng.range_float(0.75, 1.38),
			"sy": rng.range_float(0.65, 1.28),
			"tint": rng.range_float(0.0, 1.0)
		}
		grass_tufts.append(tuft)
		var g_bucket: Array = grass_chunks[detail_chunk_index_for(x, z)]
		g_bucket.append(tuft)

	# 9. 180 scattered fallen branches (8x8 micro-chunks, visual only — zero collision)
	for i in range(BRANCH_COUNT):
		var x: float = 0.0
		var z: float = 0.0
		var tries: int = 0
		while tries < 24:
			var rad: float = rng.range_float(9.0, 62.0) if i < 110 else rng.range_float(38.0, 110.0)
			var ang: float = rng.range_float(0.0, TAU)
			x = clampf(cos(ang) * rad, -114.0, 114.0)
			z = clampf(sin(ang) * rad, -114.0, 114.0)
			if (absf(x) > BUILDING_HALF_W + 1.0 or absf(z) > BUILDING_HALF_D + 1.0) and not is_in_any_district(x, z, -1.0):
				if road_factor(x, z) < 0.08:
					break
			tries += 1
		var br := {
			"x": x, "y": sample_height(x, z) + 0.02, "z": z,
			"rot_y": rng.range_float(0.0, TAU),
			"scale": rng.range_float(0.75, 1.55),
			"shade": rng.range_float(0.72, 1.02)
		}
		branches.append(br)
		var br_bucket: Array = branch_chunks[detail_chunk_index_for(x, z)]
		br_bucket.append(br)

	# 10. 140 small exposed soil/stone patches (8x8 micro-chunks, visual only — zero collision)
	for i in range(STONE_PATCH_COUNT):
		var x: float = 0.0
		var z: float = 0.0
		var tries: int = 0
		while tries < 24:
			x = rng.range_float(-112.0, 112.0)
			z = rng.range_float(-112.0, 112.0)
			if (absf(x) > BUILDING_HALF_W + 1.2 or absf(z) > BUILDING_HALF_D + 1.2) and not is_on_paved_road(x, z) and not is_in_river(x, z, 0.2):
				if road_factor(x, z) < 0.28:
					break
			tries += 1
		var sp := {
			"x": x, "y": sample_height(x, z) + 0.01, "z": z,
			"rot_y": rng.range_float(0.0, TAU),
			"sx": rng.range_float(0.70, 1.45),
			"sy": rng.range_float(0.65, 1.25),
			"shade": rng.range_float(0.78, 1.05)
		}
		stone_patches.append(sp)
		var sp_bucket: Array = stone_chunks[detail_chunk_index_for(x, z)]
		sp_bucket.append(sp)

	# 11. 240 scattered fallen leaf/litter debris clusters (8x8 micro-chunks, visual only)
	for i in range(DEBRIS_COUNT):
		var x: float = 0.0
		var z: float = 0.0
		var tries: int = 0
		while tries < 28:
			var rad: float = rng.range_float(8.5, 56.0) if i < 150 else rng.range_float(32.0, 110.0)
			var ang: float = rng.range_float(0.0, TAU)
			x = clampf(cos(ang) * rad, -114.0, 114.0)
			z = clampf(sin(ang) * rad, -114.0, 114.0)
			if (absf(x) > BUILDING_HALF_W + 1.0 or absf(z) > BUILDING_HALF_D + 1.0) and road_factor(x, z) < 0.16 and not is_on_paved_road(x, z) and not is_in_river(x, z, 0.2):
				break
			tries += 1
		var db := {
			"x": x, "y": sample_height(x, z) + 0.025, "z": z,
			"rot_y": rng.range_float(0.0, TAU),
			"scale": rng.range_float(0.80, 1.55),
			"tint": rng.range_float(0.0, 1.0)
		}
		debris_items.append(db)
		var db_bucket: Array = debris_chunks[detail_chunk_index_for(x, z)]
		db_bucket.append(db)

	# 12. Campfire stone ring collider
	_register_collider(CAMPFIRE_POS.x, CAMPFIRE_POS.y, 0.78)

	# 13. 50 scavengable survival targets (preserved from E1)
	targets.append({"x": -2.4, "y": sample_height(-2.4, -1.5) + 0.12, "z": -1.5, "type": 2, "collected": false})
	targets.append({"x": 2.4, "y": sample_height(2.4, -1.5) + 0.12, "z": -1.5, "type": 3, "collected": false})
	targets.append({"x": -6.8, "y": sample_height(-6.8, 9.5), "z": 9.5, "type": 0, "collected": false})
	targets.append({"x": 7.4, "y": sample_height(7.4, 9.0), "z": 9.0, "type": 1, "collected": false})
	for i in range(TARGET_COUNT - 4):
		var x: float = 0.0
		var z: float = 0.0
		var tries: int = 0
		while tries < 40:
			x = rng.range_float(-96.0, 96.0)
			z = rng.range_float(-96.0, 96.0)
			if (absf(x) > 9.5 or absf(z) > 9.5) and not is_in_river(x, z, 1.8) and not is_in_ditch(x, z, 0.8):
				break
			tries += 1
		var p_type: int = i % 5
		targets.append({
			"x": x, "y": sample_height(x, z), "z": z,
			"type": p_type, "collected": false
		})

func resolve_player_collision(pos: Vector2, extra_colliders: Array = []) -> Vector2:
	var p := Vector2(clampf(pos.x, -WORLD_PLAYER_BOUND, WORLD_PLAYER_BOUND), clampf(pos.y, -WORLD_PLAYER_BOUND, WORLD_PLAYER_BOUND))

	if absf(p.x) <= HALF_WORLD + 2.0 and absf(p.y) <= HALF_WORLD + 2.0:
		for box in wall_boxes:
			var cx: float = float(box["cx"])
			var cz: float = float(box["cz"])
			var hx: float = float(box["hx"])
			var hz: float = float(box["hz"])
			var closest_x: float = clampf(p.x, cx - hx, cx + hx)
			var closest_z: float = clampf(p.y, cz - hz, cz + hz)
			var dx: float = p.x - closest_x
			var dz: float = p.y - closest_z
			var dist_sq: float = dx * dx + dz * dz
			if dist_sq < PLAYER_RADIUS * PLAYER_RADIUS:
				var dist: float = sqrt(maxf(dist_sq, 0.000001))
				if dist_sq < 0.000001:
					var pen_x: float = hx - absf(p.x - cx)
					var pen_z: float = hz - absf(p.y - cz)
					if pen_x < pen_z:
						p.x += (PLAYER_RADIUS + pen_x) * (1.0 if p.x >= cx else -1.0)
					else:
						p.y += (PLAYER_RADIUS + pen_z) * (1.0 if p.y >= cz else -1.0)
				else:
					var push: float = PLAYER_RADIUS - dist
					p.x += (dx / dist) * push
					p.y += (dz / dist) * push

		var cell: Vector2i = _cell_coords(p.x, p.y)
		for dz in range(-1, 2):
			var nz: int = cell.y + dz
			if nz < 0 or nz >= COLLISION_GRID:
				continue
			for dx in range(-1, 2):
				var nx: int = cell.x + dx
				if nx < 0 or nx >= COLLISION_GRID:
					continue
				var bucket: Array = _collision_cells[nz * COLLISION_GRID + nx]
				for item in bucket:
					var min_d: float = PLAYER_RADIUS + float(item["r"])
					var ox: float = p.x - float(item["x"])
					var oz: float = p.y - float(item["z"])
					var dist_sq: float = ox * ox + oz * oz
					if dist_sq < min_d * min_d and dist_sq > 0.000001:
						var dist: float = sqrt(dist_sq)
						var push: float = min_d - dist
						p.x += (ox / dist) * push
						p.y += (oz / dist) * push

	# Streamed outer-sector colliders (trees, rocks, roadside ruins)
	for item in extra_colliders:
		var min_d: float = PLAYER_RADIUS + float(item["r"])
		var ox: float = p.x - float(item["x"])
		var oz: float = p.y - float(item["z"])
		var dist_sq: float = ox * ox + oz * oz
		if dist_sq < min_d * min_d and dist_sq > 0.000001:
			var dist: float = sqrt(dist_sq)
			var push: float = min_d - dist
			p.x += (ox / dist) * push
			p.y += (oz / dist) * push

	return p

func is_point_blocked(pos: Vector2, radius: float = 0.45, extra_colliders: Array = []) -> bool:
	if absf(pos.x) > WORLD_PLAYER_BOUND or absf(pos.y) > WORLD_PLAYER_BOUND:
		return true
	if absf(pos.x) <= HALF_WORLD + 2.0 and absf(pos.y) <= HALF_WORLD + 2.0:
		for box in wall_boxes:
			var cx: float = float(box["cx"])
			var cz: float = float(box["cz"])
			var hx: float = float(box["hx"])
			var hz: float = float(box["hz"])
			var closest_x: float = clampf(pos.x, cx - hx, cx + hx)
			var closest_z: float = clampf(pos.y, cz - hz, cz + hz)
			var dx: float = pos.x - closest_x
			var dz: float = pos.y - closest_z
			if dx * dx + dz * dz < radius * radius:
				return true
		var cell: Vector2i = _cell_coords(pos.x, pos.y)
		for dz in range(-1, 2):
			var nz: int = cell.y + dz
			if nz < 0 or nz >= COLLISION_GRID:
				continue
			for dx in range(-1, 2):
				var nx: int = cell.x + dx
				if nx < 0 or nx >= COLLISION_GRID:
					continue
				for item in _collision_cells[nz * COLLISION_GRID + nx]:
					var min_d: float = radius + float(item["r"])
					var ox: float = pos.x - float(item["x"])
					var oz: float = pos.y - float(item["z"])
					if ox * ox + oz * oz < min_d * min_d:
						return true
	for item in extra_colliders:
		var min_d: float = radius + float(item["r"])
		var ox: float = pos.x - float(item["x"])
		var oz: float = pos.y - float(item["z"])
		if ox * ox + oz * oz < min_d * min_d:
			return true
	return false

func resolve_vehicle_collision(pos: Vector2, yaw: float, vel_xz: Vector2, extra_colliders: Array = []) -> Dictionary:
	## Stable 6-circle chassis collision proxy against origin walls/props & streamed outer-sector colliders.
	var p := Vector2(clampf(pos.x, -WORLD_PLAYER_BOUND + 2.2, WORLD_PLAYER_BOUND - 2.2), clampf(pos.y, -WORLD_PLAYER_BOUND + 2.2, WORLD_PLAYER_BOUND - 2.2))
	var v := vel_xz
	var hit: bool = false
	var in_origin: bool = absf(p.x) <= HALF_WORLD + 4.0 and absf(p.y) <= HALF_WORLD + 4.0
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	var sample_offsets: Array[Vector2] = [
		fwd * 1.48 - right * 0.42,
		fwd * 1.48 + right * 0.42,
		-right * 0.42,
		right * 0.42,
		-fwd * 1.48 - right * 0.42,
		-fwd * 1.48 + right * 0.42
	]
	var probe_r: float = 0.68
	for _pass in range(2):
		for off in sample_offsets:
			var pt: Vector2 = p + off
			if in_origin:
				# Wall AABBs (shelter + all town/industrial/farm buildings + interior walls)
				for box in wall_boxes:
					var cx: float = float(box["cx"])
					var cz: float = float(box["cz"])
					var hx: float = float(box["hx"])
					var hz: float = float(box["hz"])
					var closest_x: float = clampf(pt.x, cx - hx, cx + hx)
					var closest_z: float = clampf(pt.y, cz - hz, cz + hz)
					var dx: float = pt.x - closest_x
					var dz: float = pt.y - closest_z
					var d2: float = dx * dx + dz * dz
					if d2 < probe_r * probe_r:
						var n := Vector2.ZERO
						var push: float = 0.0
						if d2 < 0.000001:
							var px_pen: float = hx - absf(pt.x - cx)
							var pz_pen: float = hz - absf(pt.y - cz)
							if px_pen < pz_pen:
								n = Vector2(1.0 if pt.x >= cx else -1.0, 0.0)
								push = probe_r + px_pen
							else:
								n = Vector2(0.0, 1.0 if pt.y >= cz else -1.0)
								push = probe_r + pz_pen
						else:
							var d: float = sqrt(d2)
							n = Vector2(dx / d, dz / d)
							push = probe_r - d
						p += n * push
						var vn: float = v.dot(n)
						if vn < 0.0:
							v -= n * (vn * 1.25)
							v *= 0.86
						hit = true
				# Origin prop/tree/rock/pole/wreck circle colliders
				var cell: Vector2i = _cell_coords(pt.x, pt.y)
				for dz in range(-1, 2):
					var nz: int = cell.y + dz
					if nz < 0 or nz >= COLLISION_GRID:
						continue
					for dx in range(-1, 2):
						var nx: int = cell.x + dx
						if nx < 0 or nx >= COLLISION_GRID:
							continue
						for item in _collision_cells[nz * COLLISION_GRID + nx]:
							var ir: float = float(item["r"])
							var min_d: float = probe_r + ir
							var ox: float = pt.x - float(item["x"])
							var oz: float = pt.y - float(item["z"])
							var d2: float = ox * ox + oz * oz
							if d2 < min_d * min_d and d2 > 0.000001:
								var d: float = sqrt(d2)
								var n := Vector2(ox / d, oz / d)
								p += n * (min_d - d)
								var vn: float = v.dot(n)
								if vn < 0.0:
									v -= n * (vn * 1.22)
									v *= 0.84
								hit = true
			# Streamed outer-sector colliders
			for item in extra_colliders:
				var min_d: float = probe_r + float(item["r"])
				var ox: float = pt.x - float(item["x"])
				var oz: float = pt.y - float(item["z"])
				var d2: float = ox * ox + oz * oz
				if d2 < min_d * min_d and d2 > 0.000001:
					var d: float = sqrt(d2)
					var n := Vector2(ox / d, oz / d)
					p += n * (min_d - d)
					var vn: float = v.dot(n)
					if vn < 0.0:
						v -= n * (vn * 1.22)
						v *= 0.84
					hit = true
	return {"pos": p, "vel": v, "hit": hit}

func clamp_camera_pos(focus: Vector3, desired: Vector3) -> Vector3:
	var result := desired
	var min_x: float = -BUILDING_HALF_W - 0.35
	var max_x: float = BUILDING_HALF_W + 0.35
	var min_z: float = -BUILDING_HALF_D - 0.35
	var max_z: float = BUILDING_HALF_D + 0.35
	var focus_inside: bool = focus.x > min_x and focus.x < max_x and focus.z > min_z and focus.z < max_z
	if focus_inside:
		var steps: int = 8
		for s in range(1, steps + 1):
			var t: float = float(s) / float(steps)
			var probe: Vector3 = focus.lerp(desired, t)
			if probe.x <= min_x + 0.25 or probe.x >= max_x - 0.25 or probe.z <= min_z + 0.25 or probe.z >= max_z - 0.25 or probe.y >= 3.35:
				result = focus.lerp(desired, maxf(0.15, t - 0.12))
				break
	if absf(result.x) <= HALF_WORLD + 2.0 and absf(result.z) <= HALF_WORLD + 2.0:
		var cell: Vector2i = _cell_coords(result.x, result.z)
		for dz in range(-1, 2):
			var nz: int = cell.y + dz
			if nz < 0 or nz >= COLLISION_GRID:
				continue
			for dx in range(-1, 2):
				var nx: int = cell.x + dx
				if nx < 0 or nx >= COLLISION_GRID:
					continue
				var bucket: Array = _collision_cells[nz * COLLISION_GRID + nx]
				for item in bucket:
					var rad: float = float(item["r"]) + 0.35
					var ox: float = result.x - float(item["x"])
					var oz: float = result.z - float(item["z"])
					var d2: float = ox * ox + oz * oz
					if d2 < rad * rad and result.y < sample_height(float(item["x"]), float(item["z"])) + 2.2:
						result.x = float(item["x"]) + (ox / maxf(sqrt(d2), 0.001)) * rad
						result.z = float(item["z"]) + (oz / maxf(sqrt(d2), 0.001)) * rad
	var ground_y: float = sample_support_height(result.x, result.z) + 0.45
	if result.y < ground_y:
		result.y = ground_y
	return result
