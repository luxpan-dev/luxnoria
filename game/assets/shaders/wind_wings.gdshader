shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// 《光蚀之屿 · Luxnoria》 Refractive Prism Sail Wings Pass 2 (Delicate Prismatic Shimmer, Zero Blinding Neon)

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 root_color : source_color = vec3(0.46, 0.84, 0.92);
uniform vec3 mid_color  : source_color = vec3(0.86, 0.97, 1.00);
uniform vec3 tip_color  : source_color = vec3(0.98, 0.88, 0.58);
uniform float energy : hint_range(0.2, 1.6) = 0.58;
uniform float wing_alpha : hint_range(0.0, 1.0) = 0.62;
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

	float n1 = texture(noise_tex, vec2(u * 2.4, v * 1.8 - TIME * 0.82)).r;
	float n2 = texture(noise_tex, vec2(u * 5.2 + 0.19, v * 3.2 - TIME * 1.35)).r;
	float wisp = n1 * 0.58 + n2 * 0.42;

	float tip_zone = smoothstep(0.62, 0.98, v);
	float edge_erode = mix(0.10, 0.46, tip_zone) * (1.0 - wisp);
	float eff_half_w = max(0.0, shape_w - edge_erode);
	float edge_soft = 1.0 - smoothstep(max(0.01, eff_half_w - 0.28 - tip_zone * 0.22), eff_half_w + 0.10, dist_spine);

	float tip_dissolve = smoothstep(0.64, 0.99, v);
	float silk_threads = smoothstep(tip_dissolve * 0.74, tip_dissolve * 0.74 + 0.26, wisp + 0.12 * (1.0 - dist_spine));
	float tip_fade = (1.0 - smoothstep(0.86, 0.998, v)) * mix(1.0, silk_threads, smoothstep(0.58, 0.94, v));

	float quill = exp(-dist_spine * 16.0) * (1.0 - v * 0.25);
	float stream_a = smoothstep(0.46, 0.92, sin(v * 14.0 - TIME * 5.0 + wisp * 3.4) * 0.5 + 0.5);
	float stream_b = smoothstep(0.56, 0.96, n2) * (0.45 + 0.55 * tip_zone);
	float energy_veil = (quill * 0.62 + stream_a * 0.42 + stream_b * 0.55) * edge_soft;

	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.4) * edge_soft * 0.48;

	float tip_mist = tip_zone * (1.0 - smoothstep(0.88, 0.995, v)) * wisp * edge_soft * 0.65;

	vec3 col = mix(root_color, mid_color, smoothstep(0.10, 0.54, v));
	col = mix(col, tip_color, smoothstep(0.46, 0.92, v));

	float root_fade = smoothstep(0.0, 0.10, v);
	float intensity = (energy_veil + fresnel + tip_mist) * tip_fade * root_fade * wing_alpha;
	if (intensity < 0.008) {
		discard;
	}

	ALBEDO = col * intensity * energy;
	ALPHA = clamp(intensity, 0.0, 0.90);
}
