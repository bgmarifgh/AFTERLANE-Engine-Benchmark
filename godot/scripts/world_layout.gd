class_name WorldLayout
extends RefCounted

const WORLD_SEED: int = 133742
const GROUND_SIZE: float = 256.0
const HALF_WORLD: float = 128.0
const PLAYER_BOUND: float = 122.0

const TREE_COUNT: int = 500
const ROCK_COUNT: int = 100
const TARGET_COUNT: int = 50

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

const PICKUP_NAMES: Array[String] = ["Wood Scrap", "Salvage Metal", "Ration Pack", "Water Canteen", "Medkit"]

var trees: Array[Dictionary] = []
var rocks: Array[Dictionary] = []
var targets: Array[Dictionary] = []
var wall_boxes: Array[Dictionary] = []

var tree_chunks: Array = []
var rock_chunks: Array = []
var _collision_cells: Array = []

func _init() -> void:
	var total_chunks: int = CHUNK_GRID * CHUNK_GRID
	for _i in range(total_chunks):
		tree_chunks.append([])
		rock_chunks.append([])
	for _i in range(COLLISION_GRID * COLLISION_GRID):
		_collision_cells.append([])

	_build_wall_colliders()
	_generate_world()

static func sample_height(x: float, z: float) -> float:
	# Flat cleared pad around the roadside shelter and east-west lane
	var dx_b: float = maxf(0.0, absf(x) - 10.0)
	var dz_b: float = maxf(0.0, absf(z - 4.0) - 14.0)
	var dist_pad: float = sqrt(dx_b * dx_b + dz_b * dz_b)
	var road_d: float = maxf(0.0, absf(z - ROAD_CENTER_Z) - (ROAD_HALF_WIDTH + 2.5))
	var pad_blend: float = clampf(minf(dist_pad, road_d) / 22.0, 0.0, 1.0)
	pad_blend = pad_blend * pad_blend * (3.0 - 2.0 * pad_blend)

	var h: float = 0.0
	h += sin(x * 0.031 + 0.4) * cos(z * 0.027 - 0.3) * 2.2
	h += sin(x * 0.068 - z * 0.052) * 0.85
	h += cos((x + z) * 0.019) * 1.15
	# Gently lift outer rim into a natural basin
	var edge_d: float = maxf(absf(x), absf(z))
	var rim: float = clampf((edge_d - 92.0) / 36.0, 0.0, 1.0)
	h += rim * rim * 5.2
	return maxf(0.0, (h + 1.2) * pad_blend)

static func road_factor(x: float, z: float) -> float:
	var curve: float = sin(x * 0.022) * 3.5 * clampf((absf(x) - 16.0) / 35.0, 0.0, 1.0)
	var dist: float = absf(z - (ROAD_CENTER_Z + curve))
	if dist >= ROAD_HALF_WIDTH + 1.2:
		return 0.0
	if dist <= ROAD_HALF_WIDTH - 0.4:
		return 1.0
	return 1.0 - clampf((dist - (ROAD_HALF_WIDTH - 0.4)) / 1.6, 0.0, 1.0)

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
	# Back wall (-Z)
	wall_boxes.append({"cx": 0.0, "cz": -hd, "hx": hw, "hz": t * 0.5})
	# Left wall (-X)
	wall_boxes.append({"cx": -hw, "cz": 0.0, "hx": t * 0.5, "hz": hd})
	# Right wall (+X)
	wall_boxes.append({"cx": hw, "cz": 0.0, "hx": t * 0.5, "hz": hd})
	# Front wall (+Z) split around open doorway [-DOOR_HALF_W, +DOOR_HALF_W]
	var seg_w: float = hw - DOOR_HALF_W
	wall_boxes.append({"cx": -(DOOR_HALF_W + seg_w * 0.5), "cz": hd, "hx": seg_w * 0.5, "hz": t * 0.5})
	wall_boxes.append({"cx": (DOOR_HALF_W + seg_w * 0.5), "cz": hd, "hx": seg_w * 0.5, "hz": t * 0.5})

