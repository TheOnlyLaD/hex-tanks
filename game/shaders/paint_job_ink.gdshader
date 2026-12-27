shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// A painted hull with a pattern, for Living Manuscript: the same flat pigment as ink.gdshader.
#include "noise.gdshaderinc"
#include "paint_patterns.gdshaderinc"
#include "ink_light.gdshaderinc"
uniform vec4 col : source_color = vec4(1.0);
uniform vec4 second : source_color = vec4(1.0);
varying vec3 op;
varying vec3 on;

void vertex() {
	op = VERTEX;
	on = NORMAL;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = mix(col.rgb, second.rgb, paint(op + origin, on)) * (0.9 + 0.16 * vn(op * 2.5));
}
