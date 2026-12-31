class_name NetworkDiagnostics
extends RefCounted

## AFTERLANE Phase 5 — Lightweight Real Network Diagnostics Tracker
## Strictly reports actual measured RTT, packet loss, snapshot rates, and error reasons.
## Values default to -1 / "—" until genuinely measured (NEVER fabricated).

const WINDOW_SEC: float = 1.0

var ping_ms: int = -1                  # -1 => not yet measured
var packet_loss_pct: float = -1.0      # <0 => not yet measured
var snapshot_rx_hz: float = 0.0
var snapshot_tx_hz: float = 0.0
var interp_delay_ms: float = 110.0
var connected_players: int = 1
var rejected_updates: int = 0
var disconnect_reason: String = ""
var last_error: String = ""

var _rx_count: int = 0
var _tx_count: int = 0
var _rate_timer: float = 0.0
var _last_server_seq: int = -1
var _seq_expected: int = 0
var _seq_lost: int = 0

func reset() -> void:
	ping_ms = -1
	packet_loss_pct = -1.0
	snapshot_rx_hz = 0.0
	snapshot_tx_hz = 0.0
	rejected_updates = 0
	_rx_count = 0
	_tx_count = 0
	_rate_timer = 0.0
	_last_server_seq = -1
	_seq_expected = 0
	_seq_lost = 0

func record_tx() -> void:
	_tx_count += 1

func record_rx_snapshot(server_seq: int) -> void:
	_rx_count += 1
	if _last_server_seq < 0:
		_last_server_seq = server_seq
		return
	var diff: int = server_seq - _last_server_seq
	if diff <= 0:
		return
	_seq_expected += diff
	if diff > 1:
		_seq_lost += (diff - 1)
	_last_server_seq = server_seq

func tick(delta: float, enet_loss_ratio: float = -1.0) -> void:
	_rate_timer += delta
	if _rate_timer < WINDOW_SEC:
		return
	snapshot_rx_hz = float(_rx_count) / _rate_timer
	snapshot_tx_hz = float(_tx_count) / _rate_timer
	_rx_count = 0
	_tx_count = 0
	_rate_timer = 0.0

	if enet_loss_ratio >= 0.0:
		packet_loss_pct = clampf(enet_loss_ratio * 100.0, 0.0, 100.0)
	elif _seq_expected >= 10:
		packet_loss_pct = clampf((float(_seq_lost) / float(_seq_expected)) * 100.0, 0.0, 100.0)
		if _seq_expected > 200:
			_seq_expected = 0
			_seq_lost = 0
