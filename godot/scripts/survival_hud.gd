class_name SurvivalHud
extends CanvasLayer

signal interact_pressed
signal jump_pressed
signal toggle_camera_pressed
signal toggle_cycle_pressed
signal cycle_quality_pressed
signal zoom_delta(delta: float)
signal camera_drag(delta: Vector2)
signal start_benchmark_pressed
signal export_json_pressed
signal use_ration_pressed
signal use_water_pressed
signal use_medkit_pressed
signal user_interacted
signal exit_vehicle_pressed
signal vehicle_cam_pressed
signal toggle_headlights_pressed
signal recover_vehicle_pressed
signal weather_cycle_pressed
signal indicator_pressed(mode: int)
signal toggle_effects_pressed
signal toggle_bloom_pressed
signal toggle_reflections_pressed
signal hud_scale_changed(scale: float)

var move_vector: Vector2 = Vector2.ZERO
var sprint_active: bool = false

var drive_steer: float = 0.0 # Analog [-1 right, +1 left]
var drive_left: float = 0.0
var drive_right: float = 0.0
var drive_throttle: float = 0.0
var drive_brake: float = 0.0
var drive_reverse: float = 0.0
var drive_handbrake: float = 0.0
var steer_sensitivity: float = 1.0
var _driving_mode: bool = false
var _is_fp_saved: bool = false
var _hl_state: bool = false
var _hb_state: bool = false
var _ind_mode: int = 0
var _ind_blink: bool = false

# Theme palette (grounded dark translucent survival HUD)
const COL_SURFACE := Color(0.048, 0.062, 0.075, 0.76)
const COL_SURFACE_STRONG := Color(0.038, 0.050, 0.062, 0.90)
const COL_BORDER := Color(0.64, 0.68, 0.66, 0.34)
const COL_ACCENT := Color(0.92, 0.66, 0.22)
const COL_TEXT := Color(0.94, 0.93, 0.90)
const COL_MUTED := Color(0.68, 0.72, 0.70)

# Benchmark / diagnostics (hidden by default behind Settings drawer!)
var _metrics_panel: PanelContainer
var _metrics_label: Label
var _fps_chip: PanelContainer
var _fps_chip_label: Label
var _budget_bar: ProgressBar
var _budget_fill: StyleBoxFlat
var _show_full_perf: bool = false

# Settings / benchmark collapsible drawer
var _settings_panel: PanelContainer
var _settings_btn: Button
var _settings_open: bool = false
var _steer_sens_btn: Button

# Top-center minimal location / environment pill, compass strip & feedback
var _clock_label: Label
var _compass_strip: HudWidgets.CompassStrip
var _toast_label: Label
var _toast_timer: float = 0.0
var _prompt_label: Label
var _crosshair: ColorRect

# Top-left compact survival vitals (only existing SurvivalState bars)
var _vitals_panel: PanelContainer
var _hp_bar: ProgressBar
var _st_bar: ProgressBar
var _fd_bar: ProgressBar
var _wt_bar: ProgressBar

# Bag drawer (preserved)
var _bag_panel: PanelContainer
var _bag_counts_label: Label
var _eat_btn: Button
var _drink_btn: Button
var _heal_btn: Button
var _bag_open: bool = false

# On-foot controls (redesigned with vector icons + 360 analog thumbstick)
var _joystick: HudWidgets.AnalogJoystickControl
var _onfoot_right: VBoxContainer
var _zoom_out_btn: Button
var _zoom_in_btn: Button
var _cam_btn: Button
var _cam_icon: HudWidgets.VectorIconOverlay
var _sprint_btn: Button
var _sprint_icon: HudWidgets.VectorIconOverlay
var _interact_btn: Button
var _interact_icon: HudWidgets.VectorIconOverlay
var _interact_style: StyleBoxFlat

# Driving HUD (redesigned with analog steering wheel + handbrake + automotive speedo)
var _drive_left_panel: VBoxContainer
var _steer_wheel: HudWidgets.SteeringWheelControl
var _drive_right_panel: VBoxContainer
var _speedo: HudWidgets.SpeedometerCluster
var _drive_cam_btn: Button
var _drive_cam_icon: HudWidgets.VectorIconOverlay
var _lights_btn: Button
var _lights_icon: HudWidgets.VectorIconOverlay
var _ind_l_btn: Button
var _ind_r_btn: Button
var _drive_zoom_row: HBoxContainer

# Toolbar buttons moved inside collapsible Settings drawer
var _cycle_btn: Button
var _wx_btn: Button
var _qual_btn: Button
var _bench_btn: Button
var _fx_btn: Button
var _bloom_btn: Button
var _refl_btn: Button
var _hud_scale_btn: Button
const HUD_SCALE_STEPS: Array[float] = [0.85, 1.0, 1.15, 1.25]
var _hud_scale_idx: int = 1

# Upper-right minimap & full-screen interactive map
var minimap: Minimap
var _world_map_screen: WorldMapScreen
var _minimap_anchor: VBoxContainer
var _minimap_ctrl_row: HBoxContainer
var _minimap_expand_btn: Button
var _minimap_orient_btn: Button
var _minimap_minimized: bool = false
var _last_map_tap_ms: int = -1000

# Touch tracking (physically MUCH larger mobile-comfortable targets)
const JOY_SIZE_PX: float = 182.0
const WHEEL_SIZE_PX: float = 188.0
const STEER_SENS_STEPS: Array[float] = [0.7, 1.0, 1.25, 1.5]
var _steer_sens_idx: int = 1
var _drag_touch_id: int = -1
var _drag_last: Vector2 = Vector2.ZERO

const BTN_DEBOUNCE_MS: int = 120
const TOUCH_EMU_SUPPRESS_MS: int = 650
const BTN_TOUCH_PAD_PX: float = 6.0
var _touch_buttons: Array[Dictionary] = []
var _active_btn_touches: Dictionary = {}
var _last_btn_fire_ms: Dictionary = {}
var _last_touch_fire_ms: Dictionary = {}
var _drive_hold_buttons: Array[Dictionary] = []
var _held_drive_touches: Dictionary = {}
var _held_drive_mouse: Dictionary = {}
var _last_drive_touch_ms: Dictionary = {}
var _last_wheel_touch_ms: int = -1000

func _ready() -> void:
	_build_ui()

func _make_panel_style(bg: Color, border: Color, radius: int = 12, margin: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	return s

func _make_button(text: String, min_size: Vector2 = Vector2(56, 48), radius: int = 12) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	btn.focus_mode = Control.FOCUS_NONE
	btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	btn.add_theme_font_size_override("font_size", 11)
	btn.add_theme_color_override("font_color", COL_TEXT)
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.96, 0.86))
	btn.add_theme_stylebox_override("normal", _make_panel_style(COL_SURFACE, COL_BORDER, radius, 5))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.92, 0.66, 0.22, 0.44), Color(0.98, 0.80, 0.38, 0.94), radius, 5))
	btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.11, 0.14, 0.18, 0.86), Color(0.78, 0.68, 0.44, 0.68), radius, 5))
	return btn

