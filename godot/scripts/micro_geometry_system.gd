class_name MicroGeometrySystem
extends RefCounted

## AFTERLANE — Reusable Procedural Micro-Geometry & Detail-Tier Framework
## Organizes procedural complexity cleanly across 5 Detail Classes and 5 LOD Tiers
## while enforcing OpenGL ES 3.0 mobile safety (Adreno 612 / Redmi Note 7 Pro).
##
## Detail Classes:
##   CLASS_A — Major structural geometry (trunks, chassis shell, anatomy, buildings)
##   CLASS_B — Secondary assemblies (limbs, bumpers, seats, engine block, equipment)
##   CLASS_C — Instanced micro-geometry (leaves, twigs, fungi, fasteners, lugs, bolts)
##   CLASS_D — Shader / normal / roughness micro-surface detail (bark grooves, skin pores, clearcoat)
##   CLASS_E — GPU/CPU motion particles ONLY (rain, dust, tire smoke, embers — never static detail)
##
## Asset Detail Tiers:
##   TIER_ULTRA_SOURCE (0) — Maximum practical procedural detail for close-up inspection / hero trees
##   TIER_HIGH         (1) — Detailed active gameplay representation
##   TIER_MEDIUM       (2) — Reduced geometry for mid-distance
##   TIER_LOW          (3) — Simplified silhouette geometry
##   TIER_DISTANT      (4) — Impostor / cross-card silhouette

enum DetailClass { CLASS_A, CLASS_B, CLASS_C, CLASS_D, CLASS_E }
enum DetailTier { TIER_ULTRA_SOURCE = 0, TIER_HIGH = 1, TIER_MEDIUM = 2, TIER_LOW = 3, TIER_DISTANT = 4 }

const TIER_NAMES: PackedStringArray = ["ULTRA_SOURCE", "HIGH", "MEDIUM", "LOW", "DISTANT"]

# Cumulative session telemetry (exact measured values registered by builders — never fabricated!)
static var _registry: Dictionary = {} # asset_key -> Dictionary stats

static func register_asset_stats(asset_key: String, stats: Dictionary) -> void:
	_registry[asset_key] = stats.duplicate(true)

static func get_asset_stats(asset_key: String) -> Dictionary:
	return _registry.get(asset_key, {})

static func get_all_stats() -> Dictionary:
	return _registry.duplicate(true)

static func clear_registry() -> void:
	_registry.clear()

static func measure_mesh(mesh: Mesh) -> Dictionary:
	## Measures exact triangle and vertex counts directly from an ArrayMesh or PrimitiveMesh.
	if mesh == null:
		return {"tris": 0, "verts": 0, "surfaces": 0}
	var tris: int = 0
	var verts: int = 0
	var sc: int = mesh.get_surface_count()
	for s in range(sc):
		var arr: Array = mesh.surface_get_arrays(s)
		if arr.size() <= Mesh.ARRAY_VERTEX:
			continue
		var vp: Variant = arr[Mesh.ARRAY_VERTEX]
		if vp is PackedVector3Array:
			var vc: int = (vp as PackedVector3Array).size()
			verts += vc
			var ip: Variant = arr[Mesh.ARRAY_INDEX] if arr.size() > Mesh.ARRAY_INDEX else null
			if ip is PackedInt32Array and (ip as PackedInt32Array).size() > 0:
				tris += (ip as PackedInt32Array).size() / 3
			else:
				tris += vc / 3
	return {"tris": tris, "verts": verts, "surfaces": sc}

