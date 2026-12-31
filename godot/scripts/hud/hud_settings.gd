class_name HUDSettings
extends RefCounted

## AFTERLANE Phase 1 — Persistent Racing HUD & Driving Preferences
## Saves locally to user://afterlane_hud_settings.json (JSON, atomic-safe write).

const SAVE_PATH: String = "user://afterlane_hud_settings.json"

enum Handedness {
	RIGHT_HANDED = 0, # Steering left, pedals right
	LEFT_HANDED = 1   # Steering right, pedals left
}

enum LayoutPreset {
	STANDARD = 0,
	COMPACT = 1,
	PRO_TELEMETRY = 2
}

const PRESET_LABELS: Array[String] = ["Standard", "Compact", "Pro Telemetry"]
const HANDEDNESS_LABELS: Array[String] = ["Right-Hand", "Left-Hand"]

signal settings_changed()

var hud_scale: float = 1.0          # [0.75, 1.30]
var hud_opacity: float = 0.88       # [0.35, 1.00]
var handedness: int = Handedness.RIGHT_HANDED
var layout_preset: int = LayoutPreset.STANDARD
var use_mph: bool = false           # false = km/h (default), true = mph
var manual_transmission: bool = false
var driving_mode: int = VehicleController.DrivingMode.SPORT
var steer_sensitivity: float = 1.0  # [0.60, 1.50]
var show_compass: bool = true
var show_road_name: bool = true
var show_drivetrain: bool = true
var show_free_roam_drift: bool = false

# Per-widget drag offsets in logical UI pixels (used by Layout Edit mode)
var control_offsets: Dictionary = {
	"wheel": Vector2.ZERO,
	"pedals": Vector2.ZERO,
	"speedo": Vector2.ZERO,
	"minimap": Vector2.ZERO
}

func reset_defaults(save_immediately: bool = true) -> void:
	hud_scale = 1.0
	hud_opacity = 0.88
	handedness = Handedness.RIGHT_HANDED
	layout_preset = LayoutPreset.STANDARD
	use_mph = false
	manual_transmission = false
	driving_mode = VehicleController.DrivingMode.SPORT
	steer_sensitivity = 1.0
	show_compass = true
	show_road_name = true
	show_drivetrain = true
	show_free_roam_drift = false
	control_offsets = {
		"wheel": Vector2.ZERO,
		"pedals": Vector2.ZERO,
		"speedo": Vector2.ZERO,
		"minimap": Vector2.ZERO
	}
	if save_immediately:
		save()
	settings_changed.emit()

func reset_control_offsets() -> void:
	control_offsets = {
		"wheel": Vector2.ZERO,
		"pedals": Vector2.ZERO,
		"speedo": Vector2.ZERO,
		"minimap": Vector2.ZERO
	}
	save()
	settings_changed.emit()

func set_control_offset(key: String, offset: Vector2) -> void:
	control_offsets[key] = Vector2(clampf(offset.x, -420.0, 420.0), clampf(offset.y, -260.0, 260.0))

func get_control_offset(key: String) -> Vector2:
	if control_offsets.has(key) and control_offsets[key] is Vector2:
		return control_offsets[key] as Vector2
	return Vector2.ZERO

func notify_changed(save_now: bool = true) -> void:
	hud_scale = clampf(hud_scale, 0.75, 1.30)
	hud_opacity = clampf(hud_opacity, 0.35, 1.00)
	steer_sensitivity = clampf(steer_sensitivity, 0.60, 1.50)
	handedness = clampi(handedness, 0, 1)
	layout_preset = clampi(layout_preset, 0, PRESET_LABELS.size() - 1)
	driving_mode = clampi(driving_mode, 0, VehicleController.DRIVING_MODE_LABELS.size() - 1)
	if save_now:
		save()
	settings_changed.emit()

func get_preset_label() -> String:
	return PRESET_LABELS[clampi(layout_preset, 0, PRESET_LABELS.size() - 1)]

func get_handedness_label() -> String:
	return HANDEDNESS_LABELS[clampi(handedness, 0, 1)]

func to_dict() -> Dictionary:
	var off_dict: Dictionary = {}
	for k in ["wheel", "pedals", "speedo", "minimap"]:
		var v: Vector2 = get_control_offset(k)
		off_dict[k] = [v.x, v.y]
	return {
		"version": 1,
		"hud_scale": hud_scale,
		"hud_opacity": hud_opacity,
		"handedness": handedness,
		"layout_preset": layout_preset,
		"use_mph": use_mph,
		"manual_transmission": manual_transmission,
		"driving_mode": driving_mode,
		"steer_sensitivity": steer_sensitivity,
		"show_compass": show_compass,
		"show_road_name": show_road_name,
		"show_drivetrain": show_drivetrain,
		"show_free_roam_drift": show_free_roam_drift,
		"control_offsets": off_dict
	}

func save() -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict(), "\t"))
	f.close()
	return true

func load_settings() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var txt: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return false
	var d: Dictionary = parsed as Dictionary
	hud_scale = clampf(float(d.get("hud_scale", 1.0)), 0.75, 1.30)
	hud_opacity = clampf(float(d.get("hud_opacity", 0.88)), 0.35, 1.00)
	handedness = clampi(int(d.get("handedness", 0)), 0, 1)
	layout_preset = clampi(int(d.get("layout_preset", 0)), 0, PRESET_LABELS.size() - 1)
	use_mph = bool(d.get("use_mph", false))
	manual_transmission = bool(d.get("manual_transmission", false))
	driving_mode = clampi(int(d.get("driving_mode", 1)), 0, VehicleController.DRIVING_MODE_LABELS.size() - 1)
	steer_sensitivity = clampf(float(d.get("steer_sensitivity", 1.0)), 0.60, 1.50)
	show_compass = bool(d.get("show_compass", true))
	show_road_name = bool(d.get("show_road_name", true))
	show_drivetrain = bool(d.get("show_drivetrain", true))
	show_free_roam_drift = bool(d.get("show_free_roam_drift", false))
	var raw_offs: Variant = d.get("control_offsets", {})
	if raw_offs is Dictionary:
		var od: Dictionary = raw_offs as Dictionary
		for k in ["wheel", "pedals", "speedo", "minimap"]:
			var arr: Variant = od.get(k, [0.0, 0.0])
			if arr is Array and (arr as Array).size() == 2:
				var a: Array = arr as Array
				set_control_offset(k, Vector2(float(a[0]), float(a[1])))
	return true