func _make_icon_button(icon_kind: String, label_txt: String, min_size: Vector2, radius: int, bg: Color = COL_SURFACE, border: Color = COL_BORDER, tint: Color = COL_TEXT) -> Dictionary:
	var btn := _make_button("", min_size, radius)
	var style := _make_panel_style(bg, border, radius, 2)
	btn.add_theme_stylebox_override("normal", style)
	var ov := HudWidgets.VectorIconOverlay.new()
	ov.icon_kind = icon_kind
	ov.label_text = label_txt
	ov.tint = tint
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn.add_child(ov)
	return {"btn": btn, "icon": ov, "style": style}

func _register_button(btn: Button, action: Callable, id: String) -> void:
	var entry := {"btn": btn, "action": action, "id": id}
	_touch_buttons.append(entry)
	btn.pressed.connect(func(): _fire_button(entry, false))

func _is_btn_touch_active(id: String) -> bool:
	for k in _active_btn_touches.keys():
		var active: Dictionary = _active_btn_touches[k]
		if str(active["id"]) == id:
			return true
	return false

func _fire_button(entry: Dictionary, from_touch: bool) -> void:
	var id: String = str(entry["id"])
	var now_ms: int = Time.get_ticks_msec()
	if not from_touch:
		if _is_btn_touch_active(id):
			return
		var last_touch_ms: int = int(_last_touch_fire_ms.get(id, -1000))
		if now_ms - last_touch_ms < TOUCH_EMU_SUPPRESS_MS:
			return
	var prev_ms: int = int(_last_btn_fire_ms.get(id, -1000))
	if now_ms - prev_ms < BTN_DEBOUNCE_MS:
		return
	_last_btn_fire_ms[id] = now_ms
	if from_touch:
		_last_touch_fire_ms[id] = now_ms
	user_interacted.emit()
	var action: Callable = entry["action"]
	if action.is_valid():
		action.call()

