class_name DrivableCar
extends Node3D

## AFTERLANE — Upgraded 4-Wheel Suspension Drivable Survival Sedan
## Mobile-friendly GL Compatibility / OpenGL ES 3.0 design (Redmi Note 7 Pro / Adreno 612).
## Zero extra texture samplers: sculpted body proportions, wheel arches, door handles,
## mirrors, wipers, roof rack, multi-spoke rims + brake discs + suspension struts, detailed
## interior, weathered lower dirt trim, working headlights/brake/reverse/turn indicators,
## subtle engine tremor, and toggleable CPUParticles3D tire dust & brake puffs.

const WHEEL_RADIUS: float = 0.34
const WHEEL_WIDTH: float = 0.24
const WHEELBASE_HALF: float = 1.38
const TRACK_HALF: float = 0.82
const INTERACT_RANGE: float = 3.9

const MAX_SPEED_ASPHALT: float = 19.6 # ~71 km/h
const MAX_SPEED_GRAVEL: float = 15.2  # ~55 km/h
const MAX_SPEED_GRASS: float = 12.2   # ~44 km/h
const MAX_REVERSE_SPEED: float = 6.5  # ~23 km/h
const ACCEL_RATE: float = 7.8
const BRAKE_RATE: float = 13.2
const REVERSE_ACCEL: float = 5.2

const STEER_LOW_RAD: float = 0.54   # ~31 deg tight low-speed maneuvering
const STEER_HIGH_RAD: float = 0.17  # ~10 deg calm high-speed stability
const DRIVER_SEAT_LOCAL: Vector3 = Vector3(-0.39, 0.46, -0.04)

var layout: WorldLayout
var sector_manager: SectorManager
var vehicle_yaw: float = 0.0
var velocity_xz: Vector2 = Vector2.ZERO
var signed_speed: float = 0.0
var steer_angle: float = 0.0
var wheel_spin: float = 0.0
var surface_type: String = "asphalt"
var headlights_on: bool = false
var is_occupied: bool = false
var preload_hold: bool = false
var fx_enabled: bool = true
var indicator_mode: int = 0 # -1 = left, 0 = off, 1 = right
var _indicator_timer: float = 0.0
var _indicator_blink_on: bool = false
var _last_hit_cooldown: float = 0.0
var _throttle_smooth: float = 0.0
var _brake_smooth: float = 0.0
var _reverse_smooth: float = 0.0
var _engine_vib_t: float = 0.0

var _chassis_pivot: Node3D
var _steering_wheel: Node3D
var _wheel_pivots: Array[Node3D] = [] # FL, FR, RL, RR
var _wheel_spin_nodes: Array[Node3D] = []
var _strut_nodes: Array[Node3D] = []

var _body_mat: StandardMaterial3D
var _body_dark_mat: StandardMaterial3D
var _trim_mat: StandardMaterial3D
var _dirt_mat: StandardMaterial3D
var _tire_mat: StandardMaterial3D
var _glass_mat: StandardMaterial3D
var _headlight_l: SpotLight3D
var _headlight_r: SpotLight3D
var _headlight_lens_mat: StandardMaterial3D
var _headlight_halo_l: MeshInstance3D
var _headlight_halo_r: MeshInstance3D
var _taillight_mat: StandardMaterial3D
var _center_brake_mat: StandardMaterial3D
var _reverse_mat: StandardMaterial3D
var _ind_left_mat: StandardMaterial3D
var _ind_right_mat: StandardMaterial3D
var _gauge_mat: StandardMaterial3D

var _dust_left: CPUParticles3D
var _dust_right: CPUParticles3D
var _brake_smoke: CPUParticles3D
var _engine_audio: AudioStreamPlayer3D
var _tire_audio: AudioStreamPlayer3D

var _wetness: float = 0.0
var _rain_intensity: float = 0.0
var _night_factor: float = 0.25 # 0 = bright day, 1 = night

var _chassis_pitch: float = 0.0
var _chassis_roll: float = 0.0
var _chassis_y: float = 0.0
var _susp_offsets: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _mesh_count: int = 0

func _ready() -> void:
	if _chassis_pivot == null:
		_build_visual_car()
		_build_effects()
		_setup_audio()

func is_visual_ready() -> bool:
	return _chassis_pivot != null and _wheel_pivots.size() == 4 and _mesh_count > 0

func get_mesh_count() -> int:
	return _mesh_count

func setup(world_layout: WorldLayout, spawn_x: float, spawn_z: float, spawn_yaw: float) -> void:
	layout = world_layout
	if _chassis_pivot == null:
		_build_visual_car()
		_build_effects()
		_setup_audio()
	vehicle_yaw = spawn_yaw
	var gy: float = WorldLayout.sample_support_height(spawn_x, spawn_z) + (0.04 if WorldLayout.is_on_paved_road(spawn_x, spawn_z) else 0.0)
	position = Vector3(spawn_x, gy, spawn_z)
	rotation = Vector3(0.0, vehicle_yaw, 0.0)
	_chassis_y = gy
	_update_suspension(0.016, 0.0, 0.0, 0.0, 0.0)

func _make_car_mat(col: Color, rough: float = 0.54, metal: float = 0.30) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = metal
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return mat

