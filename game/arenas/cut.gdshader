shader_type spatial;
// The sides and bottom of a gap: layers that get darker on the way down.
render_mode cull_disabled;
uniform vec3 top : source_color;
uniform vec3 deep : source_color;
uniform vec3 lip : source_color;
uniform float depth = 3.0;
uniform float waves = 0.0;         // 1: the bottom is paper water
varying vec3 w;
varying float flat_part;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; flat_part = NORMAL.y; }
void fragment() {
	float down = clamp(-w.y / depth, 0.0, 1.0);
	float layer = floor(down * 6.0) / 6.0;
	vec3 col = mix(top, deep, min(1.0, layer * 1.25));
	col *= 1.0 - 0.3 * step(0.82, fract(down * 6.0));
	col = mix(col, lip, step(-0.12, w.y));
	if (flat_part > 0.5) {
		col = deep;
		if (waves > 0.0) {
			float t = floor(TIME * 6.0) / 6.0;
			float row = w.z * 0.9 + 0.35 * abs(sin(w.x * 1.1 + floor(w.z * 0.9) * 1.7 + t * 0.8));
			col = mix(col, lip, 0.4 * step(0.86, fract(row)));
			col *= 0.92 + 0.14 * mod(floor(row), 2.0);
		}
	}
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
