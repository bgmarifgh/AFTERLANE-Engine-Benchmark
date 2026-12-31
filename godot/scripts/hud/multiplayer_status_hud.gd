class_name MultiplayerStatusHUD
extends PanelContainer

## AFTERLANE Phase 3 — Honest Multiplayer-Ready Status HUD Foundation
## Displays strictly real local session state (SOLO / OFFLINE) alongside reserved
## future fields for networking (CONNECTING / ONLINE, Ping, Packet Loss, Players).
## ZERO networking, ENet, servers, lobbies, or fake online players are created here.

enum ConnectionState {
	SOLO = 0,
	OFFLINE = 1,
	CONNECTING = 2,
	ONLINE = 3
}

const STATE_LABELS: Array[String] = ["SOLO", "OFFLINE", "CONNECTING", "ONLINE"]
const STATE_COLORS: Array[Color] = [
	Color(0.96, 0.72, 0.16), # SOLO amber
	Color(0.66, 0.72, 0.78), # OFFLINE slate
	Color(0.36, 0.76, 0.98), # CONNECTING reserved cyan
	Color(0.28, 0.88, 0.56)  # ONLINE reserved emerald
]

var _state: int = ConnectionState.SOLO
var _session_label: String = "Offline Free Roam"
var _connected_players: int = 1
var _ping_ms: int = -1       # -1 => honest "—"
var _packet_loss_pct: float = -1.0 # <0 => honest "—"
var _weather: String = "CLEAR"
var _clock: String = "12:00"
var _surface: String = "ASPHALT"

var _dot: ColorRect
var _state_lbl: Label
var _detail_lbl: Label
var _last_text: String = ""

func _ready() -> void:
	name = "MultiplayerStatusHUD"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.032, 0.044, 0.060, 0.78)
	st.border_color = Color(0.76, 0.82, 0.88, 0.24)
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 3
	st.content_margin_bottom = 3
	add_theme_stylebox_override("panel", st)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)

	_dot = ColorRect.new()
	_dot.custom_minimum_size = Vector2(7, 7)
	_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dot.color = STATE_COLORS[_state]
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_dot)

	_state_lbl = Label.new()
	_state_lbl.add_theme_font_size_override("font_size", 10)
	_state_lbl.add_theme_color_override("font_color", STATE_COLORS[_state])
	row.add_child(_state_lbl)

	_detail_lbl = Label.new()
	_detail_lbl.add_theme_font_size_override("font_size", 10)
	_detail_lbl.add_theme_color_override("font_color", Color(0.84, 0.89, 0.94, 0.92))
	row.add_child(_detail_lbl)

	_refresh_labels(true)

func set_connection_state(state: int, session_text: String = "") -> void:
	_state = clampi(state, 0, STATE_LABELS.size() - 1)
	if not session_text.is_empty():
		_session_label = session_text
	_refresh_labels(false)

func set_network_metrics(connected_players: int, ping_ms: int = -1, packet_loss_pct: float = -1.0) -> void:
	## Reserved future API for real networking layer — NEVER populate with fake values.
	_connected_players = maxi(1, connected_players)
	_ping_ms = ping_ms
	_packet_loss_pct = packet_loss_pct
	_refresh_labels(false)

func set_world_status(weather: String, clock_text: String, surface: String) -> void:
	_weather = weather
	_clock = clock_text
	_surface = surface.to_upper()
	_refresh_labels(false)

func get_state() -> int:
	return _state

func _refresh_labels(force: bool) -> void:
	var st_lbl: String = STATE_LABELS[_state]
	var st_col: Color = STATE_COLORS[_state]
	var ping_txt: String = ("%dms" % _ping_ms) if _ping_ms >= 0 else "—"
	var loss_txt: String = ("%.1f%%" % _packet_loss_pct) if _packet_loss_pct >= 0.0 else "—"
	var txt: String = "%s  |  P:%d  |  Ping:%s  |  Loss:%s  |  %s  |  %s  |  %s" % [
		_session_label, _connected_players, ping_txt, loss_txt, _weather, _clock, _surface
	]
	if not force and txt == _last_text and _state_lbl != null and _state_lbl.text == st_lbl:
		return
	_last_text = txt
	if _dot != null:
		_dot.color = st_col
	if _state_lbl != null:
		_state_lbl.text = st_lbl
		_state_lbl.add_theme_color_override("font_color", st_col)
	if _detail_lbl != null:
		_detail_lbl.text = txt