func _make_emissive_mat(albedo: Color, emit_col: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = 0.24
	mat.metallic = 0.08
	mat.emission_enabled = energy > 0.001
	mat.emission = emit_col
	mat.emission_energy_multiplier = energy
	return mat

func _build_visual_car() -> void:
	_chassis_pivot = Node3D.new()
	_chassis_pivot.name = "ChassisPivot"
	add_child(_chassis_pivot)

	# Muted weathered slate-blue rural hatchback/sedan palette (grounded survival realism)
	_body_mat = _make_car_mat(Color(0.24, 0.32, 0.36), 0.58, 0.32)
	_body_dark_mat = _make_car_mat(Color(0.18, 0.24, 0.28), 0.64, 0.26)
	_trim_mat = _make_car_mat(Color(0.12, 0.12, 0.13), 0.86, 0.10)
	_dirt_mat = _make_car_mat(Color(0.27, 0.23, 0.18), 0.96, 0.02)
	var rust_mat := _make_car_mat(Color(0.36, 0.21, 0.14), 0.92, 0.10)
	var scratch_mat := _make_car_mat(Color(0.46, 0.49, 0.50), 0.46, 0.55)
	var int_mat := _make_car_mat(Color(0.15, 0.14, 0.14), 0.94, 0.0)
	var seat_mat := _make_car_mat(Color(0.21, 0.19, 0.17), 0.96, 0.0)
	var chrome_mat := _make_car_mat(Color(0.62, 0.64, 0.66), 0.30, 0.78)
	var plate_mat := _make_car_mat(Color(0.76, 0.75, 0.69), 0.72, 0.06)
	var well_mat := _make_car_mat(Color(0.06, 0.06, 0.07), 0.98, 0.0)
	var rotor_mat := _make_car_mat(Color(0.42, 0.42, 0.44), 0.50, 0.68)
	var coil_mat := _make_car_mat(Color(0.28, 0.22, 0.16), 0.78, 0.32)

	_glass_mat = StandardMaterial3D.new()
	_glass_mat.albedo_color = Color(0.16, 0.23, 0.26, 0.52)
	_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_mat.roughness = 0.14
	_glass_mat.metallic = 0.34
	_glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_headlight_lens_mat = _make_emissive_mat(Color(0.80, 0.78, 0.70), Color(1.0, 0.90, 0.70), 0.0)
	_taillight_mat = _make_emissive_mat(Color(0.48, 0.09, 0.09), Color(0.98, 0.14, 0.08), 0.28)
	_center_brake_mat = _make_emissive_mat(Color(0.44, 0.08, 0.08), Color(1.0, 0.12, 0.08), 0.15)
	_reverse_mat = _make_emissive_mat(Color(0.72, 0.72, 0.70), Color(0.96, 0.97, 1.0), 0.0)
	_ind_left_mat = _make_emissive_mat(Color(0.62, 0.38, 0.09), Color(1.0, 0.64, 0.08), 0.0)
	_ind_right_mat = _make_emissive_mat(Color(0.62, 0.38, 0.09), Color(1.0, 0.64, 0.08), 0.0)
	_gauge_mat = _make_emissive_mat(Color(0.14, 0.18, 0.16), Color(0.42, 0.86, 0.58), 0.45)

	# --- Sculpted Lower Body Shell & Weathered Rockers --- (forward is -Z)
	_add_box(_chassis_pivot, Vector3(0.0, 0.64, 0.04), Vector3(1.80, 0.48, 4.30), _body_mat, true)
	# Lower tucked chassis floorpan
	_add_box(_chassis_pivot, Vector3(0.0, 0.36, 0.04), Vector3(1.54, 0.12, 3.84), well_mat, false)
	# Weathered lower splash/dirt bands + rust rocker sills
	for sx in [-0.91, 0.91]:
		_add_box(_chassis_pivot, Vector3(sx, 0.45, 0.04), Vector3(0.03, 0.18, 2.16), _dirt_mat, false)
		_add_box(_chassis_pivot, Vector3(sx * 0.985, 0.37, 0.04), Vector3(0.05, 0.09, 2.26), rust_mat, false)
		# Rubber side body molding strip
		_add_box(_chassis_pivot, Vector3(sx * 1.005, 0.66, 0.08), Vector3(0.03, 0.055, 2.24), _trim_mat, false)
		# Subtle weathered paint scratch streaks
		_add_box(_chassis_pivot, Vector3(sx * 1.002, 0.72, -0.34), Vector3(0.015, 0.018, 0.62), scratch_mat, false).rotation.x = deg_to_rad(4.0)
		_add_box(_chassis_pivot, Vector3(sx * 1.002, 0.58, 0.56), Vector3(0.015, 0.016, 0.48), scratch_mat, false).rotation.x = deg_to_rad(-3.0)
		# Door panel seam lines & recessed door handles (front & rear doors)
		_add_box(_chassis_pivot, Vector3(sx * 1.003, 0.72, 0.16), Vector3(0.012, 0.48, 0.018), _body_dark_mat, false)
		_add_box(_chassis_pivot, Vector3(sx * 1.003, 0.72, -0.78), Vector3(0.012, 0.44, 0.018), _body_dark_mat, false)
		_add_box(_chassis_pivot, Vector3(sx * 1.008, 0.78, -0.02), Vector3(0.038, 0.042, 0.17), _trim_mat, false)
		_add_box(_chassis_pivot, Vector3(sx * 1.008, 0.79, 0.88), Vector3(0.038, 0.042, 0.16), _trim_mat, false)

	# Raised wheel-arch flares & dark wheel-well housings (gives true sedan silhouette!)
	var arch_coords: Array[Vector2] = [
		Vector2(-0.88, -WHEELBASE_HALF), Vector2(0.88, -WHEELBASE_HALF),
		Vector2(-0.88,  WHEELBASE_HALF), Vector2(0.88,  WHEELBASE_HALF)
	]
	for ac in arch_coords:
		var side_sign: float = signf(ac.x)
		_add_box(_chassis_pivot, Vector3(ac.x + side_sign * 0.04, 0.68, ac.y), Vector3(0.11, 0.10, 0.86), _body_dark_mat, false)
		_add_box(_chassis_pivot, Vector3(ac.x + side_sign * 0.04, 0.52, ac.y - 0.42), Vector3(0.11, 0.28, 0.08), _dirt_mat, false)
		_add_box(_chassis_pivot, Vector3(ac.x + side_sign * 0.04, 0.52, ac.y + 0.42), Vector3(0.11, 0.28, 0.08), _dirt_mat, false)
		_add_box(_chassis_pivot, Vector3(ac.x - side_sign * 0.10, 0.48, ac.y), Vector3(0.24, 0.40, 0.76), well_mat, false)

	# Fuel filler cap (rear-right quarter)
	_add_box(_chassis_pivot, Vector3(0.905, 0.80, 1.56), Vector3(0.02, 0.13, 0.15), _body_dark_mat, false)

	# --- Sculpted Front Fascia ---
	_add_box(_chassis_pivot, Vector3(0.0, 0.88, -1.46), Vector3(1.68, 0.12, 1.38), _body_mat, true).rotation.x = deg_to_rad(5.5)
	_add_box(_chassis_pivot, Vector3(0.0, 0.94, -1.42), Vector3(0.96, 0.055, 1.18), _body_dark_mat, false).rotation.x = deg_to_rad(5.5)
	# Front bumper + lower intake valence + skid lip
	_add_box(_chassis_pivot, Vector3(0.0, 0.43, -2.18), Vector3(1.86, 0.24, 0.24), _trim_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.31, -2.14), Vector3(1.74, 0.07, 0.18), _dirt_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.40, -2.29), Vector3(0.94, 0.11, 0.04), well_mat, false)
	# Multi-slat grille + chrome bar
	_add_box(_chassis_pivot, Vector3(0.0, 0.68, -2.16), Vector3(0.96, 0.22, 0.06), well_mat, false)
	for gy in [0.63, 0.68, 0.73]:
		_add_box(_chassis_pivot, Vector3(0.0, gy, -2.195), Vector3(0.92, 0.022, 0.03), chrome_mat, false)
	# Front license plate
	_add_box(_chassis_pivot, Vector3(0.0, 0.44, -2.31), Vector3(0.46, 0.12, 0.025), plate_mat, false)
	# Chrome headlight housings, lenses & corner amber turn indicators + lower fog lamps
	for sx in [-1.0, 1.0]:
		var ind_mat: StandardMaterial3D = _ind_left_mat if sx < 0.0 else _ind_right_mat
		_add_box(_chassis_pivot, Vector3(sx * 0.62, 0.68, -2.16), Vector3(0.32, 0.17, 0.05), chrome_mat, false)
		_add_box(_chassis_pivot, Vector3(sx * 0.60, 0.68, -2.19), Vector3(0.24, 0.13, 0.03), _headlight_lens_mat, false)
		_add_box(_chassis_pivot, Vector3(sx * 0.77, 0.68, -2.17), Vector3(0.09, 0.12, 0.06), ind_mat, false)
		_add_box(_chassis_pivot, Vector3(sx * 0.66, 0.43, -2.28), Vector3(0.14, 0.08, 0.04), _headlight_lens_mat, false)

	# --- Rear Design: Trunk Deck, Lip Spoiler, Tail/Brake/Reverse/Indicator Cluster, Exhaust ---
	_add_box(_chassis_pivot, Vector3(0.0, 0.90, 1.66), Vector3(1.66, 0.12, 0.98), _body_mat, false).rotation.x = deg_to_rad(-2.0)
	_add_box(_chassis_pivot, Vector3(0.0, 0.98, 2.09), Vector3(1.60, 0.055, 0.14), _body_dark_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.44, 2.22), Vector3(1.86, 0.26, 0.24), _trim_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.32, 2.18), Vector3(1.74, 0.07, 0.18), _dirt_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.64, 2.20), Vector3(0.46, 0.12, 0.025), plate_mat, false)
	# Rear taillight cluster (outer red brake, inner white reverse, corner amber indicator)
	for sx in [-1.0, 1.0]:
		var r_ind_mat: StandardMaterial3D = _ind_left_mat if sx < 0.0 else _ind_right_mat
		_add_box(_chassis_pivot, Vector3(sx * 0.66, 0.72, 2.20), Vector3(0.38, 0.15, 0.05), _trim_mat, false)
		_add_box(_chassis_pivot, Vector3(sx * 0.62, 0.73, 2.225), Vector3(0.20, 0.10, 0.03), _taillight_mat, false)
		_add_box(_chassis_pivot, Vector3(sx * 0.50, 0.68, 2.225), Vector3(0.10, 0.06, 0.03), _reverse_mat, false)
		_add_box(_chassis_pivot, Vector3(sx * 0.79, 0.72, 2.22), Vector3(0.09, 0.11, 0.045), r_ind_mat, false)
	# High-mount 3rd center brake light bar
	_add_box(_chassis_pivot, Vector3(0.0, 1.38, 1.24), Vector3(0.42, 0.045, 0.04), _center_brake_mat, false)
	# Exhaust pipe (rear right under bumper)
	var exh := MeshInstance3D.new()
	var ecm := CylinderMesh.new()
	ecm.top_radius = 0.042; ecm.bottom_radius = 0.048; ecm.height = 0.28; ecm.radial_segments = 8
	exh.mesh = ecm
	exh.rotation.x = PI * 0.5
	exh.position = Vector3(0.56, 0.30, 2.30)
	exh.material_override = rust_mat
	exh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_chassis_pivot.add_child(exh)
	_mesh_count += 1

	# --- Cabin Roof, Rack, Antenna, Pillars & Mirrors ---
	_add_box(_chassis_pivot, Vector3(0.0, 1.46, 0.18), Vector3(1.48, 0.08, 2.02), _body_mat, true)
	# Subtle steel roof crossbars (grounded survival utility touch)
	for rz in [-0.40, 0.68]:
		_add_box(_chassis_pivot, Vector3(0.0, 1.54, rz), Vector3(1.24, 0.03, 0.06), _trim_mat, false)
	for sx in [-0.58, 0.58]:
		_add_box(_chassis_pivot, Vector3(sx, 1.515, 0.14), Vector3(0.045, 0.04, 1.34), _trim_mat, false)
	# Rear roof radio antenna
	var ant := _add_box(_chassis_pivot, Vector3(0.0, 1.68, 1.06), Vector3(0.014, 0.38, 0.014), _trim_mat, false)
	ant.rotation.x = deg_to_rad(-24.0)

	for sx in [-0.73, 0.73]:
		_add_box(_chassis_pivot, Vector3(sx, 1.16, -0.78), Vector3(0.085, 0.66, 0.095), _body_dark_mat, false).rotation.x = deg_to_rad(29.0)
		_add_box(_chassis_pivot, Vector3(sx, 1.18, 0.16), Vector3(0.075, 0.58, 0.095), _trim_mat, false)
		_add_box(_chassis_pivot, Vector3(sx, 1.16, 1.12), Vector3(0.10, 0.64, 0.17), _body_dark_mat, false).rotation.x = deg_to_rad(-25.0)
		# Wing mirrors with reflective glass face
		_add_box(_chassis_pivot, Vector3(sx * 1.35, 0.96, -0.68), Vector3(0.21, 0.115, 0.12), _body_dark_mat, false)
		_add_box(_chassis_pivot, Vector3(sx * 1.36, 0.96, -0.625), Vector3(0.17, 0.085, 0.018), chrome_mat, false)

	# Windshield wipers
	_add_box(_chassis_pivot, Vector3(-0.24, 0.93, -1.04), Vector3(0.46, 0.02, 0.02), _trim_mat, false).rotation.z = deg_to_rad(-8.0)
	_add_box(_chassis_pivot, Vector3( 0.28, 0.93, -1.04), Vector3(0.44, 0.02, 0.02), _trim_mat, false).rotation.z = deg_to_rad(-6.0)

	# Semi-transparent tinted glass
	_add_box(_chassis_pivot, Vector3(0.0, 1.17, -0.82), Vector3(1.40, 0.58, 0.035), _glass_mat, false).rotation.x = deg_to_rad(29.0)
	_add_box(_chassis_pivot, Vector3(0.0, 1.17,  1.15), Vector3(1.40, 0.55, 0.035), _glass_mat, false).rotation.x = deg_to_rad(-25.0)
	_add_box(_chassis_pivot, Vector3(-0.76, 1.18, 0.18), Vector3(0.028, 0.44, 1.72), _glass_mat, false)
	_add_box(_chassis_pivot, Vector3( 0.76, 1.18, 0.18), Vector3(0.028, 0.44, 1.72), _glass_mat, false)

	# --- Detailed Cabin Interior ---
	_add_box(_chassis_pivot, Vector3(0.0, 0.81, -0.62), Vector3(1.48, 0.24, 0.38), int_mat, false)
	# Instrument cluster cowl + subtle backlit gauge strip
	_add_box(_chassis_pivot, Vector3(-0.39, 0.95, -0.58), Vector3(0.36, 0.10, 0.22), _trim_mat, false)
	_add_box(_chassis_pivot, Vector3(-0.39, 0.92, -0.475), Vector3(0.28, 0.05, 0.02), _gauge_mat, false)
	# Rearview mirror
	_add_box(_chassis_pivot, Vector3(0.0, 1.34, -0.56), Vector3(0.22, 0.06, 0.04), _trim_mat, false)
	# Center console, gear shifter & handbrake
	_add_box(_chassis_pivot, Vector3(0.0, 0.52, -0.08), Vector3(0.22, 0.22, 0.94), _trim_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.71, -0.26), Vector3(0.03, 0.20, 0.03), chrome_mat, false).rotation.x = deg_to_rad(8.0)
	_add_box(_chassis_pivot, Vector3(0.0, 0.81, -0.25), Vector3(0.065, 0.06, 0.065), int_mat, false)
	_add_box(_chassis_pivot, Vector3(0.04, 0.65, 0.04), Vector3(0.03, 0.04, 0.24), int_mat, false).rotation.x = deg_to_rad(18.0)
	# Contoured front seats + backrests + headrests + rear bench
	for sx in [-0.39, 0.39]:
		_add_box(_chassis_pivot, Vector3(sx, 0.56, 0.06), Vector3(0.46, 0.14, 0.48), seat_mat, false)
		_add_box(_chassis_pivot, Vector3(sx, 0.88, 0.28), Vector3(0.44, 0.54, 0.12), seat_mat, false).rotation.x = deg_to_rad(-12.0)
		_add_box(_chassis_pivot, Vector3(sx, 1.21, 0.34), Vector3(0.24, 0.14, 0.10), int_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.56, 0.88), Vector3(1.36, 0.14, 0.44), seat_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.88, 1.06), Vector3(1.34, 0.48, 0.12), seat_mat, false).rotation.x = deg_to_rad(-10.0)

	# Steering column + 3-spoke steering wheel
	_add_box(_chassis_pivot, Vector3(-0.39, 0.85, -0.46), Vector3(0.08, 0.08, 0.24), int_mat, false).rotation.x = deg_to_rad(-22.0)
	_steering_wheel = Node3D.new()
	_steering_wheel.position = Vector3(-0.39, 0.90, -0.34)
	_steering_wheel.rotation.x = deg_to_rad(-22.0)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.145
	torus.outer_radius = 0.175
	torus.rings = 14
	torus.ring_segments = 8
	var sw_mesh := MeshInstance3D.new()
	sw_mesh.mesh = torus
	sw_mesh.rotation.x = PI * 0.5
	sw_mesh.material_override = _trim_mat
	sw_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_steering_wheel.add_child(sw_mesh)
	_add_box(_steering_wheel, Vector3.ZERO, Vector3(0.30, 0.035, 0.035), _trim_mat, false)
	_add_box(_steering_wheel, Vector3(0.0, -0.075, 0.0), Vector3(0.04, 0.14, 0.03), chrome_mat, false)
	_chassis_pivot.add_child(_steering_wheel)

	# --- Headlight SpotLights + Soft Warm Halo Discs ---
	_headlight_l = _make_headlight(Vector3(-0.60, 0.68, -2.28))
	_headlight_r = _make_headlight(Vector3( 0.60, 0.68, -2.28))
	_chassis_pivot.add_child(_headlight_l)
	_chassis_pivot.add_child(_headlight_r)

	var halo_mat := StandardMaterial3D.new()
	halo_mat.albedo_color = Color(1.0, 0.92, 0.72, 0.24)
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var hmesh := QuadMesh.new()
	hmesh.size = Vector2(0.54, 0.34)
	_headlight_halo_l = MeshInstance3D.new()
	_headlight_halo_l.mesh = hmesh; _headlight_halo_l.material_override = halo_mat
	_headlight_halo_l.position = Vector3(-0.60, 0.68, -2.24); _headlight_halo_l.visible = false
	_chassis_pivot.add_child(_headlight_halo_l)
	_headlight_halo_r = MeshInstance3D.new()
	_headlight_halo_r.mesh = hmesh; _headlight_halo_r.material_override = halo_mat
	_headlight_halo_r.position = Vector3( 0.60, 0.68, -2.24); _headlight_halo_r.visible = false
	_chassis_pivot.add_child(_headlight_halo_r)

	# --- 4 Articulated Wheels: Thick Tire + 5-Spoke Alloy Rim + Brake Rotor + Coil Strut ---
	_tire_mat = _make_car_mat(Color(0.085, 0.085, 0.092), 0.94, 0.04)
	var wheel_coords: Array[Vector3] = [
		Vector3(-TRACK_HALF, WHEEL_RADIUS, -WHEELBASE_HALF),
		Vector3( TRACK_HALF, WHEEL_RADIUS, -WHEELBASE_HALF),
		Vector3(-TRACK_HALF, WHEEL_RADIUS,  WHEELBASE_HALF),
		Vector3( TRACK_HALF, WHEEL_RADIUS,  WHEELBASE_HALF)
	]
	for wc in wheel_coords:
		# Subtle visible suspension strut tucked inside wheel arch
		var strut := Node3D.new()
		strut.position = Vector3(wc.x * 0.84, 0.56, wc.z)
		var coil := MeshInstance3D.new()
		var ccm := CylinderMesh.new()
		ccm.top_radius = 0.05; ccm.bottom_radius = 0.05; ccm.height = 0.32; ccm.radial_segments = 6
		coil.mesh = ccm; coil.material_override = coil_mat
		coil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		strut.add_child(coil)
		add_child(strut)
		_strut_nodes.append(strut)

		var pivot := Node3D.new()
		pivot.position = wc
		add_child(pivot)
		_wheel_pivots.append(pivot)

		var spin_node := Node3D.new()
		pivot.add_child(spin_node)
		_wheel_spin_nodes.append(spin_node)

		var tire := MeshInstance3D.new()
		var tcm := CylinderMesh.new()
		tcm.top_radius = WHEEL_RADIUS; tcm.bottom_radius = WHEEL_RADIUS
		tcm.height = WHEEL_WIDTH; tcm.radial_segments = 16
		tire.mesh = tcm
		tire.rotation.z = PI * 0.5
		tire.material_override = _tire_mat
		tire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spin_node.add_child(tire)
		_mesh_count += 1

		# Brake rotor disc slightly inset behind rim spokes
		var rotor := MeshInstance3D.new()
		var rtm := CylinderMesh.new()
		rtm.top_radius = WHEEL_RADIUS * 0.44; rtm.bottom_radius = WHEEL_RADIUS * 0.44
		rtm.height = WHEEL_WIDTH * 0.65; rtm.radial_segments = 10
		rotor.mesh = rtm; rotor.rotation.z = PI * 0.5
		rotor.material_override = rotor_mat
		rotor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spin_node.add_child(rotor)
		_mesh_count += 1

		# Outer alloy rim barrel + center hub cap + 5 readable spokes
		var rim_ring := MeshInstance3D.new()
		var rcm := CylinderMesh.new()
		rcm.top_radius = WHEEL_RADIUS * 0.62; rcm.bottom_radius = WHEEL_RADIUS * 0.62
		rcm.height = WHEEL_WIDTH + 0.015; rcm.radial_segments = 12
		rim_ring.mesh = rcm; rim_ring.rotation.z = PI * 0.5
		rim_ring.material_override = _trim_mat
		rim_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spin_node.add_child(rim_ring)
		_mesh_count += 1

		var hub := MeshInstance3D.new()
		var hcm := CylinderMesh.new()
		hcm.top_radius = WHEEL_RADIUS * 0.19; hcm.bottom_radius = WHEEL_RADIUS * 0.19
		hcm.height = WHEEL_WIDTH + 0.04; hcm.radial_segments = 8
		hub.mesh = hcm; hub.rotation.z = PI * 0.5
		hub.material_override = chrome_mat
		hub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spin_node.add_child(hub)
		_mesh_count += 1

		for sp_i in range(5):
			var sp_a: float = float(sp_i) * TAU / 5.0
			var spoke := _add_box(spin_node, Vector3(0.0, cos(sp_a) * 0.11, sin(sp_a) * 0.11), Vector3(WHEEL_WIDTH + 0.032, 0.045, 0.18), chrome_mat, false)
			spoke.rotation.x = -sp_a + PI * 0.5

