class_name PlayerCharacter
extends Node3D

## Manages the rigged CC0 human survivor (res://assets/characters/survivor.glb),
## smooth AnimationPlayer transitions (idle/walk/run/sprint/jump/land),
## subtle directional lean/breathing/turn sway, and matching first-person arms.

const SURVIVOR_SCENE_PATH: String = "res://assets/characters/survivor.glb"

var _model_root: Node3D
var _skeleton: Skeleton3D
var _anim_player: AnimationPlayer
var _body_meshes: Array[MeshInstance3D] = []
var _fp_arms_root: Node3D
var _fp_arm_left: Node3D
var _fp_arm_right: Node3D

var _walk_anim_name: String = ""
var _run_anim_name: String = ""
var _current_state: String = ""
var _land_timer: float = 0.0
var _idle_time: float = 0.0
var _current_lean: float = 0.0
var _current_roll: float = 0.0
var _prev_yaw: float = 0.0
var _is_first_person: bool = false

var _bone_hips: int = -1
var _bone_spine_low: int = -1
var _bone_spine_mid: int = -1
var _bone_spine_up: int = -1
var _bone_head: int = -1
var _base_model_rot_y: float = PI

var _ready_ok: bool = false

func _ready() -> void:
	_load_survivor_model()
	_build_first_person_arms()

func _load_survivor_model() -> void:
	var packed: PackedScene = load(SURVIVOR_SCENE_PATH) as PackedScene
	if packed == null:
		push_error("PlayerCharacter: failed to load " + SURVIVOR_SCENE_PATH)
		return

	_model_root = packed.instantiate() as Node3D
	_model_root.name = "SurvivorModel"
	# Grab3D Hiker faces +Z; player forward in AFTERLANE is -Z
	_model_root.rotation.y = _base_model_rot_y
	add_child(_model_root)

	_collect_nodes(_model_root)
	_tune_materials()
	_normalize_scale_if_needed()

	if _anim_player != null:
		_setup_animations()
		_play_state("idle", 0.0)
	_ready_ok = true

