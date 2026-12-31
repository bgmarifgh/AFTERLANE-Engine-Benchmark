class_name TouchControlHUD
extends Control

## AFTERLANE Phase 6 — Repaired Multi-Touch Racing Control Layer
## - Handles InputEventScreenTouch / InputEventScreenDrag in _input() (not _gui_input())
##   so Android multi-touch delivers independent finger IDs reliably on Godot 4.4.
## - Ignores DEVICE_ID_EMULATION mouse events to prevent single-touch emulation from
##   double-firing or cancelling active steering/pedals.
## - Uses canvas-inverse transform hit-testing so hud_scale, safe areas, and aspect ratios
##   always match visual bounds pixel-accurately.
## - Handles ev.canceled, focus loss, and pause reliably so inputs never stick.
## - Passes taps cleanly through to native HUD buttons, drawers, and minimap.
## - Vehicle-only: NO walking, NO exiting, NO on-foot controls.

signal camera_cycle_pressed()
signal headlights_pressed()
signal indicator_pressed(mode: int)
signal gear_shift_pressed(delta_gear: int)
signal recover_pressed()
signal zoom_delta_pressed(delta_zoom: float)
signal camera_look_dragged(delta_px: Vector2)
signal control_offset_committed(key: String, offset: Vector2)

const COL_BG := Color(0.042, 0.056, 0.074, 0.80)
const COL_BG_ACTIVE := Color(0.96, 0.65, 0.14, 0.34)
const COL_BORDER := Color(0.76, 0.82, 0.88, 0.34)
const COL_BORDER_ACTIVE := Color(0.96, 0.65, 0.14, 0.96)
const COL_GAS := Color(0.18, 0.86, 0.48, 0.96)
const COL_BRAKE := Color(0.96, 0.28, 0.24, 0.96)
const COL_REV := Color(0.96, 0.66, 0.18, 0.96)
const COL_HB := Color(0.98, 0.42, 0.16, 0.96)
const COL_TEXT := Color(0.96, 0.97, 0.98, 0.96)

const PEDAL_GROUP_BASE_W: float = 236.0
const PEDAL_GROUP_BASE_H: float = 174.0

var wheel: HudWidgets.SteeringWheelControl
var wheel_holder: Control
var pedal_group: Control
var action_strip: HBoxContainer
var gear_strip: HBoxContainer

var _btn_gas: _PedalBtn
var _btn_brake: _PedalBtn
var _btn_rev: _PedalBtn
var _btn_hb: _PedalBtn
var _btn_horn: _ActionBtn
var _btn_cam: _ActionBtn
var _btn_hl: _ActionBtn
var _btn_ind_l: _ActionBtn
var _btn_ind_r: _ActionBtn
var _btn_g_up: _ActionBtn
var _btn_g_dn: _ActionBtn
var _btn_zoom_out: _ActionBtn
var _btn_zoom_in: _ActionBtn
var _btn_rec: _ActionBtn

# External gating supplied by RacingHUD so drawers/world-map/results always own input cleanly
var input_blocked: bool = false
var blocking_ui_controls: Array[Control] = []

# Active touch/mouse input states (strictly released on up/cancel/pause/focus-loss)
var _steer_value: float = 0.0
var _gas_val: float = 0.0
var _brake_val: float = 0.0
var _rev_val: float = 0.0
var _hb_val: float = 0.0
var _horn_active: bool = false

# Per-pointer routing keyed strictly by hardware finger index so multi-touch never collides
var _touch_roles: Dictionary = {} # touch_id: int -> String
var _mouse_role: String = ""
var _last_look_pos: Dictionary = {} # touch_id: int -> Vector2
var _mouse_look_pos: Vector2 = Vector2.ZERO

# Settings & Layout Edit mode
var _handedness: int = HUDSettings.Handedness.RIGHT_HANDED
var _hud_scale: float = 1.0
var _layout_edit_mode: bool = false
var _wheel_offset: Vector2 = Vector2.ZERO
var _pedals_offset: Vector2 = Vector2.ZERO
var _edit_drag_start: Vector2 = Vector2.ZERO
var _edit_start_offset: Vector2 = Vector2.ZERO
var _edit_hint_label: Label
var _safe_left: float = 14.0
var _safe_right: float = 14.0
var _safe_bottom: float = 14.0
var _safe_top: float = 10.0

