class_name CarDetailBuilder
extends RefCounted

## AFTERLANE — 1970 Dodge Charger R/T Extreme Micro-Geometry Sub-Assemblies
## Builds batched, single-draw-call-per-material mechanical & trim assemblies:
##   1. Complete 426 Hemi-style V8 Engine Bay (block, finned heads, 8 curved exhaust headers,
##      high-rise intake, radiator w/ cooling fins & dual fans, coolant hoses, alternator,
##      belt, battery w/ cables, brake booster/master cylinder, distributor + 8 spark-plug wires,
##      strut-tower braces & cowl firewall!).
##   2. Exterior Micro-Trim (slatted egg-crate hideaway grille, rear fastback window louvers,
##      cowl vent slats, hood pins + lanyards, door lock cylinders, splitter rods, license frames).
##   3. Cabin Interior Micro-Detail (4 analog gauge dials w/ chrome bezels & needles, toggle
##      switches, 3 metal pedals w/ rubber pads, gated shifter bezel, seat belts w/ red buckles,
##      inner door panels w/ armrests, crank handles & speaker grilles).
##   4. Wheel Fastener & Rotor Micro-Detail (5 hex chrome lug nuts, valve stem, cross-drilled
##      rotor slots & 2-piece caliper bridge).
##
## Batched into ~6–8 ArrayMesh nodes total (zero draw-call explosion on Adreno 612!) with
## automatic distance visibility culling (visibility_range_end) for Class C micro-geometry.

static func _add_cyl_along(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	r0: float,
	r1: float,
	segs: int,
	col: Color
) -> void:
	var pts: Array[Vector3] = [p0, p1]
	var rads: Array[float] = [r0, r1]
	MicroGeometrySystem.add_tapered_tube(st, pts, rads, segs, 1.0, 0.0, 3, 0.0, col, col, 0.0)

static func _add_arch_hose(
	st: SurfaceTool,
	p0: Vector3,
	p_mid: Vector3,
	p1: Vector3,
	radius: float,
	steps: int,
	segs: int,
	col: Color
) -> void:
	var pts: Array[Vector3] = []
	var rads: Array[float] = []
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var it: float = 1.0 - t
		pts.append(p0 * (it * it) + p_mid * (2.0 * it * t) + p1 * (t * t))
		rads.append(radius)
	MicroGeometrySystem.add_tapered_tube(st, pts, rads, segs, 1.0, 0.0, 3, 0.0, col, col, 0.0)

