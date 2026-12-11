shader_type spatial;
render_mode cull_disabled, diffuse_toon;

// 《玄墟》 Windhaven Camp Warm Ghibli Weathered Terracotta & Cedar Shingle Roof Shader
uniform vec3 tile_base_color : source_color = vec3(0.60, 0.34, 0.26);
uniform vec3 tile_highlight_color : source_color = vec3(0.74, 0.46, 0.36);
uniform vec3 tile_grout_color : source_color = vec3(0.28, 0.16, 0.13);
uniform vec3 eave_trim_color : source_color = vec3(0.46, 0.32, 0.22);
uniform vec3 moss_tint : source_color = vec3(0.30, 0.46, 0.28);

varying vec3 v_world_pos;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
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
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float row_idx = floor(UV.y * 14.0);
	float course_f = fract(UV.y * 14.0);
	float stagger = mod(row_idx, 2.0) * 0.5;
	float shingle_x = UV.x * 16.0 + stagger;
	float col_idx = floor(shingle_x);
	float col_f = fract(shingle_x);

	float course_shadow = smoothstep(0.0, 0.22, course_f);
	float seam_x = smoothstep(0.0, 0.09, min(col_f, 1.0 - col_f));
	float grain = noise2(vec2(UV.x * 48.0, UV.y * 14.0)) * 0.65 + noise2(v_world_pos.xz * 2.4) * 0.35;
	float tile_var = (hash21(vec2(col_idx, row_idx)) - 0.5) * 0.20;

	vec3 col = mix(tile_grout_color, tile_base_color, course_shadow * (0.68 + 0.32 * seam_x));
	col = mix(col, tile_highlight_color, smoothstep(0.34, 0.84, grain) * course_shadow * 0.54);
	col *= (1.0 + tile_var);

	float eave_band = smoothstep(0.93, 0.96, UV.y);
	col = mix(col, eave_trim_color, eave_band * 0.78);

	float weather_n = noise2(v_world_pos.xz * 0.85) * 0.6 + noise2(v_world_pos.xz * 2.8) * 0.4;
	float moss_mask = smoothstep(0.56, 0.86, weather_n) * (1.0 - eave_band) * 0.36;
	col = mix(col, moss_tint, moss_mask);
	// Softly desaturate bright orange-red roof hues toward weathered Ghibli terracotta
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(lum) * vec3(1.04, 0.96, 0.90), 0.18);

	vec3 n_perturb = normalize(vec3((col_f < 0.08 ? -0.22 : (col_f > 0.92 ? 0.22 : 0.0)), (course_f < 0.16 ? -0.32 : 0.05), 1.0));
	NORMAL_MAP = n_perturb * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.78;

	ALBEDO = col;
	METALLIC = 0.0;
	ROUGHNESS = 0.86;
	SPECULAR = 0.14;
}
