class_name TelemetryRecorder
extends RefCounted

## Allocation-free frame-time tracker using PackedFloat32Array native C++ sort.

const RING_SIZE: int = 600
const MAX_RECORD_SAMPLES: int = 72000 # 20 min @ 60 FPS (~288 KB)
const WARMUP_SEC: float = 120.0
const RECORD_SEC: float = 300.0

var phase: String = "idle" # idle | warmup | recording | done
var elapsed: float = 0.0
var load_time_ms: float = 0.0

var _ring: PackedFloat32Array = PackedFloat32Array()
var _scratch: PackedFloat32Array = PackedFloat32Array()
var _ring_idx: int = 0
var _ring_filled: int = 0

var _recorded: PackedFloat32Array = PackedFloat32Array()
var _recorded_count: int = 0

# Idle vs Moving diagnostic accumulators (measures FPS variance without guessing)
var _idle_ms_sum: float = 0.0
var _idle_count: int = 0
var _idle_objs_sum: int = 0
var _idle_draws_sum: int = 0
var _move_ms_sum: float = 0.0
var _move_count: int = 0
var _move_objs_sum: int = 0
var _move_draws_sum: int = 0

# Open-clearing/roadside vs dense-forest diagnostic accumulators (E2 profiling)
var _open_ms_sum: float = 0.0
var _open_count: int = 0
var _open_draws_sum: int = 0
var _open_trees_sum: int = 0
var _dense_ms_sum: float = 0.0
var _dense_count: int = 0
var _dense_draws_sum: int = 0
var _dense_trees_sum: int = 0

# Abandoned town & drivable car diagnostic accumulators (E3 profiling)
var _town_ms_sum: float = 0.0
var _town_count: int = 0
var _town_draws_sum: int = 0
var _drive_ms_sum: float = 0.0
var _drive_count: int = 0
var _drive_draws_sum: int = 0
var _drive_speed_sum: float = 0.0

# E4 industrial, farmland & river diagnostic accumulators
var _ind_ms_sum: float = 0.0
var _ind_count: int = 0
var _ind_draws_sum: int = 0
var _farm_ms_sum: float = 0.0
var _farm_count: int = 0
var _farm_draws_sum: int = 0
var _river_ms_sum: float = 0.0
var _river_count: int = 0
var _river_draws_sum: int = 0

# E5 per-weather performance diagnostic accumulators
var _wx_clear_ms_sum: float = 0.0
var _wx_clear_count: int = 0
var _wx_clear_draws_sum: int = 0
var _wx_cloudy_ms_sum: float = 0.0
var _wx_cloudy_count: int = 0
var _wx_cloudy_draws_sum: int = 0
var _wx_rain_ms_sum: float = 0.0
var _wx_rain_count: int = 0
var _wx_rain_draws_sum: int = 0
var _wx_fog_ms_sum: float = 0.0
var _wx_fog_count: int = 0
var _wx_fog_draws_sum: int = 0

# v0.13.0-pipeline 8-scenario benchmark matrix
var _scenarios: Dictionary = {}

var last_stats: Dictionary = {
	"avg_fps": 0.0,
	"low_1pct_fps": 0.0,
	"p50_ms": 0.0,
	"p95_ms": 0.0,
	"p99_ms": 0.0,
	"min_ms": 0.0,
	"max_ms": 0.0,
	"over_33ms_pct": 0.0,
	"samples": 0
}

func _init() -> void:
	_ring.resize(RING_SIZE)
	_scratch.resize(RING_SIZE)
	_reset_scenarios()

func _reset_scenarios() -> void:
	_scenarios.clear()
	for sname in ["open_field", "forest_walk", "town_drive", "forest_drive", "rain_drive", "night_drive", "indoor_building", "sector_crossing"]:
		_scenarios[sname] = {"ms_sum": 0.0, "draws_sum": 0, "count": 0}

func _acc_scenario(sname: String, ms: float, draws: int) -> void:
	var s: Dictionary = _scenarios[sname]
	var c: int = int(s["count"])
	if c >= 3600:
		s["ms_sum"] = float(s["ms_sum"]) * 0.5
		s["draws_sum"] = int(int(s["draws_sum"]) * 0.5)
		c = int(c * 0.5)
	s["ms_sum"] = float(s["ms_sum"]) + ms
	s["draws_sum"] = int(s["draws_sum"]) + draws
	s["count"] = c + 1

