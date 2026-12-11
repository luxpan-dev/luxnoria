shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// 《光蚀之屿 · Luxnoria》 Painterly Storybook Foliage Shader
// Uses per-species baked outward crown normals + physically attenuated multi-light cel shading + soft SSS

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 canopy_warm : source_color = vec3(0.44, 0.62, 0.34);
uniform vec3 canopy_cool : source_color = vec3(0.18, 0.36, 0.34);
uniform vec3 canopy_sss  : source_color = vec3(0.68, 0.80, 0.44);
uniform float wind_strength = 1.0;
uniform float snow_amount : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_n;
varying float v_seed;
varying float v_local_y;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	vec3 inst_pos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_seed = hash21(floor(inst_pos.xz * 0.22));
	v_local_y = VERTEX.y;

	float sway_w = clamp(VERTEX.y * 0.14, 0.15, 1.0) * (1.0 - UV.y * 0.5);
	float sway_x = sin(TIME * 1.85 + inst_pos.x * 0.45 + wp.z * 0.25) * 0.11 * sway_w * wind_strength;
	float sway_z = cos(TIME * 1.50 + inst_pos.z * 0.42 - wp.x * 0.22) * 0.09 * sway_w * wind_strength;
	VERTEX.x += sway_x;
	VERTEX.z += sway_z;

	// Preserve smooth per-species outward crown normals baked in mesh geometry
	v_world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 tex = texture(leaf_tex, UV);
	if (tex.a < 0.44) {
		discard;
	}
	float top_grad = clamp(v_world_n.y * 0.58 + clamp(v_local_y * 0.10, 0.0, 0.42) + 0.12, 0.0, 1.0);
	vec3 col = mix(canopy_cool, canopy_warm, smoothstep(0.10, 0.86, top_grad));
	// Gentle organic per-tree hue/value variation (never turns green trees neon yellow!)
	col *= mix(vec3(0.93, 0.97, 1.01), vec3(1.05, 1.02, 0.94), v_seed);
	// Subtle leaf-cluster internal depth & edge brightness
	col *= mix(0.74, 1.12, tex.g);

	if (snow_amount > 0.01) {
		col = mix(col, vec3(0.84, 0.91, 0.97), smoothstep(0.28, 0.72, v_world_n.y) * snow_amount * 0.85);
	}
	ALBEDO = col;
	ROUGHNESS = 0.90;
	METALLIC = 0.0;
	SPECULAR = 0.06;
}

void light() {
	// CRITICAL: always scale by ATTENUATION so distant OmniLight3Ds fall off to zero smoothly!
	float atten = ATTENUATION;
	float ndl = dot(NORMAL, LIGHT);
	float cel = smoothstep(-0.18, 0.34, ndl);
	vec3 shd_col = ALBEDO * vec3(0.46, 0.62, 0.74) * 0.42;
	vec3 lit_col = ALBEDO * vec3(1.04, 1.01, 0.94) * 0.82;
	DIFFUSE_LIGHT += mix(shd_col, lit_col, cel) * LIGHT_COLOR * atten;

	float back_dot = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 3.2);
	float rim_sss = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.6);
	DIFFUSE_LIGHT += canopy_sss * LIGHT_COLOR * atten * (back_dot * 0.24 + rim_sss * cel * 0.16);
}
