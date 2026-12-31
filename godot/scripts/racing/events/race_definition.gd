class_name RaceDefinition
extends Resource

## AFTERLANE Phase 4 — Reusable Data-Driven Open-World Event Definition
## Supports Point-to-Point sprints, multi-lap Circuits, and Drift Challenges
## built strictly on top of existing CityRoadNetwork roads.

enum EventType {
	POINT_TO_POINT = 0,
	CIRCUIT = 1,
	DRIFT_CHALLENGE = 2
}

const EVENT_TYPE_LABELS: Array[String] = ["SPRINT", "CIRCUIT", "DRIFT"]

@export var event_id: String = ""
@export var event_name: String = ""
@export var event_type: EventType = EventType.POINT_TO_POINT
@export var description: String = ""
@export var start_pos: Vector3 = Vector3.ZERO
@export var start_yaw: float = 0.0
@export var finish_pos: Vector3 = Vector3.ZERO
@export var route_points: Array[Vector3] = []
@export var checkpoint_radius_m: float = 13.0
@export var lap_count: int = 1
@export var time_limit_sec: float = 0.0      # 0.0 => unlimited
@export var drift_target_score: int = 0
@export var required_vehicle_class: int = -1 # -1 => any vehicle class
@export var reward_config: Dictionary = {}   # reserved future progression interface

func is_loop() -> bool:
	return event_type == EventType.CIRCUIT

func get_type_label() -> String:
	var idx: int = clampi(int(event_type), 0, EVENT_TYPE_LABELS.size() - 1)
	return EVENT_TYPE_LABELS[idx]

func build_route() -> RaceRoute:
	var route := RaceRoute.new()
	route.build_from_points(route_points, checkpoint_radius_m, is_loop())
	return route

func validate() -> PackedStringArray:
	var errs := PackedStringArray()
	if event_id.strip_edges().is_empty():
		errs.append("event_id is empty.")
	if event_name.strip_edges().is_empty():
		errs.append("event_name is empty.")
	if checkpoint_radius_m < 4.0:
		errs.append("checkpoint_radius_m must be >= 4.0 m.")
	if event_type == EventType.CIRCUIT and lap_count < 1:
		errs.append("Circuit lap_count must be >= 1.")
	if event_type == EventType.DRIFT_CHALLENGE and time_limit_sec <= 0.0:
		errs.append("Drift challenge requires time_limit_sec > 0.")
	var route := build_route()
	for r_err in route.validate():
		errs.append(r_err)
	return errs
