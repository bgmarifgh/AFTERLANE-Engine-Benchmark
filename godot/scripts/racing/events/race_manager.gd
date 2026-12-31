class_name RaceManager
extends Node

## AFTERLANE Phase 4 — Modular Open-World Race & Drift Event Coordinator
## Modes: FREE_ROAM (default), POINT_TO_POINT, CIRCUIT, DRIFT_CHALLENGE.
## Keeps zero heavy per-frame work when idle in FREE_ROAM.
## Strictly solo honest results (P1 / 1) with ZERO fake opponents or multiplayer.

enum DrivingMode {
	FREE_ROAM = 0,
	POINT_TO_POINT = 1,
	CIRCUIT = 2,
	DRIFT_CHALLENGE = 3
}

const RECORDS_SAVE_PATH: String = "user://afterlane_race_records.json"
const RECORDS_VERSION: int = 1
const COUNTDOWN_DURATION_SEC: float = 3.0
const WRONG_WAY_DOT_THRESHOLD: float = -0.45
const WRONG_WAY_CLEAR_DOT: float = -0.10
const WRONG_WAY_TRIGGER_SEC: float = 0.75
const WRONG_WAY_MIN_SPEED_MS: float = 3.5
const DRIFT_CORRIDOR_RADIUS_M: float = 52.0
const EVENT_PROXIMITY_RADIUS_M: float = 45.0

signal mode_changed(new_mode: int, event_def: RaceDefinition)
signal event_started(event_def: RaceDefinition)
signal event_finished(results: RaceResults)
signal checkpoint_passed(cp_index: int, total_cps: int, current_lap: int, total_laps: int)
signal lap_completed(lap_number: int, lap_time_sec: float)
signal wrong_way_changed(is_wrong_way: bool)
signal go_signal()
signal reposition_vehicle_requested(world_pos: Vector3, yaw_rad: float)
signal toast_requested(message: String, duration_sec: float)

var driving_mode: int = DrivingMode.FREE_ROAM
var active_event: RaceDefinition
var active_route: RaceRoute
var timer: RaceTimer = RaceTimer.new()
var drift: DriftScoring = DriftScoring.new()
var ghost_recorder: GhostRecorder = GhostRecorder.new()
var ghost_playback: GhostPlayback

var events: Array[RaceDefinition] = []
var records: Dictionary = {} # event_id -> {"best_time": float, "best_score": int, "best_lap": float}

var free_roam_drift_enabled: bool = false
var online_session: OnlineRaceSessionInterface = null
var current_lap: int = 1
var next_checkpoint_idx: int = 1
var is_wrong_way: bool = false
var results_open: bool = false
var last_results: RaceResults

var _wrong_way_timer: float = 0.0
var _go_flash_timer: float = 0.0
var _beacon_root: Node3D
var _active_beacon: MeshInstance3D
var _next_beacon: MeshInstance3D
var _start_markers: Array[MeshInstance3D] = []
var _ghost_delta_sec: float = 0.0
var _has_ghost_delta: bool = false
var _last_drift_zone_ok: bool = true

func setup(world_root: Node3D, playback_node: GhostPlayback) -> void:
	ghost_playback = playback_node
	events.clear()
	for ev in RaceCatalog.build_default_events():
		var errs: PackedStringArray = ev.validate()
		if errs.is_empty():
			events.append(ev)
		else:
			push_warning("RaceManager: Skipping invalid event '%s': %s" % [ev.event_id, ", ".join(errs)])
	_load_records()
	_build_visual_beacons(world_root)
	_update_start_markers_visibility()

func _build_visual_beacons(world_root: Node3D) -> void:
	if world_root == null:
		return
	_beacon_root = Node3D.new()
	_beacon_root.name = "RaceCheckpointBeacons"
	world_root.add_child(_beacon_root)

	# Lightweight unlit hollow rings (zero physics, zero shadows, zero lights)
	_active_beacon = _make_beacon_ring("ActiveCheckpointBeacon", Color(0.98, 0.72, 0.14, 0.56), 9.5, 4.6)
	_active_beacon.visible = false
	_beacon_root.add_child(_active_beacon)

	_next_beacon = _make_beacon_ring("NextCheckpointBeacon", Color(0.24, 0.86, 1.0, 0.28), 7.5, 2.8)
	_next_beacon.visible = false
	_beacon_root.add_child(_next_beacon)

	_start_markers.clear()
	for ev in events:
		var col: Color = Color(0.98, 0.72, 0.14, 0.42)
		if ev.event_type == RaceDefinition.EventType.CIRCUIT:
			col = Color(0.26, 0.90, 0.56, 0.42)
		elif ev.event_type == RaceDefinition.EventType.DRIFT_CHALLENGE:
			col = Color(0.96, 0.40, 0.26, 0.42)
		var ring: MeshInstance3D = _make_beacon_ring("StartRing_%s" % ev.event_id, col, 6.2, 2.0)
		ring.position = ev.start_pos + Vector3(0.0, 1.0, 0.0)
		_beacon_root.add_child(ring)
		_start_markers.append(ring)