func _make_stat_bar(parent: Control, label_txt: String, bar_color: Color, width: float = 104.0) -> ProgressBar:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.custom_minimum_size = Vector2(20, 12)
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.modulate = bar_color.lightened(0.32)
	row.add_child(lbl)

	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(width, 6)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", _make_panel_style(Color(0.03, 0.04, 0.05, 0.85), Color(0.28, 0.32, 0.34, 0.40), 3, 0))
	var fill := StyleBoxFlat.new()
	fill.bg_color = bar_color
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill)
	row.add_child(bar)
	return bar

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- TOP-LEFT: Compact Survival Status Card (only real SurvivalState vitals) ---
	_vitals_panel = PanelContainer.new()
	_vitals_panel.position = Vector2(14, 12)
	_vitals_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vitals_panel.add_theme_stylebox_override("panel", _make_panel_style(COL_SURFACE, COL_BORDER, 12, 9))
	root.add_child(_vitals_panel)

	var vbox_v := VBoxContainer.new()
	vbox_v.add_theme_constant_override("separation", 5)
	vbox_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vitals_panel.add_child(vbox_v)
	_hp_bar = _make_stat_bar(vbox_v, "HP", Color(0.88, 0.30, 0.28), 134.0)
	_st_bar = _make_stat_bar(vbox_v, "ST", Color(0.94, 0.72, 0.24), 134.0)
	var mini_row := HBoxContainer.new()
	mini_row.add_theme_constant_override("separation", 8)
	mini_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox_v.add_child(mini_row)
	_fd_bar = _make_stat_bar(mini_row, "FD", Color(0.56, 0.76, 0.36), 49.0)
	_wt_bar = _make_stat_bar(mini_row, "WT", Color(0.28, 0.72, 0.88), 49.0)

	# --- TOP-LEFT (below vitals): Optional Benchmark Diagnostics (OFF by default!) ---
	_metrics_panel = PanelContainer.new()
	_metrics_panel.position = Vector2(14, 80)
	_metrics_panel.visible = false
	_metrics_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_metrics_panel.add_theme_stylebox_override("panel", _make_panel_style(COL_SURFACE_STRONG, Color(0.92, 0.66, 0.22, 0.50), 8, 8))
	root.add_child(_metrics_panel)

	var mbox := VBoxContainer.new()
	mbox.add_theme_constant_override("separation", 4)
	mbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_metrics_panel.add_child(mbox)

	var mtitle := Label.new()
	mtitle.text = "AFTERLANE v0.13.0-pipeline · BENCHMARK"
	mtitle.add_theme_font_size_override("font_size", 10)
	mtitle.modulate = COL_ACCENT
	mbox.add_child(mtitle)

	_metrics_label = Label.new()
	_metrics_label.add_theme_font_size_override("font_size", 10)
	_metrics_label.text = "Initializing telemetry..."
	mbox.add_child(_metrics_label)

	_budget_bar = ProgressBar.new()
	_budget_bar.min_value = 0.0
	_budget_bar.max_value = 50.0
	_budget_bar.show_percentage = false
	_budget_bar.custom_minimum_size = Vector2(236, 6)
	_budget_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_budget_bar.add_theme_stylebox_override("background", _make_panel_style(Color(0.03, 0.04, 0.05, 0.85), Color(0.30, 0.32, 0.35, 0.40), 3, 0))
	_budget_fill = StyleBoxFlat.new()
	_budget_fill.bg_color = Color(0.24, 0.78, 0.45)
	_budget_fill.set_corner_radius_all(3)
	_budget_bar.add_theme_stylebox_override("fill", _budget_fill)
	mbox.add_child(_budget_bar)

	_fps_chip = PanelContainer.new()
	_fps_chip.position = Vector2(14, 80)
	_fps_chip.visible = false
	_fps_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps_chip.add_theme_stylebox_override("panel", _make_panel_style(COL_SURFACE, COL_BORDER, 8, 5))
	root.add_child(_fps_chip)
	_fps_chip_label = Label.new()
	_fps_chip_label.add_theme_font_size_override("font_size", 10)
	_fps_chip_label.modulate = COL_MUTED
	_fps_chip_label.text = "FPS --"
	_fps_chip.add_child(_fps_chip_label)

	# --- TOP-CENTER: Readable Location / Environment Pill + Wider Scrolling Compass + Toast ---
	var clock_panel := PanelContainer.new()
	clock_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	clock_panel.offset_left = -176
	clock_panel.offset_right = 176
	clock_panel.offset_top = 12
	clock_panel.offset_bottom = 40
	clock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_panel.add_theme_stylebox_override("panel", _make_panel_style(COL_SURFACE, COL_BORDER, 12, 4))
	root.add_child(clock_panel)

	_clock_label = Label.new()
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock_label.add_theme_font_size_override("font_size", 12)
	_clock_label.modulate = COL_TEXT
	_clock_label.text = "Clearing · 07:26 · Clear"
	clock_panel.add_child(_clock_label)

	_compass_strip = HudWidgets.CompassStrip.new()
	_compass_strip.name = "CompassStrip"
	_compass_strip.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_compass_strip.offset_left = -136
	_compass_strip.offset_right = 136
	_compass_strip.offset_top = 44
	_compass_strip.offset_bottom = 72
	root.add_child(_compass_strip)

	_toast_label = Label.new()
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_label.offset_left = -220
	_toast_label.offset_right = 220
	_toast_label.offset_top = 76
	_toast_label.offset_bottom = 98
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 13)
	_toast_label.modulate = Color(0.98, 0.84, 0.44)
	_toast_label.text = ""
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast_label)

	# --- TOP-RIGHT: Larger Tappable Circular Minimap + Crisp Gear Settings Toggle ---
	_minimap_anchor = VBoxContainer.new()
	_minimap_anchor.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_minimap_anchor.offset_left = -14
	_minimap_anchor.offset_right = -14
	_minimap_anchor.offset_top = 12
	_minimap_anchor.offset_bottom = 228
	_minimap_anchor.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_minimap_anchor.alignment = BoxContainer.ALIGNMENT_BEGIN
	_minimap_anchor.add_theme_constant_override("separation", 6)
	_minimap_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_minimap_anchor)

	var map_top_row := HBoxContainer.new()
	map_top_row.alignment = BoxContainer.ALIGNMENT_END
	map_top_row.add_theme_constant_override("separation", 8)
	map_top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap_anchor.add_child(map_top_row)

	var left_map_col := VBoxContainer.new()
	left_map_col.alignment = BoxContainer.ALIGNMENT_BEGIN
	left_map_col.add_theme_constant_override("separation", 6)
	left_map_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_top_row.add_child(left_map_col)

	var set_info := _make_icon_button("settings", "", Vector2(52, 52), 26)
	_settings_btn = set_info["btn"]
	_register_button(_settings_btn, _toggle_settings, "settings")
	left_map_col.add_child(_settings_btn)

	var full_map_btn := _make_button("MAP", Vector2(52, 48), 12)
	_register_button(full_map_btn, open_full_map, "map_fullscreen")
	left_map_col.add_child(full_map_btn)

	minimap = Minimap.new()
	minimap.name = "CircularMinimap"
	map_top_row.add_child(minimap)

	_minimap_ctrl_row = HBoxContainer.new()
	_minimap_ctrl_row.alignment = BoxContainer.ALIGNMENT_END
	_minimap_ctrl_row.add_theme_constant_override("separation", 4)
	_minimap_ctrl_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap_anchor.add_child(_minimap_ctrl_row)

	var map_out_btn := _make_button("-", Vector2(48, 48), 10)
	_register_button(map_out_btn, func():
		if minimap != null:
			var r: float = minimap.zoom_out()
			show_toast("Map radius: %dm" % int(round(r)), 1.4)
	, "map_zoom_out")
	_minimap_ctrl_row.add_child(map_out_btn)

	var map_in_btn := _make_button("+", Vector2(48, 48), 10)
	_register_button(map_in_btn, func():
		if minimap != null:
			var r: float = minimap.zoom_in()
			show_toast("Map radius: %dm" % int(round(r)), 1.4)
	, "map_zoom_in")
	_minimap_ctrl_row.add_child(map_in_btn)

	_minimap_orient_btn = _make_button("N", Vector2(48, 48), 10)
	_register_button(_minimap_orient_btn, func():
		if minimap != null:
			var hu: bool = minimap.toggle_orientation()
			_minimap_orient_btn.text = "H" if hu else "N"
			show_toast("Minimap: Heading-Up" if hu else "Minimap: North-Up", 1.6)
	, "map_orient")
	_minimap_ctrl_row.add_child(_minimap_orient_btn)

	var map_min_btn := _make_button("×", Vector2(48, 48), 10)
	_register_button(map_min_btn, _toggle_minimap, "map_min")
	_minimap_ctrl_row.add_child(map_min_btn)

	_minimap_expand_btn = _make_button("Map", Vector2(62, 48), 12)
	_minimap_expand_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_minimap_expand_btn.offset_left = -76
	_minimap_expand_btn.offset_right = -14
	_minimap_expand_btn.offset_top = 12
	_minimap_expand_btn.offset_bottom = 60
	_minimap_expand_btn.visible = false
	_register_button(_minimap_expand_btn, _toggle_minimap, "map_expand")
	root.add_child(_minimap_expand_btn)

	# --- Settings & Benchmark Collapsible Drawer ---
	_settings_panel = PanelContainer.new()
	_settings_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_settings_panel.offset_left = -240
	_settings_panel.offset_right = -240
	_settings_panel.offset_top = 76
	_settings_panel.offset_bottom = 408
	_settings_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_settings_panel.visible = false
	_settings_panel.add_theme_stylebox_override("panel", _make_panel_style(COL_SURFACE_STRONG, Color(0.92, 0.66, 0.22, 0.48), 12, 8))
	root.add_child(_settings_panel)

	var set_col := VBoxContainer.new()
	set_col.add_theme_constant_override("separation", 6)
	set_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_panel.add_child(set_col)

	var set_hdr := HBoxContainer.new()
	set_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_col.add_child(set_hdr)
	var set_title := Label.new()
	set_title.text = "SETTINGS & BENCH"
	set_title.add_theme_font_size_override("font_size", 10)
	set_title.modulate = COL_ACCENT
	set_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_hdr.add_child(set_title)
	var close_set_btn := _make_button("×", Vector2(48, 48), 8)
	_register_button(close_set_btn, _toggle_settings, "settings_close")
	set_hdr.add_child(close_set_btn)

	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 6)
	set_col.add_child(r1)
	_qual_btn = _make_button("Qual:Bal", Vector2(88, 48), 8)
	_register_button(_qual_btn, func(): cycle_quality_pressed.emit(), "quality")
	r1.add_child(_qual_btn)
	_fx_btn = _make_button("FX:ON", Vector2(82, 48), 8)
	_register_button(_fx_btn, func(): toggle_effects_pressed.emit(), "fx_toggle")
	r1.add_child(_fx_btn)

	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 6)
	set_col.add_child(r2)
	_cycle_btn = _make_button("Sky:ON", Vector2(82, 48), 8)
	_register_button(_cycle_btn, func(): toggle_cycle_pressed.emit(), "sky")
	r2.add_child(_cycle_btn)
	_wx_btn = _make_button("Wx:Clr", Vector2(88, 48), 8)
	_register_button(_wx_btn, func(): weather_cycle_pressed.emit(), "weather")
	r2.add_child(_wx_btn)

	var r_steer := HBoxContainer.new()
	r_steer.add_theme_constant_override("separation", 6)
	set_col.add_child(r_steer)
	_steer_sens_btn = _make_button("Steer Sens: 1.0x", Vector2(176, 48), 8)
	_register_button(_steer_sens_btn, _cycle_steer_sensitivity, "steer_sens")
	r_steer.add_child(_steer_sens_btn)

	var r3 := HBoxContainer.new()
	r3.add_theme_constant_override("separation", 6)
	set_col.add_child(r3)
	_bench_btn = _make_button("2m Run", Vector2(72, 48), 8)
	_register_button(_bench_btn, func(): start_benchmark_pressed.emit(), "bench")
	r3.add_child(_bench_btn)
	var export_btn := _make_button("JSON", Vector2(56, 48), 8)
	_register_button(export_btn, func(): export_json_pressed.emit(), "json")
	r3.add_child(export_btn)
	var perf_btn := _make_button("Perf", Vector2(52, 48), 8)
	_register_button(perf_btn, _toggle_perf_panel, "perf")
	r3.add_child(perf_btn)

	var r4 := HBoxContainer.new()
	r4.add_theme_constant_override("separation", 6)
	set_col.add_child(r4)
	_bloom_btn = _make_button("Bloom:ON", Vector2(68, 48), 8)
	_register_button(_bloom_btn, func(): toggle_bloom_pressed.emit(), "bloom_toggle")
	r4.add_child(_bloom_btn)
	_refl_btn = _make_button("Refl:ON", Vector2(62, 48), 8)
	_register_button(_refl_btn, func(): toggle_reflections_pressed.emit(), "refl_toggle")
	r4.add_child(_refl_btn)
	_hud_scale_btn = _make_button("HUD:100%", Vector2(64, 48), 8)
	_register_button(_hud_scale_btn, _cycle_hud_scale, "hud_scale")
	r4.add_child(_hud_scale_btn)

	# --- CENTER: Crosshair (FP only) & Contextual Prompt ---
	_crosshair = ColorRect.new()
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.offset_left = -2
	_crosshair.offset_right = 2
	_crosshair.offset_top = -2
	_crosshair.offset_bottom = 2
	_crosshair.color = Color(0.96, 0.94, 0.86, 0.78)
	_crosshair.visible = false
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_crosshair)

	_prompt_label = Label.new()
	_prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_label.offset_left = -220
	_prompt_label.offset_right = 220
	_prompt_label.offset_top = -142
	_prompt_label.offset_bottom = -114
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 13)
	_prompt_label.modulate = Color(0.98, 0.84, 0.42)
	_prompt_label.text = ""
	_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_prompt_label)

	# --- LOWER-LEFT (On-Foot): Redesigned 360° Analog Thumbstick ---
	_joystick = HudWidgets.AnalogJoystickControl.new()
	_joystick.name = "AnalogJoystick"
	_joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joystick.offset_left = 30
	_joystick.offset_right = 30 + JOY_SIZE_PX
	_joystick.offset_top = -(28 + JOY_SIZE_PX)
	_joystick.offset_bottom = -28
	root.add_child(_joystick)

	# --- Bag Drawer (preserved) ---
	_bag_panel = PanelContainer.new()
	_bag_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_bag_panel.offset_left = -316
	_bag_panel.offset_right = -20
	_bag_panel.offset_top = -268
	_bag_panel.offset_bottom = -164
	_bag_panel.visible = false
	_bag_panel.add_theme_stylebox_override("panel", _make_panel_style(COL_SURFACE_STRONG, Color(0.92, 0.66, 0.22, 0.55), 12, 8))
	root.add_child(_bag_panel)

	var bag_col := VBoxContainer.new()
	bag_col.add_theme_constant_override("separation", 6)
	bag_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bag_panel.add_child(bag_col)

	_bag_counts_label = Label.new()
	_bag_counts_label.add_theme_font_size_override("font_size", 11)
	_bag_counts_label.modulate = COL_TEXT
	_bag_counts_label.text = "Wood: 1  ·  Scrap: 0  ·  0/50"
	bag_col.add_child(_bag_counts_label)

	var use_row := HBoxContainer.new()
	use_row.add_theme_constant_override("separation", 6)
	use_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bag_col.add_child(use_row)

	_eat_btn = _make_button("Ration (1)", Vector2(88, 48), 8)
	_register_button(_eat_btn, func(): use_ration_pressed.emit(), "ration")
	use_row.add_child(_eat_btn)

	_drink_btn = _make_button("Water (1)", Vector2(88, 48), 8)
	_register_button(_drink_btn, func(): use_water_pressed.emit(), "water")
	use_row.add_child(_drink_btn)

	_heal_btn = _make_button("Med (0)", Vector2(82, 48), 8)
	_register_button(_heal_btn, func(): use_medkit_pressed.emit(), "medkit")
	use_row.add_child(_heal_btn)

	# --- RIGHT SIDE (On-Foot): Large Comfortable Mobile Action Cluster ---
	_onfoot_right = VBoxContainer.new()
	_onfoot_right.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_onfoot_right.offset_left = -20
	_onfoot_right.offset_right = -20
	_onfoot_right.offset_top = -182
	_onfoot_right.offset_bottom = -24
	_onfoot_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_onfoot_right.add_theme_constant_override("separation", 12)
	_onfoot_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_onfoot_right)

	var r_top := HBoxContainer.new()
	r_top.alignment = BoxContainer.ALIGNMENT_END
	r_top.add_theme_constant_override("separation", 8)
	r_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_onfoot_right.add_child(r_top)

	var z_out_info := _make_icon_button("zoom_out", "", Vector2(52, 52), 26)
	_zoom_out_btn = z_out_info["btn"]
	_register_button(_zoom_out_btn, func(): zoom_delta.emit(1.4), "zoom_out")
	r_top.add_child(_zoom_out_btn)

	var z_in_info := _make_icon_button("zoom_in", "", Vector2(52, 52), 26)
	_zoom_in_btn = z_in_info["btn"]
	_register_button(_zoom_in_btn, func(): zoom_delta.emit(-1.4), "zoom_in")
	r_top.add_child(_zoom_in_btn)

	var cam_info := _make_icon_button("cam_tp", "TP", Vector2(66, 52), 16)
	_cam_btn = cam_info["btn"]
	_cam_icon = cam_info["icon"]
	_register_button(_cam_btn, func(): toggle_camera_pressed.emit(), "cam_toggle")
	r_top.add_child(_cam_btn)

	var bag_info := _make_icon_button("bag", "BAG", Vector2(66, 52), 16)
	_register_button(bag_info["btn"], _toggle_bag, "bag")
	r_top.add_child(bag_info["btn"])

	var r_bot := HBoxContainer.new()
	r_bot.alignment = BoxContainer.ALIGNMENT_END
	r_bot.add_theme_constant_override("separation", 12)
	r_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_onfoot_right.add_child(r_bot)

	var spr_info := _make_icon_button("sprint", "RUN", Vector2(84, 84), 42)
	_sprint_btn = spr_info["btn"]
	_sprint_icon = spr_info["icon"]
	_register_button(_sprint_btn, _toggle_sprint, "sprint")
	r_bot.add_child(_sprint_btn)

	var jmp_info := _make_icon_button("jump", "JUMP", Vector2(92, 92), 46)
	_register_button(jmp_info["btn"], func(): jump_pressed.emit(), "jump")
	r_bot.add_child(jmp_info["btn"])

	var int_info := _make_icon_button("interact", "USE", Vector2(104, 92), 44)
	_interact_btn = int_info["btn"]
	_interact_icon = int_info["icon"]
	_interact_style = int_info["style"]
	_register_button(_interact_btn, func(): interact_pressed.emit(), "interact")
	r_bot.add_child(_interact_btn)

	_build_driving_ui(root)

	# Full-screen interactive world map overlay (opened by tapping minimap or MAP button)
	_world_map_screen = WorldMapScreen.new()
	_world_map_screen.name = "WorldMapScreen"
	_world_map_screen.closed.connect(_on_full_map_closed)
	root.add_child(_world_map_screen)

