class_name RaceHUD
extends Control

## AFTERLANE Phase 4 — Modular Active Race HUD & Results Overlay
## Strictly HIDDEN in FREE_ROAM so open-world exploration stays clean.
## Displays honest solo standings (P1 / 1), lap counter, timer, best lap,
## checkpoint progress, countdown, WRONG WAY alert, ghost delta, and results card.

signal retry_requested()
signal free_roam_requested()

var _top_panel: PanelContainer
var _lbl_event: Label
var _lbl_pos: Label
var _lbl_timer: Label
var _lbl_meta: Label
var _lbl_ghost: Label

var _countdown_lbl: Label
var _wrong_way_panel: PanelContainer
var _results_panel: PanelContainer
var _res_title: Label
var _res_stats: Label
var _res_badge: Label

var _last_timer_txt: String = ""
var _last_meta_txt: String = ""
var _last_ghost_txt: String = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_top_bar()
	_build_countdown()
	_build_wrong_way()
	_build_results_card()
	visible = false

func _build_top_bar() -> void:
	_top_panel = PanelContainer.new()
	_top_panel.name = "ActiveRaceTopBar"
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.032, 0.044, 0.062, 0.86)
	st.border_color = Color(0.96, 0.68, 0.16, 0.72)
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	_top_panel.add_theme_stylebox_override("panel", st)
	_top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	_top_panel.add_child(v)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 14)
	v.add_child(row1)

	_lbl_pos = Label.new()
	_lbl_pos.text = "P1/1"
	_lbl_pos.add_theme_font_size_override("font_size", 16)
	_lbl_pos.add_theme_color_override("font_color", Color(0.98, 0.74, 0.18))
	row1.add_child(_lbl_pos)

	_lbl_event = Label.new()
	_lbl_event.add_theme_font_size_override("font_size", 12)
	_lbl_event.add_theme_color_override("font_color", Color(0.90, 0.94, 0.98))
	_lbl_event.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(_lbl_event)

	_lbl_timer = Label.new()
	_lbl_timer.text = "00:00.000"
	_lbl_timer.add_theme_font_size_override("font_size", 18)
	_lbl_timer.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	row1.add_child(_lbl_timer)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 14)
	v.add_child(row2)

	_lbl_meta = Label.new()
	_lbl_meta.add_theme_font_size_override("font_size", 11)
	_lbl_meta.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92))
	_lbl_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(_lbl_meta)

	_lbl_ghost = Label.new()
	_lbl_ghost.add_theme_font_size_override("font_size", 11)
	_lbl_ghost.add_theme_color_override("font_color", Color(0.28, 0.88, 1.0))
	row2.add_child(_lbl_ghost)

func _build_countdown() -> void:
	_countdown_lbl = Label.new()
	_countdown_lbl.name = "RaceCountdownLabel"
	_countdown_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_lbl.add_theme_font_size_override("font_size", 74)
	_countdown_lbl.add_theme_color_override("font_color", Color(0.99, 0.80, 0.22))
	_countdown_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.95))
	_countdown_lbl.add_theme_constant_override("outline_size", 10)
	_countdown_lbl.visible = false
	_countdown_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_countdown_lbl)

func _build_wrong_way() -> void:
	_wrong_way_panel = PanelContainer.new()
	_wrong_way_panel.name = "WrongWayAlert"
	_wrong_way_panel.visible = false
	_wrong_way_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.62, 0.08, 0.08, 0.90)
	st.border_color = Color(1.0, 0.42, 0.36, 0.95)
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	st.content_margin_left = 18
	st.content_margin_right = 18
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	_wrong_way_panel.add_theme_stylebox_override("panel", st)
	var l := Label.new()
	l.text = "WRONG WAY"
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color(1.0, 0.96, 0.96))
	_wrong_way_panel.add_child(l)
	add_child(_wrong_way_panel)

func _build_results_card() -> void:
	_results_panel = PanelContainer.new()
	_results_panel.name = "RaceResultsCard"
	_results_panel.visible = false
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.032, 0.044, 0.062, 0.95)
	st.border_color = Color(0.96, 0.68, 0.16, 0.85)
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	st.set_content_margin_all(18)
	_results_panel.add_theme_stylebox_override("panel", st)
	add_child(_results_panel)

	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(320, 0)
	col.add_theme_constant_override("separation", 10)
	_results_panel.add_child(col)

	_res_title = Label.new()
	_res_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res_title.add_theme_font_size_override("font_size", 18)
	_res_title.add_theme_color_override("font_color", Color(0.98, 0.74, 0.18))
	col.add_child(_res_title)

	_res_badge = Label.new()
	_res_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res_badge.add_theme_font_size_override("font_size", 12)
	_res_badge.add_theme_color_override("font_color", Color(0.28, 0.92, 0.58))
	col.add_child(_res_badge)

	_res_stats = Label.new()
	_res_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res_stats.add_theme_font_size_override("font_size", 14)
	_res_stats.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98))
	col.add_child(_res_stats)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	col.add_child(btn_row)

	var retry_btn := _make_btn("RETRY", Color(0.96, 0.68, 0.16))
	retry_btn.pressed.connect(func() -> void: retry_requested.emit())
	btn_row.add_child(retry_btn)

	var roam_btn := _make_btn("FREE ROAM", Color(0.76, 0.84, 0.92))
	roam_btn.pressed.connect(func() -> void: free_roam_requested.emit())
	btn_row.add_child(roam_btn)

func _make_btn(txt: String, border_col: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(132, 48)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 13)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.11, 0.16, 0.96)
	st.border_color = border_col
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	return b

