class_name RacingHUD
extends CanvasLayer

## AFTERLANE Phase 1 — Modular Racing HUD Coordinator
## Orchestrates DrivingTelemetry, NavigationHUD, TouchControlHUD, and HUDSettings.
## Handles safe-area insets, responsive landscape scaling, keyboard bindings,
## toast banners, and the collapsible Customization/Settings drawer.
## Zero survival UI, zero on-foot controls, zero fake telemetry or multiplayer markers.

signal camera_cycle_requested()
signal zoom_delta_requested(delta_zoom: float)
signal camera_look_dragged(delta_px: Vector2)
signal weather_cycle_requested()
signal time_cycle_requested()
signal quality_cycle_requested()
signal hud_settings_updated(settings: HUDSettings)
signal event_start_requested(event_id: String)
signal event_retry_requested()
signal event_free_roam_requested()
signal mp_connect_requested(address: String, port: int, player_name: String)
signal mp_disconnect_requested()
signal garage_requested()

var settings: HUDSettings
var telemetry: DrivingTelemetry
var navigation: NavigationHUD
var touch_controls: TouchControlHUD
var multiplayer_status: MultiplayerStatusHUD
var race_hud: RaceHUD
var drift_hud: DriftHUD
var event_discovery: EventDiscoveryHUD
var multiplayer_hud: MultiplayerHUD

var _root: Control
var _status_pill: PanelContainer
var _status_label: Label
var _settings_btn: Button
var _settings_drawer: PanelContainer
var _layout_done_btn: Button
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: float = 0.0

var _vehicle_controller: VehicleController
var _layout: WorldLayout
var _is_initialized: bool = false
var _drawer_open: bool = false
var _layout_edit_mode: bool = false

# Dynamic labels inside settings drawer so values stay live
var _lbl_scale_val: Label
var _lbl_opacity_val: Label
var _lbl_sens_val: Label
var _sl_scale: HSlider
var _sl_opacity: HSlider
var _sl_sens: HSlider
var _btn_handed: Button
var _btn_preset: Button
var _btn_units: Button
var _btn_trans: Button
var _btn_mode: Button
var _btn_compass: Button
var _btn_road: Button
var _btn_edit_layout: Button
var _btn_weather: Button
var _btn_time: Button
var _btn_quality: Button
var _btn_hood: Button
var _btn_free_drift: Button
var _btn_garage: Button
var _race_manager: RaceManager
var _network_manager: NetworkManager
var _mp_status_timer: float = 0.0

var _status_vehicle_name: String = "Charger R/T Classic"
var _status_clock: String = "12:00"
var _status_weather: String = "CLEAR"
var _status_quality: String = "MED"
var _status_fps: int = 60
var _last_status_text: String = ""

# Reusable keyboard input frame (zero allocations)
var _merged_input: VehicleInputState = VehicleInputState.new()
var _kb_gear_shift: int = 0
var _kb_headlights: bool = false
var _kb_indicator: int = 0
var _kb_hood: bool = false
var _kb_reset: bool = false

