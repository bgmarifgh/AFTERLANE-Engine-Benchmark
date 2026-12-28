class_name SectorManager
extends Node3D

## AFTERLANE E6 — 8x8 World Sector Manager (64 sectors, 256 m x 256 m each)
## Preserves origin sector (0, 0) (all E1-E5 scenes/systems) completely untouched.
## Outer sectors reuse shared MeshFactory meshes/materials (zero duplicated textures)
## and support 3 LOD tiers: NEAR (full), MIDDLE (simplified), FAR (lightweight silhouette).

enum SectorLod {
	UNLOADED = -1,
	FAR = 0,
	MIDDLE = 1,
	NEAR = 2
}

const TERRAIN_RES_NEAR: int = 32
const TERRAIN_RES_MIDDLE: int = 16
const TERRAIN_RES_FAR: int = 8

signal sector_loaded(coord: Vector2i, lod: int)
signal sector_unloaded(coord: Vector2i)

var state_store: WorldStateStore

# Shared assets injected once from main.gd (zero per-sector texture duplication)
var _terrain_mat: Material
var _far_terrain_mat: StandardMaterial3D
var _shared_mat: StandardMaterial3D
var _water_mat: Material
var _tree_lod1_meshes: Array[ArrayMesh] = []
var _tree_lod2_meshes: Array[ArrayMesh] = []
var _rock_mesh: Mesh
var _rock_mat: Material
var _far_tree_mesh: ArrayMesh
var _far_tree_mat: StandardMaterial3D
var _ruin_mat: StandardMaterial3D

# Active sector registry: "sec_x_z" -> Dictionary
var _sectors: Dictionary = {}
var _pending_job: Dictionary = {} # Time-sliced single build job in progress

# Rolling telemetry stats
var last_load_ms: float = 0.0
var max_load_ms: float = 0.0
var _load_ms_sum: float = 0.0
var total_loads: int = 0
var last_unload_ms: float = 0.0
var _unload_ms_sum: float = 0.0
var total_unloads: int = 0
var peak_loaded_sectors: int = 1

func setup(
	store: WorldStateStore,
	terrain_mat: Material,
	shared_mat: StandardMaterial3D,
	water_mat: Material,
	tree_lod1_meshes: Array[ArrayMesh],
	tree_lod2_meshes: Array[ArrayMesh],
	rock_mesh: Mesh,
	rock_mat: Material
) -> void:
	state_store = store
	_terrain_mat = terrain_mat
	_shared_mat = shared_mat
	_water_mat = water_mat
	_tree_lod1_meshes = tree_lod1_meshes
	_tree_lod2_meshes = tree_lod2_meshes
	_rock_mesh = rock_mesh
	_rock_mat = rock_mat

	_far_terrain_mat = StandardMaterial3D.new()
	_far_terrain_mat.vertex_color_use_as_albedo = true
	_far_terrain_mat.roughness = 0.96
	_far_terrain_mat.metallic = 0.0
	_far_terrain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	_far_terrain_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT

	_far_tree_mat = StandardMaterial3D.new()
	_far_tree_mat.vertex_color_use_as_albedo = true
	_far_tree_mat.roughness = 0.98
	_far_tree_mat.metallic = 0.0
	_far_tree_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX

	_ruin_mat = StandardMaterial3D.new()
	_ruin_mat.albedo_color = Color(0.42, 0.40, 0.36)
	_ruin_mat.roughness = 0.94
	_ruin_mat.metallic = 0.04

	_far_tree_mesh = _build_far_tree_impostor_mesh()

	# Permanently register origin sector (0, 0) — owned & rendered by main.gd E1-E5
	var origin_id: String = WorldLayout.sector_id(Vector2i(0, 0))
	_sectors[origin_id] = {
		"coord": Vector2i(0, 0),
		"id": origin_id,
		"is_origin": true,
		"lod": SectorLod.NEAR,
		"biome": "origin_hub",
		"root": null,
		"colliders": [],
		"trees": [],
		"rocks": [],
		"ruins": []
	}
	if state_store != null:
		state_store.mark_visited(origin_id)
	peak_loaded_sectors = maxi(peak_loaded_sectors, _sectors.size())

