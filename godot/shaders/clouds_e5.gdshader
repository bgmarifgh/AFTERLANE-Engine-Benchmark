shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_front;

// AFTERLANE E5 — Lightweight GL Compatibility / OpenGL ES 3.0 Procedural Cloud Dome
// ZERO texture samplers (pure drifting 2-octave fBM overcast/fair-weather clouds).
// Drawn on a single low-poly upper hemisphere shell; syncs with DayNightController & WeatherController.

uniform float cloud_cover = 0.12;
uniform float wind_speed = 0.25;
uniform vec2 wind_dir = vec2(0.85, 0.52);
uniform vec3 cloud_lit_color : source_color = vec3(0.92, 0.91, 0.88);
uniform vec3 cloud_shadow_color : source_color = vec3(0.36, 0.40, 0.45);

varying vec3 v_dir;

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
	v_dir = normalize(VERTEX);
}

void fragment() {
	float h = v_dir.y;
	if (h < 0.02) {
		discard;
	}
	// Planar sky projection prevents pole pinching and stays smooth near horizon
	vec2 uv = v_dir.xz / max(h + 0.18, 0.22);
	vec2 drift = wind_dir * TIME * (0.012 + wind_speed * 0.032);
	float n1 = vnoise(uv * 1.45 + drift);
	float n2 = vnoise(uv * 3.15 + drift * 1.45 + vec2(5.2, 1.7));
	float fbm = n1 * 0.65 + n2 * 0.35;

	float threshold = mix(0.76, 0.22, clamp(cloud_cover, 0.0, 1.0));
	float softness = mix(0.18, 0.26, clamp(cloud_cover, 0.0, 1.0));
	float density = smoothstep(threshold, threshold + softness, fbm);

	// Fade gently into horizon fog band so dome never cuts a sharp seam
	float horizon_fade = smoothstep(0.03, 0.24, h);
	float alpha = density * horizon_fade * mix(0.55, 0.88, clamp(cloud_cover, 0.0, 1.0));

	vec3 col = mix(cloud_shadow_color, cloud_lit_color, smoothstep(0.28, 0.78, n1 * 0.7 + n2 * 0.3));
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.90);
}
