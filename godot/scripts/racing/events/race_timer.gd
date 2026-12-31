class_name RaceTimer
extends RefCounted

## AFTERLANE Phase 4 — Race Countdown, Elapsed & Lap Timer

var countdown_remaining: float = 0.0
var is_counting_down: bool = false
var is_running: bool = false
var elapsed_sec: float = 0.0
var current_lap_sec: float = 0.0
var best_lap_sec: float = -1.0
var lap_times: PackedFloat32Array = PackedFloat32Array()

func reset() -> void:
	countdown_remaining = 0.0
	is_counting_down = false
	is_running = false
	elapsed_sec = 0.0
	current_lap_sec = 0.0
	best_lap_sec = -1.0
	lap_times = PackedFloat32Array()

func start_countdown(duration_sec: float = 3.0) -> void:
	reset()
	countdown_remaining = maxf(0.0, duration_sec)
	is_counting_down = countdown_remaining > 0.0
	is_running = not is_counting_down

func step(delta: float) -> bool:
	## Returns true on the exact frame the countdown finishes ("GO!").
	var dt: float = clampf(delta, 0.0, 0.1)
	if is_counting_down:
		countdown_remaining -= dt
		if countdown_remaining <= 0.0:
			countdown_remaining = 0.0
			is_counting_down = false
			is_running = true
			return true
		return false
	if is_running:
		elapsed_sec += dt
		current_lap_sec += dt
	return false

func finish_lap() -> float:
	var lap_t: float = current_lap_sec
	lap_times.append(lap_t)
	if best_lap_sec < 0.0 or lap_t < best_lap_sec:
		best_lap_sec = lap_t
	current_lap_sec = 0.0
	return lap_t

func stop() -> void:
	is_counting_down = false
	is_running = false

func get_countdown_display() -> String:
	if not is_counting_down:
		return ""
	var n: int = int(ceil(countdown_remaining))
	return str(maxi(1, n))

static func format_time(sec: float) -> String:
	if sec < 0.0:
		return "--:--.---"
	var clamped: float = maxf(0.0, sec)
	var mins: int = int(floor(clamped / 60.0))
	var rem: float = clamped - float(mins * 60)
	var whole_s: int = int(floor(rem))
	var ms: int = int(roundf((rem - float(whole_s)) * 1000.0))
	if ms >= 1000:
		ms = 0
		whole_s += 1
	return "%02d:%02d.%03d" % [mins, whole_s, ms]
