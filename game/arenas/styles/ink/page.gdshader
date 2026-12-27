shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// The margins of the book, and with wood = 1 the table under it. Cut open where the map has gaps.
#include "../cardboard/noise.gdshaderinc"
#include "../../map_floor.gdshaderinc"
#include "../../../shaders/ink_light.gdshaderinc"
uniform sampler2D page : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform float wood = 0.0;
uniform float hole = 0.0;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (gap_far(wp.xz * 20.0 + vec2(640.0, 360.0)) < 0.0) discard;
	if (length(wp.xz) < hole) discard;
	if (wood > 0.5) {
		float row = floor(wp.z / 9.0);
		float across = abs(fract(wp.z / 9.0) - 0.5);
		float v = vn(vec3(wp.x * 0.1 + row * 7.0, wp.z * 1.3, row)) * 9.0;
		float line = 1.0 - smoothstep(0.0, 1.0, abs(fract(v) - 0.5) / fwidth(v) - 0.5);
		vec3 col = tint * (0.85 + 0.3 * h31(vec3(row, 1.0, 1.0)));
		ALBEDO = mix(col, col * 0.45, max(line * 0.6, smoothstep(0.485, 0.492, across)));
	} else {
		ALBEDO = texture(page, UV).rgb * tint;
	}
}