func _collect_nodes(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_body_meshes.append(mi)
	elif node is Skeleton3D and _skeleton == null:
		_skeleton = node as Skeleton3D
	elif node is AnimationPlayer and _anim_player == null:
		_anim_player = node as AnimationPlayer
	for child in node.get_children():
		_collect_nodes(child)

func _tune_materials() -> void:
	for mi in _body_meshes:
		var mat_count: int = mi.get_surface_override_material_count()
		for i in range(mat_count):
			var mat: Material = mi.get_active_material(i)
			if mat is StandardMaterial3D:
				var std := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				# Slightly weather/ground the bright outdoor fleece for AFTERLANE mood
				std.albedo_color = Color(0.87, 0.84, 0.81)
				std.roughness = clampf(std.roughness, 0.62, 1.0)
				std.normal_scale = 0.88
				std.cull_mode = BaseMaterial3D.CULL_DISABLED
				mi.set_surface_override_material(i, std)

func _normalize_scale_if_needed() -> void:
	if _skeleton == null:
		return
	_bone_hips = _skeleton.find_bone("Hips")
	_bone_spine_low = _skeleton.find_bone("Spine02")
	_bone_spine_mid = _skeleton.find_bone("Spine01")
	_bone_spine_up = _skeleton.find_bone("Spine")
	_bone_head = _skeleton.find_bone("Head")

	var head_end: int = _skeleton.find_bone("head_end")
	var foot_l: int = _skeleton.find_bone("LeftFoot")
	if head_end >= 0 and foot_l >= 0:
		var hy: float = (_skeleton.global_transform * _skeleton.get_bone_global_rest(head_end).origin).y
		var fy: float = (_skeleton.global_transform * _skeleton.get_bone_global_rest(foot_l).origin).y
		var measured_h: float = absf(hy - fy)
		if measured_h > 0.001 and (measured_h < 1.2 or measured_h > 2.5):
			var factor: float = 1.78 / measured_h
			_model_root.scale = Vector3(factor, factor, factor)

func _find_embedded_anim(keyword: String) -> String:
	for raw_name in _anim_player.get_animation_list():
		if str(raw_name).to_lower().contains(keyword):
			return str(raw_name)
	return ""

func _setup_animations() -> void:
	_walk_anim_name = _find_embedded_anim("walk")
	_run_anim_name = _find_embedded_anim("run")

	if _walk_anim_name != "":
		var wa: Animation = _anim_player.get_animation(_walk_anim_name)
		if wa != null:
			wa.loop_mode = Animation.LOOP_LINEAR
	if _run_anim_name != "":
		var ra: Animation = _anim_player.get_animation(_run_anim_name)
		if ra != null:
			ra.loop_mode = Animation.LOOP_LINEAR

	# Create a dedicated runtime AnimationLibrary for synthesized states (idle, jump, land)
	var lib := AnimationLibrary.new()
	if _skeleton != null and _walk_anim_name != "":
		var walk_anim: Animation = _anim_player.get_animation(_walk_anim_name)
		var run_anim: Animation = _anim_player.get_animation(_run_anim_name) if _run_anim_name != "" else walk_anim
		lib.add_animation("idle", _build_idle_animation(walk_anim))
		lib.add_animation("jump", _build_jump_animation(run_anim))
		lib.add_animation("land", _build_land_animation(walk_anim))
	_anim_player.add_animation_library("afterlane", lib)

func _sample_track_quat(anim: Animation, bone_substr: String, sample_time: float, fallback: Quaternion) -> Quaternion:
	for t in range(anim.get_track_count()):
		if anim.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		var path_str: String = str(anim.track_get_path(t))
		if path_str.ends_with(":" + bone_substr):
			return anim.rotation_track_interpolate(t, sample_time)
	return fallback

func _sample_track_pos(anim: Animation, bone_substr: String, sample_time: float, fallback: Vector3) -> Vector3:
	for t in range(anim.get_track_count()):
		if anim.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		var path_str: String = str(anim.track_get_path(t))
		if path_str.ends_with(":" + bone_substr):
			return anim.position_track_interpolate(t, sample_time)
	return fallback

func _skel_track_path(bone_name: String) -> NodePath:
	var rel: String = str(_anim_player.get_node(_anim_player.root_node).get_path_to(_skeleton))
	return NodePath(rel + ":" + bone_name)

func _build_idle_animation(walk_anim: Animation) -> Animation:
	## Natural breathing standing idle built directly from neutral walk stance (avoids T-pose).
	var anim := Animation.new()
	anim.length = 3.2
	anim.loop_mode = Animation.LOOP_LINEAR

	var hip_rest: Vector3 = _skeleton.get_bone_rest(_bone_hips).origin if _bone_hips >= 0 else Vector3.ZERO
	var hip_base: Vector3 = _sample_track_pos(walk_anim, "Hips", 0.25, hip_rest)
	var hips_path: NodePath = _skel_track_path("Hips")
	var pos_tr: int = anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(pos_tr, hips_path)
	anim.position_track_insert_key(pos_tr, 0.0, hip_base + Vector3(0.0, -0.8, 0.0))
	anim.position_track_insert_key(pos_tr, 1.6, hip_base + Vector3(0.4, -0.1, 0.0))
	anim.position_track_insert_key(pos_tr, 3.2, hip_base + Vector3(0.0, -0.8, 0.0))

	# Use exact neutral lowered arm & relaxed leg rotations averaged from walk cycle
	var key_bones: Array[String] = [
		"Hips", "Spine02", "Spine01", "Spine", "neck", "Head",
		"LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
		"RightShoulder", "RightArm", "RightForeArm", "RightHand",
		"LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase",
		"RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"
	]
	for bname in key_bones:
		var bi: int = _skeleton.find_bone(bname)
		if bi < 0:
			continue
		var rest_q: Quaternion = _skeleton.get_bone_rest(bi).basis.get_rotation_quaternion()
		var q_a: Quaternion = _sample_track_quat(walk_anim, bname, 0.22, rest_q)
		var q_b: Quaternion = _sample_track_quat(walk_anim, bname, 0.72, rest_q)
		var q_mid: Quaternion = q_a.slerp(q_b, 0.5).normalized()

		# Keep feet planted squarely beneath hips during idle
		if bname == "LeftUpLeg" or bname == "RightUpLeg":
			q_mid = q_mid.slerp(rest_q, 0.55).normalized()
		elif bname == "LeftLeg" or bname == "RightLeg":
			q_mid = q_mid.slerp(rest_q, 0.45).normalized()
		elif bname == "LeftFoot" or bname == "RightFoot":
			q_mid = rest_q

		var rot_tr: int = anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(rot_tr, _skel_track_path(bname))

		var q0: Quaternion = q_mid
		var q1: Quaternion = q_mid
		if bname == "Spine01":
			q1 = (q_mid * Quaternion(Vector3.RIGHT, deg_to_rad(-2.6))).normalized()
		elif bname == "Spine":
			q1 = (q_mid * Quaternion(Vector3.RIGHT, deg_to_rad(-2.2))).normalized()
		elif bname == "Head":
			q0 = (q_mid * Quaternion(Vector3.UP, deg_to_rad(-4.5))).normalized()
			q1 = (q_mid * Quaternion(Vector3.UP, deg_to_rad(4.5)) * Quaternion(Vector3.RIGHT, deg_to_rad(1.8))).normalized()
		elif bname == "LeftShoulder":
			q1 = (q_mid * Quaternion(Vector3.FORWARD, deg_to_rad(2.2))).normalized()
		elif bname == "RightShoulder":
			q1 = (q_mid * Quaternion(Vector3.FORWARD, deg_to_rad(-2.2))).normalized()
		elif bname == "LeftArm":
			q0 = (q_mid * Quaternion(Vector3.RIGHT, deg_to_rad(2.5))).normalized()
			q1 = (q_mid * Quaternion(Vector3.RIGHT, deg_to_rad(-1.5))).normalized()
		elif bname == "RightArm":
			q0 = (q_mid * Quaternion(Vector3.RIGHT, deg_to_rad(-1.5))).normalized()
			q1 = (q_mid * Quaternion(Vector3.RIGHT, deg_to_rad(2.5))).normalized()
		elif bname == "Hips":
			q0 = (q_mid * Quaternion(Vector3.FORWARD, deg_to_rad(1.2))).normalized()
			q1 = (q_mid * Quaternion(Vector3.FORWARD, deg_to_rad(-1.2))).normalized()

		anim.rotation_track_insert_key(rot_tr, 0.0, q0)
		anim.rotation_track_insert_key(rot_tr, 1.6, q1)
		anim.rotation_track_insert_key(rot_tr, 3.2, q0)
	return anim

func _build_jump_animation(run_anim: Animation) -> Animation:
	## Mid-air athletic jump pose sampled from peak run stride with slight knee tuck.
	var anim := Animation.new()
	anim.length = 0.55
	anim.loop_mode = Animation.LOOP_NONE

	var key_bones: Array[String] = [
		"Hips", "Spine02", "Spine01", "Spine", "neck", "Head",
		"LeftArm", "LeftForeArm", "RightArm", "RightForeArm",
		"LeftUpLeg", "LeftLeg", "LeftFoot",
		"RightUpLeg", "RightLeg", "RightFoot"
	]
	for bname in key_bones:
		var bi: int = _skeleton.find_bone(bname)
		if bi < 0:
			continue
		var rest_q: Quaternion = _skeleton.get_bone_rest(bi).basis.get_rotation_quaternion()
		var q_takeoff: Quaternion = _sample_track_quat(run_anim, bname, 0.08, rest_q)
		var q_air: Quaternion = _sample_track_quat(run_anim, bname, 0.22, rest_q)
		if bname == "Spine02":
			q_air = (q_air * Quaternion(Vector3.RIGHT, deg_to_rad(10.0))).normalized()
		var tr: int = anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(tr, _skel_track_path(bname))
		anim.rotation_track_insert_key(tr, 0.0, q_takeoff)
		anim.rotation_track_insert_key(tr, 0.25, q_air)
		anim.rotation_track_insert_key(tr, 0.55, q_air)
	return anim

func _build_land_animation(walk_anim: Animation) -> Animation:
	## Brief cushioned landing dip recovering smoothly into standing stance.
	var anim := Animation.new()
	anim.length = 0.28
	anim.loop_mode = Animation.LOOP_NONE

	var hip_rest: Vector3 = _skeleton.get_bone_rest(_bone_hips).origin if _bone_hips >= 0 else Vector3.ZERO
	var hip_base: Vector3 = _sample_track_pos(walk_anim, "Hips", 0.25, hip_rest)
	var pos_tr: int = anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(pos_tr, _skel_track_path("Hips"))
	anim.position_track_insert_key(pos_tr, 0.0, hip_base + Vector3(0.0, -7.5, 0.0))
	anim.position_track_insert_key(pos_tr, 0.14, hip_base + Vector3(0.0, -3.5, 0.0))
	anim.position_track_insert_key(pos_tr, 0.28, hip_base + Vector3(0.0, -0.5, 0.0))

	var sp_bi: int = _bone_spine_low
	if sp_bi >= 0:
		var rest_q: Quaternion = _skeleton.get_bone_rest(sp_bi).basis.get_rotation_quaternion()
		var tr: int = anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(tr, _skel_track_path("Spine02"))
		anim.rotation_track_insert_key(tr, 0.0, (rest_q * Quaternion(Vector3.RIGHT, deg_to_rad(13.0))).normalized())
		anim.rotation_track_insert_key(tr, 0.28, rest_q)
	return anim

func _build_first_person_arms() -> void:
	## Lightweight matching survivor forearms & hands shown only in First-Person mode.
	_fp_arms_root = Node3D.new()
	_fp_arms_root.name = "FirstPersonArms"
	_fp_arms_root.visible = false

	# Matching worn muted-crimson fleece sleeve & natural skin tone from survivor palette
	var sleeve_mat := StandardMaterial3D.new()
	sleeve_mat.albedo_color = Color(0.56, 0.17, 0.14)
	sleeve_mat.roughness = 0.88
	sleeve_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT

	var cuff_mat := StandardMaterial3D.new()
	cuff_mat.albedo_color = Color(0.18, 0.18, 0.19)
	cuff_mat.roughness = 0.92

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.76, 0.56, 0.45)
	skin_mat.roughness = 0.78

	_fp_arm_left = _make_fp_arm(-1.0, sleeve_mat, cuff_mat, skin_mat)
	_fp_arm_right = _make_fp_arm(1.0, sleeve_mat, cuff_mat, skin_mat)
	_fp_arms_root.add_child(_fp_arm_left)
	_fp_arms_root.add_child(_fp_arm_right)