func setup(world_layout: WorldLayout, vehicle_ctrl: VehicleController) -> void:
	_layout = world_layout
	_vehicle_controller = vehicle_ctrl
	layer = 5

	settings = HUDSettings.new()
	settings.load_settings()
	settings.settings_changed.connect(_on_settings_changed)

	_root = Control.new()
	_root.name = "RacingHUDRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# 1. Touch controls layer (bottom-most interactive layer inside HUD)
	touch_controls = TouchControlHUD.new()
	touch_controls.name = "TouchControlHUD"
	_root.add_child(touch_controls)
	touch_controls.camera_cycle_pressed.connect(func() -> void: camera_cycle_requested.emit())
	touch_controls.headlights_pressed.connect(_on_headlights_btn)
	touch_controls.indicator_pressed.connect(_on_indicator_btn)
	touch_controls.gear_shift_pressed.connect(_on_gear_shift_btn)
	touch_controls.recover_pressed.connect(_on_recover_btn)
	touch_controls.zoom_delta_pressed.connect(func(d: float) -> void: zoom_delta_requested.emit(d))
	touch_controls.camera_look_dragged.connect(func(d: Vector2) -> void: camera_look_dragged.emit(d))
	touch_controls.control_offset_committed.connect(_on_control_offset_committed)

	# 2. Navigation layer (compass, minimap, road name pill, fullscreen world map)
	navigation = NavigationHUD.new()
	navigation.name = "NavigationHUD"
	_root.add_child(navigation)
	navigation.setup(_layout, self)
	navigation.map_opened.connect(func() -> void:
		touch_controls.release_all_inputs()
		_root.visible = false
	)
	navigation.map_closed.connect(func() -> void:
		_root.visible = true
	)

	# 3. Driving telemetry cluster (top-right by default, mirrored in left-hand mode)
	telemetry = DrivingTelemetry.new()
	telemetry.name = "DrivingTelemetry"
	_root.add_child(telemetry)

	# 4. Top-center compact info pill + honest MultiplayerStatusHUD strip
	_build_status_pill()
	multiplayer_status = MultiplayerStatusHUD.new()
	multiplayer_status.name = "MultiplayerStatusHUD"
	_root.add_child(multiplayer_status)

	# 5. Settings toggle button + collapsible customization drawer
	_build_settings_button()
	_build_settings_drawer()

	# 5b. Phase 4 Race, Drift, and Event Discovery HUD modules
	race_hud = RaceHUD.new()
	race_hud.name = "RaceHUD"
	_root.add_child(race_hud)
	race_hud.retry_requested.connect(func() -> void: event_retry_requested.emit())
	race_hud.free_roam_requested.connect(func() -> void: event_free_roam_requested.emit())

	drift_hud = DriftHUD.new()
	drift_hud.name = "DriftHUD"
	_root.add_child(drift_hud)

	event_discovery = EventDiscoveryHUD.new()
	event_discovery.name = "EventDiscoveryHUD"
	_root.add_child(event_discovery)
	event_discovery.event_start_requested.connect(func(ev_id: String) -> void: event_start_requested.emit(ev_id))
	event_discovery.event_route_pinned.connect(func(wxz: Vector2, lbl: String) -> void:
		if navigation != null:
			navigation.set_destination(wxz, lbl)
		show_toast("Route pinned: %s" % lbl, 2.0)
	)
	event_discovery.free_roam_requested.connect(func() -> void: event_free_roam_requested.emit())

	# 5c. Phase 5 Multiplayer drawer, roster & real diagnostics overlay
	multiplayer_hud = MultiplayerHUD.new()
	multiplayer_hud.name = "MultiplayerHUD"
	_root.add_child(multiplayer_hud)
	multiplayer_hud.connect_requested.connect(func(addr: String, prt: int, nm: String) -> void:
		mp_connect_requested.emit(addr, prt, nm)
	)
	multiplayer_hud.disconnect_requested.connect(func() -> void:
		mp_disconnect_requested.emit()
	)

	# 6. Floating DONE button for touch Layout Edit mode
	_layout_done_btn = _make_drawer_btn("DONE", Vector2(88, 48))
	_layout_done_btn.name = "LayoutEditDoneButton"
	_layout_done_btn.visible = false
	_layout_done_btn.add_theme_color_override("font_color", Color(0.98, 0.78, 0.24))
	_layout_done_btn.pressed.connect(func() -> void:
		_layout_edit_mode = false
		touch_controls.set_layout_edit_mode(false)
		_layout_done_btn.visible = false
		_sync_drawer_labels()
		show_toast("HUD layout saved", 1.5)
	)
	_root.add_child(_layout_done_btn)

	# 7. Toast banner
	_build_toast_banner()

	if _vehicle_controller != null:
		_vehicle_controller.set_manual_transmission(settings.manual_transmission)
		_vehicle_controller.set_driving_mode(settings.driving_mode)
		_status_vehicle_name = _vehicle_controller.get_display_name()
		_vehicle_controller.vehicle_recovered.connect(func(msg: String) -> void: show_toast(msg))
		_vehicle_controller.transmission_mode_changed.connect(func(is_manual: bool) -> void:
			if settings.manual_transmission != is_manual:
				settings.manual_transmission = is_manual
				settings.notify_changed(true)
			touch_controls.set_gear_controls_visible(is_manual)
			_sync_drawer_labels()
		)

	_apply_hud_settings()
	refresh_touch_blocking_controls()
	get_viewport().size_changed.connect(_apply_hud_settings)
	_is_initialized = true

