class_name WorldMapScreen
extends Control

## AFTERLANE — Full-Screen Interactive World Map
## Reuses Minimap's exact baked 256x256 origin + 512x512 2 km atlas textures (zero VRAM duplication!).
## Supports drag/pan, pinch-zoom & +/- buttons, recenter on player, live coordinates, legend & close.

signal closed

const MIN_VIEW_HALF_M: float = 110.0
const MAX_VIEW_HALF_M: float = 1120.0
const DEFAULT_VIEW_HALF_M: float = 640.0

const FULL_MAP_SHADER: String = """
shader_type canvas_item;
uniform sampler2D map_tex : filter_linear, repeat_disable;
uniform sampler2D atlas_tex : filter_linear, repeat_disable;
uniform vec2 center_world = vec2(0.0, 0.0);
uniform vec2 half_extents_m = vec2(640.0, 360.0);

void fragment() {
	vec2 d = (UV - vec2(0.5)) * 2.0;
	vec2 wxz = center_world + d * half_extents_m;
	vec4 col = vec4(0.16, 0.20, 0.18, 1.0);
	if (abs(wxz.x) <= 128.0 && abs(wxz.y) <= 128.0) {
		vec2 ouv = (wxz + vec2(128.0)) / 256.0;
		col = texture(map_tex, ouv);
	} else if (abs(wxz.x) <= 1024.0 && abs(wxz.y) <= 1024.0) {
		vec2 auv = (wxz + vec2(1024.0)) / 2048.0;
		col = texture(atlas_tex, auv);
	} else {
		float stripe = step(0.5, fract((wxz.x + wxz.y) * 0.025));
		col = vec4(mix(vec3(0.13, 0.16, 0.16), vec3(0.19, 0.21, 0.18), stripe), 1.0);
	}
	COLOR = vec4(col.rgb, 1.0);
}
"""

var _source_map: Minimap
var _view_center: Vector2 = Vector2.ZERO
var _view_half_m: float = DEFAULT_VIEW_HALF_M
var _is_open: bool = false

var _map_rect: ColorRect
var _map_mat: ShaderMaterial
var _overlay: _FullMapOverlay
var _title_label: Label
var _coord_label: Label
var _status_label: Label

# Touch/Mouse pan & pinch-zoom tracking
var _touches: Dictionary = {} # touch_index -> Vector2
var _prev_pinch_dist: float = 0.0
var _mouse_dragging: bool = false
var _last_mouse_pos: Vector2 = Vector2.ZERO
var _anim_tween: Tween

func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()

func bind_minimap(mm: Minimap) -> void:
	_source_map = mm
	if _map_mat != null and mm != null:
		_map_mat.set_shader_parameter("map_tex", mm.get_base_tex())
		_map_mat.set_shader_parameter("atlas_tex", mm.get_atlas_tex())
	_update_shader()

func is_open() -> bool:
	return _is_open

