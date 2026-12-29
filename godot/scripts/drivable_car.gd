class_name DrivableCar
extends Node3D

## AFTERLANE — Classic American Muscle Car (1969-70 Fastback Coupe)
## Mobile-friendly GL Compatibility / OpenGL ES 3.0 design (Redmi Note 7 Pro / Adreno 612).
## Sculpted multi-station ArrayMesh body (MuscleCarMesh), flared haunches, power-dome hood
## with twin scoops, quad round headlamps, chrome wraparound bumpers, triple-bar taillights,
## quad exhaust tips, staggered deep-dish 5-spoke wheels, brake rotors/calipers, live rear
## axle, detailed interior (bolstered buckets, dual-pod gauges, pistol-grip shifter, wood-rim
## 3-spoke steering wheel), handbrake drift physics, working lights, dust & tire smoke FX.

const WHEEL_RADIUS: float = MuscleCarMesh.WHEEL_R
const WHEEL_WIDTH_FRONT: float = 0.24
const WHEEL_WIDTH_REAR: float = 0.33
const WHEELBASE_HALF: float = MuscleCarMesh.WB_HALF
const TRACK_HALF_FRONT: float = MuscleCarMesh.TRACK_F
const TRACK_HALF_REAR: float = MuscleCarMesh.TRACK_R
const INTERACT_RANGE: float = 4.1

const MAX_SPEED_ASPHALT: float = 24.5 # ~88 km/h muscle-car top end
const MAX_SPEED_GRAVEL: float = 17.8  # ~64 km/h
const MAX_SPEED_GRASS: float = 13.8   # ~50 km/h
const MAX_REVERSE_SPEED: float = 7.4  # ~27 km/h
const ACCEL_RATE: float = 10.6
const BRAKE_RATE: float = 15.0
const HANDBRAKE_RATE: float = 18.5
const REVERSE_ACCEL: float = 5.8

const STEER_LOW_RAD: float = 0.56   # ~32 deg nimble parking/town maneuvering
const STEER_HIGH_RAD: float = 0.16  # ~9 deg planted highway stability
const ROOF_OUTER_Y: float = 1.425
const HEADLINER_Y: float = 1.375
# Low bucket-seat anchor solved mathematically against survivor.glb (Hips drop = -55 cm -> head top ~1.28 m < 1.375 m headliner!)
const DRIVER_SEAT_LOCAL: Vector3 = Vector3(-0.41, 0.04, 0.22)
const STEERING_WHEEL_LOCAL: Vector3 = Vector3(-0.41, 0.81, -0.32)

var layout: WorldLayout
var sector_manager: SectorManager
var vehicle_yaw: float = 0.0
var velocity_xz: Vector2 = Vector2.ZERO
var signed_speed: float = 0.0
var steer_angle: float = 0.0
var wheel_spin: float = 0.0
var surface_type: String = "asphalt"
var headlights_on: bool = false
var handbrake_active: bool = false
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
var _handbrake_smooth: float = 0.0
var _engine_vib_t: float = 0.0

var _chassis_pivot: Node3D
var _hood_pivot: Node3D
var hood_open: bool = false
var _hood_tween: Tween
var _detail_tris: int = 0
var _detail_meshes: int = 0
var _steering_wheel: Node3D
var _wheel_pivots: Array[Node3D] = [] # FL, FR, RL, RR
var _wheel_spin_nodes: Array[Node3D] = []
var _strut_nodes: Array[Node3D] = []

var _body_mat: StandardMaterial3D
var _stripe_mat: StandardMaterial3D
var _body_dark_mat: StandardMaterial3D
var _trim_mat: StandardMaterial3D
var _chrome_mat: StandardMaterial3D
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