func _register_drive_hold(btn: Button, id: String) -> void:
	btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	var entry := {"btn": btn, "id": id}
	_drive_hold_buttons.append(entry)
	btn.button_down.connect(func():
		for k in _held_drive_touches.keys():
			var te: Dictionary = _held_drive_touches[k]
			if str(te["id"]) == id:
				return
		if Time.get_ticks_msec() - int(_last_drive_touch_ms.get(id, -1000)) < TOUCH_EMU_SUPPRESS_MS:
			return
		_held_drive_mouse[id] = true
		_recompute_drive_holds()
	)
	btn.button_up.connect(func():
		_held_drive_mouse.erase(id)
		_recompute_drive_holds()
	)

func _build_driving_ui(root: Control) -> void:
	# --- Driving Lower-Left: Blinker Pips + Large Analog Virtual Steering Wheel (188 px) ---
	_drive_left_panel = VBoxContainer.new()
	_drive_left_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_drive_left_panel.offset_left = 26
	_drive_left_panel.offset_right = 26 + WHEEL_SIZE_PX
	_drive_left_panel.offset_top = -(24 + WHEEL_SIZE_PX + 58)
	_drive_left_panel.offset_bottom = -24
	_drive_left_panel.add_theme_constant_override("separation", 8)
	_drive_left_panel.visible = false
	_drive_left_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_drive_left_panel)

	var ind_row := HBoxContainer.new()
	ind_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ind_row.add_theme_constant_override("separation", 22)
	ind_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drive_left_panel.add_child(ind_row)

	var il_info := _make_icon_button("ind_l", "", Vector2(54, 48), 24)
	_ind_l_btn = il_info["btn"]
	_register_button(_ind_l_btn, func(): indicator_pressed.emit(-1), "ind_left")
	ind_row.add_child(_ind_l_btn)

	var ir_info := _make_icon_button("ind_r", "", Vector2(54, 48), 24)
	_ind_r_btn = ir_info["btn"]
	_register_button(_ind_r_btn, func(): indicator_pressed.emit(1), "ind_right")
	ind_row.add_child(_ind_r_btn)

	_steer_wheel = HudWidgets.SteeringWheelControl.new()
	_steer_wheel.name = "SteeringWheel"
	_steer_wheel.custom_minimum_size = Vector2(WHEEL_SIZE_PX, WHEEL_SIZE_PX)
	_steer_wheel.sensitivity = steer_sensitivity
	_drive_left_panel.add_child(_steer_wheel)

	# --- Driving Bottom-Center: Large Readable Digital Speedometer Cluster ---
	_speedo = HudWidgets.SpeedometerCluster.new()
	_speedo.name = "SpeedometerCluster"
	_speedo.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_speedo.offset_left = -116
	_speedo.offset_right = 116
	_speedo.offset_top = -148
	_speedo.offset_bottom = -20
	_speedo.visible = false
	root.add_child(_speedo)

	# --- Driving Lower-Right: Camera Controls, Lights/Exit & Large Tactile Pedals ---
	_drive_right_panel = VBoxContainer.new()
	_drive_right_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_drive_right_panel.offset_left = -20
	_drive_right_panel.offset_right = -20
	_drive_right_panel.offset_top = -258
	_drive_right_panel.offset_bottom = -20
	_drive_right_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_drive_right_panel.add_theme_constant_override("separation", 8)
	_drive_right_panel.visible = false
	_drive_right_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_drive_right_panel)

	_drive_zoom_row = HBoxContainer.new()
	_drive_zoom_row.alignment = BoxContainer.ALIGNMENT_END
	_drive_zoom_row.add_theme_constant_override("separation", 8)
	_drive_zoom_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drive_right_panel.add_child(_drive_zoom_row)

	var dz_out := _make_icon_button("zoom_out", "", Vector2(52, 48), 24)["btn"] as Button
	_register_button(dz_out, func(): zoom_delta.emit(1.4), "drive_zoom_out")
	_drive_zoom_row.add_child(dz_out)

	var dz_in := _make_icon_button("zoom_in", "", Vector2(52, 48), 24)["btn"] as Button
	_register_button(dz_in, func(): zoom_delta.emit(-1.4), "drive_zoom_in")
	_drive_zoom_row.add_child(dz_in)

	var rec_btn := _make_icon_button("recover", "REC", Vector2(68, 48), 14)["btn"] as Button
	_register_button(rec_btn, func(): recover_vehicle_pressed.emit(), "drive_recover")
	_drive_zoom_row.add_child(rec_btn)

	var util_row := HBoxContainer.new()
	util_row.alignment = BoxContainer.ALIGNMENT_END
	util_row.add_theme_constant_override("separation", 8)
	util_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drive_right_panel.add_child(util_row)

	var hl_info := _make_icon_button("headlights", "HL", Vector2(68, 48), 14)
	_lights_btn = hl_info["btn"]
	_lights_icon = hl_info["icon"]
	_register_button(_lights_btn, func(): toggle_headlights_pressed.emit(), "drive_lights")
	util_row.add_child(_lights_btn)

	var dc_info := _make_icon_button("cam_tp", "CHS", Vector2(68, 48), 14)
	_drive_cam_btn = dc_info["btn"]
	_drive_cam_icon = dc_info["icon"]
	_register_button(_drive_cam_btn, func(): vehicle_cam_pressed.emit(), "drive_cam")
	util_row.add_child(_drive_cam_btn)

	var exit_btn := _make_icon_button("exit", "EXIT", Vector2(82, 48), 14, Color(0.46, 0.14, 0.12, 0.92), Color(0.94, 0.42, 0.34, 0.88))["btn"] as Button
	_register_button(exit_btn, func(): exit_vehicle_pressed.emit(), "drive_exit")
	util_row.add_child(exit_btn)

	var pedal_row := HBoxContainer.new()
	pedal_row.alignment = BoxContainer.ALIGNMENT_END
	pedal_row.add_theme_constant_override("separation", 10)
	pedal_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drive_right_panel.add_child(pedal_row)

	var rev_btn := _make_icon_button("reverse", "REV", Vector2(74, 88), 16)["btn"] as Button
	_register_drive_hold(rev_btn, "reverse")
	pedal_row.add_child(rev_btn)

	var hb_btn := _make_icon_button("handbrake", "HB", Vector2(74, 88), 16, Color(0.28, 0.16, 0.10, 0.88), Color(0.92, 0.54, 0.20, 0.80))["btn"] as Button
	_register_drive_hold(hb_btn, "handbrake")
	pedal_row.add_child(hb_btn)

	var brk_btn := _make_icon_button("brake", "BRK", Vector2(90, 108), 18, Color(0.44, 0.12, 0.11, 0.92), Color(0.90, 0.36, 0.28, 0.84))["btn"] as Button
	_register_drive_hold(brk_btn, "brake")
	pedal_row.add_child(brk_btn)

	var gas_btn := _make_icon_button("gas", "GAS", Vector2(108, 126), 18, Color(0.11, 0.38, 0.20, 0.92), Color(0.40, 0.86, 0.54, 0.88))["btn"] as Button
	_register_drive_hold(gas_btn, "throttle")
	pedal_row.add_child(gas_btn)

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_label.text = ""
	if _driving_mode and _steer_wheel != null:
		_steer_wheel.step_spring(delta)
		drive_steer = _steer_wheel.steer_value
	else:
		drive_steer = 0.0
	if not _driving_mode and _joystick != null:
		move_vector = _joystick.move_vector