func _ready() -> void:
	# MOUSE_FILTER_IGNORE lets native Buttons, drawers, and minimap always receive GUI events directly.
	# Multi-touch driving controls are handled explicitly in _input() via InputEventScreenTouch/Drag.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_controls()
	apply_layout(Vector2(1280, 720))

func _build_controls() -> void:
	# --- Steering Wheel Holder ---
	wheel_holder = Control.new()
	wheel_holder.name = "SteeringWheelHolder"
	wheel_holder.size = Vector2(188, 188)
	wheel_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wheel_holder)

	wheel = HudWidgets.SteeringWheelControl.new()
	wheel.name = "RacingSteeringWheel"
	wheel.size = Vector2(188, 188)
	wheel_holder.add_child(wheel)

	# --- Pedal Cluster (HB / REV / BRK / GAS — all positive local coords, zero clipping) ---
	pedal_group = Control.new()
	pedal_group.name = "PedalGroup"
	pedal_group.size = Vector2(PEDAL_GROUP_BASE_W, PEDAL_GROUP_BASE_H)
	pedal_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pedal_group)

	_btn_hb = _make_pedal("handbrake", "HB", Vector2(2, 62), Vector2(54, 104), COL_HB)
	_btn_brake = _make_pedal("brake", "BRK", Vector2(64, 10), Vector2(74, 100), COL_BRAKE)
	_btn_rev = _make_pedal("reverse", "REV", Vector2(64, 118), Vector2(74, 48), COL_REV)
	_btn_gas = _make_pedal("gas", "GAS", Vector2(148, 10), Vector2(82, 156), COL_GAS)

	# --- Manual Gear Shift Strip (G- / G+) ---
	gear_strip = HBoxContainer.new()
	gear_strip.name = "GearShiftStrip"
	gear_strip.add_theme_constant_override("separation", 6)
	gear_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gear_strip)

	_btn_g_dn = _make_action_btn("", "G-", Vector2(52, 50))
	_btn_g_dn.pressed.connect(func() -> void:
		if not _layout_edit_mode:
			gear_shift_pressed.emit(-1)
	)
	gear_strip.add_child(_btn_g_dn)

	_btn_g_up = _make_action_btn("", "G+", Vector2(52, 50))
	_btn_g_up.pressed.connect(func() -> void:
		if not _layout_edit_mode:
			gear_shift_pressed.emit(1)
	)
	gear_strip.add_child(_btn_g_up)

	# --- Utility Action Strip (IND L, HL, IND R, HORN, CAM, Z-, Z+, REC) ---
	action_strip = HBoxContainer.new()
	action_strip.name = "VehicleActionStrip"
	action_strip.add_theme_constant_override("separation", 6)
	action_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(action_strip)

	_btn_ind_l = _make_action_btn("ind_l", "", Vector2(48, 48))
	_btn_ind_l.pressed.connect(func() -> void:
		if not _layout_edit_mode:
			indicator_pressed.emit(-1)
	)
	action_strip.add_child(_btn_ind_l)

	_btn_hl = _make_action_btn("headlights", "HL", Vector2(48, 48))
	_btn_hl.pressed.connect(func() -> void:
		if not _layout_edit_mode:
			headlights_pressed.emit()
	)
	action_strip.add_child(_btn_hl)

	_btn_ind_r = _make_action_btn("ind_r", "", Vector2(48, 48))
	_btn_ind_r.pressed.connect(func() -> void:
		if not _layout_edit_mode:
			indicator_pressed.emit(1)
	)
	action_strip.add_child(_btn_ind_r)

	# Momentary hold button driven via _input() multi-touch routing (ignore mouse_filter to prevent double trigger)
	_btn_horn = _make_action_btn("", "HRN", Vector2(50, 48))
	_btn_horn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_strip.add_child(_btn_horn)

	_btn_cam = _make_action_btn("cam_tp", "CAM", Vector2(52, 48))
	_btn_cam.pressed.connect(func() -> void:
		if not _layout_edit_mode:
			camera_cycle_pressed.emit()
	)
	action_strip.add_child(_btn_cam)

	_btn_zoom_out = _make_action_btn("zoom_out", "", Vector2(48, 48))
	_btn_zoom_out.pressed.connect(func() -> void:
		if not _layout_edit_mode:
			zoom_delta_pressed.emit(1.1)
	)
	action_strip.add_child(_btn_zoom_out)

	_btn_zoom_in = _make_action_btn("zoom_in", "", Vector2(48, 48))
	_btn_zoom_in.pressed.connect(func() -> void:
		if not _layout_edit_mode:
			zoom_delta_pressed.emit(-1.1)
	)
	action_strip.add_child(_btn_zoom_in)

	_btn_rec = _make_action_btn("recover", "REC", Vector2(50, 48))
	_btn_rec.pressed.connect(func() -> void:
		if not _layout_edit_mode:
			recover_pressed.emit()
	)
	action_strip.add_child(_btn_rec)

	# --- Layout Edit Banner ---
	_edit_hint_label = Label.new()
	_edit_hint_label.text = "LAYOUT EDIT: Drag steering wheel or pedals"
	_edit_hint_label.add_theme_font_size_override("font_size", 14)
	_edit_hint_label.add_theme_color_override("font_color", Color(0.98, 0.78, 0.28, 0.98))
	_edit_hint_label.visible = false
	_edit_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_edit_hint_label)

