shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// ink.gdshader for joined pieces, see weld.gd. Keep the two alike.
#include "noise.gdshaderinc"
#include "ink_light.gdshaderinc"
varying vec3 op;
varying flat vec3 paint;

void vertex() {
	op = CUSTOM3.xyz;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	paint = CUSTOM0.rgb;
}

void fragment() {
	ALBEDO = paint * (0.9 + 0.16 * vn(op * 2.5));
}