func refresh_touch_blocking_controls() -> void:
	if touch_controls == null:
		return
	var list: Array[Control] = []
	if _settings_btn != null:
		list.append(_settings_btn)
	if _settings_drawer != null:
		list.append(_settings_drawer)
	if _layout_done_btn != null:
		list.append(_layout_done_btn)
	if navigation != null:
		list.append_array(navigation.get_interactive_controls())
	if event_discovery != null:
		list.append_array(event_discovery.get_interactive_controls())
	if multiplayer_hud != null:
		list.append_array(multiplayer_hud.get_interactive_controls())
	if race_hud != null:
		list.append_array(race_hud.get_interactive_controls())
	touch_controls.set_blocking_ui_controls(list)

func _build_status_pill() -> void:
	_status_pill = PanelContainer.new()
	_status_pill.name = "TopStatusPill"
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.036, 0.048, 0.064, 0.78)
	st.border_color = Color(0.76, 0.82, 0.88, 0.24)
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 3
	st.content_margin_bottom = 3
	_status_pill.add_theme_stylebox_override("panel", st)
	_status_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_status_pill)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.add_theme_color_override("font_color", Color(0.90, 0.93, 0.96, 0.92))
	_status_pill.add_child(_status_label)

func _build_settings_button() -> void:
	_settings_btn = Button.new()
	_settings_btn.name = "HUDSettingsButton"
	_settings_btn.text = "HUD"
	_settings_btn.custom_minimum_size = Vector2(56, 48)
	_settings_btn.size = Vector2(56, 48)
	_settings_btn.focus_mode = Control.FOCUS_NONE
	_settings_btn.add_theme_font_size_override("font_size", 12)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.042, 0.056, 0.074, 0.86)
	st.border_color = Color(0.96, 0.65, 0.14, 0.56)
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	_settings_btn.add_theme_stylebox_override("normal", st)
	_settings_btn.add_theme_color_override("font_color", Color(0.96, 0.97, 0.98))
	_settings_btn.pressed.connect(_toggle_settings_drawer)
	_root.add_child(_settings_btn)