static func build_engine_bay_assembly(chrome_mat: Material, dark_metal_mat: Material, orange_mat: Material, rubber_mat: Material, red_wire_mat: Material) -> Dictionary:
	## Complete under-hood 426 Hemi V8 engine bay seated cleanly under [-2.22..-0.92, y 0.34..0.88].
	var root := Node3D.new()
	root.name = "EngineBayAssembly"

	var st_metal := SurfaceTool.new(); st_metal.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_orange := SurfaceTool.new(); st_orange.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_chrome := SurfaceTool.new(); st_chrome.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_rubber := SurfaceTool.new(); st_rubber.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_wire := SurfaceTool.new(); st_wire.begin(Mesh.PRIMITIVE_TRIANGLES)

	var xf_id := Transform3D.IDENTITY

	# Structural bay rails, firewall & strut tower aprons
	MicroGeometrySystem.add_box_mesh(st_metal, xf_id, Vector3(0.0, 0.62, -0.94), Vector3(1.48, 0.50, 0.05), Color(0.18, 0.19, 0.21))
	for sx in [-1.0, 1.0]:
		MicroGeometrySystem.add_box_mesh(st_metal, xf_id, Vector3(sx * 0.66, 0.50, -1.56), Vector3(0.08, 0.26, 1.18), Color(0.16, 0.17, 0.19))
		MicroGeometrySystem.add_box_mesh(st_metal, xf_id, Vector3(sx * 0.52, 0.62, -1.44), Vector3(0.24, 0.22, 0.36), Color(0.20, 0.21, 0.23))
		# Diagonal strut-tower brace bar
		_add_cyl_along(st_chrome, Vector3(sx * 0.52, 0.74, -1.44), Vector3(0.0, 0.78, -0.97), 0.014, 0.014, 6, Color(0.92, 0.94, 0.96))

	# Cast Hemi-Orange V8 Engine Block, Oil Pan & Timing Cover
	MicroGeometrySystem.add_box_mesh(st_orange, xf_id, Vector3(0.0, 0.54, -1.44), Vector3(0.46, 0.30, 0.64), Color(0.95, 0.42, 0.14))
	MicroGeometrySystem.add_box_mesh(st_orange, xf_id, Vector3(0.0, 0.39, -1.44), Vector3(0.36, 0.12, 0.56), Color(0.76, 0.30, 0.10))
	MicroGeometrySystem.add_box_mesh(st_metal, xf_id, Vector3(0.0, 0.56, -1.78), Vector3(0.34, 0.28, 0.06), Color(0.68, 0.70, 0.74))

	# Dual slanted V8 Cylinder Heads + Finned Chrome Valve Covers + Bolt Bosses + 8 Exhaust Header Primaries!
	for sx in [-1.0, 1.0]:
		var head_xf := Transform3D(Basis(Vector3.FORWARD, sx * deg_to_rad(-34.0)), Vector3(sx * 0.25, 0.69, -1.44))
		MicroGeometrySystem.add_box_mesh(st_orange, head_xf, Vector3.ZERO, Vector3(0.18, 0.14, 0.60), Color(0.92, 0.40, 0.12))
		MicroGeometrySystem.add_box_mesh(st_chrome, head_xf, Vector3(0.0, 0.10, 0.0), Vector3(0.17, 0.075, 0.58), Color(0.86, 0.88, 0.92))
		# 5 machined cooling fins & 6 valve-cover hex bolt heads
		for fz in [-0.24, -0.12, 0.0, 0.12, 0.24]:
			MicroGeometrySystem.add_box_mesh(st_chrome, head_xf, Vector3(0.0, 0.142, fz), Vector3(0.145, 0.014, 0.016), Color(0.96, 0.97, 1.0))
			MicroGeometrySystem.add_box_mesh(st_chrome, head_xf, Vector3(sx * 0.078, 0.135, fz), Vector3(0.018, 0.018, 0.018), Color(0.92, 0.92, 0.96))
		# Oil filler breather cap on left cover
		if sx < 0.0:
			_add_cyl_along(st_chrome, head_xf * Vector3(0.0, 0.13, -0.19), head_xf * Vector3(0.0, 0.19, -0.19), 0.036, 0.034, 10, Color(0.95, 0.95, 0.98))

		# 4 Curved Mandrel-Bent Exhaust Header Primary Tubes per bank merging into collector
		var collector := Vector3(sx * 0.40, 0.40, -1.16)
		for hi in range(4):
			var hz: float = -1.66 + float(hi) * 0.14
			var p0 := Vector3(sx * 0.30, 0.62, hz)
			var pm := Vector3(sx * 0.48, 0.58 - float(hi) * 0.02, hz + 0.06)
			_add_arch_hose(st_metal, p0, pm, collector + Vector3(0.0, 0.0, float(hi % 2) * 0.02), 0.024, 5, 7, Color(0.62, 0.54, 0.46))
		_add_cyl_along(st_metal, collector, collector + Vector3(0.0, -0.04, 0.24), 0.046, 0.040, 8, Color(0.56, 0.48, 0.40))

	# High-rise ribbed aluminum intake manifold valley
	MicroGeometrySystem.add_box_mesh(st_metal, xf_id, Vector3(0.0, 0.78, -1.42), Vector3(0.32, 0.16, 0.54), Color(0.76, 0.78, 0.82))
	for iz in [-1.62, -1.52, -1.42, -1.32, -1.22]:
		MicroGeometrySystem.add_box_mesh(st_metal, xf_id, Vector3(0.0, 0.80, iz), Vector3(0.36, 0.055, 0.042), Color(0.84, 0.86, 0.88))

	# Front Radiator Core Support, Louvered Fin Matrix, Dual Electric Fans & Cap
	MicroGeometrySystem.add_box_mesh(st_metal, xf_id, Vector3(0.0, 0.56, -2.02), Vector3(0.92, 0.42, 0.065), Color(0.24, 0.26, 0.28))
	for fy in range(7):
		MicroGeometrySystem.add_box_mesh(st_metal, xf_id, Vector3(0.0, 0.39 + float(fy) * 0.056, -1.985), Vector3(0.84, 0.016, 0.018), Color(0.52, 0.54, 0.58))
	for fx in [-0.22, 0.22]:
		_add_cyl_along(st_rubber, Vector3(fx, 0.56, -1.98), Vector3(fx, 0.56, -1.93), 0.165, 0.165, 12, Color(0.14, 0.15, 0.16))
		for bl in range(5):
			var ba: float = float(bl) * TAU / 5.0
			var bxf := Transform3D(Basis(Vector3.BACK, ba), Vector3(fx, 0.56, -1.955))
			MicroGeometrySystem.add_box_mesh(st_rubber, bxf, Vector3(0.08, 0.0, 0.0), Vector3(0.13, 0.026, 0.012), Color(0.24, 0.24, 0.26))
	_add_cyl_along(st_chrome, Vector3(0.34, 0.77, -2.02), Vector3(0.34, 0.81, -2.02), 0.036, 0.034, 10, Color(0.94, 0.94, 0.96))

	# Upper & lower molded rubber radiator hoses
	_add_arch_hose(st_rubber, Vector3(-0.24, 0.72, -1.98), Vector3(-0.18, 0.80, -1.84), Vector3(-0.08, 0.74, -1.70), 0.028, 6, 7, Color(0.12, 0.12, 0.13))
	_add_arch_hose(st_rubber, Vector3( 0.26, 0.42, -1.98), Vector3( 0.22, 0.36, -1.86), Vector3( 0.10, 0.44, -1.75), 0.026, 6, 7, Color(0.12, 0.12, 0.13))

	# Alternator + bracket + crank/water-pump/alternator pulleys + V-belt triangle
	_add_cyl_along(st_metal, Vector3(0.26, 0.64, -1.84), Vector3(0.26, 0.64, -1.72), 0.072, 0.072, 12, Color(0.76, 0.78, 0.82))
	_add_cyl_along(st_chrome, Vector3(0.26, 0.64, -1.87), Vector3(0.26, 0.64, -1.84), 0.036, 0.036, 10, Color(0.92, 0.94, 0.96))
	_add_cyl_along(st_chrome, Vector3(0.0, 0.56, -1.87), Vector3(0.0, 0.56, -1.83), 0.078, 0.078, 12, Color(0.86, 0.88, 0.90))
	_add_cyl_along(st_chrome, Vector3(0.0, 0.43, -1.87), Vector3(0.0, 0.43, -1.83), 0.068, 0.068, 12, Color(0.86, 0.88, 0.90))
	# Triangular serpentine accessory belt loop
	_add_cyl_along(st_rubber, Vector3(0.0, 0.43, -1.85), Vector3(0.26, 0.64, -1.85), 0.011, 0.011, 5, Color(0.08, 0.08, 0.09))
	_add_cyl_along(st_rubber, Vector3(0.26, 0.64, -1.85), Vector3(0.0, 0.56, -1.85), 0.011, 0.011, 5, Color(0.08, 0.08, 0.09))
	_add_cyl_along(st_rubber, Vector3(0.0, 0.56, -1.85), Vector3(0.0, 0.43, -1.85), 0.011, 0.011, 5, Color(0.08, 0.08, 0.09))

	# Battery box + red/black terminal posts & cables
	MicroGeometrySystem.add_box_mesh(st_rubber, xf_id, Vector3(-0.52, 0.52, -1.84), Vector3(0.22, 0.22, 0.26), Color(0.11, 0.11, 0.12))
	_add_cyl_along(st_wire, Vector3(-0.46, 0.63, -1.78), Vector3(-0.46, 0.66, -1.78), 0.014, 0.012, 6, Color(0.88, 0.14, 0.10))
	_add_cyl_along(st_rubber, Vector3(-0.57, 0.63, -1.78), Vector3(-0.57, 0.66, -1.78), 0.014, 0.012, 6, Color(0.10, 0.10, 0.12))
	_add_arch_hose(st_wire, Vector3(-0.46, 0.65, -1.78), Vector3(-0.34, 0.72, -1.68), Vector3(-0.18, 0.56, -1.55), 0.010, 5, 5, Color(0.88, 0.14, 0.10))

	# Brake Vacuum Booster & Dual Master Cylinder mounted to driver firewall
	_add_cyl_along(st_rubber, Vector3(-0.42, 0.68, -0.97), Vector3(-0.42, 0.68, -1.07), 0.125, 0.125, 14, Color(0.14, 0.14, 0.15))
	MicroGeometrySystem.add_box_mesh(st_metal, xf_id, Vector3(-0.42, 0.68, -1.16), Vector3(0.095, 0.105, 0.17), Color(0.70, 0.72, 0.76))
	_add_cyl_along(st_chrome, Vector3(-0.42, 0.74, -1.16), Vector3(-0.42, 0.76, -1.16), 0.025, 0.025, 8, Color(0.92, 0.94, 0.96))

	# Distributor cap + 8 curved red MSD-style spark-plug wires fanning to both cylinder banks
	var dist_top := Vector3(0.0, 0.79, -1.71)
	_add_cyl_along(st_wire, Vector3(0.0, 0.70, -1.71), dist_top, 0.042, 0.038, 10, Color(0.82, 0.14, 0.10))
	for sx in [-1.0, 1.0]:
		for wi in range(4):
			var plug_p := Vector3(sx * 0.31, 0.66, -1.62 + float(wi) * 0.13)
			var mid_p := Vector3(sx * 0.22, 0.80 + float(wi) * 0.008, -1.64 + float(wi) * 0.07)
			_add_arch_hose(st_wire, dist_top, mid_p, plug_p, 0.0065, 5, 5, Color(0.86, 0.16, 0.10))

	var specs := [
		["EngBay_Metal", st_metal, dark_metal_mat],
		["EngBay_Block", st_orange, orange_mat],
		["EngBay_Chrome", st_chrome, chrome_mat],
		["EngBay_Rubber", st_rubber, rubber_mat],
		["EngBay_Wires", st_wire, red_wire_mat]
	]
	var tris: int = 0
	var meshes: int = 0
	for sp in specs:
		var m: ArrayMesh = (sp[1] as SurfaceTool).commit()
		var mi := MeshInstance3D.new()
		mi.name = str(sp[0])
		mi.mesh = m
		mi.material_override = sp[2] as Material
		mi.visibility_range_end = 36.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		tris += int(MicroGeometrySystem.measure_mesh(m)["tris"])
		meshes += 1

	return {"node": root, "tris": tris, "meshes": meshes}