func _make_beacon_ring(node_name: String, col: Color, radius: float, height: float) -> MeshInstance3D:
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 24
	cyl.cap_top = false
	cyl.cap_bottom = false
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = cyl
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _update_start_markers_visibility() -> void:
	var show_starts: bool = (driving_mode == DrivingMode.FREE_ROAM and not results_open)
	for m in _start_markers:
		if m != null:
			m.visible = show_starts

func set_free_roam_drift_enabled(enabled: bool) -> void:
	if free_roam_drift_enabled == enabled:
		return
	free_roam_drift_enabled = enabled
	if driving_mode == DrivingMode.FREE_ROAM:
		drift.reset()

func is_active_event() -> bool:
	return driving_mode != DrivingMode.FREE_ROAM and active_event != null and not results_open

func is_input_locked() -> bool:
	return is_active_event() and timer.is_counting_down

func get_go_flash_ratio() -> float:
	return clampf(_go_flash_timer / 1.1, 0.0, 1.0)

func get_drift_time_remaining() -> float:
	if driving_mode != DrivingMode.DRIFT_CHALLENGE or active_event == null:
		return 0.0
	return maxf(0.0, active_event.time_limit_sec - timer.elapsed_sec)

func is_inside_drift_zone() -> bool:
	return _last_drift_zone_ok

func get_ghost_delta_sec() -> float:
	return _ghost_delta_sec

func has_ghost_delta() -> bool:
	return _has_ghost_delta

func get_event_by_id(ev_id: String) -> RaceDefinition:
	for ev in events:
		if ev.event_id == ev_id:
			return ev
	return null

func get_record(ev_id: String) -> Dictionary:
	if records.has(ev_id) and records[ev_id] is Dictionary:
		return records[ev_id] as Dictionary
	return {"best_time": -1.0, "best_score": 0, "best_lap": -1.0}

func start_event(ev_id: String, vehicle_id: String = "charger_rt_classic") -> bool:
	var defn: RaceDefinition = get_event_by_id(ev_id)
	if defn == null:
		return false
	var route: RaceRoute = defn.build_route()
	if not route.is_valid():
		push_warning("RaceManager: Cannot start invalid route for '%s'." % ev_id)
		return false

	active_event = defn
	active_route = route
	results_open = false
	last_results = null
	current_lap = 1
	next_checkpoint_idx = 1
	is_wrong_way = false
	_wrong_way_timer = 0.0
	_go_flash_timer = 0.0
	_ghost_delta_sec = 0.0
	_has_ghost_delta = false
	_last_drift_zone_ok = true

	match defn.event_type:
		RaceDefinition.EventType.CIRCUIT:
			driving_mode = DrivingMode.CIRCUIT
		RaceDefinition.EventType.DRIFT_CHALLENGE:
			driving_mode = DrivingMode.DRIFT_CHALLENGE
		_:
			driving_mode = DrivingMode.POINT_TO_POINT

	drift.reset()
	timer.start_countdown(COUNTDOWN_DURATION_SEC)
	reposition_vehicle_requested.emit(defn.start_pos, defn.start_yaw)

	# Ghost setup only for timed races (not drift challenge)
	if ghost_playback != null:
		if defn.event_type != RaceDefinition.EventType.DRIFT_CHALLENGE:
			var saved_ghost: GhostData = GhostData.load_from_disk(defn.event_id)
			if saved_ghost != null:
				ghost_playback.load_ghost(saved_ghost)
				ghost_playback.stop_playback()
			else:
				ghost_playback.clear_ghost()
			ghost_recorder.start(defn.event_id, vehicle_id)
		else:
			ghost_playback.clear_ghost()
			ghost_recorder.stop()

	_update_start_markers_visibility()
	_sync_beacons()
	mode_changed.emit(driving_mode, active_event)
	event_started.emit(active_event)
	toast_requested.emit("%s — Get Ready!" % defn.event_name, 2.2)
	return true

