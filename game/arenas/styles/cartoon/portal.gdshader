shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, shadows_disabled, depth_draw_never;
// The curtains of light around the board under No Edges.
uniform vec3 col : source_color;
uniform float len = 36.0;
void fragment() {
	float up = 1.0 - UV.y;
	float x = UV.x * len;
	float wave = 0.55 + 0.45 * sin(x * 1.3 + TIME * 3.0) * sin(x * 0.47 - TIME * 1.7);
	ALBEDO = col * pow(1.0 - up, 2.0) * mix(0.35, 0.9, wave);
}
