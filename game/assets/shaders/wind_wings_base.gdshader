shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// 《光蚀之屿 · Luxnoria》 Refractive Prism Sail Wings Pass 1 (Sea-Salt Glass & Pale Anchor-Gold Trim)

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 root_color : source_color = vec3(0.42, 0.80, 0.88);
uniform vec3 mid_color  : source_color = vec3(0.84, 0.96, 0.98);
uniform vec3 tip_color  : source_color = vec3(0.98, 0.89, 0.62);
uniform float wing_alpha : hint_range(0.0, 1.0) = 0.54;
uniform float flap_wave_amp : hint_range(0.0, 2.0) = 1.0;

varying vec4 v_fdata;

void vertex() {
	v_fdata = COLOR;
	float feather_index = COLOR.r * 24.0;
	float len_w = max(0.25, COLOR.g);
	float tip_w = UV.y * UV.y;
	float wave = sin(TIME * 4.0 - feather_index * 0.3 - UV.y * 2.1);
	float ripple = cos(TIME * 5.6 - feather_index * 0.45 - UV.y * 3.8);
	VERTEX += NORMAL * (wave * 0.085 + ripple * 0.018) * tip_w * len_w * flap_wave_amp;
	VERTEX.z += wave * 0.055 * tip_w * len_w * flap_wave_amp;
}

void fragment() {
	float u = UV.x;
	float v = UV.y;

	float shape_w = sin(pow(clamp(v, 0.0, 1.0), 0.64) * 3.14159265) * (1.0 - 0.14 * v);
	float dist_spine = abs(u - 0.5) * 2.0;

	float n1 = texture(noise_tex, vec2(u * 2.2, v * 1.6 - TIME * 0.52)).r;
	float n2 = texture(noise_tex, vec2(u * 4.6 + 0.37, v * 2.8 - TIME * 0.86)).r;
	float wisp_noise = n1 * 0.62 + n2 * 0.38;

	float tip_zone = smoothstep(0.62, 0.98, v);
	float edge_erode = mix(0.16, 0.58, tip_zone) * (1.0 - wisp_noise);
	float eff_half_w = max(0.0, shape_w - edge_erode);

	float edge_soft = 1.0 - smoothstep(max(0.01, eff_half_w - 0.24 - tip_zone * 0.18), eff_half_w + 0.06, dist_spine);

	float tip_cut = smoothstep(0.66, 0.99, v);
	float tip_silk = smoothstep(tip_cut * 0.86, tip_cut * 0.86 + 0.28, wisp_noise + 0.16 * (1.0 - dist_spine));
	float tip_fade = (1.0 - smoothstep(0.82, 0.995, v)) * mix(1.0, tip_silk, smoothstep(0.60, 0.92, v));

	float quill = exp(-dist_spine * 15.0) * (1.0 - v * 0.42);
	float barb_wave = sin((v * 38.0 - dist_spine * 11.5) * 3.14159265) * 0.5 + 0.5;
	float barb_gaps = mix(0.84, 1.0, barb_wave);
	float root_fade = smoothstep(0.0, 0.09, v);

	vec3 col = mix(root_color, mid_color, smoothstep(0.08, 0.52, v));
	col = mix(col, tip_color, smoothstep(0.48, 0.90, v));
	col = col * barb_gaps + tip_color * quill * 0.35;

	float alpha = edge_soft * tip_fade * root_fade * mix(0.92, 0.55, tip_zone) * wing_alpha;
	if (alpha < 0.01) {
		discard;
	}

	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.85);
}
