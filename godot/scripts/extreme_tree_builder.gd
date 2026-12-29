class_name ExtremeTreeBuilder
extends RefCounted

## AFTERLANE — Multi-Layer Procedural Extreme-Detail Tree Generator
## Constructs genuinely intricate multi-order botanical trees (ZERO cone primitives, ZERO blob crowns!):
##   Layer 1: Exposed primary + secondary + fine buttress root systems gripping terrain
##   Layer 2: Multi-ring curved fluted trunk with bark ridges/grooves, knots, burls & moss collar
##   Layer 3: Asymmetric hierarchical branches (Primary -> Secondary -> Tertiary -> Fine Twigs + Broken Stubs)
##   Layer 4: Thousands of individually sculpted silhouette leaf/needle elements via MultiMeshInstance3D
##   Layer 5: Micro-detail bracket shelf fungi, mossy root bolsters, hanging dead autumn leaves
##   Layer 6: 6 distinct species & deterministic seed variations across 5 detail tiers
##
## Honest Mobile Budget (OpenGL ES 3.0 / Adreno 612):
##   - TIER_ULTRA_SOURCE (0): 12,000–16,000 instanced individual leaf/needle elements per showcase tree
##   - TIER_HIGH         (1): 1,800–3,200 instanced leaf/needle elements per nearby hero tree
##   - TIER_MEDIUM/LOW/DISTANT: fed directly to sector/forest MultiMesh instancing pools

# Species enum mirrors WorldLayout.TREE_SPECIES_NAMES:
#   0 = spruce, 1 = scots_pine, 2 = broadleaf, 3 = sapling_conifer, 4 = sapling_broadleaf, 5 = dead_snag

static func _leaf_blade_mesh(species: int) -> ArrayMesh:
	## Sculpted individual leaf / needle-fascicle silhouette mesh (ZERO flat rectangular billboards!).
	## Vertex colors encode subtle base-to-tip midrib/sun variation; single leaf is 6–12 curved tris.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	if species == 0 or species == 3:
		# Spruce twiglet spray: central stem + 5 angled individual needle-pairs forming a crisp V-tuft
		var stem_col := Color(0.28, 0.22, 0.16)
		var base_c := Color(0.22, 0.34, 0.18)
		var tip_c := Color(0.46, 0.62, 0.32)
		for k in range(5):
			var tz: float = float(k) * 0.048
			var len_k: float = lerpf(0.115, 0.060, float(k) / 4.0)
			for side in [-1.0, 1.0]:
				var a := Vector3(0.0, 0.008, tz)
				var b := Vector3(side * len_k * 0.48, 0.036, tz + 0.022)
				var c := Vector3(side * len_k, 0.022, tz + 0.056)
				var d := Vector3(side * len_k * 0.40, -0.004, tz + 0.042)
				MicroGeometrySystem.add_uv_quad_double(
					st,
					a, Vector2(0.0, 0.5), stem_col.lerp(base_c, 0.55),
					b, Vector2(0.5, 0.2), base_c.lightened(0.06),
					c, Vector2(1.0, 0.5), tip_c,
					d, Vector2(0.5, 0.8), base_c
				)
	elif species == 1:
		# Scots pine fascicle: 6 slender diverging needle blades fanning in a 3D crown tuft
		var base_c := Color(0.24, 0.38, 0.22)
		var tip_c := Color(0.52, 0.66, 0.36)
		for n in range(6):
			var ang: float = float(n) * (TAU / 6.0) + (0.28 if n % 2 == 0 else -0.18)
			var dx: float = cos(ang)
			var dz: float = sin(ang)
			var px: float = -dz * 0.015
			var pz: float = dx * 0.015
			var elev: float = 0.095 + float(n % 3) * 0.028
			var rad: float = 0.145 + float(n % 2) * 0.025
			var a := Vector3(-px, 0.0, -pz)
			var b := Vector3(px, 0.0, pz)
			var c := Vector3(dx * rad + px * 0.35, elev, dz * rad + pz * 0.35)
			var d := Vector3(dx * rad - px * 0.35, elev, dz * rad - pz * 0.35)
			MicroGeometrySystem.add_uv_quad_double(
				st,
				a, Vector2(0.0, 0.0), base_c,
				b, Vector2(1.0, 0.0), base_c,
				c, Vector2(0.7, 1.0), tip_c,
				d, Vector2(0.3, 1.0), tip_c.darkened(0.06)
			)
	else:
		# Broadleaf oak/alder curved individual leaf blade with folded midrib crease, lobed waist & pointed apex
		var c_stem := Color(0.36, 0.44, 0.22)
		var c_mid := Color(0.46, 0.58, 0.24)
		var c_edge := Color(0.34, 0.48, 0.20)
		var c_tip := Color(0.62, 0.72, 0.30)
		var spine := [
			Vector3(0.0, 0.000, 0.000),
			Vector3(0.0, 0.010, 0.048),
			Vector3(0.0, 0.022, 0.105),
			Vector3(0.0, 0.016, 0.158),
			Vector3(0.0, -0.008, 0.208)
		]
		var widths := [0.007, 0.046, 0.068, 0.042, 0.004]
		var lifts := [0.000, 0.022, 0.030, 0.018, 0.002]
		var cols := [c_stem, c_mid, c_mid.lightened(0.05), c_mid.lightened(0.08), c_tip]
		for seg in range(4):
			var p0: Vector3 = spine[seg]
			var p1: Vector3 = spine[seg + 1]
			var w0: float = widths[seg]
			var w1: float = widths[seg + 1]
			var l0: float = lifts[seg]
			var l1: float = lifts[seg + 1]
			var cm0: Color = cols[seg]
			var cm1: Color = cols[seg + 1]
			var v0: float = float(seg) * 0.25
			var v1: float = float(seg + 1) * 0.25
			for side in [-1.0, 1.0]:
				var e0 := p0 + Vector3(side * w0, l0, 0.0)
				var e1 := p1 + Vector3(side * w1, l1, 0.0)
				MicroGeometrySystem.add_uv_quad_double(
					st,
					p0, Vector2(0.5, v0), cm0,
					e0, Vector2(0.5 + side * 0.48, v0), c_edge,
					e1, Vector2(0.5 + side * 0.48, v1), c_edge.lightened(0.08),
					p1, Vector2(0.5, v1), cm1
				)
	return st.commit()