func _make_pedal(icon_kind: String, label_txt: String, pos: Vector2, sz: Vector2, accent: Color) -> _PedalBtn:
	var p := _PedalBtn.new()
	p.position = pos
	p.size = sz
	p.label_text = label_txt
	p.accent_color = accent
	p.icon_kind = icon_kind
	pedal_group.add_child(p)
	return p

func _make_action_btn(icon_kind: String, label_txt: String, min_sz: Vector2) -> _ActionBtn:
	var b := _ActionBtn.new()
	b.custom_minimum_size = min_sz
	b.size = min_sz
	b.icon_kind = icon_kind
	b.label_text = label_txt
	b.focus_mode = Control.FOCUS_NONE
	return b

func set_safe_margins(left: float, top: float, right: float, bottom: float) -> void:
	_safe_left = left
	_safe_top = top
	_safe_right = right
	_safe_bottom = bottom

func set_input_blocked(blocked: bool) -> void:
	if input_blocked == blocked:
		return
	input_blocked = blocked
	if blocked:
		release_all_inputs()

func set_blocking_ui_controls(controls: Array[Control]) -> void:
	blocking_ui_controls = controls

func apply_settings(settings: HUDSettings, vp_size: Vector2) -> void:
	_handedness = settings.handedness
	_hud_scale = settings.hud_scale
	_wheel_offset = settings.get_control_offset("wheel")
	_pedals_offset = settings.get_control_offset("pedals")
	if wheel != null:
		wheel.sensitivity = settings.steer_sensitivity
	apply_layout(vp_size)

func set_layout_edit_mode(enabled: bool) -> void:
	_layout_edit_mode = enabled
	release_all_inputs()
	if _edit_hint_label != null:
		_edit_hint_label.visible = enabled
	queue_redraw()

func set_gear_controls_visible(show_gears: bool) -> void:
	if gear_strip != null:
		gear_strip.visible = show_gears

func set_status_highlights(headlights_on: bool, indicator_mode: int, camera_label: String) -> void:
	if _btn_hl != null:
		_btn_hl.set_lit(headlights_on, Color(0.32, 0.78, 1.0, 0.96))
	if _btn_ind_l != null:
		_btn_ind_l.set_lit(indicator_mode == -1, Color(0.17, 0.90, 0.50, 0.98))
	if _btn_ind_r != null:
		_btn_ind_r.set_lit(indicator_mode == 1, Color(0.17, 0.90, 0.50, 0.98))
	if _btn_cam != null:
		_btn_cam.set_label_text(camera_label.left(3))

