shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The inside of the Hungry Hole: rings of darker and darker paper.
uniform vec3 col : source_color;
uniform float depth = 3.0;
varying vec3 v;
void vertex() { v = VERTEX; }
void fragment() {
	float steps = floor(TIME * 12.0) / 12.0;
	float k = clamp(-v.y / depth + 0.05 * sin(atan(v.z, v.x) * 3.0 + steps * 5.0), 0.0, 1.0);
	float band = floor(k * 6.0) / 5.0;
	ALBEDO = col * pow(max(0.0, 1.0 - band), 1.6);
}
