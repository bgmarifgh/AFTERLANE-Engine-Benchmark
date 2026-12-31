class_name DrivingTelemetry
extends Control

## AFTERLANE Phase 6 — Modern Motorsport Driving Telemetry Cluster
## Vector-only Control (zero texture bloat, Redmi Note 7 Pro friendly).
## - Cached polygon buffers (zero per-redraw allocations).
## - Prominent KM/H (or MPH) digital speedometer, segmented RPM tachometer with redline,
##   gear badge, AUTO/MAN transmission tag, and an honest reserved NOS (nitro-ready) bar
##   with zero fake charge or boost.
## - Dirty-checked redraws with smooth damped speed & RPM animation.

const COL_BG := Color(0.032, 0.044, 0.060, 0.86)
const COL_BORDER := Color(0.76, 0.82, 0.88, 0.28)
const COL_TRACK := Color(0.15, 0.19, 0.24, 0.90)
const COL_TEXT := Color(0.97, 0.98, 0.99, 0.99)
const COL_MUTED := Color(0.62, 0.69, 0.76, 0.88)
const COL_ACCENT := Color(0.24, 0.88, 0.56, 0.96)
const COL_RPM_LOW := Color(0.20, 0.86, 0.52, 0.96)
const COL_RPM_MID := Color(0.24, 0.82, 0.96, 0.96)
const COL_RPM_WARN := Color(0.98, 0.66, 0.16, 0.98)
const COL_REDLINE := Color(0.98, 0.24, 0.20, 1.0)
const COL_IND_ON := Color(0.17, 0.92, 0.52, 1.0)
const COL_HL_ON := Color(0.32, 0.80, 1.0, 0.98)
const COL_NOS_RSV := Color(0.46, 0.54, 0.62, 0.58)

var _target_speed_kmh: float = 0.0
var _display_speed_kmh: float = 0.0
var _target_rpm: float = 0.18
var _display_rpm: float = 0.18
var _gear_label: String = "N"
var _is_manual: bool = false
var _use_mph: bool = false
var _driving_mode_label: String = "SPORT"
var _drivetrain_label: String = "RWD"
var _surface_label: String = "ASPHALT"
var _show_drivetrain: bool = true
var _compact_mode: bool = false
var _pro_mode: bool = false
var _headlights_on: bool = false
var _handbrake_on: bool = false
var _indicator_mode: int = 0
var _indicator_blink_on: bool = false
var _slip_active: bool = false
var _shift_flash_t: float = 0.0
var _last_drawn_sig: int = 0

# Pre-allocated polygon buffers rebuilt strictly on resize (zero per-redraw allocations)
var _bg_pts: PackedVector2Array = PackedVector2Array()
var _border_pts: PackedVector2Array = PackedVector2Array()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(236, 146)
	resized.connect(_rebuild_poly)
	_rebuild_poly()

func _rebuild_poly() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 16.0 or h < 16.0:
		return
	_bg_pts = PackedVector2Array([
		Vector2(10.0, 0.0),
		Vector2(w, 0.0),
		Vector2(w, h - 10.0),
		Vector2(w - 10.0, h),
		Vector2(0.0, h),
		Vector2(0.0, 10.0)
	])
	_border_pts = _bg_pts.duplicate()
	_border_pts.append(_bg_pts[0])
	queue_redraw()

func apply_layout_preset(preset: int, show_dt: bool) -> void:
	_compact_mode = (preset == HUDSettings.LayoutPreset.COMPACT)
	_pro_mode = (preset == HUDSettings.LayoutPreset.PRO_TELEMETRY)
	_show_drivetrain = show_dt
	if _compact_mode:
		custom_minimum_size = Vector2(190, 112)
	elif _pro_mode:
		custom_minimum_size = Vector2(268, 160)
	else:
		custom_minimum_size = Vector2(236, 146)
	_last_drawn_sig = -1
	_rebuild_poly()

