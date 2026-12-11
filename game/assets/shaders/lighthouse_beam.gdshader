shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;

// 《光蚀之屿 · Luxnoria》 Volumetric Lighthouse Searchlight & Soft Beacon Shader
// Smooth longitudinal falloff + Fresnel edge dissolution (zero hard paper edges!)

uniform vec3 beam_color : source_color = vec3(1.0, 0.88, 0.56);
uniform float intensity : hint_range(0.0, 3.0) = 0.65;
uniform float edge_power : hint_range(0.5, 5.0) = 2.2;
uniform float length_power : hint_range(0.5, 5.0) = 2.1;

void fragment() {
	// CylinderMesh UV.y runs 0.0 at top (+Y, narrow source) -> 1.0 at bottom (-Y, wide far end)
	float t = clamp(UV.y, 0.0, 1.0);
	float len_fade = smoothstep(0.0, 0.07, t) * pow(max(0.0, 1.0 - t), length_power);
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float edge_fade = pow(ndv, edge_power);
	float mist = 0.88 + 0.12 * sin(t * 14.0 - TIME * 1.4);
	float alpha = len_fade * edge_fade * mist * intensity;
	ALBEDO = beam_color * alpha;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