func _build_far_tree_impostor_mesh() -> ArrayMesh:
	## Ultra-lightweight 10-tri pine/broadleaf silhouette cone+trunk for FAR sectors (0 textures, 0 shadows).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark_c := Color(0.28, 0.22, 0.17)
	var crown_lo := Color(0.16, 0.22, 0.13)
	var crown_hi := Color(0.24, 0.31, 0.18)
	var sides: int = 5
	var r_bot: float = 2.4
	var y_bot: float = 1.6
	var y_top: float = 9.2
	var apex := Vector3(0.0, y_top, 0.0)
	for i in range(sides):
		var a0: float = float(i) * TAU / float(sides)
		var a1: float = float(i + 1) * TAU / float(sides)
		var p0 := Vector3(cos(a0) * r_bot, y_bot, sin(a0) * r_bot)
		var p1 := Vector3(cos(a1) * r_bot, y_bot, sin(a1) * r_bot)
		st.set_color(crown_lo); st.add_vertex(p0)
		st.set_color(crown_hi); st.add_vertex(apex)
		st.set_color(crown_lo); st.add_vertex(p1)
	# Simple trunk prism (3 tris side)
	for i in range(3):
		var a0: float = float(i) * TAU / 3.0
		var a1: float = float(i + 1) * TAU / 3.0
		var b0 := Vector3(cos(a0) * 0.36, 0.0, sin(a0) * 0.36)
		var b1 := Vector3(cos(a1) * 0.36, 0.0, sin(a1) * 0.36)
		var t0 := Vector3(cos(a0) * 0.26, 2.2, sin(a0) * 0.26)
		st.set_color(bark_c); st.add_vertex(b0)
		st.set_color(bark_c); st.add_vertex(t0)
		st.set_color(bark_c); st.add_vertex(b1)
	st.generate_normals()
	return st.commit()

func is_sector_loaded(c: Vector2i) -> bool:
	return _sectors.has(WorldLayout.sector_id(c))

func get_sector_lod(c: Vector2i) -> int:
	var sid: String = WorldLayout.sector_id(c)
	if not _sectors.has(sid):
		return SectorLod.UNLOADED
	return int((_sectors[sid] as Dictionary)["lod"])

func is_position_drivable_ready(x: float, z: float) -> bool:
	var c: Vector2i = WorldLayout.world_to_sector(x, z)
	if c == Vector2i(0, 0):
		return true
	var lod: int = get_sector_lod(c)
	return lod >= SectorLod.MIDDLE

func has_pending_job() -> bool:
	return not _pending_job.is_empty()

func get_pending_coord() -> Vector2i:
	if _pending_job.is_empty():
		return Vector2i(-99, -99)
	return _pending_job["coord"] as Vector2i

func get_loaded_sector_coords() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for sid in _sectors.keys():
		var rec: Dictionary = _sectors[sid]
		out.append(rec["coord"] as Vector2i)
	return out

func get_nearby_colliders(x: float, z: float, radius: float = 24.0) -> Array:
	## Collects colliders from loaded NEAR/MIDDLE outer sectors covering (x, z).
	var out: Array = []
	var c: Vector2i = WorldLayout.world_to_sector(x, z)
	var r2: float = radius * radius
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var nc := Vector2i(c.x + dx, c.y + dz)
			if nc == Vector2i(0, 0) or not WorldLayout.is_valid_sector(nc):
				continue
			var sid: String = WorldLayout.sector_id(nc)
			if not _sectors.has(sid):
				continue
			var rec: Dictionary = _sectors[sid]
			if int(rec["lod"]) < SectorLod.MIDDLE:
				continue
			var cols: Array = rec["colliders"]
			for item in cols:
				var ox: float = x - float(item["x"])
				var oz: float = z - float(item["z"])
				if ox * ox + oz * oz <= r2:
					out.append(item)
	return out

