shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

// AFTERLANE E5 — Lightweight GL Compatibility / OpenGL ES 3.0 GPU-Wrapped Rain Streaks
// 1 draw call via MultiMeshInstance3D, 0 CPU particle updates, 0 texture samplers.
// Each instance wraps seamlessly inside a box centered on player_pos/camera.

uniform float rain_intensity = 0.0;
uniform float wind_strength = 0.6;
uniform vec2 wind_dir = vec2(0.85, 0.52);
uniform vec3 focus_pos = vec3(0.0);
uniform float box_width = 28.0;
uniform float box_height = 15.0;
uniform float shelter_fade = 1.0;
uniform vec3 rain_color : source_color = vec3(0.74, 0.79, 0.84);

varying float v_dist_fade;
varying vec2 v_uv;

void vertex() {
	v_uv = UV;
	// Per-instance deterministic phase stored in COLOR (r=seed_x, g=seed_y, b=seed_z, a=speed_var)
	vec3 seed = COLOR.rgb;
	float spd_mul = mix(0.82, 1.22, COLOR.a);
	float fall_speed = mix(11.0, 15.5, rain_intensity) * spd_mul;

	// Local wrapped coordinates centered around focus_pos
	vec2 base_xz = (seed.xz - 0.5) * box_width;
	vec2 wind_offset = wind_dir * TIME * (2.2 + wind_strength * 4.5);
	vec2 wrap_xz = mod(base_xz + wind_offset + box_width * 0.5, box_width) - box_width * 0.5;
	float wrap_y = mod(seed.y * box_height - TIME * fall_speed, box_height) - 2.2;

	vec3 world_center = focus_pos + vec3(wrap_xz.x, wrap_y, wrap_xz.y);
	// Camera-facing thin streak tilted gently along wind direction
	vec3 to_cam = CAMERA_POSITION_WORLD - world_center;
	float dist = length(to_cam);
	vec3 flat_to_cam = vec3(to_cam.x, 0.0, to_cam.z);
	float flen = max(length(flat_to_cam), 0.001);
	vec3 fwd = flat_to_cam / flen;
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));

	vec3 tilt_up = normalize(vec3(-wind_dir.x * wind_strength * 0.24, 1.0, -wind_dir.y * wind_strength * 0.24));
	float half_w = 0.011 + 0.006 * rain_intensity;
	float half_h = 0.26 + 0.16 * rain_intensity;

	vec3 world_pos = world_center + right * (VERTEX.x * half_w) + tilt_up * (VERTEX.y * half_h);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);

	// Soft distance fade (GLES3-safe ascending smoothstep edges prevent undefined Adreno output)
	float far_fade = 1.0 - smoothstep(box_width * 0.20, box_width * 0.52, dist);
	float near_fade = smoothstep(0.65, 1.8, dist);
	float top_fade = 1.0 - smoothstep(box_height - 5.0, box_height - 2.2, wrap_y);
	v_dist_fade = far_fade * near_fade * top_fade;
}

void fragment() {
	// Soft tapered streak alpha (no texture fetch)
	float dx = abs(v_uv.x - 0.5) * 2.0;
	float tip = max(sin(clamp(v_uv.y, 0.0, 1.0) * 3.14159265), 0.0001);
	float streak = (1.0 - smoothstep(0.25, 1.0, dx)) * pow(tip, 0.65);
	float a = streak * v_dist_fade * rain_intensity * shelter_fade * 0.42;
	if (a < 0.015) {
		discard;
	}
	ALBEDO = rain_color;
	ALPHA = a;
}
