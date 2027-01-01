class_name VehicleCustomization
extends RefCounted

## AFTERLANE Phase 7 — Modular Persistent Vehicle Customization State
## Stores per-vehicle visual customization locally to:
##   user://afterlane_vehicle_customization.json
##
## IMPORTANT: Visual-only state. NEVER alters authoritative vehicle physics.

const SAVE_PATH: String = "user://afterlane_vehicle_customization.json"
const SAVE_VERSION: int = 1
const MAX_PLATE_LEN: int = 8

const PAINT_PRESETS: Array[Dictionary] = [
	{"id": "jet_black", "name": "Jet Black", "color": Color(0.055, 0.058, 0.065), "metallic": 0.78, "roughness": 0.14},
	{"id": "emerald_green", "name": "Forest Emerald", "color": Color(0.09, 0.44, 0.18), "metallic": 0.68, "roughness": 0.18},
	{"id": "cobalt_blue", "name": "Cobalt Blue", "color": Color(0.11, 0.34, 0.68), "metallic": 0.72, "roughness": 0.16},
	{"id": "crimson_red", "name": "Crimson Red", "color": Color(0.70, 0.09, 0.08), "metallic": 0.64, "roughness": 0.18},
	{"id": "silver_bullet", "name": "Silver Bullet", "color": Color(0.74, 0.77, 0.80), "metallic": 0.86, "roughness": 0.16},
	{"id": "amber_gold", "name": "Sunburst Gold", "color": Color(0.84, 0.56, 0.10), "metallic": 0.74, "roughness": 0.18},
	{"id": "pearl_white", "name": "Pearl White", "color": Color(0.90, 0.91, 0.90), "metallic": 0.42, "roughness": 0.20}
]

const WHEEL_STYLES: Array[Dictionary] = [
	{"id": "classic_5spoke", "name": "5-Spoke Deep Dish"},
	{"id": "satin_torque", "name": "Satin Torque"},
	{"id": "brushed_alloy", "name": "Brushed Alloy"}
]

const RIM_COLORS: Array[Dictionary] = [
	{"id": "chrome", "name": "Chrome"},
	{"id": "satin_black", "name": "Satin Black"},
	{"id": "gunmetal", "name": "Gunmetal"},
	{"id": "bronze", "name": "Bronze"},
	{"id": "gold", "name": "Gold"}
]

const WINDOW_TINTS: Array[Dictionary] = [
	{"id": "clear", "name": "Clear Glass"},
	{"id": "light_smoke", "name": "Light Smoke"},
	{"id": "dark_tint", "name": "Dark Tint"},
	{"id": "limo", "name": "Limo 5%"}
]

const HEADLIGHT_STYLES: Array[Dictionary] = [
	{"id": "halogen_warm", "name": "Halogen Warm"},
	{"id": "oem_white", "name": "OEM White"},
	{"id": "hid_ice", "name": "Ice HID"}
]

const PLATE_THEMES: Array[Dictionary] = [
	{"id": "classic_cream", "name": "Classic Cream"},
	{"id": "modern_white", "name": "Modern White"},
	{"id": "midnight_black", "name": "Midnight Black"},
	{"id": "emerald_plate", "name": "Afterlane Green"}
]

const ACCESSORY_DEFS: Array[Dictionary] = [
	{"id": "racing_stripes", "name": "Racing Stripes", "default": true},
	{"id": "rear_louvers", "name": "Rear Louvers", "default": false},
	{"id": "hood_pins", "name": "Hood Pins", "default": false},
	{"id": "front_splitter", "name": "Front Splitter", "default": false}
]

var vehicle_id: String = "charger_rt_classic"
var paint_id: String = "jet_black"
var wheel_style_id: String = "classic_5spoke"
var rim_color_id: String = "chrome"
var window_tint_id: String = "light_smoke"
var headlight_style_id: String = "halogen_warm"
var plate_text: String = "AFTRLN"
var plate_theme_id: String = "classic_cream"
var accessories: Dictionary = {
	"racing_stripes": true,
	"rear_louvers": false,
	"hood_pins": false,
	"front_splitter": false
}

func reset_defaults() -> void:
	paint_id = "jet_black"
	wheel_style_id = "classic_5spoke"
	rim_color_id = "chrome"
	window_tint_id = "light_smoke"
	headlight_style_id = "halogen_warm"
	plate_text = "AFTRLN"
	plate_theme_id = "classic_cream"
	accessories = {
		"racing_stripes": true,
		"rear_louvers": false,
		"hood_pins": false,
		"front_splitter": false
	}

func clone() -> VehicleCustomization:
	var c := VehicleCustomization.new()
	c.vehicle_id = vehicle_id
	c.paint_id = paint_id
	c.wheel_style_id = wheel_style_id
	c.rim_color_id = rim_color_id
	c.window_tint_id = window_tint_id
	c.headlight_style_id = headlight_style_id
	c.plate_text = plate_text
	c.plate_theme_id = plate_theme_id
	c.accessories = accessories.duplicate(true)
	return c

func get_paint_preset(defn: VehicleDefinition = null) -> Dictionary:
	# Prefer VehicleDefinition paint_presets if matching ID exists, else shared catalog
	if defn != null:
		for raw_p in defn.paint_presets:
			if raw_p is Dictionary and str(raw_p.get("id", "")) == paint_id:
				return raw_p
	for p in PAINT_PRESETS:
		if str(p["id"]) == paint_id:
			return p
	return PAINT_PRESETS[0]

