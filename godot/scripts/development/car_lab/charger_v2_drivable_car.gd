class_name ChargerV2Source
extends Node3D

## AFTERLANE — Improved Procedural 1970 Dodge Charger R/T
## Pure GDScript – no external GLB required.
## Significantly more detailed than the original box-based car.
## Target: Godot 4.4.1 + Adreno 612

const WHEEL_RADIUS: float = 0.35
const WHEEL_WIDTH_FRONT: float = 0.25
const WHEEL_WIDTH_REAR: float = 0.32
const WHEELBASE_HALF: float = 1.44
const TRACK_HALF_FRONT: float = 0.84
const TRACK_HALF_REAR: float = 0.86
const INTERACT_RANGE: float = 4.1

const MAX_SPEED_ASPHALT: float = 24.5
const MAX_SPEED_GRAVEL: float = 17.8
const MAX_SPEED_GRASS: float = 13.8
const MAX_REVERSE_SPEED: float = 7.4
const ACCEL_RATE: float = 10.6
const BRAKE_RATE: float = 15.0
const HANDBRAKE_RATE: float = 18.5
const REVERSE_ACCEL: float = 5.8

const STEER_LOW_RAD: float = 0.56
const STEER_HIGH_RAD: float = 0.16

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
var indicator_mode: int = 0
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
var _steering_wheel: Node3D
var _wheel_pivots: Array[Node3D] = []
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
var _night_factor: float = 0.25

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


func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_mesh_count += 1
	return mi


func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, cast_shadow: bool = true) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _add_mesh(parent, bm, pos, mat, cast_shadow)


func _add_cyl(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, height: float, segs: int, mat: Material, cast_shadow: bool = true) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = height
	cm.radial_segments = segs
	return _add_mesh(parent, cm, pos, mat, cast_shadow)