func request_sector_stage(c: Vector2i, target_lod: int) -> bool:
	## Starts or advances a single time-sliced sector load/LOD build (max 1 stage per call).
	if not WorldLayout.is_valid_sector(c) or c == Vector2i(0, 0):
		return false
	var sid: String = WorldLayout.sector_id(c)
	if _sectors.has(sid):
		var cur_lod: int = int((_sectors[sid] as Dictionary)["lod"])
		if cur_lod == target_lod:
			return false
		# Existing loaded sector LOD transition runs instantaneously using cached deterministic data
		_transition_sector_lod(_sectors[sid] as Dictionary, target_lod)
		return true

	if _pending_job.is_empty():
		_pending_job = {
			"coord": c,
			"id": sid,
			"target_lod": target_lod,
			"stage": 0,
			"start_usec": Time.get_ticks_usec(),
			"biome": WorldLayout.sector_biome(c.x, c.y),
			"trees": [],
			"rocks": [],
			"ruins": [],
			"colliders": [],
			"terrain_mesh": null,
			"water_mesh": null,
			"root": null
		}
		return true

	return false

func step_pending_job() -> bool:
	## Advances at most ONE preparation stage per frame to eliminate hitching on mobile.
	if _pending_job.is_empty():
		return false
	var stage: int = int(_pending_job["stage"])
	var c: Vector2i = _pending_job["coord"] as Vector2i
	var sid: String = str(_pending_job["id"])
	var target_lod: int = int(_pending_job["target_lod"])

	if stage == 0:
		_stage_generate_metadata(_pending_job)
		_pending_job["stage"] = 1
	elif stage == 1:
		var res: int = TERRAIN_RES_NEAR if target_lod == SectorLod.NEAR else (TERRAIN_RES_MIDDLE if target_lod == SectorLod.MIDDLE else TERRAIN_RES_FAR)
		_pending_job["terrain_mesh"] = _build_sector_terrain_mesh(c, res, target_lod == SectorLod.FAR)
		if c.x == 0 and _water_mat != null:
			_pending_job["water_mesh"] = _build_sector_river_mesh(c)
		_pending_job["stage"] = 2
	else:
		var root := _instantiate_sector_nodes(c, sid, target_lod, _pending_job)
		add_child(root)
		var rec := {
			"coord": c,
			"id": sid,
			"is_origin": false,
			"lod": target_lod,
			"biome": str(_pending_job["biome"]),
			"root": root,
			"colliders": _pending_job["colliders"] if target_lod >= SectorLod.MIDDLE else [],
			"all_colliders": _pending_job["colliders"],
			"trees": _pending_job["trees"],
			"rocks": _pending_job["rocks"],
			"ruins": _pending_job["ruins"]
		}
		_sectors[sid] = rec
		if state_store != null and target_lod >= SectorLod.MIDDLE:
			state_store.mark_visited(sid)

		var elapsed_ms: float = float(Time.get_ticks_usec() - int(_pending_job["start_usec"])) / 1000.0
		last_load_ms = elapsed_ms
		max_load_ms = maxf(max_load_ms, elapsed_ms)
		_load_ms_sum += elapsed_ms
		total_loads += 1
		peak_loaded_sectors = maxi(peak_loaded_sectors, _sectors.size())
		_pending_job.clear()
		sector_loaded.emit(c, target_lod)
	return true

func cancel_pending_if_coord(c: Vector2i) -> void:
	if not _pending_job.is_empty() and (_pending_job["coord"] as Vector2i) == c:
		_pending_job.clear()

