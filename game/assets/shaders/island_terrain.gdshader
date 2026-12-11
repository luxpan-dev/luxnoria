shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// 《玄墟灵岛》 Sunlit Ghibli Archipelago Terrain Shader (60-30-10 Calm Palette)
// Smooth transitions: Seabed Sand -> Wet Shoreline -> Warm Beach -> Sage Meadow -> Cream Flagstone Plazas -> Warm Coastal Cliffs

uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float snow_amount : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

vec3 to_linear(vec3 srgb) {
	return pow(max(srgb, vec3(0.0)), vec3(2.2));
}

vec2 hash22(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(i + vec2(1.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm3(vec2 p) {
	float v = 0.0;
	float a = 0.54;
	for (int i = 0; i < 3; i++) {
		v += a * noise2(p);
		p = p * 2.06 + vec2(11.7, -8.3);
		a *= 0.48;
	}
	return v;
}

vec2 voronoi(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	float f1 = 8.0;
	float f2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g - f + (0.20 + 0.60 * o);
			float d = dot(r, r);
			if (d < f1) { f2 = f1; f1 = d; }
			else if (d < f2) { f2 = d; }
		}
	}
	float s1 = sqrt(max(f1, 0.0001));
	float s2 = sqrt(max(f2, 0.0001));
	return vec2(s1, s2 - s1);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 xz = v_world_pos.xz;
	float h = v_world_pos.y;
	float n_macro = fbm3(xz * 0.028);
	float n_mid = fbm3(xz * 0.16);
	float n_fine = fbm3(xz * 1.65);
	// Painterly wind-swept grass brushstroke micro-grain (eliminates smooth plastic look!)
	float brush = noise2(vec2(xz.x * 2.8 + n_mid * 2.2, xz.y * 6.4 - n_macro * 2.5));
	float micro = noise2(xz * 9.5);

	// 1) Anime Open-World Rich Meadow (deep moss shadow -> olive meadow -> sunlit wild-wheat + subtle wildflower flecks)
	vec3 grass_deep = to_linear(vec3(0.24, 0.37, 0.27));
	vec3 grass_mid  = to_linear(vec3(0.39, 0.51, 0.31));
	vec3 grass_sun  = to_linear(vec3(0.58, 0.62, 0.36));
	vec3 meadow = mix(grass_deep, grass_mid, smoothstep(0.18, 0.78, n_macro * 0.72 + n_mid * 0.28));
	meadow = mix(meadow, grass_sun, smoothstep(0.45, 0.86, n_mid * 0.7 + brush * 0.3) * 0.52);
	meadow *= (0.88 + brush * 0.16 + micro * 0.08);
	// Subtle clover & sunlit wildflower flecks painted into hillside turf
	float flower_n = noise2(xz * 4.2 + vec2(3.1, -7.4));
	float flower_mask = smoothstep(0.84, 0.93, flower_n) * smoothstep(0.42, 0.78, n_mid);
	vec3 flower_col = mix(to_linear(vec3(0.92, 0.88, 0.72)), to_linear(vec3(0.86, 0.74, 0.82)), step(0.5, noise2(xz * 1.3)));
	meadow = mix(meadow, flower_col, flower_mask * 0.42);

	// 2) Shell-White Coastal Beach & Textured Wet Tide Line (y < 1.9m)
	vec3 sand_dry = mix(to_linear(vec3(0.84, 0.79, 0.69)), to_linear(vec3(0.74, 0.68, 0.58)), n_mid * 0.7 + n_fine * 0.3);
	vec3 sand_wet = to_linear(vec3(0.46, 0.44, 0.38));
	float wet_band = 1.0 - smoothstep(-0.15, 0.65, h);
	vec3 beach = mix(sand_dry, sand_wet, wet_band);
	beach *= (0.94 + micro * 0.12);
	float beach_mask = 1.0 - smoothstep(0.55, 1.95 + n_macro * 0.65, h);
	vec3 ground = mix(meadow, beach, beach_mask);

	// 3) District Paved Limestone Plazas & Earth-Edged Mountain Paths
	float d_acad = length(xz - vec2(0.0, -16.0));
	float d_town = length(xz - vec2(0.0, 54.0));
	float d_forge = length(xz - vec2(-44.0, 6.0));
	float edge_jitter = (n_mid - 0.5) * 2.6 + (n_fine - 0.5) * 1.1;
	float m_acad = 1.0 - smoothstep(16.0, 22.0, d_acad + edge_jitter * 0.55);
	float m_town = 1.0 - smoothstep(15.5, 22.0, d_town + edge_jitter * 0.65);
	float m_forge = 1.0 - smoothstep(10.0, 15.5, d_forge + edge_jitter * 0.65);
	float m_ave = (xz.y > -16.0 && xz.y < 72.0) ? (1.0 - smoothstep(3.0, 5.2, abs(xz.x) + edge_jitter * 0.45)) : 0.0;
	float m_west_path = (xz.x < 0.0 && xz.x > -44.0) ? (1.0 - smoothstep(2.2, 4.4, abs(xz.y - (6.0 - (xz.x + 44.0) * 0.25)) + edge_jitter * 0.55)) : 0.0;
	float m_east_path = (xz.x > 0.0 && xz.x < 44.0) ? (1.0 - smoothstep(2.2, 4.4, abs(xz.y - (8.0 + (44.0 - xz.x) * 0.12)) + edge_jitter * 0.55)) : 0.0;

	float stone_raw = clamp(max(max(m_acad, m_town), max(m_forge, max(m_ave, max(m_west_path, m_east_path) * 0.78))), 0.0, 1.0);
	// Natural dirt-gravel shoulder between grass and flagstones (eliminates harsh painted border!)
	float dirt_band = smoothstep(0.02, 0.45, stone_raw) * (1.0 - smoothstep(0.45, 0.85, stone_raw));
	vec3 dirt_col = mix(to_linear(vec3(0.46, 0.42, 0.34)), to_linear(vec3(0.58, 0.53, 0.43)), n_fine);
	ground = mix(ground, dirt_col, dirt_band * 0.82);

	float stone_w = smoothstep(0.28, 0.78, stone_raw);
	float seam_mask = 0.0;
	if (stone_w > 0.01) {
		vec2 p_uv = xz * 0.86 + vec2(noise2(xz * 0.42), noise2(xz * 0.42 + vec2(5.1, -3.7))) * 0.16;
		vec2 vc = voronoi(p_uv);
		seam_mask = 1.0 - smoothstep(0.015, 0.056, vc.y);
		vec3 stone_hi = to_linear(vec3(0.73, 0.70, 0.64));
		vec3 stone_lo = to_linear(vec3(0.58, 0.56, 0.52));
		stone_hi = mix(stone_hi, to_linear(vec3(0.78, 0.76, 0.72)), m_acad * 0.60);
		stone_lo = mix(stone_lo, to_linear(vec3(0.46, 0.46, 0.45)), m_forge * 0.52);
		vec3 slab = mix(stone_lo, stone_hi, clamp(vc.x * 0.38 + n_mid * 0.62, 0.0, 1.0));
		slab *= (0.89 + n_fine * 0.14 + micro * 0.06);
		vec3 grout = mix(to_linear(vec3(0.36, 0.37, 0.32)), to_linear(vec3(0.30, 0.40, 0.28)), clamp(n_mid, 0.0, 1.0) * 0.55);
		vec3 plaza = mix(slab, grout, seam_mask * 0.65);
		ground = mix(ground, plaza, stone_w);
	}

	// 4) Anime Painterly Craggy Sea-Cliffs (bold layered strata + vertical fissures + dark wet tide base)
	float slope = 1.0 - clamp(v_world_normal.y, 0.0, 1.0);
	float cliff_mask = smoothstep(0.11, 0.32, slope + (n_mid - 0.5) * 0.08);
	if (cliff_mask > 0.01) {
		vec3 tw = pow(abs(v_world_normal), vec3(4.0));
		tw /= max(0.001, tw.x + tw.y + tw.z);
		float rx = fbm3(vec2(v_world_pos.z * 0.22, v_world_pos.y * 0.38));
		float rz = fbm3(vec2(v_world_pos.x * 0.22, v_world_pos.y * 0.38));
		float tri_r = rx * tw.x + n_mid * tw.y + rz * tw.z;
		float strata = sin(v_world_pos.y * 1.45 + n_macro * 5.2 + tri_r * 2.4) * 0.5 + 0.5;
		float crack = smoothstep(0.68, 0.90, abs(sin((v_world_pos.x + v_world_pos.z) * 0.85 + n_fine * 3.0)));
		vec3 rock_shadow = to_linear(vec3(0.26, 0.32, 0.38));
		vec3 rock_mid    = to_linear(vec3(0.46, 0.47, 0.46));
		vec3 rock_lit    = to_linear(vec3(0.68, 0.63, 0.54));
		vec3 cliff = mix(rock_shadow, rock_mid, smoothstep(0.20, 0.60, tri_r));
		cliff = mix(cliff, rock_lit, smoothstep(0.52, 0.86, strata * 0.65 + tri_r * 0.35));
		cliff *= (1.0 - crack * 0.28);
		// Dark wet sea-spray reef band near sea level
		float sea_reef = 1.0 - smoothstep(0.2, 2.6, h);
		cliff = mix(cliff, to_linear(vec3(0.18, 0.23, 0.28)), sea_reef * 0.62);
		ground = mix(ground, cliff, cliff_mask);
	}

	// 5) Weather
	ground *= (1.0 - wetness * 0.20);
	if (snow_amount > 0.01) {
		float sn = clamp(snow_amount * smoothstep(0.38, 0.75, v_world_normal.y) * (0.75 + 0.25 * n_macro), 0.0, 0.88);
		ground = mix(ground, to_linear(vec3(0.90, 0.94, 0.98)), sn);
	}

	ALBEDO = ground;
	ROUGHNESS = mix(mix(0.88, 0.96, max(seam_mask * stone_w, cliff_mask * 0.6)), 0.24, max(wetness, wet_band * beach_mask * 0.75));
	METALLIC = 0.0;
	SPECULAR = mix(0.14, 0.48, max(wetness, wet_band * beach_mask * 0.6));
}
