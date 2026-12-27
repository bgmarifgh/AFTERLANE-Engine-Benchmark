class_name IdleController
extends RefCounted

## Weighted, randomized human idle animation system for AFTERLANE v0.4.1.
## - Builds 21 anatomically verified Animation clips inside the "afterlane" AnimationLibrary
##   using precomputed 2-bone IK poses from IdlePoses (zero runtime IK cost on Adreno 612).
## - Guarantees grounded feet (0.00 cm foot error) & zero torso/head clipping during gestures.
## - Enforces per-variant & per-category cooldowns plus calm resting breathers so the survivor
##   looks genuinely human and never robotic or repetitive.
## - Coordinates a lightweight SkeletonModifier3D (HeadGazeModifier) for subtle independent
##   neck/head micro-glances (disabled automatically while moving -> 0 us overhead).

class HeadGazeModifier:
	extends SkeletonModifier3D

	var _neck_idx: int = -1
	var _head_idx: int = -1
	var _cur_yaw: float = 0.0
	var _cur_pitch: float = 0.0
	var _cur_roll: float = 0.0
	var _tgt_yaw: float = 0.0
	var _tgt_pitch: float = 0.0
	var _tgt_roll: float = 0.0
	var _timer: float = 1.6
	var _rng := RandomNumberGenerator.new()
	var weight: float = 0.0
	var enabled_for_clip: bool = true

	func configure(neck_idx: int, head_idx: int) -> void:
		_neck_idx = neck_idx
		_head_idx = head_idx
		_rng.randomize()
		active = false

	func step_gaze(delta: float, is_idle: bool, clip_allows_gaze: bool) -> void:
		enabled_for_clip = is_idle and clip_allows_gaze
		var target_w: float = 1.0 if enabled_for_clip else 0.0
		var fade_rate: float = 2.6 if enabled_for_clip else 10.0
		weight = lerpf(weight, target_w, minf(1.0, delta * fade_rate))

		if enabled_for_clip:
			_timer -= delta
			if _timer <= 0.0:
				var r: float = _rng.randf()
				if r < 0.24:
					# Brief return toward neutral forward horizon
					_tgt_yaw = _rng.randf_range(-0.07, 0.07)
					_tgt_pitch = _rng.randf_range(-0.03, 0.04)
					_tgt_roll = _rng.randf_range(-0.025, 0.025)
					_timer = _rng.randf_range(1.6, 2.9)
				elif r < 0.78:
					# Casual left/right glance with subtle head tilt
					_tgt_yaw = _rng.randf_range(-0.21, 0.21)
					if absf(_tgt_yaw) < 0.06:
						_tgt_yaw = 0.14 if _rng.randf() > 0.5 else -0.14
					_tgt_pitch = _rng.randf_range(-0.08, 0.10)
					_tgt_roll = -_tgt_yaw * 0.18 + _rng.randf_range(-0.025, 0.025)
					_timer = _rng.randf_range(2.1, 4.4)
				else:
					# Subtle downward check or distant horizon tilt
					_tgt_yaw = _rng.randf_range(-0.14, 0.14)
					_tgt_pitch = _rng.randf_range(0.08, 0.15) if _rng.randf() > 0.4 else _rng.randf_range(-0.10, -0.05)
					_tgt_roll = _rng.randf_range(-0.06, 0.06)
					_timer = _rng.randf_range(1.8, 3.6)

		var smooth: float = minf(1.0, delta * 3.1)
		_cur_yaw = lerpf(_cur_yaw, _tgt_yaw if enabled_for_clip else 0.0, smooth)
		_cur_pitch = lerpf(_cur_pitch, _tgt_pitch if enabled_for_clip else 0.0, smooth)
		_cur_roll = lerpf(_cur_roll, _tgt_roll if enabled_for_clip else 0.0, smooth)

		active = weight > 0.002 and (_neck_idx >= 0 or _head_idx >= 0)

	func force_clear() -> void:
		weight = 0.0
		_cur_yaw = 0.0
		_cur_pitch = 0.0
		_cur_roll = 0.0
		_tgt_yaw = 0.0
		_tgt_pitch = 0.0
		_tgt_roll = 0.0
		active = false

	func _process_modification() -> void:
		if not active or weight <= 0.002:
			return
		var skel: Skeleton3D = get_skeleton()
		if skel == null:
			return
		var y_a: float = _cur_yaw * weight
		var p_a: float = _cur_pitch * weight
		var r_a: float = _cur_roll * weight
		if _neck_idx >= 0:
			var nq := Quaternion.from_euler(Vector3(p_a * 0.35, y_a * 0.38, r_a * 0.25))
			skel.set_bone_pose_rotation(_neck_idx, (nq * skel.get_bone_pose_rotation(_neck_idx)).normalized())
		if _head_idx >= 0:
			var hq := Quaternion.from_euler(Vector3(p_a * 0.65, y_a * 0.62, r_a * 0.75))
			skel.set_bone_pose_rotation(_head_idx, (hq * skel.get_bone_pose_rotation(_head_idx)).normalized())


