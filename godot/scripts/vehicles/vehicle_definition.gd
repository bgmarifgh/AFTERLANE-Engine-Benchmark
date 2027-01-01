class_name VehicleDefinition
extends Resource

## AFTERLANE Phase 0 — Data-Driven Vehicle Configuration Resource
## Describes vehicle identity, target scene/script, tuning parameters, and visual presets.
## NOTE: Descriptive configuration ONLY — does NOT replace or duplicate vehicle physics.

enum VehicleClass {
	MUSCLE = 0,
	TUNER = 1,
	SPORTS = 2,
	GT = 3,
	OFFROAD = 4,
	UTILITY = 5
}

enum Drivetrain {
	RWD = 0,
	FWD = 1,
	AWD = 2
}

@export_group("Identity")
@export var vehicle_id: String = ""
@export var display_name: String = ""
@export var vehicle_class: VehicleClass = VehicleClass.MUSCLE
@export_file("*.tscn") var vehicle_scene_path: String = ""
@export_file("*.gd") var vehicle_script_path: String = ""

@export_group("Performance Tuning")
@export var max_speed_asphalt_ms: float = 24.5
@export var max_speed_gravel_ms: float = 17.8
@export var max_speed_grass_ms: float = 13.8
@export var max_reverse_speed_ms: float = 7.4
@export var accel_rate: float = 10.6
@export var brake_rate: float = 15.0
@export var handbrake_rate: float = 18.5
@export var reverse_accel: float = 5.8

@export_group("Steering & Drivetrain")
@export var steer_low_rad: float = 0.56
@export var steer_high_rad: float = 0.16
@export var drivetrain: Drivetrain = Drivetrain.RWD
@export var gear_ratios: PackedFloat32Array = PackedFloat32Array()

@export_group("Surface Grip & Drift")
@export var asphalt_grip: float = 8.8
@export var wet_grip: float = 7.48
@export var gravel_grip: float = 5.8
@export var grass_grip: float = 4.6
@export var drift_handbrake_grip_mul: float = 0.36
@export var drift_stability: float = 1.0

@export_group("Visual Model Pipeline")
@export_file("*.glb", "*.gltf", "*.tscn") var visual_model_path: String = ""
@export var model_scale: float = 1.0
@export var model_yaw_offset_deg: float = 0.0
@export var model_y_offset_m: float = 0.0
@export var supported_accessories: PackedStringArray = PackedStringArray()

@export_group("Visual Presets")
@export var paint_presets: Array[Dictionary] = []
@export var rim_presets: Array[Dictionary] = []
@export var ride_height_offset_m: float = 0.0

func has_valid_target() -> bool:
	var has_scene: bool = not vehicle_scene_path.strip_edges().is_empty()
	var has_script: bool = not vehicle_script_path.strip_edges().is_empty()
	if not has_scene and not has_script:
		return false
	if has_scene and not ResourceLoader.exists(vehicle_scene_path) and not FileAccess.file_exists(vehicle_scene_path):
		return false
	if has_script and not ResourceLoader.exists(vehicle_script_path) and not FileAccess.file_exists(vehicle_script_path):
		return false
	return true

func has_external_visual_model() -> bool:
	var p: String = visual_model_path.strip_edges()
	if p.is_empty():
		return false
	return ResourceLoader.exists(p) or FileAccess.file_exists(p)

func validate() -> PackedStringArray:
	var errors: PackedStringArray = PackedStringArray()
	var clean_id: String = vehicle_id.strip_edges()
	if clean_id.is_empty():
		errors.append("vehicle_id is empty.")
	elif clean_id.contains(" ") or clean_id != clean_id.to_lower():
		errors.append("vehicle_id must be lowercase snake_case without spaces: '%s'." % vehicle_id)
	if display_name.strip_edges().is_empty():
		errors.append("display_name is empty for vehicle '%s'." % clean_id)
	if not has_valid_target():
		errors.append("Vehicle '%s' has no valid existing vehicle_scene_path or vehicle_script_path." % clean_id)
	if not visual_model_path.strip_edges().is_empty() and not has_external_visual_model():
		errors.append("Vehicle '%s' visual_model_path does not exist: '%s'." % [clean_id, visual_model_path])
	if model_scale <= 0.0:
		errors.append("model_scale must be > 0 for '%s'." % clean_id)
	if max_speed_asphalt_ms <= 0.0:
		errors.append("max_speed_asphalt_ms must be > 0 for '%s'." % clean_id)
	if accel_rate <= 0.0 or brake_rate <= 0.0:
		errors.append("accel_rate and brake_rate must be > 0 for '%s'." % clean_id)
	if steer_low_rad <= 0.0 or steer_high_rad <= 0.0:
		errors.append("steer_low_rad and steer_high_rad must be > 0 for '%s'." % clean_id)
	if gear_ratios.is_empty():
		errors.append("gear_ratios is empty for '%s'." % clean_id)
	if asphalt_grip <= 0.0 or wet_grip <= 0.0 or gravel_grip <= 0.0 or grass_grip <= 0.0:
		errors.append("Surface grip values must all be > 0 for '%s'." % clean_id)
	if drift_handbrake_grip_mul <= 0.0 or drift_handbrake_grip_mul > 1.0:
		errors.append("drift_handbrake_grip_mul must be in (0.0, 1.0] for '%s'." % clean_id)
	return errors

func get_drivetrain_label() -> String:
	match drivetrain:
		Drivetrain.FWD: return "FWD"
		Drivetrain.AWD: return "AWD"
		_: return "RWD"

func get_class_label() -> String:
	match vehicle_class:
		VehicleClass.TUNER: return "Tuner"
		VehicleClass.SPORTS: return "Sports"
		VehicleClass.GT: return "GT"
		VehicleClass.OFFROAD: return "Offroad"
		VehicleClass.UTILITY: return "Utility"
		_: return "Muscle"
