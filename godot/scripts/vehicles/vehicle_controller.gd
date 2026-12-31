class_name VehicleController
extends Node

## AFTERLANE Phase 1 — Vehicle Controller & Telemetry Bridge
## Single source of truth: instantiates the selected vehicle from VehicleRegistry and
## delegates physics strictly to DrivableCar.step_physics() (ZERO physics duplication).
## Populates a reusable VehicleVisualState snapshot with zero per-frame heap allocations.

enum DrivingMode {
	COMFORT = 0,
	SPORT = 1,
	DRIFT = 2
}

const DRIVING_MODE_LABELS: Array[String] = ["COMFORT", "SPORT", "DRIFT"]
const DEFAULT_GEAR_BAND_KMH: float = 22.0

signal vehicle_spawned(definition: VehicleDefinition)
signal gear_changed(gear_label: String, is_manual: bool)
signal transmission_mode_changed(is_manual: bool)
signal driving_mode_changed(mode: int, label: String)
signal headlights_changed(is_on: bool)
signal indicator_changed(mode: int)
signal hood_changed(is_open: bool)
signal vehicle_recovered(message: String)

var registry: VehicleRegistry
var definition: VehicleDefinition
var presentation: VehiclePresentation

var _car: DrivableCar
var _car_node: Node3D
var _layout: WorldLayout
var _sector_manager: SectorManager

var _manual_transmission: bool = false
var _manual_gear: int = 1
var _driving_mode: int = DrivingMode.SPORT
var _last_gear_label: String = "N"
var _last_indicator_mode: int = 0
var _last_headlights_on: bool = false
var _last_hood_open: bool = false

# Cached per-frame state (zero allocations during driving)
var _visual_state: VehicleVisualState = VehicleVisualState.new()
var _is_braking: bool = false
var _is_reversing: bool = false

# Gear speed thresholds derived once when vehicle definition changes
var _gear_count: int = 4
var _gear_max_kmh: PackedFloat32Array = PackedFloat32Array([22.0, 44.0, 68.0, 92.0])

func setup(
	world_layout: WorldLayout,
	sector_mgr: SectorManager,
	spawn_x: float,
	spawn_z: float,
	spawn_yaw: float,
	vehicle_registry: VehicleRegistry = null,
	vehicle_id: String = VehicleRegistry.DEFAULT_VEHICLE_ID,
	allow_spotlights: bool = true
) -> bool:
	_layout = world_layout
	_sector_manager = sector_mgr

	if vehicle_registry != null:
		registry = vehicle_registry
	else:
		registry = VehicleRegistry.new()
		registry.load_default_catalog()

	var defn: VehicleDefinition = registry.get_vehicle(vehicle_id)
	if defn == null:
		defn = registry.get_default_vehicle()
	if defn == null:
		push_error("VehicleController: No valid VehicleDefinition found in registry.")
		return false

	return spawn_vehicle(defn, spawn_x, spawn_z, spawn_yaw, allow_spotlights)

func spawn_vehicle(
	defn: VehicleDefinition,
	spawn_x: float,
	spawn_z: float,
	spawn_yaw: float,
	allow_spotlights: bool = true
) -> bool:
	if defn == null:
		return false

	if _car_node != null:
		_car_node.queue_free()
		_car_node = null
		_car = null

	var node: Node3D = _instantiate_vehicle_node(defn)
	if node == null:
		push_error("VehicleController: Failed to instantiate vehicle '%s'." % defn.vehicle_id)
		return false

	definition = defn
	_car_node = node
	_car_node.name = "ActiveVehicle_%s" % defn.vehicle_id
	add_child(_car_node)

	_car = _car_node as DrivableCar
	if _car != null:
		_car.setup(_layout, spawn_x, spawn_z, spawn_yaw)
		_car.sector_manager = _sector_manager
		_car.set_occupied(true)
	else:
		var gy: float = WorldLayout.sample_support_height(spawn_x, spawn_z)
		_car_node.position = Vector3(spawn_x, gy, spawn_z)
		_car_node.rotation = Vector3(0.0, spawn_yaw, 0.0)

	if presentation == null:
		presentation = VehiclePresentation.new()
		presentation.name = "VehiclePresentation"
		add_child(presentation)
	presentation.bind_car(_car_node, defn, allow_spotlights)

	_rebuild_gear_bands(defn)
	_manual_gear = 1
	_last_gear_label = get_gear_label()
	_last_indicator_mode = 0
	_last_headlights_on = is_headlights_on()
	_last_hood_open = is_hood_open()
	_populate_visual_state()
	vehicle_spawned.emit(defn)
	return true

