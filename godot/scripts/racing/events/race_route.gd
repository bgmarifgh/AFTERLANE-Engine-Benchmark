class_name RaceRoute
extends RefCounted

## AFTERLANE Phase 4 — Validated Ordered Route of RaceCheckpoints

var checkpoints: Array[RaceCheckpoint] = []
var is_loop: bool = false
var _total_distance_m: float = 0.0

func build_from_points(points: Array[Vector3], radius_m: float, loop: bool) -> void:
	checkpoints.clear()
	is_loop = loop
	_total_distance_m = 0.0
	var count: int = points.size()
	if count < 2:
		return
	for i in range(count):
		var cur: Vector3 = points[i]
		var next_pt: Vector3 = points[(i + 1) % count] if (loop or i + 1 < count) else cur
		var prev_pt: Vector3 = points[maxi(0, i - 1)]
		var fwd3: Vector3 = (next_pt - cur) if i + 1 < count or loop else (cur - prev_pt)
		var fwd2 := Vector2(fwd3.x, fwd3.z)
		if fwd2.length_squared() < 0.0001:
			fwd2 = Vector2.RIGHT
		checkpoints.append(RaceCheckpoint.new(
			i,
			cur,
			radius_m,
			fwd2.normalized(),
			i == 0,
			(not loop and i == count - 1) or (loop and i == 0)
		))
		if i > 0:
			_total_distance_m += points[i - 1].distance_to(cur)
	if loop and count >= 2:
		_total_distance_m += points[count - 1].distance_to(points[0])

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if checkpoints.size() < 2:
		errors.append("Route must contain at least 2 checkpoints.")
		return errors
	if is_loop and checkpoints.size() < 3:
		errors.append("Circuit route must contain at least 3 checkpoints.")
	for i in range(1, checkpoints.size()):
		var prev: RaceCheckpoint = checkpoints[i - 1]
		var cur: RaceCheckpoint = checkpoints[i]
		if prev.position.distance_to(cur.position) < 2.0:
			errors.append("Duplicate or overlapping consecutive checkpoints at index %d." % i)
	return errors

func is_valid() -> bool:
	return validate().is_empty()

func get_count() -> int:
	return checkpoints.size()

func get_checkpoint(idx: int) -> RaceCheckpoint:
	if idx < 0 or idx >= checkpoints.size():
		return null
	return checkpoints[idx]

func get_total_distance_m() -> float:
	return _total_distance_m

func get_map_markers(active_index: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cp in checkpoints:
		out.append({
			"pos": Vector2(cp.position.x, cp.position.z),
			"label": "F" if cp.is_finish and not is_loop else str(cp.index + 1),
			"active": cp.index == active_index
		})
	return out
