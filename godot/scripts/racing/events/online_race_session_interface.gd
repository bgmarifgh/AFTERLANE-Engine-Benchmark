class_name OnlineRaceSessionInterface
extends RefCounted

## AFTERLANE Phase 5 — Future Server-Authoritative Online Race Session Interface
## Preserves solo Phase 4 racing completely while providing a clean boundary for
## Phase 6 server-authoritative lobbies, countdowns, and checkpoint validation.
## Local clients are NEVER permitted to submit trusted online race results.

func is_authoritative_online_session() -> bool:
	return false

func is_result_trusted() -> bool:
	return false

func get_online_session_id() -> String:
	return ""

func request_join_race(_event_id: String) -> bool:
	return false

func notify_checkpoint_crossed(_event_id: String, _checkpoint_index: int, _elapsed_sec: float) -> void:
	# Future server-authoritative implementation sends raw timing request to server
	# for validation; server decides pass/fail and standings.
	pass

func notify_leave_race(_event_id: String) -> void:
	pass