func _instantiate_vehicle_node(defn: VehicleDefinition) -> Node3D:
	if not defn.vehicle_scene_path.strip_edges().is_empty():
		var packed: PackedScene = ResourceLoader.load(defn.vehicle_scene_path) as PackedScene
		if packed != null:
			var inst := packed.instantiate() as Node3D
			if inst != null:
				return inst
	if not defn.vehicle_script_path.strip_edges().is_empty():
		var scr: Script = ResourceLoader.load(defn.vehicle_script_path) as Script
		if scr != null and scr is GDScript:
			var obj: Object = (scr as GDScript).new()
			if obj is Node3D:
				return obj as Node3D
	return null

func _rebuild_gear_bands(defn: VehicleDefinition) -> void:
	var top_kmh: float = maxf(defn.max_speed_asphalt_ms * 3.6, 40.0)
	if defn.gear_ratios.size() >= 2:
		_gear_count = defn.gear_ratios.size()
		_gear_max_kmh.resize(_gear_count)
		# Map ratios inversely to speed bands so lower gears peak sooner and top gear covers max speed.
		var min_ratio: float = defn.gear_ratios[_gear_count - 1]
		if min_ratio <= 0.05:
			min_ratio = 1.0
		for i in range(_gear_count):
			var r: float = maxf(defn.gear_ratios[i], min_ratio)
			var band_frac: float = clampf(min_ratio / r, 0.16, 1.0)
			_gear_max_kmh[i] = maxf(18.0, top_kmh * band_frac)
	else:
		_gear_count = 4
		_gear_max_kmh = PackedFloat32Array([22.0, 44.0, 68.0, top_kmh])

func set_sector_manager(sector_mgr: SectorManager) -> void:
	_sector_manager = sector_mgr
	if _car != null:
		_car.sector_manager = sector_mgr

func step(delta: float, input: VehicleInputState) -> void:
	if _car == null or input == null:
		return

	# Consume one-shot discrete actions on the input contract
	if input.gear_shift != 0:
		if input.gear_shift > 0:
			shift_up()
		else:
			shift_down()
		input.gear_shift = 0
	if input.headlights_toggle_pressed:
		toggle_headlights()
		input.headlights_toggle_pressed = false
	if input.indicator_input != 0:
		set_indicator(input.indicator_input)
		input.indicator_input = 0
	if input.hood_toggle_pressed:
		toggle_hood()
		input.hood_toggle_pressed = false
	if input.reset_pressed:
		recover_to_nearest_road()
		input.reset_pressed = false

	# Driving mode gently tunes steering responsiveness WITHOUT duplicating DrivableCar physics.
	var steer_mul: float = 1.0
	if _driving_mode == DrivingMode.COMFORT:
		steer_mul = 0.88
	elif _driving_mode == DrivingMode.DRIFT:
		steer_mul = 1.12
	var eff_steer: float = clampf(input.steer * steer_mul, -1.0, 1.0)

	# Single source of truth for vehicle physics, suspension, wheel spin, particles, and engine audio.
	_car.step_physics(
		delta,
		clampf(input.throttle, 0.0, 1.0),
		clampf(input.brake, 0.0, 1.0),
		clampf(input.reverse, 0.0, 1.0),
		eff_steer,
		clampf(input.handbrake, 0.0, 1.0)
	)

	_is_braking = input.brake > 0.05 or input.handbrake > 0.05 or (input.reverse > 0.05 and _car.signed_speed > 0.25)
	_is_reversing = _car.signed_speed < -0.25 or (input.reverse > 0.05 and _car.signed_speed <= 0.25)

	if presentation != null:
		presentation.set_horn_active(input.horn_pressed)
		presentation.step_presentation(delta)

	_populate_visual_state()

	# Emit state-change signals only on actual transitions
	if _visual_state.gear_label != _last_gear_label:
		_last_gear_label = _visual_state.gear_label
		gear_changed.emit(_last_gear_label, _manual_transmission)
	if _car.indicator_mode != _last_indicator_mode:
		_last_indicator_mode = _car.indicator_mode
		indicator_changed.emit(_last_indicator_mode)
	if _car.headlights_on != _last_headlights_on:
		_last_headlights_on = _car.headlights_on
		headlights_changed.emit(_last_headlights_on)
	if _car.hood_open != _last_hood_open:
		_last_hood_open = _car.hood_open
		hood_changed.emit(_last_hood_open)

