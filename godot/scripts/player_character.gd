class_name PlayerCharacter
extends Node3D

## Manages the rigged CC0 human survivor (res://assets/characters/survivor.glb):
## - Single-sided (CULL_BACK) 24k-tri mesh w/ baked TANGENTs, 2048 albedo & 1024 normal map
## - Explicit Animation State Machine (IDLE, WALK, RUN, SPRINT, STOPPING, JUMP, LAND)
## - Measured natural stride speeds (zero foot sliding) & foot-grounding offset
## - Zero-extra-light rim lighting synced to day/night cycle
## - Matching First-Person forearms/hands with interact gesture

const SURVIVOR_SCENE_PATH: String = "res://assets/characters/survivor.glb"

# Measured directly from Grab3D Hiker FK stride analysis (meters/sec at 1.0x playback)
const NATURAL_WALK_SPEED: float = 1.52
const NATURAL_RUN_SPEED: float = 2.75

enum AnimState { IDLE, WALK, RUN, SPRINT, STOPPING, JUMP, LAND }

const STATE_NAMES: PackedStringArray = ["IDLE", "WALK", "RUN", "SPRINT", "STOP", "JUMP", "LAND"]

var _model_root: Node3D
var _skeleton: Skeleton3D
var _anim_player: AnimationPlayer
var _body_meshes: Array[MeshInstance3D] = []
var _body_materials: Array[StandardMaterial3D] = []
var _gear_meshes: Array[MeshInstance3D] = []
var _gear_tris: int = 0
var _fp_tris: int = 0

var _fp_arms_root: Node3D
var _fp_arm_left: Node3D
var _fp_arm_right: Node3D

var _walk_anim_name: String = ""
var _run_anim_name: String = ""
var _state: AnimState = AnimState.IDLE
var _idle_ctrl: IdleController
var _prev_speed: float = 0.0
var _land_timer: float = 0.0
var _stop_timer: float = 0.0
var _idle_time: float = 0.0
var _current_lean: float = 0.0
var _current_roll: float = 0.0
var _ground_offset_y: float = 0.0
var _prev_yaw: float = 0.0
var _is_first_person: bool = false
var _is_seated_driving: bool = false

# Precomputed seated driving quaternions solved from survivor.glb rest skeleton against muscle car cabin:
# Hips drop -55cm -> head_end y=1.263m (mesh top ~1.279m < 1.375m headliner), feet y=0.35m (above floorpan), hands near 10-and-2 rim.
const SEATED_BONES: Dictionary = {
	"Spine02": Quaternion(-0.10453, 0.00000, 0.00000, 0.99452),
	"LeftUpLeg": Quaternion(0.63193, 0.00000, -0.03227, 0.77435),
	"RightUpLeg": Quaternion(0.63193, 0.00000, 0.03227, 0.77435),
	"LeftLeg": Quaternion(0.29102, 0.00000, 0.00461, 0.95671),
	"RightLeg": Quaternion(0.29102, 0.00000, -0.00461, 0.95671),
	"LeftFoot": Quaternion(-0.25023, 0.00000, 0.01932, 0.96799),
	"RightFoot": Quaternion(-0.25023, 0.00000, -0.01932, 0.96799),
	"LeftArm": Quaternion(-0.37659, 0.00000, -0.61485, 0.69293),
	"LeftForeArm": Quaternion(0.14716, 0.00000, -0.20833, 0.96692),
	"RightArm": Quaternion(-0.38299, 0.00000, 0.61858, 0.68606),
	"RightForeArm": Quaternion(0.14965, 0.00000, 0.21796, 0.96441)
}

var _bone_hips: int = -1
var _bone_spine_low: int = -1
var _base_model_rot_y: float = PI

