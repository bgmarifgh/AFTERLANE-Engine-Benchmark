class_name NavigationHUD
extends Control

## AFTERLANE Phase 1 — Modular Navigation HUD
## Wraps existing Minimap, WorldMapScreen, and HudWidgets.CompassStrip.
## Provides clean interfaces for road names, destination waypoints, checkpoint markers,
## and future multiplayer markers (EMPTY by default — ZERO fake MP players or GPS data).

signal map_opened()
signal map_closed()

const MINIMAP_SIZE: float = 148.0

var _layout: WorldLayout
var _city_net: CityRoadNetwork
var _city_map_view: _CityVectorMapView
var _city_zoom_radii: Array[float] = [110.0, 190.0, 310.0, 480.0]
var _city_zoom_idx: int = 1
var _city_heading_up: bool = false
var _fs_zoom_radii: Array[float] = [260.0, 500.0, 780.0, 1080.0]
var _fs_zoom_idx: int = 3
var _fs_focus_xz: Vector2 = Vector2(1024.0, 1024.0)
var _city_fullscreen_panel: Control
var _city_fullscreen_map: _CityVectorMapView
var _minimap: Minimap
var _world_map: WorldMapScreen
var _compass: HudWidgets.CompassStrip
var _overlay: _NavMarkerOverlay
var _road_pill: PanelContainer
var _road_label: Label
var _map_frame: Control
var _zoom_out_btn: Button
var _zoom_in_btn: Button
var _orient_btn: Button

var _show_compass: bool = true
var _show_road_name: bool = true
var _current_road_name: String = ""

# Future-compatible marker collections (strictly empty unless real data is supplied)
var _has_destination: bool = false
var _destination_xz: Vector2 = Vector2.ZERO
var _destination_label: String = ""
var _checkpoints: Array[Dictionary] = []       # {pos: Vector2, label: String, active: bool}
var _multiplayer_markers: Array[Dictionary] = [] # {id: String, pos: Vector2, yaw: float, label: String, color: Color}

var _last_car_xz: Vector2 = Vector2.ZERO
var _last_car_yaw: float = 0.0