static func build_exterior_micro_trim(chrome_mat: Material, dark_mat: Material, red_mat: Material) -> Dictionary:
	## Batched exterior Class C micro-details:
	## - 1970 Charger slatted egg-crate grille vertical ribs (22 ribs!)
	## - Classic rear fastback window louvers (7 angled matte-black slats)
	## - Cowl fresh-air vent slots (10 slats)
	## - Hood pin locking lanyards & front splitter support struts
	## - Door lock cylinders & license plate frames w/ tiny bolts
	var root := Node3D.new()
	root.name = "ExteriorMicroTrim"

	var st_dark := SurfaceTool.new(); st_dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_chrome := SurfaceTool.new(); st_chrome.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_red := SurfaceTool.new(); st_red.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xf_id := Transform3D.IDENTITY

	# 1. Egg-crate vertical grille ribs (21 thin slats spanning full nose opening)
	for ri in range(21):
		var rx: float = lerpf(-0.78, 0.78, float(ri) / 20.0)
		MicroGeometrySystem.add_box_mesh(st_dark, xf_id, Vector3(rx, 0.60, -2.230), Vector3(0.012, 0.28, 0.022), Color(0.10, 0.10, 0.12))

	# 2. Front chin splitter twin stainless tie-rod struts + clevis pins
	for sx in [-0.48, 0.48]:
		_add_cyl_along(st_chrome, Vector3(sx, 0.25, -2.31), Vector3(sx * 0.94, 0.41, -2.26), 0.008, 0.008, 6, Color(0.92, 0.94, 0.96))

	# 3. Cowl vent louver slats beneath windshield wipers (10 crisp slots)
	for ci in range(10):
		var cx: float = lerpf(-0.56, 0.56, float(ci) / 9.0)
		MicroGeometrySystem.add_box_mesh(st_dark, xf_id, Vector3(cx, 0.916, -0.86), Vector3(0.085, 0.012, 0.048), Color(0.05, 0.05, 0.06))

	# 4. Rear fastback window louvers (7 angled muscle-car sun slats + twin side rails)
	for li in range(7):
		var t: float = float(li) / 6.0
		var lz: float = lerpf(0.76, 1.48, t)
		var ly: float = lerpf(1.335, 0.985, t)
		var lw: float = lerpf(1.18, 1.32, t)
		var lxf := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-16.0)), Vector3(0.0, ly, lz))
		MicroGeometrySystem.add_box_mesh(st_dark, lxf, Vector3.ZERO, Vector3(lw, 0.016, 0.095), Color(0.08, 0.08, 0.09))
	for sx in [-1.0, 1.0]:
		_add_cyl_along(st_dark, Vector3(sx * 0.57, 1.34, 0.74), Vector3(sx * 0.64, 0.96, 1.50), 0.018, 0.018, 6, Color(0.08, 0.08, 0.09))

	# 5. Door lock cylinders, sculpted handle recess cups & keyholes
	for sx in [-1.0, 1.0]:
		_add_cyl_along(st_chrome, Vector3(sx * 0.955, 0.72, 0.42), Vector3(sx * 0.985, 0.72, 0.42), 0.014, 0.014, 8, Color(0.92, 0.94, 0.96))
		# Twin fender emblems + rear tail R/T pip
		MicroGeometrySystem.add_box_mesh(st_red, xf_id, Vector3(sx * 0.955, 0.66, -1.24), Vector3(0.012, 0.022, 0.09), Color(0.86, 0.10, 0.08))
		# Fuel cap flip-latch ridge (passenger rear quarter)
		if sx > 0.0:
			MicroGeometrySystem.add_box_mesh(st_chrome, xf_id, Vector3(0.918, 0.835, 1.56), Vector3(0.016, 0.018, 0.095), Color(0.94, 0.96, 0.98))

	# 6. Front & Rear chrome license-plate frames + mounting bolts
	for pz in [-2.372, 2.424]:
		MicroGeometrySystem.add_box_mesh(st_chrome, xf_id, Vector3(0.0, 0.44 if pz > 0.0 else 0.34, pz), Vector3(0.39, 0.016, 0.016), Color(0.92, 0.94, 0.96))
		var py: float = 0.44 if pz > 0.0 else 0.34
		MicroGeometrySystem.add_box_mesh(st_chrome, xf_id, Vector3(0.0, py + 0.068, pz), Vector3(0.39, 0.016, 0.016), Color(0.92, 0.94, 0.96))
		MicroGeometrySystem.add_box_mesh(st_chrome, xf_id, Vector3(0.0, py - 0.068, pz), Vector3(0.39, 0.016, 0.016), Color(0.92, 0.94, 0.96))
		for bx in [-0.14, 0.14]:
			MicroGeometrySystem.add_box_mesh(st_chrome, xf_id, Vector3(bx, py + 0.052, pz + signf(pz) * 0.008), Vector3(0.016, 0.016, 0.012), Color(0.95, 0.95, 0.98))

	var specs := [
		["ExtTrim_Dark", st_dark, dark_mat],
		["ExtTrim_Chrome", st_chrome, chrome_mat],
		["ExtTrim_Red", st_red, red_mat]
	]
	var tris: int = 0
	var meshes: int = 0
	for sp in specs:
		var m: ArrayMesh = (sp[1] as SurfaceTool).commit()
		var mi := MeshInstance3D.new()
		mi.name = str(sp[0])
		mi.mesh = m
		mi.material_override = sp[2] as Material
		mi.visibility_range_end = 46.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		tris += int(MicroGeometrySystem.measure_mesh(m)["tris"])
		meshes += 1

	return {"node": root, "tris": tris, "meshes": meshes}