func _build_settings_drawer() -> void:
	_settings_drawer = PanelContainer.new()
	_settings_drawer.name = "HUDSettingsDrawer"
	_settings_drawer.visible = false
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.032, 0.044, 0.060, 0.94)
	st.border_color = Color(0.96, 0.65, 0.14, 0.62)
	st.set_border_width_all(1)
	st.set_corner_radius_all(10)
	st.set_content_margin_all(12)
	_settings_drawer.add_theme_stylebox_override("panel", st)
	_root.add_child(_settings_drawer)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(300, 320)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_settings_drawer.add_child(scroll)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)

	var hdr := HBoxContainer.new()
	col.add_child(hdr)
	var title := Label.new()
	title.text = "RACING HUD & CONTROLS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.96, 0.65, 0.14))
	hdr.add_child(title)
	var close_b := _make_drawer_btn("X", Vector2(48, 48))
	close_b.pressed.connect(_toggle_settings_drawer)
	hdr.add_child(close_b)

	# Scale slider
	var scale_pair: Dictionary = _add_slider_row(col, "HUD Scale", 0.75, 1.30, 0.05, settings.hud_scale, func(v: float) -> void:
		settings.hud_scale = v
		settings.notify_changed(true)
	)
	_lbl_scale_val = scale_pair["label"] as Label
	_sl_scale = scale_pair["slider"] as HSlider
	# Opacity slider
	var op_pair: Dictionary = _add_slider_row(col, "HUD Opacity", 0.35, 1.00, 0.05, settings.hud_opacity, func(v: float) -> void:
		settings.hud_opacity = v
		settings.notify_changed(true)
	)
	_lbl_opacity_val = op_pair["label"] as Label
	_sl_opacity = op_pair["slider"] as HSlider
	# Steering sensitivity slider
	var sens_pair: Dictionary = _add_slider_row(col, "Steer Sens", 0.60, 1.50, 0.05, settings.steer_sensitivity, func(v: float) -> void:
		settings.steer_sensitivity = v
		settings.notify_changed(true)
	)
	_lbl_sens_val = sens_pair["label"] as Label
	_sl_sens = sens_pair["slider"] as HSlider

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	col.add_child(grid)

	_btn_preset = _make_drawer_btn("", Vector2(138, 48))
	_btn_preset.pressed.connect(func() -> void:
		settings.layout_preset = (settings.layout_preset + 1) % HUDSettings.PRESET_LABELS.size()
		settings.notify_changed(true)
	)
	grid.add_child(_btn_preset)

	_btn_handed = _make_drawer_btn("", Vector2(138, 48))
	_btn_handed.pressed.connect(func() -> void:
		settings.handedness = 1 - settings.handedness
		settings.notify_changed(true)
	)
	grid.add_child(_btn_handed)

	_btn_units = _make_drawer_btn("", Vector2(138, 48))
	_btn_units.pressed.connect(func() -> void:
		settings.use_mph = not settings.use_mph
		settings.notify_changed(true)
	)
	grid.add_child(_btn_units)

	_btn_trans = _make_drawer_btn("", Vector2(138, 48))
	_btn_trans.pressed.connect(func() -> void:
		settings.manual_transmission = not settings.manual_transmission
		if _vehicle_controller != null:
			_vehicle_controller.set_manual_transmission(settings.manual_transmission)
		settings.notify_changed(true)
		show_toast("Transmission: %s" % ("MANUAL" if settings.manual_transmission else "AUTO"))
	)
	grid.add_child(_btn_trans)

	_btn_mode = _make_drawer_btn("", Vector2(138, 48))
	_btn_mode.pressed.connect(func() -> void:
		settings.driving_mode = (settings.driving_mode + 1) % VehicleController.DRIVING_MODE_LABELS.size()
		if _vehicle_controller != null:
			_vehicle_controller.set_driving_mode(settings.driving_mode)
		settings.notify_changed(true)
	)
	grid.add_child(_btn_mode)

	_btn_compass = _make_drawer_btn("", Vector2(138, 48))
	_btn_compass.pressed.connect(func() -> void:
		settings.show_compass = not settings.show_compass
		settings.notify_changed(true)
	)
	grid.add_child(_btn_compass)

	_btn_road = _make_drawer_btn("", Vector2(138, 48))
	_btn_road.pressed.connect(func() -> void:
		settings.show_road_name = not settings.show_road_name
		settings.notify_changed(true)
	)
	grid.add_child(_btn_road)

	_btn_edit_layout = _make_drawer_btn("", Vector2(138, 48))
	_btn_edit_layout.pressed.connect(func() -> void:
		_layout_edit_mode = not _layout_edit_mode
		touch_controls.set_layout_edit_mode(_layout_edit_mode)
		if _layout_done_btn != null:
			_layout_done_btn.visible = _layout_edit_mode
		if _layout_edit_mode:
			_drawer_open = false
			_settings_drawer.visible = false
		_sync_drawer_labels()
	)
	grid.add_child(_btn_edit_layout)

	_btn_weather = _make_drawer_btn("Weather", Vector2(138, 48))
	_btn_weather.pressed.connect(func() -> void: weather_cycle_requested.emit())
	grid.add_child(_btn_weather)

	_btn_time = _make_drawer_btn("Time", Vector2(138, 48))
	_btn_time.pressed.connect(func() -> void: time_cycle_requested.emit())
	grid.add_child(_btn_time)

	_btn_quality = _make_drawer_btn("Quality", Vector2(138, 48))
	_btn_quality.pressed.connect(func() -> void: quality_cycle_requested.emit())
	grid.add_child(_btn_quality)

	_btn_hood = _make_drawer_btn("Hood [H]", Vector2(138, 48))
	_btn_hood.pressed.connect(func() -> void:
		if _vehicle_controller != null:
			var open: bool = _vehicle_controller.toggle_hood()
			show_toast("Hood %s" % ("OPEN" if open else "CLOSED"))
	)
	grid.add_child(_btn_hood)

	_btn_free_drift = _make_drawer_btn("", Vector2(138, 48))
	_btn_free_drift.pressed.connect(func() -> void:
		settings.show_free_roam_drift = not settings.show_free_roam_drift
		settings.notify_changed(true)
		show_toast("Free-Roam Drift: %s" % ("ON" if settings.show_free_roam_drift else "OFF"))
	)
	grid.add_child(_btn_free_drift)

	_btn_garage = _make_drawer_btn("GARAGE", Vector2(138, 48))
	_btn_garage.add_theme_color_override("font_color", Color(0.32, 0.90, 0.54))
	_btn_garage.pressed.connect(func() -> void:
		_drawer_open = false
		_settings_drawer.visible = false
		touch_controls.release_all_inputs()
		garage_requested.emit()
	)
	grid.add_child(_btn_garage)

	var reset_row := HBoxContainer.new()
	reset_row.add_theme_constant_override("separation", 6)
	col.add_child(reset_row)

	var reset_pos_btn := _make_drawer_btn("Reset Layout", Vector2(138, 48))
	reset_pos_btn.pressed.connect(func() -> void:
		settings.reset_control_offsets()
		show_toast("Control layout reset")
	)
	reset_row.add_child(reset_pos_btn)

	var reset_all_btn := _make_drawer_btn("Reset Defaults", Vector2(138, 48))
	reset_all_btn.pressed.connect(func() -> void:
		settings.reset_defaults(true)
		if _vehicle_controller != null:
			_vehicle_controller.set_manual_transmission(settings.manual_transmission)
			_vehicle_controller.set_driving_mode(settings.driving_mode)
		show_toast("HUD defaults restored")
	)
	reset_row.add_child(reset_all_btn)