func _generate_world() -> void:
	var rng := SeededRng.new(WORLD_SEED)

	# 500 trees outside building & road clearance
	for i in range(TREE_COUNT):
		var x: float = 0.0
		var z: float = 0.0
		var tries: int = 0
		while tries < 40:
			x = rng.range_float(-120.0, 120.0)
			z = rng.range_float(-120.0, 120.0)
			var clear_building: bool = (x * x + z * z) > (16.0 * 16.0)
			var clear_road: bool = road_factor(x, z) < 0.05
			if clear_building and clear_road:
				break
			tries += 1
		var scale_u: float = rng.range_float(0.75, 1.35)
		var rot_y: float = rng.range_float(0.0, TAU)
		var age_tint: float = rng.range_float(0.0, 1.0)
		var y: float = sample_height(x, z)
		var r: float = 0.30 * scale_u
		var tree := {
			"x": x,
			"y": y,
			"z": z,
			"scale": scale_u,
			"rot_y": rot_y,
			"age_tint": age_tint,
			"radius": r
		}
		trees.append(tree)
		var t_bucket: Array = tree_chunks[chunk_index_for(x, z)]
		t_bucket.append(tree)
		_register_collider(x, z, r)

	# 100 rocks outside building & road clearance
	for i in range(ROCK_COUNT):
		var x: float = 0.0
		var z: float = 0.0
		var tries: int = 0
		while tries < 40:
			x = rng.range_float(-120.0, 120.0)
			z = rng.range_float(-120.0, 120.0)
			var clear_building: bool = (x * x + z * z) > (10.5 * 10.5)
			var clear_road: bool = road_factor(x, z) < 0.05
			if clear_building and clear_road:
				break
			tries += 1
		var sx: float = rng.range_float(0.65, 2.0)
		var sy: float = rng.range_float(0.55, 1.35)
		var sz: float = rng.range_float(0.65, 2.0)
		var rot_y: float = rng.range_float(0.0, TAU)
		var shade: float = rng.range_float(0.84, 1.12)
		var y: float = sample_height(x, z)
		var r: float = maxf(sx, sz) * 0.68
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

	# Campfire stone ring collider
	_register_collider(CAMPFIRE_POS.x, CAMPFIRE_POS.y, 0.72)

	# 50 scavengable survival targets (2 inside shelter + 2 near lane + 46 across world)
	targets.append({"x": -2.4, "y": sample_height(-2.4, -1.5) + 0.12, "z": -1.5, "type": 2, "collected": false}) # Ration
	targets.append({"x": 2.4, "y": sample_height(2.4, -1.5) + 0.12, "z": -1.5, "type": 3, "collected": false}) # Water
	targets.append({"x": -6.8, "y": sample_height(-6.8, 9.5), "z": 9.5, "type": 0, "collected": false}) # Wood
	targets.append({"x": 7.4, "y": sample_height(7.4, 9.0), "z": 9.0, "type": 1, "collected": false}) # Scrap
	for i in range(TARGET_COUNT - 4):
		var x: float = 0.0
		var z: float = 0.0
		var tries: int = 0
		while tries < 40:
			x = rng.range_float(-96.0, 96.0)
			z = rng.range_float(-96.0, 96.0)
			if absf(x) > 8.5 or absf(z) > 8.0:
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

	# Building wall AABBs (5 static boxes)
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

	# Spatial-hash lookup: check only 3x3 neighboring cells around player (O(1) vs O(600))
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
	# Prevent clipping through building walls (simple ray-AABB step-back if inside/outside split)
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
	# Pull camera forward if colliding with nearby rock/tree prop in spatial hash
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
	# Always stay above terrain
	var ground_y: float = sample_height(result.x, result.z) + 0.45
	if result.y < ground_y:
		result.y = ground_y
	return result
