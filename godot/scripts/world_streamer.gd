class_name WorldStreamer
extends Node

## AFTERLANE E6 — Dynamic World Streamer
## Tracks player / vehicle sector, computes directional vehicle look-ahead sector,
## manages NEAR / MIDDLE / FAR rings within mobile memory caps (NEVER loads all 64),
## advances at most 1 time-sliced sector preparation stage per frame, and safely unloads
## distant sectors after persisting their state via WorldStateStore.

var manager: SectorManager
var state_store: WorldStateStore

var current_sector: Vector2i = Vector2i(0, 0)
var lead_sector: Vector2i = Vector2i(0, 0)
var quality_idx: int = 1 # 0=Low, 1=Bal, 2=High
var _recalc_timer: float = 0.0
var _desired_lods: Dictionary = {} # "sec_x_z" -> int

func setup(sector_manager: SectorManager, store: WorldStateStore, preset_idx: int = 1) -> void:
	manager = sector_manager
	state_store = store
	quality_idx = preset_idx

func set_quality_preset(preset_idx: int) -> void:
	quality_idx = clampi(preset_idx, 0, 2)
	_recalc_timer = 99.0 # Force immediate budget re-evaluation

func _get_budget() -> Dictionary:
	if quality_idx == 0:
		return {"near_r": 0, "mid_r": 1, "far_r": 1, "max_loaded": 9}
	if quality_idx == 2:
		return {"near_r": 1, "mid_r": 2, "far_r": 2, "max_loaded": 25}
	return {"near_r": 1, "mid_r": 1, "far_r": 2, "max_loaded": 16}

func force_refresh(focus_xz: Vector2, vel_xz: Vector2, in_vehicle: bool) -> void:
	_compute_desired(focus_xz, vel_xz, in_vehicle)
	_reconcile_unloads()

func step(delta: float, focus_xz: Vector2, vel_xz: Vector2, in_vehicle: bool) -> void:
	if manager == null:
		return

	# Advance at most 1 staged sector preparation step per frame (zero burst hitches)
	var worked: bool = manager.step_pending_job()

	var new_sec: Vector2i = WorldLayout.world_to_sector(focus_xz.x, focus_xz.y)
	var speed: float = vel_xz.length()
	var look_dist: float = clampf(speed * 2.4, 18.0, 68.0) if (in_vehicle and speed > 1.0) else (12.0 if speed > 1.5 else 0.0)
	var lead_pos: Vector2 = focus_xz + (vel_xz.normalized() * look_dist if look_dist > 0.1 else Vector2.ZERO)
	var new_lead: Vector2i = WorldLayout.world_to_sector(lead_pos.x, lead_pos.y)

	_recalc_timer += delta
	var crossed: bool = (new_sec != current_sector) or (new_lead != lead_sector)
	if crossed:
		current_sector = new_sec
		lead_sector = new_lead
		if state_store != null:
			state_store.mark_visited(WorldLayout.sector_id(current_sector))
		_compute_desired(focus_xz, vel_xz, in_vehicle)
		_reconcile_unloads()
		_recalc_timer = 0.0
	elif _recalc_timer >= 0.30:
		_recalc_timer = 0.0
		_compute_desired(focus_xz, vel_xz, in_vehicle)
		_reconcile_unloads()

	# If idle, start the highest-priority pending load or LOD transition
	if not worked and not manager.has_pending_job():
		_dispatch_next_priority()

