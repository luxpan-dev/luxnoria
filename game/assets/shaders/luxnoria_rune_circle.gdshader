shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never;

// 《玄墟》 Analytical Polar SDF Spirit-Bond Resonance Circle & Wind-Blossom Emblem (2 Triangles!)

uniform vec3 core_color : source_color = vec3(0.42, 0.96, 0.86);
uniform vec3 edge_color : source_color = vec3(0.10, 0.44, 0.46);
uniform float progress : hint_range(0.0, 1.0) = 0.25;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float is_harmony : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float ang = atan(p.y, p.x);

	float ring_outer_rim  = smoothstep(0.048, 0.018, abs(r - 0.90));
	float ring_outer_core = smoothstep(0.020, 0.004, abs(r - 0.90));

	float ring_mid_rim    = smoothstep(0.036, 0.014, abs(r - 0.68));
	float ring_mid_core   = smoothstep(0.015, 0.003, abs(r - 0.68));

	float ring_inner_rim  = smoothstep(0.032, 0.012, abs(r - 0.46));
	float ring_inner_core = smoothstep(0.014, 0.003, abs(r - 0.46));

	// Rotating ancient Luxnoria spirit glyph ring
	float outer_ang = ang - TIME * 1.15;
	float seg16 = abs(sin(outer_ang * 8.0));
	float rune_band = smoothstep(0.70, 0.72, r) * (1.0 - smoothstep(0.86, 0.88, r));
	float rune_glyphs = smoothstep(0.58, 0.84, seg16) * rune_band * (0.55 + 0.45 * step(0.32, fract(outer_ang * 5.09295 + r * 5.0)));

	// 6-petal wind-blossom resonance crest
	float petal_r = 0.56 + 0.09 * cos((ang + TIME * 0.92) * 6.0);
	float petal_rim  = smoothstep(0.032, 0.010, abs(r - petal_r));
	float petal_core = smoothstep(0.012, 0.002, abs(r - petal_r));

	float wave_r = clamp(progress * 1.08, 0.08, 0.96);
	float wave = smoothstep(0.065, 0.0, abs(r - wave_r)) * (1.0 - progress);

	float rim_mask = clamp(ring_outer_rim + ring_mid_rim + ring_inner_rim + petal_rim + rune_glyphs * 0.85, 0.0, 1.0);
	float core_mask = clamp(ring_outer_core + ring_mid_core + ring_inner_core + petal_core + rune_glyphs * 0.65 + wave, 0.0, 1.0);

	vec3 col = mix(edge_color, core_color, clamp(core_mask * 0.92, 0.0, 1.0));
	float alpha = clamp(rim_mask * 0.72 + core_mask * 0.22 + wave * 0.45, 0.0, 0.82);

	// Rotating Harmony Swirl Core for Ultimate Resonance Skill [5]
	if (is_harmony > 0.5 && r < 0.45) {
		float ta = ang + TIME * 2.1;
		vec2 rp = vec2(cos(ta), sin(ta)) * (r / 0.45);
		float s_curve = smoothstep(-0.06, 0.06, rp.x - sin(rp.y * 3.14159) * 0.26);
		float dot_top = 1.0 - smoothstep(0.08, 0.13, length(rp - vec2(0.0, 0.5)));
		float dot_bot = 1.0 - smoothstep(0.08, 0.13, length(rp - vec2(0.0, -0.5)));
		vec3 h_col = mix(edge_color * 0.75, core_color, s_curve);
		h_col = mix(h_col, core_color * 1.15, dot_bot);
		h_col = mix(h_col, edge_color * 1.25, dot_top);
		float inner_fade = 1.0 - smoothstep(0.41, 0.45, r);
		col = mix(col, h_col, inner_fade * 0.88);
		alpha = max(alpha, inner_fade * 0.68);
	}

	float life = smoothstep(0.0, 0.08, progress) * (1.0 - smoothstep(0.72, 1.0, progress));
	float final_a = clamp(alpha * life * fade_alpha, 0.0, 0.84);
	ALBEDO = col * final_a * 1.26;
	ALPHA = final_a;
}