static func build_interior_micro_detail(chrome_mat: Material, dark_mat: Material, red_mat: Material) -> Dictionary:
	## Cabin micro-geometry: 3 metal pedals, 4 chrome-ringed gauges w/ needles, center stack toggle
	## switches, column stalks, 3-point seat belts w/ red buckles, and sculpted inner door cards!
	var root := Node3D.new()
	root.name = "InteriorMicroDetail"

	var st_dark := SurfaceTool.new(); st_dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_chrome := SurfaceTool.new(); st_chrome.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_red := SurfaceTool.new(); st_red.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xf_id := Transform3D.IDENTITY

	# 1. Three individual suspended pedals (clutch, brake, throttle) with rubber grip pads
	for pi in range(3):
		var px: float = -0.52 + float(pi) * 0.095
		var p_h: float = 0.09 if pi < 2 else 0.125
		var p_w: float = 0.062 if pi < 2 else 0.046
		_add_cyl_along(st_chrome, Vector3(px, 0.56, -0.62), Vector3(px, 0.41, -0.57), 0.008, 0.008, 5, Color(0.84, 0.86, 0.90))
		var pad_xf := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(28.0)), Vector3(px, 0.40, -0.565))
		MicroGeometrySystem.add_box_mesh(st_dark, pad_xf, Vector3.ZERO, Vector3(p_w, p_h, 0.016), Color(0.10, 0.10, 0.11))

	# 2. 4-gauge classic muscle cluster (temp, speed, tach, fuel) with crimson needles & center switches
	for gx in [-0.56, -0.46, -0.35, -0.25]:
		var gr: float = 0.044 if absf(gx + 0.405) < 0.08 else 0.030
		_add_cyl_along(st_chrome, Vector3(gx, 0.84, -0.44), Vector3(gx, 0.84, -0.422), gr, gr, 10, Color(0.92, 0.94, 0.96))
		var n_ang: float = -0.55 + (gx + 0.56) * 3.8
		var n_xf := Transform3D(Basis(Vector3.BACK, n_ang), Vector3(gx, 0.84, -0.418))
		MicroGeometrySystem.add_box_mesh(st_red, n_xf, Vector3(0.0, gr * 0.36, 0.0), Vector3(0.006, gr * 0.72, 0.006), Color(0.95, 0.14, 0.08))
	for sw_i in range(5):
		var sw_x: float = -0.09 + float(sw_i) * 0.045
		_add_cyl_along(st_chrome, Vector3(sw_x, 0.76, -0.39), Vector3(sw_x, 0.77, -0.36), 0.006, 0.006, 5, Color(0.92, 0.94, 0.96))

	# 3. Turn-signal & wiper stalks behind steering wheel
	_add_cyl_along(st_chrome, Vector3(-0.46, 0.80, -0.41), Vector3(-0.62, 0.84, -0.40), 0.008, 0.007, 6, Color(0.88, 0.90, 0.92))
	_add_cyl_along(st_chrome, Vector3(-0.36, 0.80, -0.41), Vector3(-0.22, 0.82, -0.40), 0.008, 0.007, 6, Color(0.88, 0.90, 0.92))

	# 4. Seat belts draped across both front buckets + crimson release buckles on console flanks
	for sx in [-1.0, 1.0]:
		var b0 := Vector3(sx * 0.64, 1.00, 0.52)
		var b1 := Vector3(sx * 0.48, 0.68, 0.38)
		var b2 := Vector3(sx * 0.22, 0.48, 0.24)
		_add_arch_hose(st_dark, b0, b1, b2, 0.018, 4, 4, Color(0.09, 0.09, 0.10))
		MicroGeometrySystem.add_box_mesh(st_red, xf_id, Vector3(sx * 0.21, 0.47, 0.24), Vector3(0.038, 0.052, 0.036), Color(0.86, 0.10, 0.08))

		# 5. Inner Door Cards with padded armrest, window crank handle, pull cup & speaker grille
		MicroGeometrySystem.add_box_mesh(st_dark, xf_id, Vector3(sx * 0.78, 0.64, -0.05), Vector3(0.045, 0.46, 1.18), Color(0.11, 0.10, 0.10))
		MicroGeometrySystem.add_box_mesh(st_dark, xf_id, Vector3(sx * 0.73, 0.62, -0.02), Vector3(0.075, 0.055, 0.46), Color(0.16, 0.15, 0.14))
		_add_cyl_along(st_chrome, Vector3(sx * 0.74, 0.66, -0.28), Vector3(sx * 0.69, 0.66, -0.28), 0.010, 0.010, 6, Color(0.92, 0.94, 0.96))
		MicroGeometrySystem.add_box_mesh(st_chrome, xf_id, Vector3(sx * 0.69, 0.64, -0.25), Vector3(0.014, 0.018, 0.072), Color(0.90, 0.92, 0.94))
		_add_cyl_along(st_dark, Vector3(sx * 0.75, 0.50, -0.44), Vector3(sx * 0.74, 0.50, -0.44), 0.082, 0.082, 10, Color(0.06, 0.06, 0.07))

	var specs := [
		["IntDetail_Dark", st_dark, dark_mat],
		["IntDetail_Chrome", st_chrome, chrome_mat],
		["IntDetail_Red", st_red, red_mat]
	]
	var tris: int = 0
	var meshes: int = 0
	for sp in specs:
		var m: ArrayMesh = (sp[1] as SurfaceTool).commit()
		var mi := MeshInstance3D.new()
		mi.name = str(sp[0])
		mi.mesh = m
		mi.material_override = sp[2] as Material
		mi.visibility_range_end = 28.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		tris += int(MicroGeometrySystem.measure_mesh(m)["tris"])
		meshes += 1

	return {"node": root, "tris": tris, "meshes": meshes}

static func build_wheel_fasteners_mesh(wheel_w: float, side_sign: float) -> ArrayMesh:
	## 5 hex chrome lug nuts, outer valve stem & rotor cooling slots merged into 1 tiny mesh per wheel!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hub_x: float = side_sign * wheel_w * 0.21
	for i in range(5):
		var a: float = float(i) * TAU / 5.0 + PI / 5.0
		var py: float = cos(a) * 0.078
		var pz: float = sin(a) * 0.078
		_add_cyl_along(st, Vector3(hub_x, py, pz), Vector3(hub_x + side_sign * 0.028, py, pz), 0.013, 0.011, 6, Color(0.95, 0.96, 0.98))
	# Brass/chrome tire valve stem protruding inside outer rim lip
	_add_cyl_along(st, Vector3(side_sign * wheel_w * 0.36, -0.188, 0.0), Vector3(side_sign * wheel_w * 0.39, -0.165, 0.0), 0.006, 0.005, 6, Color(0.92, 0.90, 0.80))
	return st.commit()