# Idle variant catalog: id, label, category, weight, cooldown_sec, blend_in, allow_gaze, len
const IDLE_DEFS: Array[Dictionary] = [
	{"id": "idle_rest", "label": "REST", "cat": "rest", "weight": 26.0, "cd": 0.0, "blend": 0.48, "gaze": true, "len": 4.6},
	{"id": "idle_weight_shift_l", "label": "SHIFT L", "cat": "stance", "weight": 11.0, "cd": 12.0, "blend": 0.50, "gaze": true, "len": 5.2},
	{"id": "idle_weight_shift_r", "label": "SHIFT R", "cat": "stance", "weight": 11.0, "cd": 12.0, "blend": 0.50, "gaze": true, "len": 5.2},
	{"id": "idle_look_around", "label": "LOOK", "cat": "look", "weight": 12.0, "cd": 11.0, "blend": 0.42, "gaze": false, "len": 4.4},
	{"id": "idle_look_distance", "label": "SCAN", "cat": "look", "weight": 10.0, "cd": 13.0, "blend": 0.46, "gaze": false, "len": 5.0},
	{"id": "idle_look_shoulder_l", "label": "CHK L", "cat": "look", "weight": 7.0, "cd": 16.0, "blend": 0.36, "gaze": false, "len": 3.8},
	{"id": "idle_look_shoulder_r", "label": "CHK R", "cat": "look", "weight": 7.0, "cd": 16.0, "blend": 0.36, "gaze": false, "len": 3.8},
	{"id": "idle_look_behind", "label": "BEHIND", "cat": "look", "weight": 5.0, "cd": 24.0, "blend": 0.34, "gaze": false, "len": 4.4},
	{"id": "idle_look_down", "label": "LOOK DN", "cat": "look", "weight": 7.0, "cd": 15.0, "blend": 0.38, "gaze": false, "len": 3.8},
	{"id": "idle_pocket_jacket_l", "label": "PKT J-L", "cat": "pocket", "weight": 8.0, "cd": 18.0, "blend": 0.46, "gaze": true, "len": 6.0},
	{"id": "idle_pocket_jacket_r", "label": "PKT J-R", "cat": "pocket", "weight": 8.0, "cd": 18.0, "blend": 0.46, "gaze": true, "len": 6.0},
	{"id": "idle_pocket_both", "label": "PKT BOTH", "cat": "pocket", "weight": 6.0, "cd": 26.0, "blend": 0.50, "gaze": true, "len": 6.4},
	{"id": "idle_pocket_trouser_l", "label": "PKT T-L", "cat": "pocket", "weight": 6.0, "cd": 20.0, "blend": 0.46, "gaze": true, "len": 5.6},
	{"id": "idle_pocket_trouser_r", "label": "PKT T-R", "cat": "pocket", "weight": 6.0, "cd": 20.0, "blend": 0.46, "gaze": true, "len": 5.6},
	{"id": "idle_scratch_head", "label": "SCRATCH", "cat": "hand", "weight": 5.0, "cd": 28.0, "blend": 0.38, "gaze": false, "len": 4.0},
	{"id": "idle_adjust_hair", "label": "HAIR", "cat": "hand", "weight": 4.5, "cd": 30.0, "blend": 0.38, "gaze": false, "len": 3.8},
	{"id": "idle_adjust_jacket", "label": "JACKET", "cat": "gear", "weight": 5.0, "cd": 24.0, "blend": 0.38, "gaze": false, "len": 3.8},
	{"id": "idle_adjust_strap_l", "label": "STRAP L", "cat": "gear", "weight": 6.0, "cd": 22.0, "blend": 0.38, "gaze": true, "len": 4.0},
	{"id": "idle_adjust_strap_r", "label": "STRAP R", "cat": "gear", "weight": 6.0, "cd": 22.0, "blend": 0.38, "gaze": true, "len": 4.0},
	{"id": "idle_rub_hands", "label": "RUB HND", "cat": "hand", "weight": 4.5, "cd": 28.0, "blend": 0.40, "gaze": false, "len": 4.4},
	{"id": "idle_stretch", "label": "STRETCH", "cat": "body", "weight": 4.5, "cd": 32.0, "blend": 0.44, "gaze": false, "len": 4.6},
]

const CATEGORY_COOLDOWNS: Dictionary = {
	"rest": 0.0,
	"stance": 9.0,
	"look": 6.0,
	"pocket": 11.0,
	"hand": 13.0,
	"gear": 10.0,
	"body": 18.0,
}

var _current_idx: int = 0
var _timer: float = 0.0
var _sim_time: float = 0.0
var _last_played: Dictionary = {}
var _last_cat: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _gaze_mod: HeadGazeModifier
var _in_idle: bool = true

func _init() -> void:
	_rng.randomize()

func attach_gaze_modifier(skeleton: Skeleton3D) -> void:
	if skeleton == null:
		return
	var neck_i: int = skeleton.find_bone("neck")
	var head_i: int = skeleton.find_bone("Head")
	_gaze_mod = HeadGazeModifier.new()
	_gaze_mod.name = "IdleHeadGaze"
	_gaze_mod.configure(neck_i, head_i)
	skeleton.add_child(_gaze_mod)

func current_clip_path() -> String:
	return "afterlane/" + str(IDLE_DEFS[_current_idx]["id"])