func setup(world_layout: WorldLayout, map_overlay_parent: Node) -> void:
	_layout = world_layout
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

	# Top-center compass strip (reuses existing HudWidgets.CompassStrip)
	_compass = HudWidgets.CompassStrip.new()
	_compass.name = "RacingCompassStrip"
	_compass.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_compass.position = Vector2(-136.0, 10.0)
	_compass.size = Vector2(272.0, 26.0)
	add_child(_compass)

	# Minimap frame (anchored top-left by default; RacingHUD may mirror or offset)
	_map_frame = Control.new()
	_map_frame.name = "MinimapFrame"
	_map_frame.size = Vector2(MINIMAP_SIZE + 8.0, MINIMAP_SIZE + 54.0)
	_map_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_map_frame)

	var bg := Panel.new()
	bg.size = Vector2(MINIMAP_SIZE + 8.0, MINIMAP_SIZE + 8.0)
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.035, 0.048, 0.064, 0.86)
	bg_style.border_color = Color(0.76, 0.82, 0.88, 0.32)
	bg_style.set_border_width_all(1)
	bg_style.set_corner_radius_all(8)
	bg.add_theme_stylebox_override("panel", bg_style)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_frame.add_child(bg)

	_minimap = Minimap.new()
	_minimap.name = "RacingMinimap"
	_minimap.position = Vector2(4.0, 4.0)
	_map_frame.add_child(_minimap)
	_minimap.setup(_layout, MINIMAP_SIZE)
	_minimap.map_tapped.connect(_on_minimap_tapped)

	_overlay = _NavMarkerOverlay.new()
	_overlay.name = "NavMarkerOverlay"
	_overlay.position = Vector2(4.0, 4.0)
	_overlay.size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
	_map_frame.add_child(_overlay)

	# 48x48 accessible map controls row right under minimap
	var btn_row := HBoxContainer.new()
	btn_row.position = Vector2(0.0, MINIMAP_SIZE + 10.0)
	btn_row.add_theme_constant_override("separation", 4)
	_map_frame.add_child(btn_row)

	_zoom_out_btn = _make_map_btn("-", "zoom_out")
	_zoom_out_btn.pressed.connect(func() -> void:
		if _city_net != null:
			_city_zoom_idx = mini(_city_zoom_idx + 1, _city_zoom_radii.size() - 1)
			_sync_city_maps()
		elif _minimap != null:
			_minimap.zoom_out()
	)
	btn_row.add_child(_zoom_out_btn)

	_zoom_in_btn = _make_map_btn("+", "zoom_in")
	_zoom_in_btn.pressed.connect(func() -> void:
		if _city_net != null:
			_city_zoom_idx = maxi(_city_zoom_idx - 1, 0)
			_sync_city_maps()
		elif _minimap != null:
			_minimap.zoom_in()
	)
	btn_row.add_child(_zoom_in_btn)

	_orient_btn = _make_map_btn("N", "toggle_orient")
	_orient_btn.pressed.connect(func() -> void:
		if _city_net != null:
			_city_heading_up = not _city_heading_up
			_orient_btn.text = "H" if _city_heading_up else "N"
			_sync_city_maps()
		elif _minimap != null:
			var h_up: bool = _minimap.toggle_orientation()
			_orient_btn.text = "H" if h_up else "N"
	)
	btn_row.add_child(_orient_btn)

	# Road name pill directly below controls (hidden when off-road / empty or disabled)
	_road_pill = PanelContainer.new()
	_road_pill.name = "RoadNamePill"
	_road_pill.position = Vector2(0.0, MINIMAP_SIZE + 62.0)
	var rp_style := StyleBoxFlat.new()
	rp_style.bg_color = Color(0.04, 0.055, 0.072, 0.80)
	rp_style.border_color = Color(0.96, 0.65, 0.14, 0.45)
	rp_style.set_border_width_all(1)
	rp_style.set_corner_radius_all(6)
	rp_style.set_content_margin_all(5)
	rp_style.content_margin_left = 10
	rp_style.content_margin_right = 10
	_road_pill.add_theme_stylebox_override("panel", rp_style)
	_road_pill.visible = false
	_road_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_frame.add_child(_road_pill)

	_road_label = Label.new()
	_road_label.add_theme_font_size_override("font_size", 11)
	_road_label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98, 0.95))
	_road_pill.add_child(_road_label)

	# Fullscreen interactive world map bound to the same minimap textures
	_world_map = WorldMapScreen.new()
	_world_map.name = "RacingWorldMap"
	map_overlay_parent.add_child(_world_map)
	_world_map.bind_minimap(_minimap)
	_world_map.closed.connect(func() -> void: map_closed.emit())

func _make_map_btn(txt: String, _id: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(48, 48)
	b.add_theme_font_size_override("font_size", 15)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.068, 0.088, 0.88)
	st.border_color = Color(0.76, 0.82, 0.88, 0.34)
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	b.add_theme_stylebox_override("normal", st)
	var pr := st.duplicate() as StyleBoxFlat
	pr.bg_color = Color(0.14, 0.22, 0.30, 0.94)
	pr.border_color = Color(0.96, 0.65, 0.14, 0.88)
	b.add_theme_stylebox_override("pressed", pr)
	b.add_theme_color_override("font_color", Color(0.96, 0.97, 0.98))
	b.focus_mode = Control.FOCUS_NONE
	return b

func get_map_frame() -> Control:
	return _map_frame

func get_compass() -> HudWidgets.CompassStrip:
	return _compass

func get_interactive_controls() -> Array[Control]:
	var out: Array[Control] = []
	if _city_map_view != null:
		out.append(_city_map_view)
	if _minimap != null:
		out.append(_minimap)
	if _zoom_out_btn != null:
		out.append(_zoom_out_btn)
	if _zoom_in_btn != null:
		out.append(_zoom_in_btn)
	if _orient_btn != null:
		out.append(_orient_btn)
	return out

func set_display_options(show_compass: bool, show_road_name: bool) -> void:
	_show_compass = show_compass
	_show_road_name = show_road_name
	if _compass != null:
		_compass.visible = _show_compass
	_refresh_road_pill()

func set_road_name(road_name: String) -> void:
	var cleaned: String = road_name.strip_edges()
	if cleaned == _current_road_name:
		return
	_current_road_name = cleaned
	_refresh_road_pill()

func _refresh_road_pill() -> void:
	if _road_pill == null or _road_label == null:
		return
	var show_it: bool = _show_road_name and not _current_road_name.is_empty()
	_road_pill.visible = show_it
	if show_it:
		_road_label.text = _current_road_name

