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

var move_vector: Vector2 = Vector2.ZERO
var sprint_active: bool = false

var _metrics_panel: PanelContainer
var _metrics_label: Label
var _fps_chip: PanelContainer
var _fps_chip_label: Label
var _budget_bar: ProgressBar
var _budget_fill: StyleBoxFlat
var _show_full_perf: bool = true

var _clock_label: Label
var _toast_label: Label
var _toast_timer: float = 0.0
var _prompt_label: Label
var _crosshair: ColorRect

var _hp_bar: ProgressBar
var _st_bar: ProgressBar
var _fd_bar: ProgressBar
var _wt_bar: ProgressBar

var _bag_panel: PanelContainer
var _bag_counts_label: Label
var _eat_btn: Button
var _drink_btn: Button
var _heal_btn: Button
var _bag_open: bool = false

var _zoom_out_btn: Button
var _zoom_in_btn: Button
var _cam_btn: Button
var _sprint_btn: Button
var _interact_btn: Button
var _interact_style: StyleBoxFlat
var _cycle_btn: Button
var _qual_btn: Button
var _bench_btn: Button

var _joy_touch_id: int = -1
var _joy_origin: Vector2 = Vector2.ZERO
var _joy_radius: float = 52.0
var _joy_knob: ColorRect
var _drag_touch_id: int = -1
var _drag_last: Vector2 = Vector2.ZERO

# Multi-touch HUD button tracking (works alongside single-pointer emulation and joystick)
const BTN_DEBOUNCE_MS: int = 120
const TOUCH_EMU_SUPPRESS_MS: int = 650
const BTN_TOUCH_PAD_PX: float = 6.0
var _touch_buttons: Array[Dictionary] = []
var _active_btn_touches: Dictionary = {} # touch_index: int -> entry: Dictionary
var _last_btn_fire_ms: Dictionary = {}   # id: String -> int
var _last_touch_fire_ms: Dictionary = {} # id: String -> int

func _ready() -> void:
	_build_ui()

func _make_panel_style(bg: Color, border: Color, radius: int = 8, margin: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	return s

func _make_button(text: String, min_size: Vector2 = Vector2(60, 48)) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	btn.focus_mode = Control.FOCUS_NONE
	btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.08, 0.11, 0.14, 0.80), Color(0.45, 0.50, 0.56, 0.55), 8, 6))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.89, 0.60, 0.17, 0.45), Color(0.95, 0.72, 0.30, 0.90), 8, 6))
	btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.14, 0.18, 0.22, 0.88), Color(0.75, 0.60, 0.35, 0.75), 8, 6))
	return btn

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

