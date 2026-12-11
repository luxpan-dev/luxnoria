shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

// 《光蚀之屿 · Luxnoria》 Sunlit Sea-Salt Storybook Ocean Shader
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D normal_a : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_b : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 shallow_color : source_color = vec3(0.31, 0.76, 0.75);
uniform vec3 mid_color     : source_color = vec3(0.17, 0.54, 0.74);
uniform vec3 deep_color    : source_color = vec3(0.11, 0.32, 0.54);
uniform vec3 foam_color    : source_color = vec3(0.95, 0.98, 0.99);
uniform float night_amount : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;

vec3 to_linear(vec3 srgb) {
	return pow(max(srgb, vec3(0.0)), vec3(2.2));
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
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
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w1 = sin(wp.x * 0.14 + TIME * 1.35) * cos(wp.z * 0.12 + TIME * 1.05);
	float w2 = sin((wp.x - wp.z) * 0.24 - TIME * 1.75) * 0.45;
	VERTEX.y += (w1 + w2) * 0.08;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv_a = v_world_pos.xz * 0.042 + vec2(TIME * 0.022, TIME * 0.015);
	vec2 uv_b = v_world_pos.xz * 0.068 - vec2(TIME * 0.017, -TIME * 0.024);
	vec3 na = texture(normal_a, uv_a).rgb * 2.0 - 1.0;
	vec3 nb = texture(normal_b, uv_b).rgb * 2.0 - 1.0;
	vec3 n_blend = normalize(vec3(na.xy + nb.xy, 1.0));
	NORMAL_MAP = n_blend * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.42;

	// Reconstruct true vertical water depth via depth buffer for luminous shallow lagoon fade
	float raw_depth = texture(depth_tex, SCREEN_UV).r;
	vec4 upos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
	vec3 view_pos = upos.xyz / max(0.0001, upos.w);
	float water_depth = max(0.0, VERTEX.z - view_pos.z);

	float shallow_t = smoothstep(0.0, 3.8, water_depth);
	float deep_t = smoothstep(2.2, 16.0, water_depth);
	vec3 col = mix(shallow_color, mid_color, shallow_t);
	col = mix(col, deep_color, deep_t);

	// Fresnel sky reflection sheen (linear-calibrated to match source_color uniforms)
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.4);
	vec3 sky_refl = mix(to_linear(vec3(0.56, 0.84, 0.96)), to_linear(vec3(0.08, 0.14, 0.26)), night_amount);
	col = mix(col, sky_refl, fres * 0.48);

	// Soft rhythmic coastal surf foam
	float foam_n = noise2(v_world_pos.xz * 0.55 + vec2(TIME * 0.35, -TIME * 0.25));
	float wave_ring = sin(water_depth * 7.5 - TIME * 2.6 + foam_n * 3.0) * 0.5 + 0.5;
	float edge_foam = (1.0 - smoothstep(0.0, 0.65, water_depth)) * 0.92;
	float surf_band = (1.0 - smoothstep(0.15, 2.2, water_depth)) * smoothstep(0.58, 0.86, wave_ring * (0.65 + foam_n * 0.55)) * 0.62;
	float foam = clamp(edge_foam + surf_band, 0.0, 1.0);
	col = mix(col, foam_color, foam * (1.0 - night_amount * 0.45));

	// Subtle sunlit diamond glints on wave crests
	float glint = smoothstep(0.76, 0.96, n_blend.x * 0.5 + 0.5) * smoothstep(0.72, 0.94, foam_n) * (1.0 - night_amount);
	EMISSION = vec3(0.95, 0.98, 1.0) * glint * 0.22;

	ALBEDO = col;
	ALPHA = clamp(0.44 + smoothstep(0.0, 1.8, water_depth) * 0.48 + foam * 0.45, 0.38, 0.95);
	ROUGHNESS = mix(0.09, 0.55, foam);
	METALLIC = 0.0;
	SPECULAR = 0.65;
}