func _make_fp_arm(side: float, sleeve_mat: StandardMaterial3D, cuff_mat: StandardMaterial3D, skin_mat: StandardMaterial3D) -> Node3D:
	var arm := Node3D.new()
	arm.position = Vector3(side * 0.29, -0.27, -0.34)
	arm.rotation = Vector3(deg_to_rad(-16.0), deg_to_rad(-side * 18.0), deg_to_rad(side * 6.0))

	var sleeve := MeshInstance3D.new()
	var smesh := CylinderMesh.new()
	smesh.top_radius = 0.044
	smesh.bottom_radius = 0.056
	smesh.height = 0.36
	smesh.radial_segments = 10
	sleeve.mesh = smesh
	sleeve.rotation.x = -PI * 0.5
	sleeve.position = Vector3(0.0, 0.0, 0.12)
	sleeve.material_override = sleeve_mat
	sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm.add_child(sleeve)

	var cuff := MeshInstance3D.new()
	var cmesh := CylinderMesh.new()
	cmesh.top_radius = 0.042
	cmesh.bottom_radius = 0.045
	cmesh.height = 0.036
	cmesh.radial_segments = 10
	cuff.mesh = cmesh
	cuff.rotation.x = -PI * 0.5
	cuff.position = Vector3(0.0, 0.0, -0.055)
	cuff.material_override = cuff_mat
	cuff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm.add_child(cuff)

	var hand := MeshInstance3D.new()
	var hmesh := CapsuleMesh.new()
	hmesh.radius = 0.036
	hmesh.height = 0.125
	hmesh.radial_segments = 8
	hand.mesh = hmesh
	hand.rotation.x = PI * 0.5
	hand.position = Vector3(0.0, -0.008, -0.115)
	hand.scale = Vector3(1.12, 1.0, 0.68)
	hand.material_override = skin_mat
	hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm.add_child(hand)
	return arm

