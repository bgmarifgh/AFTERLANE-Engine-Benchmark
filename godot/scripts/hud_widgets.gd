class_name HudWidgets
extends RefCounted

## AFTERLANE — Crisp Vector-Drawn Mobile HUD Controls (GL Compatibility / ES 3.0)
## Zero PNG bloat: razor-sharp analog steering wheel, 360-degree walking joystick,
## textured pedal pads, vector action buttons & curved-arc automotive speedometer.

const COL_BG := Color(0.045, 0.058, 0.072, 0.72)
const COL_BG_DARK := Color(0.032, 0.042, 0.054, 0.86)
const COL_BORDER := Color(0.68, 0.72, 0.68, 0.34)
const COL_AMBER := Color(0.94, 0.68, 0.24)
const COL_GREEN := Color(0.32, 0.84, 0.52)
const COL_RED := Color(0.92, 0.30, 0.26)
const COL_TEXT := Color(0.95, 0.94, 0.90)
const COL_MUTED := Color(0.66, 0.70, 0.68)


class SteeringWheelControl:
	extends Control
	## Dual-mode classic 3-spoke muscle steering wheel:
	## - Tap/hold LEFT or RIGHT half for immediate responsive steering.
	## - Drag around the rim or horizontally for smooth analog control.
	## Outputs steer_value in [-1.0 (right), +1.0 (left)] matching DrivableCar convention.
	var steer_value: float = 0.0
	var sensitivity: float = 1.0
	var max_visual_rad: float = deg_to_rad(118.0)
	var active: bool = false
	var touch_id: int = -1
	var _mouse_active: bool = false
	var _start_angle: float = 0.0
	var _start_local: Vector2 = Vector2.ZERO
	var _drag_mode: String = "tap" # "tap" | "rotary"
	var _accum_rad: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func reset() -> void:
		active = false
		touch_id = -1
		_mouse_active = false
		_drag_mode = "tap"
		_accum_rad = 0.0
		steer_value = 0.0
		queue_redraw()

	func start_drag(id: int, screen_pos: Vector2, is_mouse: bool = false) -> void:
		var local_p: Vector2 = get_global_transform_with_canvas().affine_inverse() * screen_pos
		var c: Vector2 = size * 0.5
		if is_mouse:
			_mouse_active = true
		else:
			touch_id = id
		active = true
		_start_local = local_p
		var off: Vector2 = local_p - c
		_start_angle = atan2(off.y, off.x) if off.length() > 14.0 else -PI * 0.5

		# Immediate left/right tap steering when pressing either side of the wheel zone.
		var nx: float = off.x / maxf(c.x, 1.0)
		if absf(nx) >= 0.22:
			_drag_mode = "tap"
			var tap_dir: float = -signf(nx) # left half => +1.0 (LEFT), right half => -1.0 (RIGHT)
			var tap_mag: float = clampf((absf(nx) - 0.16) / 0.58, 0.55, 1.0)
			steer_value = clampf(tap_dir * tap_mag * sensitivity, -1.0, 1.0)
			_accum_rad = -steer_value * (PI * 0.48)
		else:
			_drag_mode = "rotary"
			_accum_rad = -steer_value * (PI * 0.48)
		queue_redraw()

	func update_drag(screen_pos: Vector2) -> void:
		if not active:
			return
		var local_p: Vector2 = get_global_transform_with_canvas().affine_inverse() * screen_pos
		var c: Vector2 = size * 0.5
		var off: Vector2 = local_p - c
		var moved: float = local_p.distance_to(_start_local)
		if _drag_mode == "tap" and moved > 18.0:
			_drag_mode = "rotary"
			_start_angle = atan2(off.y, off.x) if off.length() > 14.0 else -PI * 0.5

		var raw_s: float = steer_value
		if _drag_mode == "tap":
			var nx: float = off.x / maxf(c.x, 1.0)
			if absf(nx) >= 0.18:
				var tap_dir: float = -signf(nx)
				var tap_mag: float = clampf((absf(nx) - 0.14) / 0.58, 0.55, 1.0)
				raw_s = clampf(tap_dir * tap_mag * sensitivity, -1.0, 1.0)
			else:
				raw_s = 0.0
			_accum_rad = -raw_s * (PI * 0.48)
		elif off.length() > 22.0 and absf(off.y) > 10.0:
			var ang: float = atan2(off.y, off.x)
			var delta: float = wrapf(ang - _start_angle, -PI, PI)
			_start_angle = ang
			_accum_rad = clampf(_accum_rad + delta * sensitivity, -PI * 0.62, PI * 0.62)
			raw_s = clampf(-_accum_rad / (PI * 0.48), -1.0, 1.0)
		else:
			# Direct horizontal deflection works intuitively anywhere across center/bottom.
			raw_s = clampf((-off.x / maxf(c.x * 0.70, 1.0)) * sensitivity, -1.0, 1.0)
			_accum_rad = -raw_s * (PI * 0.48)
		steer_value = 0.0 if absf(raw_s) < 0.04 else raw_s
		queue_redraw()

	func end_drag() -> void:
		active = false
		touch_id = -1
		_mouse_active = false
		_drag_mode = "tap"
		queue_redraw()

	func step_spring(delta: float) -> void:
		if active:
			return
		if absf(steer_value) > 0.004:
			steer_value = lerpf(steer_value, 0.0, minf(1.0, delta * 14.5))
			_accum_rad = -steer_value * (PI * 0.48)
			if absf(steer_value) <= 0.008:
				steer_value = 0.0
				_accum_rad = 0.0
			queue_redraw()

	func contains_screen_point(screen_pos: Vector2, pad: float = 18.0) -> bool:
		var local_p: Vector2 = get_global_transform_with_canvas().affine_inverse() * screen_pos
		return local_p.distance_to(size * 0.5) <= (minf(size.x, size.y) * 0.5 + pad)

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r_outer: float = minf(size.x, size.y) * 0.45
		var rot: float = -steer_value * max_visual_rad

		# Soft translucent backing disc & subtle steering arc indicator
		draw_circle(c, r_outer + 8.0, Color(0.03, 0.04, 0.05, 0.38 if not active else 0.56))
		draw_arc(c, r_outer + 8.0, 0.0, TAU, 48, Color(0.76, 0.78, 0.74, 0.28), 1.4, true)
		if absf(steer_value) > 0.04:
			var arc_ang: float = -steer_value * deg_to_rad(86.0)
			draw_arc(c, r_outer + 8.0, -PI * 0.5, -PI * 0.5 + arc_ang, 24, Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.90), 3.6, true)

		# Subtle left / right tap-zone chevron hints on backing disc
		var l_col: Color = Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.95) if (active and steer_value > 0.12) else Color(0.86, 0.90, 0.94, 0.38)
		var r_col: Color = Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.95) if (active and steer_value < -0.12) else Color(0.86, 0.90, 0.94, 0.38)
		var l_tip := c + Vector2(-(r_outer + 4.0), 0.0)
		var r_tip := c + Vector2( r_outer + 4.0, 0.0)
		draw_colored_polygon(PackedVector2Array([l_tip, l_tip + Vector2(10.0, -7.0), l_tip + Vector2(10.0, 7.0)]), l_col)
		draw_colored_polygon(PackedVector2Array([r_tip, r_tip + Vector2(-10.0, -7.0), r_tip + Vector2(-10.0, 7.0)]), r_col)

		# Center 12-o'clock reference tick
		draw_line(c + Vector2(0.0, -(r_outer + 12.0)), c + Vector2(0.0, -(r_outer + 4.0)), Color(0.95, 0.94, 0.88, 0.72), 2.0, true)

		# Three brushed-metal muscle spokes rotating with wheel
		var spoke_angles: Array[float] = [0.0, PI, PI * 0.5]
		for sa in spoke_angles:
			var a: float = sa + rot
			var d := Vector2(cos(a), sin(a))
			var sp_col := Color(0.76, 0.78, 0.80, 0.90 if active else 0.72)
			draw_line(c + d * 14.0, c + d * (r_outer - 8.0), sp_col, 9.5, true)
			draw_circle(c + d * (r_outer * 0.56), 3.0, Color(0.08, 0.09, 0.11, 0.88))

		# Leather-wrapped rim (thicker comfortable grip + top amber stripe marker)
		draw_arc(c, r_outer - 2.0, 0.0, TAU, 52, Color(0.05, 0.055, 0.065, 0.94), 19.0, true)
		draw_arc(c, r_outer - 2.0, 0.0, TAU, 52, Color(0.24, 0.22, 0.21, 0.96 if active else 0.84), 14.0, true)
		draw_arc(c, r_outer - 2.0, rot - PI * 0.5 - 0.16, rot - PI * 0.5 + 0.16, 12, Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.98), 14.2, true)
		draw_arc(c, r_outer - 9.0, 0.0, TAU, 48, Color(0.68, 0.70, 0.72, 0.30), 1.4, true)

		# Center horn cap
		draw_circle(c, 25.0, Color(0.07, 0.08, 0.10, 0.95))
		draw_arc(c, 25.0, 0.0, TAU, 24, Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.88 if active else 0.52), 2.2, true)
		draw_circle(c, 7.5, Color(0.84, 0.86, 0.88, 0.78))