# --- Future-compatible GPS & Multiplayer Marker Interfaces (empty by default) ---

func set_destination(world_xz: Vector2, label: String = "") -> void:
	_has_destination = true
	_destination_xz = world_xz
	_destination_label = label
	_sync_overlay()

func clear_destination() -> void:
	_has_destination = false
	_destination_label = ""
	_sync_overlay()

func set_checkpoints(markers: Array[Dictionary]) -> void:
	_checkpoints = markers
	_sync_overlay()

func clear_checkpoints() -> void:
	_checkpoints.clear()
	_sync_overlay()

func set_multiplayer_markers(markers: Array[Dictionary]) -> void:
	# Strictly populated by future networking layer — NEVER pass fake players here.
	_multiplayer_markers = markers
	_sync_overlay()

func clear_multiplayer_markers() -> void:
	_multiplayer_markers.clear()
	_sync_overlay()

func reveal_sector(coord: Vector2i) -> void:
	if _minimap != null:
		_minimap.reveal_sector(coord)

func bind_city_road_network(net: CityRoadNetwork) -> void:
	## Switches NavigationHUD minimap & fullscreen map to render real CityRoadNetwork geometry.
	_city_net = net
	if _minimap != null:
		_minimap.visible = false
	if _city_map_view == null and _map_frame != null:
		_city_map_view = _CityVectorMapView.new()
		_city_map_view.name = "CityVectorMinimap"
		_city_map_view.position = Vector2(4.0, 4.0)
		_city_map_view.size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
		_city_map_view.mouse_filter = Control.MOUSE_FILTER_STOP
		_city_map_view.tapped.connect(_on_minimap_tapped)
		_map_frame.add_child(_city_map_view)
		_map_frame.move_child(_city_map_view, 1)
	if _city_map_view != null:
		_city_map_view.visible = true
		_city_map_view.set_network(net)
	if _city_fullscreen_panel == null:
		_build_city_fullscreen_map(get_parent())
	_sync_city_maps()

func _build_city_fullscreen_map(overlay_parent: Node) -> void:
	_city_fullscreen_panel = Control.new()
	_city_fullscreen_panel.name = "CityFullscreenMap"
	_city_fullscreen_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_city_fullscreen_panel.visible = false
	_city_fullscreen_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay_parent.add_child(_city_fullscreen_panel)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.035, 0.05, 0.90)
	_city_fullscreen_panel.add_child(dim)

	_city_fullscreen_map = _CityVectorMapView.new()
	_city_fullscreen_map.name = "CityFullscreenVectorView"
	_city_fullscreen_map.set_anchors_preset(Control.PRESET_CENTER)
	_city_fullscreen_map.position = Vector2(-260.0, -260.0)
	_city_fullscreen_map.size = Vector2(520.0, 520.0)
	_city_fullscreen_map.is_fullscreen = true
	_city_fullscreen_map.set_network(_city_net)
	_city_fullscreen_map.pan_dragged.connect(func(world_delta: Vector2) -> void:
		_fs_focus_xz = Vector2(
			clampf(_fs_focus_xz.x - world_delta.x, 0.0, CityRoadNetwork.WORLD_SIZE),
			clampf(_fs_focus_xz.y - world_delta.y, 0.0, CityRoadNetwork.WORLD_SIZE)
		)
		_sync_city_maps()
	)
	_city_fullscreen_panel.add_child(_city_fullscreen_map)

	var fs_title := Label.new()
	fs_title.text = "AFTERLANE  2.0 KM × 2.0 KM  OPEN WORLD MAP"
	fs_title.set_anchors_preset(Control.PRESET_TOP_LEFT)
	fs_title.position = Vector2(24.0, 22.0)
	fs_title.add_theme_font_size_override("font_size", 13)
	fs_title.add_theme_color_override("font_color", Color(0.96, 0.72, 0.16))
	_city_fullscreen_panel.add_child(fs_title)

	var fs_bar := HBoxContainer.new()
	fs_bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	fs_bar.position = Vector2(-240.0, -68.0)
	fs_bar.add_theme_constant_override("separation", 6)
	_city_fullscreen_panel.add_child(fs_bar)

	var fs_out := _make_map_btn("-", "fs_zoom_out")
	fs_out.pressed.connect(func() -> void:
		_fs_zoom_idx = mini(_fs_zoom_idx + 1, _fs_zoom_radii.size() - 1)
		_sync_city_maps()
	)
	fs_bar.add_child(fs_out)

	var fs_in := _make_map_btn("+", "fs_zoom_in")
	fs_in.pressed.connect(func() -> void:
		_fs_zoom_idx = maxi(_fs_zoom_idx - 1, 0)
		_sync_city_maps()
	)
	fs_bar.add_child(fs_in)

	var fs_car := _make_map_btn("CAR", "fs_center_car")
	fs_car.custom_minimum_size = Vector2(64, 48)
	fs_car.pressed.connect(func() -> void:
		_fs_focus_xz = _last_car_xz
		_fs_zoom_idx = 1
		_sync_city_maps()
	)
	fs_bar.add_child(fs_car)

	var close_btn := _make_map_btn("CLOSE", "close_city_map")
	close_btn.custom_minimum_size = Vector2(96, 48)
	close_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	close_btn.position = Vector2(-116.0, 20.0)
	close_btn.pressed.connect(close_world_map)
	_city_fullscreen_panel.add_child(close_btn)