func _cycle_steer_sensitivity() -> void:
	_steer_sens_idx = (_steer_sens_idx + 1) % STEER_SENS_STEPS.size()
	steer_sensitivity = STEER_SENS_STEPS[_steer_sens_idx]
	if _steer_wheel != null:
		_steer_wheel.sensitivity = steer_sensitivity
	if _steer_sens_btn != null:
		_steer_sens_btn.text = "Steer Sens: %.2gx" % steer_sensitivity
	show_toast("Steering sensitivity: %.2gx" % steer_sensitivity, 1.8)

func _toggle_sprint() -> void:
	sprint_active = not sprint_active
	if _sprint_icon != null:
		_sprint_icon.label_text = "RUN*" if sprint_active else "RUN"
		_sprint_icon.tint = Color(1.0, 0.86, 0.42) if sprint_active else COL_TEXT
		_sprint_icon.queue_redraw()
	_sprint_btn.modulate = Color(1.0, 0.88, 0.54) if sprint_active else Color.WHITE

func _toggle_bag() -> void:
	_bag_open = not _bag_open
	_bag_panel.visible = _bag_open
	if _bag_open and _settings_open:
		_toggle_settings()

func _toggle_settings() -> void:
	_settings_open = not _settings_open
	if _settings_panel != null:
		_settings_panel.visible = _settings_open
	if _settings_open and _bag_open:
		_bag_open = false
		_bag_panel.visible = false