class AnalogJoystickControl:
	extends Control
	## Sleek 360-degree walking analog thumbstick with deadzone & crisp directional chevrons.
	const DEADZONE: float = 0.10
	var move_vector: Vector2 = Vector2.ZERO
	var touch_id: int = -1
	var active: bool = false
	var _origin: Vector2 = Vector2.ZERO
	var _knob_off: Vector2 = Vector2.ZERO

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func reset() -> void:
		active = false
		touch_id = -1
		move_vector = Vector2.ZERO
		_knob_off = Vector2.ZERO
		queue_redraw()

	func start_touch(id: int, screen_pos: Vector2) -> void:
		touch_id = id
		active = true
		_origin = get_global_transform_with_canvas().affine_inverse() * screen_pos
		# Keep origin centered inside ring for predictable thumb feel
		var c: Vector2 = size * 0.5
		if _origin.distance_to(c) > minf(size.x, size.y) * 0.35:
			_origin = c
		update_touch(screen_pos)

	func update_touch(screen_pos: Vector2) -> void:
		if not active:
			return
		var local_p: Vector2 = get_global_transform_with_canvas().affine_inverse() * screen_pos
		var max_r: float = minf(size.x, size.y) * 0.36
		var d: Vector2 = local_p - _origin
		if d.length() > max_r:
			d = d.normalized() * max_r
		_knob_off = d
		var norm: Vector2 = d / maxf(max_r, 1.0)
		var mag: float = norm.length()
		if mag < DEADZONE:
			move_vector = Vector2.ZERO
		else:
			var scaled: float = (mag - DEADZONE) / (1.0 - DEADZONE)
			move_vector = norm.normalized() * clampf(scaled, 0.0, 1.0)
		queue_redraw()

	func end_touch() -> void:
		reset()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.45
		draw_circle(c, r, Color(0.04, 0.055, 0.068, 0.36 if not active else 0.52))
		draw_arc(c, r, 0.0, TAU, 44, Color(0.84, 0.84, 0.80, 0.28 if not active else 0.48), 1.6, true)
		draw_arc(c, r * 0.62, 0.0, TAU, 32, Color(0.80, 0.82, 0.78, 0.12), 1.0, true)

		# Subtle cardinal chevrons
		for k in range(4):
			var a: float = float(k) * PI * 0.5
			var tip: Vector2 = c + Vector2(cos(a), sin(a)) * (r - 6.0)
			var perp := Vector2(-sin(a), cos(a)) * 5.2
			var base_p: Vector2 = c + Vector2(cos(a), sin(a)) * (r - 14.0)
			draw_polyline(PackedVector2Array([base_p - perp, tip, base_p + perp]), Color(0.90, 0.90, 0.86, 0.36), 1.8, true)

		# Direction glow arc when pushed
		if move_vector.length() > 0.08:
			var ang: float = atan2(move_vector.y, move_vector.x)
			draw_arc(c, r, ang - 0.38, ang + 0.38, 16, Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.88), 3.8, true)

		# Enlarged tactile thumb puck
		var kc: Vector2 = c + _knob_off
		var kr: float = clampf(minf(size.x, size.y) * 0.175, 24.0, 34.0)
		draw_circle(kc + Vector2(0.0, 2.5), kr + 2.5, Color(0.0, 0.0, 0.0, 0.38))
		draw_circle(kc, kr, Color(0.14, 0.16, 0.18, 0.86) if not active else Color(0.92, 0.64, 0.22, 0.92))
		draw_arc(kc, kr, 0.0, TAU, 32, Color(0.98, 0.88, 0.62, 0.92 if active else 0.54), 2.4, true)
		draw_circle(kc, kr * 0.30, Color(0.98, 0.96, 0.90, 0.60 if not active else 0.92))