func _add_slider_row(parent: VBoxContainer, label_txt: String, min_v: float, max_v: float, step_v: float, init_v: float, on_change: Callable) -> Dictionary:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	parent.add_child(row)
	var top := HBoxContainer.new()
	row.add_child(top)
	var l := Label.new()
	l.text = label_txt
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", Color(0.86, 0.90, 0.94))
	top.add_child(l)
	var val_lbl := Label.new()
	val_lbl.text = "%.2f" % init_v
	val_lbl.add_theme_font_size_override("font_size", 11)
	val_lbl.add_theme_color_override("font_color", Color(0.96, 0.65, 0.14))
	top.add_child(val_lbl)
	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.value = init_v
	sl.custom_minimum_size = Vector2(0, 32)
	sl.value_changed.connect(func(v: float) -> void:
		val_lbl.text = "%.2f" % v
		on_change.call(v)
	)
	row.add_child(sl)
	return {"label": val_lbl, "slider": sl}

func _make_drawer_btn(txt: String, min_sz: Vector2) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = min_sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 11)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.11, 0.15, 0.95)
	st.border_color = Color(0.76, 0.82, 0.88, 0.30)
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	return b

func _build_toast_banner() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "RacingToastBanner"
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.04, 0.055, 0.075, 0.92)
	st.border_color = Color(0.96, 0.65, 0.14, 0.85)
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	_toast_panel.add_theme_stylebox_override("panel", st)
	_root.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.add_theme_font_size_override("font_size", 13)
	_toast_label.add_theme_color_override("font_color", Color(0.96, 0.97, 0.98))
	_toast_panel.add_child(_toast_label)

func show_toast(message: String, duration_sec: float = 2.4) -> void:
	if _toast_panel == null or _toast_label == null:
		return
	_toast_label.text = message
	_toast_panel.visible = true
	_toast_timer = duration_sec
	var vp: Vector2 = get_viewport().get_visible_rect().size
	_toast_panel.position = Vector2((vp.x - maxf(_toast_panel.size.x, 220.0)) * 0.5, 72.0)

func _toggle_settings_drawer() -> void:
	_drawer_open = not _drawer_open
	if _settings_drawer != null:
		_settings_drawer.visible = _drawer_open
	if _drawer_open:
		touch_controls.release_all_inputs()
		if event_discovery != null:
			event_discovery.close_drawer()
		_layout_edit_mode = false
		touch_controls.set_layout_edit_mode(false)
		if _layout_done_btn != null:
			_layout_done_btn.visible = false
		_sync_drawer_labels()

func _sync_drawer_labels() -> void:
	if _lbl_scale_val != null: _lbl_scale_val.text = "%.2f" % settings.hud_scale
	if _lbl_opacity_val != null: _lbl_opacity_val.text = "%.2f" % settings.hud_opacity
	if _lbl_sens_val != null: _lbl_sens_val.text = "%.2f" % settings.steer_sensitivity
	if _sl_scale != null: _sl_scale.set_value_no_signal(settings.hud_scale)
	if _sl_opacity != null: _sl_opacity.set_value_no_signal(settings.hud_opacity)
	if _sl_sens != null: _sl_sens.set_value_no_signal(settings.steer_sensitivity)
	if _btn_preset != null: _btn_preset.text = "Preset: %s" % settings.get_preset_label()
	if _btn_handed != null: _btn_handed.text = "Layout: %s" % settings.get_handedness_label()
	if _btn_units != null: _btn_units.text = "Units: %s" % ("MPH" if settings.use_mph else "KM/H")
	if _btn_trans != null: _btn_trans.text = "Trans: %s" % ("MANUAL" if settings.manual_transmission else "AUTO")
	if _btn_mode != null:
		var mlbl: String = VehicleController.DRIVING_MODE_LABELS[clampi(settings.driving_mode, 0, VehicleController.DRIVING_MODE_LABELS.size() - 1)]
		_btn_mode.text = "Mode: %s" % mlbl
	if _btn_compass != null: _btn_compass.text = "Compass: %s" % ("ON" if settings.show_compass else "OFF")
	if _btn_road != null: _btn_road.text = "Road: %s" % ("ON" if settings.show_road_name else "OFF")
	if _btn_edit_layout != null: _btn_edit_layout.text = "Edit: %s" % ("DONE" if _layout_edit_mode else "DRAG")
	if _btn_weather != null: _btn_weather.text = "Weather: %s" % _status_weather
	if _btn_quality != null: _btn_quality.text = "Quality: %s" % _status_quality
	if _btn_free_drift != null: _btn_free_drift.text = "Roam Drift: %s" % ("ON" if settings.show_free_roam_drift else "OFF")