func retry_current_event(vehicle_id: String = "charger_rt_classic") -> bool:
	if active_event == null:
		return false
	return start_event(active_event.event_id, vehicle_id)

func return_to_free_roam() -> void:
	timer.reset()
	drift.reset()
	ghost_recorder.stop()
	if ghost_playback != null:
		ghost_playback.stop_playback()
	active_event = null
	active_route = null
	driving_mode = DrivingMode.FREE_ROAM
	results_open = false
	is_wrong_way = false
	_wrong_way_timer = 0.0
	_go_flash_timer = 0.0
	_has_ghost_delta = false
	_ghost_delta_sec = 0.0
	if _active_beacon != null:
		_active_beacon.visible = false
	if _next_beacon != null:
		_next_beacon.visible = false
	_update_start_markers_visibility()
	mode_changed.emit(driving_mode, null)
	toast_requested.emit("Free Roam", 1.5)

func step(
	delta: float,
	car_pos: Vector3,
	car_rot_euler: Vector3,
	car_yaw: float,
	velocity_xz: Vector2,
	speed_ms: float,
	gear_label: String,
	ground_y: float,
	surface_type: String,
	collision_hit: bool,
	handbrake_active: bool
) -> void:
	if _go_flash_timer > 0.0:
		_go_flash_timer = maxf(0.0, _go_flash_timer - delta)

	# Idle fast-path in FREE_ROAM
	if driving_mode == DrivingMode.FREE_ROAM:
		if free_roam_drift_enabled:
			_last_drift_zone_ok = true
			drift.step(delta, velocity_xz, car_yaw, car_pos.y, ground_y, surface_type, collision_hit, handbrake_active, true)
		return

	if results_open or active_event == null or active_route == null:
		return

	var just_started: bool = timer.step(delta)
	if just_started:
		_go_flash_timer = 1.1
		if ghost_playback != null and ghost_playback.has_ghost():
			ghost_playback.start_playback()
		if driving_mode != DrivingMode.DRIFT_CHALLENGE:
			ghost_recorder.record_sample(0.0, car_pos, car_rot_euler, speed_ms, gear_label, true)
		go_signal.emit()

	if timer.is_counting_down:
		return

	if driving_mode == DrivingMode.DRIFT_CHALLENGE:
		_last_drift_zone_ok = _is_near_route_corridor(car_pos, DRIFT_CORRIDOR_RADIUS_M)
		drift.step(delta, velocity_xz, car_yaw, car_pos.y, ground_y, surface_type, collision_hit, handbrake_active, _last_drift_zone_ok)
		if timer.elapsed_sec >= active_event.time_limit_sec:
			drift.bank_now()
			_finish_event(car_pos, car_rot_euler, speed_ms, gear_label)
		return

	# Timed Race modes (POINT_TO_POINT & CIRCUIT)
	ghost_recorder.record_sample(timer.elapsed_sec, car_pos, car_rot_euler, speed_ms, gear_label, false)
	if ghost_playback != null and ghost_playback.has_ghost():
		ghost_playback.update_time(timer.elapsed_sec)
		_ghost_delta_sec = ghost_playback.get_delta_at_position(car_pos, timer.elapsed_sec)
		_has_ghost_delta = true
	else:
		_has_ghost_delta = false

	# Keep optional drift physics metric active during races too so drift bonus stays honest if queried
	_check_wrong_way(delta, car_pos, car_yaw, speed_ms)
	_check_checkpoint_gate(car_pos, car_rot_euler, speed_ms, gear_label)

func _check_checkpoint_gate(car_pos: Vector3, car_rot_euler: Vector3, speed_ms: float, gear_label: String) -> void:
	var cp: RaceCheckpoint = active_route.get_checkpoint(next_checkpoint_idx)
	if cp == null:
		return
	if not cp.contains_vehicle(car_pos):
		return

	var cp_count: int = active_route.get_count()
	if active_route.is_loop:
		if next_checkpoint_idx == 0:
			var lap_t: float = timer.finish_lap()
			lap_completed.emit(current_lap, lap_t)
			if current_lap >= active_event.lap_count:
				checkpoint_passed.emit(0, cp_count, current_lap, active_event.lap_count)
				_finish_event(car_pos, car_rot_euler, speed_ms, gear_label)
				return
			current_lap += 1
			next_checkpoint_idx = 1
			checkpoint_passed.emit(0, cp_count, current_lap, active_event.lap_count)
			toast_requested.emit("Lap %d / %d" % [current_lap, active_event.lap_count], 1.6)
		else:
			var passed_i: int = next_checkpoint_idx
			next_checkpoint_idx = (next_checkpoint_idx + 1) % cp_count
			checkpoint_passed.emit(passed_i, cp_count, current_lap, active_event.lap_count)
	else:
		var passed_i2: int = next_checkpoint_idx
		if next_checkpoint_idx >= cp_count - 1:
			checkpoint_passed.emit(passed_i2, cp_count, 1, 1)
			_finish_event(car_pos, car_rot_euler, speed_ms, gear_label)
			return
		next_checkpoint_idx += 1
		checkpoint_passed.emit(passed_i2, cp_count, 1, 1)

	_sync_beacons()

