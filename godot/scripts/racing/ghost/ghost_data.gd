class_name GhostData
extends RefCounted

## AFTERLANE Phase 4 — Compact Validated Ghost Replay Data Container
## Versioned local storage under user://ghosts/<event_id>.json with hard
## duration, sample-count, and file-size safety caps.
## Strictly single-player time-trial reference (NO multiplayer identity).

const FORMAT_VERSION: int = 1
const GHOST_DIR: String = "user://ghosts"
const MAX_DURATION_SEC: float = 300.0 # 5 minutes cap
const MAX_SAMPLES: int = 3000         # 10 Hz * 300 s
const MAX_FILE_BYTES: int = 524288    # 512 KB cap
const SAMPLE_STRIDE: int = 9          # [t, px, py, pz, yaw, pitch, roll, spd_ms, gear_idx]

var version: int = FORMAT_VERSION
var event_id: String = ""
var vehicle_id: String = ""
var best_time_sec: float = -1.0
var best_lap_sec: float = -1.0
# Flat PackedFloat32Array avoids Array[Dictionary] heap bloat on Android
var samples: PackedFloat32Array = PackedFloat32Array()

func get_sample_count() -> int:
	return samples.size() / SAMPLE_STRIDE

func get_duration_sec() -> float:
	var n: int = get_sample_count()
	if n <= 0:
		return 0.0
	return samples[(n - 1) * SAMPLE_STRIDE]

func clear() -> void:
	samples = PackedFloat32Array()
	best_time_sec = -1.0
	best_lap_sec = -1.0

func append_sample(
	t: float,
	pos: Vector3,
	rot_euler: Vector3,
	speed_ms: float,
	gear_idx: int
) -> bool:
	if t < 0.0 or t > MAX_DURATION_SEC:
		return false
	if get_sample_count() >= MAX_SAMPLES:
		return false
	samples.append(t)
	samples.append(pos.x)
	samples.append(pos.y)
	samples.append(pos.z)
	samples.append(rot_euler.y) # yaw
	samples.append(rot_euler.x) # pitch
	samples.append(rot_euler.z) # roll
	samples.append(speed_ms)
	samples.append(float(gear_idx))
	return true

func sample_at(t: float, out_pos_rot: PackedFloat32Array) -> bool:
	## Zero-alloc interpolation into out_pos_rot (size >= 8):
	## [px, py, pz, yaw, pitch, roll, spd_ms, gear_idx]
	var n: int = get_sample_count()
	if n <= 0 or out_pos_rot.size() < 8:
		return false
	if t <= samples[0]:
		_copy_sample(0, out_pos_rot)
		return true
	var last_i: int = n - 1
	var last_base: int = last_i * SAMPLE_STRIDE
	if t >= samples[last_base]:
		_copy_sample(last_i, out_pos_rot)
		return true

	# Binary search for bracketing segment
	var lo: int = 0
	var hi: int = last_i
	while lo + 1 < hi:
		var mid: int = (lo + hi) >> 1
		if samples[mid * SAMPLE_STRIDE] <= t:
			lo = mid
		else:
			hi = mid

	var b0: int = lo * SAMPLE_STRIDE
	var b1: int = hi * SAMPLE_STRIDE
	var t0: float = samples[b0]
	var t1: float = samples[b1]
	var alpha: float = clampf((t - t0) / maxf(t1 - t0, 0.0001), 0.0, 1.0)

	out_pos_rot[0] = lerpf(samples[b0 + 1], samples[b1 + 1], alpha)
	out_pos_rot[1] = lerpf(samples[b0 + 2], samples[b1 + 2], alpha)
	out_pos_rot[2] = lerpf(samples[b0 + 3], samples[b1 + 3], alpha)
	out_pos_rot[3] = lerp_angle(samples[b0 + 4], samples[b1 + 4], alpha)
	out_pos_rot[4] = lerp_angle(samples[b0 + 5], samples[b1 + 5], alpha)
	out_pos_rot[5] = lerp_angle(samples[b0 + 6], samples[b1 + 6], alpha)
	out_pos_rot[6] = lerpf(samples[b0 + 7], samples[b1 + 7], alpha)
	out_pos_rot[7] = samples[b0 + 8]
	return true