func record_frame(
	frame_ms: float,
	delta: float,
	is_moving: bool = false,
	objs: int = 0,
	draws: int = 0,
	forest_zone: String = "open_clearing",
	visible_trees: int = 0,
	is_driving: bool = false,
	speed_kmh: float = 0.0,
	weather_state: String = "CLEAR",
	is_night: bool = false,
	is_indoor: bool = false,
	is_sector_crossing: bool = false
) -> String:
	## Records a frame sample and returns a short event string on phase transitions (or "").
	var clamped_ms: float = clampf(frame_ms, 0.5, 250.0)
	_ring[_ring_idx] = clamped_ms
	_ring_idx = (_ring_idx + 1) % RING_SIZE
	if _ring_filled < RING_SIZE:
		_ring_filled += 1

	# Split idle vs moving metrics (reset gently after 3600 samples so readings stay responsive)
	if is_moving:
		if _move_count >= 3600:
			_move_ms_sum *= 0.5; _move_objs_sum = int(_move_objs_sum * 0.5); _move_draws_sum = int(_move_draws_sum * 0.5); _move_count = int(_move_count * 0.5)
		_move_ms_sum += clamped_ms
		_move_objs_sum += objs
		_move_draws_sum += draws
		_move_count += 1
	else:
		if _idle_count >= 3600:
			_idle_ms_sum *= 0.5; _idle_objs_sum = int(_idle_objs_sum * 0.5); _idle_draws_sum = int(_idle_draws_sum * 0.5); _idle_count = int(_idle_count * 0.5)
		_idle_ms_sum += clamped_ms
		_idle_objs_sum += objs
		_idle_draws_sum += draws
		_idle_count += 1

	# Split open clearing/roadside vs dense forest vs town metrics (E2/E3 profiling)
	if forest_zone == "dense_forest":
		if _dense_count >= 3600:
			_dense_ms_sum *= 0.5; _dense_draws_sum = int(_dense_draws_sum * 0.5); _dense_trees_sum = int(_dense_trees_sum * 0.5); _dense_count = int(_dense_count * 0.5)
		_dense_ms_sum += clamped_ms
		_dense_draws_sum += draws
		_dense_trees_sum += visible_trees
		_dense_count += 1
	elif forest_zone == "town":
		if _town_count >= 3600:
			_town_ms_sum *= 0.5; _town_draws_sum = int(_town_draws_sum * 0.5); _town_count = int(_town_count * 0.5)
		_town_ms_sum += clamped_ms
		_town_draws_sum += draws
		_town_count += 1
	elif forest_zone == "industrial":
		if _ind_count >= 3600:
			_ind_ms_sum *= 0.5; _ind_draws_sum = int(_ind_draws_sum * 0.5); _ind_count = int(_ind_count * 0.5)
		_ind_ms_sum += clamped_ms
		_ind_draws_sum += draws
		_ind_count += 1
	elif forest_zone == "farm":
		if _farm_count >= 3600:
			_farm_ms_sum *= 0.5; _farm_draws_sum = int(_farm_draws_sum * 0.5); _farm_count = int(_farm_count * 0.5)
		_farm_ms_sum += clamped_ms
		_farm_draws_sum += draws
		_farm_count += 1
	elif forest_zone == "river":
		if _river_count >= 3600:
			_river_ms_sum *= 0.5; _river_draws_sum = int(_river_draws_sum * 0.5); _river_count = int(_river_count * 0.5)
		_river_ms_sum += clamped_ms
		_river_draws_sum += draws
		_river_count += 1
	elif forest_zone == "open_clearing" or forest_zone == "roadside":
		if _open_count >= 3600:
			_open_ms_sum *= 0.5; _open_draws_sum = int(_open_draws_sum * 0.5); _open_trees_sum = int(_open_trees_sum * 0.5); _open_count = int(_open_count * 0.5)
		_open_ms_sum += clamped_ms
		_open_draws_sum += draws
		_open_trees_sum += visible_trees
		_open_count += 1

	if is_driving:
		if _drive_count >= 3600:
			_drive_ms_sum *= 0.5; _drive_draws_sum = int(_drive_draws_sum * 0.5); _drive_speed_sum *= 0.5; _drive_count = int(_drive_count * 0.5)
		_drive_ms_sum += clamped_ms
		_drive_draws_sum += draws
		_drive_speed_sum += speed_kmh
		_drive_count += 1

	# Split frame metrics per E5 weather state
	if weather_state == "RAIN":
		if _wx_rain_count >= 3600:
			_wx_rain_ms_sum *= 0.5; _wx_rain_draws_sum = int(_wx_rain_draws_sum * 0.5); _wx_rain_count = int(_wx_rain_count * 0.5)
		_wx_rain_ms_sum += clamped_ms; _wx_rain_draws_sum += draws; _wx_rain_count += 1
	elif weather_state == "FOG":
		if _wx_fog_count >= 3600:
			_wx_fog_ms_sum *= 0.5; _wx_fog_draws_sum = int(_wx_fog_draws_sum * 0.5); _wx_fog_count = int(_wx_fog_count * 0.5)
		_wx_fog_ms_sum += clamped_ms; _wx_fog_draws_sum += draws; _wx_fog_count += 1
	elif weather_state == "CLOUDY":
		if _wx_cloudy_count >= 3600:
			_wx_cloudy_ms_sum *= 0.5; _wx_cloudy_draws_sum = int(_wx_cloudy_draws_sum * 0.5); _wx_cloudy_count = int(_wx_cloudy_count * 0.5)
		_wx_cloudy_ms_sum += clamped_ms; _wx_cloudy_draws_sum += draws; _wx_cloudy_count += 1
	else:
		if _wx_clear_count >= 3600:
			_wx_clear_ms_sum *= 0.5; _wx_clear_draws_sum = int(_wx_clear_draws_sum * 0.5); _wx_clear_count = int(_wx_clear_count * 0.5)
		_wx_clear_ms_sum += clamped_ms; _wx_clear_draws_sum += draws; _wx_clear_count += 1

	# 8-scenario profiling buckets
	if is_indoor:
		_acc_scenario("indoor_building", clamped_ms, draws)
	if is_sector_crossing:
		_acc_scenario("sector_crossing", clamped_ms, draws)
	if is_driving:
		if weather_state == "RAIN":
			_acc_scenario("rain_drive", clamped_ms, draws)
		if is_night:
			_acc_scenario("night_drive", clamped_ms, draws)
		if forest_zone == "town" or forest_zone == "industrial":
			_acc_scenario("town_drive", clamped_ms, draws)
		elif forest_zone == "dense_forest":
			_acc_scenario("forest_drive", clamped_ms, draws)
	else:
		if forest_zone == "dense_forest" and is_moving:
			_acc_scenario("forest_walk", clamped_ms, draws)
		elif (forest_zone == "open_clearing" or forest_zone == "roadside" or forest_zone == "farm") and not is_indoor:
			_acc_scenario("open_field", clamped_ms, draws)

	if phase == "warmup":
		elapsed += delta
		if elapsed >= WARMUP_SEC:
			phase = "recording"
			elapsed = 0.0
			_recorded_count = 0
			_recorded.resize(MAX_RECORD_SAMPLES)
			return "recording_started"
	elif phase == "recording":
		elapsed += delta
		if _recorded_count < MAX_RECORD_SAMPLES:
			_recorded[_recorded_count] = clamped_ms
			_recorded_count += 1
		if elapsed >= RECORD_SEC:
			phase = "done"
			return "recording_done"
	return ""

