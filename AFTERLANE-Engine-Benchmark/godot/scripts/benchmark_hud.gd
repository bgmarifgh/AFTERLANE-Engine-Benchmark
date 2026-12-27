class_name BenchmarkHud
extends CanvasLayer

signal interact_pressed
signal toggle_cycle_pressed
signal toggle_shadows_pressed
signal zoom_delta(delta: float)
signal camera_drag(delta: Vector2)
signal start_benchmark_pressed
signal export_json_pressed

var move_vector: Vector2 = Vector2.ZERO
var sprint_active: bool = false

var _metrics_panel: PanelContainer
var _metrics_label: Label
var _budget_bar: ProgressBar
var _status_label: Label
var _prompt_label: Label
var _collapse_btn: Button
var _collapsed: bool = false

var _joy_touch_id: int = -1
var _joy_origin: Vector2 = Vector2.ZERO
var _joy_radius: float = 56.0
var _joy_base: Control
var _joy_knob: ColorRect
var _drag_touch_id: int = -1
var _drag_last: Vector2 = Vector2.ZERO

var _sprint_btn: Button
var _cycle_btn: Button
var _shadow_btn: Button
var _bench_btn: Button

func _ready() -> void:
	_build_ui()

func _make_button(text: String, min_size: Vector2 = Vector2(64, 48)) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 13)
	return btn

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top-left compact metrics card
	_metrics_panel = PanelContainer.new()
	_metrics_panel.position = Vector2(12, 12)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.12, 0.78)
	style.border_color = Color(0.89, 0.60, 0.17, 0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(10)
	_metrics_panel.add_theme_stylebox_override("panel", style)
	root.add_child(_metrics_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_metrics_panel.add_child(vbox)

	var title := Label.new()
	title.text = "AFTERLANE BENCH · GODOT 4 (GL Compat)"
	title.add_theme_font_size_override("font_size", 12)
	title.modulate = Color(0.95, 0.72, 0.30)
	vbox.add_child(title)

	_metrics_label = Label.new()
	_metrics_label.add_theme_font_size_override("font_size", 12)
	_metrics_label.text = "Initializing..."
	vbox.add_child(_metrics_label)

	_budget_bar = ProgressBar.new()
	_budget_bar.min_value = 0.0
	_budget_bar.max_value = 50.0
	_budget_bar.show_percentage = false
	_budget_bar.custom_minimum_size = Vector2(210, 8)
	vbox.add_child(_budget_bar)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.modulate = Color(0.80, 0.85, 0.90)
	_status_label.text = "Unverified on Adreno 612 until physical test"
	vbox.add_child(_status_label)

	# Top-right toolbar (48px minimum touch targets)
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_bar.offset_left = -12
	top_bar.offset_right = -12
	top_bar.offset_top = 12
	top_bar.offset_bottom = 60
	top_bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_bar.add_theme_constant_override("separation", 6)
	root.add_child(top_bar)

	_bench_btn = _make_button("2m Run", Vector2(74, 48))
	_bench_btn.pressed.connect(func(): start_benchmark_pressed.emit())
	top_bar.add_child(_bench_btn)

	var export_btn := _make_button("JSON", Vector2(60, 48))
	export_btn.pressed.connect(func(): export_json_pressed.emit())
	top_bar.add_child(export_btn)

	_shadow_btn = _make_button("Shd:ON", Vector2(70, 48))
	_shadow_btn.pressed.connect(func(): toggle_shadows_pressed.emit())
	top_bar.add_child(_shadow_btn)

	_cycle_btn = _make_button("Sky:ON", Vector2(70, 48))
	_cycle_btn.pressed.connect(func(): toggle_cycle_pressed.emit())
	top_bar.add_child(_cycle_btn)

	_collapse_btn = _make_button("HUD", Vector2(54, 48))
	_collapse_btn.pressed.connect(_toggle_hud_collapse)
	top_bar.add_child(_collapse_btn)

	# Center interaction prompt
	_prompt_label = Label.new()
	_prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_label.offset_left = -160
	_prompt_label.offset_right = 160
	_prompt_label.offset_top = -120
	_prompt_label.offset_bottom = -92
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 14)
	_prompt_label.modulate = Color(1.0, 0.85, 0.45)
	_prompt_label.text = ""
	root.add_child(_prompt_label)

	# Bottom-left virtual joystick visual
	_joy_base = Control.new()
	_joy_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joy_base.offset_left = 24
	_joy_base.offset_right = 144
	_joy_base.offset_top = -144
	_joy_base.offset_bottom = -24
	_joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_joy_base)

	var base_bg := ColorRect.new()
	base_bg.size = Vector2(120, 120)
	base_bg.color = Color(0.10, 0.14, 0.18, 0.36)
	base_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_base.add_child(base_bg)

	_joy_knob = ColorRect.new()
	_joy_knob.size = Vector2(44, 44)
	_joy_knob.position = Vector2(38, 38)
	_joy_knob.color = Color(0.89, 0.60, 0.17, 0.72)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_base.add_child(_joy_knob)

	# Bottom-right action buttons (48px+ targets)
	var actions := HBoxContainer.new()
	actions.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	actions.offset_left = -18
	actions.offset_right = -18
	actions.offset_top = -72
	actions.offset_bottom = -24
	actions.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	actions.add_theme_constant_override("separation", 8)
	root.add_child(actions)

	var zoom_out := _make_button("-", Vector2(48, 48))
	zoom_out.pressed.connect(func(): zoom_delta.emit(1.6))
	actions.add_child(zoom_out)

	var zoom_in := _make_button("+", Vector2(48, 48))
	zoom_in.pressed.connect(func(): zoom_delta.emit(-1.6))
	actions.add_child(zoom_in)

	_sprint_btn = _make_button("Sprint", Vector2(72, 48))
	_sprint_btn.pressed.connect(_toggle_sprint)
	actions.add_child(_sprint_btn)

	var interact_btn := _make_button("Interact", Vector2(86, 48))
	interact_btn.pressed.connect(func(): interact_pressed.emit())
	actions.add_child(interact_btn)

