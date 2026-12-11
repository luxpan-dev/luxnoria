shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;

// 《玄墟》 Ghibli-Inspired Matte Cel-Shaded Character Shader
// Strictly matte cloth & hair (METALLIC = 0.0, ROUGHNESS = 0.90), warm sunlit lighting + soft cool sky bounce

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_albedo_tex = false;
uniform sampler2D emissive_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_emissive_tex = false;
uniform vec3 emissive_color : source_color = vec3(0.0, 0.0, 0.0);
uniform float emissive_strength : hint_range(0.0, 3.0) = 0.0;
uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec3 albedo_tint : source_color = vec3(0.95, 0.92, 0.88);
uniform vec3 shadow_tint : source_color = vec3(0.70, 0.72, 0.80);
uniform vec3 rim_color : source_color = vec3(1.0, 0.97, 0.86);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.20;
uniform float shadow_shift : hint_range(-0.4, 0.4) = 0.04;
uniform float shadow_softness : hint_range(0.01, 0.35) = 0.16;
uniform float specular_strength : hint_range(0.0, 1.0) = 0.05;
uniform float hair_highlight : hint_range(0.0, 1.0) = 0.0;
uniform vec3 env_sky_bounce : source_color = vec3(0.68, 0.80, 0.90);
uniform vec3 env_ground_bounce : source_color = vec3(0.62, 0.56, 0.48);
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.35;
uniform float move_speed = 0.0;
uniform float cloth_flutter : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_normal;

void vertex() {
	// Keep skeletal skinning crisp and phase-stable
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 tex = use_albedo_tex ? texture(albedo_tex, UV) : vec4(1.0);
	vec4 col = tex * base_color;
	if (col.a < alpha_scissor) {
		discard;
	}

	vec3 toned = col.rgb * albedo_tint;
	if (!FRONT_FACING) {
		vec3 warm_floor = vec3(0.14, 0.08, 0.07);
		toned = max(toned * vec3(0.90, 0.86, 0.88), warm_floor);
	}
	vec3 final_albedo = clamp(toned, vec3(0.07, 0.045, 0.045), vec3(0.74, 0.74, 0.74));
	ALBEDO = final_albedo;

	// Hemisphere ambient bounce (sky top / warm ground bottom) grounds VRM actors into the scene
	float hemi = clamp(v_world_normal.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 hemi_col = mix(env_ground_bounce, env_sky_bounce, hemi);
	vec3 ambient_floor_col = mix(final_albedo, max(final_albedo, vec3(0.12, 0.10, 0.12)), 0.30);
	float ndv_f = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float soft_rim = pow(1.0 - ndv_f, 3.2) * rim_strength * 0.14;
	vec3 extra_emit = vec3(0.0);
	if (use_emissive_tex && emissive_strength > 0.01) {
		extra_emit = texture(emissive_tex, UV).rgb * emissive_color * emissive_strength;
	}
	EMISSION = ambient_floor_col * mix(shadow_tint, hemi_col, 0.35) * 0.26 + rim_color * soft_rim * 0.14 + extra_emit;

	METALLIC = 0.0;
	ROUGHNESS = 0.90;
	SPECULAR = 0.10;
}

void light() {
	float raw_ndl = dot(NORMAL, LIGHT);
	float safe_ndl = mix(raw_ndl, abs(raw_ndl), 0.45);
	float half_lambert = clamp(safe_ndl * 0.5 + 0.5, 0.0, 1.0);
	float cel_ramp = smoothstep(shadow_shift - shadow_softness, shadow_shift + shadow_softness, safe_ndl * ATTENUATION);
	float shade_w = mix(half_lambert * (0.45 + 0.55 * ATTENUATION), cel_ramp, 0.50);

	vec3 l_col = clamp(LIGHT_COLOR, vec3(0.0), vec3(1.04));
	vec3 lit_term = ALBEDO * l_col * 0.46;
	vec3 shd_term = ALBEDO * shadow_tint * l_col * 0.22;
	DIFFUSE_LIGHT += mix(shd_term, lit_term, shade_w);

	vec3 half_v = normalize(LIGHT + VIEW);
	float ndh = max(dot(NORMAL, half_v), 0.0);
	float spec_step = smoothstep(0.92, 0.96, ndh) * shade_w * specular_strength;

	// Subtle anime angel-ring band restricted to hair meshes only (cloth/skin remain strictly matte)
	float hair_band = 0.0;
	if (hair_highlight > 0.01) {
		float up_band = smoothstep(0.15, 0.55, abs(half_v.y)) * (1.0 - smoothstep(0.62, 0.88, abs(half_v.y)));
		hair_band = smoothstep(0.76, 0.90, ndh) * up_band * shade_w * hair_highlight * 0.32;
	}

	float ndv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 3.2) * (0.25 + 0.75 * shade_w) * rim_strength;
	SPECULAR_LIGHT += clamp(l_col * (spec_step + hair_band) + rim_color * rim * 0.14, vec3(0.0), vec3(0.16));
}
