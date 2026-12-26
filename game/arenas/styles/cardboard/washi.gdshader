shader_type spatial;
// Patterned tape around the board under No Edges. Its arrows march off the board: that way is open.
uniform vec3 col : source_color;
uniform vec3 pale : source_color;
uniform float len = 64.0;
uniform float wide = 1.5;
void fragment() {
	float along = UV.x * len, across = UV.y * wide;   // UV.y = 0 at the board
	float steps = floor(TIME * 12.0) / 12.0;
	float arrow = fract(across * 0.62 + abs(fract(along / 2.0) - 0.5) * 1.3 - steps * 0.9);
	ALBEDO = mix(col, pale, step(0.62, arrow));
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
