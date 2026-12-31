class_name CitySectorStreamer
extends Node3D

## AFTERLANE Phase 3 — Scalable 64-Sector Open-World City Streamer
## Registers all 8 x 8 = 64 sectors (2,048 m x 2,048 m, 256 m x 256 m per sector).
## Streams nearby sectors within load_radius (default 1 = up to 9 sectors) capped at
## 1 sector build per tick to protect Android frame pacing on Adreno 612.
## Unloads distant sectors beyond unload_radius (default 2) with zero duplicates.

signal sector_loaded(coord: Vector2i, district_name: String)
signal sector_unloaded(coord: Vector2i)

var road_network: CityRoadNetwork
var assets: CityAssetFactory

var _registered_sectors: Dictionary = {} # Vector2i -> true
var _loaded_sectors: Dictionary = {}     # Vector2i -> Dictionary
var _pending_queue: Array[Vector2i] = []

var load_radius: int = 1
var unload_radius: int = 2
var _current_center: Vector2i = Vector2i(-999, -999)

func setup(net: CityRoadNetwork, asset_factory: CityAssetFactory) -> void:
	road_network = net
	assets = asset_factory
	_registered_sectors.clear()
	for sz in range(CityRoadNetwork.GRID_COUNT):
		for sx in range(CityRoadNetwork.GRID_COUNT):
			_registered_sectors[Vector2i(sx, sz)] = true

func get_registered_coords() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for k in _registered_sectors.keys():
		out.append(k as Vector2i)
	return out

func get_registered_count() -> int:
	return _registered_sectors.size()

func get_loaded_count() -> int:
	return _loaded_sectors.size()

func get_loaded_stats() -> Dictionary:
	return {
		"loaded": _loaded_sectors.size(),
		"registered": _registered_sectors.size(),
		"queued": _pending_queue.size(),
		"center": _current_center
	}

func is_sector_loaded(coord: Vector2i) -> bool:
	return _loaded_sectors.has(coord)

func is_position_drivable_ready(x: float, z: float) -> bool:
	var c: Vector2i = CityRoadNetwork.world_to_city_sector(x, z)
	if not _registered_sectors.has(c):
		return true
	return _loaded_sectors.has(c)

func force_load_neighborhood(focus_xz: Vector2, radius: int = 1) -> void:
	## Loads ONLY the immediate spawn neighborhood (never all 64 sectors at once on mobile!)
	var center: Vector2i = CityRoadNetwork.world_to_city_sector(focus_xz.x, focus_xz.y)
	_current_center = center
	var r: int = clampi(radius, 0, 2)
	for sz in range(center.y - r, center.y + r + 1):
		for sx in range(center.x - r, center.x + r + 1):
			var c := Vector2i(sx, sz)
			if _registered_sectors.has(c) and not _loaded_sectors.has(c):
				_load_sector_now(c)

func update_focus(focus_xz: Vector2) -> void:
	var center: Vector2i = CityRoadNetwork.world_to_city_sector(focus_xz.x, focus_xz.y)
	if center != _current_center:
		_current_center = center
		_reconcile_queue(center)
	# Cap at 1 sector build per physics tick to keep Android frame pacing smooth
	if not _pending_queue.is_empty():
		var next_c: Vector2i = _pending_queue.pop_front()
		if not _loaded_sectors.has(next_c) and _registered_sectors.has(next_c):
			_load_sector_now(next_c)

func _reconcile_queue(center: Vector2i) -> void:
	# Unload sectors strictly beyond unload_radius
	var to_unload: Array[Vector2i] = []
	for k in _loaded_sectors.keys():
		var c: Vector2i = k as Vector2i
		var dist: int = maxi(absi(c.x - center.x), absi(c.y - center.y))
		if dist > unload_radius:
			to_unload.append(c)
	for c in to_unload:
		_unload_sector_now(c)

	# Drop queued sectors that are now too far away
	var keep_q: Array[Vector2i] = []
	for q in _pending_queue:
		if maxi(absi(q.x - center.x), absi(q.y - center.y)) <= load_radius:
			keep_q.append(q)
	_pending_queue = keep_q

	# Queue nearby registered sectors sorted closest-first
	var candidates: Array[Vector2i] = []
	for k in _registered_sectors.keys():
		var c: Vector2i = k as Vector2i
		var dist: int = maxi(absi(c.x - center.x), absi(c.y - center.y))
		if dist <= load_radius and not _loaded_sectors.has(c) and not _pending_queue.has(c):
			candidates.append(c)
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.distance_squared_to(center) < b.distance_squared_to(center)
	)
	for c in candidates:
		_pending_queue.append(c)

func _load_sector_now(coord: Vector2i) -> void:
	if _loaded_sectors.has(coord) or road_network == null or assets == null:
		return
	var data: Dictionary = CitySectorBuilder.build_sector(coord, road_network, assets)
	var node: Node3D = data["root"] as Node3D
	if node != null:
		add_child(node)
	_loaded_sectors[coord] = data
	sector_loaded.emit(coord, str(data.get("district_name", "")))

func _unload_sector_now(coord: Vector2i) -> void:
	if not _loaded_sectors.has(coord):
		return
	var data: Dictionary = _loaded_sectors[coord] as Dictionary
	var node: Node3D = data.get("root", null) as Node3D
	if node != null:
		node.queue_free()
	_loaded_sectors.erase(coord)
	sector_unloaded.emit(coord)

func get_nearby_aabb_colliders(x: float, z: float, radius: float = 28.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var c: Vector2i = CityRoadNetwork.world_to_city_sector(x, z)
	for sz in range(c.y - 1, c.y + 2):
		for sx in range(c.x - 1, c.x + 2):
			var key := Vector2i(sx, sz)
			if not _loaded_sectors.has(key):
				continue
			var data: Dictionary = _loaded_sectors[key] as Dictionary
			var arr: Array = data.get("colliders_aabb", [])
			for box in arr:
				var bx: float = float(box["cx"])
				var bz: float = float(box["cz"])
				var reach: float = radius + maxf(float(box["hx"]), float(box["hz"]))
				if absf(bx - x) <= reach and absf(bz - z) <= reach:
					out.append(box as Dictionary)
	return out

func get_nearby_circle_colliders(x: float, z: float, radius: float = 16.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var c: Vector2i = CityRoadNetwork.world_to_city_sector(x, z)
	for sz in range(c.y - 1, c.y + 2):
		for sx in range(c.x - 1, c.x + 2):
			var key := Vector2i(sx, sz)
			if not _loaded_sectors.has(key):
				continue
			var data: Dictionary = _loaded_sectors[key] as Dictionary
			var arr: Array = data.get("colliders_circle", [])
			for item in arr:
				var ix: float = float(item["x"])
				var iz: float = float(item["z"])
				var reach: float = radius + float(item["r"])
				if absf(ix - x) <= reach and absf(iz - z) <= reach:
					out.append(item as Dictionary)
	return out
