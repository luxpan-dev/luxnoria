shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_disabled;

// 《玄墟》 Ghibli Wind-Swept Sunlit Grass Sea Shader (Linear Color Space + Interactive Trampling)
uniform vec3 player_pos = vec3(0.0, 0.0, 0.0);
uniform float wind_strength = 1.0;
uniform float snow_amount : hint_range(0.0, 1.0) = 0.0;

varying float v_height;
varying float v_seed;

vec3 to_linear(vec3 srgb) {
	return pow(max(srgb, vec3(0.0)), vec3(2.2));
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	vec3 inst_world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = clamp(VERTEX.y / 0.52, 0.0, 1.0);
	v_height = h;
	v_seed = hash21(floor(inst_world.xz * 2.0));

	vec2 wind_dir = normalize(vec2(0.82, 0.57));
	float wave_coord = dot(inst_world.xz, wind_dir) * 0.14 - TIME * (1.75 + wind_strength * 0.55);
	float gust = sin(wave_coord) * 0.58 + sin(wave_coord * 2.3 + v_seed * 6.28) * 0.26 + 0.36;
	float sway = gust * 0.22 * wind_strength * h * h;

	vec3 disp = vec3(wind_dir.x * sway, -abs(sway) * 0.24 * h, wind_dir.y * sway);

	// Real-time Player Trampling Interaction
	vec3 blade_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 to_blade = blade_w.xz - player_pos.xz;
	float dist_p = length(to_blade);
	if (dist_p < 1.8 && abs(blade_w.y - player_pos.y) < 2.2) {
		float push = smoothstep(1.8, 0.25, dist_p) * h;
		vec2 push_dir = to_blade / max(dist_p, 0.001);
		disp.x += push_dir.x * push * 0.42;
		disp.z += push_dir.y * push * 0.42;
		disp.y -= push * 0.26;
	}

	VERTEX += disp;
	NORMAL = normalize(vec3(0.0, 1.0, 0.0));
}

void fragment() {
	// Sunlit Sea-Salt Storybook Grass: warm olive root -> sunlit wheat-gold tips (zero neon saturation)
	vec3 root_col = mix(to_linear(vec3(0.31, 0.44, 0.30)), to_linear(vec3(0.39, 0.50, 0.32)), v_seed);
	vec3 tip_col  = mix(to_linear(vec3(0.58, 0.67, 0.40)), to_linear(vec3(0.73, 0.75, 0.46)), v_seed);
	vec3 col = mix(root_col, tip_col, smoothstep(0.08, 0.90, v_height));

	if (snow_amount > 0.01) {
		col = mix(col, to_linear(vec3(0.88, 0.93, 0.97)), clamp(v_height + 0.25, 0.0, 1.0) * snow_amount * 0.85);
	}

	ALBEDO = col;
	ROUGHNESS = 0.86;
	BACKLIGHT = to_linear(vec3(0.74, 0.76, 0.44)) * v_height * 0.55;
}