func _make_car_mat(col: Color, rough: float = 0.42, metal: float = 0.50, double_sided: bool = false, vcol: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = metal
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if vcol:
		mat.vertex_color_use_as_albedo = true
	return mat

func _make_emissive_mat(albedo: Color, emit_col: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = 0.22
	mat.metallic = 0.12
	mat.emission_enabled = energy > 0.001
	mat.emission = emit_col
	mat.emission_energy_multiplier = energy
	return mat

func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, cast_shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_mesh_count += 1
	return mi

func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, cast_shadow: bool) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _add_mesh(parent, bm, pos, mat, cast_shadow)

func _add_cyl(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, height: float, segs: int, mat: Material, cast_shadow: bool) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = height
	cm.radial_segments = segs
	return _add_mesh(parent, cm, pos, mat, cast_shadow)

func _build_visual_car() -> void:
	_chassis_pivot = Node3D.new()
	_chassis_pivot.name = "ChassisPivot"
	add_child(_chassis_pivot)

	# 1970 Dodge Charger R/T palette: jet-black metallic clearcoat + satin-matte black bumblebee stripe
	_body_mat = _make_car_mat(Color(0.055, 0.058, 0.065), 0.18, 0.72, true, true)
	_body_mat.clearcoat_enabled = true
	_body_mat.clearcoat = 1.0
	_body_mat.clearcoat_roughness = 0.07
	_stripe_mat = _make_car_mat(Color(0.065, 0.065, 0.070), 0.78, 0.12, true, false)
	_body_dark_mat = _make_car_mat(Color(0.08, 0.085, 0.095), 0.48, 0.38, false, false)
	_trim_mat = _make_car_mat(Color(0.07, 0.07, 0.08), 0.76, 0.20, false, false)
	_chrome_mat = _make_car_mat(Color(0.88, 0.90, 0.92), 0.12, 0.96, true, false)
	_dirt_mat = _make_car_mat(Color(0.24, 0.20, 0.16), 0.95, 0.04, false, false)
	var scoop_red_mat := _make_car_mat(Color(0.76, 0.08, 0.06), 0.26, 0.24, false, false)
	var rust_mat := _make_car_mat(Color(0.34, 0.20, 0.13), 0.90, 0.14, false, false)
	var int_mat := _make_car_mat(Color(0.11, 0.10, 0.10), 0.92, 0.04, false, false)
	var seat_mat := _make_car_mat(Color(0.17, 0.14, 0.13), 0.88, 0.02, false, false)
	var wood_mat := _make_car_mat(Color(0.38, 0.22, 0.11), 0.42, 0.06, false, false)
	var plate_mat := _make_car_mat(Color(0.80, 0.76, 0.64), 0.68, 0.08, false, false)
	var well_mat := _make_car_mat(Color(0.045, 0.045, 0.05), 0.98, 0.0, true, false)
	var rotor_mat := _make_car_mat(Color(0.50, 0.51, 0.54), 0.40, 0.78, false, false)
	var caliper_mat := _make_car_mat(Color(0.68, 0.12, 0.10), 0.36, 0.35, false, false)
	var coil_mat := _make_car_mat(Color(0.66, 0.46, 0.14), 0.58, 0.48, false, false)

	_glass_mat = StandardMaterial3D.new()
	_glass_mat.albedo_color = Color(0.10, 0.16, 0.20, 0.54)
	_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_mat.roughness = 0.09
	_glass_mat.metallic = 0.46
	_glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_headlight_lens_mat = _make_emissive_mat(Color(0.88, 0.85, 0.76), Color(1.0, 0.90, 0.68), 0.0)
	_taillight_mat = _make_emissive_mat(Color(0.58, 0.06, 0.06), Color(1.0, 0.12, 0.06), 0.32)
	_center_brake_mat = _make_emissive_mat(Color(0.50, 0.06, 0.06), Color(1.0, 0.10, 0.06), 0.12)
	_reverse_mat = _make_emissive_mat(Color(0.82, 0.82, 0.80), Color(0.98, 0.98, 1.0), 0.0)
	_ind_left_mat = _make_emissive_mat(Color(0.70, 0.40, 0.08), Color(1.0, 0.62, 0.08), 0.0)
	_ind_right_mat = _make_emissive_mat(Color(0.70, 0.40, 0.08), Color(1.0, 0.62, 0.08), 0.0)
	_gauge_mat = _make_emissive_mat(Color(0.10, 0.14, 0.12), Color(0.96, 0.58, 0.22), 0.55)

	# 1. Sculpted Fastback Muscle Car Outer Shell + Hinged Hood + Wheel Wells + Glass
	_add_mesh(_chassis_pivot, MuscleCarMesh.build_body_shell(), Vector3.ZERO, _body_mat, true)
	# Separate hinged power-dome hood (press [H] to inspect the full 426 Hemi V8 engine bay!)
	_hood_pivot = Node3D.new()
	_hood_pivot.name = "HoodPivot"
	_hood_pivot.position = Vector3(0.0, 0.895, -0.88)
	_add_mesh(_hood_pivot, MuscleCarMesh.build_hood_panel(), Vector3.ZERO, _body_mat, true)
	_add_mesh(_hood_pivot, MuscleCarMesh.build_hood_stripes(), Vector3.ZERO, _stripe_mat, false)
	_chassis_pivot.add_child(_hood_pivot)
	_add_mesh(_chassis_pivot, MuscleCarMesh.build_racing_stripes(), Vector3.ZERO, _stripe_mat, false)
	_add_mesh(_chassis_pivot, MuscleCarMesh.build_wheel_arches_and_wells(), Vector3.ZERO, well_mat, false)
	_add_mesh(_chassis_pivot, MuscleCarMesh.build_glass_mesh(), Vector3.ZERO, _glass_mat, false)

	# Extreme micro-geometry assemblies (batched into minimal draw calls with distance culling!)
	var hemi_orange_mat := _make_car_mat(Color(0.84, 0.30, 0.08), 0.42, 0.26, false, true)
	var eng_metal_mat := _make_car_mat(Color(0.54, 0.56, 0.60), 0.36, 0.82, false, true)
	var eng_rubber_mat := _make_car_mat(Color(0.09, 0.09, 0.10), 0.90, 0.05, false, true)
	var eng_red_mat := _make_car_mat(Color(0.86, 0.14, 0.10), 0.38, 0.18, false, true)
	var trim_vcol_mat := _make_car_mat(Color.WHITE, 0.72, 0.22, false, true)
	var chrome_vcol_mat := _make_car_mat(Color(0.90, 0.92, 0.94), 0.12, 0.96, false, true)

	var eng_info: Dictionary = CarDetailBuilder.build_engine_bay_assembly(chrome_vcol_mat, eng_metal_mat, hemi_orange_mat, eng_rubber_mat, eng_red_mat)
	_chassis_pivot.add_child(eng_info["node"] as Node3D)
	_detail_tris += int(eng_info["tris"])
	_detail_meshes += int(eng_info["meshes"])

	var ext_info: Dictionary = CarDetailBuilder.build_exterior_micro_trim(chrome_vcol_mat, trim_vcol_mat, eng_red_mat)
	_chassis_pivot.add_child(ext_info["node"] as Node3D)
	_detail_tris += int(ext_info["tris"])
	_detail_meshes += int(ext_info["meshes"])

	var int_info: Dictionary = CarDetailBuilder.build_interior_micro_detail(chrome_vcol_mat, trim_vcol_mat, eng_red_mat)
	_chassis_pivot.add_child(int_info["node"] as Node3D)
	_detail_tris += int(int_info["tris"])
	_detail_meshes += int(int_info["meshes"])

	# Underbody structural floorpan, exhaust tunnels & rear live-axle / differential silhouette
	_add_box(_chassis_pivot, Vector3(0.0, 0.28, 0.02), Vector3(1.56, 0.08, 4.10), well_mat, false)
	_add_cyl(_chassis_pivot, Vector3(0.0, 0.34, WHEELBASE_HALF), 0.048, 0.048, 1.48, 8, rust_mat, false).rotation.z = PI * 0.5
	_add_box(_chassis_pivot, Vector3(0.0, 0.34, WHEELBASE_HALF), Vector3(0.24, 0.24, 0.26), rust_mat, false)
	for sx in [-0.88, 0.88]:
		# Subtle lower chrome rocker trim spear & weathered scratch mark
		_add_box(_chassis_pivot, Vector3(sx, 0.31, 0.0), Vector3(0.03, 0.032, 1.94), _chrome_mat, false)
		# Classic long-door seam lines & chrome lift handles
		_add_box(_chassis_pivot, Vector3(sx * 1.015, 0.61, -0.68), Vector3(0.012, 0.52, 0.016), _body_dark_mat, false)
		_add_box(_chassis_pivot, Vector3(sx * 1.015, 0.61,  0.54), Vector3(0.012, 0.54, 0.016), _body_dark_mat, false)
		_add_box(_chassis_pivot, Vector3(sx * 1.04, 0.78, 0.32), Vector3(0.032, 0.030, 0.16), _chrome_mat, false)
		# Side wing mirrors (bullet-style chrome-rimmed muscle mirrors)
		_add_box(_chassis_pivot, Vector3(sx * 1.08, 0.91, -0.58), Vector3(0.14, 0.045, 0.05), _body_dark_mat, false)
		_add_cyl(_chassis_pivot, Vector3(sx * 1.15, 0.935, -0.58), 0.062, 0.050, 0.15, 10, _body_mat, false).rotation.x = PI * 0.5
		_add_cyl(_chassis_pivot, Vector3(sx * 1.15, 0.935, -0.505), 0.056, 0.056, 0.012, 10, _chrome_mat, false).rotation.x = PI * 0.5
		# Chrome beltline drip molding & crimson R/T front fender badge
		_add_box(_chassis_pivot, Vector3(sx * 1.022, 0.855, -0.05), Vector3(0.016, 0.018, 2.38), _chrome_mat, false)
		_add_box(_chassis_pivot, Vector3(sx * 1.030, 0.71, -1.24), Vector3(0.014, 0.046, 0.15), scoop_red_mat, false)
		# Front fender amber marker lamp & rear red side marker lamp
		var f_ind_m: StandardMaterial3D = _ind_left_mat if sx < 0.0 else _ind_right_mat
		_add_box(_chassis_pivot, Vector3(sx * 1.01, 0.54, -1.96), Vector3(0.025, 0.048, 0.14), f_ind_m, false)
		_add_box(_chassis_pivot, Vector3(sx * 1.06, 0.58,  1.96), Vector3(0.025, 0.048, 0.14), _taillight_mat, false)

	# Exposed chrome Roots-style supercharger blower, snout, pulleys, belt & crimson bug-catcher scoop
	_add_box(_chassis_pivot, Vector3(0.0, 0.94, -1.36), Vector3(0.56, 0.08, 0.64), _body_dark_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 1.07, -1.36), Vector3(0.42, 0.20, 0.52), _chrome_mat, true)
	for fin_z in [-1.54, -1.45, -1.36, -1.27, -1.18]:
		_add_box(_chassis_pivot, Vector3(0.0, 1.07, fin_z), Vector3(0.455, 0.024, 0.026), _trim_mat, false)
	# Blower front snout, dual ribbed pulleys & drive belt
	_add_cyl(_chassis_pivot, Vector3(0.0, 1.06, -1.68), 0.056, 0.064, 0.18, 12, _chrome_mat, false).rotation.x = PI * 0.5
	_add_cyl(_chassis_pivot, Vector3(0.0, 1.06, -1.78), 0.084, 0.084, 0.048, 14, _chrome_mat, false).rotation.x = PI * 0.5
	_add_cyl(_chassis_pivot, Vector3(0.0, 0.89, -1.78), 0.068, 0.068, 0.046, 12, _chrome_mat, false).rotation.x = PI * 0.5
	_add_box(_chassis_pivot, Vector3(0.0, 0.975, -1.78), Vector3(0.155, 0.18, 0.036), _trim_mat, false)
	# Bug-catcher intake scoop with triple crimson butterfly valves & dual fuel rails
	_add_box(_chassis_pivot, Vector3(0.0, 1.24, -1.37), Vector3(0.44, 0.13, 0.48), _chrome_mat, true)
	_add_box(_chassis_pivot, Vector3(0.0, 1.24, -1.615), Vector3(0.40, 0.105, 0.028), well_mat, false)
	for bx in [-0.125, 0.0, 0.125]:
		_add_cyl(_chassis_pivot, Vector3(bx, 1.24, -1.630), 0.044, 0.044, 0.014, 12, scoop_red_mat, false).rotation.x = PI * 0.5
	for rx in [-0.235, 0.235]:
		_add_cyl(_chassis_pivot, Vector3(rx, 1.15, -1.36), 0.014, 0.014, 0.46, 8, scoop_red_mat, false).rotation.x = PI * 0.5
	for sx in [-0.56, 0.56]:
		_add_cyl(_chassis_pivot, Vector3(sx, 0.845, -2.02), 0.026, 0.026, 0.016, 8, _chrome_mat, false)
	_add_cyl(_chassis_pivot, Vector3(0.88, 0.835, 1.56), 0.068, 0.068, 0.024, 12, _chrome_mat, false).rotation.z = PI * 0.5

	# Windshield wipers & slender chrome fender antenna
	_add_box(_chassis_pivot, Vector3(-0.24, 0.915, -0.84), Vector3(0.46, 0.018, 0.018), _trim_mat, false).rotation.z = deg_to_rad(-6.0)
	_add_box(_chassis_pivot, Vector3( 0.28, 0.915, -0.84), Vector3(0.44, 0.018, 0.018), _trim_mat, false).rotation.z = deg_to_rad(-5.0)
	_add_cyl(_chassis_pivot, Vector3(0.76, 1.15, -0.94), 0.005, 0.008, 0.54, 6, _chrome_mat, false).rotation.x = deg_to_rad(-14.0)

	# 2. Blackout Hideaway Grille with Full-Width Chrome Surround & Red R/T Badge
	_add_box(_chassis_pivot, Vector3(0.0, 0.60, -2.17), Vector3(1.66, 0.31, 0.14), well_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.755, -2.235), Vector3(1.68, 0.026, 0.04), _chrome_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.445, -2.235), Vector3(1.68, 0.026, 0.04), _chrome_mat, false)
	for sx in [-0.835, 0.835]:
		_add_box(_chassis_pivot, Vector3(sx, 0.60, -2.235), Vector3(0.028, 0.32, 0.04), _chrome_mat, false)
	for gy in [0.51, 0.57, 0.63, 0.69]:
		_add_box(_chassis_pivot, Vector3(0.0, gy, -2.23), Vector3(1.60, 0.015, 0.024), _trim_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.60, -2.24), Vector3(0.036, 0.29, 0.03), _chrome_mat, false)
	_add_box(_chassis_pivot, Vector3(0.46, 0.60, -2.245), Vector3(0.11, 0.048, 0.018), scoop_red_mat, false)
	# Chrome wraparound front bumper + bumperettes + lower chin air dam
	_add_box(_chassis_pivot, Vector3(0.0, 0.41, -2.31), Vector3(1.86, 0.14, 0.16), _chrome_mat, true)
	_add_box(_chassis_pivot, Vector3(0.0, 0.30, -2.20), Vector3(1.70, 0.11, 0.24), _trim_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.23, -2.27), Vector3(1.62, 0.065, 0.12), _body_dark_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.34, -2.36), Vector3(0.36, 0.14, 0.025), plate_mat, false)
	# Quad classic round headlamps + chrome bezels + recessed bumper turn signals
	for sx in [-1.0, 1.0]:
		var ind_mat: StandardMaterial3D = _ind_left_mat if sx < 0.0 else _ind_right_mat
		for ox in [0.47, 0.68]:
			var bz := _add_cyl(_chassis_pivot, Vector3(sx * ox, 0.62, -2.22), 0.095, 0.095, 0.06, 14, _chrome_mat, false)
			bz.rotation.x = PI * 0.5
			var ln := _add_cyl(_chassis_pivot, Vector3(sx * ox, 0.62, -2.245), 0.080, 0.080, 0.025, 14, _headlight_lens_mat, false)
			ln.rotation.x = PI * 0.5
		_add_box(_chassis_pivot, Vector3(sx * 0.64, 0.33, -2.31), Vector3(0.18, 0.055, 0.03), ind_mat, false)

	# 3. 1970 Charger R/T Full-Width Horizontal Taillight Bar, Chrome Frame & Quad Exhausts
	_add_box(_chassis_pivot, Vector3(0.0, 0.67, 2.24), Vector3(1.68, 0.24, 0.10), well_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.775, 2.295), Vector3(1.64, 0.024, 0.032), _chrome_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.575, 2.295), Vector3(1.64, 0.024, 0.032), _chrome_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.675, 2.302), Vector3(1.50, 0.135, 0.020), _taillight_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.675, 2.312), Vector3(0.055, 0.145, 0.018), _chrome_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.44, 2.33), Vector3(1.86, 0.16, 0.16), _chrome_mat, true)
	_add_box(_chassis_pivot, Vector3(0.0, 0.44, 2.412), Vector3(0.38, 0.14, 0.022), plate_mat, false)
	for sx in [-1.0, 1.0]:
		var r_ind_m: StandardMaterial3D = _ind_left_mat if sx < 0.0 else _ind_right_mat
		# Outer amber turn insets & chrome side frame caps
		_add_box(_chassis_pivot, Vector3(sx * 0.815, 0.675, 2.295), Vector3(0.026, 0.20, 0.032), _chrome_mat, false)
		_add_box(_chassis_pivot, Vector3(sx * 0.72, 0.675, 2.313), Vector3(0.11, 0.115, 0.018), r_ind_m, false)
		# Reverse lamp inset under rear bumper
		_add_box(_chassis_pivot, Vector3(sx * 0.46, 0.34, 2.30), Vector3(0.14, 0.06, 0.025), _reverse_mat, false)
		# Quad chrome exhaust tips (dual pipes each side!)
		for ex_off in [-0.055, 0.055]:
			var exh := _add_cyl(_chassis_pivot, Vector3(sx * 0.62 + ex_off, 0.27, 2.34), 0.036, 0.038, 0.30, 10, _chrome_mat, false)
			exh.rotation.x = PI * 0.5
			var tip_in := _add_cyl(_chassis_pivot, Vector3(sx * 0.62 + ex_off, 0.27, 2.485), 0.028, 0.028, 0.02, 10, well_mat, false)
			tip_in.rotation.x = PI * 0.5
	# High-mount slim center brake bar tucked at top edge of fastback backlight
	_add_box(_chassis_pivot, Vector3(0.0, 1.33, 0.72), Vector3(0.42, 0.030, 0.035), _center_brake_mat, false)

	# 4. Detailed Classic Muscle Cabin Interior (calibrated to DRIVER_SEAT_LOCAL!)
	# Wraparound dashboard cowl & passenger woodgrain trim band
	_add_box(_chassis_pivot, Vector3(0.0, 0.80, -0.58), Vector3(1.52, 0.22, 0.38), int_mat, false)
	_add_box(_chassis_pivot, Vector3(0.18, 0.78, -0.39), Vector3(0.76, 0.09, 0.02), wood_mat, false)
	# Dual recessed circular gauge pods (speedo & tach)
	_add_box(_chassis_pivot, Vector3(-0.41, 0.92, -0.56), Vector3(0.42, 0.10, 0.22), _trim_mat, false)
	for gx in [-0.50, -0.32]:
		_add_cyl(_chassis_pivot, Vector3(gx, 0.84, -0.45), 0.068, 0.068, 0.02, 12, _chrome_mat, false).rotation.x = PI * 0.5
		_add_cyl(_chassis_pivot, Vector3(gx, 0.84, -0.44), 0.056, 0.056, 0.015, 12, _gauge_mat, false).rotation.x = PI * 0.5
	# Rearview mirror suspended cleanly from windshield header
	_add_box(_chassis_pivot, Vector3(0.0, 1.29, -0.34), Vector3(0.22, 0.055, 0.032), _trim_mat, false)
	# Wide center console, Hurst-style pistol-grip shifter & handbrake lever
	_add_box(_chassis_pivot, Vector3(0.0, 0.44, -0.02), Vector3(0.24, 0.26, 1.12), int_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.57, -0.02), Vector3(0.20, 0.02, 1.04), wood_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.69, -0.22), Vector3(0.028, 0.24, 0.028), _chrome_mat, false).rotation.x = deg_to_rad(10.0)
	_add_box(_chassis_pivot, Vector3(0.0, 0.82, -0.20), Vector3(0.048, 0.09, 0.068), wood_mat, false).rotation.x = deg_to_rad(14.0)
	_add_box(_chassis_pivot, Vector3(0.045, 0.60, 0.14), Vector3(0.03, 0.035, 0.26), _trim_mat, false).rotation.x = deg_to_rad(18.0)
	# Contoured bolstered front bucket seats (cushion top ~0.43 m so survivor hips at ~0.50 m sit flush!)
	for sx in [-0.41, 0.41]:
		_add_box(_chassis_pivot, Vector3(sx, 0.37, 0.20), Vector3(0.46, 0.12, 0.48), seat_mat, false)
		for bx in [-0.21, 0.21]:
			_add_box(_chassis_pivot, Vector3(sx + bx, 0.42, 0.20), Vector3(0.07, 0.10, 0.44), seat_mat, false)
		_add_box(_chassis_pivot, Vector3(sx, 0.69, 0.44), Vector3(0.44, 0.56, 0.11), seat_mat, false).rotation.x = deg_to_rad(-16.0)
		_add_box(_chassis_pivot, Vector3(sx, 1.02, 0.52), Vector3(0.24, 0.15, 0.09), int_mat, false)
	# Rear fastback bench seat
	_add_box(_chassis_pivot, Vector3(0.0, 0.40, 1.06), Vector3(1.32, 0.14, 0.44), seat_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.72, 1.24), Vector3(1.28, 0.48, 0.12), seat_mat, false).rotation.x = deg_to_rad(-14.0)

	# Steering column + classic 3-spoke brushed-chrome & walnut muscle wheel
	_add_box(_chassis_pivot, Vector3(-0.41, 0.76, -0.45), Vector3(0.075, 0.075, 0.28), int_mat, false).rotation.x = deg_to_rad(-22.0)
	_steering_wheel = Node3D.new()
	_steering_wheel.position = STEERING_WHEEL_LOCAL
	_steering_wheel.rotation.x = deg_to_rad(-22.0)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.152
	torus.outer_radius = 0.178
	torus.rings = 18
	torus.ring_segments = 10
	var sw_mesh := _add_mesh(_steering_wheel, torus, Vector3.ZERO, wood_mat, false)
	sw_mesh.rotation.x = PI * 0.5
	_add_box(_steering_wheel, Vector3.ZERO, Vector3(0.31, 0.028, 0.022), _chrome_mat, false)
	_add_box(_steering_wheel, Vector3(0.0, -0.08, 0.0), Vector3(0.032, 0.15, 0.022), _chrome_mat, false)
	_add_cyl(_steering_wheel, Vector3.ZERO, 0.048, 0.048, 0.04, 10, _trim_mat, false).rotation.x = PI * 0.5
	_chassis_pivot.add_child(_steering_wheel)

	# 5. Headlight SpotLights + Soft Warm Halo Discs
	_headlight_l = _make_headlight(Vector3(-0.56, 0.62, -2.30))
	_headlight_r = _make_headlight(Vector3( 0.56, 0.62, -2.30))
	_chassis_pivot.add_child(_headlight_l)
	_chassis_pivot.add_child(_headlight_r)

	var halo_mat := StandardMaterial3D.new()
	halo_mat.albedo_color = Color(1.0, 0.92, 0.72, 0.22)
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var hmesh := QuadMesh.new()
	hmesh.size = Vector2(0.68, 0.36)
	_headlight_halo_l = _add_mesh(_chassis_pivot, hmesh, Vector3(-0.56, 0.62, -2.28), halo_mat, false)
	_headlight_halo_l.visible = false
	_headlight_halo_r = _add_mesh(_chassis_pivot, hmesh, Vector3( 0.56, 0.62, -2.28), halo_mat, false)
	_headlight_halo_r.visible = false

	# 6. Four Articulated Wheels: Sculpted Radial Tires + Deep-Dish 5-Spoke Mag Rims + Rotors/Calipers + Coilovers
	_tire_mat = _make_car_mat(Color(0.075, 0.075, 0.082), 0.90, 0.06, false, false)
	var tire_front_mesh := MuscleCarMesh.build_tire_mesh(WHEEL_RADIUS, WHEEL_WIDTH_FRONT)
	var tire_rear_mesh := MuscleCarMesh.build_tire_mesh(WHEEL_RADIUS, WHEEL_WIDTH_REAR)
	var rim_fl := MuscleCarMesh.build_deep_dish_rim(WHEEL_RADIUS, WHEEL_WIDTH_FRONT, -1.0)
	var rim_fr := MuscleCarMesh.build_deep_dish_rim(WHEEL_RADIUS, WHEEL_WIDTH_FRONT,  1.0)
	var rim_rl := MuscleCarMesh.build_deep_dish_rim(WHEEL_RADIUS, WHEEL_WIDTH_REAR, -1.0)
	var rim_rr := MuscleCarMesh.build_deep_dish_rim(WHEEL_RADIUS, WHEEL_WIDTH_REAR,  1.0)

	var wheel_specs: Array = [
		{"pos": Vector3(-TRACK_HALF_FRONT, WHEEL_RADIUS, -WHEELBASE_HALF), "w": WHEEL_WIDTH_FRONT, "tire": tire_front_mesh, "rim": rim_fl, "s": -1.0},
		{"pos": Vector3( TRACK_HALF_FRONT, WHEEL_RADIUS, -WHEELBASE_HALF), "w": WHEEL_WIDTH_FRONT, "tire": tire_front_mesh, "rim": rim_fr, "s":  1.0},
		{"pos": Vector3(-TRACK_HALF_REAR,  WHEEL_RADIUS,  WHEELBASE_HALF), "w": WHEEL_WIDTH_REAR,  "tire": tire_rear_mesh,  "rim": rim_rl, "s": -1.0},
		{"pos": Vector3( TRACK_HALF_REAR,  WHEEL_RADIUS,  WHEELBASE_HALF), "w": WHEEL_WIDTH_REAR,  "tire": tire_rear_mesh,  "rim": rim_rr, "s":  1.0}
	]
	for ws in wheel_specs:
		var wc: Vector3 = ws["pos"]
		var ww: float = float(ws["w"])
		var s: float = float(ws["s"])

		# Visible coilover suspension strut inside wheel well
		var strut := Node3D.new()
		strut.position = Vector3(wc.x * 0.80, 0.56, wc.z)
		_add_cyl(strut, Vector3.ZERO, 0.045, 0.045, 0.34, 8, coil_mat, false)
		add_child(strut)
		_strut_nodes.append(strut)

		var pivot := Node3D.new()
		pivot.position = wc
		add_child(pivot)
		_wheel_pivots.append(pivot)

		# Non-spinning crimson brake caliper mounted to knuckle
		_add_box(pivot, Vector3(s * (ww * 0.10), 0.06, 0.115), Vector3(ww * 0.36, 0.11, 0.085), caliper_mat, false)

		var spin_node := Node3D.new()
		pivot.add_child(spin_node)
		_wheel_spin_nodes.append(spin_node)

		_add_mesh(spin_node, ws["tire"] as ArrayMesh, Vector3.ZERO, _tire_mat, false)
		_add_mesh(spin_node, ws["rim"] as ArrayMesh, Vector3.ZERO, _chrome_mat, false)

		# Vented brake rotor disc behind spokes
		var rotor := _add_cyl(spin_node, Vector3(-s * ww * 0.06, 0.0, 0.0), WHEEL_RADIUS * 0.44, WHEEL_RADIUS * 0.44, ww * 0.34, 14, rotor_mat, false)
		rotor.rotation.z = PI * 0.5

		# Classic gunmetal 5-spoke center star + chrome spinner cap
		var hub_x: float = s * ww * 0.17
		var hub := _add_cyl(spin_node, Vector3(hub_x, 0.0, 0.0), WHEEL_RADIUS * 0.17, WHEEL_RADIUS * 0.19, 0.08, 10, _chrome_mat, false)
		hub.rotation.z = PI * 0.5
		for sp_i in range(5):
			var sp_a: float = float(sp_i) * TAU / 5.0
			var spoke := _add_box(spin_node, Vector3(hub_x - s * 0.015, cos(sp_a) * 0.105, sin(sp_a) * 0.105), Vector3(0.042, 0.044, 0.175), _chrome_mat, false)
			spoke.rotation.x = -sp_a + PI * 0.5
		# 5 hex chrome lug nuts + brass tire valve stem
		var fast_mesh := CarDetailBuilder.build_wheel_fasteners_mesh(ww, s)
		var fast_mi := _add_mesh(spin_node, fast_mesh, Vector3.ZERO, _chrome_mat, false)
		fast_mi.visibility_range_end = 26.0
		_detail_tris += int(MicroGeometrySystem.measure_mesh(fast_mesh)["tris"])
		_detail_meshes += 1

	MicroGeometrySystem.register_asset_stats("muscle_car", {
		"detail_subassembly_tris": _detail_tris,
		"detail_subassembly_meshes": _detail_meshes,
		"total_mesh_nodes": _mesh_count + _detail_meshes,
		"engine_bay": true,
		"hood_openable": true,
		"tire_3d_tread": true
	})

