shader_type spatial;
// Painted cardboard. kraft = 1 is bare corrugated card, 0 is painted. Also takes a colour per vertex or per instance.
#include "noise.gdshaderinc"
uniform vec4 col : source_color = vec4(1.0);
uniform float glow = 0.0;
uniform float kraft = 0.0;
varying vec3 op;
varying vec3 tint;

void vertex() {
	op = VERTEX;
	tint = COLOR.rgb;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VIEW) < 0.0) n = -n;
	NORMAL = n; // every facet is flat, like folded paper
	vec3 c = col.rgb * tint;
	float fibre = vn(op * vec3(9.0, 40.0, 40.0)) * 0.5 + vn(op * vec3(40.0, 9.0, 30.0)) * 0.5;
	vec3 a = c * (0.88 + 0.2 * fibre);
	// dry-brushed paint lets a little brown card through
	float dry = smoothstep(0.66, 0.8, vn(op * vec3(3.0, 14.0, 3.0) + 5.0));
	a = mix(a, vec3(0.55, 0.36, 0.2), dry * 0.35 * (1.0 - kraft));
	a *= mix(1.0, 0.94 + 0.08 * step(0.5, fract(op.x * 5.0 + op.z * 5.0)), kraft);
	ALBEDO = a;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	EMISSION = c * glow;
}
