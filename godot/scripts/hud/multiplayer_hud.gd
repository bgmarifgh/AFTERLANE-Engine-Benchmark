class_name MultiplayerHUD
extends Control

## AFTERLANE Phase 5 — In-Car Multiplayer Panel, Player Roster & Diagnostics
## Connects exclusively to real NetworkManager data.
## ZERO fake players, ZERO fake ping, ZERO fabricated packet loss.

signal connect_requested(address: String, port: int, player_name: String)
signal disconnect_requested()

var _mp_btn: Button
var _drawer: PanelContainer
var _host_input: LineEdit
var _port_input: LineEdit
var _name_input: LineEdit
var _connect_btn: Button
var _disconnect_btn: Button
var _status_lbl: Label
var _error_lbl: Label
var _roster_box: VBoxContainer
var _diag_toggle_btn: Button
var _diag_panel: PanelContainer
var _diag_lbl: Label

var _drawer_open: bool = false
var _diag_open: bool = false
var _diag_timer: float = 0.0
var _net: NetworkManager
var _last_roster_sig: String = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_toggle_btn()
	_build_drawer()
	_build_diag_overlay()

func _build_toggle_btn() -> void:
	_mp_btn = Button.new()
	_mp_btn.name = "MultiplayerDrawerButton"
	_mp_btn.text = "MP"
	_mp_btn.custom_minimum_size = Vector2(54, 48)
	_mp_btn.size = Vector2(54, 48)
	_mp_btn.focus_mode = Control.FOCUS_NONE
	_mp_btn.add_theme_font_size_override("font_size", 12)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.042, 0.056, 0.074, 0.88)
	st.border_color = Color(0.28, 0.88, 0.56, 0.56)
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	_mp_btn.add_theme_stylebox_override("normal", st)
	_mp_btn.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	_mp_btn.pressed.connect(toggle_drawer)
	add_child(_mp_btn)

func _build_drawer() -> void:
	_drawer = PanelContainer.new()
	_drawer.name = "MultiplayerDrawer"
	_drawer.visible = false
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.032, 0.044, 0.062, 0.96)
	st.border_color = Color(0.28, 0.88, 0.56, 0.72)
	st.set_border_width_all(1)
	st.set_corner_radius_all(10)
	st.set_content_margin_all(12)
	_drawer.add_theme_stylebox_override("panel", st)
	add_child(_drawer)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(320, 320)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_drawer.add_child(scroll)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	scroll.add_child(col)

	var hdr := HBoxContainer.new()
	col.add_child(hdr)
	var title := Label.new()
	title.text = "MULTIPLAYER (LAN / ENET)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.28, 0.88, 0.56))
	hdr.add_child(title)
	var close_b := _make_btn("X", Color(0.76, 0.82, 0.88), Vector2(48, 48))
	close_b.pressed.connect(close_drawer)
	hdr.add_child(close_b)

	_status_lbl = Label.new()
	_status_lbl.text = "State: SOLO (Offline Free Roam)"
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.add_theme_color_override("font_color", Color(0.96, 0.72, 0.16))
	col.add_child(_status_lbl)

	_error_lbl = Label.new()
	_error_lbl.visible = false
	_error_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_lbl.add_theme_font_size_override("font_size", 11)
	_error_lbl.add_theme_color_override("font_color", Color(1.0, 0.44, 0.36))
	col.add_child(_error_lbl)

	_name_input = _add_input_row(col, "Driver Name", "Driver")
	_host_input = _add_input_row(col, "Server IP / Host", "127.0.0.1")
	_port_input = _add_input_row(col, "UDP Port", "24565")

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	col.add_child(btn_row)

	_connect_btn = _make_btn("CONNECT", Color(0.28, 0.88, 0.56), Vector2(148, 48))
	_connect_btn.pressed.connect(func() -> void:
		var p_val: int = _port_input.text.strip_edges().to_int()
		if p_val <= 0:
			p_val = 24565
		connect_requested.emit(_host_input.text.strip_edges(), p_val, _name_input.text.strip_edges())
	)
	btn_row.add_child(_connect_btn)

	_disconnect_btn = _make_btn("DISCONNECT", Color(0.98, 0.44, 0.36), Vector2(148, 48))
	_disconnect_btn.pressed.connect(func() -> void:
		disconnect_requested.emit()
	)
	btn_row.add_child(_disconnect_btn)

	_diag_toggle_btn = _make_btn("Diagnostics: OFF", Color(0.28, 0.86, 1.0), Vector2(302, 48))
	_diag_toggle_btn.pressed.connect(func() -> void:
		_diag_open = not _diag_open
		_diag_panel.visible = _diag_open
		_diag_toggle_btn.text = "Diagnostics: %s" % ("ON" if _diag_open else "OFF")
	)
	col.add_child(_diag_toggle_btn)

	var roster_hdr := Label.new()
	roster_hdr.text = "CONNECTED PLAYERS"
	roster_hdr.add_theme_font_size_override("font_size", 11)
	roster_hdr.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92))
	col.add_child(roster_hdr)

	_roster_box = VBoxContainer.new()
	_roster_box.add_theme_constant_override("separation", 4)
	col.add_child(_roster_box)

