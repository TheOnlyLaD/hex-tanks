shader_type spatial;
render_mode unshaded, shadows_disabled;
// The night around the floating floor: far down, slow mist and stars.
#include "../cardboard/noise.gdshaderinc"
#include "../../map_floor.gdshaderinc"
uniform vec3 sky : source_color;
uniform vec3 mist : source_color;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (gap_far(w.xz * 20.0 + vec2(640.0, 360.0)) < 0.0) discard;
	float n = vn(vec3(w.xz * 0.05, TIME * 0.05)) * 0.6 + vn(vec3(w.xz * 0.13 + 7.0, TIME * 0.08)) * 0.4;
	vec3 col = mix(sky, mist, smoothstep(0.35, 0.8, n));
	vec2 cell = floor(w.xz / 2.6);
	float rnd = h31(vec3(cell, 1.0));
	vec2 at = (fract(w.xz / 2.6) - 0.2 - 0.6 * vec2(h31(vec3(cell, 2.0)), h31(vec3(cell, 3.0)))) * 2.6;
	float star = (1.0 - smoothstep(0.03, 0.13, length(at))) * step(0.72, rnd);
	ALBEDO = col + vec3(0.6, 0.7, 1.0) * star * (0.35 + 0.25 * sin(TIME * 2.0 + rnd * 90.0));
}