func get_idle_move_summary() -> Dictionary:
	var idle_fps: float = 1000.0 / maxf(_idle_ms_sum / float(maxi(1, _idle_count)), 0.001) if _idle_count > 0 else 0.0
	var move_fps: float = 1000.0 / maxf(_move_ms_sum / float(maxi(1, _move_count)), 0.001) if _move_count > 0 else 0.0
	return {
		"idle_fps": idle_fps,
		"idle_samples": _idle_count,
		"idle_avg_objs": float(_idle_objs_sum) / float(maxi(1, _idle_count)) if _idle_count > 0 else 0.0,
		"idle_avg_draws": float(_idle_draws_sum) / float(maxi(1, _idle_count)) if _idle_count > 0 else 0.0,
		"move_fps": move_fps,
		"move_samples": _move_count,
		"move_avg_objs": float(_move_objs_sum) / float(maxi(1, _move_count)) if _move_count > 0 else 0.0,
		"move_avg_draws": float(_move_draws_sum) / float(maxi(1, _move_count)) if _move_count > 0 else 0.0
	}

func get_forest_zone_summary() -> Dictionary:
	var open_fps: float = 1000.0 / maxf(_open_ms_sum / float(maxi(1, _open_count)), 0.001) if _open_count > 0 else 0.0
	var dense_fps: float = 1000.0 / maxf(_dense_ms_sum / float(maxi(1, _dense_count)), 0.001) if _dense_count > 0 else 0.0
	return {
		"open_fps": open_fps,
		"open_samples": _open_count,
		"open_avg_draws": float(_open_draws_sum) / float(maxi(1, _open_count)) if _open_count > 0 else 0.0,
		"open_avg_trees": float(_open_trees_sum) / float(maxi(1, _open_count)) if _open_count > 0 else 0.0,
		"dense_fps": dense_fps,
		"dense_samples": _dense_count,
		"dense_avg_draws": float(_dense_draws_sum) / float(maxi(1, _dense_count)) if _dense_count > 0 else 0.0,
		"dense_avg_trees": float(_dense_trees_sum) / float(maxi(1, _dense_count)) if _dense_count > 0 else 0.0
	}