func _populate_visual_state() -> void:
	if _car == null:
		return
	_visual_state.position = _car.position
	_visual_state.rotation_euler = _car.rotation
	_visual_state.velocity.x = _car.velocity_xz.x
	_visual_state.velocity.y = 0.0
	_visual_state.velocity.z = _car.velocity_xz.y
	_visual_state.steer_angle_rad = _car.steer_angle
	_visual_state.wheel_rotation_rad = _car.wheel_spin
	for i in range(4):
		if i < _car._susp_offsets.size():
			_visual_state.wheel_susp_offsets[i] = _car._susp_offsets[i]
	_visual_state.gear_label = get_gear_label()
	_visual_state.rpm_ratio = get_rpm_ratio()
	_visual_state.is_braking = _is_braking
	_visual_state.is_reversing = _is_reversing
	_visual_state.handbrake_active = _car.handbrake_active
	_visual_state.headlights_on = _car.headlights_on
	_visual_state.indicator_mode = _car.indicator_mode
	_visual_state.indicator_blink_on = _car._indicator_blink_on
	_visual_state.hood_open = _car.hood_open
	_visual_state.surface_type = _car.surface_type
	_visual_state.timestamp_ms = Time.get_ticks_msec()

func get_visual_state() -> VehicleVisualState:
	return _visual_state

func get_car_node() -> Node3D:
	return _car_node

func get_world_position() -> Vector3:
	return _car_node.global_position if _car_node != null else Vector3.ZERO

func get_world_position_xz() -> Vector2:
	if _car_node == null:
		return Vector2.ZERO
	return Vector2(_car_node.global_position.x, _car_node.global_position.z)

func get_velocity_xz() -> Vector2:
	return _car.velocity_xz if _car != null else Vector2.ZERO

func get_yaw() -> float:
	return _car.vehicle_yaw if _car != null else 0.0

func get_speed_kmh() -> float:
	return _car.get_speed_kmh() if _car != null else 0.0

func get_signed_speed_ms() -> float:
	return _car.signed_speed if _car != null else 0.0

func get_surface_type() -> String:
	return _car.surface_type if _car != null else "asphalt"

func get_drivetrain_label() -> String:
	return definition.get_drivetrain_label() if definition != null else "RWD"

func get_display_name() -> String:
	return definition.display_name if definition != null else "Vehicle"

func is_preload_hold() -> bool:
	return _car.preload_hold if _car != null else false

func is_manual_transmission() -> bool:
	return _manual_transmission