func apply_layout(vp_size: Vector2) -> void:
	if wheel_holder == null or pedal_group == null:
		return
	var sc: float = clampf(_hud_scale, 0.75, 1.30)
	var wheel_sz: float = clampf(minf(vp_size.x, vp_size.y) * 0.255 * sc, 148.0, 224.0)
	wheel_holder.size = Vector2(wheel_sz, wheel_sz)
	wheel.size = Vector2(wheel_sz, wheel_sz)
	pedal_group.scale = Vector2(sc, sc)
	var pg_w: float = PEDAL_GROUP_BASE_W * sc
	var pg_h: float = PEDAL_GROUP_BASE_H * sc

	var left_hand: bool = (_handedness == HUDSettings.Handedness.LEFT_HANDED)
	if left_hand:
		wheel_holder.position = Vector2(vp_size.x - _safe_right - wheel_sz - 12.0, vp_size.y - _safe_bottom - wheel_sz - 10.0) + _wheel_offset
		pedal_group.position = Vector2(_safe_left + 12.0, vp_size.y - _safe_bottom - pg_h - 8.0) + _pedals_offset
		gear_strip.position = Vector2(_safe_left + 16.0, vp_size.y - _safe_bottom - pg_h - 66.0) + _pedals_offset
	else:
		wheel_holder.position = Vector2(_safe_left + 12.0, vp_size.y - _safe_bottom - wheel_sz - 10.0) + _wheel_offset
		pedal_group.position = Vector2(vp_size.x - _safe_right - pg_w - 12.0, vp_size.y - _safe_bottom - pg_h - 8.0) + _pedals_offset
		gear_strip.position = Vector2(vp_size.x - _safe_right - 124.0, vp_size.y - _safe_bottom - pg_h - 66.0) + _pedals_offset

	# Strictly clamp inside Android safe area bounds across all aspect ratios
	wheel_holder.position.x = clampf(wheel_holder.position.x, _safe_left + 4.0, maxf(_safe_left + 4.0, vp_size.x - _safe_right - wheel_sz - 4.0))
	wheel_holder.position.y = clampf(wheel_holder.position.y, _safe_top + 48.0, maxf(_safe_top + 48.0, vp_size.y - _safe_bottom - wheel_sz - 4.0))
	pedal_group.position.x = clampf(pedal_group.position.x, _safe_left + 4.0, maxf(_safe_left + 4.0, vp_size.x - _safe_right - pg_w - 4.0))
	pedal_group.position.y = clampf(pedal_group.position.y, _safe_top + 56.0, maxf(_safe_top + 56.0, vp_size.y - _safe_bottom - pg_h - 4.0))

	var gear_w: float = maxf(gear_strip.get_combined_minimum_size().x, 110.0)
	var gear_h: float = maxf(gear_strip.get_combined_minimum_size().y, 50.0)
	gear_strip.position.x = clampf(gear_strip.position.x, _safe_left + 4.0, maxf(_safe_left + 4.0, vp_size.x - _safe_right - gear_w - 4.0))
	gear_strip.position.y = clampf(gear_strip.position.y, _safe_top + 48.0, maxf(_safe_top + 48.0, pedal_group.position.y - gear_h - 6.0))

	# Action strip sits centered along bottom safe zone between wheel and pedals
	var strip_w: float = action_strip.get_combined_minimum_size().x
	var avail_w: float = maxf(240.0, vp_size.x - _safe_left - _safe_right - wheel_sz - pg_w - 40.0)
	var strip_sc: float = clampf(avail_w / maxf(strip_w, 1.0), 0.72, 1.0)
	action_strip.scale = Vector2(strip_sc, strip_sc)
	var eff_sw: float = strip_w * strip_sc
	var eff_sh: float = 48.0 * strip_sc
	action_strip.position = Vector2(
		clampf((vp_size.x - eff_sw) * 0.5, _safe_left + 4.0, maxf(_safe_left + 4.0, vp_size.x - _safe_right - eff_sw - 4.0)),
		clampf(vp_size.y - _safe_bottom - eff_sh - 6.0, _safe_top + 48.0, vp_size.y - eff_sh - 4.0)
	)

	if _edit_hint_label != null:
		_edit_hint_label.position = Vector2((vp_size.x - 320.0) * 0.5, _safe_top + 48.0)

func release_all_inputs() -> void:
	_touch_roles.clear()
	_last_look_pos.clear()
	_mouse_role = ""
	if wheel != null:
		wheel.reset()
	_gas_val = 0.0
	_brake_val = 0.0
	_rev_val = 0.0
	_hb_val = 0.0
	_horn_active = false
	_steer_value = 0.0
	_sync_pedal_visuals()

func get_active_touch_count() -> int:
	return _touch_roles.size()

func is_gas_pressed() -> bool:
	return _gas_val > 0.5

func is_brake_pressed() -> bool:
	return _brake_val > 0.5

