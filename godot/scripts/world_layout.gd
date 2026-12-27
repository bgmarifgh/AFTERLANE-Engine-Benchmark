class_name WorldLayout
extends RefCounted

# Final world architecture target (documented metadata only — E1 builds active sector (0, 0) only)
const TARGET_WORLD_SIZE: float = 2000.0
const TARGET_SECTOR_SIZE: float = 256.0
const TARGET_SECTOR_GRID: int = 8 # 8 x 8 sectors = 2,048 m grid, centered 2,000 m playable boundary
const ACTIVE_SECTOR: Vector2i = Vector2i(0, 0)

const WORLD_SEED: int = 133742
const GROUND_SIZE: float = 256.0
const HALF_WORLD: float = 128.0
const PLAYER_BOUND: float = 122.0

const TREE_COUNT: int = 500
const ROCK_COUNT: int = 100
const BUSH_COUNT: int = 110
const TARGET_COUNT: int = 50
const GRASS_TUFT_COUNT: int = 320

const CHUNK_GRID: int = 4
const CHUNK_SIZE: float = GROUND_SIZE / float(CHUNK_GRID)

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

const PICKUP_NAMES: Array[String] = ["Wood Scrap", "Salvage Metal", "Ration Pack", "Water Canteen", "Medkit"]

var trees: Array[Dictionary] = []
var rocks: Array[Dictionary] = []
var bushes: Array[Dictionary] = []
var targets: Array[Dictionary] = []
var wall_boxes: Array[Dictionary] = []
var hero_props: Array[Dictionary] = []
var grass_tufts: Array[Dictionary] = []

var tree_chunks: Array = []
var rock_chunks: Array = []
var bush_chunks: Array = []
var grass_chunks: Array = []
var _collision_cells: Array = []

func _init() -> void:
	var total_chunks: int = CHUNK_GRID * CHUNK_GRID
	for _i in range(total_chunks):
		tree_chunks.append([])
		rock_chunks.append([])
		bush_chunks.append([])
		grass_chunks.append([])
	for _i in range(COLLISION_GRID * COLLISION_GRID):
		_collision_cells.append([])

	_build_wall_colliders()
	_generate_world()

static func road_center_z(x: float) -> float:
	var curve: float = sin(x * 0.022) * 3.5 * clampf((absf(x) - 16.0) / 35.0, 0.0, 1.0)
	return ROAD_CENTER_Z + curve

static func sample_height(x: float, z: float) -> float:
	# Flat cleared pad around the roadside shelter, campfire & spawn clearing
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

	# Higher wooded ridge behind the shelter (north flank)
	var north_ridge: float = clampf((-z - 26.0) / 48.0, 0.0, 1.0)
	h += north_ridge * north_ridge * 4.4

	# Gently lift outer perimeter into natural countryside foothills
	var edge_d: float = maxf(absf(x), absf(z))
	var rim: float = clampf((edge_d - 84.0) / 44.0, 0.0, 1.0)
	h += rim * rim * 6.8

	# Keep road subtly banked/flat across terrain swells
	var base_elev: float = maxf(0.0, (h + 1.85) * pad_blend)
	var road_bank: float = clampf(1.0 - maxf(0.0, absf(z - rc_z) - ROAD_HALF_WIDTH) / 7.5, 0.0, 1.0)
	var road_elev: float = maxf(0.0, (sin(x * 0.019) * 0.85 + 0.35) * clampf((absf(x) - 18.0) / 38.0, 0.0, 1.0))
	return lerpf(base_elev, road_elev, road_bank * 0.82)

static func road_factor(x: float, z: float) -> float:
	var dist: float = absf(z - road_center_z(x))
	if dist >= ROAD_HALF_WIDTH + 1.35:
		return 0.0
	if dist <= ROAD_HALF_WIDTH - 0.35:
		return 1.0
	return 1.0 - clampf((dist - (ROAD_HALF_WIDTH - 0.35)) / 1.7, 0.0, 1.0)

