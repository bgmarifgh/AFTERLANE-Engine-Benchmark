class_name RaceResults
extends RefCounted

## AFTERLANE Phase 4 — Final Validated Event Results Snapshot
## Honest solo values only: position=1, competitor_count=1 unless future real MP supplies them.

var event_id: String = ""
var event_name: String = ""
var event_type: int = 0
var completed: bool = false
var dnf_reason: String = ""

var total_time_sec: float = -1.0
var best_lap_sec: float = -1.0
var lap_times: PackedFloat32Array = PackedFloat32Array()

var position: int = 1
var competitor_count: int = 1 # strictly 1 in solo mode (no fake online racers)

var drift_score: int = 0
var drift_target_score: int = 0
var best_drift_combo: float = 1.0
var is_new_best: bool = false
var previous_best_time: float = -1.0
var previous_best_score: int = 0
var ghost_delta_sec: float = 0.0
var has_ghost_comparison: bool = false