func is_steer_active() -> bool:
	return wheel != null and wheel.active

func _sync_pedal_visuals() -> void:
	if _btn_gas != null: _btn_gas.set_pressed_visual(_gas_val > 0.1)
	if _btn_brake != null: _btn_brake.set_pressed_visual(_brake_val > 0.1)
	if _btn_rev != null: _btn_rev.set_pressed_visual(_rev_val > 0.1)
	if _btn_hb != null: _btn_hb.set_pressed_visual(_hb_val > 0.1)
	if _btn_horn != null: _btn_horn.set_lit(_horn_active, Color(0.96, 0.65, 0.14, 0.96))

func _recompute_hold_values() -> void:
	var gas_on: bool = (_mouse_role == "gas")
	var brk_on: bool = (_mouse_role == "brake")
	var rev_on: bool = (_mouse_role == "rev")
	var hb_on: bool = (_mouse_role == "hb")
	var hrn_on: bool = (_mouse_role == "horn")
	for tid in _touch_roles:
		var role: String = str(_touch_roles[tid])
		if role == "gas": gas_on = true
		elif role == "brake": brk_on = true
		elif role == "rev": rev_on = true
		elif role == "hb": hb_on = true
		elif role == "horn": hrn_on = true
	_gas_val = 1.0 if gas_on else 0.0
	_brake_val = 1.0 if brk_on else 0.0
	_rev_val = 1.0 if rev_on else 0.0
	_hb_val = 1.0 if hb_on else 0.0
	_horn_active = hrn_on
	_sync_pedal_visuals()

func _hit_test_control(ctrl: Control, screen_pos: Vector2, pad: float = 8.0) -> bool:
	if ctrl == null or not ctrl.is_visible_in_tree():
		return false
	# Canvas-inverse hit-test accurately reflects parent scale (hud_scale), offsets, and stretch modes.
	var inv: Transform2D = ctrl.get_global_transform_with_canvas().affine_inverse()
	var local_p: Vector2 = inv * screen_pos
	return Rect2(Vector2.ZERO, ctrl.size).grow(pad).has_point(local_p)

func _is_point_on_native_ui(screen_pos: Vector2) -> bool:
	# Native Buttons inside action_strip / gear_strip (except _btn_horn which is hold-routed via _input)
	var native_btns: Array[Control] = [_btn_ind_l, _btn_hl, _btn_ind_r, _btn_cam, _btn_zoom_out, _btn_zoom_in, _btn_rec, _btn_g_dn, _btn_g_up]
	for b in native_btns:
		if _hit_test_control(b, screen_pos, 2.0):
			return true
	for c in blocking_ui_controls:
		if _hit_test_control(c, screen_pos, 2.0):
			return true
	return false

func _pick_role(screen_pos: Vector2) -> String:
	if _layout_edit_mode:
		if wheel != null and wheel.contains_screen_point(screen_pos, 20.0):
			return "edit_wheel"
		if _hit_test_control(pedal_group, screen_pos, 18.0):
			return "edit_pedals"
		return ""
	# Never steal taps meant for native UI buttons, minimap, or drawers
	if _is_point_on_native_ui(screen_pos):
		return ""
	# Driving pedals take strict priority with generous touch slop for thumbs
	if _hit_test_control(_btn_gas, screen_pos, 12.0): return "gas"
	if _hit_test_control(_btn_brake, screen_pos, 10.0): return "brake"
	if _hit_test_control(_btn_rev, screen_pos, 10.0): return "rev"
	if _hit_test_control(_btn_hb, screen_pos, 10.0): return "hb"
	if _hit_test_control(_btn_horn, screen_pos, 6.0): return "horn"
	if wheel != null and wheel.contains_screen_point(screen_pos, 22.0):
		return "wheel"
	return "look"

func _handle_pointer_down(is_mouse: bool, pointer_id: int, pos: Vector2) -> bool:
	var role: String = _pick_role(pos)
	if role.is_empty():
		return false
	if is_mouse:
		_mouse_role = role
	else:
		_touch_roles[pointer_id] = role

	if role == "wheel" and wheel != null:
		wheel.start_drag(pointer_id, pos, is_mouse)
	elif role == "look":
		if is_mouse:
			_mouse_look_pos = pos
		else:
			_last_look_pos[pointer_id] = pos
	elif role == "edit_wheel":
		_edit_drag_start = pos
		_edit_start_offset = _wheel_offset
	elif role == "edit_pedals":
		_edit_drag_start = pos
		_edit_start_offset = _pedals_offset
	_recompute_hold_values()
	return true

