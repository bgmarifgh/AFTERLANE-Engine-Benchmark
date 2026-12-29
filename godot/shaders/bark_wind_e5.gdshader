shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_disabled;

// AFTERLANE E5 — Lightweight GL Compatibility / OpenGL ES 3.0 Wind-Animated Bark Shader
// Matches foliage_wind_e5.gdshader phase & bend exactly so canopies remain anchored to trunks.
// Backface culling preserved (cull_back) for mobile fill-rate savings on Adreno 612.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap, repeat_enable;
uniform float use_orm = 0.0;
uniform float normal_scale = 0.85;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float wind_strength = 0.22;
uniform vec2 wind_dir = vec2(0.85, 0.52);
uniform float sway_amp = 0.14;
uniform float ref_height = 6.5;
uniform float wind_max_dist = 82.0;
uniform float wetness = 0.0;

varying vec4 v_col;
varying float v_local_y;

void vertex() {
	v_col = COLOR;
	v_local_y = VERTEX.y;
	vec3 inst_world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float cam_dist = length(inst_world - CAMERA_POSITION_WORLD);
	float dist_mask = 1.0 - smoothstep(wind_max_dist * 0.65, wind_max_dist, cam_dist);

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
	vec3 tex = texture(albedo_tex, UV).rgb * tint_color.rgb * v_col.rgb;
	float ao_v = 1.0;
	float base_rough = 0.95;
	if (use_orm > 0.5) {
		vec3 orm = texture(orm_tex, UV).rgb;
		ao_v = mix(1.0, orm.r, 0.55);
		base_rough = orm.g;
	}
	// Subtle moss/damp darkening near tree root base
	float root_moss = 1.0 - smoothstep(0.1, 1.9, v_local_y);
	tex = mix(tex, tex * vec3(0.76, 0.88, 0.64), root_moss * 0.42);
	float damp = mix(1.0, 0.72, clamp(wetness, 0.0, 1.0));
	ALBEDO = tex * ao_v * damp;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_scale;
	ROUGHNESS = mix(base_rough, 0.60, clamp(wetness, 0.0, 1.0));
	METALLIC = 0.0;
}