class VectorIconOverlay:
	extends Control
	## Draws crisp vector glyphs centered on a transparent button overlay.
	var icon_kind: String = ""
	var label_text: String = ""
	var tint: Color = Color(0.95, 0.94, 0.90, 0.95)
	var accent_bg: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		if label_text != "":
			c.y -= 7.0
		var r: float = minf(size.x, size.y) * 0.24
		var stroke: float = 2.1

		match icon_kind:
			"jump":
				draw_polyline(PackedVector2Array([c + Vector2(-r, r * 0.2), c + Vector2(0.0, -r * 0.85), c + Vector2(r, r * 0.2)]), tint, stroke, true)
				draw_line(c + Vector2(0.0, -r * 0.7), c + Vector2(0.0, r * 0.85), tint, stroke, true)
			"sprint":
				for off_x in [-r * 0.35, r * 0.35]:
					draw_polyline(PackedVector2Array([
						c + Vector2(off_x - r * 0.36, -r * 0.62),
						c + Vector2(off_x + r * 0.30, 0.0),
						c + Vector2(off_x - r * 0.36, r * 0.62)
					]), tint, stroke, true)
			"interact":
				draw_circle(c, r * 0.42, tint)
				draw_arc(c, r * 0.88, 0.0, TAU, 24, tint, 1.8, true)
			"cam_tp":
				draw_rect(Rect2(c - Vector2(r, r * 0.62), Vector2(r * 2.0, r * 1.24)), tint, false, stroke)
				draw_circle(c, r * 0.36, tint)
			"cam_fp":
				draw_arc(c, r * 0.92, deg_to_rad(20.0), deg_to_rad(160.0), 16, tint, stroke, true)
				draw_arc(c, r * 0.92, deg_to_rad(200.0), deg_to_rad(340.0), 16, tint, stroke, true)
				draw_circle(c, r * 0.30, tint)
			"bag":
				draw_rect(Rect2(c - Vector2(r * 0.78, r * 0.46), Vector2(r * 1.56, r * 1.18)), tint, false, stroke)
				draw_arc(c + Vector2(0.0, -r * 0.46), r * 0.42, PI, TAU, 12, tint, stroke, true)
			"exit":
				draw_rect(Rect2(c - Vector2(r * 0.82, r * 0.82), Vector2(r * 1.0, r * 1.64)), tint, false, stroke)
				draw_line(c + Vector2(-r * 0.12, 0.0), c + Vector2(r * 0.92, 0.0), tint, stroke, true)
				draw_polyline(PackedVector2Array([c + Vector2(r * 0.48, -r * 0.42), c + Vector2(r * 0.92, 0.0), c + Vector2(r * 0.48, r * 0.42)]), tint, stroke, true)
			"headlights":
				draw_arc(c + Vector2(r * 0.12, 0.0), r * 0.68, PI * 0.5, PI * 1.5, 16, tint, stroke, true)
				draw_line(c + Vector2(r * 0.12, -r * 0.68), c + Vector2(r * 0.12, r * 0.68), tint, stroke, true)
				for dy in [-r * 0.45, 0.0, r * 0.45]:
					draw_line(c + Vector2(r * 0.36, dy), c + Vector2(r * 0.96, dy + 1.4), tint, 1.8, true)
			"ind_l":
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-r * 0.82, 0.0),
					c + Vector2(r * 0.38, -r * 0.68),
					c + Vector2(r * 0.38, r * 0.68)
				]), tint)
			"ind_r":
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(r * 0.82, 0.0),
					c + Vector2(-r * 0.38, -r * 0.68),
					c + Vector2(-r * 0.38, r * 0.68)
				]), tint)
			"recover":
				draw_arc(c, r * 0.72, deg_to_rad(-30.0), deg_to_rad(250.0), 20, tint, stroke, true)
				draw_polyline(PackedVector2Array([c + Vector2(r * 0.28, -r * 0.94), c + Vector2(r * 0.70, -r * 0.42), c + Vector2(r * 0.14, -r * 0.32)]), tint, stroke, true)
			"handbrake":
				draw_arc(c, r * 0.82, 0.0, TAU, 24, tint, stroke, true)
				draw_line(c + Vector2(-r * 0.32, r * 0.44), c + Vector2(-r * 0.32, -r * 0.44), tint, stroke, true)
				draw_arc(c + Vector2(-r * 0.04, -r * 0.14), r * 0.28, -PI * 0.5, PI * 0.5, 10, tint, stroke, true)
			"gas":
				# Angled ribbed accelerator pedal silhouette
				var w: float = size.x * 0.34
				var h: float = size.y * 0.44
				var p := PackedVector2Array([
					c + Vector2(-w * 0.75, -h * 0.72),
					c + Vector2( w * 0.75, -h * 0.72),
					c + Vector2( w * 0.88,  h * 0.62),
					c + Vector2(-w * 0.88,  h * 0.62)
				])
				draw_polyline(PackedVector2Array([p[0], p[1], p[2], p[3], p[0]]), tint, 1.8, true)
				for ry in [-0.36, -0.04, 0.28]:
					draw_line(c + Vector2(-w * 0.56, h * ry), c + Vector2(w * 0.56, h * ry), Color(tint.r, tint.g, tint.b, 0.68), 2.2, true)
			"brake":
				var bw: float = size.x * 0.42
				var bh: float = size.y * 0.34
				draw_rect(Rect2(c - Vector2(bw * 0.5, bh * 0.55), Vector2(bw, bh)), tint, false, 2.0)
				for rx in [-bw * 0.26, 0.0, bw * 0.26]:
					draw_line(c + Vector2(rx, -bh * 0.32), c + Vector2(rx, bh * 0.24), Color(tint.r, tint.g, tint.b, 0.72), 2.2, true)
			"reverse":
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.7, -r * 0.4),
					c + Vector2(0.0, r * 0.52),
					c + Vector2(r * 0.7, -r * 0.4)
				]), tint, stroke + 0.3, true)
			"settings":
				draw_arc(c, r * 0.42, 0.0, TAU, 16, tint, stroke, true)
				for k in range(8):
					var a: float = float(k) * TAU / 8.0
					draw_line(c + Vector2(cos(a), sin(a)) * (r * 0.52), c + Vector2(cos(a), sin(a)) * (r * 0.90), tint, 2.4, true)
			"zoom_in":
				draw_line(c + Vector2(-r * 0.62, 0.0), c + Vector2(r * 0.62, 0.0), tint, stroke, true)
				draw_line(c + Vector2(0.0, -r * 0.62), c + Vector2(0.0, r * 0.62), tint, stroke, true)
			"zoom_out":
				draw_line(c + Vector2(-r * 0.62, 0.0), c + Vector2(r * 0.62, 0.0), tint, stroke, true)

		if label_text != "":
			var font: Font = ThemeDB.fallback_font
			if font != null:
				var fsz: int = 12 if minf(size.x, size.y) >= 72.0 else 10
				var tw: float = font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
				draw_string(font, Vector2((size.x - tw) * 0.5, size.y - (10.0 if fsz >= 12 else 7.0)), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(tint.r, tint.g, tint.b, 0.96))