func unload_sector(c: Vector2i) -> bool:
	if c == Vector2i(0, 0):
		return false
	var sid: String = WorldLayout.sector_id(c)
	if not _sectors.has(sid):
		return false
	var t0: int = Time.get_ticks_usec()
	var rec: Dictionary = _sectors[sid]
	# Persist visited/sector marker before tearing down scene nodes
	if state_store != null and int(rec["lod"]) >= SectorLod.MIDDLE:
		state_store.mark_visited(sid)
	var root := rec.get("root", null) as Node3D
	if root != null:
		root.queue_free()
	_sectors.erase(sid)
	var dt_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	last_unload_ms = dt_ms
	_unload_ms_sum += dt_ms
	total_unloads += 1
	sector_unloaded.emit(c)
	return true

func set_origin_lod(lod: int) -> void:
	var oid: String = WorldLayout.sector_id(Vector2i(0, 0))
	if _sectors.has(oid):
		(_sectors[oid] as Dictionary)["lod"] = lod

func _transition_sector_lod(rec: Dictionary, new_lod: int) -> void:
	var c: Vector2i = rec["coord"] as Vector2i
	if c == Vector2i(0, 0):
		rec["lod"] = new_lod
		return
	var t0: int = Time.get_ticks_usec()
	var old_root := rec.get("root", null) as Node3D
	if old_root != null:
		old_root.queue_free()
	var res: int = TERRAIN_RES_NEAR if new_lod == SectorLod.NEAR else (TERRAIN_RES_MIDDLE if new_lod == SectorLod.MIDDLE else TERRAIN_RES_FAR)
	var data := {
		"biome": str(rec["biome"]),
		"trees": rec["trees"],
		"rocks": rec["rocks"],
		"ruins": rec["ruins"],
		"terrain_mesh": _build_sector_terrain_mesh(c, res, new_lod == SectorLod.FAR),
		"water_mesh": _build_sector_river_mesh(c) if (c.x == 0 and _water_mat != null) else null
	}
	var root := _instantiate_sector_nodes(c, str(rec["id"]), new_lod, data)
	add_child(root)
	rec["root"] = root
	rec["lod"] = new_lod
	rec["colliders"] = rec.get("all_colliders", []) if new_lod >= SectorLod.MIDDLE else []
	if state_store != null and new_lod >= SectorLod.MIDDLE:
		state_store.mark_visited(str(rec["id"]))
	var dt_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	last_load_ms = dt_ms
	max_load_ms = maxf(max_load_ms, dt_ms)
	_load_ms_sum += dt_ms
	total_loads += 1
	sector_loaded.emit(c, new_lod)