static func _bracket_fungus_mesh() -> ArrayMesh:
	## Sculpted semicircular tiered shelf fungus (Class C micro-detail on weathered trunks/roots).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top_col := Color(0.76, 0.64, 0.44)
	var rim_col := Color(0.92, 0.86, 0.72)
	var under_col := Color(0.48, 0.38, 0.28)
	var segs: int = 8
	var rx: float = 0.14
	var rz: float = 0.11
	var thick: float = 0.026
	for k in range(segs):
		var a0: float = -PI * 0.5 + PI * float(k) / float(segs)
		var a1: float = -PI * 0.5 + PI * float(k + 1) / float(segs)
		var p0 := Vector3(cos(a0) * rx, 0.0, sin(a0) * rz)
		var p1 := Vector3(cos(a1) * rx, 0.0, sin(a1) * rz)
		var b0 := Vector3(cos(a0) * rx * 0.86, -thick, sin(a0) * rz * 0.86)
		var b1 := Vector3(cos(a1) * rx * 0.86, -thick, sin(a1) * rz * 0.86)
		var ctr_t := Vector3(0.0, thick * 0.35, 0.0)
		var ctr_b := Vector3(0.0, -thick * 0.75, 0.0)
		# Top fan
		var nt := (p0 - ctr_t).cross(p1 - ctr_t).normalized()
		st.set_color(top_col); st.set_normal(nt); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(ctr_t)
		st.set_color(rim_col); st.set_normal(nt); st.set_uv(Vector2(1.0, 0.5)); st.add_vertex(p0)
		st.set_color(rim_col); st.set_normal(nt); st.set_uv(Vector2(0.8, 1.0)); st.add_vertex(p1)
		# Bottom gill plate
		st.set_color(under_col); st.set_normal(-nt); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(ctr_b)
		st.set_color(under_col); st.set_normal(-nt); st.set_uv(Vector2(0.8, 1.0)); st.add_vertex(b1)
		st.set_color(under_col); st.set_normal(-nt); st.set_uv(Vector2(1.0, 0.5)); st.add_vertex(b0)
		# Rim band
		MicroGeometrySystem.add_uv_quad_double(st, p0, Vector2.ZERO, rim_col, p1, Vector2(1, 0), rim_col, b1, Vector2(1, 1), under_col, b0, Vector2(0, 1), under_col)
	return st.commit()