func set_manual_transmission(enabled: bool) -> void:
	if _manual_transmission == enabled:
		return
	_manual_transmission = enabled
	if _manual_transmission:
		# Sync starting manual gear smoothly to the current automatic gear
		var cur_g: String = _car.get_gear_label() if _car != null else "1"
		if cur_g.is_valid_int():
			_manual_gear = clampi(cur_g.to_int(), 1, _gear_count)
		else:
			_manual_gear = 1
	transmission_mode_changed.emit(_manual_transmission)
	_populate_visual_state()
	gear_changed.emit(_visual_state.gear_label, _manual_transmission)

func shift_up() -> int:
	if not _manual_transmission:
		set_manual_transmission(true)
	if _manual_gear < _gear_count:
		_manual_gear += 1
		_populate_visual_state()
		gear_changed.emit(_visual_state.gear_label, true)
	return _manual_gear

func shift_down() -> int:
	if not _manual_transmission:
		set_manual_transmission(true)
	if _manual_gear > 1:
		_manual_gear -= 1
		_populate_visual_state()
		gear_changed.emit(_visual_state.gear_label, true)
	return _manual_gear

func get_gear_label() -> String:
	if _car == null:
		return "N"
	if _car.signed_speed < -0.35:
		return "R"
	if absf(_car.signed_speed) <= 0.35:
		return "N" if not _manual_transmission else str(_manual_gear)
	if not _manual_transmission:
		return _car.get_gear_label()
	return str(clampi(_manual_gear, 1, _gear_count))

func get_rpm_ratio() -> float:
	if _car == null:
		return 0.18
	if not _manual_transmission or _car.signed_speed < -0.35:
		return _car.get_rpm_ratio()
	# In MANUAL mode, compute RPM band from real road speed vs selected gear ratio band.
	# NOTE: Does not modify drivable_car.gd's underlying acceleration curve.
	var kmh: float = absf(_car.signed_speed) * 3.6
	var idx: int = clampi(_manual_gear - 1, 0, _gear_max_kmh.size() - 1)
	var band_max: float = maxf(_gear_max_kmh[idx], 16.0)
	var band_min: float = _gear_max_kmh[idx - 1] * 0.42 if idx > 0 else 0.0
	var norm: float = (kmh - band_min) / maxf(band_max - band_min, 8.0)
	return clampf(0.18 + norm * 0.80, 0.18, 1.0)

func set_driving_mode(mode: int) -> void:
	var clamped: int = clampi(mode, 0, DRIVING_MODE_LABELS.size() - 1)
	if _driving_mode == clamped:
		return
	_driving_mode = clamped
	driving_mode_changed.emit(_driving_mode, get_driving_mode_label())

func cycle_driving_mode() -> int:
	set_driving_mode((_driving_mode + 1) % DRIVING_MODE_LABELS.size())
	return _driving_mode

func get_driving_mode() -> int:
	return _driving_mode

func get_driving_mode_label() -> String:
	return DRIVING_MODE_LABELS[clampi(_driving_mode, 0, DRIVING_MODE_LABELS.size() - 1)]

func toggle_headlights() -> bool:
	var on: bool = presentation.toggle_headlights() if presentation != null else false
	_last_headlights_on = on
	headlights_changed.emit(on)
	return on

func is_headlights_on() -> bool:
	return presentation.is_headlights_on() if presentation != null else false

func set_indicator(mode: int) -> int:
	var res: int = presentation.set_indicator(mode) if presentation != null else 0
	_last_indicator_mode = res
	indicator_changed.emit(res)
	return res

func toggle_hood() -> bool:
	var open: bool = presentation.toggle_hood() if presentation != null else false
	_last_hood_open = open
	hood_changed.emit(open)
	return open

func is_hood_open() -> bool:
	return presentation.is_hood_open() if presentation != null else false

func recover_to_nearest_road() -> String:
	if _car == null:
		return "No active vehicle"
	var msg: String = _car.recover_to_nearest_road()
	_populate_visual_state()
	vehicle_recovered.emit(msg)
	return msg

func pulse_horn(duration_sec: float = 0.24) -> void:
	if presentation != null:
		presentation.pulse_horn(duration_sec)