func _stage_generate_metadata(job: Dictionary) -> void:
	var c: Vector2i = job["coord"] as Vector2i
	var sid: String = str(job["id"])
	var biome: String = str(job["biome"])
	var ctr: Vector2 = WorldLayout.sector_center(c)
	var half: float = WorldLayout.SECTOR_HALF
	var rng := SeededRng.new(SeededRng.hash_sector_seed(WorldLayout.WORLD_SEED, c.x, c.y))

	var tree_target: int = 62
	var rock_target: int = 12
	if biome == "dense_forest":
		tree_target = 104; rock_target = 14
	elif biome == "countryside":
		tree_target = 36; rock_target = 9
	elif biome == "highway_corridor":
		tree_target = 44; rock_target = 10
	elif biome == "river_valley":
		tree_target = 56; rock_target = 16
	elif biome == "highland_scrub":
		tree_target = 30; rock_target = 22

	var trees: Array = []
	var rocks: Array = []
	var ruins: Array = []
	var colliders: Array = []
	var trees_state: Dictionary = state_store.get_sector_trees_state(sid) if state_store != null else {}

	for i in range(tree_target):
		var placed: bool = false
		var tx: float = 0.0
		var tz: float = 0.0
		for _try in range(10):
			tx = ctr.x + rng.range_float(-half + 6.0, half - 6.0)
			tz = ctr.y + rng.range_float(-half + 6.0, half - 6.0)
			if WorldLayout.road_factor(tx, tz) > 0.05:
				continue
			if c.x == 0 and WorldLayout.is_in_river(tx, tz, 2.5):
				continue
			var d_prob: float = WorldLayout.woodland_density(tx, tz)
			if rng.next_float() <= clampf(d_prob + 0.25, 0.2, 1.0):
				placed = true
				break
		if not placed:
			continue
		var tid: String = "t_%d" % i
		if str(trees_state.get(tid, "intact")) == "felled":
			continue
		var species: int = int(rng.next_float() * 6.0) % 6
		var scale_v: float = rng.range_float(0.84, 1.38)
		var ty: float = WorldLayout.sample_height(tx, tz)
		var rot_y: float = rng.range_float(0.0, TAU)
		trees.append({
			"id": tid, "x": tx, "y": ty, "z": tz,
			"species": species, "scale": scale_v,
			"rot_y": rot_y, "tint": rng.range_float(0.0, 1.0)
		})
		colliders.append({"x": tx, "z": tz, "r": 0.42 * scale_v})

	for i in range(rock_target):
		var rx: float = ctr.x + rng.range_float(-half + 8.0, half - 8.0)
		var rz: float = ctr.y + rng.range_float(-half + 8.0, half - 8.0)
		if WorldLayout.road_factor(rx, rz) > 0.08:
			continue
		if c.x == 0 and WorldLayout.is_in_river(rx, rz, 0.8):
			continue
		var ry: float = WorldLayout.sample_height(rx, rz)
		var rs: float = rng.range_float(0.75, 1.95)
		rocks.append({
			"x": rx, "y": ry, "z": rz, "scale": rs,
			"rot_y": rng.range_float(0.0, TAU),
			"shade": rng.range_float(0.72, 1.02)
		})
		colliders.append({"x": rx, "z": rz, "r": 0.88 * rs})

	# Occasional weathered roadside concrete ruin/foundation landmark along the continuing E-W road
	if biome == "highway_corridor" and abs(c.x) >= 1:
		var side: float = -1.0 if (SeededRng.hash_sector_seed(WorldLayout.WORLD_SEED + 7, c.x, c.y) % 2 == 0) else 1.0
		var ux: float = ctr.x + rng.range_float(-60.0, 60.0)
		var uz: float = WorldLayout.road_center_z(ux) + side * rng.range_float(14.0, 26.0)
		var uy: float = WorldLayout.sample_height(ux, uz)
		var uw: float = rng.range_float(6.0, 10.5)
		var ud: float = rng.range_float(4.5, 7.5)
		var uh: float = rng.range_float(2.2, 3.8)
		ruins.append({"x": ux, "y": uy, "z": uz, "w": uw, "d": ud, "h": uh, "rot_y": rng.range_float(-0.22, 0.22)})
		colliders.append({"x": ux, "z": uz, "r": maxf(uw, ud) * 0.45})

	job["trees"] = trees
	job["rocks"] = rocks
	job["ruins"] = ruins
	job["colliders"] = colliders

