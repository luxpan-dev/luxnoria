shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never;

// Next-Gen Daylight-Safe Horizontal Boss Telegraph & Void Rift Shader (Always mounted on flat horizontal PlaneMesh!)
// shape_mode:
//   0 = Double-Ring Arcane Circle Warning (outer fixed rim + inner 0->1 expanding circle)
//   1 = Rectangular Rune Laser Warning Lane (1.6m x 18m with internal forward charge bar & chevrons)
//   2 = High-Altitude Spinning Dark-Violet Void Rift Vortex ("虚空裂缝漩涡")
//   3 = 60-Degree Forward Fan Sector Warning (for 5-blade crescent slash)

uniform int shape_mode = 0;
uniform vec3 warn_color : source_color = vec3(0.92, 0.12, 0.14);
uniform vec3 accent_color : source_color = vec3(1.0, 0.78, 0.28);
uniform vec3 dark_edge : source_color = vec3(0.28, 0.02, 0.06);
uniform float fill_progress : hint_range(0.0, 1.0) = 0.4;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float alpha = 0.0;
	vec3 col = warn_color;

	if (shape_mode == 0) {
		// 0: Horizontal Double-Ring Arcane Circle Warning
		float r = length(p);
		if (r > 1.0) { discard; }
		float ang = atan(p.y, p.x);
		float outer_rim = smoothstep(0.068, 0.008, abs(r - 0.94));
		float rune_ring = smoothstep(0.045, 0.01, abs(r - 0.82)) * (0.55 + 0.45 * sin(ang * 16.0 - TIME * 4.5));
		float prog_r = max(0.02, fill_progress * 0.94);
		float inner_ring = smoothstep(0.068, 0.008, abs(r - prog_r));
		float inner_fill = (1.0 - smoothstep(prog_r - 0.04, prog_r + 0.01, r)) * 0.46;
		float base_disc = (1.0 - smoothstep(0.92, 0.98, r)) * 0.18;
		float pulse = 0.90 + 0.10 * sin(TIME * 16.0);

		col = mix(dark_edge, warn_color, clamp(inner_fill * 1.45 + outer_rim * 0.9 + rune_ring * 0.65, 0.0, 1.0));
		col = mix(col, accent_color, clamp(inner_ring * 1.0 + outer_rim * 0.58, 0.0, 1.0));
		alpha = clamp((base_disc + inner_fill + outer_rim * 0.98 + rune_ring * 0.60 + inner_ring * 1.0) * pulse * fade_alpha, 0.0, 0.95);
	} else if (shape_mode == 1) {
		// 1: Rectangular 1.6m x 18m Rune Laser Lane (UV.y = 0 at Guardian -> 1 at far end!)
		float side_d = abs(UV.x - 0.5) * 2.0;
		float border_x = smoothstep(0.82, 0.96, side_d);
		float border_y = smoothstep(0.96, 1.0, UV.y) + smoothstep(0.04, 0.0, UV.y);
		float border = clamp(border_x + border_y, 0.0, 1.0);

		float charged = 1.0 - smoothstep(fill_progress - 0.04, fill_progress + 0.01, UV.y);
		float lead_bar = smoothstep(0.04, 0.005, abs(UV.y - fill_progress));

		// Animated forward-rushing arcane chevron runes inside the laser lane
		float chev_v = fract(UV.y * 9.0 - TIME * 4.2 + side_d * 0.45);
		float chevron = smoothstep(0.18, 0.04, abs(chev_v - 0.5)) * (1.0 - border_x) * 0.55;
		float pulse = 0.86 + 0.14 * sin(TIME * 18.0);

		col = mix(dark_edge, warn_color, clamp(charged * 0.85 + border * 0.9 + chevron, 0.0, 1.0));
		col = mix(col, accent_color, clamp(lead_bar + border * 0.45, 0.0, 1.0));
		alpha = clamp((0.18 + charged * 0.44 + border * 0.88 + lead_bar * 0.95 + chevron * 0.45) * pulse * fade_alpha, 0.0, 0.92);
	} else if (shape_mode == 2) {
		// 2: High-Altitude Spinning Dark-Violet Void Rift Vortex ("虚空裂缝漩涡")
		float r = length(p);
		if (r > 1.0) { discard; }
		float ang = atan(p.y, p.x);
		float swirl = sin(ang * 5.0 + r * 14.0 - TIME * 7.5) * 0.5 + 0.5;
		float swirl2 = sin(ang * 3.0 - r * 9.0 + TIME * 5.2) * 0.5 + 0.5;
		float vortex = swirl * 0.65 + swirl2 * 0.35;

		float abyss = 1.0 - smoothstep(0.15, 0.48, r);
		float rim_glow = smoothstep(0.16, 0.02, abs(r - (0.58 + vortex * 0.14)));
		float outer_fade = 1.0 - smoothstep(0.68, 0.99, r);

		vec3 abyss_col = vec3(0.04, 0.01, 0.08);
		col = mix(warn_color, accent_color, clamp(rim_glow * 0.85 + vortex * 0.35, 0.0, 1.0));
		col = mix(col, abyss_col, abyss * 0.88);
		alpha = clamp((abyss * 0.92 + outer_fade * (0.35 + vortex * 0.55) + rim_glow * 0.75) * fade_alpha, 0.0, 0.95);
	} else {
		// 3: 60-Degree Forward Fan Sector Warning (origin at bottom center UV = (0.5, 0.0), fanning toward UV.y = 1.0)
		vec2 q = vec2(UV.x - 0.5, UV.y) * 2.0;
		float r = length(q) * 0.5;
		float ang = abs(atan(q.x, max(0.001, q.y))); // 0 straight forward, 0.5236 rad = 30 deg half-angle
		if (r > 1.0 || ang > 0.55) { discard; }
		float edge_ang = smoothstep(0.49, 0.54, ang);
		float edge_r = smoothstep(0.04, 0.008, abs(r - 0.95));
		float prog_arc = smoothstep(0.05, 0.008, abs(r - fill_progress * 0.95));
		float fill_in = (1.0 - smoothstep(fill_progress * 0.92, fill_progress * 0.98, r)) * 0.36;

		col = mix(dark_edge, warn_color, clamp(fill_in * 1.5 + edge_ang + edge_r, 0.0, 1.0));
		col = mix(col, accent_color, clamp(prog_arc + edge_r * 0.5, 0.0, 1.0));
		alpha = clamp((0.14 + fill_in + edge_ang * 0.85 + edge_r * 0.90 + prog_arc * 0.95) * fade_alpha, 0.0, 0.90);
	}

	if (alpha < 0.01) { discard; }
	// High-contrast premultiplied output so telegraphs remain crisp under daylight & green/cyan filters
	ALBEDO = col * alpha * 1.62;
	ALPHA = alpha;
}