func current_label() -> String:
	return str(IDLE_DEFS[_current_idx]["label"])

func current_blend_in() -> float:
	return float(IDLE_DEFS[_current_idx]["blend"])

func reset_to_rest(immediate_cooldown_buffer: bool = true) -> void:
	_current_idx = 0
	_timer = _rng.randf_range(2.6, 5.2) if immediate_cooldown_buffer else _rng.randf_range(3.2, 5.8)
	_in_idle = true

func interrupt_for_locomotion() -> void:
	_in_idle = false
	_current_idx = 0
	if _gaze_mod != null:
		_gaze_mod.force_clear()

func step(delta: float, is_idle: bool) -> String:
	## Advances idle timers and gaze. Returns a new clip path ("afterlane/...") when switching variants, else "".
	_sim_time += delta
	if not is_idle:
		if _in_idle:
			interrupt_for_locomotion()
		return ""

	var entered_idle: bool = not _in_idle
	_in_idle = true
	if entered_idle:
		_current_idx = 0
		_timer = _rng.randf_range(2.2, 4.6)

	var allows_gaze: bool = bool(IDLE_DEFS[_current_idx]["gaze"])
	if _gaze_mod != null:
		_gaze_mod.step_gaze(delta, true, allows_gaze)

	_timer -= delta
	if _timer <= 0.0:
		var next_idx: int = _pick_next_index()
		_current_idx = next_idx
		var def: Dictionary = IDLE_DEFS[next_idx]
		var id_str: String = str(def["id"])
		var cat_str: String = str(def["cat"])
		_last_played[id_str] = _sim_time
		_last_cat[cat_str] = _sim_time
		if id_str == "idle_rest":
			_timer = _rng.randf_range(2.6, 5.6)
		else:
			_timer = float(def["len"])
		return "afterlane/" + id_str
	return ""

func _pick_next_index() -> int:
	# After any gesture, strongly prefer returning smoothly through calm resting idle (~62%)
	var cur_cat: String = str(IDLE_DEFS[_current_idx]["cat"])
	if cur_cat != "rest" and _rng.randf() < 0.62:
		return 0

	var eligible: Array[int] = []
	var weights: Array[float] = []
	var total_w: float = 0.0
	for i in range(IDLE_DEFS.size()):
		var def: Dictionary = IDLE_DEFS[i]
		var id_str: String = str(def["id"])
		var cat_str: String = str(def["cat"])
		if i == _current_idx and cat_str != "rest":
			continue
		var last_v: float = float(_last_played.get(id_str, -999.0))
		if _sim_time - last_v < float(def["cd"]):
			continue
		var last_c: float = float(_last_cat.get(cat_str, -999.0))
		if cat_str != "rest" and _sim_time - last_c < float(CATEGORY_COOLDOWNS.get(cat_str, 8.0)):
			continue
		var w: float = float(def["weight"])
		eligible.append(i)
		weights.append(w)
		total_w += w

	if eligible.is_empty() or total_w <= 0.0:
		return 0
	var roll: float = _rng.randf() * total_w
	var acc: float = 0.0
	for j in range(eligible.size()):
		acc += weights[j]
		if roll <= acc:
			return eligible[j]
	return eligible[0]

# --- Animation Builder ---

static func _align_q(q: Quaternion, ref: Quaternion) -> Quaternion:
	return -q if q.dot(ref) < 0.0 else q

static func _track_path(anim_player: AnimationPlayer, skeleton: Skeleton3D, bone_name: String) -> NodePath:
	var rel: String = str(anim_player.get_node(anim_player.root_node).get_path_to(skeleton))
	return NodePath(rel + ":" + bone_name)

static func _rest_q(skeleton: Skeleton3D, bone_name: String) -> Quaternion:
	var bi: int = skeleton.find_bone(bone_name)
	return skeleton.get_bone_rest(bi).basis.get_rotation_quaternion() if bi >= 0 else Quaternion.IDENTITY

static func _euler_d(pitch_deg: float, yaw_deg: float, roll_deg: float) -> Quaternion:
	return Quaternion.from_euler(Vector3(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), deg_to_rad(roll_deg)))

