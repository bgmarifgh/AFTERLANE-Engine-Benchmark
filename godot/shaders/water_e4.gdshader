shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// AFTERLANE E4 — Ultra-lightweight GL Compatibility / OpenGL ES 3.0 River & Ditch Water Shader
// ZERO texture samplers (pure procedural ripples + shallow/deep tint + sun specular glint).
// Safe for Adreno 612: no screen-space refraction, no depth prepass, no planar reflection camera.

uniform vec3 shallow_color : source_color = vec3(0.24, 0.30, 0.27);
uniform vec3 deep_color : source_color = vec3(0.09, 0.17, 0.20);
uniform vec3 foam_color : source_color = vec3(0.66, 0.70, 0.68);
uniform float flow_speed = 0.62;
uniform float rain_intensity = 0.0;
uniform float wind_strength = 0.22;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	// COLOR.r = flow direction weight (0 = river flowing +Z, 1 = ditch flowing +X)
	// COLOR.a = bank depth factor (0 = wet shoreline edge, 1 = deep center)
	float is_ditch = COLOR.r;
	float depth_f = clamp(COLOR.a, 0.0, 1.0);

	float wind_boost = 1.0 + wind_strength * 0.65;
	vec2 flow_dir = mix(vec2(0.0, -1.0), vec2(-1.0, 0.0), is_ditch);
	vec2 uv_a = wp * 0.42 + flow_dir * TIME * flow_speed * 0.38 * wind_boost;
	vec2 uv_b = wp * 0.78 + flow_dir * TIME * flow_speed * 0.56 * wind_boost + vec2(3.7, 9.1);

	float n1 = vnoise(uv_a);
	float n2 = vnoise(uv_b);
	float ripple = (n1 * 0.58 + n2 * 0.42) - 0.5;

	// Subtle raindrop ring perturbation when raining
	float rain_ring = 0.0;
	if (rain_intensity > 0.05) {
		vec2 cell = floor(wp * 1.35);
		vec2 loc = fract(wp * 1.35) - 0.5;
		float phase = fract(TIME * 1.8 + hash21(cell));
		float d = length(loc);
		rain_ring = sin((d - phase * 0.46) * 38.0) * (1.0 - phase) * (1.0 - smoothstep(0.0, 0.48, d)) * rain_intensity;
	}

	// Subtle procedural normal perturbation for sunlit water shimmer + wind/rain chop
	float nx = (vnoise(uv_a + vec2(0.18, 0.0)) - n1) * (1.4 + wind_strength * 0.8) + rain_ring * 0.8;
	float nz = (vnoise(uv_b + vec2(0.0, 0.18)) - n2) * (1.4 + wind_strength * 0.8) + rain_ring * 0.8;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(nx * 0.22, 0.0, nz * 0.22, 0.0)).xyz);

	vec3 base_col = mix(shallow_color, deep_color, smoothstep(0.08, 0.78, depth_f));
	base_col += vec3(0.03, 0.04, 0.04) * ripple + vec3(0.05, 0.06, 0.06) * abs(rain_ring);

	// Soft subtle bank/ripple foam without cartoon white outlines
	float bank_foam = (1.0 - smoothstep(0.02, 0.28, depth_f)) * smoothstep(-0.08, 0.24, ripple);
	vec3 col = mix(base_col, foam_color, bank_foam * 0.34);

	ALBEDO = col;
	ROUGHNESS = mix(0.32, 0.16, depth_f);
	METALLIC = 0.06;
	ALPHA = clamp(mix(0.46, 0.88, smoothstep(0.0, 0.55, depth_f)), 0.0, 0.90);
}