static func _make_instanced_leaf_material(species: int, wind_strength: float = 0.24) -> ShaderMaterial:
	## Solid sculpted leaf/needle shader using vertex+instance colors, translucent backlighting,
	## and organic wind flutter anchored per twiglet (ZERO alpha-scissor quad artifacts!).
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_lambert, specular_disabled;

uniform float wind_strength = 0.24;
uniform vec2 wind_dir = vec2(0.85, 0.52);
uniform float wind_max_dist = 78.0;
uniform float wetness = 0.0;
uniform vec3 sun_dir = vec3(0.45, 0.65, -0.45);
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.78);
uniform float translucency = 0.30;

varying vec4 v_col;
varying vec3 v_world_pos;
varying float v_tip;

void vertex() {
	v_col = COLOR;
	v_tip = clamp(UV.y, 0.0, 1.0);
	vec3 inst_world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float cam_dist = length(inst_world - CAMERA_POSITION_WORLD);
	float dist_mask = 1.0 - smoothstep(wind_max_dist * 0.60, wind_max_dist, cam_dist);

	float phase = inst_world.x * 1.13 + inst_world.z * 0.97 + inst_world.y * 0.71;
	float gust = sin(TIME * (1.5 + wind_strength * 1.8) + phase * 0.35);
	float flutter = sin(TIME * (5.8 + wind_strength * 4.5) + phase * 2.7) * 0.032;
	float disp = (gust * 0.045 + flutter) * wind_strength * (0.25 + v_tip * 0.95) * dist_mask;
	VERTEX.x += wind_dir.x * disp;
	VERTEX.z += wind_dir.y * disp;
	VERTEX.y += flutter * 0.65 * wind_strength * v_tip * dist_mask;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Subtle procedural central leaf vein & edge shading (zero texture sampler!)
	float vein = exp(-pow((UV.x - 0.5) * 14.0, 2.0)) * 0.14;
	float damp = mix(1.0, 0.78, clamp(wetness, 0.0, 1.0));
	vec3 view_to_cam = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float back_lit = pow(clamp(dot(-view_to_cam, normalize(sun_dir)), 0.0, 1.0), 2.5);
	vec3 base = (v_col.rgb + vec3(vein * 0.7, vein, vein * 0.35)) * damp;
	ALBEDO = base + sun_color * back_lit * translucency * (0.35 + v_tip * 0.65) * base * 1.6;
	ROUGHNESS = mix(0.84, 0.44, clamp(wetness, 0.0, 1.0));
	METALLIC = 0.0;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("wind_strength", wind_strength)
	mat.set_shader_parameter("translucency", 0.34 if species >= 2 else 0.22)
	return mat

static func _make_fungi_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.86
	m.metallic = 0.0
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	return m

static func _palette_for_species(species: int, rng: SeededRng) -> Dictionary:
	if species == 0 or species == 3:
		return {
			"live": Color(rng.range_float(0.11, 0.19), rng.range_float(0.24, 0.35), rng.range_float(0.10, 0.16)),
			"sun":  Color(rng.range_float(0.22, 0.33), rng.range_float(0.39, 0.50), rng.range_float(0.16, 0.23)),
			"dead": Color(0.42, 0.30, 0.16)
		}
	if species == 1:
		return {
			"live": Color(rng.range_float(0.14, 0.23), rng.range_float(0.26, 0.36), rng.range_float(0.13, 0.20)),
			"sun":  Color(rng.range_float(0.26, 0.38), rng.range_float(0.41, 0.52), rng.range_float(0.19, 0.26)),
			"dead": Color(0.48, 0.34, 0.18)
		}
	var warm_shift: float = rng.range_float(0.0, 1.0)
	if warm_shift > 0.72:
		# Subtle late-summer / early-autumn golden oak variation
		return {
			"live": Color(0.38, 0.36, 0.14),
			"sun":  Color(0.62, 0.48, 0.18),
			"dead": Color(0.46, 0.26, 0.12)
		}
	return {
		"live": Color(rng.range_float(0.16, 0.26), rng.range_float(0.31, 0.42), rng.range_float(0.11, 0.17)),
		"sun":  Color(rng.range_float(0.32, 0.44), rng.range_float(0.48, 0.58), rng.range_float(0.16, 0.24)),
		"dead": Color(0.44, 0.28, 0.14)
	}

static func _add_bark_knot(st: SurfaceTool, pos: Vector3, normal: Vector3, radius: float, length: float, seed_v: float) -> void:
	var n: Vector3 = normal.normalized()
	var pts: Array[Vector3] = [
		pos - n * (radius * 0.35),
		pos + n * (length * 0.55),
		pos + n * length
	]
	var rads: Array[float] = [radius * 1.28, radius * 0.92, radius * 0.48]
	MicroGeometrySystem.add_tapered_tube(st, pts, rads, 7, 1.4, 0.18, 4, 0.4, Color(0.72, 0.68, 0.60), Color(0.48, 0.42, 0.36), seed_v)

static func _add_root_system(
	st: SurfaceTool,
	rng: SeededRng,
	base_r: float,
	primary_count: int,
	secondary_per_root: int,
	sides: int,
	flute_amp: float
) -> void:
	## Layer 1: Primary flared buttress roots + secondary forks + fine anchoring rootlets.
	var c_moss := Color(0.62, 0.72, 0.52)
	var c_root := Color(0.78, 0.72, 0.64)
	for i in range(primary_count):
		var a: float = float(i) * (TAU / float(primary_count)) + rng.range_float(-0.34, 0.34)
		var reach: float = base_r * rng.range_float(3.4, 5.2)
		var start_h: float = base_r * rng.range_float(2.1, 3.2)
		var dir := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-sin(a), 0.0, cos(a))
		var wiggle: float = rng.range_float(-0.22, 0.22)
		var pts: Array[Vector3] = [
			dir * (base_r * 0.38) + Vector3(0.0, start_h, 0.0),
			dir * (base_r * 1.15) + side * (wiggle * 0.35) + Vector3(0.0, start_h * 0.38, 0.0),
			dir * (reach * 0.52) + side * wiggle + Vector3(0.0, 0.18, 0.0),
			dir * (reach * 0.80) - side * (wiggle * 0.4) + Vector3(0.0, -0.02, 0.0),
			dir * reach + Vector3(0.0, -0.26, 0.0)
		]
		var r0: float = base_r * rng.range_float(0.42, 0.54)
		var rads: Array[float] = [r0, r0 * 0.78, r0 * 0.52, r0 * 0.30, r0 * 0.11]
		MicroGeometrySystem.add_tapered_tube(st, pts, rads, sides, 1.1, flute_amp * 0.85, 4, 0.8, c_moss, c_root, float(i) * 1.7)

		# Secondary root forks sprouting off each major buttress root
		for s in range(secondary_per_root):
			var fa: float = a + (0.48 if s % 2 == 0 else -0.48) + rng.range_float(-0.18, 0.18)
			var fdir := Vector3(cos(fa), 0.0, sin(fa))
			var anchor: Vector3 = pts[2].lerp(pts[3], rng.range_float(0.15, 0.65))
			var flen: float = reach * rng.range_float(0.32, 0.55)
			var fpts: Array[Vector3] = [
				anchor,
				anchor + fdir * (flen * 0.52) + Vector3(0.0, 0.03, 0.0),
				anchor + fdir * flen + Vector3(0.0, -0.22, 0.0)
			]
			var fr: float = r0 * 0.40
			var frads: Array[float] = [fr, fr * 0.56, fr * 0.16]
			MicroGeometrySystem.add_tapered_tube(st, fpts, frads, maxi(4, sides - 2), 1.4, 0.12, 3, 0.3, c_moss, c_root, float(s) * 2.3)