func update_telemetry(
	delta: float,
	speed_kmh: float,
	rpm_ratio: float,
	gear_label: String,
	is_manual: bool,
	use_mph: bool,
	driving_mode_label: String,
	drivetrain_label: String,
	surface_type: String,
	headlights_on: bool,
	handbrake_on: bool,
	indicator_mode: int,
	indicator_blink_on: bool,
	slip_active: bool
) -> void:
	var dt: float = minf(delta, 0.06)
	_target_speed_kmh = maxf(0.0, speed_kmh)
	_target_rpm = clampf(rpm_ratio, 0.0, 1.0)
	_display_speed_kmh = lerpf(_display_speed_kmh, _target_speed_kmh, minf(1.0, dt * 14.0))
	_display_rpm = lerpf(_display_rpm, _target_rpm, minf(1.0, dt * 13.0))
	if absf(_display_speed_kmh - _target_speed_kmh) < 0.08:
		_display_speed_kmh = _target_speed_kmh
	if absf(_display_rpm - _target_rpm) < 0.004:
		_display_rpm = _target_rpm

	_gear_label = gear_label
	_is_manual = is_manual
	_use_mph = use_mph
	_driving_mode_label = driving_mode_label
	_drivetrain_label = drivetrain_label
	_surface_label = surface_type.to_upper()
	_headlights_on = headlights_on
	_handbrake_on = handbrake_on
	_indicator_mode = indicator_mode
	_indicator_blink_on = indicator_blink_on
	_slip_active = slip_active

	var in_redline: bool = _display_rpm >= 0.86
	if in_redline:
		_shift_flash_t = fmod(_shift_flash_t + dt * 9.0, TAU)
	else:
		_shift_flash_t = 0.0

	var disp_spd: int = int(roundf(_get_display_speed()))
	var rpm_q: int = int(roundf(_display_rpm * 100.0))
	var sig: int = (
		disp_spd * 131
		+ rpm_q * 17
		+ _gear_label.hash()
		+ (1 if _is_manual else 0) * 3
		+ (1 if _use_mph else 0) * 5
		+ (1 if _headlights_on else 0) * 7
		+ (1 if _handbrake_on else 0) * 11
		+ (_indicator_mode + 2) * 19
		+ (1 if _indicator_blink_on else 0) * 23
		+ (1 if _slip_active else 0) * 29
		+ (1 if in_redline and sin(_shift_flash_t) > 0.0 else 0) * 31
		+ _driving_mode_label.hash()
		+ _surface_label.hash()
		+ (1 if _show_drivetrain else 0) * 37
	)
	if sig != _last_drawn_sig:
		_last_drawn_sig = sig
		queue_redraw()

