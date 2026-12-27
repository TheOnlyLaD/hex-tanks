shader_type spatial;
// A candy cane: slanted stripes that run on along the whole piece. `along` is 0 for a piece lying along X, 2 for Z.
uniform vec3 a : source_color;
uniform vec3 b : source_color;
uniform float wide = 2.4;
varying vec3 v;
void vertex() { v = VERTEX; }
void fragment() {
	float at = abs(fract((v.x + v.y * 0.8 - v.z * 0.8) / wide) - 0.5) * 2.0;
	float aa = fwidth(v.x / wide) * 2.0 + 0.01;
	ALBEDO = mix(a, b, smoothstep(0.5 - aa, 0.5 + aa, at));
	ROUGHNESS = 0.3;
	SPECULAR = 0.55;
}