func _build_sector_terrain_mesh(c: Vector2i, res: int, far_vcol: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ctr: Vector2 = WorldLayout.sector_center(c)
	var half: float = WorldLayout.SECTOR_HALF
	var step: float = WorldLayout.SECTOR_SIZE / float(res)

	for gz in range(res):
		var lz0: float = -half + float(gz) * step
		var lz1: float = lz0 + step
		var wz0: float = ctr.y + lz0
		var wz1: float = ctr.y + lz1
		for gx in range(res):
			var lx0: float = -half + float(gx) * step
			var lx1: float = lx0 + step
			var wx0: float = ctr.x + lx0
			var wx1: float = ctr.x + lx1

			var p00 := Vector3(lx0, WorldLayout.sample_height(wx0, wz0), lz0)
			var p10 := Vector3(lx1, WorldLayout.sample_height(wx1, wz0), lz0)
			var p01 := Vector3(lx0, WorldLayout.sample_height(wx0, wz1), lz1)
			var p11 := Vector3(lx1, WorldLayout.sample_height(wx1, wz1), lz1)

			var c00: Color = _far_terrain_color(wx0, wz0, p00.y) if far_vcol else _splat_color(wx0, wz0)
			var c10: Color = _far_terrain_color(wx1, wz0, p10.y) if far_vcol else _splat_color(wx1, wz0)
			var c01: Color = _far_terrain_color(wx0, wz1, p01.y) if far_vcol else _splat_color(wx0, wz1)
			var c11: Color = _far_terrain_color(wx1, wz1, p11.y) if far_vcol else _splat_color(wx1, wz1)

			var u00 := Vector2(wx0 * 0.16, wz0 * 0.16)
			var u10 := Vector2(wx1 * 0.16, wz0 * 0.16)
			var u01 := Vector2(wx0 * 0.16, wz1 * 0.16)
			var u11 := Vector2(wx1 * 0.16, wz1 * 0.16)

			st.set_color(c00); st.set_uv(u00); st.add_vertex(p00)
			st.set_color(c10); st.set_uv(u10); st.add_vertex(p10)
			st.set_color(c11); st.set_uv(u11); st.add_vertex(p11)

			st.set_color(c00); st.set_uv(u00); st.add_vertex(p00)
			st.set_color(c11); st.set_uv(u11); st.add_vertex(p11)
			st.set_color(c01); st.set_uv(u01); st.add_vertex(p01)

	st.generate_normals()
	if not far_vcol:
		st.generate_tangents()
	return st.commit()

func _splat_color(wx: float, wz: float) -> Color:
	return Color(
		WorldLayout.road_factor(wx, wz),
		WorldLayout.dirt_path_factor(wx, wz),
		WorldLayout.forest_floor_factor(wx, wz),
		WorldLayout.rock_slope_factor(wx, wz)
	)

func _far_terrain_color(wx: float, wz: float, h: float) -> Color:
	var col := Color(0.24, 0.28, 0.20)
	var fd: float = WorldLayout.woodland_density(wx, wz)
	col = col.lerp(Color(0.14, 0.20, 0.13), clampf(fd * 0.85, 0.0, 0.85))
	col = col.lerp(Color(0.32, 0.30, 0.26), clampf((h - 4.0) / 14.0, 0.0, 0.65))
	var rw: float = WorldLayout.road_factor(wx, wz)
	if rw > 0.15:
		col = col.lerp(Color(0.42, 0.37, 0.29), clampf(rw, 0.0, 0.9))
	return col

func _build_sector_river_mesh(c: Vector2i) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ctr: Vector2 = WorldLayout.sector_center(c)
	var half: float = WorldLayout.SECTOR_HALF
	var segs: int = 18
	var step: float = WorldLayout.SECTOR_SIZE / float(segs)
	for i in range(segs):
		var lz0: float = -half + float(i) * step
		var lz1: float = lz0 + step
		var wz0: float = ctr.y + lz0
		var wz1: float = ctr.y + lz1
		var x0: float = WorldLayout.river_center_x(wz0) - ctr.x
		var x1: float = WorldLayout.river_center_x(wz1) - ctr.x
		var hw0: float = WorldLayout.river_half_width(wz0) + 1.4
		var hw1: float = WorldLayout.river_half_width(wz1) + 1.4
		var y: float = WorldLayout.WATER_LEVEL
		var p00 := Vector3(x0 - hw0, y, lz0)
		var p10 := Vector3(x0 + hw0, y, lz0)
		var p01 := Vector3(x1 - hw1, y, lz1)
		var p11 := Vector3(x1 + hw1, y, lz1)
		st.set_uv(Vector2(0.0, wz0 * 0.1)); st.add_vertex(p00)
		st.set_uv(Vector2(1.0, wz0 * 0.1)); st.add_vertex(p10)
		st.set_uv(Vector2(1.0, wz1 * 0.1)); st.add_vertex(p11)
		st.set_uv(Vector2(0.0, wz0 * 0.1)); st.add_vertex(p00)
		st.set_uv(Vector2(1.0, wz1 * 0.1)); st.add_vertex(p11)
		st.set_uv(Vector2(0.0, wz1 * 0.1)); st.add_vertex(p01)
	st.generate_normals()
	return st.commit()

func _instantiate_sector_nodes(c: Vector2i, sid: String, lod: int, data: Dictionary) -> Node3D:
	var ctr: Vector2 = WorldLayout.sector_center(c)
	var root := Node3D.new()
	root.name = "Sector_%s_L%d" % [sid, lod]
	root.position = Vector3(ctr.x, 0.0, ctr.y)

	# Terrain mesh (shared material — zero extra samplers!)
	var t_mesh := data["terrain_mesh"] as ArrayMesh
	if t_mesh != null:
		var t_mi := MeshInstance3D.new()
		t_mi.name = "Terrain"
		t_mi.mesh = t_mesh
		t_mi.material_override = _far_terrain_mat if lod == SectorLod.FAR else _terrain_mat
		t_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(t_mi)

	# River continuation ribbon for sx == 0 sectors
	var w_mesh := data.get("water_mesh", null) as ArrayMesh
	if w_mesh != null and _water_mat != null:
		var w_mi := MeshInstance3D.new()
		w_mi.name = "RiverRibbon"
		w_mi.mesh = w_mesh
		w_mi.material_override = _water_mat
		w_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(w_mi)

	# Trees (LOD-scaled density while preserving exact deterministic world positions)
	var trees: Array = data["trees"]
	if not trees.is_empty():
		if lod == SectorLod.FAR:
			var stride: int = 3
			var count_f: int = int((trees.size() + stride - 1) / stride)
			var fmm := MultiMesh.new()
			fmm.transform_format = MultiMesh.TRANSFORM_3D
			fmm.use_colors = true
			fmm.mesh = _far_tree_mesh
			fmm.instance_count = count_f
			var idx_f: int = 0
			for i in range(0, trees.size(), stride):
				var t: Dictionary = trees[i]
				var s: float = float(t["scale"])
				var lx: float = float(t["x"]) - ctr.x
				var lz: float = float(t["z"]) - ctr.y
				var basis := Basis(Vector3.UP, float(t["rot_y"])).scaled(Vector3(s, s, s))
				fmm.set_instance_transform(idx_f, Transform3D(basis, Vector3(lx, float(t["y"]), lz)))
				var tv: float = float(t["tint"])
				fmm.set_instance_color(idx_f, Color(0.84, 0.88, 0.80).lerp(Color(1.02, 0.96, 0.86), tv))
				idx_f += 1
			var f_node := MultiMeshInstance3D.new()
			f_node.name = "FarTreesMM"
			f_node.multimesh = fmm
			f_node.material_override = _far_tree_mat
			f_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(f_node)
		else:
			var use_meshes: Array[ArrayMesh] = _tree_lod1_meshes if lod == SectorLod.NEAR else _tree_lod2_meshes
			if use_meshes.size() >= 6:
				var buckets: Array = [[], [], [], [], [], []]
				var stride_m: int = 1 if lod == SectorLod.NEAR else 2
				for i in range(0, trees.size(), stride_m):
					var t: Dictionary = trees[i]
					var sp: int = clampi(int(t["species"]), 0, 5)
					(buckets[sp] as Array).append(t)
				for sp in range(6):
					var bl: Array = buckets[sp]
					if bl.is_empty():
						continue
					var mm := MultiMesh.new()
					mm.transform_format = MultiMesh.TRANSFORM_3D
					mm.use_colors = true
					mm.mesh = use_meshes[sp]
					mm.instance_count = bl.size()
					for i in range(bl.size()):
						var t: Dictionary = bl[i]
						var s: float = float(t["scale"])
						var lx: float = float(t["x"]) - ctr.x
						var lz: float = float(t["z"]) - ctr.y
						var basis := Basis(Vector3.UP, float(t["rot_y"])).scaled(Vector3(s, s, s))
						mm.set_instance_transform(i, Transform3D(basis, Vector3(lx, float(t["y"]), lz)))
						var tv: float = float(t["tint"])
						mm.set_instance_color(i, Color(0.86, 0.88, 0.84).lerp(Color(1.04, 0.98, 0.86), tv))
					var mn := MultiMeshInstance3D.new()
					mn.name = "Trees_sp%d" % sp
					mn.multimesh = mm
					mn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					root.add_child(mn)

	# Rocks (NEAR & MIDDLE only)
	var rocks: Array = data["rocks"]
	if lod >= SectorLod.MIDDLE and not rocks.is_empty() and _rock_mesh != null:
		var rmm := MultiMesh.new()
		rmm.transform_format = MultiMesh.TRANSFORM_3D
		rmm.use_colors = true
		rmm.mesh = _rock_mesh
		rmm.instance_count = rocks.size()
		for i in range(rocks.size()):
			var rk: Dictionary = rocks[i]
			var s: float = float(rk["scale"])
			var lx: float = float(rk["x"]) - ctr.x
			var lz: float = float(rk["z"]) - ctr.y
			var basis := Basis(Vector3.UP, float(rk["rot_y"])).scaled(Vector3(s, s * 0.82, s))
			rmm.set_instance_transform(i, Transform3D(basis, Vector3(lx, float(rk["y"]), lz)))
			var sh: float = float(rk["shade"])
			rmm.set_instance_color(i, Color(sh, sh * 0.98, sh * 0.95))
		var rn := MultiMeshInstance3D.new()
		rn.name = "RocksMM"
		rn.multimesh = rmm
		rn.material_override = _rock_mat
		rn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(rn)

	# Roadside weathered concrete ruins (simple 2-box shell for landmark continuity along E-W highway)
	var ruins: Array = data["ruins"]
	if lod >= SectorLod.MIDDLE and not ruins.is_empty():
		for ri in range(ruins.size()):
			var ru: Dictionary = ruins[ri]
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(float(ru["w"]), float(ru["h"]), float(ru["d"]))
			mi.mesh = bm
			mi.position = Vector3(float(ru["x"]) - ctr.x, float(ru["y"]) + float(ru["h"]) * 0.48, float(ru["z"]) - ctr.y)
			mi.rotation.y = float(ru["rot_y"])
			mi.material_override = _ruin_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)

	return root

func get_stats() -> Dictionary:
	var near_c: int = 0
	var mid_c: int = 0
	var far_c: int = 0
	for sid in _sectors.keys():
		var lv: int = int((_sectors[sid] as Dictionary)["lod"])
		if lv == SectorLod.NEAR:
			near_c += 1
		elif lv == SectorLod.MIDDLE:
			mid_c += 1
		elif lv == SectorLod.FAR:
			far_c += 1
	return {
		"loaded_count": _sectors.size(),
		"near_count": near_c,
		"middle_count": mid_c,
		"far_count": far_c,
		"active_count": near_c + mid_c,
		"pending": not _pending_job.is_empty(),
		"last_load_ms": last_load_ms,
		"avg_load_ms": (_load_ms_sum / float(total_loads)) if total_loads > 0 else 0.0,
		"max_load_ms": max_load_ms,
		"last_unload_ms": last_unload_ms,
		"avg_unload_ms": (_unload_ms_sum / float(total_unloads)) if total_unloads > 0 else 0.0,
		"total_loads": total_loads,
		"total_unloads": total_unloads,
		"peak_loaded": peak_loaded_sectors
	}
