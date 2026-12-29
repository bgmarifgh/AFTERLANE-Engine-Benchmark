shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// AFTERLANE E4 — Ultra-lightweight GL Compatibility / OpenGL ES 3.0 River & Ditch Water Shader
// ZERO texture samplers (pure procedural ripples + shallow/deep tint + sun specular glint).
// Safe for Adreno 612: no screen-space refraction, no depth prepass, no planar reflection camera.

uniform vec3 shallow_color : source_color = vec3(0.24, 0.30, 0.27);
uniform vec3 deep_color : source_color = vec3(0.09, 0.17, 0.20);
uniform vec3 foam_color : source_color = vec3(0.66, 0.70, 0.68);
uniform vec3 sky_horizon_color : source_color = vec3(0.56, 0.62, 0.68);
uniform vec3 sun_dir = vec3(0.5, 0.6, -0.4);
uniform vec3 sun_color : source_color = vec3(1.0, 0.94, 0.84);
uniform float refl_strength = 0.72;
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
	vec3 w_nrm = normalize(vec3(nx * 0.24, 1.0, nz * 0.24));
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(nx * 0.24, 0.0, nz * 0.24, 0.0)).xyz);

	// Procedural animated shallow-water caustic shimmer near banks (0 extra samplers)
	float c1 = abs(vnoise(uv_a * 1.9 + vec2(n2 * 0.45, -n1 * 0.35)) - 0.5);
	float caustic = (1.0 - smoothstep(0.0, 0.16, c1)) * (1.0 - smoothstep(0.08, 0.62, depth_f)) * 0.14;

	vec3 base_col = mix(shallow_color, deep_color, smoothstep(0.08, 0.78, depth_f));
	base_col += vec3(0.03, 0.04, 0.04) * ripple + vec3(0.05, 0.06, 0.06) * abs(rain_ring) + sun_color * caustic;

	// Lightweight Schlick Fresnel sky-horizon reflection + sun ripple glint (replaces planar reflection camera on ES 3.0)
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float ndv = clamp(dot(w_nrm, view_dir), 0.0, 1.0);
	float fresnel = (0.04 + 0.96 * pow(1.0 - ndv, 4.0)) * clamp(refl_strength, 0.0, 1.0);
	vec3 refl_dir = reflect(-view_dir, w_nrm);
	vec3 sky_refl = mix(sky_horizon_color * 0.82, sky_horizon_color * 1.15, clamp(refl_dir.y * 1.8, 0.0, 1.0));
	vec3 s_dir = normalize(sun_dir);
	float sun_spec = pow(max(dot(refl_dir, s_dir), 0.0), 48.0) * 0.65 * (1.0 - rain_intensity * 0.75) * clamp(refl_strength, 0.0, 1.0);

	vec3 col = mix(base_col, sky_refl, fresnel * 0.72) + sun_color * sun_spec;

	// Soft subtle bank/ripple foam without cartoon white outlines
	float bank_foam = (1.0 - smoothstep(0.02, 0.28, depth_f)) * smoothstep(-0.08, 0.24, ripple);
	col = mix(col, foam_color, bank_foam * 0.32);

	ALBEDO = col;
	ROUGHNESS = mix(0.28, 0.12, depth_f);
	METALLIC = 0.08;
	ALPHA = clamp(mix(0.48, 0.90, smoothstep(0.0, 0.55, depth_f) + fresnel * 0.25), 0.0, 0.92);
}
