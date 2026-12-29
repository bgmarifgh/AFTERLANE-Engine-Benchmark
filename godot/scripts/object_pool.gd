class_name ObjectPool
extends Node

## AFTERLANE — Pre-allocated Pool for FX Puffs & 3D One-Shot Audio Emitters
## Eliminates runtime instantiate()/queue_free() churn on mobile (Redmi Note 7 Pro).

var _puffs: Array[Dictionary] = []
var _audio_players: Array[AudioStreamPlayer3D] = []
var _puff_cursor: int = 0
var _audio_cursor: int = 0
var _puff_mat: StandardMaterial3D
var _puff_mesh: QuadMesh

func setup(parent: Node3D, puff_count: int = 16, audio_count: int = 6) -> void:
	_clear_pools()
	_puff_mat = StandardMaterial3D.new()
	_puff_mat.albedo_color = Color(0.76, 0.72, 0.66, 0.34)
	_puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_puff_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_puff_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_puff_mat.vertex_color_use_as_albedo = false

	_puff_mesh = QuadMesh.new()
	_puff_mesh.size = Vector2(0.85, 0.85)

	for i in range(maxi(0, puff_count)):
		var mi := MeshInstance3D.new()
		mi.name = "PoolPuff_%d" % i
		mi.mesh = _puff_mesh
		mi.material_override = _puff_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		parent.add_child(mi)
		_puffs.append({
			"node": mi,
			"active": false,
			"age": 0.0,
			"life": 0.5,
			"vel": Vector3.ZERO,
			"s0": 0.4,
			"s1": 1.4
		})

	for j in range(maxi(0, audio_count)):
		var ap := AudioStreamPlayer3D.new()
		ap.name = "PoolAudio3D_%d" % j
		ap.unit_size = 6.0
		ap.max_distance = 36.0
		ap.bus = "Master"
		parent.add_child(ap)
		_audio_players.append(ap)

func _clear_pools() -> void:
	for p in _puffs:
		var n: Node = p.get("node", null) as Node
		if is_instance_valid(n):
			n.queue_free()
	_puffs.clear()
	for ap in _audio_players:
		if is_instance_valid(ap):
			ap.queue_free()
	_audio_players.clear()
	_puff_cursor = 0
	_audio_cursor = 0

func spawn_puff(world_pos: Vector3, vel: Vector3, lifetime: float = 0.52, start_scale: float = 0.45, end_scale: float = 1.55) -> void:
	if _puffs.is_empty():
		return
	var entry: Dictionary = _puffs[_puff_cursor]
	_puff_cursor = (_puff_cursor + 1) % _puffs.size()
	var mi: MeshInstance3D = entry["node"] as MeshInstance3D
	if not is_instance_valid(mi):
		return
	mi.global_position = world_pos
	mi.scale = Vector3.ONE * start_scale
	mi.visible = true
	entry["active"] = true
	entry["age"] = 0.0
	entry["life"] = maxf(lifetime, 0.08)
	entry["vel"] = vel
	entry["s0"] = start_scale
	entry["s1"] = end_scale

func play_one_shot_3d(world_pos: Vector3, stream: AudioStream, volume_db: float = -6.0, pitch: float = 1.0, max_dist: float = 36.0, bus_name: String = "Master") -> bool:
	if _audio_players.is_empty() or stream == null:
		return false
	# Prefer an idle emitter first; fall back to round-robin recycle if all busy.
	var chosen: AudioStreamPlayer3D = null
	for k in range(_audio_players.size()):
		var idx: int = (_audio_cursor + k) % _audio_players.size()
		var cand: AudioStreamPlayer3D = _audio_players[idx]
		if is_instance_valid(cand) and not cand.playing:
			chosen = cand
			_audio_cursor = (idx + 1) % _audio_players.size()
			break
	if chosen == null:
		chosen = _audio_players[_audio_cursor]
		_audio_cursor = (_audio_cursor + 1) % _audio_players.size()
	if not is_instance_valid(chosen):
		return false
	chosen.global_position = world_pos
	chosen.stream = stream
	chosen.volume_db = volume_db
	chosen.pitch_scale = clampf(pitch, 0.4, 2.4)
	chosen.max_distance = max_dist
	chosen.bus = bus_name if AudioServer.get_bus_index(bus_name) >= 0 else "Master"
	chosen.play()
	return true

func step(delta: float) -> void:
	var dt: float = minf(delta, 0.08)
	for entry in _puffs:
		if not bool(entry["active"]):
			continue
		var mi: MeshInstance3D = entry["node"] as MeshInstance3D
		if not is_instance_valid(mi):
			entry["active"] = false
			continue
		var age: float = float(entry["age"]) + dt
		var life: float = float(entry["life"])
		if age >= life:
			entry["active"] = false
			mi.visible = false
			continue
		entry["age"] = age
		var t: float = age / life
		mi.global_position += (entry["vel"] as Vector3) * dt * (1.0 - t * 0.45)
		var sc: float = lerpf(float(entry["s0"]), float(entry["s1"]), t)
		mi.scale = Vector3.ONE * sc

func get_active_audio_count() -> int:
	var n: int = 0
	for ap in _audio_players:
		if is_instance_valid(ap) and ap.playing:
			n += 1
	return n

func get_stats() -> Dictionary:
	var active_puffs: int = 0
	for e in _puffs:
		if bool(e["active"]):
			active_puffs += 1
	return {
		"puff_pool_size": _puffs.size(),
		"active_puffs": active_puffs,
		"audio_pool_size": _audio_players.size(),
		"active_audio": get_active_audio_count()
	}