func _make_stat_bar(parent: Control, label_txt: String, bar_color: Color, width: float = 132.0) -> ProgressBar:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.custom_minimum_size = Vector2(22, 14)
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.modulate = bar_color.lightened(0.25)
	row.add_child(lbl)

	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(width, 9)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", _make_panel_style(Color(0.05, 0.07, 0.09, 0.82), Color(0.25, 0.28, 0.32, 0.45), 4, 0))
	var fill := StyleBoxFlat.new()
	fill.bg_color = bar_color
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	row.add_child(bar)
	return bar

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- Top-left: Full Telemetry Card (toggleable) ---
	_metrics_panel = PanelContainer.new()
	_metrics_panel.position = Vector2(12, 12)
	_metrics_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_metrics_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.11, 0.80), Color(0.89, 0.60, 0.17, 0.55), 8, 9))
	root.add_child(_metrics_panel)

	var mbox := VBoxContainer.new()
	mbox.add_theme_constant_override("separation", 4)
	mbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_metrics_panel.add_child(mbox)

	var mtitle := Label.new()
	mtitle.text = "AFTERLANE v0.5.0-e1 · GODOT 4.4.1 (GL Compat)"
	mtitle.add_theme_font_size_override("font_size", 11)
	mtitle.modulate = Color(0.95, 0.72, 0.30)
	mbox.add_child(mtitle)

	_metrics_label = Label.new()
	_metrics_label.add_theme_font_size_override("font_size", 11)
	_metrics_label.text = "Initializing telemetry..."
	mbox.add_child(_metrics_label)

	_budget_bar = ProgressBar.new()
	_budget_bar.min_value = 0.0
	_budget_bar.max_value = 50.0
	_budget_bar.show_percentage = false
	_budget_bar.custom_minimum_size = Vector2(246, 7)
	_budget_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_budget_bar.add_theme_stylebox_override("background", _make_panel_style(Color(0.04, 0.05, 0.07, 0.85), Color(0.30, 0.32, 0.35, 0.45), 3, 0))
	_budget_fill = StyleBoxFlat.new()
	_budget_fill.bg_color = Color(0.24, 0.78, 0.45)
	_budget_fill.set_corner_radius_all(3)
	_budget_bar.add_theme_stylebox_override("fill", _budget_fill)
	mbox.add_child(_budget_bar)

	# --- Minimal FPS Chip (shown when full telemetry collapsed) ---
	_fps_chip = PanelContainer.new()
	_fps_chip.position = Vector2(12, 12)
	_fps_chip.visible = false
	_fps_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps_chip.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.11, 0.78), Color(0.89, 0.60, 0.17, 0.50), 8, 7))
	root.add_child(_fps_chip)
	_fps_chip_label = Label.new()
	_fps_chip_label.add_theme_font_size_override("font_size", 12)
	_fps_chip_label.text = "FPS --"
	_fps_chip.add_child(_fps_chip_label)

	# --- Top-center: Clock + Toast ---
	var clock_panel := PanelContainer.new()
	clock_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	clock_panel.offset_left = -96
	clock_panel.offset_right = 96
	clock_panel.offset_top = 12
	clock_panel.offset_bottom = 44
	clock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.11, 0.72), Color(0.45, 0.50, 0.56, 0.45), 10, 5))
	root.add_child(clock_panel)

	_clock_label = Label.new()
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock_label.add_theme_font_size_override("font_size", 12)
	_clock_label.modulate = Color(0.92, 0.90, 0.85)
	_clock_label.text = "Day 1 · 07:12"
	clock_panel.add_child(_clock_label)

	_toast_label = Label.new()
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_label.offset_left = -210
	_toast_label.offset_right = 210
	_toast_label.offset_top = 50
	_toast_label.offset_bottom = 74
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 13)
	_toast_label.modulate = Color(0.98, 0.82, 0.42)
	_toast_label.text = ""
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast_label)

	# --- Top-right toolbar (all >=48px touch height) ---
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_bar.offset_left = -12
	top_bar.offset_right = -12
	top_bar.offset_top = 12
	top_bar.offset_bottom = 60
	top_bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_bar.add_theme_constant_override("separation", 6)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_bar)

	_bench_btn = _make_button("2m Run", Vector2(72, 48))
	_register_button(_bench_btn, func(): start_benchmark_pressed.emit(), "bench")
	top_bar.add_child(_bench_btn)

	var export_btn := _make_button("JSON", Vector2(56, 48))
	_register_button(export_btn, func(): export_json_pressed.emit(), "json")
	top_bar.add_child(export_btn)

	_qual_btn = _make_button("Qual:Bal", Vector2(76, 48))
	_register_button(_qual_btn, func(): cycle_quality_pressed.emit(), "quality")
	top_bar.add_child(_qual_btn)

	_cycle_btn = _make_button("Sky:ON", Vector2(66, 48))
	_register_button(_cycle_btn, func(): toggle_cycle_pressed.emit(), "sky")
	top_bar.add_child(_cycle_btn)

	var perf_btn := _make_button("Perf", Vector2(52, 48))
	_register_button(perf_btn, _toggle_perf_panel, "perf")
	top_bar.add_child(perf_btn)

	# --- Center Crosshair (First-Person only) & Prompt ---
	_crosshair = ColorRect.new()
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.offset_left = -3
	_crosshair.offset_right = 3
	_crosshair.offset_top = -3
	_crosshair.offset_bottom = 3
	_crosshair.color = Color(0.96, 0.92, 0.80, 0.78)
	_crosshair.visible = false
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_crosshair)

	_prompt_label = Label.new()
	_prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_label.offset_left = -200
	_prompt_label.offset_right = 200
	_prompt_label.offset_top = -128
	_prompt_label.offset_bottom = -100
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 14)
	_prompt_label.modulate = Color(1.0, 0.84, 0.40)
	_prompt_label.text = ""
	_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_prompt_label)

	# --- Bottom-left: Survival Vitals + Virtual Joystick ---
	var vitals_panel := PanelContainer.new()
	vitals_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	vitals_panel.offset_left = 18
	vitals_panel.offset_right = 198
	vitals_panel.offset_top = -224
	vitals_panel.offset_bottom = -152
	vitals_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.11, 0.72), Color(0.42, 0.46, 0.50, 0.45), 8, 7))
	root.add_child(vitals_panel)

	var vbox_v := VBoxContainer.new()
	vbox_v.add_theme_constant_override("separation", 4)
	vbox_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_panel.add_child(vbox_v)
	_hp_bar = _make_stat_bar(vbox_v, "HP", Color(0.84, 0.28, 0.26))
	_st_bar = _make_stat_bar(vbox_v, "ST", Color(0.90, 0.70, 0.22))
	_fd_bar = _make_stat_bar(vbox_v, "FD", Color(0.55, 0.72, 0.34))
	_wt_bar = _make_stat_bar(vbox_v, "WT", Color(0.24, 0.66, 0.82))

	var joy_base := Control.new()
	joy_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy_base.offset_left = 22
	joy_base.offset_right = 138
	joy_base.offset_top = -138
	joy_base.offset_bottom = -22
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(joy_base)

	var base_bg := Panel.new()
	base_bg.size = Vector2(116, 116)
	base_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base_bg.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.11, 0.15, 0.38), Color(0.85, 0.80, 0.68, 0.28), 58, 0))
	joy_base.add_child(base_bg)

	_joy_knob = ColorRect.new()
	_joy_knob.size = Vector2(40, 40)
	_joy_knob.position = Vector2(38, 38)
	_joy_knob.color = Color(0.89, 0.60, 0.17, 0.76)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_base.add_child(_joy_knob)

	# --- Bottom-right: Bag Drawer (hidden until toggled) ---
	_bag_panel = PanelContainer.new()
	_bag_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_bag_panel.offset_left = -316
	_bag_panel.offset_right = -18
	_bag_panel.offset_top = -238
	_bag_panel.offset_bottom = -138
	_bag_panel.visible = false
	_bag_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.11, 0.90), Color(0.89, 0.60, 0.17, 0.60), 8, 8))
	root.add_child(_bag_panel)

	var bag_col := VBoxContainer.new()
	bag_col.add_theme_constant_override("separation", 6)
	bag_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bag_panel.add_child(bag_col)

	_bag_counts_label = Label.new()
	_bag_counts_label.add_theme_font_size_override("font_size", 12)
	_bag_counts_label.modulate = Color(0.90, 0.90, 0.88)
	_bag_counts_label.text = "Wood: 1  ·  Scrap: 0  ·  0/50"
	bag_col.add_child(_bag_counts_label)

	var use_row := HBoxContainer.new()
	use_row.add_theme_constant_override("separation", 6)
	use_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bag_col.add_child(use_row)

	_eat_btn = _make_button("Ration (1)", Vector2(88, 48))
	_register_button(_eat_btn, func(): use_ration_pressed.emit(), "ration")
	use_row.add_child(_eat_btn)

	_drink_btn = _make_button("Water (1)", Vector2(88, 48))
	_register_button(_drink_btn, func(): use_water_pressed.emit(), "water")
	use_row.add_child(_drink_btn)

	_heal_btn = _make_button("Med (0)", Vector2(82, 48))
	_register_button(_heal_btn, func(): use_medkit_pressed.emit(), "medkit")
	use_row.add_child(_heal_btn)

	# --- Bottom-right: Two Compact Control Rows ---
	var row_top := HBoxContainer.new()
	row_top.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	row_top.offset_left = -18
	row_top.offset_right = -18
	row_top.offset_top = -126
	row_top.offset_bottom = -78
	row_top.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row_top.add_theme_constant_override("separation", 6)
	row_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(row_top)

	_zoom_out_btn = _make_button("-", Vector2(48, 48))
	_register_button(_zoom_out_btn, func(): zoom_delta.emit(1.6), "zoom_out")
	row_top.add_child(_zoom_out_btn)

	_zoom_in_btn = _make_button("+", Vector2(48, 48))
	_register_button(_zoom_in_btn, func(): zoom_delta.emit(-1.6), "zoom_in")
	row_top.add_child(_zoom_in_btn)

	_cam_btn = _make_button("TP Cam", Vector2(72, 48))
	_register_button(_cam_btn, func(): toggle_camera_pressed.emit(), "cam_toggle")
	row_top.add_child(_cam_btn)

	var bag_btn := _make_button("Bag", Vector2(60, 48))
	_register_button(bag_btn, _toggle_bag, "bag")
	row_top.add_child(bag_btn)

	var row_bot := HBoxContainer.new()
	row_bot.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	row_bot.offset_left = -18
	row_bot.offset_right = -18
	row_bot.offset_top = -70
	row_bot.offset_bottom = -22
	row_bot.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row_bot.add_theme_constant_override("separation", 8)
	row_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(row_bot)

	_sprint_btn = _make_button("Sprint", Vector2(68, 48))
	_register_button(_sprint_btn, _toggle_sprint, "sprint")
	row_bot.add_child(_sprint_btn)

	var jump_btn := _make_button("Jump", Vector2(62, 48))
	_register_button(jump_btn, func(): jump_pressed.emit(), "jump")
	row_bot.add_child(jump_btn)

	_interact_btn = _make_button("Interact", Vector2(94, 48))
	_interact_style = _make_panel_style(Color(0.10, 0.13, 0.16, 0.84), Color(0.50, 0.54, 0.58, 0.55), 8, 6)
	_interact_btn.add_theme_stylebox_override("normal", _interact_style)
	_register_button(_interact_btn, func(): interact_pressed.emit(), "interact")
	row_bot.add_child(_interact_btn)

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_label.text = ""

