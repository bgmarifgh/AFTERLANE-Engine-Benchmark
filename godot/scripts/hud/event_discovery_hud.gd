class_name EventDiscoveryHUD
extends Control

## AFTERLANE Phase 4 — In-Car Open-World Event Discovery Interface
## Optional non-intrusive event picker and proximity start prompt using real
## CityRoadNetwork world coordinates. Player always stays inside the vehicle
## (NO walking, NO forced auto-start).

signal event_start_requested(event_id: String)
signal event_route_pinned(world_xz: Vector2, label: String)
signal free_roam_requested()

var _events_btn: Button
var _drawer_panel: PanelContainer
var _list_box: VBoxContainer
var _prompt_panel: PanelContainer
var _prompt_label: Label
var _prompt_start_btn: Button

var _drawer_open: bool = false
var _prompt_event_id: String = ""
var _last_refresh_t: float = 0.0
var _rm: RaceManager
var _car_xz: Vector2 = Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_toggle_button()
	_build_proximity_prompt()
	_build_events_drawer()

func _build_toggle_button() -> void:
	_events_btn = Button.new()
	_events_btn.name = "EventsDrawerButton"
	_events_btn.text = "EVENTS"
	_events_btn.custom_minimum_size = Vector2(76, 48)
	_events_btn.size = Vector2(76, 48)
	_events_btn.focus_mode = Control.FOCUS_NONE
	_events_btn.add_theme_font_size_override("font_size", 11)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.042, 0.056, 0.074, 0.88)
	st.border_color = Color(0.28, 0.86, 1.0, 0.65)
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	_events_btn.add_theme_stylebox_override("normal", st)
	_events_btn.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	_events_btn.pressed.connect(toggle_drawer)
	add_child(_events_btn)

func _build_proximity_prompt() -> void:
	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "EventProximityPrompt"
	_prompt_panel.visible = false
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.032, 0.048, 0.068, 0.92)
	st.border_color = Color(0.98, 0.72, 0.16, 0.85)
	st.set_border_width_all(1)
	st.set_corner_radius_all(10)
	st.set_content_margin_all(8)
	_prompt_panel.add_theme_stylebox_override("panel", st)
	add_child(_prompt_panel)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_prompt_panel.add_child(h)

	_prompt_label = Label.new()
	_prompt_label.add_theme_font_size_override("font_size", 12)
	_prompt_label.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	h.add_child(_prompt_label)

	_prompt_start_btn = _make_btn("START", Color(0.98, 0.72, 0.16), Vector2(78, 48))
	_prompt_start_btn.pressed.connect(func() -> void:
		if not _prompt_event_id.is_empty():
			event_start_requested.emit(_prompt_event_id)
	)
	h.add_child(_prompt_start_btn)

func _build_events_drawer() -> void:
	_drawer_panel = PanelContainer.new()
	_drawer_panel.name = "EventDiscoveryDrawer"
	_drawer_panel.visible = false
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.032, 0.044, 0.062, 0.95)
	st.border_color = Color(0.28, 0.86, 1.0, 0.72)
	st.set_border_width_all(1)
	st.set_corner_radius_all(10)
	st.set_content_margin_all(12)
	_drawer_panel.add_theme_stylebox_override("panel", st)
	add_child(_drawer_panel)

	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(332, 0)
	col.add_theme_constant_override("separation", 8)
	_drawer_panel.add_child(col)

	var hdr := HBoxContainer.new()
	col.add_child(hdr)
	var t := Label.new()
	t.text = "OPEN-WORLD EVENTS"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("font_size", 13)
	t.add_theme_color_override("font_color", Color(0.28, 0.86, 1.0))
	hdr.add_child(t)

	var close_b := _make_btn("X", Color(0.76, 0.82, 0.88), Vector2(48, 48))
	close_b.pressed.connect(close_drawer)
	hdr.add_child(close_b)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(332, 260)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_box)

func _make_btn(txt: String, border_col: Color, min_sz: Vector2) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = min_sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 11)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.11, 0.16, 0.96)
	st.border_color = border_col
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	return b

func apply_layout(vp: Vector2, safe_l: float, safe_r: float, safe_t: float, left_hand: bool, settings_btn_pos: Vector2) -> void:
	if _events_btn != null:
		if left_hand:
			_events_btn.position = Vector2(settings_btn_pos.x + 64.0, safe_t + 6.0)
		else:
			_events_btn.position = Vector2(settings_btn_pos.x - 84.0, safe_t + 6.0)
	if _drawer_panel != null:
		var dx: float = safe_l + 12.0 if left_hand else (vp.x - safe_r - 360.0)
		_drawer_panel.position = Vector2(dx, safe_t + 62.0)
	if _prompt_panel != null:
		_prompt_panel.position = Vector2((vp.x - 290.0) * 0.5, vp.y - 126.0)