func _toggle_perf_panel() -> void:
	_show_full_perf = not _show_full_perf
	_metrics_panel.visible = _show_full_perf
	_fps_chip.visible = false

func _toggle_minimap() -> void:
	_minimap_minimized = not _minimap_minimized
	if _minimap_anchor != null:
		_minimap_anchor.visible = not _minimap_minimized
	if _minimap_expand_btn != null:
		_minimap_expand_btn.visible = _minimap_minimized
	if _minimap_minimized and _settings_open:
		_settings_open = false
		_settings_panel.visible = false

func setup_minimap(layout: WorldLayout) -> void:
	if minimap != null:
		minimap.setup(layout, 156.0)
	if _world_map_screen != null and minimap != null:
		_world_map_screen.bind_minimap(minimap)

func open_full_map() -> void:
	if _world_map_screen == null or minimap == null:
		return
	if _world_map_screen.is_open():
		return
	# Cleanly clear any held joystick/steering/pedal inputs when opening map
	if _joystick != null:
		_joystick.reset()
	if _steer_wheel != null:
		_steer_wheel.reset()
	_reset_touch_button_tints()
	_held_drive_touches.clear()
	_held_drive_mouse.clear()
	_recompute_drive_holds()
	drive_steer = 0.0
	move_vector = Vector2.ZERO
	_drag_touch_id = -1
	if _settings_open:
		_settings_open = false
		_settings_panel.visible = false
	if _bag_open:
		_bag_open = false
		_bag_panel.visible = false
	_world_map_screen.open_map()

func _on_full_map_closed() -> void:
	_drag_touch_id = -1

func is_full_map_open() -> bool:
	return _world_map_screen != null and _world_map_screen.is_open()

func _hit_test_minimap(screen_pos: Vector2) -> bool:
	if minimap == null or _minimap_minimized or not minimap.is_visible_in_tree():
		return false
	var local_p: Vector2 = minimap.get_global_transform_with_canvas().affine_inverse() * screen_pos
	var c: Vector2 = minimap.size * 0.5
	return local_p.distance_to(c) <= minf(minimap.size.x, minimap.size.y) * 0.5

func reveal_minimap_sector(coord: Vector2i) -> void:
	if minimap != null:
		minimap.reveal_sector(coord)

func update_minimap(
	player_xz: Vector2,
	player_yaw: float,
	car_xz: Vector2,
	car_yaw: float,
	in_vehicle: bool,
	campfire_lit: bool
) -> void:
	if minimap != null and not _minimap_minimized:
		minimap.update_state(player_xz, player_yaw, car_xz, car_yaw, in_vehicle, campfire_lit)

func set_camera_mode(is_fp: bool) -> void:
	_is_fp_saved = is_fp
	if _cam_icon != null:
		_cam_icon.icon_kind = "cam_fp" if is_fp else "cam_tp"
		_cam_icon.label_text = "FP" if is_fp else "TP"
		_cam_icon.queue_redraw()
	_crosshair.visible = is_fp and not _driving_mode
	_zoom_in_btn.visible = not is_fp
	_zoom_out_btn.visible = not is_fp

func _reset_touch_button_tints() -> void:
	for k in _active_btn_touches.keys():
		var e: Dictionary = _active_btn_touches[k]
		var b: Button = e.get("btn", null) as Button
		if b != null:
			b.modulate = Color.WHITE
	_active_btn_touches.clear()