func get_town_driving_summary() -> Dictionary:
	var town_fps: float = 1000.0 / maxf(_town_ms_sum / float(maxi(1, _town_count)), 0.001) if _town_count > 0 else 0.0
	var drive_fps: float = 1000.0 / maxf(_drive_ms_sum / float(maxi(1, _drive_count)), 0.001) if _drive_count > 0 else 0.0
	return {
		"town_fps": town_fps,
		"town_samples": _town_count,
		"town_avg_draws": float(_town_draws_sum) / float(maxi(1, _town_count)) if _town_count > 0 else 0.0,
		"drive_fps": drive_fps,
		"drive_samples": _drive_count,
		"drive_avg_draws": float(_drive_draws_sum) / float(maxi(1, _drive_count)) if _drive_count > 0 else 0.0,
		"drive_avg_speed_kmh": _drive_speed_sum / float(maxi(1, _drive_count)) if _drive_count > 0 else 0.0
	}

func start_benchmark() -> void:
	phase = "warmup"
	elapsed = 0.0
	_recorded_count = 0
	_idle_ms_sum = 0.0; _idle_count = 0; _idle_objs_sum = 0; _idle_draws_sum = 0
	_move_ms_sum = 0.0; _move_count = 0; _move_objs_sum = 0; _move_draws_sum = 0
	_open_ms_sum = 0.0; _open_count = 0; _open_draws_sum = 0; _open_trees_sum = 0
	_dense_ms_sum = 0.0; _dense_count = 0; _dense_draws_sum = 0; _dense_trees_sum = 0
	_town_ms_sum = 0.0; _town_count = 0; _town_draws_sum = 0
	_ind_ms_sum = 0.0; _ind_count = 0; _ind_draws_sum = 0
	_farm_ms_sum = 0.0; _farm_count = 0; _farm_draws_sum = 0
	_river_ms_sum = 0.0; _river_count = 0; _river_draws_sum = 0
	_drive_ms_sum = 0.0; _drive_count = 0; _drive_draws_sum = 0; _drive_speed_sum = 0.0
	_wx_clear_ms_sum = 0.0; _wx_clear_count = 0; _wx_clear_draws_sum = 0
	_wx_cloudy_ms_sum = 0.0; _wx_cloudy_count = 0; _wx_cloudy_draws_sum = 0
	_wx_rain_ms_sum = 0.0; _wx_rain_count = 0; _wx_rain_draws_sum = 0
	_wx_fog_ms_sum = 0.0; _wx_fog_count = 0; _wx_fog_draws_sum = 0
	_reset_scenarios()
	if _recorded.size() < MAX_RECORD_SAMPLES:
		_recorded.resize(MAX_RECORD_SAMPLES)