func _on_settings_changed() -> void:
	_apply_hud_settings()
	hud_settings_updated.emit(settings)

func _apply_hud_settings() -> void:
	if _root == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x < 10.0 or vp.y < 10.0:
		vp = Vector2(1280, 720)

	# Compute display safe-area margins cleanly on Android notches/cutouts
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var win_sz: Vector2i = DisplayServer.window_get_size()
	var sx: float = vp.x / maxf(float(win_sz.x), 1.0)
	var sy: float = vp.y / maxf(float(win_sz.y), 1.0)
	var safe_l: float = clampf(float(safe.position.x) * sx, 12.0, 56.0)
	var safe_t: float = clampf(float(safe.position.y) * sy, 8.0, 36.0)
	var safe_r: float = clampf(float(maxi(0, win_sz.x - safe.end.x)) * sx, 12.0, 56.0)
	var safe_b: float = clampf(float(maxi(0, win_sz.y - safe.end.y)) * sy, 8.0, 36.0)

	# Apply global HUD opacity without obscuring interactive hit areas
	telemetry.modulate.a = settings.hud_opacity
	navigation.modulate.a = settings.hud_opacity
	touch_controls.modulate.a = settings.hud_opacity

	touch_controls.set_safe_margins(safe_l, safe_t, safe_r, safe_b)
	touch_controls.apply_settings(settings, vp)
	touch_controls.set_gear_controls_visible(settings.manual_transmission)

	telemetry.apply_layout_preset(settings.layout_preset, settings.show_drivetrain)
	var t_sz: Vector2 = telemetry.custom_minimum_size
	telemetry.size = t_sz

	navigation.set_display_options(settings.show_compass, settings.show_road_name)
	var mm_frame: Control = navigation.get_map_frame()
	var left_hand: bool = (settings.handedness == HUDSettings.Handedness.LEFT_HANDED)

	if left_hand:
		if mm_frame != null:
			mm_frame.position = Vector2(vp.x - safe_r - mm_frame.size.x - 4.0, safe_t + 4.0) + settings.get_control_offset("minimap")
		telemetry.position = Vector2(safe_l + 4.0, safe_t + 6.0) + settings.get_control_offset("speedo")
		_settings_btn.position = Vector2(safe_l + t_sz.x + 14.0, safe_t + 6.0)
		_settings_drawer.position = Vector2(safe_l + 12.0, safe_t + 62.0)
	else:
		if mm_frame != null:
			mm_frame.position = Vector2(safe_l + 4.0, safe_t + 4.0) + settings.get_control_offset("minimap")
		telemetry.position = Vector2(vp.x - safe_r - t_sz.x - 4.0, safe_t + 6.0) + settings.get_control_offset("speedo")
		_settings_btn.position = Vector2(vp.x - safe_r - t_sz.x - 68.0, safe_t + 6.0)
		_settings_drawer.position = Vector2(vp.x - safe_r - 336.0, safe_t + 62.0)

	var compass: HudWidgets.CompassStrip = navigation.get_compass()
	if compass != null:
		compass.position = Vector2((vp.x - 272.0) * 0.5, safe_t + 4.0)
	_status_pill.position = Vector2((vp.x - maxf(_status_pill.size.x, 240.0)) * 0.5, safe_t + (34.0 if settings.show_compass else 6.0))
	if multiplayer_status != null:
		multiplayer_status.position = Vector2((vp.x - maxf(multiplayer_status.size.x, 340.0)) * 0.5, _status_pill.position.y + 26.0)
	if _layout_done_btn != null:
		_layout_done_btn.position = Vector2((vp.x - 88.0) * 0.5, safe_t + 104.0)
	if race_hud != null:
		race_hud.apply_layout(vp, safe_t)
	if drift_hud != null:
		drift_hud.apply_layout(vp, safe_r, safe_t, left_hand, safe_l)
	if event_discovery != null:
		event_discovery.apply_layout(vp, safe_l, safe_r, safe_t, left_hand, _settings_btn.position)
	if multiplayer_hud != null:
		multiplayer_hud.apply_layout(vp, safe_l, safe_r, safe_t, left_hand, _settings_btn.position)
	refresh_touch_blocking_controls()
	_sync_drawer_labels()