func _recompute_drive_holds() -> void:
	var active_ids: Dictionary = {}
	for k in _held_drive_touches.keys():
		var e: Dictionary = _held_drive_touches[k]
		active_ids[str(e["id"])] = true
	for mid in _held_drive_mouse.keys():
		active_ids[str(mid)] = true
	drive_left = 0.0
	drive_right = 0.0
	drive_throttle = 1.0 if active_ids.has("throttle") else 0.0
	drive_brake = 1.0 if active_ids.has("brake") else 0.0
	drive_reverse = 1.0 if active_ids.has("reverse") else 0.0
	drive_handbrake = 1.0 if active_ids.has("handbrake") else 0.0
	_hb_state = drive_handbrake > 0.1
	for e in _drive_hold_buttons:
		var btn: Button = e["btn"]
		btn.modulate = Color(1.0, 0.90, 0.56) if active_ids.has(str(e["id"])) else Color.WHITE

func set_driving_mode(active: bool) -> void:
	_driving_mode = active
	if _joystick != null:
		_joystick.visible = not active
		_joystick.reset()
	_onfoot_right.visible = not active
	_drive_left_panel.visible = active
	_drive_right_panel.visible = active
	if _speedo != null:
		_speedo.visible = active
	if _steer_wheel != null:
		_steer_wheel.reset()
	_reset_touch_button_tints()
	_held_drive_touches.clear()
	_held_drive_mouse.clear()
	_recompute_drive_holds()
	drive_steer = 0.0
	move_vector = Vector2.ZERO
	_drag_touch_id = -1
	_bag_open = false
	_bag_panel.visible = false
	_settings_open = false
	_settings_panel.visible = false
	if active:
		sprint_active = false
		if _sprint_icon != null:
			_sprint_icon.label_text = "RUN"
			_sprint_icon.tint = COL_TEXT
			_sprint_icon.queue_redraw()
		_sprint_btn.modulate = Color.WHITE
		_crosshair.visible = false
		_prompt_label.text = ""
	else:
		_crosshair.visible = _is_fp_saved

func set_vehicle_cam_label(is_cabin: bool) -> void:
	if _drive_cam_icon != null:
		_drive_cam_icon.icon_kind = "cam_fp" if is_cabin else "cam_tp"
		_drive_cam_icon.label_text = "CAB" if is_cabin else "CHS"
		_drive_cam_icon.queue_redraw()

func set_headlights_label(on: bool) -> void:
	_hl_state = on
	_lights_btn.modulate = Color(1.0, 0.90, 0.56) if on else Color.WHITE
	if _lights_icon != null:
		_lights_icon.tint = Color(1.0, 0.88, 0.36) if on else COL_TEXT
		_lights_icon.queue_redraw()

func set_indicator_visual(mode: int, blink_on: bool) -> void:
	_ind_mode = mode
	_ind_blink = blink_on
	if _ind_l_btn != null:
		_ind_l_btn.modulate = Color(1.0, 0.82, 0.34) if (mode == -1 and blink_on) else Color.WHITE
	if _ind_r_btn != null:
		_ind_r_btn.modulate = Color(1.0, 0.82, 0.34) if (mode == 1 and blink_on) else Color.WHITE

func set_effects_label(enabled: bool) -> void:
	if _fx_btn != null:
		_fx_btn.text = "FX:ON" if enabled else "FX:OFF"

func set_bloom_label(enabled: bool) -> void:
	if _bloom_btn != null:
		_bloom_btn.text = "Bloom:ON" if enabled else "Bloom:OFF"

func set_reflections_label(enabled: bool) -> void:
	if _refl_btn != null:
		_refl_btn.text = "Refl:ON" if enabled else "Refl:OFF"

func set_compass_heading(yaw_rad: float) -> void:
	if _compass_strip != null:
		_compass_strip.set_heading(yaw_rad)

func _cycle_hud_scale() -> void:
	_hud_scale_idx = (_hud_scale_idx + 1) % HUD_SCALE_STEPS.size()
	var sc: float = HUD_SCALE_STEPS[_hud_scale_idx]
	if _hud_scale_btn != null:
		_hud_scale_btn.text = "HUD:%d%%" % int(round(sc * 100.0))
	if _joystick != null:
		_joystick.pivot_offset = Vector2(0.0, _joystick.size.y)
		_joystick.scale = Vector2(sc, sc)
	if _onfoot_right != null:
		_onfoot_right.pivot_offset = _onfoot_right.size
		_onfoot_right.scale = Vector2(sc, sc)
	if _drive_left_panel != null:
		_drive_left_panel.pivot_offset = Vector2(0.0, _drive_left_panel.size.y)
		_drive_left_panel.scale = Vector2(sc, sc)
	if _drive_right_panel != null:
		_drive_right_panel.pivot_offset = _drive_right_panel.size
		_drive_right_panel.scale = Vector2(sc, sc)
	hud_scale_changed.emit(sc)
	show_toast("HUD scale: %d%%" % int(round(sc * 100.0)), 1.6)

func update_speedometer(kmh: float, gear: String, surface: String, rpm: float) -> void:
	if _speedo != null:
		_speedo.set_values(kmh, gear, surface, rpm, _hl_state, _hb_state, _ind_mode, _ind_blink)

func set_cycle_enabled(enabled: bool) -> void:
	_cycle_btn.text = "Sky:ON" if enabled else "Sky:OFF"

func set_weather_label(short_label: String, auto_on: bool) -> void:
	if _wx_btn != null:
		_wx_btn.text = "Wx:" + short_label + ("" if auto_on else "*")

func set_quality_label(preset_name: String) -> void:
	_qual_btn.text = "Qual:" + preset_name

func set_bench_label(text: String) -> void:
	_bench_btn.text = text

func set_clock(text: String) -> void:
	_clock_label.text = text

func show_toast(text: String, duration: float = 2.4) -> void:
	_toast_label.text = text
	_toast_timer = duration

func set_prompt(text: String, active: bool) -> void:
	_prompt_label.text = text
	if active:
		_interact_style.bg_color = Color(0.68, 0.42, 0.08, 0.94)
		_interact_style.border_color = Color(1.0, 0.82, 0.34, 0.98)
		if _interact_icon != null:
			_interact_icon.tint = Color(1.0, 0.96, 0.82)
			_interact_icon.queue_redraw()
	else:
		_interact_style.bg_color = COL_SURFACE
		_interact_style.border_color = COL_BORDER
		if _interact_icon != null:
			_interact_icon.tint = COL_TEXT
			_interact_icon.queue_redraw()

func update_survival(state: SurvivalState) -> void:
	_hp_bar.value = state.health
	_st_bar.value = state.stamina
	_fd_bar.value = state.hunger
	_wt_bar.value = state.thirst
	_bag_counts_label.text = "Wood: %d  ·  Scrap: %d  ·  %d/%d" % [state.wood, state.scrap, state.total_collected, WorldLayout.TARGET_COUNT]
	_eat_btn.text = "Ration (%d)" % state.rations
	_drink_btn.text = "Water (%d)" % state.water
	_heal_btn.text = "Med (%d)" % state.medkits

