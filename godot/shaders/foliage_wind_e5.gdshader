shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_lambert, specular_disabled;

// AFTERLANE E5 — Lightweight GL Compatibility / OpenGL ES 3.0 Wind-Animated Foliage Shader
// Varied per-instance wind sway anchored cleanly at VERTEX.y = 0, distance-faded to avoid
// wasting vertex work on far vegetation. Reuses existing Poly Haven alpha-scissor cutouts.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float alpha_scissor_threshold : hint_range(0.0, 1.0) = 0.42;
uniform float wind_strength = 0.22;
uniform vec2 wind_dir = vec2(0.85, 0.52);
uniform float sway_amp = 0.14;
uniform float ref_height = 4.0;
uniform float wind_max_dist = 82.0;
uniform float wetness = 0.0;
uniform float use_scissor = 1.0;

varying vec4 v_col;

void vertex() {
	v_col = COLOR;
	// Base world position of this instance (for per-instance out-of-phase wind motion)
	vec3 inst_world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float cam_dist = length(inst_world - CAMERA_POSITION_WORLD);
	float dist_mask = 1.0 - smoothstep(wind_max_dist * 0.65, wind_max_dist, cam_dist);

	// Anchor roots strictly at y <= 0; bend upper foliage smoothly upward
	float h_norm = clamp(VERTEX.y / max(ref_height, 0.25), 0.0, 1.35);
	float bend = h_norm * h_norm;

	float phase = inst_world.x * 0.37 + inst_world.z * 0.29 + VERTEX.x * 0.45 + VERTEX.z * 0.38;
	float gust = sin(TIME * (1.2 + wind_strength * 1.4) + phase);
	float flutter = sin(TIME * (3.1 + wind_strength * 2.2) + phase * 2.13) * 0.32;
	float disp = (gust + flutter) * sway_amp * wind_strength * bend * dist_mask;

	VERTEX.x += wind_dir.x * disp;
	VERTEX.z += wind_dir.y * disp;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (use_scissor > 0.5 && tex.a < alpha_scissor_threshold) {
		discard;
	}
	// Subtle rain darkening (matte Lambert keeps wet leaves looking damp, never plastic)
	float damp = mix(1.0, 0.80, clamp(wetness, 0.0, 1.0));
	ALBEDO = tex.rgb * v_col.rgb * damp;
	ROUGHNESS = mix(0.92, 0.58, clamp(wetness, 0.0, 1.0));
	METALLIC = 0.0;
}
