shader_type spatial;
// A checked tablecloth under the board. It gets darker further out, so the eye stays on the fight.
#include "../../map_floor.gdshaderinc"
uniform vec3 cloth : source_color;
uniform vec3 check : source_color;
uniform int weave = 0;  // 0 checked, 1 striped, 2 spotted
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (gap_far(w.xz * 20.0 + vec2(640.0, 360.0)) < 0.0) discard;
	vec2 aa = fwidth(w.xz / 6.0) * 2.0 + 0.001;
	vec2 s = smoothstep(vec2(0.5) - aa, vec2(0.5) + aa, abs(fract(w.xz / 6.0) - 0.5) * 2.0);
	float k = (s.x + s.y) * 0.42;
	if (weave == 1) k = s.x * 0.75 + 0.2 * smoothstep(0.86, 0.9, abs(fract(w.x / 6.0 + 0.25) - 0.5) * 2.0);
	if (weave == 2) {
		vec2 g = w.xz / 6.0;
		g.x += 0.5 * mod(floor(g.y), 2.0);
		k = 1.0 - 0.75 * (1.0 - smoothstep(0.2 - aa.x, 0.2 + aa.x, length(fract(g) - 0.5)));
	}
	vec3 col = mix(cloth, check, k);
	float away = length(max(abs(w.xz) - vec2(33.0, 19.0), 0.0));
	ALBEDO = col * mix(0.9, 0.5, smoothstep(2.0, 30.0, away));
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