func attach_fp_arms_to_camera(cam: Camera3D) -> void:
	if _fp_arms_root != null and _fp_arms_root.get_parent() == null:
		cam.add_child(_fp_arms_root)

func set_first_person(enabled: bool) -> void:
	_is_first_person = enabled
	var mode: GeometryInstance3D.ShadowCastingSetting = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if enabled
		else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	)
	for mi in _body_meshes:
		mi.cast_shadow = mode
	if _fp_arms_root != null:
		_fp_arms_root.visible = enabled

func notify_landed() -> void:
	_land_timer = 0.28

func trigger_interact_gesture() -> void:
	if _is_first_person and _fp_arm_right != null:
		var tw: Tween = create_tween()
		tw.tween_property(_fp_arm_right, "position:z", -0.52, 0.11)
		tw.tween_property(_fp_arm_right, "position:z", -0.34, 0.18)

func _play_state(state_name: String, blend: float, speed: float = 1.0) -> void:
	if _anim_player == null:
		return
	var target_anim: String = ""
	match state_name:
		"idle":
			target_anim = "afterlane/idle" if _anim_player.has_animation("afterlane/idle") else ""
		"walk":
			target_anim = _walk_anim_name
		"run":
			target_anim = _run_anim_name if _run_anim_name != "" else _walk_anim_name
		"jump":
			target_anim = "afterlane/jump" if _anim_player.has_animation("afterlane/jump") else _run_anim_name
		"land":
			target_anim = "afterlane/land" if _anim_player.has_animation("afterlane/land") else "afterlane/idle"

	if target_anim != "" and _anim_player.has_animation(target_anim):
		if _current_state != state_name:
			_current_state = state_name
			_anim_player.play(target_anim, blend, speed)
		else:
			_anim_player.speed_scale = speed

