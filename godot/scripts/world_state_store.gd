class_name WorldStateStore
extends RefCounted

## AFTERLANE E6 — Deterministic Persistent World State Store
## Keyed by deterministic sector ID ("sec_%d_%d"). Unloading a sector NEVER destroys
## important gameplay state: visited flags, felled/changed trees, environmental object
## states, interaction states, vehicle global state, and a schema-ready array for
## future player-built structures (NO building construction mechanic in E6).

const SCHEMA_VERSION: int = 1
const DEFAULT_SAVE_PATH: String = "user://afterlane_world_state.json"

var _sectors: Dictionary = {} # sector_id: String -> Dictionary
var _vehicle_state: Dictionary = {
	"pos_x": WorldLayout.CAR_SPAWN_X,
	"pos_z": WorldLayout.CAR_SPAWN_Z,
	"yaw": WorldLayout.CAR_SPAWN_YAW,
	"headlights_on": false,
	"surface": "asphalt"
}
var _dirty: bool = false

func _ensure_sector(sid: String) -> Dictionary:
	if not _sectors.has(sid):
		_sectors[sid] = {
			"visited": false,
			"trees_state": {},       # tree_id: String -> "intact" | "felled" | custom state
			"objects_state": {},     # obj_id: String -> String | Dictionary
			"interactions": {},      # interaction_id: String -> bool | String
			"structures": []         # Schema-ready placeholder for future player-built structures (unused in E6)
		}
	return _sectors[sid] as Dictionary

func mark_visited(sid: String) -> void:
	var rec: Dictionary = _ensure_sector(sid)
	if not bool(rec["visited"]):
		rec["visited"] = true
		_dirty = true

func is_visited(sid: String) -> bool:
	if not _sectors.has(sid):
		return false
	return bool((_sectors[sid] as Dictionary).get("visited", false))

func get_visited_sector_ids() -> Array[String]:
	var out: Array[String] = []
	for sid in _sectors.keys():
		if bool((_sectors[sid] as Dictionary).get("visited", false)):
			out.append(str(sid))
	return out

func set_tree_state(sid: String, tree_id: String, state: String) -> void:
	var rec: Dictionary = _ensure_sector(sid)
	var ts: Dictionary = rec["trees_state"]
	ts[tree_id] = state
	_dirty = true

func get_tree_state(sid: String, tree_id: String, default_state: String = "intact") -> String:
	if not _sectors.has(sid):
		return default_state
	var ts: Dictionary = (_sectors[sid] as Dictionary).get("trees_state", {})
	return str(ts.get(tree_id, default_state))

func get_sector_trees_state(sid: String) -> Dictionary:
	if not _sectors.has(sid):
		return {}
	return (_sectors[sid] as Dictionary).get("trees_state", {})

func set_object_state(sid: String, obj_id: String, state_val: Variant) -> void:
	var rec: Dictionary = _ensure_sector(sid)
	var os_dict: Dictionary = rec["objects_state"]
	os_dict[obj_id] = state_val
	_dirty = true

func get_object_state(sid: String, obj_id: String, default_val: Variant = null) -> Variant:
	if not _sectors.has(sid):
		return default_val
	var os_dict: Dictionary = (_sectors[sid] as Dictionary).get("objects_state", {})
	return os_dict.get(obj_id, default_val)

func set_interaction(sid: String, key: String, val: Variant) -> void:
	var rec: Dictionary = _ensure_sector(sid)
	var idict: Dictionary = rec["interactions"]
	idict[key] = val
	_dirty = true

func get_interaction(sid: String, key: String, default_val: Variant = false) -> Variant:
	if not _sectors.has(sid):
		return default_val
	var idict: Dictionary = (_sectors[sid] as Dictionary).get("interactions", {})
	return idict.get(key, default_val)

func get_structures(sid: String) -> Array:
	## Future-ready hook returning stored structure entries for this sector (empty in E6).
	if not _sectors.has(sid):
		return []
	return (_sectors[sid] as Dictionary).get("structures", [])

func update_vehicle_state(pos_x: float, pos_z: float, yaw: float, headlights_on: bool, surface: String) -> void:
	_vehicle_state["pos_x"] = pos_x
	_vehicle_state["pos_z"] = pos_z
	_vehicle_state["yaw"] = yaw
	_vehicle_state["headlights_on"] = headlights_on
	_vehicle_state["surface"] = surface
	_dirty = true

func get_vehicle_state() -> Dictionary:
	return _vehicle_state.duplicate()

func get_persisted_sector_count() -> int:
	return _sectors.size()

func get_visited_count() -> int:
	var count: int = 0
	for sid in _sectors.keys():
		if bool((_sectors[sid] as Dictionary).get("visited", false)):
			count += 1
	return count

func export_summary() -> Dictionary:
	var felled_trees: int = 0
	var interactions_saved: int = 0
	var structures_saved: int = 0
	for sid in _sectors.keys():
		var rec: Dictionary = _sectors[sid]
		var ts: Dictionary = rec.get("trees_state", {})
		for tid in ts.keys():
			if str(ts[tid]) != "intact":
				felled_trees += 1
		interactions_saved += (rec.get("interactions", {}) as Dictionary).size()
		structures_saved += (rec.get("structures", []) as Array).size()
	return {
		"schema_version": SCHEMA_VERSION,
		"persisted_sectors": _sectors.size(),
		"visited_sectors": get_visited_count(),
		"modified_trees": felled_trees,
		"saved_interactions": interactions_saved,
		"saved_structures_schema": structures_saved,
		"vehicle_pos": [float(_vehicle_state["pos_x"]), float(_vehicle_state["pos_z"])],
		"dirty": _dirty
	}

func save_to_disk(path: String = DEFAULT_SAVE_PATH) -> bool:
	var payload := {
		"schema_version": SCHEMA_VERSION,
		"world_seed": WorldLayout.WORLD_SEED,
		"sector_size": WorldLayout.TARGET_SECTOR_SIZE,
		"vehicle": _vehicle_state,
		"sectors": _sectors,
		"saved_unix": Time.get_unix_time_from_system()
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload))
	f.close()
	_dirty = false
	return true

func load_from_disk(path: String = DEFAULT_SAVE_PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var txt: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return false
	var data: Dictionary = parsed as Dictionary
	if int(data.get("world_seed", -1)) != WorldLayout.WORLD_SEED:
		return false
	var veh: Variant = data.get("vehicle", null)
	if veh is Dictionary:
		_vehicle_state = (veh as Dictionary).duplicate()
	var secs: Variant = data.get("sectors", null)
	if secs is Dictionary:
		_sectors = (secs as Dictionary).duplicate(true)
	_dirty = false
	return true