func get_interactive_controls() -> Array[Control]:
	var out: Array[Control] = []
	if _events_btn != null:
		out.append(_events_btn)
	if _prompt_panel != null:
		out.append(_prompt_panel)
	if _drawer_panel != null:
		out.append(_drawer_panel)
	return out

func is_drawer_open() -> bool:
	return _drawer_open

func toggle_drawer() -> void:
	if _drawer_open:
		close_drawer()
	else:
		_drawer_open = true
		_drawer_panel.visible = true
		_rebuild_list()

func close_drawer() -> void:
	_drawer_open = false
	if _drawer_panel != null:
		_drawer_panel.visible = false

func update_from_manager(delta: float, rm: RaceManager, car_xz: Vector2) -> void:
	_rm = rm
	_car_xz = car_xz
	if rm == null:
		return

	if rm.driving_mode == RaceManager.DrivingMode.FREE_ROAM:
		_events_btn.text = "EVENTS"
	else:
		_events_btn.text = "ABORT" if not rm.results_open else "EVENTS"

	# Update proximity prompt gently (every 0.2 s to save mobile UI overhead)
	_last_refresh_t += delta
	if _last_refresh_t >= 0.20:
		_last_refresh_t = 0.0
		var near: Dictionary = rm.get_nearest_start_event(car_xz)
		if near.is_empty() or _drawer_open:
			_prompt_panel.visible = false
			_prompt_event_id = ""
		else:
			var ev: RaceDefinition = near["event"] as RaceDefinition
			var d_m: int = int(roundf(float(near["distance_m"])))
			_prompt_event_id = ev.event_id
			_prompt_label.text = "%s (%s) • %dm" % [ev.event_name, ev.get_type_label(), d_m]
			_prompt_panel.visible = true

func _rebuild_list() -> void:
	if _list_box == null or _rm == null:
		return
	for ch in _list_box.get_children():
		ch.queue_free()

	if _rm.driving_mode != RaceManager.DrivingMode.FREE_ROAM:
		var exit_b := _make_btn("EXIT EVENT → FREE ROAM", Color(0.98, 0.44, 0.34), Vector2(310, 48))
		exit_b.pressed.connect(func() -> void:
			close_drawer()
			free_roam_requested.emit()
		)
		_list_box.add_child(exit_b)

	var items: Array[Dictionary] = _rm.get_event_list_snapshot(_car_xz)
	for item in items:
		var ev: RaceDefinition = item["event"] as RaceDefinition
		var dist_m: int = int(roundf(float(item["distance_m"])))
		var bt: float = float(item["best_time"])
		var bs: int = int(item["best_score"])

		var card := PanelContainer.new()
		var cs := StyleBoxFlat.new()
		cs.bg_color = Color(0.06, 0.088, 0.12, 0.94)
		cs.border_color = Color(0.68, 0.78, 0.88, 0.30)
		cs.set_border_width_all(1)
		cs.set_corner_radius_all(8)
		cs.set_content_margin_all(8)
		card.add_theme_stylebox_override("panel", cs)
		_list_box.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)

		var name_l := Label.new()
		name_l.text = "%s  [%s]" % [ev.event_name, ev.get_type_label()]
		name_l.add_theme_font_size_override("font_size", 12)
		name_l.add_theme_color_override("font_color", Color(0.98, 0.78, 0.28))
		cv.add_child(name_l)

		var rec_str: String = ("Best: %s" % RaceTimer.format_time(bt)) if bt > 0.0 else "Best: --"
		if ev.event_type == RaceDefinition.EventType.DRIFT_CHALLENGE:
			rec_str = "Best: %d / %d pts" % [bs, ev.drift_target_score]
		var meta_l := Label.new()
		meta_l.text = "%dm away  •  %s" % [dist_m, rec_str]
		meta_l.add_theme_font_size_override("font_size", 11)
		meta_l.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92))
		cv.add_child(meta_l)

		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 6)
		cv.add_child(actions)

		var ev_id: String = ev.event_id
		var start_xz := Vector2(ev.start_pos.x, ev.start_pos.z)
		var ev_name: String = ev.event_name

		var nav_b := _make_btn("NAV", Color(0.28, 0.86, 1.0), Vector2(88, 48))
		nav_b.pressed.connect(func() -> void:
			event_route_pinned.emit(start_xz, ev_name)
			close_drawer()
		)
		actions.add_child(nav_b)

		var go_b := _make_btn("START", Color(0.28, 0.92, 0.56), Vector2(118, 48))
		go_b.pressed.connect(func() -> void:
			close_drawer()
			event_start_requested.emit(ev_id)
		)
		actions.add_child(go_b)