func get_e4_districts_summary() -> Dictionary:
	var ind_fps: float = 1000.0 / maxf(_ind_ms_sum / float(maxi(1, _ind_count)), 0.001) if _ind_count > 0 else 0.0
	var farm_fps: float = 1000.0 / maxf(_farm_ms_sum / float(maxi(1, _farm_count)), 0.001) if _farm_count > 0 else 0.0
	var river_fps: float = 1000.0 / maxf(_river_ms_sum / float(maxi(1, _river_count)), 0.001) if _river_count > 0 else 0.0
	return {
		"industrial_fps": ind_fps,
		"industrial_samples": _ind_count,
		"industrial_avg_draws": float(_ind_draws_sum) / float(maxi(1, _ind_count)) if _ind_count > 0 else 0.0,
		"farm_fps": farm_fps,
		"farm_samples": _farm_count,
		"farm_avg_draws": float(_farm_draws_sum) / float(maxi(1, _farm_count)) if _farm_count > 0 else 0.0,
		"river_fps": river_fps,
		"river_samples": _river_count,
		"river_avg_draws": float(_river_draws_sum) / float(maxi(1, _river_count)) if _river_count > 0 else 0.0
	}

func get_weather_summary() -> Dictionary:
	return {
		"clear": {
			"avg_fps": 1000.0 / maxf(_wx_clear_ms_sum / float(maxi(1, _wx_clear_count)), 0.001) if _wx_clear_count > 0 else 0.0,
			"samples": _wx_clear_count,
			"avg_draws": float(_wx_clear_draws_sum) / float(maxi(1, _wx_clear_count)) if _wx_clear_count > 0 else 0.0
		},
		"cloudy": {
			"avg_fps": 1000.0 / maxf(_wx_cloudy_ms_sum / float(maxi(1, _wx_cloudy_count)), 0.001) if _wx_cloudy_count > 0 else 0.0,
			"samples": _wx_cloudy_count,
			"avg_draws": float(_wx_cloudy_draws_sum) / float(maxi(1, _wx_cloudy_count)) if _wx_cloudy_count > 0 else 0.0
		},
		"rain": {
			"avg_fps": 1000.0 / maxf(_wx_rain_ms_sum / float(maxi(1, _wx_rain_count)), 0.001) if _wx_rain_count > 0 else 0.0,
			"samples": _wx_rain_count,
			"avg_draws": float(_wx_rain_draws_sum) / float(maxi(1, _wx_rain_count)) if _wx_rain_count > 0 else 0.0
		},
		"fog": {
			"avg_fps": 1000.0 / maxf(_wx_fog_ms_sum / float(maxi(1, _wx_fog_count)), 0.001) if _wx_fog_count > 0 else 0.0,
			"samples": _wx_fog_count,
			"avg_draws": float(_wx_fog_draws_sum) / float(maxi(1, _wx_fog_count)) if _wx_fog_count > 0 else 0.0
		}
	}

func get_scenarios_summary() -> Dictionary:
	var out: Dictionary = {}
	for k in _scenarios.keys():
		var s: Dictionary = _scenarios[k]
		var c: int = int(s["count"])
		out[k] = {
			"avg_fps": 1000.0 / maxf(float(s["ms_sum"]) / float(maxi(1, c)), 0.001) if c > 0 else 0.0,
			"avg_draws": float(int(s["draws_sum"])) / float(maxi(1, c)) if c > 0 else 0.0,
			"samples": c
		}
	return out

func phase_button_label() -> String:
	match phase:
		"warmup":
			var rem: int = maxi(0, int(ceil(WARMUP_SEC - elapsed)))
			return "W %d:%02d" % [rem / 60, rem % 60]
		"recording":
			var rem: int = maxi(0, int(ceil(RECORD_SEC - elapsed)))
			return "R %d:%02d" % [rem / 60, rem % 60]
		"done":
			return "Done"
		_:
			return "2m Run"

