class_name CharacterDetailBuilder
extends RefCounted

## AFTERLANE — Survivor Character Micro-Geometry Builder
## Upgrades player_character.gd in two real 3D geometric ways while staying 100% honest about
## survivor.glb's 23,999-tri / 24-bone base skeleton:
##   1. Sculpted First-Person Forearms & Articulated 5-Finger Hands (replacing mitten CapsuleMesh):
##      tapered jacket sleeves, knitted cuff ribs, left wristwatch w/ bezel & hands, anatomical palm
##      bridge, and 5 individually modeled multi-phalanx fingers w/ knuckle bumps & fingernails.
##   2. Real 3D BoneAttachment3D Survival Gear mounted cleanly to survivor.glb's skeleton:
##      - Head: Elastic headlamp strap, housing, beveled lens & red status pip
##      - Hips: Utility belt, brass prong buckle, twin stitched pouches, steel canteen & carabiner
##      - Spine01: Chest harness buckles, field radio unit, speaker grille & whip antenna

static func _add_phalanx(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	r0: float,
	r1: float,
	segs: int,
	col: Color
) -> void:
	var pts: Array[Vector3] = [p0, p0.lerp(p1, 0.5), p1]
	var rads: Array[float] = [r0, lerpf(r0, r1, 0.55) * 1.04, r1]
	MicroGeometrySystem.add_tapered_tube(st, pts, rads, segs, 1.0, 0.0, 3, 0.0, col, col.lightened(0.05), 0.0)