func update_animation(delta: float, horiz_speed: float, grounded: bool, sprinting: bool, facing_yaw: float) -> void:
	if not _ready_ok:
		return

	_idle_time += delta
	if _land_timer > 0.0:
		_land_timer = maxf(0.0, _land_timer - delta)

	# Determine target locomotion state + velocity-matched playback speed (prevents foot sliding)
	if not grounded:
		_play_state("jump", 0.14, 1.0)
	elif _land_timer > 0.0 and horiz_speed < 0.8:
		_play_state("land", 0.08, 1.0)
	elif horiz_speed > 3.6 or (sprinting and horiz_speed > 1.8):
		var run_spd: float = clampf(horiz_speed / 4.8, 0.78, 1.42)
		_play_state("run", 0.22, run_spd)
	elif horiz_speed > 0.25:
		var walk_spd: float = clampf(horiz_speed / 2.25, 0.65, 1.45)
		_play_state("walk", 0.20, walk_spd)
	else:
		_play_state("idle", 0.28, 1.0)

	# Subtle natural lean forward while sprinting & banking into turns
	var yaw_delta: float = wrapf(facing_yaw - _prev_yaw, -PI, PI)
	_prev_yaw = facing_yaw
	var target_roll: float = clampf(yaw_delta / maxf(delta, 0.016) * 0.025, -0.10, 0.10) if horiz_speed > 1.0 else 0.0
	var target_lean: float = 0.10 if (sprinting and horiz_speed > 3.5 and grounded) else (0.04 if horiz_speed > 1.2 and grounded else 0.0)
	_current_lean = lerpf(_current_lean, target_lean, minf(1.0, delta * 8.0))
	_current_roll = lerpf(_current_roll, target_roll, minf(1.0, delta * 8.0))
	# With Y=PI (local +Z facing forward -Z), +X pitches forward and -Z banks into left turns
	_model_root.rotation = Vector3(_current_lean, _base_model_rot_y, -_current_roll)

	# First-person arms gentle breathing / stride sway
	if _is_first_person and _fp_arms_root != null:
		var sway_freq: float = 10.5 if sprinting else (6.8 if horiz_speed > 0.3 else 1.8)
		var sway_amp: float = 0.024 if sprinting else (0.014 if horiz_speed > 0.3 else 0.004)
		var s: float = sin(_idle_time * sway_freq) * sway_amp
		var c: float = cos(_idle_time * sway_freq * 0.5) * sway_amp * 0.65
		_fp_arms_root.position = Vector3(c, s, 0.0)