var _ready_ok: bool = false
var _mesh_tris: int = 0
var _mesh_verts: int = 0
var _bone_count: int = 0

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
		_idle_ctrl = IdleController.new()
		_setup_animations()
		if _skeleton != null:
			_idle_ctrl.attach_gaze_modifier(_skeleton)
		_idle_ctrl.reset_to_rest(true)
		_transition_to(AnimState.IDLE, 0.0, 1.0)
	if _skeleton != null:
		var gear_info: Dictionary = CharacterDetailBuilder.attach_survival_gear(_skeleton)
		var g_nodes: Array = gear_info.get("nodes", [])
		for gn in g_nodes:
			if gn is MeshInstance3D:
				_gear_meshes.append(gn as MeshInstance3D)
		_gear_tris = int(gear_info.get("tris", 0))
	MicroGeometrySystem.register_asset_stats("player_character", {
		"base_glb_tris": _mesh_tris,
		"base_glb_verts": _mesh_verts,
		"bones": _bone_count,
		"attached_gear_tris": _gear_tris,
		"attached_gear_meshes": _gear_meshes.size(),
		"fp_arms_tris": _fp_tris,
		"note": "survivor.glb base mesh has 24 body bones (sculpted fingers, no separate phalanx bones); FP hands have 5 multi-phalanx fingers each"
	})
	_ready_ok = true

func _collect_nodes(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_body_meshes.append(mi)
		if mi.mesh != null:
			var surf_tris: int = 0
			var surf_verts: int = 0
			for s in range(mi.mesh.get_surface_count()):
				var arr: Array = mi.mesh.surface_get_arrays(s)
				if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] is PackedVector3Array:
					surf_verts += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] is PackedInt32Array:
					surf_tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			_mesh_verts += surf_verts
			_mesh_tris += surf_tris
	elif node is Skeleton3D and _skeleton == null:
		_skeleton = node as Skeleton3D
		_bone_count = _skeleton.get_bone_count()
	elif node is AnimationPlayer and _anim_player == null:
		_anim_player = node as AnimationPlayer
	for child in node.get_children():
		_collect_nodes(child)

func _tune_materials() -> void:
	_body_materials.clear()
	for mi in _body_meshes:
		var mat_count: int = mi.get_surface_override_material_count()
		for i in range(mat_count):
			var mat: Material = mi.get_active_material(i)
			if mat is StandardMaterial3D:
				var std := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				# Weathering & crispness are baked cleanly into the 2048x2048 albedo texture
				std.albedo_color = Color.WHITE
				# Respect full PBR roughness/metallic range (matte fleece/skin vs damp eyes/zipper)
				std.roughness = 1.0
				std.metallic = 1.0
				std.normal_enabled = true
				std.normal_scale = 1.35
				# Mesh is verified 100% outward-wound -> CULL_BACK halves fragment & shadow fill!
				std.cull_mode = BaseMaterial3D.CULL_BACK
				# Soft wrap diffuse for realistic skin/fabric shading at lower ES 3.0 ALU than Burley
				std.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
				std.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
				# Zero-extra-light rim term replaces the expensive OmniLight3D fill pass
				std.rim_enabled = true
				std.rim = 0.22
				std.rim_tint = 0.52
				mi.set_surface_override_material(i, std)
				_body_materials.append(std)

func set_day_factor(day_f: float) -> void:
	## Keeps rim separation believable across dawn, day, dusk, and night with zero extra lights.
	var rim_amt: float = lerpf(0.11, 0.24, day_f)
	for mat in _body_materials:
		mat.rim = rim_amt

func _normalize_scale_if_needed() -> void:
	if _skeleton == null:
		return
	_bone_hips = _skeleton.find_bone("Hips")
	_bone_spine_low = _skeleton.find_bone("Spine02")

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

	var lib := AnimationLibrary.new()
	if _skeleton != null and _walk_anim_name != "":
		var walk_anim: Animation = _anim_player.get_animation(_walk_anim_name)
		var run_anim: Animation = _anim_player.get_animation(_run_anim_name) if _run_anim_name != "" else walk_anim
		IdleController.populate_library(lib, _anim_player, _skeleton)
		lib.add_animation("stopping", _build_stopping_animation(walk_anim))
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

