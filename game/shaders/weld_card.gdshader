shader_type spatial;
// card.gdshader for joined pieces, see weld.gd. Keep the two alike.
// CUSTOM0: colour, and 0 in alpha for bare corrugated card. CUSTOM1: glow in alpha. CUSTOM3: the place in its own piece.
#include "noise.gdshaderinc"
varying vec3 op;
varying flat vec4 paint;
varying flat float glow;

void vertex() {
	op = CUSTOM3.xyz;
	paint = CUSTOM0;
	glow = CUSTOM1.a;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VIEW) < 0.0) n = -n;
	NORMAL = n; // every facet is flat, like folded paper
	vec3 c = paint.rgb;
	float kraft = 1.0 - paint.a;
	float fibre = vn(op * vec3(9.0, 40.0, 40.0)) * 0.5 + vn(op * vec3(40.0, 9.0, 30.0)) * 0.5;
	vec3 a = c * (0.88 + 0.2 * fibre);
	float dry = smoothstep(0.66, 0.8, vn(op * vec3(3.0, 14.0, 3.0) + 5.0));
	a = mix(a, vec3(0.55, 0.36, 0.2), dry * 0.35 * (1.0 - kraft));
	a *= mix(1.0, 0.94 + 0.08 * step(0.5, fract(op.x * 5.0 + op.z * 5.0)), kraft);
	ALBEDO = a;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	EMISSION = c * glow;
}