func _build_effects() -> void:
	var dust_mat := StandardMaterial3D.new()
	dust_mat.albedo_color = Color(0.62, 0.55, 0.44, 0.34)
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dust_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var dust_quad := QuadMesh.new()
	dust_quad.size = Vector2(0.78, 0.78)

	_dust_left = _make_dust_emitter(Vector3(-TRACK_HALF_REAR, 0.18, WHEELBASE_HALF + 0.25), dust_quad, dust_mat, 16)
	_dust_right = _make_dust_emitter(Vector3(TRACK_HALF_REAR, 0.18, WHEELBASE_HALF + 0.25), dust_quad, dust_mat, 16)
	add_child(_dust_left)
	add_child(_dust_right)

	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.albedo_color = Color(0.80, 0.80, 0.78, 0.30)
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smoke_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var smoke_quad := QuadMesh.new()
	smoke_quad.size = Vector2(0.74, 0.74)

	_brake_smoke = _make_dust_emitter(Vector3(0.0, 0.16, WHEELBASE_HALF + 0.18), smoke_quad, smoke_mat, 16)
	_brake_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_brake_smoke.emission_box_extents = Vector3(0.88, 0.05, 0.08)
	_brake_smoke.lifetime = 0.62
	add_child(_brake_smoke)

func _make_dust_emitter(pos: Vector3, mesh: Mesh, mat: Material, amount: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = 0.80
	p.randomness = 0.45
	p.local_coords = false
	p.emitting = false
	p.mesh = mesh
	p.material_override = mat
	p.direction = Vector3(0.0, 0.45, 1.0)
	p.spread = 34.0
	p.initial_velocity_min = 0.9
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0.0, 0.35, 0.0)
	p.scale_amount_min = 0.58
	p.scale_amount_max = 1.72
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