static func get_available_paints(defn: VehicleDefinition = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	if defn != null:
		for raw_p in defn.paint_presets:
			if raw_p is Dictionary and raw_p.has("id") and raw_p.has("color"):
				var pid: String = str(raw_p["id"])
				if not seen.has(pid):
					seen[pid] = true
					out.append(raw_p)
	for p in PAINT_PRESETS:
		var pid2: String = str(p["id"])
		if not seen.has(pid2):
			seen[pid2] = true
			out.append(p)
	return out

static func sanitize_plate_text(raw: String) -> String:
	var up: String = raw.to_upper().strip_edges()
	var buf: String = ""
	for i in range(up.length()):
		var ch: String = up.substr(i, 1)
		var code: int = ch.unicode_at(0)
		var is_alnum: bool = (code >= 48 and code <= 57) or (code >= 65 and code <= 90)
		if is_alnum or ch == "-" or ch == " ":
			buf += ch
			if buf.length() >= MAX_PLATE_LEN:
				break
	buf = buf.strip_edges()
	return "AFTRLN" if buf.is_empty() else buf

static func _validate_id(raw: String, list: Array[Dictionary], fallback: String) -> String:
	for item in list:
		if str(item["id"]) == raw:
			return raw
	return fallback

func sanitize() -> void:
	paint_id = _validate_id(paint_id, PAINT_PRESETS, "jet_black")
	wheel_style_id = _validate_id(wheel_style_id, WHEEL_STYLES, "classic_5spoke")
	rim_color_id = _validate_id(rim_color_id, RIM_COLORS, "chrome")
	window_tint_id = _validate_id(window_tint_id, WINDOW_TINTS, "light_smoke")
	headlight_style_id = _validate_id(headlight_style_id, HEADLIGHT_STYLES, "halogen_warm")
	plate_theme_id = _validate_id(plate_theme_id, PLATE_THEMES, "classic_cream")
	plate_text = sanitize_plate_text(plate_text)
	for adef in ACCESSORY_DEFS:
		var aid: String = str(adef["id"])
		if not accessories.has(aid):
			accessories[aid] = bool(adef["default"])
		else:
			accessories[aid] = bool(accessories[aid])

func is_accessory_enabled(acc_id: String) -> bool:
	return bool(accessories.get(acc_id, false))

func set_accessory_enabled(acc_id: String, enabled: bool) -> void:
	accessories[acc_id] = enabled

func to_dict() -> Dictionary:
	return {
		"paint_id": paint_id,
		"wheel_style_id": wheel_style_id,
		"rim_color_id": rim_color_id,
		"window_tint_id": window_tint_id,
		"headlight_style_id": headlight_style_id,
		"plate_text": sanitize_plate_text(plate_text),
		"plate_theme_id": plate_theme_id,
		"accessories": accessories.duplicate(true)
	}

func from_dict(d: Dictionary) -> void:
	if d.is_empty():
		return
	paint_id = str(d.get("paint_id", paint_id))
	wheel_style_id = str(d.get("wheel_style_id", wheel_style_id))
	rim_color_id = str(d.get("rim_color_id", rim_color_id))
	window_tint_id = str(d.get("window_tint_id", window_tint_id))
	headlight_style_id = str(d.get("headlight_style_id", headlight_style_id))
	plate_text = str(d.get("plate_text", plate_text))
	plate_theme_id = str(d.get("plate_theme_id", plate_theme_id))
	var acc_in: Variant = d.get("accessories", {})
	if acc_in is Dictionary:
		for k in (acc_in as Dictionary).keys():
			accessories[str(k)] = bool((acc_in as Dictionary)[k])
	sanitize()

static func load_for_vehicle(v_id: String) -> VehicleCustomization:
	var cfg := VehicleCustomization.new()
	cfg.vehicle_id = v_id.strip_edges() if not v_id.strip_edges().is_empty() else "charger_rt_classic"
	var root_data: Dictionary = _read_all_file()
	var vehicles: Variant = root_data.get("vehicles", {})
	if vehicles is Dictionary and (vehicles as Dictionary).has(cfg.vehicle_id):
		var entry: Variant = (vehicles as Dictionary)[cfg.vehicle_id]
		if entry is Dictionary:
			cfg.from_dict(entry as Dictionary)
	cfg.sanitize()
	return cfg

func save() -> bool:
	sanitize()
	var root_data: Dictionary = _read_all_file()
	root_data["version"] = SAVE_VERSION
	var vehicles: Dictionary = {}
	if root_data.has("vehicles") and root_data["vehicles"] is Dictionary:
		vehicles = (root_data["vehicles"] as Dictionary).duplicate(true)
	vehicles[vehicle_id] = to_dict()
	root_data["vehicles"] = vehicles

	var fa := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if fa == null:
		push_warning("VehicleCustomization: Failed to open '%s' for writing." % SAVE_PATH)
		return false
	fa.store_string(JSON.stringify(root_data, "\t"))
	fa.close()
	return true

static func _read_all_file() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {"version": SAVE_VERSION, "vehicles": {}}
	var fa := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if fa == null:
		return {"version": SAVE_VERSION, "vehicles": {}}
	var raw: String = fa.get_as_text()
	fa.close()
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {"version": SAVE_VERSION, "vehicles": {}}