func open_map() -> void:
	if _source_map == null or not _source_map.is_initialized:
		return
	var st: Dictionary = _source_map.get_map_state()
	_view_center = st["car_pos"] if bool(st["in_vehicle"]) else st["player_pos"]
	_view_half_m = clampf(_view_half_m, MIN_VIEW_HALF_M, MAX_VIEW_HALF_M)
	_is_open = true
	visible = true
	_touches.clear()
	_mouse_dragging = false
	_prev_pinch_dist = 0.0
	_update_shader()
	if _overlay != null:
		_overlay.queue_redraw()
	# Smooth fade + subtle zoom-in entrance
	if _anim_tween != null:
		_anim_tween.kill()
	modulate.a = 0.0
	pivot_offset = size * 0.5
	scale = Vector2(0.96, 0.96)
	_anim_tween = create_tween().set_parallel(true)
	_anim_tween.tween_property(self, "modulate:a", 1.0, 0.16)
	_anim_tween.tween_property(self, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func close_map() -> void:
	if not _is_open:
		return
	_is_open = false
	_touches.clear()
	_mouse_dragging = false
	_prev_pinch_dist = 0.0
	if _anim_tween != null:
		_anim_tween.kill()
	_anim_tween = create_tween().set_parallel(true)
	_anim_tween.tween_property(self, "modulate:a", 0.0, 0.12)
	_anim_tween.tween_property(self, "scale", Vector2(0.97, 0.97), 0.12)
	_anim_tween.finished.connect(func():
		if not _is_open:
			visible = false
	)
	closed.emit()

func recenter_on_player() -> void:
	if _source_map == null:
		return
	var st: Dictionary = _source_map.get_map_state()
	_view_center = st["car_pos"] if bool(st["in_vehicle"]) else st["player_pos"]
	_update_shader()
	if _overlay != null:
		_overlay.queue_redraw()

func zoom_by(factor: float) -> void:
	_view_half_m = clampf(_view_half_m * factor, MIN_VIEW_HALF_M, MAX_VIEW_HALF_M)
	_update_shader()
	if _overlay != null:
		_overlay.queue_redraw()

func _make_style(bg: Color, border: Color, radius: int = 12, margin: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	return s

func _make_btn(text: String, min_sz: Vector2, bg: Color = Color(0.05, 0.07, 0.09, 0.90), border: Color = Color(0.84, 0.64, 0.28, 0.68), font_sz: int = 16) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	b.add_theme_stylebox_override("normal", _make_style(bg, border, 14, 6))
	b.add_theme_stylebox_override("pressed", _make_style(Color(0.82, 0.56, 0.16, 0.82), Color(1.0, 0.86, 0.44), 14, 6))
	b.add_theme_stylebox_override("hover", _make_style(Color(0.11, 0.15, 0.18, 0.94), Color(0.96, 0.78, 0.36), 14, 6))
	return b

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.05, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)

	# Main interactive map canvas filling the screen with clean safe margin
	var sh := Shader.new()
	sh.code = FULL_MAP_SHADER
	_map_mat = ShaderMaterial.new()
	_map_mat.shader = sh

	_map_rect = ColorRect.new()
	_map_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_rect.material = _map_mat
	_map_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_rect.gui_input.connect(_on_map_gui_input)
	add_child(_map_rect)

	_overlay = _FullMapOverlay.new()
	_overlay.owner_screen = self
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)

	# Top bar: Title, Explored status, Close button
	var top_bar := PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 18
	top_bar.offset_right = -18
	top_bar.offset_top = 14
	top_bar.offset_bottom = 66
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_theme_stylebox_override("panel", _make_style(Color(0.04, 0.06, 0.08, 0.88), Color(0.84, 0.64, 0.28, 0.56), 14, 8))
	add_child(top_bar)

	var t_row := HBoxContainer.new()
	t_row.add_theme_constant_override("separation", 14)
	t_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(t_row)

	_title_label = Label.new()
	_title_label.text = "AFTERLANE · WORLD MAP (2 KM × 2 KM)"
	_title_label.add_theme_font_size_override("font_size", 15)
	_title_label.modulate = Color(0.96, 0.80, 0.42)
	_title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t_row.add_child(_title_label)

	_status_label = Label.new()
	_status_label.text = "Explored: 1/64 sectors"
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.modulate = Color(0.80, 0.86, 0.82)
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t_row.add_child(_status_label)

	var close_btn := _make_btn("✕", Vector2(56, 48), Color(0.42, 0.14, 0.12, 0.94), Color(0.96, 0.46, 0.36, 0.88), 18)
	close_btn.pressed.connect(close_map)
	t_row.add_child(close_btn)

	# Bottom-left compact Legend + Live Coordinates
	var legend_panel := PanelContainer.new()
	legend_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	legend_panel.offset_left = 18
	legend_panel.offset_right = 382
	legend_panel.offset_top = -94
	legend_panel.offset_bottom = -16
	legend_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend_panel.add_theme_stylebox_override("panel", _make_style(Color(0.04, 0.06, 0.08, 0.88), Color(0.58, 0.64, 0.60, 0.44), 12, 8))
	add_child(legend_panel)

	var l_col := VBoxContainer.new()
	l_col.add_theme_constant_override("separation", 4)
	l_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend_panel.add_child(l_col)

	_coord_label = Label.new()
	_coord_label.text = "Center: (0, 0) · Elev: 0m · Sector (0, 0)"
	_coord_label.add_theme_font_size_override("font_size", 12)
	_coord_label.modulate = Color(0.94, 0.93, 0.88)
	l_col.add_child(_coord_label)

	var leg_txt := Label.new()
	leg_txt.text = "■ Settlement  ■ Industrial  ■ Farm  ▲ You  ◆ Car  ● Campfire  — Road"
	leg_txt.add_theme_font_size_override("font_size", 11)
	leg_txt.modulate = Color(0.76, 0.82, 0.78)
	l_col.add_child(leg_txt)

	var leg_hint := Label.new()
	leg_hint.text = "Drag to pan · Pinch or + / − to zoom · Bright = Explored, Muted = Uncharted"
	leg_hint.add_theme_font_size_override("font_size", 10)
	leg_hint.modulate = Color(0.62, 0.68, 0.66)
	l_col.add_child(leg_hint)

	# Bottom-right large touch-friendly Zoom / Recenter buttons
	var ctrl_row := HBoxContainer.new()
	ctrl_row.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ctrl_row.offset_left = -280
	ctrl_row.offset_right = -18
	ctrl_row.offset_top = -78
	ctrl_row.offset_bottom = -16
	ctrl_row.alignment = BoxContainer.ALIGNMENT_END
	ctrl_row.add_theme_constant_override("separation", 10)
	ctrl_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ctrl_row)

	var z_out_btn := _make_btn("−", Vector2(62, 62), Color(0.05, 0.07, 0.09, 0.92), Color(0.84, 0.64, 0.28, 0.68), 24)
	z_out_btn.pressed.connect(func(): zoom_by(1.38))
	ctrl_row.add_child(z_out_btn)

	var z_in_btn := _make_btn("+", Vector2(62, 62), Color(0.05, 0.07, 0.09, 0.92), Color(0.84, 0.64, 0.28, 0.68), 24)
	z_in_btn.pressed.connect(func(): zoom_by(1.0 / 1.38))
	ctrl_row.add_child(z_in_btn)

	var full_btn := _make_btn("ALL", Vector2(66, 62), Color(0.05, 0.07, 0.09, 0.92), Color(0.64, 0.78, 0.86, 0.68), 14)
	full_btn.pressed.connect(func():
		_view_center = Vector2.ZERO
		_view_half_m = MAX_VIEW_HALF_M
		_update_shader()
		if _overlay != null:
			_overlay.queue_redraw()
	)
	ctrl_row.add_child(full_btn)

	var center_btn := _make_btn("◎", Vector2(62, 62), Color(0.10, 0.28, 0.22, 0.94), Color(0.42, 0.86, 0.62, 0.86), 24)
	center_btn.pressed.connect(recenter_on_player)
	ctrl_row.add_child(center_btn)