func _make_headlight(pos: Vector3) -> SpotLight3D:
	var sl := SpotLight3D.new()
	sl.position = pos
	sl.light_color = Color(1.0, 0.92, 0.74)
	sl.light_energy = 4.2
	sl.spot_range = 32.0
	sl.spot_angle = 36.0
	sl.shadow_enabled = false
	sl.visible = false
	return sl

func _setup_audio() -> void:
	var eng_path := "res://assets/audio/car_engine_loop.wav"
	if ResourceLoader.exists(eng_path):
		var s := ResourceLoader.load(eng_path)
		if s is AudioStreamWAV:
			(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
			(s as AudioStreamWAV).loop_end = 22050
		_engine_audio = AudioStreamPlayer3D.new()
		_engine_audio.stream = s
		_engine_audio.unit_size = 8.5
		_engine_audio.max_distance = 48.0
		_engine_audio.volume_db = -13.0
		add_child(_engine_audio)

	var tire_path := "res://assets/audio/car_tire_loop.wav"
	if ResourceLoader.exists(tire_path):
		var ts := ResourceLoader.load(tire_path)
		if ts is AudioStreamWAV:
			(ts as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
			(ts as AudioStreamWAV).loop_end = 22050
		_tire_audio = AudioStreamPlayer3D.new()
		_tire_audio.stream = ts
		_tire_audio.unit_size = 6.5
		_tire_audio.max_distance = 35.0
		_tire_audio.volume_db = -27.0
		add_child(_tire_audio)

func toggle_hood() -> bool:
	hood_open = not hood_open
	if _hood_pivot != null:
		if _hood_tween != null:
			_hood_tween.kill()
		_hood_tween = create_tween()
		var target_rx: float = deg_to_rad(56.0) if hood_open else 0.0
		_hood_tween.tween_property(_hood_pivot, "rotation:x", target_rx, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return hood_open

func set_occupied(occupied: bool) -> void:
	is_occupied = occupied
	if occupied and hood_open:
		toggle_hood()
	if not occupied:
		_throttle_smooth = 0.0
		_brake_smooth = 0.0
		_reverse_smooth = 0.0
		_handbrake_smooth = 0.0
		handbrake_active = false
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
		_ind_left_mat.emission_energy_multiplier = 3.0 if l_on else 0.0
	if _ind_right_mat != null:
		_ind_right_mat.emission_enabled = r_on
		_ind_right_mat.emission_energy_multiplier = 3.0 if r_on else 0.0

func set_day_factor(day_f: float) -> void:
	_night_factor = clampf(1.0 - day_f, 0.0, 1.0)
	if _headlight_l != null:
		var e: float = lerpf(3.0, 5.8, _night_factor)
		_headlight_l.light_energy = e
		_headlight_r.light_energy = e
	if _gauge_mat != null:
		_gauge_mat.emission_energy_multiplier = lerpf(0.35, 1.55, _night_factor) if is_occupied else 0.08

func toggle_headlights(allow_spotlights: bool) -> bool:
	headlights_on = not headlights_on
	_update_headlight_visuals(allow_spotlights)
	return headlights_on

func apply_quality_lights(allow_spotlights: bool) -> void:
	_update_headlight_visuals(allow_spotlights)

func _update_headlight_visuals(allow_spotlights: bool) -> void:
	if _headlight_lens_mat != null:
		_headlight_lens_mat.emission_enabled = headlights_on
		_headlight_lens_mat.emission_energy_multiplier = lerpf(2.4, 3.8, _night_factor) if headlights_on else 0.0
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
		var d: float = lerpf(1.0, 0.78, _wetness)
		_body_mat.albedo_color = Color(0.055 * d, 0.058 * d, 0.065 * d)
		_body_mat.roughness = lerpf(0.18, 0.07, _wetness)
		_body_mat.clearcoat_roughness = lerpf(0.07, 0.025, _wetness)
	if _stripe_mat != null:
		_stripe_mat.roughness = lerpf(0.78, 0.28, _wetness)
	if _trim_mat != null:
		_trim_mat.roughness = lerpf(0.78, 0.26, _wetness)
	if _tire_mat != null:
		_tire_mat.roughness = lerpf(0.90, 0.36, _wetness)
	if _glass_mat != null:
		_glass_mat.roughness = lerpf(0.09, 0.02, _wetness)

func get_driver_seat_world_transform() -> Transform3D:
	return _chassis_pivot.global_transform * Transform3D(Basis.IDENTITY, DRIVER_SEAT_LOCAL)

func get_exit_position() -> Vector3:
	var offsets: Array[Vector3] = [
		Vector3(-1.66, 0.0, 0.12),
		Vector3( 1.66, 0.0, 0.12),
		Vector3( 0.0, 0.0, 3.05),
		Vector3( 0.0, 0.0, -3.05)
	]
	var extra_cols: Array = sector_manager.get_nearby_colliders(position.x, position.z, 10.0) if sector_manager != null else []
	for off in offsets:
		var wp: Vector3 = global_transform * off
		if not layout.is_point_blocked(Vector2(wp.x, wp.z), 0.46, extra_cols):
			return Vector3(wp.x, WorldLayout.sample_support_height(wp.x, wp.z), wp.z)
	var fallback: Vector3 = global_transform * Vector3(-1.66, 0.0, 0.12)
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
	if kmh < 22.0: return "1"
	if kmh < 44.0: return "2"
	if kmh < 68.0: return "3"
	return "4"

func get_rpm_ratio() -> float:
	var kmh: float = absf(signed_speed) * 3.6
	if signed_speed < -0.35:
		return clampf(kmh / 26.0, 0.22, 0.92)
	var band: float = fmod(kmh, 22.0) / 22.0
	return clampf(0.18 + band * 0.68 + (0.10 if kmh > 64.0 else 0.0), 0.18, 0.98)

func step_physics(delta: float, throttle: float, brake: float, reverse_in: float, steer_input: float, handbrake: float = 0.0) -> void:
	if layout == null:
		return
	var dt: float = minf(delta, 0.06)
	_last_hit_cooldown = maxf(0.0, _last_hit_cooldown - dt)
	_engine_vib_t += dt

	if indicator_mode != 0:
		_indicator_timer += dt
		if _indicator_timer >= 0.38:
			_indicator_timer = 0.0
			_indicator_blink_on = not _indicator_blink_on
			_apply_indicator_mats()

	handbrake_active = handbrake > 0.1 and is_occupied
	_throttle_smooth = lerpf(_throttle_smooth, throttle, minf(1.0, dt * 8.5))
	_brake_smooth = lerpf(_brake_smooth, brake, minf(1.0, dt * 12.0))
	_reverse_smooth = lerpf(_reverse_smooth, reverse_in, minf(1.0, dt * 8.5))
	_handbrake_smooth = lerpf(_handbrake_smooth, handbrake, minf(1.0, dt * 14.0))

	surface_type = WorldLayout.sample_surface_type(position.x, position.z)
	var max_spd: float = MAX_SPEED_GRASS
	var grip: float = 4.6
	var drag: float = 0.44
	if surface_type == "asphalt":
		max_spd = MAX_SPEED_ASPHALT
		grip = 8.8
		drag = 0.18
	elif surface_type == "gravel":
		max_spd = MAX_SPEED_GRAVEL
		grip = 5.8
		drag = 0.32
	elif surface_type == "water":
		max_spd = 7.2
		grip = 3.0
		drag = 1.60

	var wet_grip_mul: float = lerpf(1.0, 0.85 if surface_type == "asphalt" else 0.88, _wetness)
	# Handbrake loosens rear lateral grip for crisp classic muscle-car slides & emergency stops
	var hb_grip_mul: float = lerpf(1.0, 0.36, _handbrake_smooth)
	grip *= wet_grip_mul * hb_grip_mul
	var eff_brake_rate: float = BRAKE_RATE * lerpf(1.0, 0.90, _wetness)

	var fwd := Vector2(-sin(vehicle_yaw), -cos(vehicle_yaw))
	var right := Vector2(cos(vehicle_yaw), -sin(vehicle_yaw))
	var fwd_v: float = velocity_xz.dot(fwd)
	var lat_v: float = velocity_xz.dot(right)

	var spd_ratio: float = clampf(absf(fwd_v) / MAX_SPEED_ASPHALT, 0.0, 1.0)
	var max_steer: float = lerpf(STEER_LOW_RAD, STEER_HIGH_RAD, pow(spd_ratio, 0.80))
	var target_steer: float = steer_input * max_steer
	var steer_rate: float = 9.0 if absf(steer_input) > 0.05 else (10.5 + spd_ratio * 3.0)
	steer_angle = lerpf(steer_angle, target_steer, minf(1.0, dt * steer_rate))

	var h_front: float = WorldLayout.sample_support_height(position.x + fwd.x * 1.44, position.z + fwd.y * 1.44)
	var h_back: float = WorldLayout.sample_support_height(position.x - fwd.x * 1.44, position.z - fwd.y * 1.44)
	var slope_accel: float = clampf((h_back - h_front) / 2.88, -0.35, 0.35) * 9.8 * 0.52

	var accel: float = slope_accel
	if _throttle_smooth > 0.01 and is_occupied and _handbrake_smooth < 0.7:
		var torque_fade: float = clampf(1.0 - maxf(0.0, fwd_v) / max_spd, 0.0, 1.0)
		accel += ACCEL_RATE * _throttle_smooth * (0.40 + 0.60 * torque_fade)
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
	if _handbrake_smooth > 0.01 and is_occupied:
		if absf(fwd_v) > 0.12:
			accel -= signf(fwd_v) * HANDBRAKE_RATE * _handbrake_smooth * (0.55 if absf(steer_input) > 0.25 else 1.0)
		else:
			fwd_v = 0.0

	fwd_v += accel * dt
	var roll_drag: float = drag + (0.58 if (throttle < 0.01 and reverse_in < 0.01) else 0.0)
	if not is_occupied:
		roll_drag = 3.8
	fwd_v -= fwd_v * minf(1.0, roll_drag * dt)
	if absf(fwd_v) < 0.06 and throttle < 0.01 and reverse_in < 0.01:
		fwd_v = 0.0
	fwd_v = clampf(fwd_v, -MAX_REVERSE_SPEED, max_spd)

	var yaw_rate: float = (fwd_v / (WHEELBASE_HALF * 2.0)) * tan(steer_angle)
	if _handbrake_smooth > 0.15 and absf(fwd_v) > 3.0:
		yaw_rate *= 1.38
	var yaw_blend: float = clampf(absf(fwd_v) / 1.30, 0.0, 1.0)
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
	_steering_wheel.rotation.z = -steer_angle * 4.8

	var braking_on: bool = is_occupied and (brake > 0.05 or handbrake > 0.05 or (reverse_in > 0.05 and signed_speed > 0.25))
	var reversing_on: bool = is_occupied and (signed_speed < -0.25 or (reverse_in > 0.05 and signed_speed <= 0.25))
	_taillight_mat.emission_energy_multiplier = 3.4 if braking_on else (1.15 if headlights_on else 0.30)
	_center_brake_mat.emission_enabled = braking_on
	_center_brake_mat.emission_energy_multiplier = 3.2 if braking_on else 0.0
	_reverse_mat.emission_enabled = reversing_on
	_reverse_mat.emission_energy_multiplier = 2.8 if reversing_on else 0.0

	_update_particles(braking_on, absf(lat_v) > 2.2 or (_handbrake_smooth > 0.25 and absf(signed_speed) > 3.0))
	_update_suspension(dt, accel, lat_v, steer_angle, throttle)
	_update_audio(throttle, reverse_in)

func _update_particles(braking_on: bool, sliding: bool) -> void:
	if not fx_enabled or not is_occupied:
		if _dust_left != null: _dust_left.emitting = false
		if _dust_right != null: _dust_right.emitting = false
		if _brake_smoke != null: _brake_smoke.emitting = false
		return
	var spd_abs: float = absf(signed_speed)
	var dry_dirt: bool = (surface_type == "gravel" or surface_type == "grass") and _rain_intensity < 0.35
	var emit_dust: bool = dry_dirt and spd_abs > 3.0
	if _dust_left != null:
		_dust_left.emitting = emit_dust
		_dust_left.initial_velocity_max = lerpf(1.2, 3.6, clampf(spd_abs / 18.0, 0.0, 1.0))
	if _dust_right != null:
		_dust_right.emitting = emit_dust
		_dust_right.initial_velocity_max = lerpf(1.2, 3.6, clampf(spd_abs / 18.0, 0.0, 1.0))
	if _brake_smoke != null:
		_brake_smoke.emitting = (braking_on and spd_abs > 4.2 and _wetness < 0.7) or sliding

func _update_suspension(dt: float, long_accel: float, lat_v: float, steer: float, throttle: float) -> void:
	if _chassis_pivot == null or _wheel_pivots.size() < 4:
		return
	var wheel_local: Array[Vector2] = [
		Vector2(-TRACK_HALF_FRONT, -WHEELBASE_HALF),
		Vector2( TRACK_HALF_FRONT, -WHEELBASE_HALF),
		Vector2(-TRACK_HALF_REAR,   WHEELBASE_HALF),
		Vector2( TRACK_HALF_REAR,   WHEELBASE_HALF)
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
	var terrain_roll: float = atan2(right_h - left_h, TRACK_HALF_FRONT * 2.0)
	# Muscle car squat on launch, dive on braking, controlled body roll
	var dyn_pitch: float = clampf(-long_accel * 0.0056, -0.065, 0.065)
	var dyn_roll: float = clampf((steer * signed_speed * 0.010) - lat_v * 0.0065, -0.062, 0.062)
	_chassis_pitch = lerpf(_chassis_pitch, clampf(terrain_pitch + dyn_pitch, deg_to_rad(-14.0), deg_to_rad(14.0)), minf(1.0, dt * 10.0))
	_chassis_roll = lerpf(_chassis_roll, clampf(terrain_roll + dyn_roll, deg_to_rad(-10.0), deg_to_rad(10.0)), minf(1.0, dt * 10.0))

	# Subtle classic V8 idle rumble micro-tremor (zero bounce)
	var vib_amp: float = (0.0024 + 0.0020 * throttle) if (is_occupied and fx_enabled) else 0.0
	_chassis_pivot.position.y = sin(_engine_vib_t * 54.0) * vib_amp
	_chassis_pivot.rotation = Vector3(_chassis_pitch, 0.0, _chassis_roll)

	for i in range(4):
		var target_y: float = clampf((hs[i] - position.y) + WHEEL_RADIUS, WHEEL_RADIUS - 0.13, WHEEL_RADIUS + 0.14)
		_susp_offsets[i] = lerpf(_susp_offsets[i], target_y, minf(1.0, dt * 16.0))
		_wheel_pivots[i].position.y = _susp_offsets[i]
		_wheel_pivots[i].rotation.y = steer if i < 2 else 0.0
		_wheel_spin_nodes[i].rotation.x = wheel_spin
		if i < _strut_nodes.size():
			_strut_nodes[i].position.y = (_susp_offsets[i] + 0.68) * 0.5

func _update_audio(throttle: float, reverse_in: float) -> void:
	if _engine_audio != null and is_occupied:
		var rpm: float = get_rpm_ratio()
		_engine_audio.pitch_scale = lerpf(0.68, 2.05, rpm)
		var load_boost: float = 5.0 if (throttle > 0.1 or reverse_in > 0.1) else 0.0
		_engine_audio.volume_db = lerpf(-15.0, -7.0, rpm) + load_boost * 0.5
	if _tire_audio != null and is_occupied:
		var spd_f: float = clampf(absf(signed_speed) / 16.0, 0.0, 1.0)
		if spd_f > 0.08:
			if not _tire_audio.playing:
				_tire_audio.play()
			var surf_gain: float = 0.0 if surface_type == "asphalt" else (4.0 if surface_type == "gravel" else (5.0 if surface_type == "water" else 2.5))
			var wet_hiss: float = _wetness * 3.5 if surface_type != "water" else 0.0
			_tire_audio.volume_db = lerpf(-29.0, -13.0, spd_f) + surf_gain + wet_hiss
			_tire_audio.pitch_scale = lerpf(0.65, 1.48, spd_f) + _rain_intensity * 0.08
		else:
			_tire_audio.stop()