func _on_control_offset_committed(key: String, offset: Vector2) -> void:
	settings.set_control_offset(key, offset)
	settings.save()

func _on_headlights_btn() -> void:
	if _vehicle_controller != null:
		var on: bool = _vehicle_controller.toggle_headlights()
		show_toast("Headlights %s" % ("ON" if on else "OFF"), 1.6)

func _on_indicator_btn(mode: int) -> void:
	if _vehicle_controller != null:
		_vehicle_controller.set_indicator(mode)

func _on_gear_shift_btn(delta_g: int) -> void:
	if _vehicle_controller == null:
		return
	if not settings.manual_transmission:
		settings.manual_transmission = true
		_vehicle_controller.set_manual_transmission(true)
		settings.notify_changed(true)
	if delta_g > 0:
		_vehicle_controller.shift_up()
	else:
		_vehicle_controller.shift_down()

func _on_recover_btn() -> void:
	if _vehicle_controller != null:
		_vehicle_controller.recover_to_nearest_road()

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ek := event as InputEventKey
	if not ek.pressed or ek.echo:
		return
	match ek.keycode:
		KEY_C, KEY_V:
			camera_cycle_requested.emit()
		KEY_L:
			_kb_headlights = true
		KEY_Q:
			_kb_gear_shift = -1
		KEY_E:
			_kb_gear_shift = 1
		KEY_H:
			_kb_hood = true
		KEY_R:
			_kb_reset = true
		KEY_Z:
			_kb_indicator = -1
		KEY_X:
			_kb_indicator = 1
		KEY_M:
			if navigation.is_world_map_open():
				navigation.close_world_map()
			else:
				navigation.open_world_map()
		KEY_ESCAPE:
			if navigation.is_world_map_open():
				navigation.close_world_map()
			elif _layout_edit_mode:
				_layout_edit_mode = false
				touch_controls.set_layout_edit_mode(false)
				if _layout_done_btn != null:
					_layout_done_btn.visible = false
			elif event_discovery != null and event_discovery.is_drawer_open():
				event_discovery.close_drawer()
			elif multiplayer_hud != null and multiplayer_hud.is_drawer_open():
				multiplayer_hud.close_drawer()
			elif _drawer_open:
				_toggle_settings_drawer()

func bind_race_manager(rm: RaceManager) -> void:
	_race_manager = rm
	if _race_manager != null and settings != null:
		_race_manager.set_free_roam_drift_enabled(settings.show_free_roam_drift)

func bind_network_manager(net: NetworkManager) -> void:
	_network_manager = net
	if multiplayer_hud != null:
		multiplayer_hud.bind_network_manager(net)

func collect_vehicle_input(delta: float) -> VehicleInputState:
	_merged_input.reset()
	var race_overlay_open: bool = (
		(event_discovery != null and event_discovery.is_drawer_open())
		or (multiplayer_hud != null and multiplayer_hud.is_drawer_open())
		or (_race_manager != null and _race_manager.results_open)
	)
	var controls_blocked: bool = (not _is_initialized or navigation.is_world_map_open() or _layout_edit_mode or _drawer_open or race_overlay_open)
	if touch_controls != null:
		touch_controls.set_input_blocked(controls_blocked)
	if controls_blocked:
		return _merged_input

	touch_controls.step_controls(delta)
	touch_controls.write_touch_input(_merged_input)

	# Keyboard / desktop fallback cleanly merged without cancelling touch input
	var kb_steer: float = 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kb_steer += 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kb_steer -= 1.0
	if absf(kb_steer) > 0.01:
		_merged_input.steer = clampf(kb_steer * settings.steer_sensitivity, -1.0, 1.0)

	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		_merged_input.throttle = 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		_merged_input.reverse = 1.0
	if Input.is_key_pressed(KEY_SPACE):
		_merged_input.brake = 1.0
	if Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_B):
		_merged_input.handbrake = 1.0
	if Input.is_key_pressed(KEY_F):
		_merged_input.horn_pressed = true

	_merged_input.gear_shift = _kb_gear_shift
	_kb_gear_shift = 0
	_merged_input.headlights_toggle_pressed = _kb_headlights
	_kb_headlights = false
	_merged_input.indicator_input = _kb_indicator
	_kb_indicator = 0
	_merged_input.hood_toggle_pressed = _kb_hood
	_kb_hood = false
	_merged_input.reset_pressed = _kb_reset
	_kb_reset = false

	return _merged_input