func _build_diag_overlay() -> void:
	_diag_panel = PanelContainer.new()
	_diag_panel.name = "NetworkDiagnosticsPanel"
	_diag_panel.visible = false
	_diag_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.025, 0.036, 0.052, 0.86)
	st.border_color = Color(0.28, 0.86, 1.0, 0.55)
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	st.set_content_margin_all(8)
	_diag_panel.add_theme_stylebox_override("panel", st)
	add_child(_diag_panel)

	_diag_lbl = Label.new()
	_diag_lbl.add_theme_font_size_override("font_size", 10)
	_diag_lbl.add_theme_color_override("font_color", Color(0.84, 0.94, 0.98))
	_diag_panel.add_child(_diag_lbl)

func _add_input_row(parent: VBoxContainer, lbl_txt: String, default_txt: String) -> LineEdit:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	parent.add_child(row)
	var l := Label.new()
	l.text = lbl_txt
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", Color(0.80, 0.86, 0.92))
	row.add_child(l)
	var le := LineEdit.new()
	le.text = default_txt
	le.custom_minimum_size = Vector2(0, 40)
	le.add_theme_font_size_override("font_size", 12)
	row.add_child(le)
	return le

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
	b.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	return b

func bind_network_manager(net: NetworkManager) -> void:
	_net = net
	if _net == null:
		return
	_host_input.text = _net.config.server_address
	_port_input.text = str(_net.config.server_port)
	_name_input.text = _net.config.player_name
	_refresh_roster(_net.session.get_public_roster())

func apply_layout(vp: Vector2, safe_l: float, safe_r: float, safe_t: float, left_hand: bool, settings_btn_pos: Vector2) -> void:
	if _mp_btn != null:
		if left_hand:
			_mp_btn.position = Vector2(settings_btn_pos.x + 148.0, safe_t + 6.0)
		else:
			_mp_btn.position = Vector2(settings_btn_pos.x - 146.0, safe_t + 6.0)
	if _drawer != null:
		var dx: float = safe_l + 12.0 if left_hand else (vp.x - safe_r - 352.0)
		_drawer.position = Vector2(dx, safe_t + 62.0)
	if _diag_panel != null:
		var ox: float = safe_l + 8.0 if not left_hand else (vp.x - safe_r - 240.0)
		_diag_panel.position = Vector2(ox, safe_t + 258.0)

func get_interactive_controls() -> Array[Control]:
	var out: Array[Control] = []
	if _mp_btn != null:
		out.append(_mp_btn)
	if _drawer != null:
		out.append(_drawer)
	return out

func is_drawer_open() -> bool:
	return _drawer_open

func toggle_drawer() -> void:
	if _drawer_open:
		close_drawer()
	else:
		_drawer_open = true
		_drawer.visible = true
		if _net != null:
			_refresh_roster(_net.session.get_public_roster())

func close_drawer() -> void:
	_drawer_open = false
	if _drawer != null:
		_drawer.visible = false