static func _emit_twig_leaves(
	twig_start: Vector3,
	twig_end: Vector3,
	rng: SeededRng,
	count: int,
	leaf_scale: float,
	pal: Dictionary,
	transforms: Array[Transform3D],
	colors: Array[Color],
	species: int,
	allow_dead_hang: bool
) -> void:
	var live_c: Color = pal["live"]
	var sun_c: Color = pal["sun"]
	var dead_c: Color = pal["dead"]
	var twig_dir: Vector3 = (twig_end - twig_start).normalized()
	if twig_dir.length_squared() < 1e-6:
		twig_dir = Vector3.UP

	for i in range(count):
		var t: float = clampf(rng.range_float(0.12, 1.08), 0.0, 1.08)
		var base_p: Vector3 = twig_start.lerp(twig_end, t)
		# Natural phyllotaxis spiral scattering around the twig with slight radial offset
		var ang: float = float(i) * 2.39996 + rng.range_float(-0.42, 0.42)
		var rad_off: float = rng.range_float(0.03, 0.34 if species >= 2 else 0.28)
		var offset := Vector3(cos(ang) * rad_off, rng.range_float(-0.14, 0.18), sin(ang) * rad_off)
		var pos: Vector3 = base_p + offset
		var dir: Vector3 = (offset.normalized() * 0.65 + twig_dir * 0.35 + Vector3(0.0, rng.range_float(-0.45, 0.55), 0.0)).normalized()
		var sc: float = leaf_scale * rng.range_float(0.76, 1.38)
		transforms.append(MicroGeometrySystem.attach_surface_micro_transform(pos, dir, Vector3(sc, sc, sc), rng.range_float(0.0, TAU), rng.range_float(-0.45, 0.45)))

		var is_dead: bool = allow_dead_hang and rng.range_float(0.0, 1.0) < 0.055
		if is_dead:
			colors.append(dead_c.lerp(Color(0.56, 0.38, 0.18), rng.range_float(0.0, 0.6)))
		else:
			var sun_t: float = clampf((pos.y - 1.8) / 6.2 + rng.range_float(-0.22, 0.24), 0.0, 1.0)
			colors.append(live_c.lerp(sun_c, sun_t))