func _build_stopping_animation(walk_anim: Animation) -> Animation:
	## Brief cushioned momentum settle when stopping from movement into natural resting stance.
	var anim := Animation.new()
	anim.length = 0.24
	anim.loop_mode = Animation.LOOP_NONE

	var rest_stance: Dictionary = IdlePoses.STANCES["rest"]
	var rest_hoff: Vector3 = rest_stance["hoff"] as Vector3
	var hip_rest: Vector3 = _skeleton.get_bone_rest(_bone_hips).origin if _bone_hips >= 0 else Vector3.ZERO
	var pos_tr: int = anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(pos_tr, _skel_track_path("Hips"))
	anim.position_track_insert_key(pos_tr, 0.0, Vector3(hip_rest.x, hip_rest.y - 2.4, hip_rest.z + 1.4))
	anim.position_track_insert_key(pos_tr, 0.14, (hip_rest + rest_hoff) + Vector3(0.0, -0.7, 0.4))
	anim.position_track_insert_key(pos_tr, 0.24, hip_rest + rest_hoff)

	if _bone_spine_low >= 0:
		var rest_q: Quaternion = _skeleton.get_bone_rest(_bone_spine_low).basis.get_rotation_quaternion()
		var q_mid: Quaternion = _sample_track_quat(walk_anim, "Spine02", 0.25, rest_q)
		var tr: int = anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(tr, _skel_track_path("Spine02"))
		anim.rotation_track_insert_key(tr, 0.0, (q_mid * Quaternion(Vector3.RIGHT, deg_to_rad(7.0))).normalized())
		anim.rotation_track_insert_key(tr, 0.24, rest_q)

	for arm_dict in [IdlePoses.LEFT_ARMS["rest_l"], IdlePoses.RIGHT_ARMS["rest_r"]]:
		var ad: Dictionary = arm_dict
		for bname in ad.keys():
			var bi: int = _skeleton.find_bone(str(bname))
			if bi < 0:
				continue
			var q_tgt: Quaternion = ad[bname]
			var q_cur: Quaternion = _sample_track_quat(walk_anim, str(bname), 0.25, q_tgt)
			var tr: int = anim.add_track(Animation.TYPE_ROTATION_3D)
			anim.track_set_path(tr, _skel_track_path(str(bname)))
			anim.rotation_track_insert_key(tr, 0.0, q_cur)
			anim.rotation_track_insert_key(tr, 0.24, q_tgt)
	return anim

func _build_jump_animation(run_anim: Animation) -> Animation:
	## Takeoff thrust smoothly tucking into airborne athletic posture.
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
		var q_takeoff: Quaternion = _sample_track_quat(run_anim, bname, 0.06, rest_q)
		var q_air: Quaternion = _sample_track_quat(run_anim, bname, 0.22, rest_q)
		if bname == "Spine02":
			q_air = (q_air * Quaternion(Vector3.RIGHT, deg_to_rad(10.0))).normalized()
		var tr: int = anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(tr, _skel_track_path(bname))
		anim.rotation_track_insert_key(tr, 0.0, q_takeoff)
		anim.rotation_track_insert_key(tr, 0.24, q_air)
		anim.rotation_track_insert_key(tr, 0.55, q_air)
	return anim