func _get_half_extents_m() -> Vector2:
	var vp: Vector2 = size if (size.x > 10.0 and size.y > 10.0) else get_viewport_rect().size
	var aspect: float = maxf(vp.x, 1.0) / maxf(vp.y, 1.0)
	if aspect >= 1.0:
		return Vector2(_view_half_m * aspect, _view_half_m)
	return Vector2(_view_half_m, _view_half_m / aspect)

func _update_shader() -> void:
	if _map_mat == null:
		return
	var he: Vector2 = _get_half_extents_m()
	_view_center.x = clampf(_view_center.x, -1024.0, 1024.0)
	_view_center.y = clampf(_view_center.y, -1024.0, 1024.0)
	_map_mat.set_shader_parameter("center_world", _view_center)
	_map_mat.set_shader_parameter("half_extents_m", he)
	if _source_map != null:
		_status_label.text = "Explored: %d / 64 sectors  ·  Span: %dm" % [_source_map.revealed_sector_count, int(round(_view_half_m * 2.0))]
	var sec: Vector2i = WorldLayout.world_to_sector(_view_center.x, _view_center.y)
	var elev: float = WorldLayout.sample_height(_view_center.x, _view_center.y)
	var biome: String = WorldLayout.sector_biome(sec.x, sec.y).replace("_", " ").capitalize()
	if _coord_label != null:
		_coord_label.text = "(%d, %d) · Elev %.0fm · Sec (%d, %d) · %s" % [int(round(_view_center.x)), int(round(_view_center.y)), elev, sec.x, sec.y, biome]