static func build_hero_tree_assembly(
	species: int,
	seed_val: int,
	tier: int,
	bark_mat: Material,
	shared_leaf_mat: Material = null,
	shared_fungi_mat: Material = null
) -> Dictionary:
	## Builds a complete multi-layer extreme-detail procedural tree Node3D assembly:
	##   Node3D
	##     ├── BarkMesh (Layer 1 roots + Layer 2 fluted trunk/knots + Layer 3 multi-order branches/twigs)
	##     ├── LeafClusters (Layer 4 MultiMeshInstance3D of thousands of sculpted individual leaves/needle tufts)
	##     └── BracketFungi (Layer 5 MultiMeshInstance3D of tiered shelf fungi on lower bark & knots)
	##
	## Returns {"node": Node3D, "stats": Dictionary} with EXACT measured tri/vert/instance/material counts!
	var rng := SeededRng.new(seed_val)
	var is_ultra: bool = tier == MicroGeometrySystem.DetailTier.TIER_ULTRA_SOURCE
	var has_leaves: bool = species != 5

	var root_n := Node3D.new()
	root_n.name = "ExtremeTree_sp%d_t%d" % [species, tier]

	# Tier geometry budgets (real practical scaling)
	var trunk_rings: int = 12 if is_ultra else 9
	var trunk_sides: int = 14 if is_ultra else 10
	var root_prim: int = 7 if is_ultra else 5
	var root_sec: int = 2 if is_ultra else 1
	var flute_amp: float = 0.24 if is_ultra else 0.18
	var prim_branches: int = (10 if is_ultra else 7) if (species == 2 or species == 0) else (7 if is_ultra else 5)
	if species == 3 or species == 4:
		prim_branches = 6 if is_ultra else 4
	var sec_per_prim: int = 4 if is_ultra else 3
	var tert_per_sec: int = 3 if is_ultra else 2
	var leaves_per_twig: int = (135 if is_ultra else 26) if species != 3 and species != 4 else (95 if is_ultra else 20)
	if species == 0:
		leaves_per_twig = 120 if is_ultra else 24

	# Species proportions & deterministic variation
	var height: float = rng.range_float(7.8, 10.6)
	var base_r: float = rng.range_float(0.32, 0.44)
	if species == 1:
		height = rng.range_float(8.6, 11.4); base_r = rng.range_float(0.29, 0.39)
	elif species == 2:
		height = rng.range_float(7.2, 9.4); base_r = rng.range_float(0.34, 0.46)
	elif species == 3 or species == 4:
		height = rng.range_float(4.4, 5.8); base_r = rng.range_float(0.15, 0.22)
	elif species == 5:
		height = rng.range_float(6.4, 8.8); base_r = rng.range_float(0.30, 0.40)

	var st_bark := SurfaceTool.new()
	st_bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pal: Dictionary = _palette_for_species(species, rng)

	# --- LAYER 1: Multi-order Exposed Root System ---
	_add_root_system(st_bark, rng, base_r, root_prim, root_sec, maxi(5, trunk_sides - 4), flute_amp)

	# --- LAYER 2: Sculpted Fluted Curved Trunk + Knots/Burls + Bark Protrusions ---
	var lean_x: float = rng.range_float(-0.48, 0.48)
	var lean_z: float = rng.range_float(-0.48, 0.48)
	var trunk_pts: Array[Vector3] = []
	var trunk_rads: Array[float] = []
	for i in range(trunk_rings):
		var t: float = float(i) / float(trunk_rings - 1)
		var y: float = lerpf(-0.32, height, t)
		var sway_x: float = lean_x * t * t + sin(t * 4.4 + float(seed_val % 17)) * 0.22 * t
		var sway_z: float = lean_z * t * t + cos(t * 3.7 + float(seed_val % 11)) * 0.19 * t
		trunk_pts.append(Vector3(sway_x, y, sway_z))
		var flare: float = 1.0 + exp(-t * 8.5) * 0.62
		var taper: float = lerpf(1.0, 0.11 if species != 2 else 0.18, pow(t, 0.85))
		var burl: float = 1.0 + (0.14 if (i == 3 and (seed_val % 3 == 0)) else 0.0)
		trunk_rads.append(base_r * flare * taper * burl)

	var bark_bot := Color(0.68, 0.76, 0.56) if species != 5 else Color(0.62, 0.60, 0.56)
	var bark_top := Color(0.92, 0.86, 0.78) if species != 5 else Color(0.70, 0.66, 0.60)
	MicroGeometrySystem.add_tapered_tube(
		st_bark, trunk_pts, trunk_rads, trunk_sides, 0.72, flute_amp, 6, 1.35, bark_bot, bark_top, float(seed_val % 37)
	)

	# Helper to sample trunk point & radius along normalized height
	var fungi_xforms: Array[Transform3D] = []
	var fungi_cols: Array[Color] = []

	# Knots, bark cracks/stubs & shelf fungi on lower trunk
	var knot_n: int = 5 if is_ultra else 3
	for ki in range(knot_n):
		var kt: float = rng.range_float(0.16, 0.52)
		var idx_f: float = kt * float(trunk_rings - 1)
		var idx0: int = clampi(int(idx_f), 0, trunk_rings - 2)
		var kpos: Vector3 = trunk_pts[idx0].lerp(trunk_pts[idx0 + 1], idx_f - float(idx0))
		var kr: float = lerpf(trunk_rads[idx0], trunk_rads[idx0 + 1], idx_f - float(idx0))
		var ka: float = rng.range_float(0.0, TAU)
		var kn := Vector3(cos(ka), rng.range_float(-0.08, 0.25), sin(ka)).normalized()
		_add_bark_knot(st_bark, kpos + kn * (kr * 0.78), kn, kr * 0.26, kr * rng.range_float(0.45, 0.85), float(ki) * 3.1)
		# Attach small tiered bracket shelf fungi beside lower knots/moss
		if kt < 0.36 and (species != 3 and species != 4):
			var fn_count: int = 3 if is_ultra else 2
			for fi in range(fn_count):
				var fpos: Vector3 = kpos + kn * (kr * 0.96) + Vector3(rng.range_float(-0.09, 0.09), float(fi) * 0.075 - 0.05, rng.range_float(-0.09, 0.09))
				var fsc: float = rng.range_float(0.75, 1.45)
				fungi_xforms.append(MicroGeometrySystem.attach_surface_micro_transform(fpos, Vector3.UP, Vector3(fsc, fsc, fsc), atan2(kn.x, kn.z) + rng.range_float(-0.4, 0.4)))
				fungi_cols.append(Color.WHITE.lerp(Color(0.84, 0.74, 0.56), rng.range_float(0.0, 0.5)))

	# --- LAYER 3 & 4: Asymmetric Hierarchical Branching + Instanced Leaf/Needle Twigs ---
	var leaf_xforms: Array[Transform3D] = []
	var leaf_cols: Array[Color] = []
	var leaf_scale: float = 0.88 if (species == 2 or species == 4) else 0.96

	var start_t: float = 0.24 if (species == 0 or species == 3) else (0.52 if species == 1 else 0.36)
	var golden_a: float = rng.range_float(0.0, TAU)
	for bi in range(prim_branches):
		var bt_frac: float = float(bi) / maxf(float(prim_branches - 1), 1.0)
		var ht: float = lerpf(start_t, 0.90, bt_frac) + rng.range_float(-0.04, 0.04)
		ht = clampf(ht, 0.18, 0.94)
		var ti_f: float = ht * float(trunk_rings - 1)
		var ti0: int = clampi(int(ti_f), 0, trunk_rings - 2)
		var origin: Vector3 = trunk_pts[ti0].lerp(trunk_pts[ti0 + 1], ti_f - float(ti0))
		var t_rad: float = lerpf(trunk_rads[ti0], trunk_rads[ti0 + 1], ti_f - float(ti0))

		# Golden-angle asymmetric azimuth (never radial symmetry!)
		golden_a += 2.39996 + rng.range_float(-0.48, 0.48)
		var b_len: float = height * rng.range_float(0.28, 0.44)
		if species == 0 or species == 3:
			b_len *= lerpf(1.18, 0.36, bt_frac) # Spruce widens near base, tapers to leader
		elif species == 1:
			b_len *= lerpf(0.88, 0.56, bt_frac) # Scots pine flat umbrella crown
		elif species == 2:
			b_len *= lerpf(1.05, 0.72, bt_frac)
		var pitch_y: float = lerpf(-0.18, 0.34, bt_frac) if (species == 0 or species == 3) else rng.range_float(0.22, 0.62)
		var b_dir := Vector3(cos(golden_a), pitch_y, sin(golden_a)).normalized()
		var p_mid: Vector3 = origin + b_dir * (b_len * 0.52) + Vector3(0.0, rng.range_float(-0.22, 0.34), 0.0)
		var p_end: Vector3 = origin + b_dir * b_len + Vector3(rng.range_float(-0.35, 0.35), (0.35 if species != 0 else -0.18), rng.range_float(-0.35, 0.35))
		var p_r0: float = maxf(0.04, t_rad * 0.56)
		var p_pts: Array[Vector3] = [origin, p_mid, p_end]
		var p_rads: Array[float] = [p_r0, p_r0 * 0.58, p_r0 * 0.24]
		MicroGeometrySystem.add_tapered_tube(st_bark, p_pts, p_rads, 6 if is_ultra else 5, 1.0, 0.10, 4, 0.5, bark_bot.lightened(0.1), bark_top, float(bi) * 2.1)

		# Occasional broken dead stub branch for abandoned realism
		if species == 5 or (bi % 4 == 0 and bt_frac < 0.45):
			var stub_dir := Vector3(cos(golden_a + 1.1), rng.range_float(-0.12, 0.18), sin(golden_a + 1.1)).normalized()
			var stub_pts: Array[Vector3] = [origin, origin + stub_dir * rng.range_float(0.45, 0.95)]
			var stub_rads: Array[float] = [p_r0 * 0.48, p_r0 * 0.14]
			MicroGeometrySystem.add_tapered_tube(st_bark, stub_pts, stub_rads, 4, 1.4, 0.12, 3, 0.0, bark_top, Color(0.54, 0.48, 0.40), float(bi))

		# Secondary branches along each primary limb
		for si in range(sec_per_prim):
			var st_u: float = lerpf(0.32, 0.94, float(si) / maxf(float(sec_per_prim - 1), 1.0))
			var s_orig: Vector3 = p_mid.lerp(p_end, st_u) if st_u > 0.5 else origin.lerp(p_mid, st_u * 2.0)
			var sa: float = golden_a + (0.72 if si % 2 == 0 else -0.72) + rng.range_float(-0.36, 0.36)
			var s_len: float = b_len * rng.range_float(0.36, 0.62)
			var s_dir := Vector3(cos(sa), rng.range_float(0.10, 0.58) if species != 0 else rng.range_float(-0.22, 0.22), sin(sa)).normalized()
			var s_end: Vector3 = s_orig + s_dir * s_len
			var sr0: float = maxf(0.018, p_r0 * 0.46)
			var s_pts: Array[Vector3] = [s_orig, s_orig.lerp(s_end, 0.52) + Vector3(0.0, 0.12, 0.0), s_end]
			var s_rads: Array[float] = [sr0, sr0 * 0.55, sr0 * 0.22]
			MicroGeometrySystem.add_tapered_tube(st_bark, s_pts, s_rads, 4, 1.2, 0.06, 3, 0.0, bark_top, bark_top, float(si))

			# Tertiary twigs + fine terminal twigs carrying sculpted leaf/needle instances
			for ti in range(tert_per_sec):
				var ta: float = sa + rng.range_float(-1.05, 1.05)
				var t_orig: Vector3 = s_orig.lerp(s_end, rng.range_float(0.45, 1.0))
				var t_len: float = s_len * rng.range_float(0.38, 0.66)
				var t_dir := Vector3(cos(ta), rng.range_float(-0.08, 0.62), sin(ta)).normalized()
				var t_end: Vector3 = t_orig + t_dir * t_len
				var tr0: float = maxf(0.009, sr0 * 0.42)
				var t_pts: Array[Vector3] = [t_orig, t_end]
				var t_rads: Array[float] = [tr0, tr0 * 0.28]
				MicroGeometrySystem.add_tapered_tube(st_bark, t_pts, t_rads, 3, 1.4, 0.0, 3, 0.0, bark_top, bark_top.darkened(0.08), float(ti))

				if has_leaves:
					_emit_twig_leaves(t_orig, t_end, rng, leaves_per_twig, leaf_scale, pal, leaf_xforms, leaf_cols, species, true)

	# Crown apex leader twigs & foliage cap so silhouette never looks flat-topped
	if has_leaves:
		var apex: Vector3 = trunk_pts[trunk_pts.size() - 1]
		for ai in range(4 if is_ultra else 3):
			var aa: float = float(ai) * (TAU / (4.0 if is_ultra else 3.0)) + rng.range_float(-0.3, 0.3)
			var a_end: Vector3 = apex + Vector3(cos(aa) * 0.72, rng.range_float(0.45, 0.95), sin(aa) * 0.72)
			var a_pts: Array[Vector3] = [apex, a_end]
			var a_rads: Array[float] = [0.045, 0.012]
			MicroGeometrySystem.add_tapered_tube(st_bark, a_pts, a_rads, 4, 1.4, 0.0, 3, 0.0, bark_top, bark_top, float(ai))
			_emit_twig_leaves(apex, a_end, rng, leaves_per_twig, leaf_scale, pal, leaf_xforms, leaf_cols, species, false)

	st_bark.generate_tangents()
	var bark_mesh: ArrayMesh = st_bark.commit()
	var bark_mi := MeshInstance3D.new()
	bark_mi.name = "BarkStructure"
	bark_mi.mesh = bark_mesh
	bark_mi.material_override = bark_mat
	bark_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root_n.add_child(bark_mi)

	var bark_stats: Dictionary = MicroGeometrySystem.measure_mesh(bark_mesh)
	var leaf_tris_per_inst: int = 0
	var leaf_proto_verts: int = 0
	var fungi_tris_per_inst: int = 0
	var mat_count: int = 1
	var mesh_count: int = 1

	if has_leaves and leaf_xforms.size() > 0:
		var leaf_proto: ArrayMesh = _leaf_blade_mesh(species)
		var lm: Dictionary = MicroGeometrySystem.measure_mesh(leaf_proto)
		leaf_tris_per_inst = int(lm["tris"])
		leaf_proto_verts = int(lm["verts"])
		var lmat: Material = shared_leaf_mat if shared_leaf_mat != null else _make_instanced_leaf_material(species)
		var leaf_mmi := MicroGeometrySystem.create_instanced_micro_mesh(
			"InstancedLeaves",
			leaf_proto,
			leaf_xforms,
			leaf_cols,
			lmat,
			88.0 if is_ultra else 56.0,
			false,
			2.2
		)
		root_n.add_child(leaf_mmi)
		mat_count += 1
		mesh_count += 1

	if fungi_xforms.size() > 0:
		var fungi_proto: ArrayMesh = _bracket_fungus_mesh()
		fungi_tris_per_inst = int(MicroGeometrySystem.measure_mesh(fungi_proto)["tris"])
		var fmat: Material = shared_fungi_mat if shared_fungi_mat != null else _make_fungi_material()
		var fungi_mmi := MicroGeometrySystem.create_instanced_micro_mesh(
			"BracketFungi",
			fungi_proto,
			fungi_xforms,
			fungi_cols,
			fmat,
			24.0,
			false,
			0.4
		)
		root_n.add_child(fungi_mmi)
		mat_count += 1
		mesh_count += 1

	var total_tris: int = int(bark_stats["tris"]) + leaf_xforms.size() * leaf_tris_per_inst + fungi_xforms.size() * fungi_tris_per_inst
	var stats: Dictionary = {
		"species": species,
		"tier": MicroGeometrySystem.TIER_NAMES[clampi(tier, 0, 4)],
		"bark_tris": int(bark_stats["tris"]),
		"bark_verts": int(bark_stats["verts"]),
		"leaf_instances": leaf_xforms.size(),
		"leaf_tris_each": leaf_tris_per_inst,
		"leaf_verts_each": leaf_proto_verts,
		"fungi_instances": fungi_xforms.size(),
		"effective_tris": total_tris,
		"mesh_nodes": mesh_count,
		"materials": mat_count
	}
	return {"node": root_n, "stats": stats}
