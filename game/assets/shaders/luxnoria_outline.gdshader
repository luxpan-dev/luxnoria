shader_type spatial;
render_mode cull_front, unshaded;

// 《玄墟》 Soft Distance-Adaptive Warm Umber-Slate Inverted-Hull Cel Outline
uniform vec4 outline_color : source_color = vec4(0.22, 0.17, 0.15, 1.0);
uniform float outline_width : hint_range(0.0, 0.015) = 0.0018;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float cam_dist = length(CAMERA_POSITION_WORLD - world_pos);
	float dist_scale = clamp(cam_dist * 0.18, 0.55, 2.0);
	VERTEX += NORMAL * outline_width * dist_scale;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