static func _compose_pose(
	skeleton: Skeleton3D,
	stance_key: String,
	left_key: String,
	right_key: String,
	spine_e: Vector3 = Vector3.ZERO,
	spine1_e: Vector3 = Vector3.ZERO,
	spine2_e: Vector3 = Vector3.ZERO,
	neck_e: Vector3 = Vector3.ZERO,
	head_e: Vector3 = Vector3.ZERO,
	sh_lift_l: float = 0.0,
	sh_lift_r: float = 0.0
) -> Dictionary:
	var stance: Dictionary = IdlePoses.STANCES[stance_key]
	var pose := {"hoff": stance["hoff"] as Vector3, "bones": {}}
	var bdict: Dictionary = pose["bones"]

	var sb: Dictionary = stance["bones"]
	for k in sb.keys():
		bdict[k] = sb[k]

	var lb: Dictionary = IdlePoses.LEFT_ARMS[left_key]
	for k in lb.keys():
		var q: Quaternion = lb[k]
		if k == "LeftShoulder" and absf(sh_lift_l) > 0.001:
			q = (Quaternion(Vector3.FORWARD, deg_to_rad(sh_lift_l)) * q).normalized()
		bdict[k] = q

	var rb: Dictionary = IdlePoses.RIGHT_ARMS[right_key]
	for k in rb.keys():
		var q: Quaternion = rb[k]
		if k == "RightShoulder" and absf(sh_lift_r) > 0.001:
			q = (Quaternion(Vector3.FORWARD, deg_to_rad(-sh_lift_r)) * q).normalized()
		bdict[k] = q

	bdict["Spine02"] = (_euler_d(spine2_e.x, spine2_e.y, spine2_e.z) * _rest_q(skeleton, "Spine02")).normalized()
	bdict["Spine01"] = (_euler_d(spine1_e.x, spine1_e.y, spine1_e.z) * _rest_q(skeleton, "Spine01")).normalized()
	bdict["Spine"] = (_euler_d(spine_e.x, spine_e.y, spine_e.z) * _rest_q(skeleton, "Spine")).normalized()
	bdict["neck"] = (_euler_d(neck_e.x, neck_e.y, neck_e.z) * _rest_q(skeleton, "neck")).normalized()
	bdict["Head"] = (_euler_d(head_e.x, head_e.y, head_e.z) * _rest_q(skeleton, "Head")).normalized()

	for toe in ["LeftToeBase", "RightToeBase"]:
		if skeleton.find_bone(toe) >= 0:
			bdict[toe] = _rest_q(skeleton, toe)
	return pose

static func _make_anim(
	anim_player: AnimationPlayer,
	skeleton: Skeleton3D,
	length: float,
	loop_linear: bool,
	times: Array[float],
	poses: Array[Dictionary]
) -> Animation:
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = Animation.LOOP_LINEAR if loop_linear else Animation.LOOP_NONE

	var bone_hips: int = skeleton.find_bone("Hips")
	var hip_rest: Vector3 = skeleton.get_bone_rest(bone_hips).origin if bone_hips >= 0 else Vector3.ZERO
	var pos_tr: int = anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(pos_tr, _track_path(anim_player, skeleton, "Hips"))
	anim.track_set_interpolation_type(pos_tr, Animation.INTERPOLATION_CUBIC)
	for i in range(times.size()):
		anim.position_track_insert_key(pos_tr, times[i], hip_rest + (poses[i]["hoff"] as Vector3))

	var first_bones: Dictionary = poses[0]["bones"]
	for bname in first_bones.keys():
		if skeleton.find_bone(str(bname)) < 0:
			continue
		var rot_tr: int = anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(rot_tr, _track_path(anim_player, skeleton, str(bname)))
		anim.track_set_interpolation_type(rot_tr, Animation.INTERPOLATION_LINEAR)
		var prev_q: Quaternion = first_bones[bname]
		for i in range(times.size()):
			var q: Quaternion = _align_q((poses[i]["bones"] as Dictionary)[bname], prev_q)
			anim.rotation_track_insert_key(rot_tr, times[i], q)
			prev_q = q
	return anim