class SpeedometerCluster:
	extends Control
	## Clean automotive digital gauge pod: curved RPM arc, bold KM/H, gear badge & real states ONLY.
	## Zero fake fuel or damage indicators.
	var speed_kmh: float = 0.0
	var gear_text: String = "N"
	var rpm_ratio: float = 0.18
	var surface_text: String = "ASPHALT"
	var headlights_on: bool = false
	var handbrake_on: bool = false
	var ind_mode: int = 0
	var ind_blink: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_values(kmh: float, gear: String, surface: String, rpm: float, hl_on: bool, hb_on: bool, imode: int, iblink: bool) -> void:
		speed_kmh = kmh
		gear_text = gear
		surface_text = surface.to_upper()
		rpm_ratio = clampf(rpm, 0.0, 1.0)
		headlights_on = hl_on
		handbrake_on = hb_on
		ind_mode = imode
		ind_blink = iblink
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var c := Vector2(w * 0.5, h * 0.72)
		var r_arc: float = minf(w * 0.42, h * 0.62)

		# Sleek dark rounded translucent dashboard card
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.038, 0.048, 0.062, 0.80), true)
		draw_rect(Rect2(Vector2.ONE * 0.5, size - Vector2.ONE), Color(0.86, 0.64, 0.24, 0.36), false, 1.2)

		# Segmented curved RPM arc (left -205 deg to right +25 deg)
		var start_a: float = deg_to_rad(185.0)
		var span_a: float = deg_to_rad(170.0)
		var segs: int = 18
		for i in range(segs):
			var t0: float = float(i) / float(segs)
			var t1: float = (float(i) + 0.76) / float(segs)
			var a0: float = start_a + t0 * span_a
			var a1: float = start_a + t1 * span_a
			var lit: bool = t0 <= rpm_ratio
			var sc := Color(0.24, 0.28, 0.30, 0.36)
			if lit:
				if t0 < 0.62:
					sc = Color(0.30, 0.84, 0.54, 0.94)
				elif t0 < 0.82:
					sc = Color(0.95, 0.68, 0.20, 0.96)
				else:
					sc = Color(0.96, 0.30, 0.24, 0.98)
			draw_arc(c, r_arc, a0, a1, 4, sc, 4.4, true)

		var font: Font = ThemeDB.fallback_font
		if font == null:
			return

		# Bold centered digital KM/H readout
		var spd_str: String = "%d" % int(round(speed_kmh))
		var spd_w: float = font.get_string_size(spd_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
		draw_string(font, Vector2(c.x - spd_w * 0.5 - 14.0, c.y - 8.0), spd_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, COL_TEXT)

		# Gear badge + KM/H micro-unit beside digits
		draw_rect(Rect2(Vector2(c.x + 28.0, c.y - 36.0), Vector2(26.0, 24.0)), Color(0.90, 0.64, 0.22, 0.26), true)
		draw_rect(Rect2(Vector2(c.x + 28.0, c.y - 36.0), Vector2(26.0, 24.0)), Color(0.94, 0.68, 0.24, 0.88), false, 1.4)
		var gw: float = font.get_string_size(gear_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(font, Vector2(c.x + 41.0 - gw * 0.5, c.y - 18.0), gear_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, COL_AMBER)
		draw_string(font, Vector2(c.x + 25.0, c.y - 1.0), "KM/H", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_MUTED)

		# Turn indicator triangles
		var l_col := Color(1.0, 0.72, 0.14, 1.0) if (ind_mode == -1 and ind_blink) else Color(0.28, 0.32, 0.32, 0.38)
		var r_col := Color(1.0, 0.72, 0.14, 1.0) if (ind_mode == 1 and ind_blink) else Color(0.28, 0.32, 0.32, 0.38)
		draw_colored_polygon(PackedVector2Array([Vector2(14.0, 20.0), Vector2(28.0, 12.0), Vector2(28.0, 28.0)]), l_col)
		draw_colored_polygon(PackedVector2Array([Vector2(w - 14.0, 20.0), Vector2(w - 28.0, 12.0), Vector2(w - 28.0, 28.0)]), r_col)

		# Bottom real status strip: HL, HB, Surface
		var hl_col: Color = Color(0.98, 0.86, 0.40, 0.98) if headlights_on else Color(0.45, 0.48, 0.48, 0.50)
		var hb_col: Color = Color(0.96, 0.30, 0.26, 0.98) if handbrake_on else Color(0.45, 0.48, 0.48, 0.46)
		draw_string(font, Vector2(16.0, h - 10.0), "HL", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, hl_col)
		var sw: float = font.get_string_size(surface_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(font, Vector2((w - sw) * 0.5, h - 10.0), surface_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_MUTED)
		draw_string(font, Vector2(w - 34.0, h - 10.0), "HB", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, hb_col)


class CompassStrip:
	extends Control
	## Lightweight scrolling cardinal compass bar (vector-only, zero texture cost).
	var heading_deg: float = 0.0 # 0=N, 90=E, 180=S, 270=W

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(272, 28)
		clip_contents = true

	func set_heading(yaw_rad: float) -> void:
		# Godot yaw=0 looks North (-Z), positive yaw turns CCW toward West (-X).
		var deg: float = fposmod(-rad_to_deg(yaw_rad), 360.0)
		if absf(deg - heading_deg) > 0.35 or (deg < 0.5 and heading_deg > 359.0):
			heading_deg = deg
			queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var cx: float = w * 0.5
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.038, 0.050, 0.062, 0.72), true)
		draw_rect(Rect2(Vector2.ONE * 0.5, size - Vector2.ONE), Color(0.68, 0.72, 0.68, 0.28), false, 1.0)
		var font: Font = ThemeDB.fallback_font
		var px_per_deg: float = w / 120.0
		var ticks: Array = [
			[0, "N"], [45, "NE"], [90, "E"], [135, "SE"],
			[180, "S"], [225, "SW"], [270, "W"], [315, "NW"]
		]
		for deg_i in range(0, 360, 15):
			var diff: float = wrapf(float(deg_i) - heading_deg, -180.0, 180.0)
			if absf(diff) > 64.0:
				continue
			var x: float = cx + diff * px_per_deg
			var edge_a: float = clampf(1.0 - absf(diff) / 62.0, 0.12, 1.0)
			var is_major: bool = (deg_i % 45) == 0
			var tick_h: float = 5.0 if is_major else 3.0
			draw_line(Vector2(x, h - 1.0), Vector2(x, h - 1.0 - tick_h), Color(0.84, 0.86, 0.80, (0.72 if is_major else 0.34) * edge_a), 1.0, true)
		if font != null:
			for tk in ticks:
				var td: float = float(tk[0])
				var lbl: String = str(tk[1])
				var diff: float = wrapf(td - heading_deg, -180.0, 180.0)
				if absf(diff) > 58.0:
					continue
				var x: float = cx + diff * px_per_deg
				var edge_a: float = clampf(1.0 - absf(diff) / 56.0, 0.18, 1.0)
				var is_card: bool = lbl.length() == 1
				var fsz: int = 12 if is_card else 9
				var col: Color = Color(0.98, 0.70, 0.24, edge_a) if lbl == "N" else (Color(0.96, 0.95, 0.90, edge_a) if is_card else Color(0.76, 0.80, 0.78, edge_a * 0.90))
				var tw: float = font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
				draw_string(font, Vector2(x - tw * 0.5, 16.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, col)
		# Center amber reference chevron
		draw_colored_polygon(PackedVector2Array([Vector2(cx - 5.0, 0.0), Vector2(cx + 5.0, 0.0), Vector2(cx, 6.0)]), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.98))

