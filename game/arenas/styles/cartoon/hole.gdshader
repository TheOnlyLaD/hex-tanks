shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The inside of the Hungry Hole: a funnel that swirls into black.
uniform vec3 glow_col : source_color;
uniform float depth = 3.0;
varying vec3 v;
void vertex() { v = VERTEX; }
void fragment() {
	float k = clamp(-v.y / depth, 0.0, 1.0);
	float arms = 0.5 + 0.5 * sin(atan(v.z, v.x) * 4.0 + k * 9.0 + TIME * 6.0);
	ALBEDO = glow_col * (arms * 0.9 + 0.1) * pow(1.0 - k, 2.5);
}