static func create_instanced_micro_mesh(
	node_name: String,
	proto_mesh: Mesh,
	transforms: Array[Transform3D],
	colors: Array[Color],
	mat: Material,
	vis_end: float = 48.0,
	cast_shadow: bool = false,
	bounds_pad: float = 1.5
) -> MultiMeshInstance3D:
	## Builds a single draw-call MultiMeshInstance3D with per-instance transforms, colors,
	## deterministic visibility distance culling, and conservative custom AABB to prevent popping.
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors.size() == transforms.size() and colors.size() > 0
	mm.mesh = proto_mesh
	var count: int = transforms.size()
	mm.instance_count = count

	var b_min := Vector3(1e9, 1e9, 1e9)
	var b_max := Vector3(-1e9, -1e9, -1e9)
	for i in range(count):
		var xf: Transform3D = transforms[i]
		mm.set_instance_transform(i, xf)
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
		var o: Vector3 = xf.origin
		b_min.x = minf(b_min.x, o.x); b_min.y = minf(b_min.y, o.y); b_min.z = minf(b_min.z, o.z)
		b_max.x = maxf(b_max.x, o.x); b_max.y = maxf(b_max.y, o.y); b_max.z = maxf(b_max.z, o.z)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	if mat != null:
		mmi.material_override = mat
	if count > 0:
		var pad_v := Vector3(bounds_pad, bounds_pad, bounds_pad)
		mmi.custom_aabb = AABB(b_min - pad_v, (b_max - b_min) + pad_v * 2.0)
	if vis_end > 0.0:
		mmi.visibility_range_end = vis_end
		mmi.visibility_range_end_margin = minf(vis_end * 0.14, 12.0)
	mmi.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	return mmi

static func make_orthonormal_basis_from_dir(dir: Vector3, roll_rad: float = 0.0) -> Basis:
	## Stable surface-attachment frame with +Y aligned along dir.
	var up: Vector3 = dir.normalized() if dir.length_squared() > 1e-6 else Vector3.UP
	var ref: Vector3 = Vector3.FORWARD if absf(up.dot(Vector3.UP)) > 0.94 else Vector3.UP
	var right: Vector3 = ref.cross(up).normalized()
	var fwd: Vector3 = up.cross(right).normalized()
	var b := Basis(right, up, fwd)
	if absf(roll_rad) > 1e-4:
		b = b.rotated(up, roll_rad)
	return b

static func attach_surface_micro_transform(
	surface_pos: Vector3,
	surface_normal: Vector3,
	scale_vec: Vector3,
	yaw_jitter: float = 0.0,
	tilt_rad: float = 0.0
) -> Transform3D:
	## Computes a Transform3D cleanly rooted on a surface point oriented to its outward normal.
	var b: Basis = make_orthonormal_basis_from_dir(surface_normal, yaw_jitter)
	if absf(tilt_rad) > 1e-4:
		b = b.rotated(b.x, tilt_rad)
	b = b.scaled(scale_vec)
	return Transform3D(b, surface_pos)