# ============================================================
# DETAILED PROCEDURAL 1970 CHARGER R/T
# ============================================================
func _build_visual_car() -> void:
	_chassis_pivot = Node3D.new()
	_chassis_pivot.name = "ChassisPivot"
	add_child(_chassis_pivot)

	# ---------- Materials ----------
	_body_mat = _make_car_mat(Color(0.028, 0.030, 0.035), 0.11, 0.85, true, true)
	_body_mat.clearcoat_enabled = true
	_body_mat.clearcoat = 1.0
	_body_mat.clearcoat_roughness = 0.035

	_stripe_mat = _make_car_mat(Color(0.045, 0.045, 0.050), 0.68, 0.18, true)
	_body_dark_mat = _make_car_mat(Color(0.05, 0.055, 0.065), 0.42, 0.38)
	_trim_mat = _make_car_mat(Color(0.04, 0.04, 0.05), 0.62, 0.28)
	_chrome_mat = _make_car_mat(Color(0.93, 0.95, 0.97), 0.07, 0.98, true)
	_dirt_mat = _make_car_mat(Color(0.18, 0.14, 0.11), 0.95, 0.02)
	_tire_mat = _make_car_mat(Color(0.04, 0.04, 0.045), 0.94, 0.02)

	_glass_mat = StandardMaterial3D.new()
	_glass_mat.albedo_color = Color(0.05, 0.09, 0.13, 0.38)
	_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_mat.roughness = 0.04
	_glass_mat.metallic = 0.65
	_glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_headlight_lens_mat = _make_emissive_mat(Color(0.96, 0.92, 0.82), Color(1.0, 0.96, 0.78), 0.0)
	_taillight_mat = _make_emissive_mat(Color(0.48, 0.03, 0.03), Color(1.0, 0.07, 0.03), 0.50)
	_center_brake_mat = _make_emissive_mat(Color(0.42, 0.03, 0.03), Color(1.0, 0.05, 0.02), 0.20)
	_reverse_mat = _make_emissive_mat(Color(0.90, 0.90, 0.88), Color(1.0, 1.0, 1.0), 0.0)
	_ind_left_mat = _make_emissive_mat(Color(0.78, 0.38, 0.05), Color(1.0, 0.58, 0.06), 0.0)
	_ind_right_mat = _make_emissive_mat(Color(0.78, 0.38, 0.05), Color(1.0, 0.58, 0.06), 0.0)
	_gauge_mat = _make_emissive_mat(Color(0.05, 0.09, 0.07), Color(1.0, 0.48, 0.10), 0.70)

	# ============================================================
	# MAIN BODY – better Charger proportions
	# ============================================================
	# Lower body / rocker
	_add_box(_chassis_pivot, Vector3(0.0, 0.38, 0.02), Vector3(1.88, 0.38, 4.48), _body_mat, true)

	# Main side panels (higher)
	_add_box(_chassis_pivot, Vector3(0.0, 0.72, 0.05), Vector3(1.92, 0.42, 4.40), _body_mat, true)

	# Front fenders
	_add_box(_chassis_pivot, Vector3(-0.92, 0.68, -1.55), Vector3(0.18, 0.48, 1.35), _body_mat, true)
	_add_box(_chassis_pivot, Vector3( 0.92, 0.68, -1.55), Vector3(0.18, 0.48, 1.35), _body_mat, true)

	# Rear haunches (muscular)
	_add_box(_chassis_pivot, Vector3(-0.95, 0.70, 1.35), Vector3(0.22, 0.52, 1.55), _body_mat, true)
	_add_box(_chassis_pivot, Vector3( 0.95, 0.70, 1.35), Vector3(0.22, 0.52, 1.55), _body_mat, true)

	# ============================================================
	# HOOD (openable) + power dome
	# ============================================================
	_hood_pivot = Node3D.new()
	_hood_pivot.name = "HoodPivot"
	_hood_pivot.position = Vector3(0.0, 0.95, -1.05)
	_chassis_pivot.add_child(_hood_pivot)

	_add_box(_hood_pivot, Vector3(0.0, 0.0, 0.0), Vector3(1.62, 0.10, 1.90), _body_mat, true)
	# Raised power dome
	_add_box(_hood_pivot, Vector3(0.0, 0.08, -0.05), Vector3(0.85, 0.12, 1.15), _body_mat, true)
	# Twin scoops
	_add_box(_hood_pivot, Vector3(-0.32, 0.14, -0.25), Vector3(0.28, 0.09, 0.55), _body_dark_mat, false)
	_add_box(_hood_pivot, Vector3( 0.32, 0.14, -0.25), Vector3(0.28, 0.09, 0.55), _body_dark_mat, false)
	# Scoop openings
	_add_box(_hood_pivot, Vector3(-0.32, 0.16, -0.48), Vector3(0.22, 0.04, 0.12), _trim_mat, false)
	_add_box(_hood_pivot, Vector3( 0.32, 0.16, -0.48), Vector3(0.22, 0.04, 0.12), _trim_mat, false)

	# ============================================================
	# ROOF + FASTBACK
	# ============================================================
	_add_box(_chassis_pivot, Vector3(0.0, 1.22, 0.45), Vector3(1.52, 0.32, 1.85), _body_mat, true)
	# Roof sides sloping into C-pillars
	_add_box(_chassis_pivot, Vector3(-0.72, 1.08, 1.25), Vector3(0.22, 0.48, 1.05), _body_mat, true).rotation.z = deg_to_rad(18)
	_add_box(_chassis_pivot, Vector3( 0.72, 1.08, 1.25), Vector3(0.22, 0.48, 1.05), _body_mat, true).rotation.z = deg_to_rad(-18)

	# ============================================================
	# FRONT END
	# ============================================================
	# Chrome bumper
	_add_box(_chassis_pivot, Vector3(0.0, 0.36, -2.32), Vector3(1.95, 0.22, 0.18), _chrome_mat, true)
	# Lower chin
	_add_box(_chassis_pivot, Vector3(0.0, 0.22, -2.25), Vector3(1.75, 0.14, 0.22), _body_dark_mat, false)

	# Blackout grille
	_add_box(_chassis_pivot, Vector3(0.0, 0.62, -2.25), Vector3(1.58, 0.34, 0.10), _body_dark_mat, false)
	# Horizontal grille bars
	for i in range(8):
		var gy := 0.48 + i * 0.032
		_add_box(_chassis_pivot, Vector3(0.0, gy, -2.28), Vector3(1.50, 0.010, 0.035), _trim_mat, false)

	# Quad round headlights with chrome bezels
	for sx in [-1.0, 1.0]:
		for ox in [0.40, 0.68]:
			var bezel := _add_cyl(_chassis_pivot, Vector3(sx * ox, 0.62, -2.30), 0.095, 0.095, 0.055, 14, _chrome_mat, false)
			bezel.rotation.x = PI * 0.5
			var lens := _add_cyl(_chassis_pivot, Vector3(sx * ox, 0.62, -2.33), 0.078, 0.078, 0.028, 14, _headlight_lens_mat, false)
			lens.rotation.x = PI * 0.5

	# Front indicators
	_add_box(_chassis_pivot, Vector3(-0.72, 0.38, -2.30), Vector3(0.18, 0.08, 0.04), _ind_left_mat, false)
	_add_box(_chassis_pivot, Vector3( 0.72, 0.38, -2.30), Vector3(0.18, 0.08, 0.04), _ind_right_mat, false)

	# ============================================================
	# REAR END
	# ============================================================
	_add_box(_chassis_pivot, Vector3(0.0, 0.40, 2.35), Vector3(1.95, 0.26, 0.18), _chrome_mat, true)
	# Full-width horizontal taillight
	_add_box(_chassis_pivot, Vector3(0.0, 0.68, 2.30), Vector3(1.72, 0.24, 0.10), _taillight_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.68, 2.34), Vector3(0.06, 0.26, 0.04), _chrome_mat, false)
	# Reverse lights
	_add_box(_chassis_pivot, Vector3(-0.45, 0.38, 2.32), Vector3(0.22, 0.08, 0.04), _reverse_mat, false)
	_add_box(_chassis_pivot, Vector3( 0.45, 0.38, 2.32), Vector3(0.22, 0.08, 0.04), _reverse_mat, false)

	# Quad exhaust tips
	for sx in [-1.0, 1.0]:
		for ox in [-0.08, 0.08]:
			var tip := _add_cyl(_chassis_pivot, Vector3(sx * 0.58 + ox, 0.22, 2.42), 0.038, 0.040, 0.18, 10, _chrome_mat, false)
			tip.rotation.x = PI * 0.5

	# ============================================================
	# GLASS
	# ============================================================
	_add_box(_chassis_pivot, Vector3(0.0, 1.08, -0.55), Vector3(1.48, 0.52, 0.07), _glass_mat, false) # windshield
	_add_box(_chassis_pivot, Vector3(0.0, 1.15, 1.20), Vector3(1.40, 0.38, 0.07), _glass_mat, false) # rear
	_add_box(_chassis_pivot, Vector3(-0.96, 0.98, 0.15), Vector3(0.05, 0.45, 1.60), _glass_mat, false)
	_add_box(_chassis_pivot, Vector3( 0.96, 0.98, 0.15), Vector3(0.05, 0.45, 1.60), _glass_mat, false)

	# ============================================================
	# SIDE DETAILS
	# ============================================================
	# Chrome beltline
	_add_box(_chassis_pivot, Vector3(-0.98, 0.78, 0.0), Vector3(0.025, 0.035, 3.8), _chrome_mat, false)
	_add_box(_chassis_pivot, Vector3( 0.98, 0.78, 0.0), Vector3(0.025, 0.035, 3.8), _chrome_mat, false)

	# Door handles
	_add_box(_chassis_pivot, Vector3(-1.00, 0.72, 0.35), Vector3(0.04, 0.04, 0.14), _chrome_mat, false)
	_add_box(_chassis_pivot, Vector3( 1.00, 0.72, 0.35), Vector3(0.04, 0.04, 0.14), _chrome_mat, false)

	# Side mirrors
	_add_box(_chassis_pivot, Vector3(-1.05, 0.95, -0.55), Vector3(0.12, 0.06, 0.08), _body_dark_mat, false)
	_add_box(_chassis_pivot, Vector3( 1.05, 0.95, -0.55), Vector3(0.12, 0.06, 0.08), _body_dark_mat, false)

	# ============================================================
	# INTERIOR
	# ============================================================
	# Floor
	_add_box(_chassis_pivot, Vector3(0.0, 0.32, 0.05), Vector3(1.55, 0.08, 2.6), _body_dark_mat, false)

	# Driver seat
	_add_box(_chassis_pivot, Vector3(-0.41, 0.42, 0.18), Vector3(0.46, 0.16, 0.52), _trim_mat, false)
	_add_box(_chassis_pivot, Vector3(-0.41, 0.72, 0.42), Vector3(0.46, 0.48, 0.12), _trim_mat, false)
	# Passenger seat
	_add_box(_chassis_pivot, Vector3( 0.41, 0.42, 0.18), Vector3(0.46, 0.16, 0.52), _trim_mat, false)
	_add_box(_chassis_pivot, Vector3( 0.41, 0.72, 0.42), Vector3(0.46, 0.48, 0.12), _trim_mat, false)

	# Dashboard
	_add_box(_chassis_pivot, Vector3(0.0, 0.82, -0.62), Vector3(1.55, 0.20, 0.38), _trim_mat, false)
	# Gauge pods
	_add_cyl(_chassis_pivot, Vector3(-0.48, 0.86, -0.48), 0.07, 0.07, 0.04, 12, _chrome_mat, false).rotation.x = PI * 0.5
	_add_cyl(_chassis_pivot, Vector3(-0.32, 0.86, -0.48), 0.07, 0.07, 0.04, 12, _chrome_mat, false).rotation.x = PI * 0.5
	_add_cyl(_chassis_pivot, Vector3(-0.48, 0.86, -0.46), 0.055, 0.055, 0.02, 12, _gauge_mat, false).rotation.x = PI * 0.5
	_add_cyl(_chassis_pivot, Vector3(-0.32, 0.86, -0.46), 0.055, 0.055, 0.02, 12, _gauge_mat, false).rotation.x = PI * 0.5

	# Center console + shifter
	_add_box(_chassis_pivot, Vector3(0.0, 0.48, -0.05), Vector3(0.22, 0.22, 1.05), _trim_mat, false)
	_add_box(_chassis_pivot, Vector3(0.0, 0.68, -0.15), Vector3(0.04, 0.22, 0.04), _chrome_mat, false)

	# Steering wheel
	_steering_wheel = Node3D.new()
	_steering_wheel.position = STEERING_WHEEL_LOCAL
	_steering_wheel.rotation.x = deg_to_rad(-22.0)
	_chassis_pivot.add_child(_steering_wheel)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.148
	torus.outer_radius = 0.172
	torus.rings = 18
	torus.ring_segments = 12
	var sw := _add_mesh(_steering_wheel, torus, Vector3.ZERO, _chrome_mat, false)
	sw.rotation.x = PI * 0.5
	# Spokes
	_add_box(_steering_wheel, Vector3(0.0, 0.0, 0.0), Vector3(0.28, 0.025, 0.02), _chrome_mat, false)
	_add_box(_steering_wheel, Vector3(0.0, -0.07, 0.0), Vector3(0.025, 0.12, 0.02), _chrome_mat, false)

	# ============================================================
	# ENGINE BAY (visible when hood open)
	# ============================================================
	var eng_root := Node3D.new()
	eng_root.name = "EngineBay"
	eng_root.position = Vector3(0.0, 0.55, -1.35)
	_chassis_pivot.add_child(eng_root)

	# Engine block
	_add_box(eng_root, Vector3(0.0, 0.0, 0.0), Vector3(0.55, 0.38, 0.75), _make_car_mat(Color(0.75, 0.28, 0.08), 0.45, 0.25), false)
	# Valve covers
	_add_box(eng_root, Vector3(-0.22, 0.22, 0.0), Vector3(0.18, 0.10, 0.68), _chrome_mat, false)
	_add_box(eng_root, Vector3( 0.22, 0.22, 0.0), Vector3(0.18, 0.10, 0.68), _chrome_mat, false)
	# Intake / supercharger silhouette
	_add_box(eng_root, Vector3(0.0, 0.32, -0.05), Vector3(0.32, 0.18, 0.45), _chrome_mat, false)
	_add_box(eng_root, Vector3(0.0, 0.42, -0.25), Vector3(0.28, 0.12, 0.22), _make_car_mat(Color(0.8, 0.1, 0.08), 0.35, 0.2), false)

	# ============================================================
	# WHEELS (detailed)
	# ============================================================
	var wheel_positions: Array[Vector3] = [
		Vector3(-TRACK_HALF_FRONT, WHEEL_RADIUS, -WHEELBASE_HALF),
		Vector3( TRACK_HALF_FRONT, WHEEL_RADIUS, -WHEELBASE_HALF),
		Vector3(-TRACK_HALF_REAR,  WHEEL_RADIUS,  WHEELBASE_HALF),
		Vector3( TRACK_HALF_REAR,  WHEEL_RADIUS,  WHEELBASE_HALF)
	]

	_wheel_pivots.clear()
	_wheel_spin_nodes.clear()

	for i in range(4):
		var pivot := Node3D.new()
		pivot.name = "WheelPivot_%d" % i
		pivot.position = wheel_positions[i]
		add_child(pivot)
		_wheel_pivots.append(pivot)

		var spin := Node3D.new()
		spin.name = "Spin"
		pivot.add_child(spin)
		_wheel_spin_nodes.append(spin)

		var w: float = WHEEL_WIDTH_FRONT if i < 2 else WHEEL_WIDTH_REAR

		# Tire
		var tire := CylinderMesh.new()
		tire.top_radius = WHEEL_RADIUS
		tire.bottom_radius = WHEEL_RADIUS
		tire.height = w
		tire.radial_segments = 20
		_add_mesh(spin, tire, Vector3.ZERO, _tire_mat, false).rotation.z = PI * 0.5

		# Rim
		var rim := CylinderMesh.new()
		rim.top_radius = WHEEL_RADIUS * 0.58
		rim.bottom_radius = WHEEL_RADIUS * 0.58
		rim.height = w * 0.55
		rim.radial_segments = 16
		_add_mesh(spin, rim, Vector3.ZERO, _chrome_mat, false).rotation.z = PI * 0.5

		# Center hub
		var hub := CylinderMesh.new()
		hub.top_radius = WHEEL_RADIUS * 0.18
		hub.bottom_radius = WHEEL_RADIUS * 0.18
		hub.height = w * 0.35
		hub.radial_segments = 12
		_add_mesh(spin, hub, Vector3.ZERO, _chrome_mat, false).rotation.z = PI * 0.5

		# Simple 5-spoke look
		for s in range(5):
			var a: float = float(s) * TAU / 5.0
			var spoke := _add_box(spin, Vector3(cos(a) * 0.12, sin(a) * 0.12, 0.0), Vector3(0.04, 0.18, 0.03), _chrome_mat, false)
			spoke.rotation.z = a

	# ============================================================
	# HEADLIGHTS
	# ============================================================
	_headlight_l = _make_headlight(Vector3(-0.54, 0.62, -2.38))
	_headlight_r = _make_headlight(Vector3( 0.54, 0.62, -2.38))
	_chassis_pivot.add_child(_headlight_l)
	_chassis_pivot.add_child(_headlight_r)

	var halo_mat := StandardMaterial3D.new()
	halo_mat.albedo_color = Color(1.0, 0.94, 0.78, 0.18)
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var hmesh := QuadMesh.new()
	hmesh.size = Vector2(0.70, 0.36)
	_headlight_halo_l = _add_mesh(_chassis_pivot, hmesh, Vector3(-0.54, 0.62, -2.36), halo_mat, false)
	_headlight_halo_l.visible = false
	_headlight_halo_r = _add_mesh(_chassis_pivot, hmesh, Vector3( 0.54, 0.62, -2.36), halo_mat, false)
	_headlight_halo_r.visible = false

	_mesh_count = 0
	_count_meshes_recursive(_chassis_pivot)

	if MicroGeometrySystem:
		MicroGeometrySystem.register_asset_stats("muscle_car", {
			"source": "improved_procedural_charger_v2",
			"total_mesh_nodes": _mesh_count,
			"hood_openable": true,
			"note": "More detailed pure-code 1970 Charger R/T"
		})


