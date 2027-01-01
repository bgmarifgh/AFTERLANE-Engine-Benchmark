class_name VehicleMaterialLibrary
extends RefCounted

## AFTERLANE Phase 7 — Automotive Material Library (gl_compatibility / Adreno 612 Safe)
## Centralizes realistic metallic clearcoat paint, tinted automotive glass, matte rubber
## tires, metal rim finishes, headlight color temperatures, taillight emission, cabin
## leather, and lightweight dynamic license plate textures (128x48 RGBA8).
## Reuses cached material instances to minimize draw-call/state churn on Android 10.

const PLATE_W: int = 128
const PLATE_H: int = 48

# Compact 3x5 bitmap font glyphs for crisp low-memory license plates (no font resource load)
const GLYPHS_3X5: Dictionary = {
	"A": ["010", "101", "111", "101", "101"],
	"B": ["110", "101", "110", "101", "110"],
	"C": ["011", "100", "100", "100", "011"],
	"D": ["110", "101", "101", "101", "110"],
	"E": ["111", "100", "110", "100", "111"],
	"F": ["111", "100", "110", "100", "100"],
	"G": ["011", "100", "101", "101", "011"],
	"H": ["101", "101", "111", "101", "101"],
	"I": ["111", "010", "010", "010", "111"],
	"J": ["001", "001", "001", "101", "010"],
	"K": ["101", "101", "110", "101", "101"],
	"L": ["100", "100", "100", "100", "111"],
	"M": ["101", "111", "111", "101", "101"],
	"N": ["110", "101", "101", "101", "101"],
	"O": ["010", "101", "101", "101", "010"],
	"P": ["110", "101", "110", "100", "100"],
	"Q": ["010", "101", "101", "111", "011"],
	"R": ["110", "101", "110", "101", "101"],
	"S": ["011", "100", "010", "001", "110"],
	"T": ["111", "010", "010", "010", "010"],
	"U": ["101", "101", "101", "101", "111"],
	"V": ["101", "101", "101", "101", "010"],
	"W": ["101", "101", "111", "111", "101"],
	"X": ["101", "101", "010", "101", "101"],
	"Y": ["101", "101", "010", "010", "010"],
	"Z": ["111", "001", "010", "100", "111"],
	"0": ["111", "101", "101", "101", "111"],
	"1": ["010", "110", "010", "010", "111"],
	"2": ["110", "001", "010", "100", "111"],
	"3": ["110", "001", "010", "001", "110"],
	"4": ["101", "101", "111", "001", "001"],
	"5": ["111", "100", "110", "001", "110"],
	"6": ["011", "100", "111", "101", "111"],
	"7": ["111", "001", "010", "010", "010"],
	"8": ["111", "101", "111", "101", "111"],
	"9": ["111", "101", "111", "001", "110"],
	"-": ["000", "000", "111", "000", "000"],
	" ": ["000", "000", "000", "000", "000"]
}

static func apply_paint(
	mat: StandardMaterial3D,
	base_color: Color,
	metallic: float,
	roughness: float,
	wetness: float = 0.0
) -> void:
	if mat == null:
		return
	var w: float = clampf(wetness, 0.0, 1.0)
	var dim: float = lerpf(1.0, 0.80, w)
	mat.albedo_color = Color(base_color.r * dim, base_color.g * dim, base_color.b * dim, 1.0)
	mat.metallic = clampf(metallic, 0.0, 1.0)
	mat.roughness = lerpf(clampf(roughness, 0.06, 0.90), 0.06, w)
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	mat.clearcoat_enabled = true
	mat.clearcoat = lerpf(0.88, 1.0, w)
	mat.clearcoat_roughness = lerpf(0.06, 0.02, w)

static func apply_rim_finish(mat: StandardMaterial3D, finish_id: String, wheel_style_id: String = "classic_5spoke") -> void:
	if mat == null:
		return
	var base_col: Color = Color(0.88, 0.90, 0.93)
	var metal: float = 0.96
	var rough: float = 0.12
	match finish_id:
		"satin_black":
			base_col = Color(0.10, 0.11, 0.12)
			metal = 0.62
			rough = 0.38
		"gunmetal":
			base_col = Color(0.30, 0.33, 0.37)
			metal = 0.86
			rough = 0.24
		"bronze":
			base_col = Color(0.62, 0.45, 0.24)
			metal = 0.88
			rough = 0.26
		"gold":
			base_col = Color(0.82, 0.66, 0.24)
			metal = 0.92
			rough = 0.20
		_: # chrome
			base_col = Color(0.89, 0.91, 0.94)
			metal = 0.98
			rough = 0.09
	# Subtle style surface modulation (brushed vs satin vs polished deep-dish)
	if wheel_style_id == "brushed_alloy":
		rough = clampf(rough + 0.10, 0.12, 0.48)
		metal = clampf(metal - 0.06, 0.50, 0.96)
	elif wheel_style_id == "satin_torque":
		rough = clampf(rough + 0.08, 0.18, 0.52)
	mat.albedo_color = base_col
	mat.metallic = metal
	mat.roughness = rough
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX

static func apply_glass_tint(mat: StandardMaterial3D, tint_id: String, wetness: float = 0.0) -> void:
	if mat == null:
		return
	var col: Color = Color(0.10, 0.16, 0.20, 0.52)
	var metal: float = 0.30
	match tint_id:
		"clear":
			col = Color(0.14, 0.20, 0.24, 0.32)
			metal = 0.22
		"dark_tint":
			col = Color(0.05, 0.08, 0.10, 0.72)
			metal = 0.38
		"limo":
			col = Color(0.03, 0.04, 0.05, 0.86)
			metal = 0.44
		_: # light_smoke
			col = Color(0.09, 0.14, 0.18, 0.52)
			metal = 0.30
	mat.albedo_color = col
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.metallic = metal
	mat.roughness = lerpf(0.08, 0.02, clampf(wetness, 0.0, 1.0))
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