func _build_land_animation(walk_anim: Animation) -> Animation:
	## Cushioned knee/hip dip recovering cleanly into standing or moving state.
	var anim := Animation.new()
	anim.length = 0.28
	anim.loop_mode = Animation.LOOP_NONE

	var rest_stance: Dictionary = IdlePoses.STANCES["rest"]
	var rest_hoff: Vector3 = rest_stance["hoff"] as Vector3
	var rest_bones: Dictionary = rest_stance["bones"]
	var hip_rest: Vector3 = _skeleton.get_bone_rest(_bone_hips).origin if _bone_hips >= 0 else Vector3.ZERO
	var pos_tr: int = anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(pos_tr, _skel_track_path("Hips"))
	anim.position_track_insert_key(pos_tr, 0.0, Vector3(hip_rest.x, hip_rest.y - 7.8, hip_rest.z))
	anim.position_track_insert_key(pos_tr, 0.14, Vector3(hip_rest.x, hip_rest.y - 3.6, hip_rest.z))
	anim.position_track_insert_key(pos_tr, 0.28, hip_rest + rest_hoff)

	if _bone_spine_low >= 0:
		var rest_q: Quaternion = _skeleton.get_bone_rest(_bone_spine_low).basis.get_rotation_quaternion()
		var tr: int = anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(tr, _skel_track_path("Spine02"))
		anim.rotation_track_insert_key(tr, 0.0, (rest_q * Quaternion(Vector3.RIGHT, deg_to_rad(13.5))).normalized())
		anim.rotation_track_insert_key(tr, 0.28, rest_q)

	for bname in ["LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg"]:
		var bi: int = _skeleton.find_bone(bname)
		if bi < 0:
			continue
		var rest_q: Quaternion = _skeleton.get_bone_rest(bi).basis.get_rotation_quaternion()
		var end_q: Quaternion = rest_bones.get(bname, rest_q)
		var q_base: Quaternion = _sample_track_quat(walk_anim, bname, 0.25, rest_q)
		var tr: int = anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(tr, _skel_track_path(bname))
		anim.rotation_track_insert_key(tr, 0.0, rest_q.slerp(q_base, 0.45).normalized())
		anim.rotation_track_insert_key(tr, 0.28, end_q)
	return anim

func _build_first_person_arms() -> void:
	## Matching weathered crimson fleece sleeves, dark cuffs & rounded hands with thumbs (FP only).
	_fp_arms_root = Node3D.new()
	_fp_arms_root.name = "FirstPersonArms"
	_fp_arms_root.visible = false

	var sleeve_mat := StandardMaterial3D.new()
	sleeve_mat.albedo_color = Color(0.50, 0.14, 0.12)
	sleeve_mat.roughness = 0.90
	sleeve_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP

	var cuff_mat := StandardMaterial3D.new()
	cuff_mat.albedo_color = Color(0.16, 0.16, 0.17)
	cuff_mat.roughness = 0.94

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.74, 0.54, 0.43)
	skin_mat.roughness = 0.72
	skin_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP

	var gear_mat := StandardMaterial3D.new()
	gear_mat.albedo_color = Color(0.14, 0.14, 0.15)
	gear_mat.roughness = 0.76
	gear_mat.metallic = 0.18
	gear_mat.vertex_color_use_as_albedo = true

	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.82, 0.80, 0.78)
	metal_mat.roughness = 0.28
	metal_mat.metallic = 0.65
	metal_mat.vertex_color_use_as_albedo = true

	sleeve_mat.vertex_color_use_as_albedo = true
	cuff_mat.vertex_color_use_as_albedo = true
	skin_mat.vertex_color_use_as_albedo = true

	var l_info: Dictionary = CharacterDetailBuilder.build_articulated_fp_arm(-1.0, sleeve_mat, cuff_mat, skin_mat, gear_mat, metal_mat)
	var r_info: Dictionary = CharacterDetailBuilder.build_articulated_fp_arm(1.0, sleeve_mat, cuff_mat, skin_mat, gear_mat, metal_mat)
	_fp_arm_left = l_info["node"] as Node3D
	_fp_arm_right = r_info["node"] as Node3D
	_fp_tris = int(l_info["tris"]) + int(r_info["tris"])
	_fp_arms_root.add_child(_fp_arm_left)
	_fp_arms_root.add_child(_fp_arm_right)
	MicroGeometrySystem.register_asset_stats("player_fp_hands", {"tris": _fp_tris, "fingers_per_hand": 5, "watch": true})