func _count_meshes_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		_mesh_count += 1
	for c in node.get_children():
		_count_meshes_recursive(c)


# ============================================================
# EFFECTS + AUDIO (unchanged)
# ============================================================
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


# ============================================================
# PUBLIC API
# ============================================================
func toggle_hood() -> bool:
	hood_open = not hood_open
	if _hood_pivot != null:
		if _hood_tween != null:
			_hood_tween.kill()
		_hood_tween = create_tween()
		var target_rx: float = deg_to_rad(58.0) if hood_open else 0.0
		_hood_tween.tween_property(_hood_pivot, "rotation:x", target_rx, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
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
		if _dust_left: _dust_left.emitting = false
		if _dust_right: _dust_right.emitting = false
		if _brake_smoke: _brake_smoke.emitting = false
	if _engine_audio:
		if occupied:
			if not _engine_audio.playing: _engine_audio.play()
		else:
			_engine_audio.stop()
	if _tire_audio and not occupied:
		_tire_audio.stop()


func set_effects_enabled(enabled: bool) -> void:
	fx_enabled = enabled
	if not enabled:
		if _dust_left: _dust_left.emitting = false
		if _dust_right: _dust_right.emitting = false
		if _brake_smoke: _brake_smoke.emitting = false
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
	if _ind_left_mat:
		_ind_left_mat.emission_enabled = l_on
		_ind_left_mat.emission_energy_multiplier = 3.0 if l_on else 0.0
	if _ind_right_mat:
		_ind_right_mat.emission_enabled = r_on
		_ind_right_mat.emission_energy_multiplier = 3.0 if r_on else 0.0


func set_day_factor(day_f: float) -> void:
	_night_factor = clampf(1.0 - day_f, 0.0, 1.0)
	if _headlight_l:
		var e: float = lerpf(3.0, 5.8, _night_factor)
		_headlight_l.light_energy = e
		_headlight_r.light_energy = e
	if _gauge_mat:
		_gauge_mat.emission_energy_multiplier = lerpf(0.35, 1.55, _night_factor) if is_occupied else 0.08


func toggle_headlights(allow_spotlights: bool) -> bool:
	headlights_on = not headlights_on
	_update_headlight_visuals(allow_spotlights)
	return headlights_on


func apply_quality_lights(allow_spotlights: bool) -> void:
	_update_headlight_visuals(allow_spotlights)


func _update_headlight_visuals(allow_spotlights: bool) -> void:
	if _headlight_lens_mat:
		_headlight_lens_mat.emission_enabled = headlights_on
		_headlight_lens_mat.emission_energy_multiplier = lerpf(2.4, 3.8, _night_factor) if headlights_on else 0.0
	var show_spots: bool = headlights_on and allow_spotlights
	if _headlight_l: _headlight_l.visible = show_spots
	if _headlight_r: _headlight_r.visible = show_spots
	var show_halo: bool = headlights_on and fx_enabled
	if _headlight_halo_l: _headlight_halo_l.visible = show_halo
	if _headlight_halo_r: _headlight_halo_r.visible = show_halo


func apply_weather(wetness: float, rain_intensity: float) -> void:
	_wetness = clampf(wetness, 0.0, 1.0)
	_rain_intensity = clampf(rain_intensity, 0.0, 1.0)
	if _body_mat:
		var d: float = lerpf(1.0, 0.78, _wetness)
		_body_mat.albedo_color = Color(0.028 * d, 0.030 * d, 0.035 * d)
		_body_mat.roughness = lerpf(0.11, 0.04, _wetness)
		_body_mat.clearcoat_roughness = lerpf(0.035, 0.015, _wetness)
	if _tire_mat:
		_tire_mat.roughness = lerpf(0.94, 0.35, _wetness)
	if _glass_mat:
		_glass_mat.roughness = lerpf(0.04, 0.015, _wetness)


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
	if signed_speed < -0.35: return "R"
	if absf(signed_speed) <= 0.35: return "N"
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


# ============================================================
# PHYSICS (full original system preserved)
# ============================================================
func step_physics(delta: float, throttle: float, brake: float, reverse_in: float, steer_input: float, handbrake: float = 0.0) -> void:
	if layout == null: return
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
	if not is_occupied: roll_drag = 3.8
	fwd_v -= fwd_v * minf(1.0, roll_drag * dt)
	if absf(fwd_v) < 0.06 and throttle < 0.01 and reverse_in < 0.01:
		fwd_v = 0.0

	var lat_force: float = -lat_v * grip
	lat_v += lat_force * dt

	velocity_xz = fwd * fwd_v + right * lat_v
	signed_speed = fwd_v

	var new_pos: Vector3 = position + Vector3(velocity_xz.x, 0.0, velocity_xz.y) * dt
	var ground_y: float = WorldLayout.sample_support_height(new_pos.x, new_pos.z)
	new_pos.y = ground_y + (0.04 if WorldLayout.is_on_paved_road(new_pos.x, new_pos.z) else 0.0)

	if layout.is_point_blocked(Vector2(new_pos.x, new_pos.z), 1.1):
		velocity_xz *= 0.25
		_last_hit_cooldown = 0.35
	else:
		position = new_pos

	vehicle_yaw += steer_angle * (fwd_v * 0.85) * dt
	rotation.y = vehicle_yaw

	wheel_spin += signed_speed / WHEEL_RADIUS * dt
	_update_suspension(dt, fwd_v, lat_v, steer_angle, handbrake)

	var dust_on: bool = fx_enabled and is_occupied and absf(signed_speed) > 3.5 and (surface_type == "gravel" or surface_type == "grass")
	if _dust_left: _dust_left.emitting = dust_on
	if _dust_right: _dust_right.emitting = dust_on
	var smoke_on: bool = fx_enabled and is_occupied and (_brake_smooth > 0.6 or _handbrake_smooth > 0.5) and absf(signed_speed) > 4.0
	if _brake_smoke: _brake_smoke.emitting = smoke_on

	if _engine_audio and is_occupied:
		_engine_audio.pitch_scale = lerpf(0.75, 1.55, get_rpm_ratio())
	if _tire_audio:
		if absf(signed_speed) > 2.0 and is_occupied:
			if not _tire_audio.playing: _tire_audio.play()
			_tire_audio.pitch_scale = lerpf(0.7, 1.3, clampf(absf(signed_speed) / 20.0, 0.0, 1.0))
		else:
			_tire_audio.stop()


func _update_suspension(dt: float, fwd_v: float, lat_v: float, steer: float, hb: float) -> void:
	var target_pitch: float = clampf(-fwd_v * 0.008, -0.06, 0.08)
	var target_roll: float = clampf(-lat_v * 0.012 - steer * 0.15, -0.09, 0.09)
	_chassis_pitch = lerpf(_chassis_pitch, target_pitch, minf(1.0, dt * 6.0))
	_chassis_roll = lerpf(_chassis_roll, target_roll, minf(1.0, dt * 7.0))

	if _chassis_pivot:
		_chassis_pivot.rotation.x = _chassis_pitch
		_chassis_pivot.rotation.z = _chassis_roll

	for i in range(_wheel_spin_nodes.size()):
		var spin_node: Node3D = _wheel_spin_nodes[i]
		spin_node.rotation.x = wheel_spin
		if i < 2:
			_wheel_pivots[i].rotation.y = steer_angle