static func add_tapered_tube(
	st: SurfaceTool,
	points: Array[Vector3],
	radii: Array[float],
	sides: int,
	v_uv_scale: float = 0.85,
	flute_amp: float = 0.0,
	flute_freq: int = 5,
	twist_rate: float = 0.0,
	color_bot: Color = Color.WHITE,
	color_top: Color = Color.WHITE,
	noise_seed: float = 0.0
) -> void:
	## Builds a smooth multi-ring organically fluted & twisted tube along an arbitrary 3D polyline.
	## Supports bark grooves/ridges, knots, root buttresses, exhaust headers & hydraulic hoses.
	var n_pts: int = points.size()
	if n_pts < 2 or radii.size() != n_pts or sides < 3:
		return

	var prev_tan: Vector3 = (points[1] - points[0]).normalized()
	if prev_tan.length_squared() < 1e-6:
		prev_tan = Vector3.UP
	var ref: Vector3 = Vector3.RIGHT if absf(prev_tan.dot(Vector3.UP)) > 0.92 else Vector3.UP
	var right: Vector3 = prev_tan.cross(ref).normalized()
	var fwd: Vector3 = right.cross(prev_tan).normalized()

	var rings: Array = []
	var vs: Array[float] = []
	var v_acc: float = 0.0

	for i in range(n_pts):
		var t: float = float(i) / float(n_pts - 1)
		var tan: Vector3
		if i == 0:
			tan = (points[1] - points[0]).normalized()
		elif i == n_pts - 1:
			tan = (points[i] - points[i - 1]).normalized()
		else:
			tan = (points[i + 1] - points[i - 1]).normalized()
		if tan.length_squared() < 1e-6:
			tan = prev_tan
		# Parallel-transport frame avoids twisting flips along curved limbs/hoses
		var axis: Vector3 = prev_tan.cross(tan)
		if axis.length_squared() > 1e-6:
			var ang: float = acos(clampf(prev_tan.dot(tan), -1.0, 1.0))
			var rot_b := Basis(axis.normalized(), ang)
			right = (rot_b * right).normalized()
			fwd = right.cross(tan).normalized()
		prev_tan = tan

		if i > 0:
			v_acc += points[i].distance_to(points[i - 1]) * v_uv_scale
		vs.append(v_acc)

		var r_base: float = radii[i]
		var ring: Array[Vector3] = []
		var ring_twist: float = twist_rate * t
		for s in range(sides):
			var a: float = TAU * float(s) / float(sides)
			var flute: float = 0.0
			if flute_amp > 0.0001:
				var f1: float = sin(a * float(flute_freq) + ring_twist + noise_seed)
				var f2: float = sin(a * float(flute_freq * 2 + 1) - ring_twist * 1.4 + v_acc * 1.9 + noise_seed * 2.1) * 0.42
				var fissure: float = -pow(maxf(0.0, sin(a * 3.0 + v_acc * 0.9 + noise_seed * 0.7)), 4.0) * 0.35
				flute = (f1 + f2 + fissure) * flute_amp * (1.0 - t * 0.55)
			var r_here: float = maxf(0.002, r_base * (1.0 + flute))
			var radial: Vector3 = right * cos(a) + fwd * sin(a)
			ring.append(points[i] + radial * r_here)
		rings.append(ring)

	for i in range(n_pts - 1):
		var t0: float = float(i) / float(n_pts - 1)
		var t1: float = float(i + 1) / float(n_pts - 1)
		var c0: Color = color_bot.lerp(color_top, t0)
		var c1: Color = color_bot.lerp(color_top, t1)
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		var v0: float = vs[i]
		var v1: float = vs[i + 1]
		var p0_c: Vector3 = points[i]
		var p1_c: Vector3 = points[i + 1]
		for s in range(sides):
			var sn: int = (s + 1) % sides
			var u0: float = float(s) / float(sides)
			var u1: float = float(s + 1) / float(sides)
			var a: Vector3 = r0[s]
			var b: Vector3 = r0[sn]
			var c: Vector3 = r1[sn]
			var d: Vector3 = r1[s]
			var na: Vector3 = (a - p0_c).normalized()
			var nb: Vector3 = (b - p0_c).normalized()
			var nc: Vector3 = (c - p1_c).normalized()
			var nd: Vector3 = (d - p1_c).normalized()
			st.set_color(c0); st.set_normal(na); st.set_uv(Vector2(u0, v0)); st.add_vertex(a)
			st.set_color(c0); st.set_normal(nb); st.set_uv(Vector2(u1, v0)); st.add_vertex(b)
			st.set_color(c1); st.set_normal(nc); st.set_uv(Vector2(u1, v1)); st.add_vertex(c)
			st.set_color(c0); st.set_normal(na); st.set_uv(Vector2(u0, v0)); st.add_vertex(a)
			st.set_color(c1); st.set_normal(nc); st.set_uv(Vector2(u1, v1)); st.add_vertex(c)
			st.set_color(c1); st.set_normal(nd); st.set_uv(Vector2(u0, v1)); st.add_vertex(d)

