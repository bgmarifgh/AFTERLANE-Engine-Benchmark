class_name MuscleCarMesh
extends RefCounted

## Procedural sculpted classic American muscle car geometry builder (1969-70 fastback coupe).
## Uses SurfaceTool cross-section lofting & curved wheel-arch flares so the body reads as a
## genuine sculpted fastback muscle car instead of primitive BoxMesh placeholders.
## Mobile-friendly: batches body panels into a small number of draw calls with vertex weathering
## (lower rocker road dust, subtle edge wear) — zero extra texture samplers for Adreno 612.

const CAR_LEN_HALF: float = 2.40
const BODY_HALF_W: float = 0.96
const WHEEL_R: float = 0.35
const WB_HALF: float = 1.44
const TRACK_F: float = 0.84
const TRACK_R: float = 0.85

# Weathering helper: subtle warm road dust on lower rockers & bumper aprons
static func _dust_color(base: Color, y: float, z_abs: float) -> Color:
	var low_t: float = clampf((0.46 - y) / 0.24, 0.0, 1.0)
	var end_t: float = clampf((z_abs - 1.75) / 0.65, 0.0, 1.0) * 0.45
	var dust_w: float = clampf(low_t * 0.52 + end_t * low_t, 0.0, 0.58)
	var dust := Color(0.28, 0.24, 0.19)
	return base.lerp(dust, dust_w)

static func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc: Color, cd: Color, double_sided: bool = false) -> void:
	st.set_color(ca); st.add_vertex(a)
	st.set_color(cb); st.add_vertex(b)
	st.set_color(cc); st.add_vertex(c)
	st.set_color(ca); st.add_vertex(a)
	st.set_color(cc); st.add_vertex(c)
	st.set_color(cd); st.add_vertex(d)
	if double_sided:
		st.set_color(ca); st.add_vertex(a)
		st.set_color(cc); st.add_vertex(c)
		st.set_color(cb); st.add_vertex(b)
		st.set_color(ca); st.add_vertex(a)
		st.set_color(cd); st.add_vertex(d)
		st.set_color(cc); st.add_vertex(c)

