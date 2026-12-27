shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_disabled;

// AFTERLANE E1 — Lightweight GL Compatibility / OpenGL ES 3.0 Terrain Splat Shader
// Blends 5 CC0 Poly Haven albedos + 2 detail normals using vertex color weights:
//   COLOR.r = worn rural dirt-and-gravel road (dual tire ruts, dusty center crown, gravel shoulders)
//   COLOR.g = worn dirt trail & shelter clearing pad
//   COLOR.b = woodland forest floor (leaf litter & loam)
//   COLOR.a = steep slope / ridge rock exposure
// Total fragment texture samplers: 7 (well under ES 3.0's 16-unit guarantee).

uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D road_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D road_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;

uniform float road_center_z = 14.0;
uniform float road_half_width = 3.2;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	vec2 uv_ground = wp * 0.16;
	vec2 uv_road = wp * 0.30;
	vec2 uv_rock = wp * 0.12;

	// Macro anti-tiling tone shift (arithmetic only, zero extra texture fetches)
	float macro_a = vnoise(wp * 0.032);
	float macro_b = vnoise(wp * 0.095 + vec2(11.3, 4.7));
	float macro_tone = mix(0.84, 1.12, macro_a * 0.65 + macro_b * 0.35);

	float w_road = clamp(COLOR.r, 0.0, 1.0);
	float w_dirt = clamp(COLOR.g, 0.0, 1.0);
	float w_forest = clamp(COLOR.b, 0.0, 1.0);
	float w_rock = clamp(COLOR.a, 0.0, 1.0);

	// Soft edge noise breakup between dirt, grass, and woodland litter
	float edge_n = (macro_b - 0.5) * 0.24;
	w_dirt = clamp(w_dirt + edge_n * smoothstep(0.02, 0.35, w_dirt), 0.0, 1.0);
	w_forest = clamp(w_forest + edge_n * smoothstep(0.02, 0.35, w_forest), 0.0, 1.0);

	// Base meadow grass takes remaining weight
	float w_grass = clamp(1.0 - max(w_road, max(w_dirt, max(w_forest, w_rock))), 0.0, 1.0);

	vec3 c_grass = texture(grass_tex, uv_ground).rgb * mix(vec3(0.86, 0.88, 0.78), vec3(1.00, 0.96, 0.86), macro_a);
	vec3 c_forest = texture(forest_tex, uv_ground * 1.15).rgb;
	vec3 c_dirt = texture(dirt_tex, uv_ground * 1.25).rgb;
	vec3 c_gravel_agg = texture(road_tex, uv_road).rgb;
	vec3 c_rock = texture(rock_tex, uv_rock).rgb;

	// Believable abandoned rural dirt-and-gravel road (no painted highway stripes)
	float curve = sin(wp.x * 0.022) * 3.5 * clamp((abs(wp.x) - 16.0) / 35.0, 0.0, 1.0);
	float dz = abs(wp.y - (road_center_z + curve));
	float grit_var = vnoise(wp * 0.42 + vec2(4.3, 9.1));

	// Compacted earth + crushed limestone/slate gravel aggregate
	vec3 c_road = mix(c_dirt * 0.92, c_gravel_agg * vec3(1.06, 1.02, 0.94), 0.48 + grit_var * 0.22);
	c_road = mix(c_road, c_rock * vec3(0.95, 0.92, 0.86), 0.22 * macro_b);

	// Dual worn vehicle tire wheel-ruts (darker, slightly more compacted earth at +/- 1.05 m)
	float rut = exp(-pow((dz - 1.05) / 0.42, 2.0));
	c_road = mix(c_road, c_dirt * 0.68, rut * (0.58 + 0.20 * macro_a));

	// Subtle overgrown center crown ridge along disused middle strip
	float crown = (1.0 - smoothstep(0.08, 0.58, dz)) * smoothstep(0.28, 0.80, macro_a * 0.6 + grit_var * 0.4);
	c_road = mix(c_road, mix(c_grass * 0.82, c_gravel_agg * 1.02, 0.42), crown * 0.42);

	// Soft dusty gravel shoulders tapering into roadside grass & loam
	float shoulder = smoothstep(road_half_width - 0.95, road_half_width + 0.75, dz);
	c_road = mix(c_road, mix(c_dirt * 0.88, c_grass * 0.86, shoulder * 0.45), shoulder * 0.65);

	vec3 col = c_grass * w_grass;
	col = mix(col, c_forest, w_forest);
	col = mix(col, c_rock, w_rock);
	col = mix(col, c_dirt, w_dirt * (1.0 - w_road * 0.85));
	col = mix(col, c_road, smoothstep(0.05, 0.86, w_road));

	// Apply subtle large-scale variation so the 256 m clearing & ridges never look tiled
	ALBEDO = col * mix(macro_tone, 1.0, w_road * 0.35);

	// Blend ground normal and compacted gravel-aggregate normal
	vec3 n_ground = texture(grass_normal_tex, uv_ground).rgb;
	vec3 n_road = texture(road_normal_tex, uv_road).rgb;
	NORMAL_MAP = mix(n_ground, n_road, w_road * 0.75);
	NORMAL_MAP_DEPTH = mix(0.62, 0.72, w_road);

	ROUGHNESS = mix(0.95, 0.90, rut * w_road);
	METALLIC = 0.0;
}