func _copy_sample(idx: int, out_pos_rot: PackedFloat32Array) -> void:
	var b: int = idx * SAMPLE_STRIDE
	out_pos_rot[0] = samples[b + 1]
	out_pos_rot[1] = samples[b + 2]
	out_pos_rot[2] = samples[b + 3]
	out_pos_rot[3] = samples[b + 4]
	out_pos_rot[4] = samples[b + 5]
	out_pos_rot[5] = samples[b + 6]
	out_pos_rot[6] = samples[b + 7]
	out_pos_rot[7] = samples[b + 8]

func validate() -> bool:
	if version != FORMAT_VERSION:
		return false
	if event_id.strip_edges().is_empty():
		return false
	if samples.size() < SAMPLE_STRIDE * 2:
		return false
	if (samples.size() % SAMPLE_STRIDE) != 0:
		return false
	var count: int = get_sample_count()
	if count > MAX_SAMPLES:
		return false
	var prev_t: float = -0.001
	for i in range(count):
		var b: int = i * SAMPLE_STRIDE
		var t: float = samples[b]
		if not is_finite(t) or t < prev_t or t > MAX_DURATION_SEC:
			return false
		prev_t = t
		for j in range(1, 8):
			if not is_finite(samples[b + j]):
				return false
	return true

static func sanitize_event_id(raw_id: String) -> String:
	var out: String = ""
	for i in range(raw_id.length()):
		var ch: String = raw_id[i]
		var code: int = ch.unicode_at(0)
		var ok: bool = (
			(code >= 48 and code <= 57) or
			(code >= 65 and code <= 90) or
			(code >= 97 and code <= 122) or
			code == 95 or code == 45
		)
		if ok:
			out += ch.to_lower()
	return out

static func get_ghost_path(ev_id: String) -> String:
	var safe: String = sanitize_event_id(ev_id)
	if safe.is_empty():
		return ""
	return "%s/%s.json" % [GHOST_DIR, safe]

func save_to_disk() -> bool:
	if not validate():
		return false
	var path: String = get_ghost_path(event_id)
	if path.is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(GHOST_DIR)

	var packed_arr: Array = []
	packed_arr.resize(samples.size())
	for i in range(samples.size()):
		# Round to 3 decimal places for compact JSON payload
		packed_arr[i] = snappedf(samples[i], 0.001)

	var payload: Dictionary = {
		"v": version,
		"event_id": event_id,
		"vehicle_id": vehicle_id,
		"best_time_sec": snappedf(best_time_sec, 0.001),
		"best_lap_sec": snappedf(best_lap_sec, 0.001),
		"samples": packed_arr
	}
	var json_str: String = JSON.stringify(payload)
	if json_str.length() > MAX_FILE_BYTES:
		return false

	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(json_str)
	f.close()
	return true

static func load_from_disk(ev_id: String) -> GhostData:
	var path: String = get_ghost_path(ev_id)
	if path.is_empty() or not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	if f.get_length() <= 0 or f.get_length() > MAX_FILE_BYTES:
		f.close()
		return null
	var txt: String = f.get_as_text()
	f.close()

	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return null
	var d: Dictionary = parsed as Dictionary
	if int(d.get("v", -1)) != FORMAT_VERSION:
		return null
	var raw_samples: Variant = d.get("samples", null)
	if not (raw_samples is Array):
		return null
	var arr: Array = raw_samples as Array
	if arr.size() < SAMPLE_STRIDE * 2 or arr.size() > MAX_SAMPLES * SAMPLE_STRIDE or (arr.size() % SAMPLE_STRIDE) != 0:
		return null

	var g := GhostData.new()
	g.version = FORMAT_VERSION
	g.event_id = str(d.get("event_id", ""))
	if sanitize_event_id(g.event_id) != sanitize_event_id(ev_id):
		return null
	g.vehicle_id = str(d.get("vehicle_id", ""))
	g.best_time_sec = float(d.get("best_time_sec", -1.0))
	g.best_lap_sec = float(d.get("best_lap_sec", -1.0))
	g.samples.resize(arr.size())
	for i in range(arr.size()):
		g.samples[i] = float(arr[i])
	if not g.validate():
		return null
	return g
