class_name RaceCatalog
extends RefCounted

## AFTERLANE Phase 4 — Open-World Event Catalog
## Defines optional open-world racing and drift events built strictly on top of
## existing CityRoadNetwork asphalt roads, bridges, tunnels, and mountain touge.
## ZERO isolated tracks, ZERO fake multiplayer opponents.

static func build_default_events() -> Array[RaceDefinition]:
	var list: Array[RaceDefinition] = []
	list.append(_make_grand_parkway_sprint())
	list.append(_make_midtown_city_circuit())
	list.append(_make_tunnel_ridge_touge())
	list.append(_make_pinecrest_drift_zone())
	return list

static func _make_pts(raw: Array) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for item in raw:
		if item is Vector3:
			pts.append(item as Vector3)
	return pts

static func _make_grand_parkway_sprint() -> RaceDefinition:
	var defn := RaceDefinition.new()
	defn.event_id = "grand_parkway_sprint"
	defn.event_name = "Grand Parkway Sprint"
	defn.event_type = RaceDefinition.EventType.POINT_TO_POINT
	defn.description = "Fast eastbound highway run across Grand Parkway Viaduct and East Valley Bridge."
	defn.route_points = _make_pts([
		Vector3(144.0, 0.0, 224.0),
		Vector3(384.0, 0.0, 224.0),
		Vector3(640.0, 0.0, 224.0),
		Vector3(960.0, 0.0, 224.0),
		Vector3(1336.0, 4.4, 224.0),
		Vector3(1680.0, 4.2, 224.0),
		Vector3(1968.0, 6.0, 224.0)
	])
	defn.start_pos = defn.route_points[0]
	defn.finish_pos = defn.route_points[defn.route_points.size() - 1]
	defn.start_yaw = -PI * 0.5 # Facing East (+X)
	defn.checkpoint_radius_m = 15.0
	defn.lap_count = 1
	defn.time_limit_sec = 0.0
	defn.reward_config = {"tier": "bronze_gold", "gold_time_sec": 78.0}
	return defn

static func _make_midtown_city_circuit() -> RaceDefinition:
	var defn := RaceDefinition.new()
	defn.event_id = "midtown_city_circuit"
	defn.event_name = "Midtown City Circuit"
	defn.event_type = RaceDefinition.EventType.CIRCUIT
	defn.description = "Two-lap urban loop linking Grand Parkway, Midtown avenues, and Civic Roundabout."
	defn.route_points = _make_pts([
		Vector3(320.0, 0.0, 224.0),
		Vector3(468.0, 0.0, 224.0),
		Vector3(468.0, 0.0, 48.0),
		Vector3(192.0, 0.0, 48.0),
		Vector3(175.0, 0.0, 128.0),
		Vector3(192.0, 0.0, 224.0)
	])
	defn.start_pos = defn.route_points[0]
	defn.finish_pos = defn.route_points[0]
	defn.start_yaw = -PI * 0.5 # Facing East (+X)
	defn.checkpoint_radius_m = 14.0
	defn.lap_count = 2
	defn.time_limit_sec = 0.0
	defn.reward_config = {"tier": "bronze_gold", "gold_time_sec": 115.0}
	return defn

static func _make_tunnel_ridge_touge() -> RaceDefinition:
	var defn := RaceDefinition.new()
	defn.event_id = "tunnel_ridge_touge"
	defn.event_name = "Tunnel & Ridge Touge"
	defn.event_type = RaceDefinition.EventType.POINT_TO_POINT
	defn.description = "Point-to-point technical run through Midtown East Tunnel, Pinecrest switchbacks, and Summit Ridge Tunnel."
	defn.route_points = _make_pts([
		Vector3(960.0, 0.0, 384.0),
		Vector3(1148.0, 0.0, 384.0),
		Vector3(1548.0, 0.0, 384.0),
		Vector3(1838.0, 10.5, 560.0),
		Vector3(1610.0, 13.4, 795.0),
		Vector3(1680.0, 14.0, 1008.0),
		Vector3(1680.0, 6.2, 1408.0)
	])
	defn.start_pos = defn.route_points[0]
	defn.finish_pos = defn.route_points[defn.route_points.size() - 1]
	defn.start_yaw = -PI * 0.5 # Facing East (+X)
	defn.checkpoint_radius_m = 14.0
	defn.lap_count = 1
	defn.time_limit_sec = 0.0
	defn.reward_config = {"tier": "bronze_gold", "gold_time_sec": 92.0}
	return defn

static func _make_pinecrest_drift_zone() -> RaceDefinition:
	var defn := RaceDefinition.new()
	defn.event_id = "pinecrest_drift_zone"
	defn.event_name = "Pinecrest Drift Zone"
	defn.event_type = RaceDefinition.EventType.DRIFT_CHALLENGE
	defn.description = "90-second timed drift climb across the Pinecrest Touge switchbacks."
	defn.route_points = _make_pts([
		Vector3(1548.0, 0.0, 384.0),
		Vector3(1748.0, 7.2, 485.0),
		Vector3(1838.0, 10.5, 560.0),
		Vector3(1735.0, 12.0, 640.0),
		Vector3(1585.0, 12.8, 705.0),
		Vector3(1610.0, 13.4, 795.0)
	])
	defn.start_pos = defn.route_points[0]
	defn.finish_pos = defn.route_points[defn.route_points.size() - 1]
	defn.start_yaw = -1.10 # Facing ESE toward Pinecrest climb
	defn.checkpoint_radius_m = 16.0
	defn.lap_count = 1
	defn.time_limit_sec = 90.0
	defn.drift_target_score = 2500
	defn.reward_config = {"tier": "bronze_gold", "target_score": 2500}
	return defn
