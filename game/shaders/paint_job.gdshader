shader_type spatial;
// A painted hull with a pattern in a second colour. The same card as card.gdshader, or smooth paint with card = 0.
// The pattern is worked out from the place on the tank, so it runs on across neighbouring pieces.
#include "noise.gdshaderinc"
#include "paint_patterns.gdshaderinc"
uniform vec4 col : source_color = vec4(1.0);
uniform vec4 second : source_color = vec4(1.0);
uniform float card = 1.0;
uniform float glow = 0.0;      // Midnight Magic: how much the hull shines by itself
varying vec3 op;
varying vec3 on;

void vertex() {
	op = VERTEX;
	on = NORMAL;
}

void fragment() {
	vec3 c = mix(col.rgb, second.rgb, paint(op + origin, on));
	ROUGHNESS = mix(0.7, 0.95, card);
	SPECULAR = 0.15;
	if (card > 0.5) {
		vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		NORMAL = dot(n, VIEW) < 0.0 ? -n : n;
		float fibre = vn(op * vec3(9.0, 40.0, 40.0)) * 0.5 + vn(op * vec3(40.0, 9.0, 30.0)) * 0.5;
		float dry = smoothstep(0.66, 0.8, vn(op * vec3(3.0, 14.0, 3.0) + 5.0));
		c = mix(c * (0.88 + 0.2 * fibre), vec3(0.55, 0.36, 0.2), dry * 0.35);
	}
	ALBEDO = c;
	EMISSION = c * glow;
}
