shader_type spatial;
render_mode shadows_disabled;
// Bolts: white-hot in the middle, coloured at the edge, bright enough to bloom.
uniform float heat = 0.8;   // how white the middle is
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	float middle = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = vec3(0.0);
	EMISSION = mix(tint.rgb * 1.6, vec3(2.2), middle * heat);
}