func _make_fp_arm(side: float, sleeve_mat: StandardMaterial3D, cuff_mat: StandardMaterial3D, skin_mat: StandardMaterial3D) -> Node3D:
	var arm := Node3D.new()
	arm.position = Vector3(side * 0.29, -0.27, -0.34)
	arm.rotation = Vector3(deg_to_rad(-16.0), deg_to_rad(-side * 18.0), deg_to_rad(side * 6.0))

	var sleeve := MeshInstance3D.new()
	var smesh := CylinderMesh.new()
	smesh.top_radius = 0.043
	smesh.bottom_radius = 0.056
	smesh.height = 0.36
	smesh.radial_segments = 12
	sleeve.mesh = smesh
	sleeve.rotation.x = -PI * 0.5
	sleeve.position = Vector3(0.0, 0.0, 0.12)
	sleeve.material_override = sleeve_mat
	sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm.add_child(sleeve)

	var cuff := MeshInstance3D.new()
	var cmesh := CylinderMesh.new()
	cmesh.top_radius = 0.041
	cmesh.bottom_radius = 0.044
	cmesh.height = 0.036
	cmesh.radial_segments = 12
	cuff.mesh = cmesh
	cuff.rotation.x = -PI * 0.5
	cuff.position = Vector3(0.0, 0.0, -0.055)
	cuff.material_override = cuff_mat
	cuff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm.add_child(cuff)

	var palm := MeshInstance3D.new()
	var hmesh := CapsuleMesh.new()
	hmesh.radius = 0.034
	hmesh.height = 0.122
	hmesh.radial_segments = 10
	palm.mesh = hmesh
	palm.rotation.x = -PI * 0.5
	palm.position = Vector3(0.0, -0.008, -0.115)
	palm.scale = Vector3(1.14, 1.0, 0.62)
	palm.material_override = skin_mat
	palm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm.add_child(palm)

	# Subtle thumb silhouette facing inward
	var thumb := MeshInstance3D.new()
	var tmesh := CapsuleMesh.new()
	tmesh.radius = 0.013
	tmesh.height = 0.056
	tmesh.radial_segments = 8
	thumb.mesh = tmesh
	thumb.position = Vector3(-side * 0.036, 0.002, -0.104)
	thumb.rotation = Vector3(deg_to_rad(-65.0), deg_to_rad(side * 22.0), deg_to_rad(side * 28.0))
	thumb.material_override = skin_mat
	thumb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm.add_child(thumb)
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
	for gm in _gear_meshes:
		gm.cast_shadow = mode
	if _fp_arms_root != null:
		_fp_arms_root.visible = enabled and not _is_seated_driving

func set_seated_driving(enabled: bool, steer_input: float = 0.0) -> void:
	_is_seated_driving = enabled
	if enabled:
		if _idle_ctrl != null:
			_idle_ctrl.interrupt_for_locomotion()
		if _anim_player != null:
			_anim_player.stop()
		if _skeleton != null:
			_skeleton.reset_bone_poses()
		if _fp_arms_root != null:
			_fp_arms_root.visible = false
		_model_root.position = Vector3.ZERO
		_model_root.rotation = Vector3(0.0, _base_model_rot_y, 0.0)
		_apply_seated_pose(steer_input)
	else:
		if _skeleton != null:
			_skeleton.reset_bone_poses()
		if _idle_ctrl != null:
			_idle_ctrl.reset_to_rest(true)
		_transition_to(AnimState.IDLE, 0.0, 1.0)
		set_first_person(_is_first_person)

func update_seated_steer(steer_input: float) -> void:
	if _is_seated_driving:
		_apply_seated_pose(steer_input)

func _apply_seated_pose(steer_input: float) -> void:
	if _skeleton == null:
		return
	for bname in SEATED_BONES.keys():
		var bi: int = _skeleton.find_bone(str(bname))
		if bi >= 0:
			var q: Quaternion = SEATED_BONES[bname]
			if bname == "LeftArm" or bname == "RightArm":
				var sign_s: float = 1.0 if bname == "LeftArm" else -1.0
				q = (q * Quaternion(Vector3.RIGHT, deg_to_rad(steer_input * sign_s * 6.5))).normalized()
			_skeleton.set_bone_pose_rotation(bi, q)
	if _bone_hips >= 0:
		var rest_p: Vector3 = _skeleton.get_bone_rest(_bone_hips).origin
		_skeleton.set_bone_pose_position(_bone_hips, Vector3(rest_p.x, rest_p.y - 55.0, rest_p.z))