static func apply_headlight_style(
	lens_mat: StandardMaterial3D,
	spot_l: SpotLight3D,
	spot_r: SpotLight3D,
	halo_mat: StandardMaterial3D,
	style_id: String
) -> void:
	var lens_alb: Color = Color(0.88, 0.85, 0.76)
	var emit_col: Color = Color(1.0, 0.90, 0.68)
	var spot_col: Color = Color(1.0, 0.92, 0.74)
	var halo_col: Color = Color(1.0, 0.92, 0.72, 0.22)
	match style_id:
		"oem_white":
			lens_alb = Color(0.92, 0.94, 0.96)
			emit_col = Color(0.96, 0.97, 1.0)
			spot_col = Color(0.95, 0.97, 1.0)
			halo_col = Color(0.94, 0.96, 1.0, 0.20)
		"hid_ice":
			lens_alb = Color(0.80, 0.90, 1.0)
			emit_col = Color(0.72, 0.88, 1.0)
			spot_col = Color(0.78, 0.91, 1.0)
			halo_col = Color(0.70, 0.88, 1.0, 0.24)
	if lens_mat != null:
		lens_mat.albedo_color = lens_alb
		lens_mat.emission = emit_col
	if spot_l != null:
		spot_l.light_color = spot_col
	if spot_r != null:
		spot_r.light_color = spot_col
	if halo_mat != null:
		halo_mat.albedo_color = halo_col

static func make_rubber_tire_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.075, 0.075, 0.082)
	mat.roughness = 0.89
	mat.metallic = 0.05
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	return mat

static func make_interior_material(tint: Color = Color(0.12, 0.11, 0.11)) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.90
	mat.metallic = 0.04
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	return mat

static func make_accessory_material(col: Color, rough: float = 0.44, metal: float = 0.24) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = metal
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return mat

static func make_plate_material(text: String, theme_id: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.56
	mat.metallic = 0.12
	mat.albedo_texture = build_plate_texture(text, theme_id)
	mat.albedo_color = Color.WHITE
	return mat

static func update_plate_material(mat: StandardMaterial3D, text: String, theme_id: String) -> void:
	if mat == null:
		return
	mat.albedo_texture = build_plate_texture(text, theme_id)
	mat.albedo_color = Color.WHITE
	mat.roughness = 0.52
	mat.metallic = 0.16

static func build_plate_texture(raw_text: String, theme_id: String) -> ImageTexture:
	var bg: Color = Color(0.88, 0.84, 0.72)
	var border: Color = Color(0.18, 0.20, 0.22)
	var fg: Color = Color(0.10, 0.12, 0.16)
	var accent: Color = Color(0.16, 0.52, 0.24)
	match theme_id:
		"modern_white":
			bg = Color(0.94, 0.95, 0.96)
			border = Color(0.14, 0.18, 0.22)
			fg = Color(0.08, 0.10, 0.14)
			accent = Color(0.14, 0.42, 0.76)
		"midnight_black":
			bg = Color(0.08, 0.09, 0.11)
			border = Color(0.76, 0.64, 0.24)
			fg = Color(0.96, 0.84, 0.34)
			accent = Color(0.90, 0.74, 0.24)
		"emerald_plate":
			bg = Color(0.08, 0.26, 0.16)
			border = Color(0.82, 0.92, 0.84)
			fg = Color(0.95, 0.98, 0.95)
			accent = Color(0.24, 0.78, 0.42)

	var img := Image.create(PLATE_W, PLATE_H, false, Image.FORMAT_RGBA8)
	img.fill(bg)

	# Outer border frame + top accent strip
	for x in range(PLATE_W):
		for y in range(PLATE_H):
			if x < 3 or x >= PLATE_W - 3 or y < 3 or y >= PLATE_H - 3:
				img.set_pixel(x, y, border)
			elif y >= 3 and y < 8:
				img.set_pixel(x, y, accent)

	var txt: String = raw_text.to_upper().strip_edges()
	if txt.is_empty():
		txt = "AFTERLN"
	if txt.length() > 8:
		txt = txt.substr(0, 8)

	var scale_px: int = 3
	var glyph_w: int = 3 * scale_px
	var gap_px: int = 3
	var total_w: int = txt.length() * glyph_w + maxi(0, txt.length() - 1) * gap_px
	var start_x: int = maxi(6, (PLATE_W - total_w) / 2)
	var start_y: int = 18

	for i in range(txt.length()):
		var ch: String = txt.substr(i, 1)
		var rows: Array = GLYPHS_3X5.get(ch, GLYPHS_3X5[" "]) as Array
		var gx: int = start_x + i * (glyph_w + gap_px)
		for ry in range(5):
			var row_s: String = str(rows[ry])
			for rx in range(3):
				if row_s.substr(rx, 1) == "1":
					for sy in range(scale_px):
						for sx in range(scale_px):
							var px: int = gx + rx * scale_px + sx
							var py: int = start_y + ry * scale_px + sy
							if px >= 0 and px < PLATE_W and py >= 0 and py < PLATE_H:
								img.set_pixel(px, py, fg)

	return ImageTexture.create_from_image(img)