func _check_wrong_way(delta: float, car_pos: Vector3, car_yaw: float, speed_ms: float) -> void:
	var cp: RaceCheckpoint = active_route.get_checkpoint(next_checkpoint_idx)
	if cp == null:
		return
	if absf(speed_ms) < WRONG_WAY_MIN_SPEED_MS:
		_wrong_way_timer = maxf(0.0, _wrong_way_timer - delta * 2.0)
		if is_wrong_way and _wrong_way_timer <= 0.0:
			is_wrong_way = false
			wrong_way_changed.emit(false)
		return
	var to_cp := Vector2(cp.position.x - car_pos.x, cp.position.z - car_pos.z)
	if to_cp.length_squared() < 16.0:
		return
	var dir_to_cp: Vector2 = to_cp.normalized()
	var fwd := Vector2(-sin(car_yaw), -cos(car_yaw))
	var align: float = fwd.dot(dir_to_cp)
	if align < WRONG_WAY_DOT_THRESHOLD:
		_wrong_way_timer += delta
		if not is_wrong_way and _wrong_way_timer >= WRONG_WAY_TRIGGER_SEC:
			is_wrong_way = true
			wrong_way_changed.emit(true)
	elif align > WRONG_WAY_CLEAR_DOT:
		_wrong_way_timer = 0.0
		if is_wrong_way:
			is_wrong_way = false
			wrong_way_changed.emit(false)

func _finish_event(car_pos: Vector3, car_rot_euler: Vector3, speed_ms: float, gear_label: String) -> void:
	timer.stop()
	results_open = true
	is_wrong_way = false
	if _active_beacon != null:
		_active_beacon.visible = false
	if _next_beacon != null:
		_next_beacon.visible = false
	if ghost_playback != null:
		ghost_playback.stop_playback()

	var rec: Dictionary = get_record(active_event.event_id).duplicate()
	var prev_time: float = float(rec.get("best_time", -1.0))
	var prev_score: int = int(rec.get("best_score", 0))
	var prev_lap: float = float(rec.get("best_lap", -1.0))

	var res := RaceResults.new()
	res.event_id = active_event.event_id
	res.event_name = active_event.event_name
	res.event_type = int(active_event.event_type)
	res.completed = true
	res.position = 1
	res.competitor_count = 1 # strictly solo until real multiplayer exists
	res.total_time_sec = timer.elapsed_sec
	res.best_lap_sec = timer.best_lap_sec if active_route.is_loop else timer.elapsed_sec
	res.lap_times = timer.lap_times
	res.drift_score = drift.banked_score
	res.drift_target_score = active_event.drift_target_score
	res.best_drift_combo = drift.best_combo_multiplier
	res.previous_best_time = prev_time
	res.previous_best_score = prev_score

	if driving_mode == DrivingMode.DRIFT_CHALLENGE:
		res.is_new_best = (res.drift_score > prev_score)
		if res.is_new_best:
			rec["best_score"] = res.drift_score
			records[active_event.event_id] = rec
			_save_records()
	else:
		res.has_ghost_comparison = prev_time > 0.0
		if res.has_ghost_comparison:
			res.ghost_delta_sec = res.total_time_sec - prev_time
		res.is_new_best = (prev_time < 0.0 or res.total_time_sec < prev_time)
		if res.is_new_best:
			rec["best_time"] = snappedf(res.total_time_sec, 0.001)
			if prev_lap < 0.0 or res.best_lap_sec < prev_lap:
				rec["best_lap"] = snappedf(res.best_lap_sec, 0.001)
			records[active_event.event_id] = rec
			_save_records()
			var new_ghost: GhostData = ghost_recorder.finalize(res.total_time_sec, res.best_lap_sec, car_pos, car_rot_euler, speed_ms, gear_label)
			if new_ghost != null:
				new_ghost.save_to_disk()
		else:
			ghost_recorder.stop()

	last_results = res
	event_finished.emit(res)