func _handle_pointer_up(is_mouse: bool, pointer_id: int) -> bool:
	var role_up: String = ""
	if is_mouse:
		if _mouse_role.is_empty():
			return false
		role_up = _mouse_role
		_mouse_role = ""
	else:
		if not _touch_roles.has(pointer_id):
			return false
		role_up = str(_touch_roles[pointer_id])
		_touch_roles.erase(pointer_id)
		_last_look_pos.erase(pointer_id)

	if role_up == "wheel" and wheel != null:
		if (is_mouse and wheel._mouse_active) or (not is_mouse and wheel.touch_id == pointer_id):
			wheel.end_drag()
	elif role_up == "edit_wheel":
		control_offset_committed.emit("wheel", _wheel_offset)
	elif role_up == "edit_pedals":
		control_offset_committed.emit("pedals", _pedals_offset)
	_recompute_hold_values()
	return true

func _handle_pointer_move(is_mouse: bool, pointer_id: int, pos: Vector2) -> bool:
	var role_d: String = ""
	if is_mouse:
		if _mouse_role.is_empty():
			return false
		role_d = _mouse_role
	else:
		if not _touch_roles.has(pointer_id):
			return false
		role_d = str(_touch_roles[pointer_id])

	if role_d == "wheel" and wheel != null:
		if (is_mouse and wheel._mouse_active) or (not is_mouse and wheel.touch_id == pointer_id):
			wheel.update_drag(pos)
	elif role_d == "look":
		if is_mouse:
			var delta_m: Vector2 = pos - _mouse_look_pos
			_mouse_look_pos = pos
			camera_look_dragged.emit(delta_m)
		else:
			var prev: Vector2 = _last_look_pos.get(pointer_id, pos) as Vector2
			_last_look_pos[pointer_id] = pos
			camera_look_dragged.emit(pos - prev)
	elif role_d == "edit_wheel":
		_wheel_offset = _edit_start_offset + (pos - _edit_drag_start)
		apply_layout(get_viewport_rect().size)
	elif role_d == "edit_pedals":
		_pedals_offset = _edit_start_offset + (pos - _edit_drag_start)
		apply_layout(get_viewport_rect().size)
	return true

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or (input_blocked and not _layout_edit_mode):
		return

	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		if ev.pressed and not ev.canceled:
			if _handle_pointer_down(false, ev.index, ev.position):
				# Mark only driving-control touches handled; never swallow native UI taps
				var role: String = str(_touch_roles.get(ev.index, ""))
				if role != "look":
					get_viewport().set_input_as_handled()
		else:
			if _handle_pointer_up(false, ev.index):
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var evd := event as InputEventScreenDrag
		if _handle_pointer_move(false, evd.index, evd.position):
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		# Ignore Android's synthesized mouse event from finger 0 so it never collides with real touch IDs.
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _handle_pointer_down(true, -1, mb.position) and _mouse_role != "look":
					get_viewport().set_input_as_handled()
			else:
				_handle_pointer_up(true, -1)
	elif event is InputEventMouseMotion and not _mouse_role.is_empty():
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		_handle_pointer_move(true, -1, mm.position)

func step_controls(delta: float) -> void:
	if wheel != null:
		wheel.step_spring(delta)
		_steer_value = wheel.steer_value

func write_touch_input(out_input: VehicleInputState) -> void:
	out_input.steer = _steer_value
	out_input.throttle = _gas_val
	out_input.brake = _brake_val
	out_input.reverse = _rev_val
	out_input.handbrake = _hb_val
	out_input.horn_pressed = _horn_active

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release_all_inputs()

func _draw() -> void:
	if not _layout_edit_mode:
		return
	if wheel_holder != null:
		draw_rect(wheel_holder.get_rect().grow(6.0), Color(0.96, 0.65, 0.14, 0.72), false, 2.0)
	if pedal_group != null:
		var pr := Rect2(pedal_group.position, pedal_group.size * pedal_group.scale)
		draw_rect(pr.grow(6.0), Color(0.96, 0.65, 0.14, 0.72), false, 2.0)

