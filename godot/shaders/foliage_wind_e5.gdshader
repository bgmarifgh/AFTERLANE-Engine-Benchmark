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
uniform vec3 sun_dir = vec3(0.5, 0.6, -0.4);
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.78);
uniform float translucency_strength = 0.24;

varying vec4 v_col;
varying float v_h_norm;
varying vec3 v_world_pos;

void vertex() {
	v_col = COLOR;
	// Base world position of this instance (for per-instance out-of-phase wind motion)
	vec3 inst_world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float cam_dist = length(inst_world - CAMERA_POSITION_WORLD);
	float dist_mask = 1.0 - smoothstep(wind_max_dist * 0.65, wind_max_dist, cam_dist);

	// Anchor roots strictly at y <= 0; bend upper foliage smoothly upward
	float h_norm = clamp(VERTEX.y / max(ref_height, 0.25), 0.0, 1.35);
	v_h_norm = h_norm;
	float bend = h_norm * h_norm;

	float phase = inst_world.x * 0.37 + inst_world.z * 0.29 + VERTEX.x * 0.45 + VERTEX.z * 0.38;
	float gust = sin(TIME * (1.2 + wind_strength * 1.4) + phase);
	float flutter = sin(TIME * (3.1 + wind_strength * 2.2) + phase * 2.13) * 0.32;
	float disp = (gust + flutter) * sway_amp * wind_strength * bend * dist_mask;

	VERTEX.x += wind_dir.x * disp;
	VERTEX.z += wind_dir.y * disp;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (use_scissor > 0.5 && tex.a < alpha_scissor_threshold) {
		discard;
	}
	// Grounded vertical canopy ambient occlusion (lower interior shaded richer, upper crown catches sun)
	float crown_ao = mix(0.68, 1.06, smoothstep(0.05, 0.95, v_h_norm));
	// Subtle rain darkening (matte Lambert keeps wet leaves looking damp, never plastic)
	float damp = mix(1.0, 0.80, clamp(wetness, 0.0, 1.0));
	// Lightweight backlit sun-through-leaves translucency (0 extra texture samplers)
	vec3 view_to_cam = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float back_lit = pow(clamp(dot(-view_to_cam, normalize(sun_dir)), 0.0, 1.0), 3.0);
	float tip_mask = smoothstep(0.22, 0.95, v_h_norm);
	vec3 base_alb = tex.rgb * v_col.rgb * crown_ao * damp;
	ALBEDO = base_alb + sun_color * back_lit * tip_mask * translucency_strength * base_alb * 1.4;
	ROUGHNESS = mix(0.92, 0.58, clamp(wetness, 0.0, 1.0));
	METALLIC = 0.0;
}