func compute_live_stats() -> Dictionary:
	if _ring_filled == 0:
		return last_stats
	if _scratch.size() != _ring_filled:
		_scratch.resize(_ring_filled)
	var sum: float = 0.0
	var over_budget: int = 0
	for i in range(_ring_filled):
		var v: float = _ring[i]
		_scratch[i] = v
		sum += v
		if v > 33.333:
			over_budget += 1
	_scratch.sort()
	last_stats = _summarize_sorted(_scratch, _ring_filled, sum, over_budget)
	return last_stats

func _compute_recorded_stats() -> Dictionary:
	if _recorded_count < 30:
		return compute_live_stats()
	var buf := PackedFloat32Array()
	buf.resize(_recorded_count)
	var sum: float = 0.0
	var over_budget: int = 0
	for i in range(_recorded_count):
		var v: float = _recorded[i]
		buf[i] = v
		sum += v
		if v > 33.333:
			over_budget += 1
	buf.sort()
	return _summarize_sorted(buf, _recorded_count, sum, over_budget)

static func _summarize_sorted(arr: PackedFloat32Array, n: int, sum: float, over_budget: int) -> Dictionary:
	var avg_ms: float = sum / float(n)
	var p50: float = arr[clampi(int(n * 0.50), 0, n - 1)]
	var p95: float = arr[clampi(int(n * 0.95), 0, n - 1)]
	var p99: float = arr[clampi(int(n * 0.99), 0, n - 1)]
	# 1% low FPS = inverse of mean of slowest 1% frames (closer to industry definition)
	var tail_count: int = maxi(1, int(ceil(float(n) * 0.01)))
	var tail_sum: float = 0.0
	for i in range(n - tail_count, n):
		tail_sum += arr[i]
	var tail_avg_ms: float = tail_sum / float(tail_count)
	return {
		"avg_fps": 1000.0 / maxf(avg_ms, 0.001),
		"low_1pct_fps": 1000.0 / maxf(tail_avg_ms, 0.001),
		"p50_ms": p50,
		"p95_ms": p95,
		"p99_ms": p99,
		"min_ms": arr[0],
		"max_ms": arr[n - 1],
		"over_33ms_pct": (float(over_budget) / float(n)) * 100.0,
		"samples": n
	}

func export_json(scene_config: Dictionary) -> String:
	var stats: Dictionary = _compute_recorded_stats()
	var ver_info: Dictionary = Engine.get_version_info()
	var payload := {
		"app": "AFTERLANE",
		"phase": "graphics_pipeline_overhaul",
		"version": "0.13.0-pipeline",
		"engine": "godot_" + str(ver_info.get("string", "4.4.1")),
		"renderer": "gl_compatibility",
		"gpu_adapter": RenderingServer.get_video_adapter_name(),
		"gpu_vendor": RenderingServer.get_video_adapter_vendor(),
		"os": OS.get_name(),
		"device": OS.get_model_name(),
		"cpu": OS.get_processor_name(),
		"cpu_cores": OS.get_processor_count(),
		"load_time_ms": load_time_ms,
		"static_mem_mib": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		"peak_static_mem_mib": Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0,
		"video_mem_mib": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"triangles_in_frame": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"objects_in_frame": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"audio_voices": int(scene_config.get("audio_voices", 0)),
		"multimesh_instances": int(scene_config.get("multimesh_instances", 0)),
		"occluders": int(scene_config.get("occluders", 0)),
		"idle_vs_moving": get_idle_move_summary(),
		"open_vs_dense_forest": get_forest_zone_summary(),
		"town_vs_forest_driving": get_town_driving_summary(),
		"e4_districts": get_e4_districts_summary(),
		"weather_states": get_weather_summary(),
		"scenarios": get_scenarios_summary(),
		"world_streaming": scene_config.get("streaming", {}),
		"world_persistence": scene_config.get("persistence", {}),
		"scene_config": scene_config,
		"benchmark_phase": phase,
		"recording_duration_sec": elapsed if phase != "idle" else 0.0,
		"stats": stats,
		"timestamp_unix": Time.get_unix_time_from_system()
	}
	var path: String = "user://afterlane_slice_%d.json" % int(Time.get_unix_time_from_system())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "  "))
		f.close()
		return "Saved: " + path
	return "Export failed: cannot write user://"
