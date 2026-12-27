shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// Living Manuscript: flat pigment with no soft light. Shadows are hatched with a pen, twice where they are deep.
// Also takes a colour per vertex or per instance.
#include "noise.gdshaderinc"
#include "ink_light.gdshaderinc"
uniform vec4 col : source_color = vec4(1.0);
varying vec3 op;
varying vec3 tint;

void vertex() {
	op = VERTEX;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tint = COLOR.rgb;
}

void fragment() {
	ALBEDO = col.rgb * tint * (0.9 + 0.16 * vn(op * 2.5));  // pigment pools unevenly
}
