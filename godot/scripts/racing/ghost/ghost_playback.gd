class_name GhostPlayback
extends Node3D

## AFTERLANE Phase 4 — Visual-Only Translucent Ghost Replay Node
## Pure lightweight unlit mesh silhouette (NO collision, NO physics interaction,
## NO audio, NO lights, NO multiplayer identity). Hidden whenever inactive.

var _ghost_data: GhostData
var _is_playing: bool = false
var _sample_buf: PackedFloat32Array = PackedFloat32Array()
var _shell_root: Node3D

func _ready() -> void:
	name = "SoloGhostPlayback"
	_sample_buf.resize(8)
	_build_visual_shell()
	visible = false

func _build_visual_shell() -> void:
	_shell_root = Node3D.new()
	_shell_root.name = "GhostShell"
	add_child(_shell_root)

	var holo_mat := StandardMaterial3D.new()
	holo_mat.albedo_color = Color(0.24, 0.88, 1.0, 0.30)
	holo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	holo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	holo_mat.cull_mode = BaseMaterial3D.CULL_BACK
	holo_mat.no_depth_test = false

	# Low-poly Charger-proportioned silhouette (4 meshes, zero shadows, zero colliders)
	_add_box("Body", Vector3(1.94, 0.62, 4.92), Vector3(0.0, 0.62, 0.0), holo_mat)
	_add_box("Cabin", Vector3(1.56, 0.44, 2.15), Vector3(0.0, 1.12, 0.18), holo_mat)
	_add_box("NoseStrip", Vector3(1.88, 0.12, 0.14), Vector3(0.0, 0.68, -2.42), holo_mat)
	_add_box("TailStrip", Vector3(1.88, 0.12, 0.14), Vector3(0.0, 0.68, 2.42), holo_mat)

func _add_box(node_name: String, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shell_root.add_child(mi)

func load_ghost(data: GhostData) -> bool:
	if data == null or not data.validate():
		clear_ghost()
		return false
	_ghost_data = data
	return true

func has_ghost() -> bool:
	return _ghost_data != null and _ghost_data.get_sample_count() >= 2

func get_ghost_best_time() -> float:
	if _ghost_data == null:
		return -1.0
	return _ghost_data.best_time_sec

func start_playback() -> void:
	if not has_ghost():
		stop_playback()
		return
	_is_playing = true
	visible = true
	update_time(0.0)

func stop_playback() -> void:
	_is_playing = false
	visible = false

func clear_ghost() -> void:
	_ghost_data = null
	_is_playing = false
	visible = false

func update_time(elapsed_sec: float) -> void:
	if not _is_playing or _ghost_data == null:
		return
	if elapsed_sec > _ghost_data.get_duration_sec() + 0.5:
		visible = false
		return
	visible = true
	if _ghost_data.sample_at(elapsed_sec, _sample_buf):
		global_position = Vector3(_sample_buf[0], _sample_buf[1], _sample_buf[2])
		rotation = Vector3(_sample_buf[4], _sample_buf[3], _sample_buf[5])

func get_delta_at_position(player_pos: Vector3, elapsed_sec: float) -> float:
	## Lightweight approximate time delta vs ghost at current run time (negative = ahead).
	if _ghost_data == null or elapsed_sec <= 0.5:
		return 0.0
	var dur: float = _ghost_data.get_duration_sec()
	if not _ghost_data.sample_at(minf(elapsed_sec, dur), _sample_buf):
		return 0.0
	var g_pos := Vector3(_sample_buf[0], _sample_buf[1], _sample_buf[2])
	var g_spd: float = maxf(_sample_buf[6], 8.0)
	var g_fwd := Vector3(-sin(_sample_buf[3]), 0.0, -cos(_sample_buf[3]))
	var along: float = (player_pos - g_pos).dot(g_fwd)
	return -along / g_spd
