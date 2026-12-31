class_name DriftScoring
extends RefCounted

## AFTERLANE Phase 4 — Physics-Based Drift Scoring Engine
## Reads real DrivableCar velocity_xz, vehicle_yaw, elevation, and collision hits
## WITHOUT modifying DrivableCar physics.
## Includes strict anti-exploit guards:
##  - Minimum forward speed (>= 4.5 m/s ≈ 16.2 km/h)
##  - Reverse gear / backward motion ignored
##  - Minimum slip angle (>= 9.0° to initiate, >= 6.5° to sustain)
##  - Sustained initiation time (>= 0.25 s) defeats stationary/handbrake-tap exploits
##  - Airborne / crest-jump guard (car_y - ground_y <= 0.38 m)
##  - Delta clamping (<= 0.06 s) and hard-collision combo cancellation
##  - Zero per-frame heap allocations

signal drift_started(direction: String)
signal score_banked(points: int, multiplier: float, total_banked: int)
signal combo_lost(lost_points: int)

const MIN_FORWARD_SPEED_MS: float = 4.5       # ~16.2 km/h
const MIN_INIT_ANGLE_DEG: float = 9.0
const MIN_HOLD_ANGLE_DEG: float = 6.5
const MAX_SCORE_ANGLE_DEG: float = 72.0       # Caps extreme spinout angles
const MIN_INIT_HOLD_SEC: float = 0.25         # Prevents rapid handbrake tap exploits
const AIRBORNE_CLEARANCE_M: float = 0.38
const COMBO_LINK_DURATION_SEC: float = 2.2
const MAX_COMBO_MULTIPLIER: float = 5.0
const MIN_BANKABLE_POINTS: int = 15
const BASE_POINTS_PER_SEC: float = 95.0
const MAX_DT: float = 0.06

var is_drifting: bool = false
var is_combo_active: bool = false
var drift_angle_deg: float = 0.0
var drift_direction: String = "" # "LEFT", "RIGHT", or ""
var speed_bonus_mul: float = 1.0
var combo_multiplier: float = 1.0
var combo_timer: float = 0.0
var pending_score: float = 0.0
var banked_score: int = 0
var best_combo_multiplier: float = 1.0
var best_single_drift: int = 0

var last_feedback_text: String = ""
var feedback_timer: float = 0.0
var _init_hold_t: float = 0.0
var _drift_duration_t: float = 0.0
var _last_step_msec: int = -1

func reset() -> void:
	is_drifting = false
	is_combo_active = false
	drift_angle_deg = 0.0
	drift_direction = ""
	speed_bonus_mul = 1.0
	combo_multiplier = 1.0
	combo_timer = 0.0
	pending_score = 0.0
	banked_score = 0.0
	best_combo_multiplier = 1.0
	best_single_drift = 0.0
	last_feedback_text = ""
	feedback_timer = 0.0
	_init_hold_t = 0.0
	_drift_duration_t = 0.0
	_last_step_msec = -1