func _sync_city_maps() -> void:
	if _city_net == null:
		return
	var r_m: float = _city_zoom_radii[clampi(_city_zoom_idx, 0, _city_zoom_radii.size() - 1)]
	if _city_map_view != null:
		_city_map_view.update_view(_last_car_xz, _last_car_yaw, r_m, _city_heading_up, _has_destination, _destination_xz, _checkpoints, _multiplayer_markers)
	if _city_fullscreen_map != null and _city_fullscreen_panel != null and _city_fullscreen_panel.visible:
		var fs_r: float = _fs_zoom_radii[clampi(_fs_zoom_idx, 0, _fs_zoom_radii.size() - 1)]
		_city_fullscreen_map.update_view(_fs_focus_xz, _last_car_yaw, fs_r, false, _has_destination, _destination_xz, _checkpoints, _multiplayer_markers, _last_car_xz)

func update_navigation(car_xz: Vector2, car_yaw: float) -> void:
	_last_car_xz = car_xz
	_last_car_yaw = car_yaw
	if _compass != null and _show_compass:
		_compass.set_heading(car_yaw)
	if _city_net != null:
		_sync_city_maps()
		return
	if _minimap != null:
		# Vehicle-only mode: player position equals vehicle position, in_vehicle = true.
		_minimap.update_state(car_xz, car_yaw, car_xz, car_yaw, true, false)
	_sync_overlay()

func _sync_overlay() -> void:
	if _city_net != null:
		_sync_city_maps()
		return
	if _overlay == null or _minimap == null:
		return
	_overlay.set_data(
		_minimap,
		_last_car_xz,
		_last_car_yaw,
		_has_destination,
		_destination_xz,
		_checkpoints,
		_multiplayer_markers
	)

func _on_minimap_tapped() -> void:
	open_world_map()

func open_world_map() -> void:
	if _city_net != null and _city_fullscreen_panel != null:
		if not _city_fullscreen_panel.visible:
			_city_fullscreen_panel.visible = true
			_sync_city_maps()
			map_opened.emit()
		return
	if _world_map != null and not _world_map.is_open():
		_world_map.open_map()
		map_opened.emit()

func close_world_map() -> void:
	if _city_net != null and _city_fullscreen_panel != null:
		if _city_fullscreen_panel.visible:
			_city_fullscreen_panel.visible = false
			map_closed.emit()
		return
	if _world_map != null and _world_map.is_open():
		_world_map.close_map()

func is_world_map_open() -> bool:
	if _city_net != null and _city_fullscreen_panel != null:
		return _city_fullscreen_panel.visible
	return _world_map != null and _world_map.is_open()