func apply_layout(vp: Vector2, safe_t: float) -> void:
	if _top_panel != null:
		_top_panel.size = Vector2(340, 56)
		_top_panel.position = Vector2((vp.x - 340.0) * 0.5, safe_t + 88.0)
	if _countdown_lbl != null:
		_countdown_lbl.size = Vector2(280, 100)
		_countdown_lbl.position = Vector2((vp.x - 280.0) * 0.5, vp.y * 0.28)
	if _wrong_way_panel != null:
		_wrong_way_panel.position = Vector2((vp.x - 160.0) * 0.5, safe_t + 152.0)
	if _results_panel != null:
		_results_panel.position = Vector2((vp.x - 356.0) * 0.5, (vp.y - 250.0) * 0.5)

func get_interactive_controls() -> Array[Control]:
	var out: Array[Control] = []
	if _results_panel != null:
		out.append(_results_panel)
	return out

func update_from_manager(rm: RaceManager) -> void:
	if rm == null or rm.driving_mode == RaceManager.DrivingMode.FREE_ROAM:
		visible = false
		return
	visible = true

	if rm.results_open and rm.last_results != null:
		_top_panel.visible = false
		_countdown_lbl.visible = false
		_wrong_way_panel.visible = false
		_results_panel.visible = true
		_populate_results(rm.last_results)
		return

	_results_panel.visible = false
	_top_panel.visible = true
	var ev: RaceDefinition = rm.active_event
	if ev != null:
		_lbl_event.text = ev.event_name.to_upper()

	if rm.driving_mode == RaceManager.DrivingMode.DRIFT_CHALLENGE:
		_lbl_pos.text = "DRIFT"
		var t_rem: String = RaceTimer.format_time(rm.get_drift_time_remaining())
		if t_rem != _last_timer_txt:
			_last_timer_txt = t_rem
			_lbl_timer.text = t_rem
		var meta_d: String = "SCORE %d / %d" % [rm.drift.banked_score, ev.drift_target_score if ev != null else 0]
		if meta_d != _last_meta_txt:
			_last_meta_txt = meta_d
			_lbl_meta.text = meta_d
		_lbl_ghost.text = ""
	else:
		_lbl_pos.text = "P1/1"
		var t_txt: String = RaceTimer.format_time(rm.timer.elapsed_sec)
		if t_txt != _last_timer_txt:
			_last_timer_txt = t_txt
			_lbl_timer.text = t_txt
		var cp_tot: int = rm.active_route.get_count() if rm.active_route != null else 0
		var meta_r: String = ""
		if rm.driving_mode == RaceManager.DrivingMode.CIRCUIT and ev != null:
			var best_l: String = RaceTimer.format_time(rm.timer.best_lap_sec)
			meta_r = "LAP %d/%d  |  CP %d/%d  |  BEST %s" % [rm.current_lap, ev.lap_count, rm.next_checkpoint_idx, cp_tot, best_l]
		else:
			meta_r = "CP %d/%d  |  SOLO SPRINT" % [rm.next_checkpoint_idx, cp_tot]
		if meta_r != _last_meta_txt:
			_last_meta_txt = meta_r
			_lbl_meta.text = meta_r

		var g_txt: String = ""
		if rm.has_ghost_delta():
			var d: float = rm.get_ghost_delta_sec()
			g_txt = "%+.2fs" % d
			_lbl_ghost.add_theme_color_override("font_color", Color(0.28, 0.94, 0.56) if d <= 0.0 else Color(0.98, 0.44, 0.36))
		if g_txt != _last_ghost_txt:
			_last_ghost_txt = g_txt
			_lbl_ghost.text = g_txt

	if rm.timer.is_counting_down:
		_countdown_lbl.visible = true
		_countdown_lbl.text = rm.timer.get_countdown_display()
		_countdown_lbl.add_theme_color_override("font_color", Color(0.99, 0.80, 0.22))
	elif rm.get_go_flash_ratio() > 0.0:
		_countdown_lbl.visible = true
		_countdown_lbl.text = "GO!"
		_countdown_lbl.add_theme_color_override("font_color", Color(0.28, 0.96, 0.58, rm.get_go_flash_ratio()))
	else:
		_countdown_lbl.visible = false

	_wrong_way_panel.visible = rm.is_wrong_way

func _populate_results(res: RaceResults) -> void:
	_res_title.text = "%s COMPLETE" % res.event_name.to_upper()
	if res.is_new_best:
		_res_badge.text = "NEW PERSONAL BEST"
		_res_badge.visible = true
	else:
		_res_badge.visible = false

	if res.event_type == int(RaceDefinition.EventType.DRIFT_CHALLENGE):
		var goal_hit: String = "TARGET CLEARED" if res.drift_score >= res.drift_target_score else "TARGET %d PTS" % res.drift_target_score
		_res_stats.text = "BANKED SCORE: %d\nBEST COMBO: %.1fx\n%s" % [res.drift_score, res.best_drift_combo, goal_hit]
	else:
		var lines: String = "FINISH: P%d / %d (SOLO)\nTOTAL TIME: %s" % [res.position, res.competitor_count, RaceTimer.format_time(res.total_time_sec)]
		if res.event_type == int(RaceDefinition.EventType.CIRCUIT):
			lines += "\nBEST LAP: %s" % RaceTimer.format_time(res.best_lap_sec)
		if res.has_ghost_comparison:
			lines += "\nVS BEST: %+.3fs" % res.ghost_delta_sec
		_res_stats.text = lines