func _world_to_screen(wxz: Vector2) -> Vector2:
	var vp: Vector2 = size if (size.x > 10.0 and size.y > 10.0) else get_viewport_rect().size
	var he: Vector2 = _get_half_extents_m()
	var u: float = (wxz.x - _view_center.x) / (he.x * 2.0) + 0.5
	var v: float = (wxz.y - _view_center.y) / (he.y * 2.0) + 0.5
	return Vector2(u * vp.x, v * vp.y)

func _pan_by_screen_delta(delta_px: Vector2) -> void:
	var vp: Vector2 = size if (size.x > 10.0 and size.y > 10.0) else get_viewport_rect().size
	var he: Vector2 = _get_half_extents_m()
	_view_center.x -= delta_px.x * (he.x * 2.0 / maxf(vp.x, 1.0))
	_view_center.y -= delta_px.y * (he.y * 2.0 / maxf(vp.y, 1.0))
	_update_shader()
	if _overlay != null:
		_overlay.queue_redraw()

func _on_map_gui_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_touches[t.index] = t.position
			if _touches.size() == 2:
				var vals: Array = _touches.values()
				_prev_pinch_dist = (vals[0] as Vector2).distance_to(vals[1] as Vector2)
		else:
			_touches.erase(t.index)
			if _touches.size() < 2:
				_prev_pinch_dist = 0.0
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		_touches[d.index] = d.position
		if _touches.size() == 1:
			_pan_by_screen_delta(d.relative)
			accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_by(1.0 / 1.18)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_by(1.18)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			_mouse_dragging = mb.pressed
			_last_mouse_pos = mb.position
			accept_event()
	elif event is InputEventMouseMotion and _mouse_dragging:
		var mm := event as InputEventMouseMotion
		_pan_by_screen_delta(mm.position - _last_mouse_pos)
		_last_mouse_pos = mm.position
		accept_event()

func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey and (event as InputEventKey).pressed:
		var k: int = (event as InputEventKey).keycode
		if k == KEY_ESCAPE or k == KEY_M:
			close_map()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_mouse_dragging = false
	elif event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if not t.pressed:
			_touches.erase(t.index)
			if _touches.size() < 2:
				_prev_pinch_dist = 0.0
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if _touches.has(d.index):
			_touches[d.index] = d.position
		if _touches.size() == 2:
			var vals: Array = _touches.values()
			var dist: float = maxf((vals[0] as Vector2).distance_to(vals[1] as Vector2), 1.0)
			if _prev_pinch_dist > 1.0:
				zoom_by(_prev_pinch_dist / dist)
			_prev_pinch_dist = dist
			get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if _is_open and _overlay != null:
		_overlay.queue_redraw()

