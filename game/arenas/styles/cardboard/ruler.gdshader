shader_type spatial;
// The wooden rulers around the board, with a mark every metre.
#include "noise.gdshaderinc"
uniform vec3 wood : source_color;
uniform vec3 ink : source_color;
uniform vec2 inner;   // half the board; marks start at this edge
varying vec3 w;
varying vec3 n;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; n = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; }
void fragment() {
	bool side = abs(w.x) > inner.x;
	float along = side ? w.z : w.x;
	float out_by = side ? abs(w.x) - inner.x : abs(w.z) - inner.y;
	vec3 col = wood * (0.86 + 0.26 * vn(vec3(side ? w.zx : w.xz, 1.0) * vec3(0.8, 9.0, 1.0)));
	float to_mark = abs(fract(along + 0.5) - 0.5);
	float big = step(abs(fract(along / 4.0 + 0.5) - 0.5), 0.1);
	float aa = fwidth(along);
	float mark = (1.0 - smoothstep(0.05, 0.05 + aa, to_mark)) * step(out_by, mix(0.42, 0.8, big));
	ALBEDO = mix(col, ink, mark * step(0.5, n.y));
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
