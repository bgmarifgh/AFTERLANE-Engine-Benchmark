class_name RaceCheckpoint
extends RefCounted

## AFTERLANE Phase 4 — Single Ordered Race Checkpoint Gate
## Lightweight zero-allocation XZ cylinder + elevation-band validation so
## stacked roads (e.g., Midtown East Tunnel under Ridge Crest Overpass) never cross-trigger.

var index: int = 0
var position: Vector3 = Vector3.ZERO
var radius_m: float = 11.0
var elev_tolerance_m: float = 4.5
var forward_xz: Vector2 = Vector2.RIGHT
var is_start: bool = false
var is_finish: bool = false

func _init(
	idx: int = 0,
	pos: Vector3 = Vector3.ZERO,
	radius: float = 11.0,
	fwd: Vector2 = Vector2.RIGHT,
	start_gate: bool = false,
	finish_gate: bool = false
) -> void:
	index = idx
	position = pos
	radius_m = maxf(radius, 3.0)
	forward_xz = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector2.RIGHT
	is_start = start_gate
	is_finish = finish_gate

func contains_vehicle(world_pos: Vector3) -> bool:
	if absf(world_pos.y - position.y) > elev_tolerance_m:
		return false
	var dx: float = world_pos.x - position.x
	var dz: float = world_pos.z - position.z
	return (dx * dx + dz * dz) <= (radius_m * radius_m)

func distance_sq_xz(world_xz: Vector2) -> float:
	var dx: float = world_xz.x - position.x
	var dz: float = world_xz.y - position.z
	return dx * dx + dz * dz
