class_name VehicleRegistry
extends RefCounted

## AFTERLANE Phase 0 — Data-Driven Vehicle Registry
## Loads and validates VehicleDefinition resources from res://data/vehicles/.
## Keeps the existing production Charger R/T Classic as the default selectable vehicle
## without hardcoding vehicle assumptions or registering nonexistent future cars.

const DEFAULT_DATA_DIR: String = "res://data/vehicles"
const DEFAULT_VEHICLE_ID: String = "charger_rt_classic"
const DEFAULT_VEHICLE_PATH: String = "res://data/vehicles/charger_rt_classic.tres"

var _definitions: Dictionary = {} # vehicle_id: String -> VehicleDefinition
var _order: Array[String] = []
var _validation_errors: PackedStringArray = PackedStringArray()

func clear() -> void:
	_definitions.clear()
	_order.clear()
	_validation_errors = PackedStringArray()

func load_default_catalog(data_dir: String = DEFAULT_DATA_DIR) -> int:
	clear()
	var dir := DirAccess.open(data_dir)
	var seen_names: Dictionary = {}
	var file_names: PackedStringArray = PackedStringArray()
	if dir == null:
		_validation_errors.append("Cannot open vehicle catalog directory: " + data_dir)
	else:
		dir.list_dir_begin()
		while true:
			var fname: String = dir.get_next()
			if fname.is_empty():
				break
			if dir.current_is_dir():
				continue
			# Exported Android PCKs remap .tres/.res files to .remap entries.
			var clean_name: String = fname.trim_suffix(".remap")
			if (clean_name.ends_with(".tres") or clean_name.ends_with(".res")) and not seen_names.has(clean_name):
				seen_names[clean_name] = true
				file_names.append(clean_name)
		dir.list_dir_end()
		file_names.sort()

	var loaded_count: int = 0
	for fname in file_names:
		var full_path: String = data_dir.path_join(fname)
		var res: Resource = ResourceLoader.load(full_path)
		if res == null or not (res is VehicleDefinition):
			_validation_errors.append("Skipping non-VehicleDefinition resource: " + full_path)
			continue
		if register_definition(res as VehicleDefinition, full_path):
			loaded_count += 1

	# Explicit export-safe fallback so the default vehicle still spawns if directory enumeration fails.
	if _order.is_empty() and data_dir == DEFAULT_DATA_DIR and ResourceLoader.exists(DEFAULT_VEHICLE_PATH):
		var fallback_res: Resource = ResourceLoader.load(DEFAULT_VEHICLE_PATH)
		if fallback_res is VehicleDefinition:
			if register_definition(fallback_res as VehicleDefinition, DEFAULT_VEHICLE_PATH):
				loaded_count += 1
				_validation_errors.append("Loaded default vehicle via explicit fallback: " + DEFAULT_VEHICLE_PATH)
	return loaded_count

func register_definition(defn: VehicleDefinition, source_label: String = "") -> bool:
	if defn == null:
		_validation_errors.append("Attempted to register null VehicleDefinition (%s)." % source_label)
		return false

	var errs: PackedStringArray = defn.validate()
	if not errs.is_empty():
		for e in errs:
			_validation_errors.append("[%s] %s" % [source_label if not source_label.is_empty() else defn.vehicle_id, e])
		return false

	var vid: String = defn.vehicle_id.strip_edges()
	if _definitions.has(vid):
		_validation_errors.append("Duplicate vehicle_id '%s' rejected (%s)." % [vid, source_label])
		return false

	_definitions[vid] = defn
	_order.append(vid)
	return true

func has_vehicle(vid: String) -> bool:
	return _definitions.has(vid.strip_edges())

func get_vehicle(vid: String) -> VehicleDefinition:
	var clean_id: String = vid.strip_edges()
	if not _definitions.has(clean_id):
		return null
	return _definitions[clean_id] as VehicleDefinition

func get_default_vehicle() -> VehicleDefinition:
	if _definitions.has(DEFAULT_VEHICLE_ID):
		return _definitions[DEFAULT_VEHICLE_ID] as VehicleDefinition
	if not _order.is_empty():
		return _definitions[_order[0]] as VehicleDefinition
	return null

func get_ids() -> Array[String]:
	return _order.duplicate()

func get_all() -> Array[VehicleDefinition]:
	var out: Array[VehicleDefinition] = []
	for vid in _order:
		out.append(_definitions[vid] as VehicleDefinition)
	return out

func get_validation_errors() -> PackedStringArray:
	return _validation_errors.duplicate()

func is_valid() -> bool:
	return _validation_errors.is_empty() and not _order.is_empty()
