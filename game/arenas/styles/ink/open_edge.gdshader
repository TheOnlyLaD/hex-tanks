shader_type spatial;
render_mode unshaded;
// The edge under No Edges: a ribbon whose arrows march off the page.
uniform vec3 col : source_color;
uniform vec3 pale : source_color;
uniform vec3 ink : source_color;
uniform float len = 64.0;
uniform float wide = 1.5;
void fragment() {
	float along = UV.x * len, across = UV.y * wide;   // UV.y = 0 at the floor
	float steps = floor(TIME * 8.0) / 8.0;
	float arrow = fract(across * 0.62 + abs(fract(along / 2.0) - 0.5) * 1.3 - steps * 0.9);
	vec3 c = mix(col, pale, step(0.62, arrow));
	c = mix(c, ink, step(abs(arrow - 0.62), 0.035));
	ALBEDO = mix(ink, c, step(0.09, min(across, wide - across)));
}
