shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The inside of the Hungry Hole: an inkwell without a bottom.
uniform vec3 col : source_color;
uniform float depth = 3.0;
varying vec3 v;
void vertex() { v = VERTEX; }
void fragment() {
	float steps = floor(TIME * 8.0) / 8.0;
	float k = clamp(-v.y / depth, 0.0, 1.0);
	float arm = step(0.55, sin(atan(v.z, v.x) * 3.0 + k * 9.0 + steps * 4.0));
	ALBEDO = mix(vec3(0.012, 0.008, 0.02), col, arm * (1.0 - smoothstep(0.2, 0.8, k)));
}