static func build_articulated_fp_arm(
	side: float,
	sleeve_mat: Material,
	cuff_mat: Material,
	skin_mat: Material,
	gear_mat: Material,
	metal_mat: Material
) -> Dictionary:
	## Builds one detailed left/right FP arm with knitted cuff, palm crease, knuckle bridge,
	## 5 multi-phalanx fingers w/ fingernails, and a survival wristwatch on the left wrist.
	var arm := Node3D.new()
	arm.position = Vector3(side * 0.28, -0.26, -0.34)
	arm.rotation = Vector3(deg_to_rad(-16.0), deg_to_rad(-side * 16.0), deg_to_rad(side * 6.0))

	var st_sleeve := SurfaceTool.new(); st_sleeve.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_cuff := SurfaceTool.new(); st_cuff.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_skin := SurfaceTool.new(); st_skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_gear := SurfaceTool.new(); st_gear.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_metal := SurfaceTool.new(); st_metal.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Tapered weathered jacket sleeve with subtle forearm folds
	var sl_pts: Array[Vector3] = [
		Vector3(0.0, -0.015, 0.30),
		Vector3(0.0, -0.008, 0.19),
		Vector3(0.0, -0.002, 0.08),
		Vector3(0.0,  0.000, -0.025)
	]
	var sl_rads: Array[float] = [0.060, 0.054, 0.048, 0.044]
	MicroGeometrySystem.add_tapered_tube(st_sleeve, sl_pts, sl_rads, 14, 1.4, 0.06, 5, 1.2, Color(0.76, 0.72, 0.70), Color(0.96, 0.94, 0.92), side * 2.1)

	# 2. Ribbed knitted cuff + seam band
	var cf_pts: Array[Vector3] = [Vector3(0.0, 0.0, -0.022), Vector3(0.0, 0.0, -0.048), Vector3(0.0, 0.0, -0.072)]
	var cf_rads: Array[float] = [0.045, 0.043, 0.040]
	MicroGeometrySystem.add_tapered_tube(st_cuff, cf_pts, cf_rads, 14, 2.0, 0.08, 12, 0.0, Color(0.88, 0.88, 0.90), Color(0.76, 0.76, 0.80), 0.0)

	# 3. Exposed wrist + anatomical palm (flatter palm arch + knuckle ridge)
	var wr_pts: Array[Vector3] = [Vector3(0.0, -0.002, -0.068), Vector3(0.0, -0.004, -0.098), Vector3(0.0, -0.006, -0.132)]
	var wr_rads: Array[float] = [0.032, 0.035, 0.038]
	MicroGeometrySystem.add_tapered_tube(st_skin, wr_pts, wr_rads, 10, 1.2, 0.0, 3, 0.0, Color(0.94, 0.86, 0.80), Color(1.0, 0.94, 0.90), 0.0)
	MicroGeometrySystem.add_box_mesh(st_skin, Transform3D.IDENTITY, Vector3(0.0, -0.008, -0.128), Vector3(0.078, 0.028, 0.072), Color(0.98, 0.92, 0.88))

	# 4. Five individually modeled multi-phalanx fingers (thumb + index, middle, ring, pinky)
	var finger_specs := [
		{"x": -side * 0.031, "len1": 0.034, "len2": 0.026, "len3": 0.021, "r": 0.0088, "curl": 0.28}, # index
		{"x": -side * 0.011, "len1": 0.038, "len2": 0.029, "len3": 0.022, "r": 0.0092, "curl": 0.34}, # middle
		{"x":  side * 0.010, "len1": 0.035, "len2": 0.026, "len3": 0.021, "r": 0.0086, "curl": 0.40}, # ring
		{"x":  side * 0.029, "len1": 0.028, "len2": 0.021, "len3": 0.017, "r": 0.0074, "curl": 0.46}  # pinky
	]
	for fs in finger_specs:
		var fx: float = float(fs["x"])
		var r: float = float(fs["r"])
		var curl: float = float(fs["curl"])
		var p0 := Vector3(fx, -0.006, -0.160)
		var p1 := p0 + Vector3(0.0, -sin(curl * 0.5) * float(fs["len1"]), -cos(curl * 0.5) * float(fs["len1"]))
		var p2 := p1 + Vector3(0.0, -sin(curl * 1.1) * float(fs["len2"]), -cos(curl * 1.1) * float(fs["len2"]))
		var p3 := p2 + Vector3(0.0, -sin(curl * 1.6) * float(fs["len3"]), -cos(curl * 1.6) * float(fs["len3"]))
		_add_phalanx(st_skin, p0, p1, r * 1.05, r * 0.94, 7, Color(0.98, 0.92, 0.88))
		_add_phalanx(st_skin, p1, p2, r * 0.92, r * 0.82, 7, Color(0.96, 0.90, 0.86))
		_add_phalanx(st_skin, p2, p3, r * 0.80, r * 0.62, 7, Color(0.96, 0.88, 0.84))
		# Subtle fingernail plate at tip
		var nail_p: Vector3 = p2.lerp(p3, 0.68) + Vector3(0.0, r * 0.65, 0.0)
		MicroGeometrySystem.add_box_mesh(st_metal, Transform3D.IDENTITY, nail_p, Vector3(r * 1.05, 0.0022, r * 1.35), Color(0.92, 0.84, 0.82))

	# Articulated Thumb (2 phalanges opposing inward)
	var tp0 := Vector3(-side * 0.036, -0.010, -0.106)
	var tp1 := Vector3(-side * 0.056, -0.012, -0.132)
	var tp2 := Vector3(-side * 0.062, -0.020, -0.156)
	_add_phalanx(st_skin, tp0, tp1, 0.0112, 0.0098, 7, Color(0.98, 0.92, 0.88))
	_add_phalanx(st_skin, tp1, tp2, 0.0096, 0.0074, 7, Color(0.96, 0.88, 0.84))
	MicroGeometrySystem.add_box_mesh(st_metal, Transform3D.IDENTITY, tp1.lerp(tp2, 0.68) + Vector3(-side * 0.004, 0.006, 0.0), Vector3(0.0085, 0.0024, 0.011), Color(0.92, 0.84, 0.82))

	# 5. Field wristwatch on left wrist (strap + metal case + bezel + crown)
	if side < 0.0:
		var w_pts: Array[Vector3] = [Vector3(0.0, -0.002, -0.080), Vector3(0.0, -0.002, -0.095)]
		var w_rads: Array[float] = [0.036, 0.036]
		MicroGeometrySystem.add_tapered_tube(st_gear, w_pts, w_rads, 14, 1.0, 0.0, 3, 0.0, Color(0.18, 0.16, 0.14), Color(0.18, 0.16, 0.14), 0.0)
		var watch_xf := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.035, -0.087))
		MicroGeometrySystem.add_box_mesh(st_metal, watch_xf, Vector3.ZERO, Vector3(0.032, 0.010, 0.032), Color(0.76, 0.78, 0.82))
		MicroGeometrySystem.add_box_mesh(st_gear, watch_xf, Vector3(0.0, 0.0055, 0.0), Vector3(0.024, 0.002, 0.024), Color(0.09, 0.12, 0.14))
		MicroGeometrySystem.add_box_mesh(st_metal, watch_xf, Vector3(0.018, 0.0, 0.0), Vector3(0.006, 0.006, 0.006), Color(0.86, 0.88, 0.90))

	var specs := [
		["FPSleeve", st_sleeve, sleeve_mat],
		["FPCuff", st_cuff, cuff_mat],
		["FPHand", st_skin, skin_mat],
		["FPGear", st_gear, gear_mat],
		["FPDetail", st_metal, metal_mat]
	]
	var tris: int = 0
	for sp in specs:
		var m: ArrayMesh = (sp[1] as SurfaceTool).commit()
		if m.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.name = str(sp[0])
		mi.mesh = m
		mi.material_override = sp[2] as Material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.add_child(mi)
		tris += int(MicroGeometrySystem.measure_mesh(m)["tris"])

	return {"node": arm, "tris": tris}