func update_metrics(full_text: String, avg_fps: float, frame_ms: float) -> void:
	_metrics_label.text = full_text
	_fps_chip_label.text = "%.0f FPS · %.1f ms" % [avg_fps, frame_ms]
	_budget_bar.value = clampf(frame_ms, 0.0, 50.0)
	if frame_ms <= 33.333:
		_budget_fill.bg_color = Color(0.24, 0.78, 0.45)
	elif frame_ms <= 42.0:
		_budget_fill.bg_color = Color(0.92, 0.66, 0.22)
	else:
		_budget_fill.bg_color = Color(0.92, 0.35, 0.28)

func _hit_test_button(screen_pos: Vector2) -> Dictionary:
	for i in range(_touch_buttons.size() - 1, -1, -1):
		var entry: Dictionary = _touch_buttons[i]
		var btn: Button = entry["btn"]
		if btn == null or not btn.is_visible_in_tree() or btn.disabled:
			continue
		var local_pos: Vector2 = btn.get_global_transform_with_canvas().affine_inverse() * screen_pos
		if Rect2(Vector2.ZERO, btn.size).grow(BTN_TOUCH_PAD_PX).has_point(local_pos):
			return entry
	return {}

func _hit_test_drive_hold(screen_pos: Vector2) -> Dictionary:
	for e in _drive_hold_buttons:
		var btn: Button = e["btn"]
		if btn == null or not btn.is_visible_in_tree() or btn.disabled:
			continue
		var local_pos: Vector2 = btn.get_global_transform_with_canvas().affine_inverse() * screen_pos
		if Rect2(Vector2.ZERO, btn.size).grow(BTN_TOUCH_PAD_PX).has_point(local_pos):
			return e
	return {}

func _input(event: InputEvent) -> void:
	if is_full_map_open():
		return
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_M:
		open_full_map()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _hit_test_minimap(touch.position):
				_last_map_tap_ms = Time.get_ticks_msec()
				open_full_map()
				user_interacted.emit()
				get_viewport().set_input_as_handled()
				return
			if _driving_mode:
				var dhit: Dictionary = _hit_test_drive_hold(touch.position)
				if not dhit.is_empty():
					var did: String = str(dhit["id"])
					_last_drive_touch_ms[did] = Time.get_ticks_msec()
					_held_drive_mouse.erase(did)
					_held_drive_touches[touch.index] = dhit
					_recompute_drive_holds()
					user_interacted.emit()
					get_viewport().set_input_as_handled()
					return
				if _steer_wheel != null and _steer_wheel.is_visible_in_tree() and _steer_wheel.touch_id == -1 and _steer_wheel.contains_screen_point(touch.position, 24.0):
					_last_wheel_touch_ms = Time.get_ticks_msec()
					_steer_wheel.start_drag(touch.index, touch.position, false)
					drive_steer = _steer_wheel.steer_value
					user_interacted.emit()
					get_viewport().set_input_as_handled()
					return
			var hit: Dictionary = _hit_test_button(touch.position)
			if not hit.is_empty():
				var btn: Button = hit["btn"]
				btn.modulate = Color(1.0, 0.88, 0.58)
				_active_btn_touches[touch.index] = hit
				_fire_button(hit, true)
				get_viewport().set_input_as_handled()
				return
		else:
			if _steer_wheel != null and touch.index == _steer_wheel.touch_id:
				_last_wheel_touch_ms = Time.get_ticks_msec()
				_steer_wheel.end_drag()
				get_viewport().set_input_as_handled()
				return
			if _held_drive_touches.has(touch.index):
				var rel_e: Dictionary = _held_drive_touches[touch.index]
				var rel_id: String = str(rel_e["id"])
				_last_drive_touch_ms[rel_id] = Time.get_ticks_msec()
				_held_drive_mouse.erase(rel_id)
				_held_drive_touches.erase(touch.index)
				_recompute_drive_holds()
				get_viewport().set_input_as_handled()
				return
			if _active_btn_touches.has(touch.index):
				var entry: Dictionary = _active_btn_touches[touch.index]
				var btn: Button = entry["btn"]
				if btn != null:
					btn.modulate = Color.WHITE
				_active_btn_touches.erase(touch.index)
				get_viewport().set_input_as_handled()
				return
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _steer_wheel != null and drag.index == _steer_wheel.touch_id:
			_steer_wheel.update_drag(drag.position)
			drive_steer = _steer_wheel.steer_value
			get_viewport().set_input_as_handled()
			return
		if _held_drive_touches.has(drag.index) or _active_btn_touches.has(drag.index):
			get_viewport().set_input_as_handled()
			return
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and Time.get_ticks_msec() - _last_map_tap_ms >= TOUCH_EMU_SUPPRESS_MS and _hit_test_minimap(mb.position):
			open_full_map()
			user_interacted.emit()
			get_viewport().set_input_as_handled()
			return
		if _driving_mode and _steer_wheel != null and _steer_wheel.is_visible_in_tree() and mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if Time.get_ticks_msec() - _last_wheel_touch_ms >= TOUCH_EMU_SUPPRESS_MS and _steer_wheel.contains_screen_point(mb.position, 20.0):
					_steer_wheel.start_drag(-99, mb.position, true)
					drive_steer = _steer_wheel.steer_value
					user_interacted.emit()
					get_viewport().set_input_as_handled()
			elif _steer_wheel._mouse_active:
				_steer_wheel.end_drag()
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _driving_mode and _steer_wheel != null and _steer_wheel._mouse_active:
		_steer_wheel.update_drag((event as InputEventMouseMotion).position)
		drive_steer = _steer_wheel.steer_value
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if is_full_map_open():
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		var vp_size: Vector2 = get_viewport().get_visible_rect().size
		if touch.pressed:
			user_interacted.emit()
			if not _driving_mode and _joystick != null and touch.position.x < vp_size.x * 0.42 and touch.position.y > vp_size.y * 0.40 and _joystick.touch_id == -1:
				_joystick.start_touch(touch.index, touch.position)
				move_vector = _joystick.move_vector
			elif _drag_touch_id == -1:
				_drag_touch_id = touch.index
				_drag_last = touch.position
		else:
			if _joystick != null and touch.index == _joystick.touch_id:
				_joystick.end_touch()
				move_vector = Vector2.ZERO
			elif touch.index == _drag_touch_id:
				_drag_touch_id = -1
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _joystick != null and drag.index == _joystick.touch_id:
			_joystick.update_touch(drag.position)
			move_vector = _joystick.move_vector
		elif drag.index == _drag_touch_id:
			user_interacted.emit()
			camera_drag.emit(drag.position - _drag_last)
			_drag_last = drag.position
