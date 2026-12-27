shader_type spatial;
// A light wooden desk. Cut open under the Hungry Hole.
#include "noise.gdshaderinc"
#include "../../map_floor.gdshaderinc"
uniform vec3 wood_a : source_color;
uniform vec3 wood_b : source_color;
uniform float hole = 0.0;
uniform int place = 0;  // 0 desk, 1 playroom rug, 2 night sky, 3 old floorboards, 4 fairground grass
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
	if (place == 1) {  // a woven rug in wide bands, with a wavy edge between them
		float band = floor(length(max(abs(w.xz) - vec2(32.0, 18.0), 0.0)) / 5.0 + 0.1 * sin((w.x + w.z) * 0.8));
		col = mix(wood_a, wood_b, mod(band, 2.0)) * (0.86 + 0.2 * vn(vec3(w.x * 5.0, w.z * 1.2, 1.0)));
		col *= 0.95 + 0.07 * step(0.5, fract(w.z * 2.0));
	} else if (place == 2) {  // black paper with punched stars and torn clouds of colour
		float cloud = vn(vec3(w.xz * 0.05, 3.0)) * 0.65 + vn(vec3(w.xz * 0.13, 7.0)) * 0.35;
		col = mix(wood_a, wood_b, 0.5 * step(0.52, cloud) + 0.5 * step(0.62, cloud));
		vec2 cell = floor(w.xz / 3.2);
		vec2 rnd = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5);
		vec2 v = abs(w.xz - (cell + 0.2 + 0.6 * rnd) * 3.2);
		float size = 0.1 + 0.3 * rnd.x * rnd.y;
		col = mix(col, vec3(0.95, 0.9, 0.72), step(v.x + v.y + 5.0 * v.x * v.y, size * (0.85 + 0.15 * sin(TIME * 2.0 + rnd.x * 40.0))) * step(0.35, rnd.x));
	} else if (place == 3) {  // narrow boards the other way
		float line = w.x / 3.4;
		float id = floor(line);
		float old = vn(vec3(w.x * 3.0, w.z * 0.3 + id * 5.0, id));
		col = mix(wood_a, wood_b, old * 0.7 + 0.3 * fract(id * 0.37));
		col *= 1.0 - 0.6 * smoothstep(0.46, 0.49, abs(fract(line) - 0.5));
	} else if (place == 4) {  // felt grass with paper confetti
		col = mix(wood_a, wood_b, vn(vec3(w.xz * 0.25, 1.0)) * 0.7 + 0.3 * vn(vec3(w.xz * 3.0, 2.0)));
		vec2 cell = floor(w.xz / 2.4);
		vec2 rnd = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5);
		vec2 v = abs(w.xz - (cell + 0.2 + 0.6 * rnd) * 2.4);
		vec3 bit = rnd.y < 0.25 ? vec3(0.89, 0.45, 0.4) : rnd.y < 0.5 ? vec3(0.95, 0.85, 0.5) : rnd.y < 0.75 ? vec3(0.6, 0.78, 0.85) : vec3(0.93, 0.9, 0.84);
		col = mix(col, bit, step(max(v.x, v.y), 0.17) * step(0.55, rnd.x));
	}
	ALBEDO = col;
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
}