class _FullMapOverlay:
	extends Control
	var owner_screen: WorldMapScreen

	func _draw() -> void:
		if owner_screen == null or owner_screen._source_map == null or not owner_screen._is_open:
			return
		var mm: Minimap = owner_screen._source_map
		var vp: Vector2 = size
		var he: Vector2 = owner_screen._get_half_extents_m()
		var px_per_m: float = vp.x / maxf(he.x * 2.0, 1.0)
		var font: Font = ThemeDB.fallback_font

		# Sector grid lines (-1024 .. +1024 step 256 m)
		for gi in range(WorldLayout.SECTOR_GRID_MIN, WorldLayout.SECTOR_GRID_MAX + 2):
			var w: float = -128.0 + float(gi) * 256.0
			var p_top: Vector2 = owner_screen._world_to_screen(Vector2(w, -1024.0))
			var p_bot: Vector2 = owner_screen._world_to_screen(Vector2(w, 1024.0))
			if p_top.x >= -4.0 and p_top.x <= vp.x + 4.0:
				draw_line(p_top, p_bot, Color(0.84, 0.88, 0.82, 0.14), 1.0, false)
			var p_lft: Vector2 = owner_screen._world_to_screen(Vector2(-1024.0, w))
			var p_rgt: Vector2 = owner_screen._world_to_screen(Vector2(1024.0, w))
			if p_lft.y >= -4.0 and p_lft.y <= vp.y + 4.0:
				draw_line(p_lft, p_rgt, Color(0.84, 0.88, 0.82, 0.14), 1.0, false)

		# Origin sector highlight border (±128 m)
		var o0: Vector2 = owner_screen._world_to_screen(Vector2(-128.0, -128.0))
		var o1: Vector2 = owner_screen._world_to_screen(Vector2(128.0, 128.0))
		draw_rect(Rect2(o0, o1 - o0), Color(0.92, 0.72, 0.30, 0.42), false, 1.5)

		# Playable world border (±1000 m)
		var w0: Vector2 = owner_screen._world_to_screen(Vector2(-1000.0, -1000.0))
		var w1: Vector2 = owner_screen._world_to_screen(Vector2(1000.0, 1000.0))
		draw_rect(Rect2(w0, w1 - w0), Color(0.94, 0.66, 0.24, 0.82), false, 2.5)

		# Sector grid labels when zoomed out enough
		if font != null and owner_screen._view_half_m >= 360.0:
			for sz in range(WorldLayout.SECTOR_GRID_MIN, WorldLayout.SECTOR_GRID_MAX + 1):
				for sx in range(WorldLayout.SECTOR_GRID_MIN, WorldLayout.SECTOR_GRID_MAX + 1):
					var ctr: Vector2 = WorldLayout.sector_center(Vector2i(sx, sz))
					var sp: Vector2 = owner_screen._world_to_screen(ctr)
					if sp.x > -40.0 and sp.x < vp.x + 40.0 and sp.y > 70.0 and sp.y < vp.y - 96.0:
						draw_string(font, sp + Vector2(-12, 4), "%d,%d" % [sx, sz], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.86, 0.90, 0.84, 0.28))

		# Real building footprints: origin hub
		var min_px: float = 2.6
		for b in mm.get_origin_buildings():
			var bp: Vector2 = owner_screen._world_to_screen(Vector2(float(b["cx"]), float(b["cz"])))
			if bp.x < -20 or bp.x > vp.x + 20 or bp.y < -20 or bp.y > vp.y + 20:
				continue
			var bw: float = maxf(float(b["w"]) * px_per_m, min_px)
			var bd: float = maxf(float(b["d"]) * px_per_m, min_px)
			var bk: String = str(b.get("kind", "town"))
			var col := Color(0.94, 0.68, 0.34, 0.94)
			if bk == "industrial":
				col = Color(0.48, 0.72, 0.88, 0.94)
			elif bk == "farm":
				col = Color(0.82, 0.36, 0.26, 0.94)
			draw_rect(Rect2(bp - Vector2(bw, bd) * 0.5, Vector2(bw, bd)), col, true)

		# Real outer-sector building footprints (EXACT same array rendered in 3D!)
		for ob in mm.get_outer_buildings():
			var obp: Vector2 = owner_screen._world_to_screen(Vector2(float(ob["x"]), float(ob["z"])))
			if obp.x < -20 or obp.x > vp.x + 20 or obp.y < -20 or obp.y > vp.y + 20:
				continue
			var bw: float = maxf(float(ob["w"]) * px_per_m, 2.8)
			var bd: float = maxf(float(ob["d"]) * px_per_m, 2.8)
			var ok: String = str(ob.get("kind", "cottage"))
			var ocol := Color(0.94, 0.82, 0.56, 0.92)
			if ok == "warehouse":
				ocol = Color(0.48, 0.74, 0.88, 0.94)
			elif ok == "barn":
				ocol = Color(0.84, 0.38, 0.28, 0.94)
			elif ok == "watchtower":
				ocol = Color(1.0, 0.86, 0.34, 0.96)
			draw_rect(Rect2(obp - Vector2(bw, bd) * 0.5, Vector2(bw, bd)), ocol, true)

		# Named hubs & settlements
		var labels: Array = [
			{"n": "Millbrook Crossing", "p": WorldLayout.TOWN_CENTER, "c": Color(0.98, 0.84, 0.44)},
			{"n": "Westgate Depot", "p": WorldLayout.IND_CENTER, "c": Color(0.54, 0.80, 0.96)},
			{"n": "Oakridge Farms", "p": WorldLayout.FARM_CENTER, "c": Color(0.90, 0.62, 0.36)},
			{"n": "Roadside Shelter", "p": Vector2(0.0, 0.0), "c": Color(0.96, 0.96, 0.90)}
		]
		for st_info in WorldLayout.OUTER_SETTLEMENTS:
			var s_style: String = str(st_info["style"])
			var sc := Color(0.54, 0.80, 0.96) if s_style == "industrial" else (Color(0.90, 0.62, 0.36) if s_style == "farm" else Color(0.98, 0.84, 0.48))
			labels.append({"n": str(st_info["name"]), "p": Vector2(float(st_info["x"]), float(st_info["z"])), "c": sc})
		if font != null:
			for lb in labels:
				var lp: Vector2 = owner_screen._world_to_screen(lb["p"] as Vector2)
				if lp.x < -80.0 or lp.x > vp.x + 80.0 or lp.y < 68.0 or lp.y > vp.y - 96.0:
					continue
				var nm: String = str(lb["n"])
				var tw: float = font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
				draw_circle(lp, 4.0, lb["c"] as Color)
				draw_rect(Rect2(lp.x - tw * 0.5 - 5.0, lp.y - 23.0, tw + 10.0, 17.0), Color(0.04, 0.06, 0.08, 0.78), true)
				draw_string(font, Vector2(lp.x - tw * 0.5, lp.y - 10.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, lb["c"] as Color)

		# Live markers: campfire, vehicle, player arrow
		var st: Dictionary = mm.get_map_state()
		var fire_pt: Vector2 = owner_screen._world_to_screen(WorldLayout.CAMPFIRE_POS)
		draw_circle(fire_pt, 5.5, Color(1.0, 0.56, 0.16, 0.96) if bool(st["campfire_lit"]) else Color(0.84, 0.44, 0.24, 0.80))

		var car_pt: Vector2 = owner_screen._world_to_screen(st["car_pos"] as Vector2)
		var car_poly := PackedVector2Array([
			car_pt + Vector2(0.0, -7.5),
			car_pt + Vector2(6.5, 0.0),
			car_pt + Vector2(0.0, 7.5),
			car_pt + Vector2(-6.5, 0.0)
		])
		draw_colored_polygon(car_poly, Color(0.28, 0.90, 0.98, 1.0))
		draw_polyline(PackedVector2Array([car_poly[0], car_poly[1], car_poly[2], car_poly[3], car_poly[0]]), Color(0.04, 0.08, 0.10, 0.95), 1.5, true)

		var p_pt: Vector2 = owner_screen._world_to_screen(st["player_pos"] as Vector2)
		var p_yaw: float = float(st["player_yaw"])
		var fwd := Vector2(sin(-p_yaw), -cos(-p_yaw))
		var right := Vector2(-fwd.y, fwd.x)
		var arrow := PackedVector2Array([
			p_pt + fwd * 11.0,
			p_pt + right * 7.5 - fwd * 7.0,
			p_pt - fwd * 3.0,
			p_pt - right * 7.5 - fwd * 7.0
		])
		draw_circle(p_pt, 12.0, Color(0.98, 0.94, 0.72, 0.18))
		draw_colored_polygon(arrow, Color(1.0, 0.98, 0.92, 1.0))
		draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[3], arrow[0]]), Color(0.08, 0.08, 0.10, 0.95), 1.8, true)