class _CityVectorMapView:
	extends Control
	signal tapped()
	signal pan_dragged(world_delta: Vector2)
	var _net: CityRoadNetwork
	var _focus_xz: Vector2 = Vector2(1024.0, 1024.0)
	var _car_xz: Vector2 = Vector2(128.0, 224.0)
	var _car_yaw: float = 0.0
	var _radius_m: float = 190.0
	var _heading_up: bool = false
	var _has_dest: bool = false
	var _dest_xz: Vector2 = Vector2.ZERO
	var _checkpoints: Array[Dictionary] = []
	var _mp_markers: Array[Dictionary] = []
	var is_fullscreen: bool = false
	var _dragging: bool = false
	var _last_sig: String = ""

	func _ready() -> void:
		clip_contents = true

	func set_network(net: CityRoadNetwork) -> void:
		_net = net
		_last_sig = ""
		queue_redraw()

	func update_view(
		focus_xz: Vector2,
		car_yaw: float,
		radius_m: float,
		heading_up: bool,
		has_dest: bool,
		dest_xz: Vector2,
		checkpoints: Array[Dictionary],
		mp_markers: Array[Dictionary],
		car_pos_override: Vector2 = Vector2(-99999.0, -99999.0)
	) -> void:
		_focus_xz = focus_xz
		_car_xz = focus_xz if car_pos_override.x < -50000.0 else car_pos_override
		_car_yaw = car_yaw
		_radius_m = maxf(radius_m, 60.0)
		_heading_up = heading_up
		_has_dest = has_dest
		_dest_xz = dest_xz
		_checkpoints = checkpoints
		_mp_markers = mp_markers
		var sig: String = "%d,%d,%d,%d,%d,%d,%d,%d,%d" % [
			int(roundf(_focus_xz.x)), int(roundf(_focus_xz.y)),
			int(roundf(_car_xz.x)), int(roundf(_car_xz.y)),
			int(roundf(_car_yaw * 30.0)), int(roundf(_radius_m)),
			1 if _heading_up else 0,
			1 if _has_dest else 0,
			_checkpoints.size() * 31 + _mp_markers.size()
		]
		if sig != _last_sig:
			_last_sig = sig
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if is_fullscreen:
			var px_per_m: float = (minf(size.x, size.y) * 0.5) / _radius_m
			if event is InputEventMouseButton:
				var mb := event as InputEventMouseButton
				if mb.button_index == MOUSE_BUTTON_LEFT:
					_dragging = mb.pressed
					accept_event()
			elif event is InputEventMouseMotion and _dragging:
				pan_dragged.emit((event as InputEventMouseMotion).relative / maxf(px_per_m, 0.05))
				accept_event()
			elif event is InputEventScreenDrag:
				pan_dragged.emit((event as InputEventScreenDrag).relative / maxf(px_per_m, 0.05))
				accept_event()
			return
		if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
			tapped.emit()
			accept_event()
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			tapped.emit()
			accept_event()

	func _w2s(wxz: Vector2) -> Vector2:
		var d: Vector2 = wxz - _focus_xz
		if _heading_up:
			var c: float = cos(_car_yaw)
			var s: float = sin(_car_yaw)
			d = Vector2(d.x * c - d.y * s, d.x * s + d.y * c)
		var half: float = minf(size.x, size.y) * 0.5
		return (size * 0.5) + (d / _radius_m) * half

	func _district_tint(dt: int) -> Color:
		match dt:
			CityRoadNetwork.DistrictType.CENTRAL: return Color(0.16, 0.21, 0.26, 0.92)
			CityRoadNetwork.DistrictType.COMMERCIAL: return Color(0.20, 0.22, 0.27, 0.92)
			CityRoadNetwork.DistrictType.RESIDENTIAL: return Color(0.14, 0.25, 0.16, 0.92)
			CityRoadNetwork.DistrictType.PARK: return Color(0.11, 0.34, 0.15, 0.95)
			CityRoadNetwork.DistrictType.INDUSTRIAL: return Color(0.21, 0.21, 0.23, 0.92)
			CityRoadNetwork.DistrictType.MOUNTAIN: return Color(0.17, 0.24, 0.18, 0.95)
			_: return Color(0.12, 0.26, 0.13, 0.92)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.11, 0.08, 0.98), true)
		if _net == null:
			return
		var px_per_m: float = (minf(size.x, size.y) * 0.5) / _radius_m

		# 1. Subtle color-coded district sectors (when north-up)
		if not _heading_up:
			for d in _net.districts:
				var dr: Rect2 = d["rect"]
				var tl: Vector2 = _w2s(dr.position)
				var br: Vector2 = _w2s(dr.end)
				draw_rect(Rect2(tl, br - tl), _district_tint(int(d["type"])), true)
				if is_fullscreen:
					draw_rect(Rect2(tl, br - tl), Color(1.0, 1.0, 1.0, 0.06), false, 1.0)

		# 2. Lakes & Riverside Channel
		draw_circle(_w2s(CityRoadNetwork.PARK_LAKE_CENTER), maxf(3.0, CityRoadNetwork.PARK_LAKE_RX * px_per_m * 0.85), Color(0.12, 0.50, 0.66, 0.94))
		draw_circle(_w2s(CityRoadNetwork.BOTANICAL_LAKE_CENTER), maxf(4.0, CityRoadNetwork.BOTANICAL_LAKE_RX * px_per_m * 0.82), Color(0.12, 0.50, 0.66, 0.94))
		var ch_pts := PackedVector2Array()
		for zi in range(256, 521, 20):
			ch_pts.append(_w2s(Vector2(_net.river_center_x(float(zi)), float(zi))))
		if ch_pts.size() >= 2:
			draw_polyline(ch_pts, Color(0.12, 0.50, 0.66, 0.92), maxf(2.5, 34.0 * px_per_m), true)

		# 3. Real road network styled by class (highways amber, bridges silver, tunnels cyan, mountain gold)
		for seg in _net.segments:
			var sa: Vector2 = _w2s(seg["a"])
			var sb: Vector2 = _w2s(seg["b"])
			var lw: float = maxf(1.4, float(seg["width"]) * px_per_m)
			var col: Color = Color(0.46, 0.50, 0.56, 0.94)
			var rc: int = int(seg["road_class"])
			if bool(seg["is_tunnel"]):
				col = Color(0.28, 0.84, 0.96, 0.96)
				lw = maxf(2.4, lw * 1.15)
			elif bool(seg["is_bridge"]):
				col = Color(0.88, 0.90, 0.94, 0.98)
				lw = maxf(2.2, lw * 1.1)
			elif rc == CityRoadNetwork.RoadClass.HIGHWAY:
				col = Color(0.95, 0.72, 0.24, 0.96)
			elif rc == CityRoadNetwork.RoadClass.MOUNTAIN:
				col = Color(0.88, 0.58, 0.30, 0.95)
			elif rc == CityRoadNetwork.RoadClass.RURAL:
				col = Color(0.56, 0.62, 0.52, 0.92)
			draw_line(sa, sb, col, lw, true)

		# 4. Roundabouts
		for rb in _net.roundabouts:
			var rc_pos: Vector2 = _w2s(rb["center"])
			draw_circle(rc_pos, maxf(3.0, float(rb["outer_r"]) * px_per_m), Color(0.50, 0.54, 0.60, 0.96))
			draw_circle(rc_pos, maxf(1.4, float(rb["inner_r"]) * px_per_m), Color(0.16, 0.42, 0.18, 0.98))

		# 5. Fullscreen crisp district labels (only real regions)
		if is_fullscreen:
			var fnt: Font = ThemeDB.fallback_font
			if fnt != null:
				var labels: Array = [
					["CENTRAL", Vector2(290, 128)],
					["COMMERCIAL", Vector2(640, 260)],
					["BOTANICAL PARK", Vector2(1240, 128)],
					["RESIDENTIAL", Vector2(220, 760)],
					["INDUSTRIAL", Vector2(960, 760)],
					["MEADOW PARK", Vector2(760, 1140)],
					["COUNTRYSIDE", Vector2(680, 1620)],
					["MOUNTAIN TOUGE", Vector2(1720, 760)]
				]
				for pair in labels:
					var lp: Vector2 = _w2s(pair[1] as Vector2)
					draw_string(fnt, lp + Vector2(-42.0, 4.0), str(pair[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.95, 0.97, 0.99, 0.88))

		# 6. Future real destination / checkpoint / multiplayer markers (empty by default)
		for cp in _checkpoints:
			if cp.has("pos") and cp["pos"] is Vector2:
				draw_circle(_w2s(cp["pos"] as Vector2), 5.0, Color(0.96, 0.72, 0.16))
		if _has_dest:
			draw_circle(_w2s(_dest_xz), 6.0, Color(0.22, 0.85, 1.0))
		for mp in _mp_markers:
			if mp.has("pos") and mp["pos"] is Vector2:
				draw_circle(_w2s(mp["pos"] as Vector2), 4.5, mp.get("color", Color(0.26, 0.92, 0.56)) as Color)

		# 7. Real player vehicle chevron arrow
		var cp_s: Vector2 = _w2s(_car_xz)
		var ang: float = -PI * 0.5 if _heading_up else (-_car_yaw - PI * 0.5)
		var dir := Vector2(cos(ang), sin(ang))
		var rgt := Vector2(-dir.y, dir.x)
		var tri := PackedVector2Array([cp_s + dir * 9.0, cp_s - dir * 6.0 + rgt * 5.5, cp_s - dir * 3.0, cp_s - dir * 6.0 - rgt * 5.5])
		draw_colored_polygon(tri, Color(0.98, 0.72, 0.16, 1.0))
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[3], tri[0]]), Color(0.05, 0.06, 0.08, 0.95), 1.3, true)