func _toggle_sprint() -> void:
	sprint_active = not sprint_active
	_sprint_btn.text = "Run*" if sprint_active else "Sprint"

func _toggle_bag() -> void:
	_bag_open = not _bag_open
	_bag_panel.visible = _bag_open

func _toggle_perf_panel() -> void:
	_show_full_perf = not _show_full_perf
	_metrics_panel.visible = _show_full_perf
	_fps_chip.visible = not _show_full_perf

func set_camera_mode(is_fp: bool) -> void:
	_cam_btn.text = "FP Cam" if is_fp else "TP Cam"
	_crosshair.visible = is_fp
	_zoom_in_btn.visible = not is_fp
	_zoom_out_btn.visible = not is_fp

func set_cycle_enabled(enabled: bool) -> void:
	_cycle_btn.text = "Sky:ON" if enabled else "Sky:OFF"

func set_quality_label(preset_name: String) -> void:
	_qual_btn.text = "Qual:" + preset_name

func set_bench_label(text: String) -> void:
	_bench_btn.text = text

func set_clock(text: String) -> void:
	_clock_label.text = text

func show_toast(text: String, duration: float = 2.6) -> void:
	_toast_label.text = text
	_toast_timer = duration

func set_prompt(text: String, active: bool) -> void:
	_prompt_label.text = text
	if active:
		_interact_style.bg_color = Color(0.62, 0.39, 0.09, 0.90)
		_interact_style.border_color = Color(0.98, 0.78, 0.32, 0.95)
	else:
		_interact_style.bg_color = Color(0.10, 0.13, 0.16, 0.80)
		_interact_style.border_color = Color(0.45, 0.50, 0.56, 0.50)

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

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			var hit: Dictionary = _hit_test_button(touch.position)
			if not hit.is_empty():
				var btn: Button = hit["btn"]
				btn.modulate = Color(1.0, 0.88, 0.60)
				_active_btn_touches[touch.index] = hit
				_fire_button(hit, true)
				get_viewport().set_input_as_handled()
				return
		else:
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
		if _active_btn_touches.has(drag.index):
			get_viewport().set_input_as_handled()
			return

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		var vp_size: Vector2 = get_viewport().get_visible_rect().size
		if touch.pressed:
			user_interacted.emit()
			if touch.position.x < vp_size.x * 0.40 and touch.position.y > vp_size.y * 0.45 and _joy_touch_id == -1:
				_joy_touch_id = touch.index
				_joy_origin = touch.position
			elif _drag_touch_id == -1:
				_drag_touch_id = touch.index
				_drag_last = touch.position
		else:
			if touch.index == _joy_touch_id:
				_joy_touch_id = -1
				move_vector = Vector2.ZERO
				_joy_knob.position = Vector2(38, 38)
			elif touch.index == _drag_touch_id:
				_drag_touch_id = -1
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _joy_touch_id:
			var offset: Vector2 = drag.position - _joy_origin
			if offset.length() > _joy_radius:
				offset = offset.normalized() * _joy_radius
			move_vector = offset / _joy_radius
			_joy_knob.position = Vector2(38, 38) + offset * 0.68
		elif drag.index == _drag_touch_id:
			user_interacted.emit()
			camera_drag.emit(drag.position - _drag_last)
			_drag_last = drag.position
