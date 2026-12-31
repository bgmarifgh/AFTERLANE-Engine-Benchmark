class_name DriftHUD
extends Control

## AFTERLANE Phase 4 — Modular Drift Telemetry HUD
## Shown ONLY during DRIFT_CHALLENGE or when the player enables Free-Roam Drift.
## Displays live angle, direction, unbanked score, combo multiplier, combo timer bar,
## banked score, target progress, and BANKED / COMBO LOST flash feedback.

var _panel: PanelContainer
var _lbl_live: Label
var _lbl_angle: Label
var _lbl_mult: Label
var _timer_bar: ProgressBar
var _lbl_banked: Label
var _lbl_feedback: Label

var _last_live: String = ""
var _last_banked: String = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_panel()
	visible = false

func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.name = "DriftTelemetryPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.036, 0.046, 0.064, 0.84)
	st.border_color = Color(0.96, 0.44, 0.24, 0.72)
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	_panel.add_theme_stylebox_override("panel", st)
	add_child(_panel)

	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(204, 0)
	v.add_theme_constant_override("separation", 4)
	_panel.add_child(v)

	var hdr := HBoxContainer.new()
	v.add_child(hdr)

	_lbl_angle = Label.new()
	_lbl_angle.text = "DRIFT  0°"
	_lbl_angle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_angle.add_theme_font_size_override("font_size", 11)
	_lbl_angle.add_theme_color_override("font_color", Color(0.98, 0.72, 0.34))
	hdr.add_child(_lbl_angle)

	_lbl_mult = Label.new()
	_lbl_mult.text = "1.0x"
	_lbl_mult.add_theme_font_size_override("font_size", 14)
	_lbl_mult.add_theme_color_override("font_color", Color(0.28, 0.90, 1.0))
	hdr.add_child(_lbl_mult)

	_lbl_live = Label.new()
	_lbl_live.text = "0"
	_lbl_live.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_live.add_theme_font_size_override("font_size", 24)
	_lbl_live.add_theme_color_override("font_color", Color(1.0, 0.96, 0.92))
	v.add_child(_lbl_live)

	_timer_bar = ProgressBar.new()
	_timer_bar.min_value = 0.0
	_timer_bar.max_value = 1.0
	_timer_bar.value = 0.0
	_timer_bar.show_percentage = false
	_timer_bar.custom_minimum_size = Vector2(0, 6)
	var bg_b := StyleBoxFlat.new()
	bg_b.bg_color = Color(0.14, 0.18, 0.22, 0.85)
	bg_b.set_corner_radius_all(3)
	_timer_bar.add_theme_stylebox_override("background", bg_b)
	var fg_b := StyleBoxFlat.new()
	fg_b.bg_color = Color(0.98, 0.46, 0.22, 0.95)
	fg_b.set_corner_radius_all(3)
	_timer_bar.add_theme_stylebox_override("fill", fg_b)
	v.add_child(_timer_bar)

	_lbl_banked = Label.new()
	_lbl_banked.text = "BANKED: 0"
	_lbl_banked.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_banked.add_theme_font_size_override("font_size", 11)
	_lbl_banked.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96))
	v.add_child(_lbl_banked)

	_lbl_feedback = Label.new()
	_lbl_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_feedback.add_theme_font_size_override("font_size", 12)
	_lbl_feedback.visible = false
	v.add_child(_lbl_feedback)

func apply_layout(vp: Vector2, safe_r: float, safe_t: float, left_hand: bool, safe_l: float) -> void:
	if _panel == null:
		return
	var x: float = safe_l + 6.0 if left_hand else (vp.x - safe_r - 234.0)
	_panel.position = Vector2(x, safe_t + 168.0)

func update_from_manager(rm: RaceManager, free_roam_toggle_on: bool) -> void:
	if rm == null:
		visible = false
		return
	var is_drift_event: bool = (rm.driving_mode == RaceManager.DrivingMode.DRIFT_CHALLENGE and not rm.results_open)
	var is_free_drift: bool = (rm.driving_mode == RaceManager.DrivingMode.FREE_ROAM and free_roam_toggle_on)
	if not is_drift_event and not is_free_drift:
		visible = false
		return
	visible = true

	var d: DriftScoring = rm.drift
	var dir_tag: String = d.drift_direction if d.is_drifting else ("OUT OF ZONE" if (is_drift_event and not rm.is_inside_drift_zone()) else "READY")
	_lbl_angle.text = "%s  %d°" % [dir_tag, int(roundf(d.drift_angle_deg))]
	_lbl_mult.text = "%.1fx" % d.combo_multiplier

	var live_txt: String = "+%d" % d.get_pending_score_int() if d.is_combo_active else "0"
	if live_txt != _last_live:
		_last_live = live_txt
		_lbl_live.text = live_txt
	_lbl_live.add_theme_color_override("font_color", Color(1.0, 0.78, 0.24) if d.is_drifting else Color(0.92, 0.95, 0.98))

	_timer_bar.value = d.get_combo_time_ratio()

	var bank_txt: String = "BANKED: %d" % d.banked_score
	if is_drift_event and rm.active_event != null:
		bank_txt = "BANKED: %d / %d" % [d.banked_score, rm.active_event.drift_target_score]
	if bank_txt != _last_banked:
		_last_banked = bank_txt
		_lbl_banked.text = bank_txt

	if d.feedback_timer > 0.0 and not d.last_feedback_text.is_empty():
		_lbl_feedback.visible = true
		_lbl_feedback.text = d.last_feedback_text
		var is_loss: bool = d.last_feedback_text.begins_with("COMBO LOST")
		_lbl_feedback.add_theme_color_override("font_color", Color(1.0, 0.42, 0.34) if is_loss else Color(0.30, 0.96, 0.58))
	else:
		_lbl_feedback.visible = false