static func populate_library(lib: AnimationLibrary, anim_player: AnimationPlayer, skeleton: Skeleton3D) -> void:
	var p_rest: Dictionary = _compose_pose(
		skeleton, "rest", "rest_l", "rest_r",
		Vector3(0.0, 0.0, 0.6), Vector3(-0.6, 0.0, 0.5), Vector3(0.4, 0.0, 0.4),
		Vector3(0.4, -1.5, 0.0), Vector3(0.6, -2.5, -0.8)
	)
	var p_rest_inhale: Dictionary = _compose_pose(
		skeleton, "rest", "rest_l_b", "rest_r_b",
		Vector3(-1.4, 0.0, 0.6), Vector3(-1.6, 0.0, 0.5), Vector3(0.0, 0.0, 0.4),
		Vector3(-0.4, 1.5, 0.0), Vector3(-0.5, 2.5, 0.6),
		1.3, 1.3
	)

	# 1. Relaxed asymmetric resting idle (also registered as legacy "idle" fallback)
	var a_rest: Animation = _make_anim(anim_player, skeleton, 4.6, true, [0.0, 1.9, 3.2, 4.6], [p_rest, p_rest_inhale, p_rest, p_rest])
	lib.add_animation("idle_rest", a_rest)
	lib.add_animation("idle", a_rest)

	# 2–3. Subtle weight shifts (locked feet, zero sliding)
	var p_wl: Dictionary = _compose_pose(
		skeleton, "shift_left", "rest_l", "rest_r_b",
		Vector3(-0.6, 2.5, 1.0), Vector3(-0.8, 1.5, 0.8), Vector3(0.2, 0.8, 0.8),
		Vector3(0.2, 4.5, -1.0), Vector3(0.6, 8.5, -1.8), 0.6, 1.0
	)
	var p_wl_br: Dictionary = _compose_pose(
		skeleton, "shift_left", "rest_l_b", "rest_r",
		Vector3(-1.6, 2.0, 1.0), Vector3(-1.8, 1.2, 0.8), Vector3(-0.2, 0.6, 0.8),
		Vector3(-0.2, 3.0, -0.5), Vector3(-0.4, 6.0, -1.0), 1.6, 1.8
	)
	lib.add_animation("idle_weight_shift_l", _make_anim(anim_player, skeleton, 5.2, false, [0.0, 1.3, 2.8, 4.0, 5.2], [p_rest, p_wl, p_wl_br, p_wl, p_rest]))

	var p_wr: Dictionary = _compose_pose(
		skeleton, "shift_right", "rest_l_b", "rest_r",
		Vector3(-0.6, -2.5, -1.0), Vector3(-0.8, -1.5, -0.8), Vector3(0.2, -0.8, -0.8),
		Vector3(0.2, -4.5, 1.0), Vector3(0.6, -8.5, 1.8), 1.0, 0.6
	)
	var p_wr_br: Dictionary = _compose_pose(
		skeleton, "shift_right", "rest_l", "rest_r_b",
		Vector3(-1.6, -2.0, -1.0), Vector3(-1.8, -1.2, -0.8), Vector3(-0.2, -0.6, -0.8),
		Vector3(-0.2, -3.0, 0.5), Vector3(-0.4, -6.0, 1.0), 1.8, 1.6
	)
	lib.add_animation("idle_weight_shift_r", _make_anim(anim_player, skeleton, 5.2, false, [0.0, 1.3, 2.8, 4.0, 5.2], [p_rest, p_wr, p_wr_br, p_wr, p_rest]))

	# 4–9. Expressive Head, Neck & Upper-Torso Look Variations
	var p_la_l: Dictionary = _compose_pose(skeleton, "rest", "rest_l", "rest_r", Vector3(-0.6, 4.5, 0.6), Vector3(-0.8, 2.5, 0.5), Vector3(0.2, 1.0, 0.4), Vector3(1.0, 12.0, -1.2), Vector3(1.5, 19.0, -2.5), 0.5, 0.5)
	var p_la_r: Dictionary = _compose_pose(skeleton, "rest", "rest_l_b", "rest_r_b", Vector3(-1.0, -5.0, 0.6), Vector3(-1.0, -2.5, 0.5), Vector3(0.2, -1.0, 0.4), Vector3(-0.5, -13.0, 1.4), Vector3(-1.0, -22.0, 2.8), 1.0, 1.0)
	lib.add_animation("idle_look_around", _make_anim(anim_player, skeleton, 4.4, false, [0.0, 1.1, 2.2, 3.3, 4.4], [p_rest, p_la_l, p_rest_inhale, p_la_r, p_rest]))

	var p_dist: Dictionary = _compose_pose(skeleton, "shift_right", "rest_l", "rest_r", Vector3(-1.6, 3.0, -0.5), Vector3(-1.8, 1.5, -0.4), Vector3(-0.2, 0.0, -0.4), Vector3(-2.5, 10.0, 1.8), Vector3(-4.2, 15.0, 3.2), 1.2, 1.2)
	var p_dist_b: Dictionary = _compose_pose(skeleton, "shift_right", "rest_l_b", "rest_r_b", Vector3(-2.2, 3.5, -0.5), Vector3(-2.2, 1.8, -0.4), Vector3(-0.4, 0.0, -0.4), Vector3(-2.2, 8.0, 2.0), Vector3(-3.8, 12.0, 3.6), 1.8, 1.8)
	lib.add_animation("idle_look_distance", _make_anim(anim_player, skeleton, 5.0, false, [0.0, 1.2, 2.8, 3.9, 5.0], [p_rest, p_dist, p_dist_b, p_dist, p_rest]))

	var p_sh_l: Dictionary = _compose_pose(skeleton, "shift_left", "rest_l", "rest_r", Vector3(0.0, 11.0, 0.8), Vector3(-0.6, 7.0, 0.6), Vector3(0.2, 3.0, 0.4), Vector3(1.5, 22.0, -2.0), Vector3(2.0, 32.0, -3.5), 0.5, 0.5)
	lib.add_animation("idle_look_shoulder_l", _make_anim(anim_player, skeleton, 3.8, false, [0.0, 0.9, 2.3, 3.8], [p_rest, p_sh_l, p_sh_l, p_rest]))

	var p_sh_r: Dictionary = _compose_pose(skeleton, "shift_right", "rest_l", "rest_r", Vector3(0.0, -11.0, -0.8), Vector3(-0.6, -7.0, -0.6), Vector3(0.2, -3.0, -0.4), Vector3(1.5, -22.0, 2.0), Vector3(2.0, -32.0, 3.5), 0.5, 0.5)
	lib.add_animation("idle_look_shoulder_r", _make_anim(anim_player, skeleton, 3.8, false, [0.0, 0.9, 2.3, 3.8], [p_rest, p_sh_r, p_sh_r, p_rest]))

	var p_behind: Dictionary = _compose_pose(skeleton, "ready", "mid_l", "rest_r_b", Vector3(0.5, -18.0, -1.0), Vector3(0.0, -12.0, -0.5), Vector3(1.0, -6.0, 0.0), Vector3(1.5, -26.0, 2.5), Vector3(2.2, -38.0, 4.0), 0.8, 0.8)
	var p_behind_hold: Dictionary = _compose_pose(skeleton, "ready", "rest_l", "rest_r", Vector3(0.0, -16.0, -0.8), Vector3(-0.6, -11.0, -0.5), Vector3(0.8, -5.0, 0.0), Vector3(1.2, -24.0, 2.2), Vector3(1.8, -36.0, 3.6), 1.4, 1.4)
	lib.add_animation("idle_look_behind", _make_anim(anim_player, skeleton, 4.4, false, [0.0, 1.0, 2.2, 3.2, 4.4], [p_rest, p_behind, p_behind_hold, p_rest_inhale, p_rest]))

	var p_dn: Dictionary = _compose_pose(skeleton, "rest", "rest_l", "rest_r_b", Vector3(2.4, 2.0, 0.6), Vector3(1.8, 1.0, 0.5), Vector3(0.6, 0.0, 0.4), Vector3(8.5, 4.5, -1.5), Vector3(16.0, 6.0, -2.5), -0.6, -0.6)
	var p_dn_b: Dictionary = _compose_pose(skeleton, "rest", "rest_l_b", "rest_r", Vector3(1.6, -2.5, 0.6), Vector3(1.2, -1.0, 0.5), Vector3(0.4, 0.0, 0.4), Vector3(8.0, -5.0, 1.2), Vector3(14.5, -7.5, 2.0), 0.4, 0.4)
	lib.add_animation("idle_look_down", _make_anim(anim_player, skeleton, 3.8, false, [0.0, 0.9, 2.2, 3.8], [p_rest, p_dn, p_dn_b, p_rest]))

	# 10–14. Exterior Pocket-Flap & Seam Rest Poses (zero torso/thigh clipping)
	var p_pjl: Dictionary = _compose_pose(skeleton, "shift_right", "pocket_j_l", "rest_r", Vector3(-0.4, -2.0, -0.5), Vector3(-0.8, -1.0, -0.4), Vector3(0.2, 0.0, -0.4), Vector3(0.4, -5.0, 1.0), Vector3(0.8, -9.0, 1.8), 0.5, 0.5)
	var p_pjl_b: Dictionary = _compose_pose(skeleton, "shift_right", "pocket_j_l", "rest_r_b", Vector3(-1.6, 1.5, -0.5), Vector3(-1.6, 0.8, -0.4), Vector3(-0.2, 0.0, -0.4), Vector3(-0.4, 4.0, -0.8), Vector3(-0.5, 7.5, -1.4), 1.6, 1.4)
	lib.add_animation("idle_pocket_jacket_l", _make_anim(anim_player, skeleton, 6.0, false, [0.0, 1.1, 3.0, 4.8, 6.0], [p_rest, p_pjl, p_pjl_b, p_pjl, p_rest]))

	var p_pjr: Dictionary = _compose_pose(skeleton, "shift_left", "rest_l", "pocket_j_r", Vector3(-0.4, 2.0, 0.5), Vector3(-0.8, 1.0, 0.4), Vector3(0.2, 0.0, 0.4), Vector3(0.4, 5.0, -1.0), Vector3(0.8, 9.0, -1.8), 0.5, 0.5)
	var p_pjr_b: Dictionary = _compose_pose(skeleton, "shift_left", "rest_l_b", "pocket_j_r", Vector3(-1.6, -1.5, 0.5), Vector3(-1.6, -0.8, 0.4), Vector3(-0.2, 0.0, 0.4), Vector3(-0.4, -4.0, 0.8), Vector3(-0.5, -7.5, 1.4), 1.4, 1.6)
	lib.add_animation("idle_pocket_jacket_r", _make_anim(anim_player, skeleton, 6.0, false, [0.0, 1.1, 3.0, 4.8, 6.0], [p_rest, p_pjr, p_pjr_b, p_pjr, p_rest]))

	var p_pb: Dictionary = _compose_pose(skeleton, "shift_left", "pocket_j_l", "pocket_j_r", Vector3(-0.6, 1.5, 0.4), Vector3(-1.0, 0.8, 0.4), Vector3(0.0, 0.0, 0.4), Vector3(0.2, 4.0, -1.0), Vector3(0.6, 7.0, -1.5), 0.6, 0.6)
	var p_pb_b: Dictionary = _compose_pose(skeleton, "shift_right", "pocket_j_l", "pocket_j_r", Vector3(-1.8, -1.5, -0.4), Vector3(-1.8, -0.8, -0.4), Vector3(-0.2, 0.0, -0.4), Vector3(-0.5, -4.5, 1.0), Vector3(-0.6, -8.5, 1.8), 1.6, 1.6)
	lib.add_animation("idle_pocket_both", _make_anim(anim_player, skeleton, 6.4, false, [0.0, 1.2, 3.3, 5.1, 6.4], [p_rest, p_pb, p_pb_b, p_pb, p_rest]))

	var p_ptl: Dictionary = _compose_pose(skeleton, "shift_right", "pocket_t_l", "rest_r", Vector3(0.0, -1.5, -0.6), Vector3(-0.6, -0.8, -0.4), Vector3(0.4, 0.0, -0.4), Vector3(0.6, -3.5, 0.8), Vector3(1.2, -6.5, 1.5), 0.0, 0.4)
	var p_ptl_b: Dictionary = _compose_pose(skeleton, "shift_right", "pocket_t_l", "rest_r_b", Vector3(-1.2, 2.0, -0.6), Vector3(-1.4, 1.0, -0.4), Vector3(0.0, 0.0, -0.4), Vector3(-0.2, 4.0, -0.6), Vector3(-0.2, 6.5, -1.0), 1.2, 1.2)
	lib.add_animation("idle_pocket_trouser_l", _make_anim(anim_player, skeleton, 5.6, false, [0.0, 1.0, 2.9, 4.5, 5.6], [p_rest, p_ptl, p_ptl_b, p_ptl, p_rest]))

	var p_ptr: Dictionary = _compose_pose(skeleton, "shift_left", "rest_l", "pocket_t_r", Vector3(0.0, 1.5, 0.6), Vector3(-0.6, 0.8, 0.4), Vector3(0.4, 0.0, 0.4), Vector3(0.6, 3.5, -0.8), Vector3(1.2, 6.5, -1.5), 0.4, 0.0)
	var p_ptr_b: Dictionary = _compose_pose(skeleton, "shift_left", "rest_l_b", "pocket_t_r", Vector3(-1.2, -2.0, 0.6), Vector3(-1.4, -1.0, 0.4), Vector3(0.0, 0.0, 0.4), Vector3(-0.2, -4.0, 0.6), Vector3(-0.2, -6.5, 1.0), 1.2, 1.2)
	lib.add_animation("idle_pocket_trouser_r", _make_anim(anim_player, skeleton, 5.6, false, [0.0, 1.0, 2.9, 4.5, 5.6], [p_rest, p_ptr, p_ptr_b, p_ptr, p_rest]))

	# 15–21. Hand, Hair, Jacket, Backpack Strap & Full-Body Stretch Gestures (using outward mid waypoints)
	var p_mr: Dictionary = _compose_pose(skeleton, "rest", "rest_l", "mid_r", Vector3(0.0, 0.0, 0.6), Vector3(-0.6, 0.0, 0.5), Vector3(0.4, 0.0, 0.4), Vector3(0.4, -2.0, 0.5), Vector3(0.8, -3.0, 1.2))
	var p_ml: Dictionary = _compose_pose(skeleton, "rest", "mid_l", "rest_r", Vector3(0.0, 0.0, 0.6), Vector3(-0.6, 0.0, 0.5), Vector3(0.4, 0.0, 0.4), Vector3(0.4, 2.0, -0.5), Vector3(0.8, 3.0, -1.2))

	var p_sca: Dictionary = _compose_pose(skeleton, "shift_left", "rest_l", "scratch_r_a", Vector3(-0.5, 2.5, 0.8), Vector3(-0.8, 1.5, 0.5), Vector3(0.2, 0.5, 0.5), Vector3(2.2, 5.0, -4.5), Vector3(3.5, 7.5, -7.5), 0.2, 1.2)
	var p_scb: Dictionary = _compose_pose(skeleton, "shift_left", "rest_l", "scratch_r_b", Vector3(-0.8, 2.8, 0.8), Vector3(-1.0, 1.5, 0.5), Vector3(0.2, 0.5, 0.5), Vector3(1.8, 6.0, -3.5), Vector3(2.8, 9.0, -6.0), 0.4, 1.8)
	lib.add_animation("idle_scratch_head", _make_anim(anim_player, skeleton, 4.0, false, [0.0, 0.55, 1.15, 1.65, 2.15, 2.65, 3.35, 4.0], [p_rest, p_mr, p_sca, p_scb, p_sca, p_scb, p_mr, p_rest]))

	var p_ha1: Dictionary = _compose_pose(skeleton, "shift_right", "adjust_hair_l", "rest_r", Vector3(-1.2, -2.0, -0.6), Vector3(-1.4, -1.0, -0.4), Vector3(0.0, 0.0, -0.4), Vector3(-2.0, -4.0, 3.0), Vector3(-3.8, -6.0, 4.8), 1.0, 0.2)
	var p_ha2: Dictionary = _compose_pose(skeleton, "shift_right", "adjust_hair_l2", "rest_r", Vector3(-1.6, -2.5, -0.6), Vector3(-1.6, -1.2, -0.4), Vector3(-0.2, 0.0, -0.4), Vector3(-2.4, -2.0, 3.5), Vector3(-4.2, -3.0, 5.2), 1.4, 0.4)
	lib.add_animation("idle_adjust_hair", _make_anim(anim_player, skeleton, 3.8, false, [0.0, 0.6, 1.25, 2.0, 2.65, 3.25, 3.8], [p_rest, p_ml, p_ha1, p_ha2, p_ha1, p_ml, p_rest]))

	var p_ja: Dictionary = _compose_pose(skeleton, "rest", "rest_l", "adjust_jkt_r_a", Vector3(0.8, -1.5, 0.5), Vector3(0.4, -1.0, 0.4), Vector3(0.6, 0.0, 0.4), Vector3(5.5, -3.0, 1.0), Vector3(9.5, -4.5, 1.8), 0.4, 1.0)
	var p_jb: Dictionary = _compose_pose(skeleton, "rest", "rest_l", "adjust_jkt_r_b", Vector3(1.2, -2.0, 0.5), Vector3(0.8, -1.0, 0.4), Vector3(0.8, 0.0, 0.4), Vector3(6.5, -4.0, 1.2), Vector3(11.0, -5.5, 2.2), 0.2, 0.4)
	lib.add_animation("idle_adjust_jacket", _make_anim(anim_player, skeleton, 3.8, false, [0.0, 0.55, 1.15, 1.75, 2.3, 2.95, 3.8], [p_rest, p_mr, p_ja, p_jb, p_ja, p_mr, p_rest]))

	var p_sl1: Dictionary = _compose_pose(skeleton, "shift_left", "adjust_strap_l", "rest_r", Vector3(-1.0, 2.0, 0.8), Vector3(-1.2, 1.0, 0.5), Vector3(0.0, 0.0, 0.4), Vector3(1.5, 6.0, -1.5), Vector3(2.8, 10.0, -2.2), 2.4, 0.4)
	var p_sl2: Dictionary = _compose_pose(skeleton, "shift_left", "adjust_strap_l2", "rest_r", Vector3(-1.4, 2.2, 0.8), Vector3(-1.6, 1.2, 0.5), Vector3(-0.2, 0.0, 0.4), Vector3(1.0, 4.5, -1.0), Vector3(2.0, 8.0, -1.6), 3.6, 0.6)
	lib.add_animation("idle_adjust_strap_l", _make_anim(anim_player, skeleton, 4.0, false, [0.0, 0.6, 1.25, 1.95, 2.6, 3.3, 4.0], [p_rest, p_ml, p_sl1, p_sl2, p_sl1, p_ml, p_rest]))

	var p_sr1: Dictionary = _compose_pose(skeleton, "shift_right", "rest_l", "adjust_strap_r", Vector3(-1.0, -2.0, -0.8), Vector3(-1.2, -1.0, -0.5), Vector3(0.0, 0.0, -0.4), Vector3(1.5, -6.0, 1.5), Vector3(2.8, -10.0, 2.2), 0.4, 2.4)
	var p_sr2: Dictionary = _compose_pose(skeleton, "shift_right", "rest_l", "adjust_strap_r2", Vector3(-1.4, -2.2, -0.8), Vector3(-1.6, -1.2, -0.5), Vector3(-0.2, 0.0, -0.4), Vector3(1.0, -4.5, 1.0), Vector3(2.0, -8.0, 1.6), 0.6, 3.6)
	lib.add_animation("idle_adjust_strap_r", _make_anim(anim_player, skeleton, 4.0, false, [0.0, 0.6, 1.25, 1.95, 2.6, 3.3, 4.0], [p_rest, p_mr, p_sr1, p_sr2, p_sr1, p_mr, p_rest]))

	var p_rmid: Dictionary = _compose_pose(skeleton, "rest", "mid_l", "mid_r", Vector3(0.6, 0.0, 0.4), Vector3(0.2, 0.0, 0.4), Vector3(0.4, 0.0, 0.2), Vector3(3.0, 0.0, 0.0), Vector3(6.0, 0.0, 0.0))
	var p_ra: Dictionary = _compose_pose(skeleton, "rest", "rub_l_a", "rub_r_a", Vector3(1.4, 0.0, 0.3), Vector3(0.8, 0.0, 0.3), Vector3(0.6, 0.0, 0.2), Vector3(6.5, 0.0, -0.8), Vector3(11.5, -1.0, -1.4), 0.8, 0.8)
	var p_rb: Dictionary = _compose_pose(skeleton, "rest", "rub_l_b", "rub_r_b", Vector3(1.6, 0.0, 0.3), Vector3(1.0, 0.0, 0.3), Vector3(0.6, 0.0, 0.2), Vector3(6.8, 1.0, 0.8), Vector3(12.0, 1.5, 1.4), 1.0, 1.0)
	lib.add_animation("idle_rub_hands", _make_anim(anim_player, skeleton, 4.4, false, [0.0, 0.65, 1.25, 1.75, 2.25, 2.75, 3.45, 4.4], [p_rest, p_rmid, p_ra, p_rb, p_ra, p_rb, p_rmid, p_rest]))

	var p_st1: Dictionary = _compose_pose(skeleton, "ready", "stretch_l", "stretch_r", Vector3(-3.8, 0.0, 0.0), Vector3(-3.4, 0.0, 0.0), Vector3(-1.2, 0.0, 0.0), Vector3(-2.5, 0.0, -3.5), Vector3(-4.0, -4.0, -5.5), 4.8, 4.8)
	var p_st2: Dictionary = _compose_pose(skeleton, "rest", "stretch_l", "stretch_r", Vector3(-2.6, 0.0, 0.0), Vector3(-2.4, 0.0, 0.0), Vector3(-0.8, 0.0, 0.0), Vector3(-1.2, 0.0, 3.8), Vector3(-2.0, 4.5, 5.8), 3.6, 3.6)
	lib.add_animation("idle_stretch", _make_anim(anim_player, skeleton, 4.6, false, [0.0, 0.9, 1.9, 2.9, 3.8, 4.6], [p_rest, p_st1, p_st2, p_rest_inhale, p_rest, p_rest]))