static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var denom: float = maxf(ab.length_squared(), 0.0001)
	var t: float = clampf((p - a).dot(ab) / denom, 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func dirt_path_factor(x: float, z: float) -> float:
	var p := Vector2(x, z)
	# Entry trail connecting curving road -> spawn -> campfire -> shelter doorway
	var d_entry: float = _dist_to_segment(p, Vector2(0.0, 12.6), Vector2(0.0, 3.6))
	var d_fire: float = _dist_to_segment(p, Vector2(0.0, 7.6), CAMPFIRE_POS)
	var d_spawn: float = _dist_to_segment(p, Vector2(-3.6, 11.4), Vector2(0.5, 7.4))
	# Branching woodland path meandering north-west past fallen log & mossy stump
	var d_west1: float = _dist_to_segment(p, Vector2(-3.2, 8.2), Vector2(-11.0, 3.2))
	var d_west2: float = _dist_to_segment(p, Vector2(-11.0, 3.2), Vector2(-20.0, -8.5))
	var d_west3: float = _dist_to_segment(p, Vector2(-20.0, -8.5), Vector2(-34.0, -24.0))
	var d_path: float = minf(minf(d_entry, d_fire), minf(d_spawn, minf(d_west1, minf(d_west2, d_west3))))
	var path_w: float = 1.0 - clampf((d_path - 1.15) / 2.25, 0.0, 1.0)

	# Worn earth pad directly around shelter & fire pit clearing
	var shelter_d: float = p.distance_to(Vector2(0.2, 5.2))
	var pad_w: float = (1.0 - clampf((shelter_d - 4.2) / 7.8, 0.0, 1.0)) * 0.85
	var fire_pad: float = (1.0 - clampf((p.distance_to(CAMPFIRE_POS) - 1.4) / 2.6, 0.0, 1.0)) * 0.92
	return clampf(maxf(maxf(path_w, pad_w), fire_pad), 0.0, 1.0)

static func forest_floor_factor(x: float, z: float) -> float:
	# Fallen leaf litter & woodland loam away from the open road clearing
	var clearing_d: float = Vector2(x, z - 5.0).length()
	var outside_clearing: float = clampf((clearing_d - 13.5) / 14.0, 0.0, 1.0)
	var patch_noise: float = 0.5 + 0.5 * (sin(x * 0.055 + 1.1) * cos(z * 0.049 - 0.7))
	var road_clear: float = 1.0 - clampf(road_factor(x, z) * 1.4, 0.0, 1.0)
	var north_bonus: float = clampf((-z + 6.0) / 30.0, 0.0, 1.0) * 0.35
	return clampf(outside_clearing * (0.28 + patch_noise * 0.52 + north_bonus) * road_clear, 0.0, 0.92)

static func rock_slope_factor(x: float, z: float) -> float:
	var h0: float = sample_height(x, z)
	var hx: float = sample_height(x + 1.5, z) - h0
	var hz: float = sample_height(x, z + 1.5) - h0
	var slope: float = sqrt(hx * hx + hz * hz) / 1.5
	var slope_w: float = clampf((slope - 0.22) / 0.30, 0.0, 1.0)
	var ridge_w: float = clampf((h0 - 5.2) / 4.0, 0.0, 1.0) * 0.72
	return clampf(maxf(slope_w, ridge_w), 0.0, 0.95)

static func chunk_index_for(x: float, z: float) -> int:
	var cx: int = clampi(int((x + HALF_WORLD) / CHUNK_SIZE), 0, CHUNK_GRID - 1)
	var cz: int = clampi(int((z + HALF_WORLD) / CHUNK_SIZE), 0, CHUNK_GRID - 1)
	return cz * CHUNK_GRID + cx

static func _cell_coords(x: float, z: float) -> Vector2i:
	var cx: int = clampi(int((x + HALF_WORLD) / COLLISION_CELL_SIZE), 0, COLLISION_GRID - 1)
	var cz: int = clampi(int((z + HALF_WORLD) / COLLISION_CELL_SIZE), 0, COLLISION_GRID - 1)
	return Vector2i(cx, cz)

func _register_collider(x: float, z: float, radius: float) -> void:
	var c: Vector2i = _cell_coords(x, z)
	var idx: int = c.y * COLLISION_GRID + c.x
	var bucket: Array = _collision_cells[idx]
	bucket.append({"x": x, "z": z, "r": radius})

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

	# 1. Hero clearing props (real CC0 Poly Haven photogrammetry GLBs)
	# Fallen log framing the left side of the clearing & woodland trail
	_add_hero_prop("dead_tree_trunk", -9.2, 4.8, 0.01, 0.62, Vector3(1.12, 1.12, 1.12), [
		{"x": -10.1, "z": 5.4, "r": 0.42},
		{"x": -9.2, "z": 4.8, "r": 0.42},
		{"x": -8.3, "z": 4.2, "r": 0.42}
	])
	# Mossy rooted tree stump near the trail mouth
	_add_hero_prop("tree_stump_01", -7.4, -2.0, 0.06, 1.25, Vector3(1.05, 1.05, 1.05), [
		{"x": -7.4, "z": -2.0, "r": 0.72}
	])
	# Rusted survival drums beside east shelter wall
	_add_hero_prop("barrel_02", 6.2, 1.9, 0.0, 0.4, Vector3(1.0, 1.0, 1.0), [
		{"x": 6.2, "z": 1.9, "r": 0.34}
	])
	_add_hero_prop("barrel_02", 6.9, 2.35, 0.0, 2.1, Vector3(0.96, 1.02, 0.96), [
		{"x": 6.9, "z": 2.35, "r": 0.33}
	])
	# Weathered salvage crates beside west shelter wall
	_add_hero_prop("wooden_crate_02", -6.2, 0.8, 0.0, 0.28, Vector3(1.0, 1.0, 1.0), [
		{"x": -6.2, "z": 0.8, "r": 0.56}
	])
	_add_hero_prop("wooden_crate_02", -6.5, 2.05, 0.0, -0.52, Vector3(0.92, 0.92, 0.92), [
		{"x": -6.5, "z": 2.05, "r": 0.52}
	])
	# Hero boulders framing the clearing / road entrance
	_add_hero_prop("boulder_01", 9.8, 7.2, -0.04, 0.92, Vector3(1.38, 1.15, 1.25), [
		{"x": 9.8, "z": 7.2, "r": 1.05}
	])
	_add_hero_prop("boulder_01", -12.6, 10.6, -0.04, 2.45, Vector3(1.18, 0.95, 1.15), [
		{"x": -12.6, "z": 10.6, "r": 0.92}
	])
	_add_hero_prop("boulder_01", -14.2, -6.2, -0.05, 4.1, Vector3(1.52, 1.28, 1.40), [
		{"x": -14.2, "z": -6.2, "r": 1.15}
	])

	# 2. 500 mixed-species trees (0=spruce/fir, 1=Scots pine, 2=muted broadleaf)
	for i in range(TREE_COUNT):
		var x: float = 0.0
		var z: float = 0.0
		var tries: int = 0
		while tries < 40:
			x = rng.range_float(-120.0, 120.0)
			z = rng.range_float(-120.0, 120.0)
			var clear_building: bool = Vector2(x, z - 4.0).length() > 16.5
			var clear_road: bool = road_factor(x, z) < 0.05
			var clear_trail: bool = dirt_path_factor(x, z) < 0.35
			if clear_building and clear_road and clear_trail:
				break
			tries += 1
		var scale_u: float = rng.range_float(0.76, 1.38)
		var rot_y: float = rng.range_float(0.0, TAU)
		var age_tint: float = rng.range_float(0.0, 1.0)
		var sp_roll: float = rng.range_float(0.0, 1.0)
		var species: int = 0 if sp_roll < 0.45 else (1 if sp_roll < 0.80 else 2)
		var y: float = sample_height(x, z)
		var r: float = 0.30 * scale_u
		var tree := {
			"x": x,
			"y": y,
			"z": z,
			"scale": scale_u,
			"rot_y": rot_y,
			"age_tint": age_tint,
			"species": species,
			"radius": r
		}
		trees.append(tree)
		var t_bucket: Array = tree_chunks[chunk_index_for(x, z)]
		t_bucket.append(tree)
		_register_collider(x, z, r)

	# 3. 100 instanced CC0 boulder_01 rocks outside clearing & road
	for i in range(ROCK_COUNT):
		var x: float = 0.0
		var z: float = 0.0
		var tries: int = 0
		while tries < 40:
			x = rng.range_float(-120.0, 120.0)
			z = rng.range_float(-120.0, 120.0)
			var clear_building: bool = Vector2(x, z - 3.5).length() > 14.5
			var clear_road: bool = road_factor(x, z) < 0.05
			if clear_building and clear_road:
				break
			tries += 1
		var sx: float = rng.range_float(0.62, 1.85)
		var sy: float = rng.range_float(0.55, 1.25)
		var sz: float = rng.range_float(0.62, 1.85)
		var rot_y: float = rng.range_float(0.0, TAU)
		var shade: float = rng.range_float(0.84, 1.08)
		var y: float = sample_height(x, z)
		var r: float = maxf(sx, sz) * 0.72
		var rock := {
			"x": x,
			"y": y,
			"z": z,
			"sx": sx,
			"sy": sy,
			"sz": sz,
			"rot_y": rot_y,
			"shade": shade,
			"radius": r
		}
		rocks.append(rock)
		var r_bucket: Array = rock_chunks[chunk_index_for(x, z)]
		r_bucket.append(rock)
		_register_collider(x, z, r)

	# 4. 110 woodland bushes / shrubs (clearing fringe, road verges, forest understory)
	for i in range(BUSH_COUNT):
		var x: float = 0.0
		var z: float = 0.0
		var tries: int = 0
		while tries < 36:
			x = rng.range_float(-116.0, 116.0)
			z = rng.range_float(-116.0, 116.0)
			var in_shelter: bool = absf(x) < BUILDING_HALF_W + 2.2 and absf(z) < BUILDING_HALF_D + 2.2
			var on_road: bool = road_factor(x, z) > 0.06
			var on_trail: bool = dirt_path_factor(x, z) > 0.42
			var near_fire: bool = Vector2(x, z).distance_to(CAMPFIRE_POS) < 2.2
			var near_spawn: bool = Vector2(x, z).distance_to(SPAWN_POS) < 2.4
			if not in_shelter and not on_road and not on_trail and not near_fire and not near_spawn:
				break
			tries += 1
		var s: float = rng.range_float(0.72, 1.38)
		var r: float = 0.44 * s
		var bush := {
			"x": x,
			"y": sample_height(x, z) - 0.04,
			"z": z,
			"scale": s,
			"rot_y": rng.range_float(0.0, TAU),
			"tint": rng.range_float(0.0, 1.0),
			"radius": r
		}
		bushes.append(bush)
		var b_bucket: Array = bush_chunks[chunk_index_for(x, z)]
		b_bucket.append(bush)
		_register_collider(x, z, r)

	# 5. Grass/weed tufts clustered naturally across clearing edge, road verges & understory (visual only)
	for i in range(GRASS_TUFT_COUNT):
		var x: float = 0.0
		var z: float = 0.0
		var tries: int = 0
		while tries < 30:
			var radius: float = rng.range_float(5.5, 58.0) if i < 220 else rng.range_float(42.0, 110.0)
			var ang: float = rng.range_float(0.0, TAU)
			x = clampf(cos(ang) * radius, -118.0, 118.0)
			z = clampf(4.0 + sin(ang) * radius, -118.0, 118.0)
			var in_shelter: bool = absf(x) < BUILDING_HALF_W + 0.9 and absf(z) < BUILDING_HALF_D + 0.9
			var on_road: bool = road_factor(x, z) > 0.14
			var near_fire: bool = Vector2(x, z).distance_to(CAMPFIRE_POS) < 1.35
			if not in_shelter and not on_road and not near_fire:
				break
			tries += 1
		var tuft := {
			"x": x,
			"y": sample_height(x, z) - 0.03,
			"z": z,
			"rot_y": rng.range_float(0.0, TAU),
			"sx": rng.range_float(0.75, 1.35),
			"sy": rng.range_float(0.65, 1.25),
			"tint": rng.range_float(0.0, 1.0)
		}
		grass_tufts.append(tuft)
		var g_bucket: Array = grass_chunks[chunk_index_for(x, z)]
		g_bucket.append(tuft)

	# 6. Campfire stone ring collider
	_register_collider(CAMPFIRE_POS.x, CAMPFIRE_POS.y, 0.78)

	# 7. 50 scavengable survival targets (2 inside shelter + 2 near lane + 46 across world)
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
			if absf(x) > 9.5 or absf(z) > 9.5:
				break
			tries += 1
		var p_type: int = i % 5
		targets.append({
			"x": x,
			"y": sample_height(x, z),
			"z": z,
			"type": p_type,
			"collected": false
		})

func resolve_player_collision(pos: Vector2) -> Vector2:
	var p := Vector2(clampf(pos.x, -PLAYER_BOUND, PLAYER_BOUND), clampf(pos.y, -PLAYER_BOUND, PLAYER_BOUND))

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

	return p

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
	var ground_y: float = sample_height(result.x, result.z) + 0.45
	if result.y < ground_y:
		result.y = ground_y
	return result
