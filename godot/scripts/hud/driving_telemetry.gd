class_name DrivingTelemetry
extends Control

## AFTERLANE Phase 1 — Motorsport Driving Telemetry Cluster
## Vector-only Control (zero texture bloat, Redmi Note 7 Pro friendly).
## Dirty-checked redraws with smooth damped speed & RPM needle/arc animation.

const COL_BG := Color(0.036, 0.048, 0.064, 0.86)
const COL_BORDER := Color(0.76, 0.82, 0.88, 0.28)
const COL_TRACK := Color(0.16, 0.20, 0.25, 0.90)
const COL_TEXT := Color(0.96, 0.97, 0.98, 0.98)
const COL_MUTED := Color(0.62, 0.69, 0.76, 0.88)
const COL_ACCENT := Color(0.96, 0.65, 0.14, 0.98)
const COL_RPM_MID := Color(0.24, 0.82, 0.95, 0.96)
const COL_RPM_WARN := Color(0.98, 0.64, 0.14, 0.98)
const COL_REDLINE := Color(0.98, 0.22, 0.20, 1.0)
const COL_IND_ON := Color(0.17, 0.90, 0.50, 1.0)
const COL_HL_ON := Color(0.32, 0.78, 1.0, 0.98)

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

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(228, 134)

func apply_layout_preset(preset: int, show_dt: bool) -> void:
	_compact_mode = (preset == HUDSettings.LayoutPreset.COMPACT)
	_pro_mode = (preset == HUDSettings.LayoutPreset.PRO_TELEMETRY)
	_show_drivetrain = show_dt
	if _compact_mode:
		custom_minimum_size = Vector2(186, 102)
	elif _pro_mode:
		custom_minimum_size = Vector2(262, 148)
	else:
		custom_minimum_size = Vector2(228, 134)
	_last_drawn_sig = -1
	queue_redraw()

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
	if w < 60.0 or h < 40.0:
		return
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return

	var in_redline: bool = _display_rpm >= 0.86
	var flash_on: bool = in_redline and (sin(_shift_flash_t) > 0.0)
	var border_col: Color = COL_REDLINE if flash_on else COL_BORDER

	# Outer chamfered motorsport card
	var bg_pts := PackedVector2Array([
		Vector2(10.0, 0.0),
		Vector2(w, 0.0),
		Vector2(w, h - 10.0),
		Vector2(w - 10.0, h),
		Vector2(0.0, h),
		Vector2(0.0, 10.0)
	])
	draw_colored_polygon(bg_pts, COL_BG)
	var border_pts := bg_pts.duplicate()
	border_pts.append(bg_pts[0])
	draw_polyline(border_pts, border_col, 1.5 if flash_on else 1.2, true)

	# Top amber accent rule
	draw_line(Vector2(14.0, 2.0), Vector2(w - 14.0, 2.0), COL_REDLINE if flash_on else COL_ACCENT, 2.0, true)

	# Segmented RPM arc/bar across upper deck
	var seg_count: int = 18 if _compact_mode else 24
	var bar_x0: float = 14.0
	var bar_x1: float = w - 14.0
	var bar_y: float = 14.0 if _compact_mode else 16.0
	var bar_h: float = 8.0 if _compact_mode else 10.0
	var gap: float = 2.5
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
			else:
				col = COL_RPM_MID
		elif frac >= 0.86:
			col = Color(0.45, 0.10, 0.10, 0.55)
		draw_rect(Rect2(sx, bar_y, seg_w, bar_h), col, true)

	# Digital speedometer
	var spd_val: int = int(roundf(_get_display_speed()))
	var spd_str: String = "%03d" % clampi(spd_val, 0, 999)
	var spd_fsz: int = 44 if _compact_mode else (58 if _pro_mode else 52)
	var spd_y: float = 68.0 if _compact_mode else (84.0 if _pro_mode else 78.0)
	draw_string(font, Vector2(14.0, spd_y), spd_str, HORIZONTAL_ALIGNMENT_LEFT, -1, spd_fsz, COL_TEXT)

	# Unit label under speed
	var unit_str: String = "MPH" if _use_mph else "KM/H"
	draw_string(font, Vector2(16.0, spd_y + 16.0), unit_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_MUTED)

	# Gear badge on right side
	var gear_w: float = 42.0 if _compact_mode else 50.0
	var gear_h: float = 42.0 if _compact_mode else 52.0
	var gear_rect := Rect2(w - 14.0 - gear_w, bar_y + bar_h + 10.0, gear_w, gear_h)
	var gear_bg: Color = Color(0.82, 0.16, 0.14, 0.90) if flash_on else Color(0.11, 0.15, 0.20, 0.95)
	var gear_border: Color = COL_REDLINE if flash_on else COL_ACCENT
	draw_rect(gear_rect, gear_bg, true)
	draw_rect(gear_rect, gear_border, false, 1.6)
	var g_fsz: int = 26 if _compact_mode else 31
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

	# Transmission tag (AUTO / MANUAL) right beneath gear box
	var trans_str: String = "MAN" if _is_manual else "AUTO"
	var t_tw: float = font.get_string_size(trans_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	draw_string(
		font,
		Vector2(gear_rect.position.x + (gear_w - t_tw) * 0.5, gear_rect.end.y + 13.0),
		trans_str,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		10,
		COL_ACCENT if _is_manual else COL_MUTED
	)

	# Redline text alert when near peak RPM
	if in_redline:
		var alert_str: String = "SHIFT" if _is_manual else "REDLINE"
		draw_string(font, Vector2(60.0, spd_y + 16.0), alert_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_REDLINE)

	# Footer status strip: mode, drivetrain/surface, indicator arrows, HL/HB/TCS pips
	var foot_y: float = h - 10.0
	draw_line(Vector2(12.0, foot_y - 16.0), Vector2(w - 12.0, foot_y - 16.0), Color(0.55, 0.62, 0.70, 0.22), 1.0)
	draw_string(font, Vector2(14.0, foot_y), _driving_mode_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_ACCENT)

	if _show_drivetrain and not _compact_mode:
		var dt_txt: String = "%s · %s" % [_drivetrain_label, _surface_label]
		draw_string(font, Vector2(66.0, foot_y), dt_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_MUTED)

	# Indicator arrows (top right edge of footer)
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

	var l_col: Color = COL_IND_ON if (_indicator_mode == -1 and _indicator_blink_on) else Color(0.32, 0.38, 0.44, 0.55)
	var r_col: Color = COL_IND_ON if (_indicator_mode == 1 and _indicator_blink_on) else Color(0.32, 0.38, 0.44, 0.55)
	draw_string(font, Vector2(w - 114.0 if _pro_mode else w - 92.0, spd_y + 16.0), "◄", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, l_col)
	draw_string(font, Vector2(w - 94.0 if _pro_mode else w - 72.0, spd_y + 16.0), "►", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, r_col)

	if _pro_mode:
		var rpm_k: String = "%.1fK RPM" % (_display_rpm * 7.2)
		draw_string(font, Vector2(14.0, foot_y - 22.0), rpm_k, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_RPM_WARN if in_redline else COL_MUTED)