func _build_effects() -> void:
	var dust_mat := StandardMaterial3D.new()
	dust_mat.albedo_color = Color(0.62, 0.55, 0.44, 0.34)
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dust_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var dust_quad := QuadMesh.new()
	dust_quad.size = Vector2(0.75, 0.75)

	_dust_left = _make_dust_emitter(Vector3(-TRACK_HALF, 0.18, WHEELBASE_HALF + 0.25), dust_quad, dust_mat, 16)
	_dust_right = _make_dust_emitter(Vector3(TRACK_HALF, 0.18, WHEELBASE_HALF + 0.25), dust_quad, dust_mat, 16)
	add_child(_dust_left)
	add_child(_dust_right)

	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.albedo_color = Color(0.78, 0.78, 0.76, 0.26)
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smoke_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var smoke_quad := QuadMesh.new()
	smoke_quad.size = Vector2(0.68, 0.68)

	_brake_smoke = _make_dust_emitter(Vector3(0.0, 0.16, WHEELBASE_HALF + 0.20), smoke_quad, smoke_mat, 14)
	_brake_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_brake_smoke.emission_box_extents = Vector3(0.85, 0.05, 0.08)
	_brake_smoke.lifetime = 0.58
	add_child(_brake_smoke)

func _make_dust_emitter(pos: Vector3, mesh: Mesh, mat: Material, amount: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = 0.78
	p.randomness = 0.45
	p.local_coords = false
	p.emitting = false
	p.mesh = mesh
	p.material_override = mat
	p.direction = Vector3(0.0, 0.45, 1.0)
	p.spread = 32.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.4
	p.gravity = Vector3(0.0, 0.35, 0.0)
	p.scale_amount_min = 0.55
	p.scale_amount_max = 1.65
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

func _make_headlight(pos: Vector3) -> SpotLight3D:
	var sl := SpotLight3D.new()
	sl.position = pos
	sl.light_color = Color(1.0, 0.91, 0.72)
	sl.light_energy = 3.8
	sl.spot_range = 28.0
	sl.spot_angle = 38.0
	sl.shadow_enabled = false
	sl.visible = false
	return sl

func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, cast_shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_mesh_count += 1
	return mi

func _setup_audio() -> void:
	var eng_path := "res://assets/audio/car_engine_loop.wav"
	if ResourceLoader.exists(eng_path):
		var s := ResourceLoader.load(eng_path)
		if s is AudioStreamWAV:
			(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
			(s as AudioStreamWAV).loop_end = 22050
		_engine_audio = AudioStreamPlayer3D.new()
		_engine_audio.stream = s
		_engine_audio.unit_size = 8.0
		_engine_audio.max_distance = 45.0
		_engine_audio.volume_db = -14.0
		add_child(_engine_audio)

	var tire_path := "res://assets/audio/car_tire_loop.wav"
	if ResourceLoader.exists(tire_path):
		var ts := ResourceLoader.load(tire_path)
		if ts is AudioStreamWAV:
			(ts as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
			(ts as AudioStreamWAV).loop_end = 22050
		_tire_audio = AudioStreamPlayer3D.new()
		_tire_audio.stream = ts
		_tire_audio.unit_size = 6.0
		_tire_audio.max_distance = 32.0
		_tire_audio.volume_db = -28.0
		add_child(_tire_audio)

func set_occupied(occupied: bool) -> void:
	is_occupied = occupied
	if not occupied:
		_throttle_smooth = 0.0
		_brake_smooth = 0.0
		_reverse_smooth = 0.0
		if _dust_left != null: _dust_left.emitting = false
		if _dust_right != null: _dust_right.emitting = false
		if _brake_smoke != null: _brake_smoke.emitting = false
	if _engine_audio != null:
		if occupied:
			if not _engine_audio.playing:
				_engine_audio.play()
		else:
			_engine_audio.stop()
	if _tire_audio != null and not occupied:
		_tire_audio.stop()

func set_effects_enabled(enabled: bool) -> void:
	fx_enabled = enabled
	if not enabled:
		if _dust_left != null: _dust_left.emitting = false
		if _dust_right != null: _dust_right.emitting = false
		if _brake_smoke != null: _brake_smoke.emitting = false
	_update_headlight_visuals(true)

func set_indicator(mode: int) -> int:
	indicator_mode = 0 if indicator_mode == mode else mode
	_indicator_timer = 0.0
	_indicator_blink_on = indicator_mode != 0
	_apply_indicator_mats()
	return indicator_mode

func _apply_indicator_mats() -> void:
	var l_on: bool = _indicator_blink_on and indicator_mode == -1
	var r_on: bool = _indicator_blink_on and indicator_mode == 1
	if _ind_left_mat != null:
		_ind_left_mat.emission_enabled = l_on
		_ind_left_mat.emission_energy_multiplier = 2.8 if l_on else 0.0
	if _ind_right_mat != null:
		_ind_right_mat.emission_enabled = r_on
		_ind_right_mat.emission_energy_multiplier = 2.8 if r_on else 0.0

func set_day_factor(day_f: float) -> void:
	_night_factor = clampf(1.0 - day_f, 0.0, 1.0)
	if _headlight_l != null:
		var e: float = lerpf(2.8, 5.4, _night_factor)
		_headlight_l.light_energy = e
		_headlight_r.light_energy = e
	if _gauge_mat != null:
		_gauge_mat.emission_energy_multiplier = lerpf(0.25, 1.4, _night_factor) if is_occupied else 0.08

func toggle_headlights(allow_spotlights: bool) -> bool:
	headlights_on = not headlights_on
	_update_headlight_visuals(allow_spotlights)
	return headlights_on

func apply_quality_lights(allow_spotlights: bool) -> void:
	_update_headlight_visuals(allow_spotlights)

func _update_headlight_visuals(allow_spotlights: bool) -> void:
	if _headlight_lens_mat != null:
		_headlight_lens_mat.emission_enabled = headlights_on
		_headlight_lens_mat.emission_energy_multiplier = lerpf(2.2, 3.6, _night_factor) if headlights_on else 0.0
	var show_spots: bool = headlights_on and allow_spotlights
	if _headlight_l != null: _headlight_l.visible = show_spots
	if _headlight_r != null: _headlight_r.visible = show_spots
	var show_halo: bool = headlights_on and fx_enabled
	if _headlight_halo_l != null: _headlight_halo_l.visible = show_halo
	if _headlight_halo_r != null: _headlight_halo_r.visible = show_halo

func apply_weather(wetness: float, rain_intensity: float) -> void:
	_wetness = clampf(wetness, 0.0, 1.0)
	_rain_intensity = clampf(rain_intensity, 0.0, 1.0)
	if _body_mat != null:
		var d: float = lerpf(1.0, 0.75, _wetness)
		_body_mat.albedo_color = Color(0.24 * d, 0.32 * d, 0.36 * d)
		_body_mat.roughness = lerpf(0.58, 0.14, _wetness)
		_body_mat.metallic = lerpf(0.32, 0.44, _wetness)
	if _body_dark_mat != null:
		_body_dark_mat.roughness = lerpf(0.64, 0.18, _wetness)
	if _trim_mat != null:
		_trim_mat.roughness = lerpf(0.86, 0.30, _wetness)
	if _dirt_mat != null:
		_dirt_mat.albedo_color = Color(0.27, 0.23, 0.18).lerp(Color(0.16, 0.13, 0.10), _wetness)
		_dirt_mat.roughness = lerpf(0.96, 0.56, _wetness)
	if _tire_mat != null:
		_tire_mat.roughness = lerpf(0.94, 0.40, _wetness)
	if _glass_mat != null:
		_glass_mat.roughness = lerpf(0.14, 0.04, _wetness)

func get_driver_seat_world_transform() -> Transform3D:
	return _chassis_pivot.global_transform * Transform3D(Basis.IDENTITY, DRIVER_SEAT_LOCAL)

func get_exit_position() -> Vector3:
	var offsets: Array[Vector3] = [
		Vector3(-1.58, 0.0, 0.0),
		Vector3( 1.58, 0.0, 0.0),
		Vector3( 0.0, 0.0, 2.88),
		Vector3( 0.0, 0.0, -2.88)
	]
	var extra_cols: Array = sector_manager.get_nearby_colliders(position.x, position.z, 10.0) if sector_manager != null else []
	for off in offsets:
		var wp: Vector3 = global_transform * off
		if not layout.is_point_blocked(Vector2(wp.x, wp.z), 0.44, extra_cols):
			return Vector3(wp.x, WorldLayout.sample_support_height(wp.x, wp.z), wp.z)
	var fallback: Vector3 = global_transform * Vector3(-1.58, 0.0, 0.0)
	return Vector3(fallback.x, WorldLayout.sample_support_height(fallback.x, fallback.z), fallback.z)

func recover_to_nearest_road() -> String:
	var info: Dictionary = WorldLayout.find_nearest_road_point(Vector2(position.x, position.z))
	var pt: Vector2 = info["pos"]
	vehicle_yaw = float(info["yaw"])
	velocity_xz = Vector2.ZERO
	signed_speed = 0.0
	var gy: float = WorldLayout.sample_support_height(pt.x, pt.y) + (0.04 if WorldLayout.is_on_paved_road(pt.x, pt.y) else 0.0)
	position = Vector3(pt.x, gy, pt.y)
	rotation = Vector3(0.0, vehicle_yaw, 0.0)
	_chassis_y = gy
	return "Vehicle recovered to nearest road (%.0f m)" % float(info["dist"])

func get_speed_kmh() -> float:
	return absf(signed_speed) * 3.6

func get_gear_label() -> String:
	if signed_speed < -0.35:
		return "R"
	if absf(signed_speed) <= 0.35:
		return "N"
	var kmh: float = absf(signed_speed) * 3.6
	if kmh < 18.0: return "1"
	if kmh < 35.0: return "2"
	if kmh < 53.0: return "3"
	return "4"

func get_rpm_ratio() -> float:
	var kmh: float = absf(signed_speed) * 3.6
	if signed_speed < -0.35:
		return clampf(kmh / 24.0, 0.22, 0.92)
	var band: float = fmod(kmh, 18.0) / 18.0
	return clampf(0.18 + band * 0.65 + (0.12 if kmh > 50.0 else 0.0), 0.18, 0.96)

func step_physics(delta: float, throttle: float, brake: float, reverse_in: float, steer_input: float) -> void:
	if layout == null:
		return
	var dt: float = minf(delta, 0.06)
	_last_hit_cooldown = maxf(0.0, _last_hit_cooldown - dt)
	_engine_vib_t += dt

	# Blink active turn indicator (~1.6 Hz)
	if indicator_mode != 0:
		_indicator_timer += dt
		if _indicator_timer >= 0.38:
			_indicator_timer = 0.0
			_indicator_blink_on = not _indicator_blink_on
			_apply_indicator_mats()

	# Smooth pedal ramps for grounded acceleration & braking weight transfer
	_throttle_smooth = lerpf(_throttle_smooth, throttle, minf(1.0, dt * 8.0))
	_brake_smooth = lerpf(_brake_smooth, brake, minf(1.0, dt * 11.5))
	_reverse_smooth = lerpf(_reverse_smooth, reverse_in, minf(1.0, dt * 8.0))

	surface_type = WorldLayout.sample_surface_type(position.x, position.z)
	var max_spd: float = MAX_SPEED_GRASS
	var grip: float = 4.2
	var drag: float = 0.48
	if surface_type == "asphalt":
		max_spd = MAX_SPEED_ASPHALT
		grip = 8.4
		drag = 0.20
	elif surface_type == "gravel":
		max_spd = MAX_SPEED_GRAVEL
		grip = 5.6
		drag = 0.34
	elif surface_type == "water":
		max_spd = 6.5
		grip = 2.9
		drag = 1.65

	var wet_grip_mul: float = lerpf(1.0, 0.86 if surface_type == "asphalt" else 0.88, _wetness)
	grip *= wet_grip_mul
	var eff_brake_rate: float = BRAKE_RATE * lerpf(1.0, 0.90, _wetness)

	var fwd := Vector2(-sin(vehicle_yaw), -cos(vehicle_yaw))
	var right := Vector2(cos(vehicle_yaw), -sin(vehicle_yaw))
	var fwd_v: float = velocity_xz.dot(fwd)
	var lat_v: float = velocity_xz.dot(right)

	# Speed-dependent steering + gentle self-centering when released
	var spd_ratio: float = clampf(absf(fwd_v) / MAX_SPEED_ASPHALT, 0.0, 1.0)
	var max_steer: float = lerpf(STEER_LOW_RAD, STEER_HIGH_RAD, pow(spd_ratio, 0.82))
	var target_steer: float = steer_input * max_steer
	var steer_rate: float = 8.2 if absf(steer_input) > 0.05 else (9.6 + spd_ratio * 3.0)
	steer_angle = lerpf(steer_angle, target_steer, minf(1.0, dt * steer_rate))

	var h_front: float = WorldLayout.sample_support_height(position.x + fwd.x * 1.4, position.z + fwd.y * 1.4)
	var h_back: float = WorldLayout.sample_support_height(position.x - fwd.x * 1.4, position.z - fwd.y * 1.4)
	var slope_accel: float = clampf((h_back - h_front) / 2.8, -0.35, 0.35) * 9.8 * 0.55

	var accel: float = slope_accel
	if _throttle_smooth > 0.01 and is_occupied:
		var torque_fade: float = clampf(1.0 - maxf(0.0, fwd_v) / max_spd, 0.0, 1.0)
		accel += ACCEL_RATE * _throttle_smooth * (0.38 + 0.62 * torque_fade)
	if _reverse_smooth > 0.01 and is_occupied:
		if fwd_v > 0.8:
			accel -= eff_brake_rate * _reverse_smooth
		else:
			var rev_fade: float = clampf(1.0 - maxf(0.0, -fwd_v) / MAX_REVERSE_SPEED, 0.0, 1.0)
			accel -= REVERSE_ACCEL * _reverse_smooth * (0.45 + 0.55 * rev_fade)
	if _brake_smooth > 0.01 and is_occupied:
		if absf(fwd_v) > 0.15:
			accel -= signf(fwd_v) * eff_brake_rate * _brake_smooth
		else:
			fwd_v = 0.0

	fwd_v += accel * dt
	var roll_drag: float = drag + (0.62 if (throttle < 0.01 and reverse_in < 0.01) else 0.0)
	if not is_occupied:
		roll_drag = 3.5
	fwd_v -= fwd_v * minf(1.0, roll_drag * dt)
	if absf(fwd_v) < 0.06 and throttle < 0.01 and reverse_in < 0.01:
		fwd_v = 0.0
	fwd_v = clampf(fwd_v, -MAX_REVERSE_SPEED, max_spd)

	var yaw_rate: float = (fwd_v / (WHEELBASE_HALF * 2.0)) * tan(steer_angle)
	var yaw_blend: float = clampf(absf(fwd_v) / 1.35, 0.0, 1.0)
	vehicle_yaw += yaw_rate * yaw_blend * dt

	lat_v -= lat_v * minf(1.0, grip * dt)

	var new_fwd := Vector2(-sin(vehicle_yaw), -cos(vehicle_yaw))
	var new_right := Vector2(cos(vehicle_yaw), -sin(vehicle_yaw))
	velocity_xz = new_fwd * fwd_v + new_right * lat_v

	var next_xz := Vector2(position.x, position.z) + velocity_xz * dt
	preload_hold = false
	if sector_manager != null and not sector_manager.is_position_drivable_ready(next_xz.x, next_xz.y):
		preload_hold = true
		velocity_xz *= maxf(0.0, 1.0 - dt * 8.0)
		next_xz = Vector2(position.x, position.z)
		signed_speed = velocity_xz.dot(new_fwd)
	var extra_cols: Array = sector_manager.get_nearby_colliders(next_xz.x, next_xz.y, 18.0) if sector_manager != null else []
	var col: Dictionary = layout.resolve_vehicle_collision(next_xz, vehicle_yaw, velocity_xz, extra_cols)
	var resolved_xz: Vector2 = col["pos"]
	velocity_xz = col["vel"]
	signed_speed = velocity_xz.dot(new_fwd)

	position.x = resolved_xz.x
	position.z = resolved_xz.y
	rotation.y = vehicle_yaw

	wheel_spin += (signed_speed * dt) / WHEEL_RADIUS
	_steering_wheel.rotation.z = -steer_angle * 4.4

	# Brake lights, high-mount 3rd brake light & white reverse lights
	var braking_on: bool = is_occupied and (brake > 0.05 or (reverse_in > 0.05 and signed_speed > 0.25))
	var reversing_on: bool = is_occupied and (signed_speed < -0.25 or (reverse_in > 0.05 and signed_speed <= 0.25))
	_taillight_mat.emission_energy_multiplier = 3.2 if braking_on else (1.1 if headlights_on else 0.26)
	_center_brake_mat.emission_enabled = braking_on
	_center_brake_mat.emission_energy_multiplier = 3.0 if braking_on else 0.0
	_reverse_mat.emission_enabled = reversing_on
	_reverse_mat.emission_energy_multiplier = 2.6 if reversing_on else 0.0

	# Subtle mobile-friendly tire dust & braking smoke
	_update_particles(braking_on)
	_update_suspension(dt, accel, lat_v, steer_angle, throttle)
	_update_audio(throttle, reverse_in)

func _update_particles(braking_on: bool) -> void:
	if not fx_enabled or not is_occupied:
		if _dust_left != null: _dust_left.emitting = false
		if _dust_right != null: _dust_right.emitting = false
		if _brake_smoke != null: _brake_smoke.emitting = false
		return
	var spd_abs: float = absf(signed_speed)
	var dry_dirt: bool = (surface_type == "gravel" or surface_type == "grass") and _rain_intensity < 0.35
	var emit_dust: bool = dry_dirt and spd_abs > 3.2
	if _dust_left != null:
		_dust_left.emitting = emit_dust
		_dust_left.initial_velocity_max = lerpf(1.1, 3.2, clampf(spd_abs / 15.0, 0.0, 1.0))
	if _dust_right != null:
		_dust_right.emitting = emit_dust
		_dust_right.initial_velocity_max = lerpf(1.1, 3.2, clampf(spd_abs / 15.0, 0.0, 1.0))
	if _brake_smoke != null:
		_brake_smoke.emitting = braking_on and spd_abs > 4.2 and _wetness < 0.7

func _update_suspension(dt: float, long_accel: float, lat_v: float, steer: float, throttle: float) -> void:
	if _chassis_pivot == null or _wheel_pivots.size() < 4:
		return
	var wheel_local: Array[Vector2] = [
		Vector2(-TRACK_HALF, -WHEELBASE_HALF),
		Vector2( TRACK_HALF, -WHEELBASE_HALF),
		Vector2(-TRACK_HALF,  WHEELBASE_HALF),
		Vector2( TRACK_HALF,  WHEELBASE_HALF)
	]
	var hs: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var avg_h: float = 0.0
	for i in range(4):
		var wl: Vector2 = wheel_local[i]
		var wp: Vector3 = global_transform * Vector3(wl.x, 0.0, wl.y)
		var road_bump: float = 0.04 if WorldLayout.is_on_paved_road(wp.x, wp.z) else 0.0
		hs[i] = WorldLayout.sample_support_height(wp.x, wp.z) + road_bump
		avg_h += hs[i]
	avg_h *= 0.25
	position.y = lerpf(position.y, avg_h, minf(1.0, dt * 15.0))
	_chassis_y = position.y

	var front_h: float = (hs[0] + hs[1]) * 0.5
	var rear_h: float = (hs[2] + hs[3]) * 0.5
	var left_h: float = (hs[0] + hs[2]) * 0.5
	var right_h: float = (hs[1] + hs[3]) * 0.5
	var terrain_pitch: float = atan2(front_h - rear_h, WHEELBASE_HALF * 2.0)
	var terrain_roll: float = atan2(right_h - left_h, TRACK_HALF * 2.0)
	var dyn_pitch: float = clampf(-long_accel * 0.0052, -0.06, 0.06)
	var dyn_roll: float = clampf((steer * signed_speed * 0.011) - lat_v * 0.007, -0.068, 0.068)
	_chassis_pitch = lerpf(_chassis_pitch, clampf(terrain_pitch + dyn_pitch, deg_to_rad(-14.0), deg_to_rad(14.0)), minf(1.0, dt * 9.5))
	_chassis_roll = lerpf(_chassis_roll, clampf(terrain_roll + dyn_roll, deg_to_rad(-10.0), deg_to_rad(10.0)), minf(1.0, dt * 9.5))

	# Subtle realistic engine idle/load micro-vibration (never bounces or jitters)
	var vib_amp: float = (0.0022 + 0.0018 * throttle) if (is_occupied and fx_enabled) else 0.0
	_chassis_pivot.position.y = sin(_engine_vib_t * 58.0) * vib_amp
	_chassis_pivot.rotation = Vector3(_chassis_pitch, 0.0, _chassis_roll)

	for i in range(4):
		var target_y: float = clampf((hs[i] - position.y) + WHEEL_RADIUS, WHEEL_RADIUS - 0.14, WHEEL_RADIUS + 0.15)
		_susp_offsets[i] = lerpf(_susp_offsets[i], target_y, minf(1.0, dt * 16.0))
		_wheel_pivots[i].position.y = _susp_offsets[i]
		_wheel_pivots[i].rotation.y = steer if i < 2 else 0.0
		_wheel_spin_nodes[i].rotation.x = wheel_spin
		if i < _strut_nodes.size():
			_strut_nodes[i].position.y = (_susp_offsets[i] + 0.68) * 0.5

func _update_audio(throttle: float, reverse_in: float) -> void:
	if _engine_audio != null and is_occupied:
		var rpm: float = get_rpm_ratio()
		_engine_audio.pitch_scale = lerpf(0.75, 2.15, rpm)
		var load_boost: float = 4.5 if (throttle > 0.1 or reverse_in > 0.1) else 0.0
		_engine_audio.volume_db = lerpf(-16.0, -8.0, rpm) + load_boost * 0.5
	if _tire_audio != null and is_occupied:
		var spd_f: float = clampf(absf(signed_speed) / 14.0, 0.0, 1.0)
		if spd_f > 0.08:
			if not _tire_audio.playing:
				_tire_audio.play()
			var surf_gain: float = 0.0 if surface_type == "asphalt" else (4.0 if surface_type == "gravel" else (5.0 if surface_type == "water" else 2.5))
			var wet_hiss: float = _wetness * 3.5 if surface_type != "water" else 0.0
			_tire_audio.volume_db = lerpf(-30.0, -14.0, spd_f) + surf_gain + wet_hiss
			_tire_audio.pitch_scale = lerpf(0.65, 1.45, spd_f) + _rain_intensity * 0.08
		else:
			_tire_audio.stop()