func update_from_network(delta: float, net: NetworkManager) -> void:
	_net = net
	if _net == null:
		return

	_diag_timer += delta
	if _diag_timer < 0.25:
		return
	_diag_timer = 0.0

	var st_name: String = "SOLO"
	var st_col: Color = Color(0.96, 0.72, 0.16)
	match _net.conn_state:
		NetworkManager.ConnState.OFFLINE:
			st_name = "OFFLINE"
			st_col = Color(0.66, 0.72, 0.78)
		NetworkManager.ConnState.CONNECTING:
			st_name = "CONNECTING"
			st_col = Color(0.36, 0.76, 0.98)
		NetworkManager.ConnState.ONLINE:
			st_name = "ONLINE"
			st_col = Color(0.28, 0.88, 0.56)

	if _status_lbl != null:
		var detail: String = "Session %s" % _net.session.session_id if _net.conn_state == NetworkManager.ConnState.ONLINE else "Local Free Roam"
		_status_lbl.text = "State: %s  •  %s" % [st_name, detail]
		_status_lbl.add_theme_color_override("font_color", st_col)

	if _error_lbl != null:
		var err_txt: String = _net.diagnostics.last_error
		_error_lbl.visible = not err_txt.is_empty()
		_error_lbl.text = err_txt

	if _connect_btn != null:
		_connect_btn.disabled = (_net.conn_state == NetworkManager.ConnState.CONNECTING or _net.conn_state == NetworkManager.ConnState.ONLINE)
	if _disconnect_btn != null:
		_disconnect_btn.disabled = (_net.conn_state == NetworkManager.ConnState.SOLO and _net.role == NetworkManager.Role.NONE)

	if _drawer_open:
		var roster: Array[Dictionary] = _net.session.get_public_roster()
		var sig: String = JSON.stringify(roster)
		if sig != _last_roster_sig:
			_last_roster_sig = sig
			_refresh_roster(roster)

	if _diag_open and _diag_lbl != null:
		var d: NetworkDiagnostics = _net.diagnostics
		var ping_s: String = ("%d ms" % d.ping_ms) if d.ping_ms >= 0 else "—"
		var loss_s: String = ("%.1f%%" % d.packet_loss_pct) if d.packet_loss_pct >= 0.0 else "—"
		var why_s: String = d.disconnect_reason if not d.disconnect_reason.is_empty() else "—"
		_diag_lbl.text = (
			"NET DIAGNOSTICS\n" +
			"State: %s  |  Players: %d\n" +
			"Ping: %s  |  Loss: %s\n" +
			"Snap RX: %.1f Hz  |  TX: %.1f Hz\n" +
			"Interp: %.0f ms\n" +
			"Last Disc: %s"
		) % [st_name, d.connected_players, ping_s, loss_s, d.snapshot_rx_hz, d.snapshot_tx_hz, d.interp_delay_ms, why_s]

func _refresh_roster(roster: Array[Dictionary]) -> void:
	if _roster_box == null:
		return
	for ch in _roster_box.get_children():
		ch.queue_free()

	if roster.is_empty():
		var empty_l := Label.new()
		empty_l.text = "Solo session (no server connected)"
		empty_l.add_theme_font_size_override("font_size", 11)
		empty_l.add_theme_color_override("font_color", Color(0.68, 0.74, 0.80))
		_roster_box.add_child(empty_l)
		return

	for r in roster:
		var row := Label.new()
		var is_loc: bool = bool(r.get("is_local", false))
		var tag: String = " (YOU)" if is_loc else ""
		var ping_v: int = int(r.get("ping_ms", -1))
		var p_txt: String = ("%dms" % ping_v) if ping_v >= 0 else "—"
		row.text = "#%d %s%s  •  %s  •  %s" % [
			int(r.get("id", 0)),
			str(r.get("name", "Driver")),
			tag,
			str(r.get("vehicle_id", "charger_rt_classic")),
			p_txt
		]
		row.add_theme_font_size_override("font_size", 11)
		row.add_theme_color_override("font_color", Color(0.28, 0.88, 0.56) if is_loc else Color(0.92, 0.95, 0.98))
		_roster_box.add_child(row)