func _toggle_sprint() -> void:
	sprint_active = not sprint_active
	_sprint_btn.text = "Run*" if sprint_active else "Sprint"

func _toggle_hud_collapse() -> void:
	_collapsed = not _collapsed
	_metrics_panel.visible = not _collapsed

func set_cycle_enabled(enabled: bool) -> void:
	_cycle_btn.text = "Sky:ON" if enabled else "Sky:OFF"

func set_shadows_enabled(enabled: bool) -> void:
	_shadow_btn.text = "Shd:ON" if enabled else "Shd:OFF"

func set_bench_label(text: String) -> void:
	_bench_btn.text = text

func set_prompt(text: String) -> void:
	_prompt_label.text = text

func set_status(text: String) -> void:
	_status_label.text = text

func update_metrics(text: String, frame_ms: float) -> void:
	_metrics_label.text = text
	_budget_bar.value = clampf(frame_ms, 0.0, 50.0)
	var col := Color(0.24, 0.78, 0.45) if frame_ms <= 33.3 else Color(0.92, 0.35, 0.28)
	_budget_bar.modulate = col

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		var vp_size := get_viewport().get_visible_rect().size
		if touch.pressed:
			if touch.position.x < vp_size.x * 0.42 and touch.position.y > vp_size.y * 0.38 and _joy_touch_id == -1:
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
			var offset := drag.position - _joy_origin
			if offset.length() > _joy_radius:
				offset = offset.normalized() * _joy_radius
			move_vector = offset / _joy_radius
			_joy_knob.position = Vector2(38, 38) + offset * 0.65
		elif drag.index == _drag_touch_id:
			camera_drag.emit(drag.position - _drag_last)
			_drag_last = drag.position