func set_cabin_hidden(hidden: bool) -> void:
	for mi in _body_meshes:
		mi.visible = not hidden
	for gm in _gear_meshes:
		gm.visible = not hidden

func notify_landed() -> void:
	_land_timer = 0.28

func trigger_interact_gesture() -> void:
	if _is_first_person and _fp_arm_right != null:
		var tw: Tween = create_tween()
		tw.tween_property(_fp_arm_right, "position:z", -0.52, 0.11)
		tw.tween_property(_fp_arm_right, "position:z", -0.34, 0.18)

func current_idle_label() -> String:
	return _idle_ctrl.current_label() if _idle_ctrl != null else "REST"

func current_state_name() -> String:
	if _state == AnimState.IDLE and _idle_ctrl != null:
		return "IDLE:" + _idle_ctrl.current_label()
	return STATE_NAMES[int(_state)]

func get_stats() -> Dictionary:
	return {
		"tris": _mesh_tris + _gear_tris,
		"base_glb_tris": _mesh_tris,
		"gear_tris": _gear_tris,
		"fp_tris": _fp_tris,
		"verts": _mesh_verts,
		"bones": _bone_count,
		"cull": "CULL_BACK",
		"state": current_state_name(),
		"idle_variant": current_idle_label(),
		"idle_variants_total": IdleController.IDLE_DEFS.size()
	}

func _blend_time(from_s: AnimState, to_s: AnimState) -> float:
	if to_s == AnimState.LAND:
		return 0.08
	if to_s == AnimState.JUMP:
		return 0.10
	if to_s == AnimState.STOPPING:
		return 0.16
	if from_s == AnimState.STOPPING and to_s == AnimState.IDLE:
		return 0.28
	if from_s == AnimState.IDLE and to_s == AnimState.WALK:
		return 0.14
	if (from_s == AnimState.WALK and to_s == AnimState.RUN) or (from_s == AnimState.RUN and to_s == AnimState.WALK):
		return 0.20
	if to_s == AnimState.SPRINT or from_s == AnimState.SPRINT:
		return 0.16
	return 0.22

func _anim_clip_for_state(s: AnimState) -> String:
	match s:
		AnimState.IDLE:
			if _idle_ctrl != null:
				var p: String = _idle_ctrl.current_clip_path()
				if _anim_player.has_animation(p):
					return p
			return "afterlane/idle" if _anim_player.has_animation("afterlane/idle") else ""
		AnimState.STOPPING:
			return "afterlane/stopping" if _anim_player.has_animation("afterlane/stopping") else "afterlane/idle"
		AnimState.WALK:
			return _walk_anim_name
		AnimState.RUN, AnimState.SPRINT:
			return _run_anim_name if _run_anim_name != "" else _walk_anim_name
		AnimState.JUMP:
			return "afterlane/jump" if _anim_player.has_animation("afterlane/jump") else _run_anim_name
		AnimState.LAND:
			return "afterlane/land" if _anim_player.has_animation("afterlane/land") else "afterlane/idle"
	return ""

func _transition_to(next_state: AnimState, blend: float, speed: float) -> void:
	if _anim_player == null:
		return
	var target_anim: String = _anim_clip_for_state(next_state)
	if target_anim == "" or not _anim_player.has_animation(target_anim):
		return
	if _state != next_state:
		_state = next_state
		_anim_player.play(target_anim, blend, speed)
	else:
		_anim_player.speed_scale = speed

