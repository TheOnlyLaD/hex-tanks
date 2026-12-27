shader_type spatial;
// The wizard's desk under the board. It darkens away from the arena so the eye stays on the fight.
#include "../../map_floor.gdshaderinc"
uniform vec3 wood_a : source_color;
uniform vec3 wood_b : source_color;
uniform vec3 far : source_color;
varying vec3 w;
float hash(vec2 v) { v = fract(v * vec2(0.1031, 0.1030)); v += dot(v, v.yx + 33.33); return fract((v.x + v.y) * v.x * 13.7); }
float noise(vec2 v) {
	vec2 i = floor(v), f = fract(v);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (gap_far(w.xz * 20.0 + vec2(640.0, 360.0)) < 0.0) discard;
	float row = floor(w.z / 8.0);
	float across = min(fract(w.z / 8.0), 1.0 - fract(w.z / 8.0)) * 8.0;
	vec2 g = vec2(w.x * 0.07 + hash(vec2(row, 1.0)) * 40.0, w.z * 1.1);
	float grain = noise(g + noise(g * 0.6) * 2.5);
	vec3 col = mix(wood_b, wood_a, 0.35 + 0.65 * smoothstep(0.3, 0.7, grain));
	col *= (0.85 + 0.3 * hash(vec2(row, 3.0))) * mix(0.35, 1.0, smoothstep(0.05, 0.22, across));
	float away = length(max(abs(w.xz) - vec2(33.0, 19.0), 0.0));
	col = mix(col, far, smoothstep(4.0, 34.0, away));
	ALBEDO = col;
	ROUGHNESS = 0.75;
	SPECULAR = 0.2;
}