class _PedalBtn:
	extends Control
	var label_text: String = ""
	var icon_kind: String = ""
	var accent_color: Color = Color(0.96, 0.65, 0.14, 0.96)
	var _pressed: bool = false
	var _icon: HudWidgets.VectorIconOverlay
	# Cached chamfered polygon buffers (zero allocations per redraw)
	var _poly: PackedVector2Array = PackedVector2Array()
	var _outline: PackedVector2Array = PackedVector2Array()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_icon = HudWidgets.VectorIconOverlay.new()
		_icon.icon_kind = icon_kind
		_icon.label_text = label_text
		_icon.tint = Color(0.96, 0.97, 0.98, 0.94)
		_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_icon)
		resized.connect(_rebuild_poly)
		_rebuild_poly()

	func _rebuild_poly() -> void:
		var w: float = size.x
		var h: float = size.y
		_poly = PackedVector2Array([
			Vector2(8.0, 0.0), Vector2(w, 0.0),
			Vector2(w, h - 8.0), Vector2(w - 8.0, h),
			Vector2(0.0, h), Vector2(0.0, 8.0)
		])
		_outline = _poly.duplicate()
		_outline.append(_poly[0])
		queue_redraw()

	func set_pressed_visual(pressed: bool) -> void:
		if _pressed == pressed:
			return
		_pressed = pressed
		if _icon != null:
			_icon.tint = accent_color if _pressed else Color(0.96, 0.97, 0.98, 0.94)
			_icon.queue_redraw()
		queue_redraw()

	func _draw() -> void:
		if _poly.is_empty():
			return
		var h: float = size.y
		var w: float = size.x
		var bg := Color(accent_color.r, accent_color.g, accent_color.b, 0.34) if _pressed else Color(0.04, 0.055, 0.072, 0.78)
		draw_colored_polygon(_poly, bg)
		draw_polyline(_outline, accent_color if _pressed else Color(0.76, 0.82, 0.88, 0.40), 2.2 if _pressed else 1.2, true)
		draw_line(Vector2(6.0, h - 3.0), Vector2(w - 10.0, h - 3.0), accent_color, 3.0 if _pressed else 1.8, true)

class _ActionBtn:
	extends Button
	var icon_kind: String = ""
	var label_text: String = ""
	var _lit: bool = false
	var _lit_color: Color = Color(0.96, 0.65, 0.14, 0.96)
	var _icon: HudWidgets.VectorIconOverlay

	func _ready() -> void:
		flat = true
		text = label_text if icon_kind.is_empty() else ""
		add_theme_font_size_override("font_size", 11)
		add_theme_color_override("font_color", Color(0.96, 0.97, 0.98, 0.96))
		if not icon_kind.is_empty():
			_icon = HudWidgets.VectorIconOverlay.new()
			_icon.icon_kind = icon_kind
			_icon.label_text = label_text
			_icon.tint = Color(0.96, 0.97, 0.98, 0.92)
			_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
			add_child(_icon)
		resized.connect(queue_redraw)

	func set_lit(lit: bool, color: Color) -> void:
		if _lit == lit and _lit_color == color:
			return
		_lit = lit
		_lit_color = color
		if _icon != null:
			_icon.tint = _lit_color if _lit else Color(0.96, 0.97, 0.98, 0.92)
			_icon.queue_redraw()
		add_theme_color_override("font_color", _lit_color if _lit else Color(0.96, 0.97, 0.98, 0.96))
		queue_redraw()

	func set_label_text(lbl: String) -> void:
		label_text = lbl
		if _icon != null:
			_icon.label_text = lbl
			_icon.queue_redraw()
		else:
			text = lbl

	func _draw() -> void:
		var r := Rect2(Vector2.ONE * 1.0, size - Vector2.ONE * 2.0)
		var bg := Color(_lit_color.r, _lit_color.g, _lit_color.b, 0.24) if _lit else Color(0.042, 0.056, 0.074, 0.80)
		if is_pressed():
			bg = Color(0.96, 0.65, 0.14, 0.30)
		draw_rect(r, bg, true)
		draw_rect(r, _lit_color if _lit else Color(0.76, 0.82, 0.88, 0.34), false, 1.5 if _lit else 1.0)
