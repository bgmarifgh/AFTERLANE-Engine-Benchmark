class_name GhostRecorder
extends RefCounted

## AFTERLANE Phase 4 — Lightweight Fixed-Interval Ghost Recorder
## Samples real player vehicle state at 10 Hz into a compact GhostData buffer.

const SAMPLE_INTERVAL_SEC: float = 0.10

var is_recording: bool = false
var _data: GhostData
var _next_sample_t: float = 0.0
var _event_id: String = ""
var _vehicle_id: String = ""

func start(ev_id: String, veh_id: String) -> void:
	_event_id = ev_id
	_vehicle_id = veh_id
	_data = GhostData.new()
	_data.event_id = ev_id
	_data.vehicle_id = veh_id
	_next_sample_t = 0.0
	is_recording = true

func stop() -> void:
	is_recording = false

func record_sample(
	elapsed_sec: float,
	world_pos: Vector3,
	rot_euler: Vector3,
	speed_ms: float,
	gear_label: String,
	force_sample: bool = false
) -> void:
	if not is_recording or _data == null:
		return
	if elapsed_sec > GhostData.MAX_DURATION_SEC:
		is_recording = false
		return
	if not force_sample and elapsed_sec < _next_sample_t:
		return
	var g_idx: int = _parse_gear_idx(gear_label)
	var ok: bool = _data.append_sample(elapsed_sec, world_pos, rot_euler, speed_ms, g_idx)
	if not ok:
		is_recording = false
		return
	_next_sample_t = elapsed_sec + SAMPLE_INTERVAL_SEC

func finalize(total_time_sec: float, best_lap_sec: float, final_pos: Vector3, final_rot: Vector3, final_spd: float, gear_label: String) -> GhostData:
	if _data != null and is_recording:
		record_sample(total_time_sec, final_pos, final_rot, final_spd, gear_label, true)
	is_recording = false
	if _data == null:
		return null
	_data.best_time_sec = total_time_sec
	_data.best_lap_sec = best_lap_sec
	if not _data.validate():
		return null
	return _data

static func _parse_gear_idx(label: String) -> int:
	if label == "R":
		return -1
	if label == "N":
		return 0
	if label.is_valid_int():
		return label.to_int()
	return 1