func _get_display_speed() -> float:
	return _display_speed_kmh * 0.621371 if _use_mph else _display_speed_kmh

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 60.0 or h < 40.0 or _bg_pts.is_empty():
		return
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return

	var in_redline: bool = _display_rpm >= 0.86
	var flash_on: bool = in_redline and (sin(_shift_flash_t) > 0.0)
	var border_col: Color = COL_REDLINE if flash_on else COL_BORDER

	draw_colored_polygon(_bg_pts, COL_BG)
	draw_polyline(_border_pts, border_col, 1.5 if flash_on else 1.2, true)

	# Top emerald / redline accent strip
	draw_line(Vector2(14.0, 2.0), Vector2(w - 14.0, 2.0), COL_REDLINE if flash_on else COL_ACCENT, 2.2, true)

	# Segmented RPM tachometer bar across upper deck
	var seg_count: int = 18 if _compact_mode else 24
	var bar_x0: float = 14.0
	var bar_x1: float = w - 14.0
	var bar_y: float = 12.0 if _compact_mode else 14.0
	var bar_h: float = 8.0 if _compact_mode else 11.0
	var gap: float = 2.4
	var seg_w: float = ((bar_x1 - bar_x0) - gap * float(seg_count - 1)) / float(seg_count)
	var filled_segs: int = int(ceilf(_display_rpm * float(seg_count)))
	for i in range(seg_count):
		var frac: float = float(i + 1) / float(seg_count)
		var sx: float = bar_x0 + float(i) * (seg_w + gap)
		var lit: bool = (i < filled_segs)
		var col: Color = COL_TRACK
		if lit:
			if frac >= 0.86:
				col = COL_REDLINE
			elif frac >= 0.68:
				col = COL_RPM_WARN
			elif frac >= 0.42:
				col = COL_RPM_MID
			else:
				col = COL_RPM_LOW
		elif frac >= 0.86:
			col = Color(0.45, 0.10, 0.10, 0.55)
		draw_rect(Rect2(sx, bar_y, seg_w, bar_h), col, true)

	# Large high-contrast digital speedometer (km/h default or mph)
	var spd_val: int = int(roundf(_get_display_speed()))
	var spd_str: String = "%03d" % clampi(spd_val, 0, 999)
	var spd_fsz: int = 46 if _compact_mode else (62 if _pro_mode else 56)
	var spd_y: float = 68.0 if _compact_mode else (88.0 if _pro_mode else 81.0)
	draw_string(font, Vector2(14.0, spd_y), spd_str, HORIZONTAL_ALIGNMENT_LEFT, -1, spd_fsz, COL_TEXT)

	# Unit label under speed
	var unit_str: String = "MPH" if _use_mph else "KM/H"
	draw_string(font, Vector2(16.0, spd_y + 15.0), unit_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_MUTED)

	# Gear badge on right side
	var gear_w: float = 42.0 if _compact_mode else 52.0
	var gear_h: float = 42.0 if _compact_mode else 52.0
	var gear_rect := Rect2(w - 14.0 - gear_w, bar_y + bar_h + 10.0, gear_w, gear_h)
	var gear_bg: Color = Color(0.82, 0.16, 0.14, 0.90) if flash_on else Color(0.09, 0.13, 0.18, 0.95)
	var gear_border: Color = COL_REDLINE if flash_on else COL_ACCENT
	draw_rect(gear_rect, gear_bg, true)
	draw_rect(gear_rect, gear_border, false, 1.6)
	var g_fsz: int = 26 if _compact_mode else 32
	var g_tw: float = font.get_string_size(_gear_label, HORIZONTAL_ALIGNMENT_LEFT, -1, g_fsz).x
	draw_string(
		font,
		Vector2(gear_rect.position.x + (gear_w - g_tw) * 0.5, gear_rect.position.y + gear_h * 0.72),
		_gear_label,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		g_fsz,
		COL_TEXT
	)

	# Transmission tag (AUTO / MAN) directly beneath gear badge
	var trans_str: String = "MAN" if _is_manual else "AUTO"
	var t_tw: float = font.get_string_size(trans_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	draw_string(
		font,
		Vector2(gear_rect.position.x + (gear_w - t_tw) * 0.5, gear_rect.end.y + 13.0),
		trans_str,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		10,
		COL_RPM_WARN if _is_manual else COL_ACCENT
	)

	# Redline text alert when near peak RPM
	if in_redline:
		var alert_str: String = "SHIFT" if _is_manual else "REDLINE"
		draw_string(font, Vector2(60.0, spd_y + 15.0), alert_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_REDLINE)

	# Turn indicator arrows beside speed unit
	var l_col: Color = COL_IND_ON if (_indicator_mode == -1 and _indicator_blink_on) else Color(0.32, 0.38, 0.44, 0.50)
	var r_col: Color = COL_IND_ON if (_indicator_mode == 1 and _indicator_blink_on) else Color(0.32, 0.38, 0.44, 0.50)
	draw_string(font, Vector2(w - 116.0 if _pro_mode else w - 96.0, spd_y + 15.0), "◄", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, l_col)
	draw_string(font, Vector2(w - 96.0 if _pro_mode else w - 76.0, spd_y + 15.0), "►", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, r_col)

	# Reserved Nitro-Ready rail (honest empty slot — NO fake charge or boost)
	var nos_y: float = h - (28.0 if _compact_mode else 31.0)
	var nos_lbl_w: float = 34.0
	var nos_bar_x: float = 14.0 + nos_lbl_w
	var nos_bar_w: float = maxf(40.0, w - nos_bar_x - (44.0 if _compact_mode else 50.0))
	draw_string(font, Vector2(14.0, nos_y + 5.0), "NOS", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_NOS_RSV)
	draw_rect(Rect2(nos_bar_x, nos_y - 1.0, nos_bar_w, 5.0), Color(0.11, 0.14, 0.18, 0.90), true)
	draw_rect(Rect2(nos_bar_x, nos_y - 1.0, nos_bar_w, 5.0), Color(0.38, 0.46, 0.54, 0.36), false, 1.0)
	draw_string(font, Vector2(nos_bar_x + nos_bar_w + 6.0, nos_y + 5.0), "RSV", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_NOS_RSV)

	# Footer status strip: mode, drivetrain/surface, HL/HB/SLIP pips
	var foot_y: float = h - 9.0
	draw_line(Vector2(12.0, foot_y - 14.0), Vector2(w - 12.0, foot_y - 14.0), Color(0.55, 0.62, 0.70, 0.20), 1.0)
	draw_string(font, Vector2(14.0, foot_y), _driving_mode_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_ACCENT)

	if _show_drivetrain and not _compact_mode:
		var dt_txt: String = "%s · %s" % [_drivetrain_label, _surface_label]
		draw_string(font, Vector2(68.0, foot_y), dt_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_MUTED)

	var px: float = w - 14.0
	if _handbrake_on:
		draw_string(font, Vector2(px - 18.0, foot_y), "HB", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_REDLINE)
		px -= 24.0
	if _headlights_on:
		draw_string(font, Vector2(px - 16.0, foot_y), "HL", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_HL_ON)
		px -= 22.0
	if _slip_active and _pro_mode:
		draw_string(font, Vector2(px - 22.0, foot_y), "SLIP", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_RPM_WARN)
		px -= 28.0

	if _pro_mode:
		var rpm_k: String = "%.1fK RPM" % (_display_rpm * 7.2)
		draw_string(font, Vector2(14.0, nos_y - 9.0), rpm_k, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_RPM_WARN if in_redline else COL_MUTED)