func step(
	delta: float,
	velocity_xz: Vector2,
	vehicle_yaw: float,
	car_y: float,
	ground_y: float,
	surface_type: String,
	collision_hit: bool,
	handbrake_active: bool,
	inside_scoring_zone: bool = true
) -> void:
	var dt: float = clampf(delta, 0.0, MAX_DT)
	if dt <= 0.0001:
		return

	# Prevent duplicate scoring if called twice in the exact same frame tick
	var now_msec: int = Time.get_ticks_msec()
	if _last_step_msec == now_msec and now_msec > 0:
		return
	_last_step_msec = now_msec

	if feedback_timer > 0.0:
		feedback_timer = maxf(0.0, feedback_timer - dt)
		if feedback_timer <= 0.0:
			last_feedback_text = ""

	# Hard wall collision cancels active unbanked drift combo immediately
	if collision_hit and (is_drifting or is_combo_active):
		cancel_combo("COMBO LOST")
		return

	# Match exact DrivableCar forward/right basis vectors (unmodified)
	var fwd := Vector2(-sin(vehicle_yaw), -cos(vehicle_yaw))
	var rgt := Vector2(cos(vehicle_yaw), -sin(vehicle_yaw))
	var fwd_v: float = velocity_xz.dot(fwd)
	var lat_v: float = velocity_xz.dot(rgt)
	var spd_ms: float = velocity_xz.length()

	var is_airborne: bool = (car_y - ground_y) > AIRBORNE_CLEARANCE_M
	var slip_deg: float = 0.0
	if fwd_v > 0.25:
		slip_deg = rad_to_deg(absf(atan2(lat_v, maxf(fwd_v, 0.001))))

	var min_ang: float = MIN_HOLD_ANGLE_DEG if is_drifting else MIN_INIT_ANGLE_DEG
	var valid_motion: bool = (
		inside_scoring_zone
		and not is_airborne
		and fwd_v >= MIN_FORWARD_SPEED_MS
		and spd_ms >= MIN_FORWARD_SPEED_MS
		and slip_deg >= min_ang
		and slip_deg <= MAX_SCORE_ANGLE_DEG
	)

	# Guard against brief handbrake-tap spikes at minimal angle on straight roads
	var hb_tap_guard: bool = handbrake_active and not is_drifting and slip_deg < (MIN_INIT_ANGLE_DEG + 2.0)

	if valid_motion and not hb_tap_guard:
		_init_hold_t += dt
		drift_angle_deg = slip_deg
		drift_direction = "LEFT" if lat_v > 0.0 else "RIGHT"

		if _init_hold_t >= MIN_INIT_HOLD_SEC:
			if not is_drifting:
				is_drifting = true
				is_combo_active = true
				_drift_duration_t = 0.0
				drift_started.emit(drift_direction)

			_drift_duration_t += dt
			combo_timer = COMBO_LINK_DURATION_SEC

			# Speed & surface scaling (rewards real momentum; grass/gravel slightly muted)
			speed_bonus_mul = clampf(0.65 + (spd_ms / 18.0) * 0.95, 0.65, 2.2)
			var surf_mul: float = 1.0
			if surface_type == "gravel":
				surf_mul = 0.78
			elif surface_type == "grass":
				surf_mul = 0.55

			var angle_factor: float = clampf((slip_deg - 5.0) / 30.0, 0.22, 1.85)
			pending_score += BASE_POINTS_PER_SEC * angle_factor * speed_bonus_mul * surf_mul * dt

			# Escalate multiplier smoothly with sustained drift duration and clean angle
			var mult_gain: float = (0.18 + angle_factor * 0.16) * dt
			combo_multiplier = clampf(combo_multiplier + mult_gain, 1.0, MAX_COMBO_MULTIPLIER)
			if combo_multiplier > best_combo_multiplier:
				best_combo_multiplier = combo_multiplier
	else:
		_init_hold_t = 0.0
		is_drifting = false
		drift_angle_deg = lerpf(drift_angle_deg, 0.0, minf(1.0, dt * 10.0))
		speed_bonus_mul = 1.0
		if is_combo_active:
			combo_timer -= dt
			if combo_timer <= 0.0:
				_bank_pending()

func bank_now() -> int:
	if is_combo_active or pending_score >= float(MIN_BANKABLE_POINTS):
		return _bank_pending()
	return 0

func cancel_combo(reason: String = "COMBO LOST") -> void:
	var lost: int = int(floor(pending_score * combo_multiplier))
	pending_score = 0.0
	combo_multiplier = 1.0
	combo_timer = 0.0
	is_drifting = false
	is_combo_active = false
	_init_hold_t = 0.0
	_drift_duration_t = 0.0
	drift_direction = ""
	if lost >= MIN_BANKABLE_POINTS:
		last_feedback_text = "%s (-%d)" % [reason, lost]
		feedback_timer = 1.6
		combo_lost.emit(lost)

func _bank_pending() -> int:
	var total: int = int(roundf(pending_score * combo_multiplier))
	var mult_used: float = combo_multiplier
	pending_score = 0.0
	combo_multiplier = 1.0
	combo_timer = 0.0
	is_drifting = false
	is_combo_active = false
	_drift_duration_t = 0.0
	drift_direction = ""
	if total >= MIN_BANKABLE_POINTS:
		banked_score += total
		if total > best_single_drift:
			best_single_drift = total
		last_feedback_text = "BANKED +%d" % total
		feedback_timer = 1.6
		score_banked.emit(total, mult_used, banked_score)
		return total
	return 0

func get_pending_score_int() -> int:
	return int(roundf(pending_score))

func get_projected_total_int() -> int:
	return int(roundf(pending_score * combo_multiplier))

func get_combo_time_ratio() -> float:
	if not is_combo_active:
		return 0.0
	return clampf(combo_timer / COMBO_LINK_DURATION_SEC, 0.0, 1.0)