class _NavMarkerOverlay:
	extends Control
	## Draws real destination, checkpoint, and future multiplayer markers over the minimap.
	var _minimap: Minimap
	var _focus_xz: Vector2 = Vector2.ZERO
	var _focus_yaw: float = 0.0
	var _has_dest: bool = false
	var _dest_xz: Vector2 = Vector2.ZERO
	var _checkpoints: Array[Dictionary] = []
	var _mp_markers: Array[Dictionary] = []
	var _had_markers: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true

	func set_data(
		mm: Minimap,
		focus_xz: Vector2,
		focus_yaw: float,
		has_dest: bool,
		dest_xz: Vector2,
		checkpoints: Array[Dictionary],
		mp_markers: Array[Dictionary]
	) -> void:
		_minimap = mm
		_focus_xz = focus_xz
		_focus_yaw = focus_yaw
		_has_dest = has_dest
		_dest_xz = dest_xz
		_checkpoints = checkpoints
		_mp_markers = mp_markers
		var has_any: bool = _has_dest or not _checkpoints.is_empty() or not _mp_markers.is_empty()
		if has_any or _had_markers:
			_had_markers = has_any
			queue_redraw()

	func _world_to_local(wxz: Vector2) -> Vector2:
		var r_m: float = _minimap.get_zoom_radius_m() if _minimap != null else 120.0
		var d: Vector2 = wxz - _focus_xz
		if _minimap != null and _minimap.heading_up:
			var c: float = cos(_focus_yaw)
			var s: float = sin(_focus_yaw)
			d = Vector2(d.x * c - d.y * s, d.x * s + d.y * c)
		var half: float = size.x * 0.5
		var norm: Vector2 = d / maxf(r_m, 1.0)
		if norm.length() > 0.92:
			norm = norm.normalized() * 0.92
		return Vector2(half, half) + norm * half

	func _draw() -> void:
		if not _has_dest and _checkpoints.is_empty() and _mp_markers.is_empty():
			return
		# Active checkpoints
		for cp in _checkpoints:
			var p: Variant = cp.get("pos", null)
			if p is Vector2:
				var sp: Vector2 = _world_to_local(p as Vector2)
				var active: bool = bool(cp.get("active", false))
				draw_circle(sp, 5.5 if active else 3.8, Color(0.96, 0.72, 0.16, 0.95) if active else Color(0.85, 0.90, 0.95, 0.75))
				draw_arc(sp, 7.0 if active else 5.0, 0.0, TAU, 16, Color(0.05, 0.07, 0.09, 0.90), 1.4, true)
		# Active destination pin
		if _has_dest:
			var dp: Vector2 = _world_to_local(_dest_xz)
			draw_colored_polygon(PackedVector2Array([dp + Vector2(0.0, -7.0), dp + Vector2(5.5, 0.0), dp + Vector2(0.0, 7.0), dp + Vector2(-5.5, 0.0)]), Color(0.22, 0.85, 1.0, 0.98))
			draw_arc(dp, 8.0, 0.0, TAU, 18, Color(0.05, 0.07, 0.09, 0.92), 1.3, true)
		# Future multiplayer vehicle markers (empty unless real networking supplies them)
		for mp in _mp_markers:
			var mp_pos: Variant = mp.get("pos", null)
			if mp_pos is Vector2:
				var sp2: Vector2 = _world_to_local(mp_pos as Vector2)
				var col: Color = mp.get("color", Color(0.26, 0.92, 0.56, 0.98)) as Color
				draw_circle(sp2, 4.5, col)
				draw_arc(sp2, 5.8, 0.0, TAU, 14, Color(0.05, 0.07, 0.09, 0.90), 1.2, true)