func _compute_desired(focus_xz: Vector2, vel_xz: Vector2, in_vehicle: bool) -> void:
	_desired_lods.clear()
	var b: Dictionary = _get_budget()
	var near_r: int = int(b["near_r"])
	var mid_r: int = int(b["mid_r"])
	var far_r: int = int(b["far_r"])
	var max_loaded: int = int(b["max_loaded"])

	# Always retain origin sector (0,0) and compute Chebyshev rings around current sector
	var candidates: Array[Dictionary] = []
	for sz in range(WorldLayout.SECTOR_GRID_MIN, WorldLayout.SECTOR_GRID_MAX + 1):
		for sx in range(WorldLayout.SECTOR_GRID_MIN, WorldLayout.SECTOR_GRID_MAX + 1):
			var c := Vector2i(sx, sz)
			var dx: int = absi(sx - current_sector.x)
			var dz: int = absi(sz - current_sector.y)
			var cheb: int = maxi(dx, dz)
			var desired_lod: int = SectorManager.SectorLod.UNLOADED
			if cheb <= near_r:
				desired_lod = SectorManager.SectorLod.NEAR
			elif cheb <= mid_r:
				desired_lod = SectorManager.SectorLod.MIDDLE
			elif cheb <= far_r:
				desired_lod = SectorManager.SectorLod.FAR
			# Promote directional look-ahead sector for moving car or walking near border
			if c == lead_sector and c != current_sector:
				desired_lod = SectorManager.SectorLod.NEAR if in_vehicle else maxi(desired_lod, SectorManager.SectorLod.MIDDLE)
			# Also promote immediate edge neighbor within 64 m of player/car so seams are always NEAR
			var ctr: Vector2 = WorldLayout.sector_center(c)
			var dist_to_edge: float = maxf(absf(focus_xz.x - ctr.x) - WorldLayout.SECTOR_HALF, absf(focus_xz.y - ctr.y) - WorldLayout.SECTOR_HALF)
			if dist_to_edge <= 64.0:
				desired_lod = maxi(desired_lod, SectorManager.SectorLod.MIDDLE)
				if dist_to_edge <= 28.0:
					desired_lod = SectorManager.SectorLod.NEAR

			if desired_lod != SectorManager.SectorLod.UNLOADED or c == Vector2i(0, 0):
				var prio_dist: float = focus_xz.distance_to(ctr)
				if c == lead_sector:
					prio_dist -= 140.0
				if c == current_sector:
					prio_dist = -1000.0
				candidates.append({"coord": c, "lod": maxi(desired_lod, SectorManager.SectorLod.FAR), "prio": prio_dist})

	candidates.sort_custom(func(a: Dictionary, b_item: Dictionary) -> bool:
		return float(a["prio"]) < float(b_item["prio"])
	)

	var kept: int = 0
	for item in candidates:
		var c: Vector2i = item["coord"] as Vector2i
		if c == Vector2i(0, 0) or kept < max_loaded:
			_desired_lods[WorldLayout.sector_id(c)] = int(item["lod"])
			kept += 1

func _reconcile_unloads() -> void:
	var loaded: Array[Vector2i] = manager.get_loaded_sector_coords()
	var unloaded_one: bool = false
	for c in loaded:
		if c == Vector2i(0, 0) or c == current_sector or c == lead_sector:
			continue
		var sid: String = WorldLayout.sector_id(c)
		if not _desired_lods.has(sid):
			manager.cancel_pending_if_coord(c)
			manager.unload_sector(c)
			unloaded_one = true
			if unloaded_one:
				# Limit unload cleanup burst to 1 sector per tick for smooth mobile frame pacing
				return

func _dispatch_next_priority() -> void:
	var best_c := Vector2i(-99, -99)
	var best_lod: int = SectorManager.SectorLod.UNLOADED
	var best_score: float = -1e9

	for sid in _desired_lods.keys():
		var target_lod: int = int(_desired_lods[sid])
		var parts: PackedStringArray = str(sid).split("_")
		if parts.size() != 3:
			continue
		var c := Vector2i(int(parts[1]), int(parts[2]))
		var cur_lod: int = manager.get_sector_lod(c)
		if cur_lod == target_lod:
			continue
		# Prefer: current sector -> lead sector -> unloaded needed -> LOD upgrades -> downgrades
		var score: float = 0.0
		if c == current_sector:
			score += 1000.0
		elif c == lead_sector:
			score += 700.0
		if cur_lod == SectorManager.SectorLod.UNLOADED:
			score += 300.0
		elif cur_lod < target_lod:
			score += 180.0
		else:
			score += 40.0
		score += float(target_lod) * 30.0
		score -= float(maxi(absi(c.x - current_sector.x), absi(c.y - current_sector.y))) * 25.0
		if score > best_score:
			best_score = score
			best_c = c
			best_lod = target_lod

	if best_c.x != -99:
		manager.request_sector_stage(best_c, best_lod)