func _sync_beacons() -> void:
	if _active_beacon == null or _next_beacon == null:
		return
	if active_route == null or driving_mode == DrivingMode.FREE_ROAM or driving_mode == DrivingMode.DRIFT_CHALLENGE:
		_active_beacon.visible = false
		_next_beacon.visible = false
		return
	var cur_cp: RaceCheckpoint = active_route.get_checkpoint(next_checkpoint_idx)
	if cur_cp != null:
		_active_beacon.visible = true
		_active_beacon.position = cur_cp.position + Vector3(0.0, 2.3, 0.0)
	else:
		_active_beacon.visible = false

	var nxt_idx: int = -1
	if active_route.is_loop:
		nxt_idx = (next_checkpoint_idx + 1) % active_route.get_count()
		if next_checkpoint_idx == 0 and current_lap >= active_event.lap_count:
			nxt_idx = -1
	elif next_checkpoint_idx + 1 < active_route.get_count():
		nxt_idx = next_checkpoint_idx + 1
	var nxt_cp: RaceCheckpoint = active_route.get_checkpoint(nxt_idx)
	if nxt_cp != null:
		_next_beacon.visible = true
		_next_beacon.position = nxt_cp.position + Vector3(0.0, 1.4, 0.0)
	else:
		_next_beacon.visible = false

func _is_near_route_corridor(pos: Vector3, max_radius: float) -> bool:
	if active_route == null:
		return true
	var r2: float = max_radius * max_radius
	var cps: Array[RaceCheckpoint] = active_route.checkpoints
	for i in range(cps.size()):
		var a: Vector3 = cps[i].position
		if pos.distance_squared_to(a) <= r2:
			return true
		if i + 1 < cps.size():
			var b: Vector3 = cps[i + 1].position
			var ab := Vector2(b.x - a.x, b.z - a.z)
			var len2: float = ab.length_squared()
			if len2 > 0.01:
				var ap := Vector2(pos.x - a.x, pos.z - a.z)
				var t: float = clampf(ap.dot(ab) / len2, 0.0, 1.0)
				var closest := Vector2(a.x, a.z) + ab * t
				var dx: float = pos.x - closest.x
				var dz: float = pos.z - closest.y
				if (dx * dx + dz * dz) <= r2:
					return true
	return false

func get_nearest_start_event(car_xz: Vector2) -> Dictionary:
	if driving_mode != DrivingMode.FREE_ROAM or results_open:
		return {}
	var best_ev: RaceDefinition = null
	var best_d: float = EVENT_PROXIMITY_RADIUS_M
	for ev in events:
		var d: float = car_xz.distance_to(Vector2(ev.start_pos.x, ev.start_pos.z))
		if d <= best_d:
			best_d = d
			best_ev = ev
	if best_ev == null:
		return {}
	return {"event": best_ev, "distance_m": best_d}

func get_event_list_snapshot(car_xz: Vector2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ev in events:
		var rec: Dictionary = get_record(ev.event_id)
		out.append({
			"event": ev,
			"distance_m": car_xz.distance_to(Vector2(ev.start_pos.x, ev.start_pos.z)),
			"best_time": float(rec.get("best_time", -1.0)),
			"best_score": int(rec.get("best_score", 0))
		})
	return out

func get_map_checkpoints() -> Array[Dictionary]:
	if driving_mode == DrivingMode.FREE_ROAM or active_route == null:
		var markers: Array[Dictionary] = []
		for ev in events:
			markers.append({
				"pos": Vector2(ev.start_pos.x, ev.start_pos.z),
				"label": ev.get_type_label().left(1),
				"active": false
			})
		return markers
	return active_route.get_map_markers(next_checkpoint_idx)

func _save_records() -> void:
	var payload: Dictionary = {"v": RECORDS_VERSION, "records": records}
	var f := FileAccess.open(RECORDS_SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()

func _load_records() -> void:
	records.clear()
	if not FileAccess.file_exists(RECORDS_SAVE_PATH):
		return
	var f := FileAccess.open(RECORDS_SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var txt: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed as Dictionary
	if int(d.get("v", -1)) != RECORDS_VERSION:
		return
	var raw_rec: Variant = d.get("records", null)
	if raw_rec is Dictionary:
		records = (raw_rec as Dictionary).duplicate(true)
