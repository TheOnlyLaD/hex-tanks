shader_type spatial;
// A light wooden desk. Cut open under the Hungry Hole.
#include "noise.gdshaderinc"
#include "../../map_floor.gdshaderinc"
uniform vec3 wood_a : source_color;
uniform vec3 wood_b : source_color;
uniform float hole = 0.0;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (gap_far(w.xz * 20.0 + vec2(640.0, 360.0)) < 0.0) discard;
	if (length(w.xz) < hole) discard;
	float row = floor(w.z / 9.0);
	vec3 q = vec3(w.x * 0.12 + row * 7.0, w.z * 1.6, row);
	float grain = vn(q) * 0.6 + vn(q * vec3(3.0, 5.0, 1.0)) * 0.4;
	vec3 col = mix(wood_a, wood_b, grain);
	col *= 1.0 - 0.5 * smoothstep(0.485, 0.497, abs(fract(w.z / 9.0) - 0.5));
	ALBEDO = col;
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
}