func set_environment_status(clock_text: String, weather_text: String, quality_text: String, fps: int, surface_text: String = "ASPHALT") -> void:
	_status_clock = clock_text
	_status_weather = weather_text
	_status_quality = quality_text
	_status_fps = fps
	var txt: String = "%s  |  %s  |  %s  |  %s  |  %d FPS" % [_status_vehicle_name, _status_clock, _status_weather, _status_quality, _status_fps]
	if txt != _last_status_text:
		_last_status_text = txt
		if _status_label != null:
			_status_label.text = txt
	if multiplayer_status != null:
		multiplayer_status.set_world_status(_status_weather, _status_clock, surface_text)

func update_hud(delta: float, road_name: String, camera_label: String) -> void:
	if not _is_initialized or _vehicle_controller == null:
		return

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_panel != null:
			_toast_panel.visible = false

	var vs: VehicleVisualState = _vehicle_controller.get_visual_state()
	var spd_kmh: float = _vehicle_controller.get_speed_kmh()
	var slip: bool = vs.handbrake_active and spd_kmh > 10.0

	telemetry.update_telemetry(
		delta,
		spd_kmh,
		vs.rpm_ratio,
		vs.gear_label,
		_vehicle_controller.is_manual_transmission(),
		settings.use_mph,
		_vehicle_controller.get_driving_mode_label(),
		_vehicle_controller.get_drivetrain_label(),
		vs.surface_type,
		vs.headlights_on,
		vs.handbrake_active,
		vs.indicator_mode,
		vs.indicator_blink_on,
		slip
	)

	navigation.set_road_name(road_name)
	navigation.update_navigation(_vehicle_controller.get_world_position_xz(), _vehicle_controller.get_yaw())
	touch_controls.set_status_highlights(vs.headlights_on, vs.indicator_mode, camera_label)

	if _race_manager != null:
		if race_hud != null:
			race_hud.update_from_manager(_race_manager)
		if drift_hud != null:
			drift_hud.update_from_manager(_race_manager, settings.show_free_roam_drift)
		if event_discovery != null:
			event_discovery.update_from_manager(delta, _race_manager, _vehicle_controller.get_world_position_xz())

	if _network_manager != null:
		if multiplayer_hud != null:
			multiplayer_hud.update_from_network(delta, _network_manager)
		_mp_status_timer += delta
		if _mp_status_timer >= 0.25:
			_mp_status_timer = 0.0
			if multiplayer_status != null:
				var d: NetworkDiagnostics = _network_manager.diagnostics
				var ses_lbl: String = "Offline Free Roam"
				if _network_manager.conn_state == NetworkManager.ConnState.CONNECTING:
					ses_lbl = "Connecting %s:%d" % [_network_manager.config.server_address, _network_manager.config.server_port]
				elif _network_manager.conn_state == NetworkManager.ConnState.ONLINE:
					ses_lbl = "Session %s" % _network_manager.session.session_id
				elif _network_manager.conn_state == NetworkManager.ConnState.OFFLINE:
					ses_lbl = d.disconnect_reason if not d.disconnect_reason.is_empty() else "Disconnected"
				multiplayer_status.set_connection_state(_network_manager.conn_state, ses_lbl)
				multiplayer_status.set_network_metrics(d.connected_players, d.ping_ms, d.packet_loss_pct)
			if navigation != null:
				navigation.set_multiplayer_markers(_network_manager.get_remote_map_markers())

func release_all_touch_inputs() -> void:
	if touch_controls != null:
		touch_controls.release_all_inputs()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release_all_touch_inputs()