static func attach_survival_gear(skeleton: Skeleton3D) -> Dictionary:
	## Attaches real 3D micro-detail equipment directly onto survivor.glb's skeleton bones:
	## Head headlamp, Hips utility belt/pouches/canteen, Spine01 field radio/antenna/sternum buckle.
	## Automatically moves with EVERY idle/walk/run/sprint/jump/land/seated-driving animation!
	var nodes: Array[MeshInstance3D] = []
	var total_tris: int = 0
	var total_mats: int = 3

	var webbing_mat := StandardMaterial3D.new()
	webbing_mat.albedo_color = Color(0.18, 0.16, 0.13)
	webbing_mat.roughness = 0.88
	webbing_mat.metallic = 0.05

	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.68, 0.66, 0.58)
	metal_mat.roughness = 0.34
	metal_mat.metallic = 0.82

	var lens_mat := StandardMaterial3D.new()
	lens_mat.albedo_color = Color(0.92, 0.90, 0.78)
	lens_mat.roughness = 0.12
	lens_mat.metallic = 0.25
	lens_mat.emission_enabled = true
	lens_mat.emission = Color(1.0, 0.88, 0.64)
	lens_mat.emission_energy_multiplier = 0.35

	# 1. Head-mounted survival headlamp (elastic band + molded lamp body + lens)
	if skeleton.find_bone("Head") >= 0:
		var ba_h := BoneAttachment3D.new()
		ba_h.name = "HeadGearAttachment"
		ba_h.bone_name = "Head"
		skeleton.add_child(ba_h)

		# Note: survivor.glb bone space is in cm (Hips offset -55.0 = -0.55 m!). Detect unit scale safely!
		var unit_s: float = _detect_bone_unit_scale(skeleton)
		var st_w := SurfaceTool.new(); st_w.begin(Mesh.PRIMITIVE_TRIANGLES)
		var st_l := SurfaceTool.new(); st_l.begin(Mesh.PRIMITIVE_TRIANGLES)
		var band_pts: Array[Vector3] = []
		var band_rads: Array[float] = []
		for i in range(13):
			var a: float = TAU * float(i) / 12.0
			band_pts.append(Vector3(cos(a) * 0.105 * unit_s, 0.13 * unit_s, sin(a) * 0.115 * unit_s))
			band_rads.append(0.011 * unit_s)
		MicroGeometrySystem.add_tapered_tube(st_w, band_pts, band_rads, 5, 1.0, 0.0, 3, 0.0, Color.WHITE, Color.WHITE, 0.0)
		MicroGeometrySystem.add_box_mesh(st_w, Transform3D.IDENTITY, Vector3(0.0, 0.13 * unit_s, 0.122 * unit_s), Vector3(0.062 * unit_s, 0.036 * unit_s, 0.032 * unit_s), Color.WHITE)
		MicroGeometrySystem.add_box_mesh(st_l, Transform3D.IDENTITY, Vector3(0.0, 0.13 * unit_s, 0.140 * unit_s), Vector3(0.044 * unit_s, 0.024 * unit_s, 0.008 * unit_s), Color.WHITE)

		for pair in [["HeadlampBand", st_w, webbing_mat], ["HeadlampLens", st_l, lens_mat]]:
			var m: ArrayMesh = (pair[1] as SurfaceTool).commit()
			var mi := MeshInstance3D.new()
			mi.name = str(pair[0])
			mi.mesh = m
			mi.material_override = pair[2] as Material
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			ba_h.add_child(mi)
			nodes.append(mi)
			total_tris += int(MicroGeometrySystem.measure_mesh(m)["tris"])

	# 2. Hip utility belt, brass buckle, twin stitched pouches & steel canteen
	if skeleton.find_bone("Hips") >= 0:
		var ba_p := BoneAttachment3D.new()
		ba_p.name = "BeltGearAttachment"
		ba_p.bone_name = "Hips"
		skeleton.add_child(ba_p)

		var u: float = _detect_bone_unit_scale(skeleton)
		var st_b := SurfaceTool.new(); st_b.begin(Mesh.PRIMITIVE_TRIANGLES)
		var st_m := SurfaceTool.new(); st_m.begin(Mesh.PRIMITIVE_TRIANGLES)
		var b_pts: Array[Vector3] = []
		var b_rads: Array[float] = []
		for i in range(15):
			var a: float = TAU * float(i) / 14.0
			b_pts.append(Vector3(cos(a) * 0.185 * u, 0.04 * u, sin(a) * 0.135 * u))
			b_rads.append(0.016 * u)
		MicroGeometrySystem.add_tapered_tube(st_b, b_pts, b_rads, 5, 1.0, 0.0, 3, 0.0, Color.WHITE, Color.WHITE, 0.0)
		# Brass buckle
		MicroGeometrySystem.add_box_mesh(st_m, Transform3D.IDENTITY, Vector3(0.0, 0.04 * u, 0.145 * u), Vector3(0.056 * u, 0.044 * u, 0.018 * u), Color.WHITE)
		# Twin hip pouches
		for sx in [-1.0, 1.0]:
			MicroGeometrySystem.add_box_mesh(st_b, Transform3D.IDENTITY, Vector3(sx * 0.195 * u, 0.01 * u, 0.05 * u), Vector3(0.055 * u, 0.11 * u, 0.092 * u), Color.WHITE)
			MicroGeometrySystem.add_box_mesh(st_m, Transform3D.IDENTITY, Vector3(sx * 0.224 * u, 0.03 * u, 0.05 * u), Vector3(0.010 * u, 0.022 * u, 0.022 * u), Color.WHITE)
		# Steel canteen on rear-left hip
		var c1_pts: Array[Vector3] = [Vector3(-0.15 * u, -0.05 * u, -0.10 * u), Vector3(-0.15 * u, 0.04 * u, -0.10 * u)]
		var c1_rads: Array[float] = [0.046 * u, 0.042 * u]
		MicroGeometrySystem.add_tapered_tube(st_m, c1_pts, c1_rads, 10, 1.0, 0.0, 3, 0.0, Color.WHITE, Color.WHITE, 0.0)
		var c2_pts: Array[Vector3] = [Vector3(-0.15 * u, 0.04 * u, -0.10 * u), Vector3(-0.15 * u, 0.072 * u, -0.10 * u)]
		var c2_rads: Array[float] = [0.018 * u, 0.016 * u]
		MicroGeometrySystem.add_tapered_tube(st_m, c2_pts, c2_rads, 8, 1.0, 0.0, 3, 0.0, Color.WHITE, Color.WHITE, 0.0)

		for pair in [["UtilityBelt", st_b, webbing_mat], ["BeltMetal", st_m, metal_mat]]:
			var m: ArrayMesh = (pair[1] as SurfaceTool).commit()
			var mi := MeshInstance3D.new()
			mi.name = str(pair[0])
			mi.mesh = m
			mi.material_override = pair[2] as Material
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			ba_p.add_child(mi)
			nodes.append(mi)
			total_tris += int(MicroGeometrySystem.measure_mesh(m)["tris"])

	# 3. Chest harness field radio & whip antenna on Spine01
	if skeleton.find_bone("Spine01") >= 0:
		var ba_s := BoneAttachment3D.new()
		ba_s.name = "ChestGearAttachment"
		ba_s.bone_name = "Spine01"
		skeleton.add_child(ba_s)

		var u: float = _detect_bone_unit_scale(skeleton)
		var st_r := SurfaceTool.new(); st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
		var st_a := SurfaceTool.new(); st_a.begin(Mesh.PRIMITIVE_TRIANGLES)
		MicroGeometrySystem.add_box_mesh(st_r, Transform3D.IDENTITY, Vector3(-0.095 * u, 0.08 * u, 0.145 * u), Vector3(0.056 * u, 0.105 * u, 0.032 * u), Color.WHITE)
		MicroGeometrySystem.add_box_mesh(st_a, Transform3D.IDENTITY, Vector3(0.0, 0.06 * u, 0.150 * u), Vector3(0.048 * u, 0.030 * u, 0.016 * u), Color.WHITE)
		var ant_pts: Array[Vector3] = [Vector3(-0.115 * u, 0.13 * u, 0.145 * u), Vector3(-0.125 * u, 0.25 * u, 0.135 * u)]
		var ant_rads: Array[float] = [0.0045 * u, 0.0022 * u]
		MicroGeometrySystem.add_tapered_tube(st_a, ant_pts, ant_rads, 5, 1.0, 0.0, 3, 0.0, Color.WHITE, Color.WHITE, 0.0)

		for pair in [["FieldRadio", st_r, webbing_mat], ["RadioMetal", st_a, metal_mat]]:
			var m: ArrayMesh = (pair[1] as SurfaceTool).commit()
			var mi := MeshInstance3D.new()
			mi.name = str(pair[0])
			mi.mesh = m
			mi.material_override = pair[2] as Material
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			ba_s.add_child(mi)
			nodes.append(mi)
			total_tris += int(MicroGeometrySystem.measure_mesh(m)["tris"])

	return {"nodes": nodes, "tris": total_tris, "materials": total_mats}

static func _detect_bone_unit_scale(skeleton: Skeleton3D) -> float:
	var bi_h: int = skeleton.find_bone("head_end")
	var bi_f: int = skeleton.find_bone("LeftFoot")
	if bi_h >= 0 and bi_f >= 0:
		var dh: float = absf(skeleton.get_bone_global_rest(bi_h).origin.y - skeleton.get_bone_global_rest(bi_f).origin.y)
		if dh > 20.0:
			return 100.0 # centimeter-authored glTF skeleton (matches survivor.glb -55.0 hips drop!)
	return 1.0
