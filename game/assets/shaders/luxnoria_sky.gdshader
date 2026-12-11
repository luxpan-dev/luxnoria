shader_type sky;

// 《玄墟》 (Luxnoria) Ghibli-Inspired Luminous Cel Sky & Painted Cumulus Cloud Dome
// Powered by public/models/skybox/ Enviro textures (curl clouds, horizon bank, galaxy, moon, solar flare)

uniform vec3 sun_dir = vec3(0.35, 0.55, -0.75);
uniform float day_amount : hint_range(0.0, 1.0) = 1.0;
uniform float dawn_amount : hint_range(0.0, 1.0) = 0.0;
uniform float dusk_amount : hint_range(0.0, 1.0) = 0.0;
uniform float night_amount : hint_range(0.0, 1.0) = 0.0;
uniform float overcast : hint_range(0.0, 1.0) = 0.0;
uniform float wind_phase = 0.0;

uniform sampler2D clouds_curl_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D milkyway_cloud_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D milkyway_noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D moon_map_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D horizon_cloud_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D solar_irid_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D flare_circle_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D flare_hex_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D flare_horiz_tex : filter_linear_mipmap, repeat_disable;
uniform bool use_sky_textures = false;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.52;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 4; i++) {
		v += a * noise2(p);
		p = rot * p * 2.04 + vec2(7.3, -4.1);
		a *= 0.48;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = clamp(dir.y, 0.0, 1.0);
	vec3 s_dir = normalize(sun_dir);
	float sun_dot = clamp(dot(dir, s_dir), 0.0, 1.0);
	float horiz_sun = pow(clamp(dot(normalize(vec2(dir.x, dir.z) + vec2(0.0001)), normalize(vec2(s_dir.x, s_dir.z) + vec2(0.0001))) * 0.5 + 0.5, 0.0, 1.0), 2.2);

	// 1) Pure Shinkai / Ghibli Sunlit Sea-Salt Cobalt Day Sky (true linear space — rich azure, never washed out!)
	vec3 day_zenith  = vec3(0.032, 0.175, 0.560);
	vec3 day_mid     = vec3(0.115, 0.390, 0.740);
	vec3 day_horizon = mix(vec3(0.420, 0.680, 0.820), vec3(0.720, 0.780, 0.760), horiz_sun * 0.55);
	vec3 day_col = mix(day_horizon, day_mid, smoothstep(0.0, 0.26, h));
	day_col = mix(day_col, day_zenith, smoothstep(0.20, 0.82, h));

	// 2) Fresh Breaking Dawn (Apricot-Gold -> Rose-Peach -> Clear Cerulean)
	vec3 dawn_zenith  = vec3(0.055, 0.140, 0.360);
	vec3 dawn_mid     = vec3(0.660, 0.380, 0.360);
	vec3 dawn_horizon = mix(vec3(0.880, 0.540, 0.260), vec3(0.950, 0.760, 0.520), horiz_sun * 0.75);
	vec3 dawn_col = mix(dawn_horizon, dawn_mid, smoothstep(0.0, 0.24, h));
	dawn_col = mix(dawn_col, dawn_zenith, smoothstep(0.20, 0.80, h));

	// 3) Painted Ghibli Golden Sunset (Rich Apricot-Coral Horizon -> Violet-Azure Zenith)
	vec3 dusk_zenith  = vec3(0.045, 0.085, 0.260);
	vec3 dusk_upper   = vec3(0.320, 0.180, 0.380);
	vec3 dusk_mid     = vec3(0.820, 0.340, 0.220);
	vec3 dusk_horizon = mix(vec3(0.920, 0.440, 0.160), vec3(0.980, 0.680, 0.320), horiz_sun * 0.82);
	vec3 dusk_col = mix(dusk_horizon, dusk_mid, smoothstep(0.0, 0.18, h));
	dusk_col = mix(dusk_col, dusk_upper, smoothstep(0.16, 0.48, h));
	dusk_col = mix(dusk_col, dusk_zenith, smoothstep(0.42, 0.88, h));

	// 4) Luminous Starry Sapphire Night
	vec3 night_zenith  = vec3(0.04, 0.09, 0.23);
	vec3 night_mid     = vec3(0.08, 0.19, 0.39);
	vec3 night_horizon = vec3(0.16, 0.32, 0.52);
	vec3 night_col = mix(night_horizon, night_mid, smoothstep(0.0, 0.30, h));
	night_col = mix(night_col, night_zenith, smoothstep(0.25, 0.85, h));

	vec3 col = day_col;
	col = mix(col, dawn_col, dawn_amount);
	col = mix(col, dusk_col, dusk_amount);
	col = mix(col, night_col, night_amount);

	// Soft rain-sky overcast
	vec3 storm_col = mix(vec3(0.52, 0.62, 0.70), vec3(0.32, 0.42, 0.52), smoothstep(0.0, 0.7, h));
	storm_col = mix(storm_col, vec3(0.08, 0.12, 0.18), night_amount);
	col = mix(col, storm_col, overcast * 0.80);

	// Below horizon soft misty ground reflection
	if (dir.y < 0.0) {
		vec3 below = mix(vec3(0.62, 0.80, 0.88), vec3(0.09, 0.16, 0.28), night_amount);
		col = mix(col, below, smoothstep(0.0, -0.25, dir.y));
	}

	// 5) Crisp Starfield + Enviro Milky Way Galaxy Band at Night
	float star_vis = night_amount * (1.0 - overcast * 0.9) * smoothstep(0.04, 0.22, h);
	if (star_vis > 0.01) {
		vec2 dome_uv = dir.xz / (dir.y + 0.35);
		vec2 grid = floor(dome_uv * 110.0);
		vec2 cell = fract(dome_uv * 110.0) - 0.5;
		float rnd = hash21(grid);
		if (rnd > 0.94) {
			float tw = 0.65 + 0.35 * sin(TIME * (2.5 + fract(rnd * 37.0) * 3.0) + rnd * 80.0);
			float star = (1.0 - smoothstep(0.02, 0.22, length(cell))) * tw;
			vec3 s_col = mix(vec3(0.75, 0.92, 1.0), vec3(1.0, 0.94, 0.78), fract(rnd * 17.0));
			col += s_col * star * star_vis * 1.45;
		}
		float mw_band = exp(-pow((dir.x * 0.66 + dir.z * 0.44 - 0.10) * 2.8, 2.0));
		if (use_sky_textures) {
			vec2 mw_uv = vec2(atan(dir.x, dir.z) / 6.2831853 * 2.2 + 0.5, dir.y * 1.4 + 0.12);
			vec3 mw_cloud = texture(milkyway_cloud_tex, mw_uv).rgb;
			float mw_noise = texture(milkyway_noise_tex, mw_uv * 1.85 + vec2(0.15, -0.08)).r;
			vec3 galaxy_tint = mix(vec3(0.24, 0.54, 0.96), vec3(0.64, 0.58, 1.0), mw_noise);
			col += (mw_cloud * galaxy_tint * 1.15 + galaxy_tint * pow(mw_noise, 2.4) * 0.45) * mw_band * star_vis * 0.85;
		} else {
			float mw_n = fbm(dome_uv * 2.8);
			col += mix(vec3(0.24, 0.48, 0.90), vec3(0.56, 0.50, 0.96), mw_n) * mw_band * mw_n * star_vis * 0.45;
		}
	}

	// 6) Billowing Painted Ghibli Cumulus Clouds
	if (dir.y > 0.01) {
		float twi = clamp(dawn_amount + dusk_amount, 0.0, 1.0);
		vec3 c_day_lit = vec3(0.95, 0.94, 0.90);
		vec3 c_day_shd = vec3(0.32, 0.48, 0.72);
		vec3 c_twi_lit = vec3(0.98, 0.72, 0.44);
		vec3 c_twi_shd = vec3(0.32, 0.24, 0.46);
		vec3 c_ngt_lit = vec3(0.54, 0.72, 0.94);
		vec3 c_ngt_shd = vec3(0.15, 0.25, 0.44);
		vec3 c_stm_lit = vec3(0.66, 0.72, 0.78);
		vec3 c_stm_shd = vec3(0.36, 0.42, 0.50);

		vec3 c_lit = mix(mix(c_day_lit, c_twi_lit, twi), c_ngt_lit, night_amount);
		vec3 c_shd = mix(mix(c_day_shd, c_twi_shd, twi), c_ngt_shd, night_amount);
		c_lit = mix(c_lit, c_stm_lit, overcast * 0.85);
		c_shd = mix(c_shd, c_stm_shd, overcast * 0.85);

		if (use_sky_textures && dir.y < 0.36) {
			float az_u = fract(atan(dir.x, dir.z) / 6.2831853 + 0.5 + wind_phase * 0.0025);
			float el_v = clamp(1.0 - (dir.y - 0.01) / 0.33, 0.0, 1.0);
			vec4 hc = texture(horizon_cloud_tex, vec2(az_u * 2.0, el_v));
			float hc_a = hc.a * smoothstep(0.01, 0.07, dir.y) * (1.0 - smoothstep(0.22, 0.35, dir.y)) * 0.44;
			vec3 hc_col = mix(c_shd, c_lit, clamp(hc.r * 0.72 + horiz_sun * 0.35, 0.0, 1.0));
			col = mix(col, hc_col, hc_a);
		}

		vec2 cloud_uv = dir.xz / (dir.y + 0.18) * 1.28 + vec2(wind_phase * 0.022, wind_phase * 0.008);
		if (use_sky_textures) {
			vec2 curl = (texture(clouds_curl_tex, cloud_uv * 0.45 + vec2(wind_phase * 0.008, -wind_phase * 0.005)).rg - 0.5) * 0.22;
			cloud_uv += curl;
		}
		float n1 = fbm(cloud_uv);
		float n2 = fbm(cloud_uv * 2.2 - vec2(wind_phase * 0.012, -wind_phase * 0.006));
		float shape = n1 * 0.72 + n2 * 0.28;

		float cov = mix(0.45, 0.26, overcast);
		float cloud_mask = smoothstep(cov, cov + 0.22, shape) * smoothstep(0.015, 0.16, dir.y);

		vec2 sun_off = normalize(s_dir.xz + vec2(0.0001)) * 0.065;
		float n_lit = fbm(cloud_uv + sun_off);
		float self_lit = clamp((shape - n_lit) * 3.4 + 0.60, 0.0, 1.0);
		float silver_rim = pow(sun_dot, 6.0) * (1.0 - cloud_mask * 0.55);

		vec3 cloud_col = mix(c_shd, c_lit, smoothstep(0.16, 0.80, self_lit));
		cloud_col += c_lit * silver_rim * 0.68 * (1.0 - overcast * 0.8);

		float dist_fade = smoothstep(0.015, 0.14, dir.y);
		col = mix(col, cloud_col, cloud_mask * dist_fade * 0.94);
	}

	// 7) Luminous Warm Sun Disc + Subtle Solar Corona & Lens Flare
	float sun_vis = (1.0 - night_amount) * (1.0 - overcast * 0.92) * smoothstep(-0.04, 0.08, s_dir.y);
	if (sun_vis > 0.01) {
		float sun_disc = smoothstep(0.9986, 0.9994, sun_dot);
		float sun_halo = pow(sun_dot, 18.0) * 0.44 + pow(sun_dot, 4.0) * 0.16;
		vec3 sun_tint = mix(vec3(1.0, 0.98, 0.88), vec3(1.0, 0.66, 0.34), clamp(dawn_amount + dusk_amount, 0.0, 1.0));
		col += sun_tint * (sun_disc * 2.1 + sun_halo) * sun_vis;

		if (use_sky_textures && sun_dot > 0.72) {
			vec3 s_right = normalize(cross(vec3(0.0, 1.0, 0.0), s_dir));
			vec3 s_up = cross(s_dir, s_right);
			vec3 d_rel = dir - s_dir * sun_dot;
			vec2 s_xy = vec2(dot(d_rel, s_right), dot(d_rel, s_up));

			float corona_u = clamp((1.0 - sun_dot) * 16.0, 0.0, 1.0);
			vec3 irid = texture(solar_irid_tex, vec2(corona_u, 0.5)).rgb;
			float corona_mask = smoothstep(0.05, 0.35, corona_u) * (1.0 - smoothstep(0.55, 0.98, corona_u));
			col += irid * corona_mask * sun_vis * 0.11;

			vec2 fc_uv = s_xy * 2.4 + 0.5;
			if (fc_uv.x > 0.0 && fc_uv.x < 1.0 && fc_uv.y > 0.0 && fc_uv.y < 1.0) {
				float fc = texture(flare_circle_tex, fc_uv).r;
				col += sun_tint * fc * sun_vis * 0.15;
			}
			vec2 fh_uv = (s_xy - vec2(0.08, -0.05)) * 3.8 + 0.5;
			if (fh_uv.x > 0.0 && fh_uv.x < 1.0 && fh_uv.y > 0.0 && fh_uv.y < 1.0) {
				float fh = texture(flare_hex_tex, fh_uv).r;
				col += mix(sun_tint, vec3(0.72, 0.92, 1.0), 0.35) * fh * sun_vis * 0.13;
			}
			vec2 fl_uv = vec2(s_xy.x * 1.45 + 0.5, s_xy.y * 9.5 + 0.5);
			if (fl_uv.x > 0.0 && fl_uv.x < 1.0 && fl_uv.y > 0.0 && fl_uv.y < 1.0) {
				float fl = texture(flare_horiz_tex, fl_uv).r;
				col += sun_tint * fl * sun_vis * 0.20;
			}
		}
	}

	// 8) Sculpted White-Jade Full Moon
	vec3 moon_dir = normalize(vec3(-s_dir.x, max(0.35, -s_dir.y + 0.42), -0.78));
	float moon_dot = clamp(dot(dir, moon_dir), 0.0, 1.0);
	float moon_vis = night_amount * (1.0 - overcast * 0.9);
	if (moon_vis > 0.01) {
		float m_halo = pow(moon_dot, 42.0) * 0.55 + pow(moon_dot, 8.0) * 0.12;
		col += vec3(0.86, 0.94, 1.0) * m_halo * moon_vis;

		if (moon_dot > 0.9965) {
			vec3 m_right = normalize(cross(vec3(0.0, 1.0, 0.0), moon_dir));
			vec3 m_up = cross(moon_dir, m_right);
			vec3 m_rel = dir - moon_dir * moon_dot;
			float m_rad = 0.068;
			vec2 m_xy = vec2(dot(m_rel, m_right), dot(m_rel, m_up)) / m_rad;
			float r2 = dot(m_xy, m_xy);
			if (r2 < 1.0) {
				float limb = smoothstep(1.0, 0.76, r2);
				vec3 moon_col = vec3(0.95, 0.98, 1.0);
				if (use_sky_textures) {
					vec2 m_uv = vec2(m_xy.x * 0.45 + 0.5, -m_xy.y * 0.45 + 0.5);
					vec3 lunar = texture(moon_map_tex, m_uv).rgb;
					float shade = 0.55 + 0.45 * sqrt(max(0.0, 1.0 - r2));
					moon_col = mix(vec3(0.72, 0.80, 0.94), vec3(1.0, 0.99, 0.94), lunar.r) * shade;
				}
				col = mix(col, moon_col * 1.48, limb * moon_vis);
			}
		}
	}

	COLOR = col;
}