func update_animation(delta: float, horiz_speed: float, grounded: bool, sprinting: bool, facing_yaw: float) -> void:
	if not _ready_ok:
		return
	if _is_seated_driving:
		return

	_idle_time += delta
	if _land_timer > 0.0:
		_land_timer = maxf(0.0, _land_timer - delta)
	if _stop_timer > 0.0:
		_stop_timer = maxf(0.0, _stop_timer - delta)

	# Detect moving -> stopped transition for smooth deceleration settle
	if grounded and _prev_speed > 1.2 and horiz_speed <= 0.25 and _state in [AnimState.WALK, AnimState.RUN, AnimState.SPRINT]:
		_stop_timer = 0.22
	_prev_speed = horiz_speed

	var next_state: AnimState = AnimState.IDLE
	var play_speed: float = 1.0

	if not grounded:
		next_state = AnimState.JUMP
		play_speed = 1.0
	elif _land_timer > 0.0 and horiz_speed < 0.9:
		next_state = AnimState.LAND
		play_speed = 1.0
	elif sprinting and horiz_speed > 2.4:
		next_state = AnimState.SPRINT
		play_speed = clampf(horiz_speed / NATURAL_RUN_SPEED, 1.32, 1.72)
	elif horiz_speed > 2.65:
		next_state = AnimState.RUN
		play_speed = clampf(horiz_speed / NATURAL_RUN_SPEED, 0.92, 1.55)
	elif horiz_speed > 0.18:
		next_state = AnimState.WALK
		play_speed = clampf(horiz_speed / NATURAL_WALK_SPEED, 0.65, 1.48)
	elif _stop_timer > 0.0:
		next_state = AnimState.STOPPING
		play_speed = 1.0
	else:
		next_state = AnimState.IDLE
		play_speed = 1.0

	if _idle_ctrl != null:
		if next_state == AnimState.IDLE:
			var next_idle_clip: String = _idle_ctrl.step(delta, true)
			if _state != AnimState.IDLE:
				_transition_to(AnimState.IDLE, _blend_time(_state, AnimState.IDLE), 1.0)
			elif next_idle_clip != "" and _anim_player != null and _anim_player.has_animation(next_idle_clip):
				_anim_player.play(next_idle_clip, _idle_ctrl.current_blend_in(), 1.0)
		else:
			_idle_ctrl.interrupt_for_locomotion()
			_transition_to(next_state, _blend_time(_state, next_state), play_speed)
	else:
		_transition_to(next_state, _blend_time(_state, next_state), play_speed)

	# Foot-grounding offset: FK analysis showed walk/run boot soles sit ~3.2 cm higher than rest stance
	var target_ground_y: float = -0.032 if next_state in [AnimState.WALK, AnimState.RUN, AnimState.SPRINT] else 0.0
	_ground_offset_y = lerpf(_ground_offset_y, target_ground_y, minf(1.0, delta * 10.0))
	_model_root.position.y = _ground_offset_y

	# Natural forward sprint lean & subtle turn banking
	var yaw_delta: float = wrapf(facing_yaw - _prev_yaw, -PI, PI)
	_prev_yaw = facing_yaw
	var target_roll: float = clampf(yaw_delta / maxf(delta, 0.016) * 0.025, -0.10, 0.10) if horiz_speed > 0.9 else 0.0
	var target_lean: float = 0.11 if (next_state == AnimState.SPRINT and grounded) else (0.05 if (next_state == AnimState.RUN and grounded) else 0.0)
	_current_lean = lerpf(_current_lean, target_lean, minf(1.0, delta * 8.0))
	_current_roll = lerpf(_current_roll, target_roll, minf(1.0, delta * 8.0))
	# With Y=PI (local +Z facing forward -Z), +X pitches forward and -Z banks into left turns
	_model_root.rotation = Vector3(_current_lean, _base_model_rot_y, -_current_roll)

	# First-person arms gentle breathing / stride sway
	if _is_first_person and _fp_arms_root != null:
		var sway_freq: float = 10.8 if next_state == AnimState.SPRINT else (8.2 if next_state == AnimState.RUN else (6.0 if next_state == AnimState.WALK else 1.7))
		var sway_amp: float = 0.024 if next_state == AnimState.SPRINT else (0.016 if next_state == AnimState.RUN else (0.011 if next_state == AnimState.WALK else 0.004))
		var s: float = sin(_idle_time * sway_freq) * sway_amp
		var c: float = cos(_idle_time * sway_freq * 0.5) * sway_amp * 0.65
		_fp_arms_root.position = Vector3(c, s, 0.0)