static func _add_grid_strip(st: SurfaceTool, rings: Array, base_col: Color, closed_loop: bool = false, dust_on: bool = true) -> void:
	var n_r: int = rings.size()
	if n_r < 2:
		return
	var n_p: int = (rings[0] as Array).size()
	var seg_count: int = n_p if closed_loop else (n_p - 1)
	for i in range(n_r - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for j in range(seg_count):
			var jn: int = (j + 1) % n_p
			var a: Vector3 = r0[j]
			var b: Vector3 = r0[jn]
			var c: Vector3 = r1[jn]
			var d: Vector3 = r1[j]
			var ca: Color = _dust_color(base_col, a.y, absf(a.z)) if dust_on else base_col
			var cb: Color = _dust_color(base_col, b.y, absf(b.z)) if dust_on else base_col
			var cc: Color = _dust_color(base_col, c.y, absf(c.z)) if dust_on else base_col
			var cd: Color = _dust_color(base_col, d.y, absf(d.z)) if dust_on else base_col
			_add_quad(st, a, b, c, d, ca, cb, cc, cd, false)

static func _arch_lift(z: float, z_center: float, r_arch: float, max_y: float) -> float:
	var dz: float = absf(z - z_center)
	if dz >= r_arch:
		return 0.0
	var t: float = sqrt(maxf(0.0, 1.0 - (dz / r_arch) * (dz / r_arch)))
	return max_y * t

static func _haunch_flare(z: float) -> float:
	# Classic coke-bottle muscular haunches peaking over rear wheels and subtle front fenders
	var rear_bump: float = exp(-pow((z - WB_HALF) / 0.68, 2.0)) * 0.085
	var rear_hip: float = exp(-pow((z - 0.92) / 0.56, 2.0)) * 0.042
	var front_bump: float = exp(-pow((z + WB_HALF) / 0.58, 2.0)) * 0.052
	var waist_tuck: float = -exp(-pow((z - 0.05) / 0.62, 2.0)) * 0.032
	return rear_bump + rear_hip + front_bump + waist_tuck

static func _finish_st(st: SurfaceTool, smooth: bool = true) -> ArrayMesh:
	if smooth:
		st.generate_normals()
	else:
		st.generate_normals()
	return st.commit()

static func build_body_shell() -> ArrayMesh:
	## Sculpted classic muscle car outer body: coke-bottle flanks, flared wheel arches,
	## long sloped hood w/ raised power-dome, fastback deck, and rounded front/rear valences.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := Color.WHITE

	# High-density longitudinal stations from front nose (-2.30) to rear tail (+2.30)
	var zs: Array[float] = [
		-2.30, -2.20, -2.08, -1.94, -1.78, -1.62, -1.44, -1.26, -1.08, -0.90,
		-0.72, -0.50, -0.26, -0.02,  0.22,  0.48,  0.72,  0.94,  1.12,  1.28,
		 1.44,  1.60,  1.76,  1.92,  2.06,  2.18,  2.30
	]

	var left_rings: Array = []
	var right_rings: Array = []
	var hood_rings: Array = []
	var trunk_rings: Array = []

	for z in zs:
		var zf: float = z
		# Subtle nose & tail planform taper (aggressive wide stance)
		var nose_taper: float = clampf((-1.80 - zf) / 0.55, 0.0, 1.0)
		var tail_taper: float = clampf((zf - 1.85) / 0.50, 0.0, 1.0)
		var w_base: float = 0.90 + _haunch_flare(zf) - nose_taper * 0.06 - tail_taper * 0.045

		# Beltline height curve (low aggressive front, sculpted rising kick over rear hip!)
		var belt_y: float = 0.87
		if zf < -1.0:
			belt_y = lerpf(0.87, 0.78, clampf((-1.0 - zf) / 1.30, 0.0, 1.0))
		elif zf > 0.35:
			var hip_rise: float = exp(-pow((zf - 1.18) / 0.52, 2.0)) * 0.055
			var tail_drop: float = clampf((zf - 1.65) / 0.65, 0.0, 1.0) * 0.075
			belt_y = 0.87 + hip_rise - tail_drop

		# Lower rocker cutout for wheel arches
		var f_arch: float = _arch_lift(zf, -WB_HALF, 0.44, 0.40)
		var r_arch: float = _arch_lift(zf,  WB_HALF, 0.46, 0.42)
		var rocker_y: float = 0.27 + maxf(f_arch, r_arch)
		if zf < -2.02:
			rocker_y = maxf(rocker_y, 0.33 + clampf((-2.02 - zf) / 0.28, 0.0, 1.0) * 0.06)
		if zf > 2.02:
			rocker_y = maxf(rocker_y, 0.32 + clampf((zf - 2.02) / 0.28, 0.0, 1.0) * 0.07)

		# 5-point curved flank profile from bottom edge -> hip crease -> upper fender crown
		var mid_y: float = lerpf(rocker_y, belt_y, 0.46)
		var crease_y: float = lerpf(rocker_y, belt_y, 0.78)
		var w_low: float = w_base - 0.055
		var w_mid: float = w_base + 0.025
		var w_crease: float = w_base + 0.012
		var w_top: float = w_base - 0.058

		# Right side (bottom -> top) and Left side (bottom -> top)
		right_rings.append([
			Vector3(w_low, rocker_y, zf),
			Vector3(w_mid, mid_y, zf),
			Vector3(w_crease, crease_y, zf),
			Vector3(w_top, belt_y, zf),
			Vector3(w_top - 0.07, belt_y + 0.028, zf)
		])
		left_rings.append([
			Vector3(-w_top + 0.07, belt_y + 0.028, zf),
			Vector3(-w_top, belt_y, zf),
			Vector3(-w_crease, crease_y, zf),
			Vector3(-w_mid, mid_y, zf),
			Vector3(-w_low, rocker_y, zf)
		])

	# Reverse winding for right side so normals point strictly outward (+X)
	for i in range(right_rings.size() - 1):
		var r0: Array = right_rings[i]
		var r1: Array = right_rings[i + 1]
		for j in range(r0.size() - 1):
			var a: Vector3 = r0[j]
			var b: Vector3 = r1[j]
			var c: Vector3 = r1[j + 1]
			var d: Vector3 = r0[j + 1]
			_add_quad(st, a, b, c, d, _dust_color(base, a.y, absf(a.z)), _dust_color(base, b.y, absf(b.z)), _dust_color(base, c.y, absf(c.z)), _dust_color(base, d.y, absf(d.z)))
	for i in range(left_rings.size() - 1):
		var r0: Array = left_rings[i]
		var r1: Array = left_rings[i + 1]
		for j in range(r0.size() - 1):
			var a: Vector3 = r0[j]
			var b: Vector3 = r1[j]
			var c: Vector3 = r1[j + 1]
			var d: Vector3 = r0[j + 1]
			_add_quad(st, a, b, c, d, _dust_color(base, a.y, absf(a.z)), _dust_color(base, b.y, absf(b.z)), _dust_color(base, c.y, absf(c.z)), _dust_color(base, d.y, absf(d.z)))

	# Hood deck is now built separately via build_hood_panel() so it hinges open cleanly to reveal the V8 engine bay!
	# Add subtle recessed engine-bay drip ledges along inner fender tops.
	for sx in [-1.0, 1.0]:
		var ledge_r0: Array = [Vector3(sx * 0.80, 0.87, -0.88), Vector3(sx * 0.72, 0.85, -0.88)]
		var ledge_r1: Array = [Vector3(sx * 0.76, 0.78, -2.20), Vector3(sx * 0.68, 0.76, -2.20)]
		_add_grid_strip(st, [ledge_r0, ledge_r1] if sx > 0.0 else [ledge_r1, ledge_r0], Color(0.14, 0.14, 0.15), false, false)

	# Upper cowl panel between hood and windshield
	var cowl_r0: Array = [Vector3(-0.80, 0.90, -0.88), Vector3(0.0, 0.92, -0.88), Vector3(0.80, 0.90, -0.88)]
	var cowl_r1: Array = [Vector3(-0.77, 0.91, -0.78), Vector3(0.0, 0.93, -0.78), Vector3(0.77, 0.91, -0.78)]
	_add_grid_strip(st, [cowl_r0, cowl_r1], base, false, false)

	# Rear deck / trunk (+1.56 to +2.28) flowing seamlessly into tail & subtle lip kick
	var trunk_zs: Array[float] = [1.52, 1.72, 1.94, 2.14, 2.28]
	for z in trunk_zs:
		var zf: float = z
		var t_back: float = clampf((zf - 1.52) / 0.76, 0.0, 1.0)
		var ty: float = lerpf(0.905, 0.825, t_back)
		var hw: float = lerpf(0.80, 0.79, t_back)
		trunk_rings.append([
			Vector3(-hw, ty, zf),
			Vector3(-0.36, ty + 0.020, zf),
			Vector3( 0.0,  ty + 0.026, zf),
			Vector3( 0.36, ty + 0.020, zf),
			Vector3( hw, ty, zf)
		])
	_add_grid_strip(st, trunk_rings, base, false, false)

	# Curved Fastback Roof Canopy + Wide Muscle C-Pillar Flying Buttresses!
	# Roof outer peak = 1.425 m (inner headliner ~1.375 m -> generous headroom for seated survivor!)
	var roof_zs: Array[float] = [-0.26, 0.02, 0.34, 0.66, 0.96]
	var roof_rings: Array = []
	for z in roof_zs:
		var zf: float = z
		var arch_z: float = -pow((zf - 0.24) / 0.92, 2.0) * 0.055
		var ry: float = 1.415 + arch_z
		var rw: float = lerpf(0.68, 0.66, clampf((zf + 0.26) / 1.22, 0.0, 1.0))
		roof_rings.append([
			Vector3(-rw - 0.04, ry - 0.045, zf),
			Vector3(-rw * 0.62, ry - 0.008, zf),
			Vector3( 0.0,       ry + 0.012, zf),
			Vector3( rw * 0.62, ry - 0.008, zf),
			Vector3( rw + 0.04, ry - 0.045, zf)
		])
	_add_grid_strip(st, roof_rings, base, false, false)

	# Roof inner headliner (slightly lower, faces down) so cabin looks finished from inside & low angles
	var hl_rings: Array = []
	for z in roof_zs:
		var zf: float = z
		var arch_z: float = -pow((zf - 0.24) / 0.92, 2.0) * 0.050
		var ry: float = 1.375 + arch_z
		hl_rings.append([Vector3(0.66, ry - 0.03, zf), Vector3(0.0, ry, zf), Vector3(-0.66, ry - 0.03, zf)])
	_add_grid_strip(st, hl_rings, Color(0.18, 0.17, 0.17), false, false)

	# Sculpted swept A-pillars (windshield sides) & massive iconic fastback C-pillars (buttresses)
	for side_s in [-1.0, 1.0]:
		var s: float = side_s
		# A-pillar outer face
		var a0 := Vector3(s * 0.78, 0.90, -0.82)
		var a1 := Vector3(s * 0.72, 0.90, -0.78)
		var a2 := Vector3(s * 0.65, 1.36, -0.26)
		var a3 := Vector3(s * 0.72, 1.37, -0.26)
		if s > 0.0:
			_add_quad(st, a0, a1, a2, a3, base, base, base, base, true)
		else:
			_add_quad(st, a1, a0, a3, a2, base, base, base, base, true)

		# Fastback C-pillar / flying buttress flowing from roof edge (+0.62) cleanly down to quarter deck (+1.68)
		var cp_inner: Array[Vector3] = [
			Vector3(s * 0.65, 1.37, 0.62),
			Vector3(s * 0.64, 1.29, 0.96),
			Vector3(s * 0.67, 1.13, 1.30),
			Vector3(s * 0.74, 0.93, 1.66)
		]
		var cp_outer: Array[Vector3] = [
			Vector3(s * 0.71, 1.35, 0.56),
			Vector3(s * 0.78, 1.20, 0.96),
			Vector3(s * 0.85, 1.02, 1.34),
			Vector3(s * 0.89, 0.91, 1.72)
		]
		for k in range(3):
			if s > 0.0:
				_add_quad(st, cp_inner[k], cp_inner[k + 1], cp_outer[k + 1], cp_outer[k], base, base, base, base, true)
			else:
				_add_quad(st, cp_outer[k], cp_outer[k + 1], cp_inner[k + 1], cp_inner[k], base, base, base, base, true)

		# C-pillar side sail drop panel closing rear quarter window angle
		var sd0 := Vector3(s * 0.89, 0.90, 0.86)
		var sd1 := Vector3(s * 0.89, 0.91, 1.72)
		var sd2 := Vector3(s * 0.78, 1.20, 0.96)
		st.set_color(base); st.add_vertex(sd0)
		st.set_color(base); st.add_vertex(sd1 if s > 0.0 else sd2)
		st.set_color(base); st.add_vertex(sd2 if s > 0.0 else sd1)

	# Upper front header & brow lip flanking recessed grille opening
	_add_quad(st, Vector3(-0.84, 0.78, -2.28), Vector3(0.84, 0.78, -2.28), Vector3(0.84, 0.82, -2.20), Vector3(-0.84, 0.82, -2.20), base, base, base, base, true)
	# Front fender cheek caps closing nose flanks beside recessed grille
	for side_s in [-1.0, 1.0]:
		var s: float = side_s
		var p0 := Vector3(s * 0.84, 0.42, -2.28)
		var p1 := Vector3(s * 0.84, 0.78, -2.28)
		var p2 := Vector3(s * 0.78, 0.78, -2.14)
		var p3 := Vector3(s * 0.78, 0.42, -2.14)
		_add_quad(st, p0, p1, p2, p3, _dust_color(base, 0.42, 2.28), base, base, _dust_color(base, 0.42, 2.14), true)

	# Rear tail deck valance capping +2.30 edge around recessed taillight bezel
	_add_quad(st, Vector3(-0.86, 0.42, 2.29), Vector3(0.86, 0.42, 2.29), Vector3(0.86, 0.56, 2.28), Vector3(-0.86, 0.56, 2.28), _dust_color(base, 0.42, 2.29), _dust_color(base, 0.42, 2.29), base, base, true)
	_add_quad(st, Vector3(-0.82, 0.78, 2.29), Vector3(0.82, 0.78, 2.29), Vector3(0.82, 0.83, 2.26), Vector3(-0.82, 0.83, 2.26), base, base, base, base, true)

	# Curved Ducktail Rear Lip Spoiler (classic 1970 Charger / Trans Am flair)
	var sp_f: Array = [Vector3(-0.82, 0.84, 2.14), Vector3(0.0, 0.865, 2.16), Vector3(0.82, 0.84, 2.14)]
	var sp_t: Array = [Vector3(-0.80, 0.96, 2.29), Vector3(0.0, 0.985, 2.31), Vector3(0.80, 0.96, 2.29)]
	_add_grid_strip(st, [sp_f, sp_t], base, false, false)

	return _finish_st(st, true)

static func build_racing_stripes() -> ArrayMesh:
	## Iconic twin subtle silver-slate racing stripes hugging roof & rear deck (hood stripes live in build_hood_stripes()).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Color(0.76, 0.78, 0.80)
	for sx_c in [-0.145, 0.145]:
		var hw: float = 0.088
		var roof_zs: Array[float] = [-0.25, 0.02, 0.34, 0.66, 0.95]
		var rr: Array = []
		for z in roof_zs:
			var arch_z: float = -pow((z - 0.24) / 0.92, 2.0) * 0.055
			var y: float = 1.429 + arch_z
			rr.append([Vector3(sx_c - hw, y, z), Vector3(sx_c + hw, y, z)])
		_add_grid_strip(st, rr, c, false, false)

		var trunk_zs: Array[float] = [1.53, 1.72, 1.94, 2.13]
		var tr: Array = []
		for z in trunk_zs:
			var t_b: float = clampf((z - 1.52) / 0.76, 0.0, 1.0)
			var y: float = lerpf(0.905, 0.825, t_b) + 0.029
			tr.append([Vector3(sx_c - hw, y, z), Vector3(sx_c + hw, y, z)])
		_add_grid_strip(st, tr, c, false, false)
	return _finish_st(st, true)

static func build_hood_stripes() -> ArrayMesh:
	## Twin racing stripes in local HoodPivot space (origin at rear hinge (0.0, 0.895, -0.88)) so they lift cleanly with the hood.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Color(0.76, 0.78, 0.80)
	var hood_zs: Array[float] = [-2.25, -2.04, -1.78, -1.48, -1.16, -0.89]
	for sx_c in [-0.145, 0.145]:
		var hw: float = 0.088
		var hr: Array = []
		for z in hood_zs:
			var t_f: float = clampf((-0.88 - z) / 1.38, 0.0, 1.0)
			var by: float = lerpf(0.895, 0.79, pow(t_f, 1.25))
			var dome: float = lerpf(0.068, 0.025, clampf((z + 1.15) / 0.30, 0.0, 1.0)) * (1.0 - clampf((-2.02 - z) / 0.24, 0.0, 1.0))
			var y_local: float = (by + 0.028 + dome + 0.005) - 0.895
			hr.append([Vector3(sx_c - hw, y_local, z + 0.88), Vector3(sx_c + hw, y_local, z + 0.88)])
		_add_grid_strip(st, hr, c, false, false)
	return _finish_st(st, true)

static func build_wheel_arches_and_wells() -> ArrayMesh:
	## Deep matte-black curved inner wheel arch housings + flared lip trims for all 4 wheels.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var well_col := Color(0.05, 0.05, 0.06)
	var coords: Array = [
		Vector3(-0.88, 0.35, -WB_HALF), Vector3(0.88, 0.35, -WB_HALF),
		Vector3(-0.88, 0.35,  WB_HALF), Vector3(0.88, 0.35,  WB_HALF)
	]
	for wc in coords:
		var side_s: float = signf(wc.x)
		var r_out: float = 0.435 if wc.z > 0.0 else 0.415
		var segs: int = 10
		var ring_out: Array = []
		var ring_in: Array = []
		for k in range(segs + 1):
			var a: float = PI * float(k) / float(segs)
			var az: float = wc.z + cos(a) * r_out
			var ay: float = wc.y + sin(a) * (r_out - 0.01)
			ring_out.append(Vector3(wc.x + side_s * 0.075, ay, az))
			ring_in.append(Vector3(wc.x - side_s * 0.25, ay, az))
		for k in range(segs):
			_add_quad(st, ring_out[k], ring_out[k + 1], ring_in[k + 1], ring_in[k], well_col, well_col, well_col, well_col, true)
		# Back splash plate behind wheel
		_add_quad(
			st,
			Vector3(wc.x - side_s * 0.25, wc.y - 0.04, wc.z - r_out),
			Vector3(wc.x - side_s * 0.25, wc.y - 0.04, wc.z + r_out),
			Vector3(wc.x - side_s * 0.25, wc.y + r_out, wc.z + r_out * 0.55),
			Vector3(wc.x - side_s * 0.25, wc.y + r_out, wc.z - r_out * 0.55),
			well_col, well_col, well_col, well_col, true
		)
	return _finish_st(st, false)

static func build_glass_mesh() -> ArrayMesh:
	## Angled wraparound windshield, swept fastback rear glass, and side door/quarter glass.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gc := Color.WHITE

	# Wraparound curved windshield (-0.82..-0.26)
	var w_bot: Array = [
		Vector3(-0.76, 0.90, -0.80),
		Vector3(-0.36, 0.915, -0.86),
		Vector3( 0.0,  0.922, -0.88),
		Vector3( 0.36, 0.915, -0.86),
		Vector3( 0.76, 0.90, -0.80)
	]
	var w_top: Array = [
		Vector3(-0.66, 1.365, -0.25),
		Vector3(-0.32, 1.390, -0.29),
		Vector3( 0.0,  1.400, -0.30),
		Vector3( 0.32, 1.390, -0.29),
		Vector3( 0.66, 1.365, -0.25)
	]
	_add_grid_strip(st, [w_bot, w_top], gc, false, false)

	# Recessed fastback rear backlight glass tucked cleanly between flying buttresses
	var r_top: Array = [Vector3(-0.62, 1.355, 0.68), Vector3(0.0, 1.375, 0.66), Vector3(0.62, 1.355, 0.68)]
	var r_bot: Array = [Vector3(-0.68, 0.925, 1.56), Vector3(0.0, 0.945, 1.58), Vector3(0.68, 0.925, 1.56)]
	_add_grid_strip(st, [r_top, r_bot], gc, false, false)

	# Frameless side door & rear quarter glass
	for s in [-1.0, 1.0]:
		var g0 := Vector3(s * 0.80, 0.89, -0.76)
		var g1 := Vector3(s * 0.81, 0.89,  0.88)
		var g2 := Vector3(s * 0.71, 1.33,  0.58)
		var g3 := Vector3(s * 0.68, 1.34, -0.24)
		_add_quad(st, g0, g1, g2, g3, gc, gc, gc, gc, true)
	return _finish_st(st, true)

static func build_hood_panel() -> ArrayMesh:
	## Separate sculpted power-dome hood panel anchored around rear hinge (0, 0.895, -0.88)
	## so it can open smoothly to reveal the complete 426 Hemi V8 engine bay!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := Color.WHITE
	var hood_zs: Array[float] = [-2.26, -2.08, -1.86, -1.62, -1.36, -1.12, -0.88]
	var hood_rings: Array = []
	for z in hood_zs:
		var zf: float = z
		var t_front: float = clampf((-0.88 - zf) / 1.38, 0.0, 1.0)
		var base_y: float = lerpf(0.895, 0.79, pow(t_front, 1.25)) - 0.895
		var hw: float = lerpf(0.815, 0.765, clampf((-1.78 - zf) / 0.50, 0.0, 1.0))
		var dome: float = lerpf(0.068, 0.025, clampf((zf + 1.15) / 0.30, 0.0, 1.0)) * (1.0 - clampf((-2.02 - zf) / 0.24, 0.0, 1.0))
		var row: Array = [
			Vector3(-hw, base_y, zf + 0.88),
			Vector3(-0.42, base_y + 0.018, zf + 0.88),
			Vector3(-0.30, base_y + 0.018 + dome, zf + 0.88),
			Vector3( 0.0,  base_y + 0.026 + dome, zf + 0.88),
			Vector3( 0.30, base_y + 0.018 + dome, zf + 0.88),
			Vector3( 0.42, base_y + 0.018, zf + 0.88),
			Vector3( hw, base_y, zf + 0.88)
		]
		hood_rings.append(row)
	_add_grid_strip(st, hood_rings, base, false, false)
	# Under-hood matte structural cross-bracing ribs visible when hood is lifted
	var rib_c := Color(0.14, 0.14, 0.16)
	var xf := Transform3D.IDENTITY
	MicroGeometrySystem.add_box_mesh(st, xf, Vector3(0.0, -0.045, -0.25), Vector3(1.38, 0.022, 0.09), rib_c)
	MicroGeometrySystem.add_box_mesh(st, xf, Vector3(0.0, -0.085, -0.78), Vector3(1.36, 0.022, 0.09), rib_c)
	MicroGeometrySystem.add_box_mesh(st, xf, Vector3(0.0, -0.105, -1.24), Vector3(1.28, 0.022, 0.09), rib_c)
	return _finish_st(st, true)

static func build_tire_mesh(radius: float, width: float) -> ArrayMesh:
	## Sculpted rounded-shoulder radial tire profile WITH real 3D raised circumferential tread lugs!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = width * 0.5
	var rim_r: float = radius * 0.60
	var prof: Array = [
		Vector2(-hw * 0.86, rim_r),
		Vector2(-hw * 1.02, radius * 0.78),
		Vector2(-hw * 0.99, radius * 0.94),
		Vector2(-hw * 0.85, radius),
		Vector2( 0.0,       radius * 1.006),
		Vector2( hw * 0.85, radius),
		Vector2( hw * 0.99, radius * 0.94),
		Vector2( hw * 1.02, radius * 0.78),
		Vector2( hw * 0.86, rim_r)
	]
	var segs: int = 28
	var rings: Array = []
	for i in range(segs + 1):
		var a: float = TAU * float(i) / float(segs)
		var cy: float = cos(a)
		var sz: float = sin(a)
		var row: Array = []
		for pt in prof:
			row.append(Vector3((pt as Vector2).x, cy * (pt as Vector2).y, sz * (pt as Vector2).y))
		rings.append(row)
	_add_grid_strip(st, rings, Color.WHITE, false, false)

	# Physical raised rubber tread blocks (28 staggered shoulder/center lug pairs around full circumference!)
	var lug_col := Color(0.84, 0.84, 0.86)
	var lug_depth: float = 0.011
	for i in range(28):
		var a: float = TAU * float(i) / 28.0
		var r_c: float = radius + lug_depth * 0.35
		var bx: float = 0.0
		var by: float = cos(a) * r_c
		var bz: float = sin(a) * r_c
		var basis := Basis(Vector3.RIGHT, a)
		var shift_x: float = hw * 0.42 if (i % 2 == 0) else -hw * 0.42
		MicroGeometrySystem.add_box_mesh(st, Transform3D(basis, Vector3(shift_x, by, bz)), Vector3.ZERO, Vector3(hw * 0.62, lug_depth, 0.036), lug_col)
		MicroGeometrySystem.add_box_mesh(st, Transform3D(basis, Vector3(bx, by, bz)), Vector3.ZERO, Vector3(hw * 0.32, lug_depth * 0.92, 0.030), lug_col)
	return _finish_st(st, true)

static func build_deep_dish_rim(radius: float, width: float, side_sign: float) -> ArrayMesh:
	## Classic American muscle 5-spoke deep-dish mag wheel barrel with stepped chrome lip.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = width * 0.5
	var outer_x: float = hw * 0.92 * side_sign
	var dish_x: float = hw * 0.18 * side_sign
	var inner_x: float = -hw * 0.85 * side_sign
	var r_lip: float = radius * 0.61
	var r_well: float = radius * 0.51
	var segs: int = 18
	var barrel_prof: Array = [
		Vector2(outer_x, r_lip),
		Vector2(outer_x * 0.88, r_lip * 0.95),
		Vector2(dish_x, r_well),
		Vector2(inner_x, r_well)
	]
	var rings: Array = []
	for i in range(segs + 1):
		var a: float = TAU * float(i) / float(segs)
		var cy: float = cos(a)
		var sz: float = sin(a)
		var row: Array = []
		for pt in barrel_prof:
			row.append(Vector3((pt as Vector2).x, cy * (pt as Vector2).y, sz * (pt as Vector2).y))
		rings.append(row)
	_add_grid_strip(st, rings, Color.WHITE, false, false)
	return _finish_st(st, true)
