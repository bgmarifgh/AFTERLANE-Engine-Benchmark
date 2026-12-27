class_name WorldLayout
extends RefCounted

const WORLD_SEED: int = 133742
const GROUND_SIZE: float = 256.0
const HALF_WORLD: float = 128.0
const PLAYER_BOUND: float = 126.0
const TREE_COUNT: int = 500
const ROCK_COUNT: int = 100
const TARGET_COUNT: int = 50
const BUILDING_HALF_W: float = 5.0
const BUILDING_HALF_D: float = 4.0
const WALL_THICKNESS: float = 0.35
const DOOR_HALF_W: float = 1.1
const PLAYER_RADIUS: float = 0.38
const INTERACT_RANGE: float = 3.5

var trees: Array[Dictionary] = []
var rocks: Array[Dictionary] = []
var targets: Array[Dictionary] = []
var wall_boxes: Array[Dictionary] = []

func _init() -> void:
	_build_wall_colliders()
	_generate_world()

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

	# 500 trees outside building clearance (r > 16 m)
	for i in range(TREE_COUNT):
		var x: float = 0.0
		var z: float = 0.0
		var tries: int = 0
		while tries < 40:
			x = rng.range_float(-122.0, 122.0)
			z = rng.range_float(-122.0, 122.0)
			if x * x + z * z > 16.0 * 16.0:
				break
			tries += 1
		var scale_u: float = rng.range_float(0.75, 1.35)
		var rot_y: float = rng.range_float(0.0, TAU)
		trees.append({
			"x": x,
			"z": z,
			"scale": scale_u,
			"rot_y": rot_y,
			"radius": 0.28 * scale_u
		})

	# 100 rocks outside building clearance (r > 10 m)
	for i in range(ROCK_COUNT):
		var x: float = 0.0
		var z: float = 0.0
		var tries: int = 0
		while tries < 40:
			x = rng.range_float(-122.0, 122.0)
			z = rng.range_float(-122.0, 122.0)
			if x * x + z * z > 10.0 * 10.0:
				break
			tries += 1
		var sx: float = rng.range_float(0.65, 2.0)
		var sy: float = rng.range_float(0.55, 1.35)
		var sz: float = rng.range_float(0.65, 2.0)
		var rot_y: float = rng.range_float(0.0, TAU)
		rocks.append({
			"x": x,
			"z": z,
			"sx": sx,
			"sy": sy,
			"sz": sz,
			"rot_y": rot_y,
			"radius": max(sx, sz) * 0.72
		})

	# 50 visible interaction targets (2 inside building + 48 distributed across terrain)
	targets.append({"x": -2.4, "z": -1.5, "collected": false})
	targets.append({"x": 2.4, "z": -1.5, "collected": false})
	for i in range(TARGET_COUNT - 2):
		var x: float = 0.0
		var z: float = 0.0
		var tries: int = 0
		while tries < 40:
			x = rng.range_float(-98.0, 98.0)
			z = rng.range_float(-98.0, 98.0)
			if absf(x) > 8.0 or absf(z) > 7.5:
				break
			tries += 1
		targets.append({"x": x, "z": z, "collected": false})

func resolve_player_collision(pos: Vector2) -> Vector2:
	var p := Vector2(clampf(pos.x, -PLAYER_BOUND, PLAYER_BOUND), clampf(pos.y, -PLAYER_BOUND, PLAYER_BOUND))

	# Building wall AABBs
	for box in wall_boxes:
		var cx: float = box["cx"]
		var cz: float = box["cz"]
		var hx: float = box["hx"]
		var hz: float = box["hz"]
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

	# Tree trunk cylinders
	for tree in trees:
		var min_d: float = PLAYER_RADIUS + float(tree["radius"])
		var dx: float = p.x - float(tree["x"])
		var dz: float = p.y - float(tree["z"])
		var dist_sq: float = dx * dx + dz * dz
		if dist_sq < min_d * min_d and dist_sq > 0.000001:
			var dist: float = sqrt(dist_sq)
			p.x += (dx / dist) * (min_d - dist)
			p.y += (dz / dist) * (min_d - dist)

	# Rock circles
	for rock in rocks:
		var min_d: float = PLAYER_RADIUS + float(rock["radius"])
		var dx: float = p.x - float(rock["x"])
		var dz: float = p.y - float(rock["z"])
		var dist_sq: float = dx * dx + dz * dz
		if dist_sq < min_d * min_d and dist_sq > 0.000001:
			var dist: float = sqrt(dist_sq)
			p.x += (dx / dist) * (min_d - dist)
			p.y += (dz / dist) * (min_d - dist)

	return p