static func add_uv_quad_double(
	st: SurfaceTool,
	a: Vector3, ua: Vector2, ca: Color,
	b: Vector3, ub: Vector2, cb: Color,
	c: Vector3, uc: Vector2, cc: Color,
	d: Vector3, ud: Vector2, cd: Color
) -> void:
	var n: Vector3 = (b - a).cross(c - a).normalized()
	if n.length_squared() < 1e-6:
		n = Vector3.UP
	st.set_color(ca); st.set_normal(n); st.set_uv(ua); st.add_vertex(a)
	st.set_color(cb); st.set_normal(n); st.set_uv(ub); st.add_vertex(b)
	st.set_color(cc); st.set_normal(n); st.set_uv(uc); st.add_vertex(c)
	st.set_color(ca); st.set_normal(n); st.set_uv(ua); st.add_vertex(a)
	st.set_color(cc); st.set_normal(n); st.set_uv(uc); st.add_vertex(c)
	st.set_color(cd); st.set_normal(n); st.set_uv(ud); st.add_vertex(d)
	# Back face
	st.set_color(ca); st.set_normal(-n); st.set_uv(ua); st.add_vertex(a)
	st.set_color(cc); st.set_normal(-n); st.set_uv(uc); st.add_vertex(c)
	st.set_color(cb); st.set_normal(-n); st.set_uv(ub); st.add_vertex(b)
	st.set_color(ca); st.set_normal(-n); st.set_uv(ua); st.add_vertex(a)
	st.set_color(cd); st.set_normal(-n); st.set_uv(ud); st.add_vertex(d)
	st.set_color(cc); st.set_normal(-n); st.set_uv(uc); st.add_vertex(c)

static func add_box_mesh(st: SurfaceTool, xform: Transform3D, center: Vector3, size: Vector3, col: Color, uv_tile: float = 1.0) -> void:
	## Clean oriented box appended into a shared SurfaceTool batch (1 draw call for hundreds of parts!).
	var h: Vector3 = size * 0.5
	var p := [
		xform * (center + Vector3(-h.x, -h.y, -h.z)),
		xform * (center + Vector3( h.x, -h.y, -h.z)),
		xform * (center + Vector3(-h.x,  h.y, -h.z)),
		xform * (center + Vector3( h.x,  h.y, -h.z)),
		xform * (center + Vector3(-h.x, -h.y,  h.z)),
		xform * (center + Vector3( h.x, -h.y,  h.z)),
		xform * (center + Vector3(-h.x,  h.y,  h.z)),
		xform * (center + Vector3( h.x,  h.y,  h.z))
	]
	var bs: Basis = xform.basis.orthonormalized()
	var ux: float = maxf(size.x / uv_tile, 0.05)
	var uy: float = maxf(size.y / uv_tile, 0.05)
	var uz: float = maxf(size.z / uv_tile, 0.05)
	var faces := [
		[2, 3, 7, 6, bs * Vector3.UP,      ux, uz, 1.04],
		[0, 5, 1, 4, bs * Vector3.DOWN,    ux, uz, 0.84], # fixed below
		[6, 7, 5, 4, bs * Vector3.BACK,    ux, uy, 1.00],
		[3, 2, 0, 1, bs * Vector3.FORWARD, ux, uy, 0.96],
		[7, 3, 1, 5, bs * Vector3.RIGHT,   uz, uy, 0.95],
		[2, 6, 4, 0, bs * Vector3.LEFT,    uz, uy, 0.98]
	]
	# Correct -Y bottom winding (0, 4, 5, 1)
	faces[1] = [0, 4, 5, 1, bs * Vector3.DOWN, ux, uz, 0.84]
	for f in faces:
		var n: Vector3 = f[4]
		var w_u: float = float(f[5])
		var w_v: float = float(f[6])
		var br: float = float(f[7])
		var c: Color = Color(clampf(col.r * br, 0.0, 1.0), clampf(col.g * br, 0.0, 1.0), clampf(col.b * br, 0.0, 1.0), col.a)
		var v0: Vector3 = p[int(f[0])]
		var v1: Vector3 = p[int(f[1])]
		var v2: Vector3 = p[int(f[2])]
		var v3: Vector3 = p[int(f[3])]
		st.set_color(c); st.set_normal(n); st.set_uv(Vector2(0, 0)); st.add_vertex(v0)
		st.set_color(c); st.set_normal(n); st.set_uv(Vector2(w_u, 0)); st.add_vertex(v1)
		st.set_color(c); st.set_normal(n); st.set_uv(Vector2(w_u, w_v)); st.add_vertex(v2)
		st.set_color(c); st.set_normal(n); st.set_uv(Vector2(0, 0)); st.add_vertex(v0)
		st.set_color(c); st.set_normal(n); st.set_uv(Vector2(w_u, w_v)); st.add_vertex(v2)
		st.set_color(c); st.set_normal(n); st.set_uv(Vector2(0, w_v)); st.add_vertex(v3)
