shader_type spatial;
render_mode unshaded, cull_front;
// The outlines of joined pieces, see weld.gd. CUSTOM2: how far and which way this point moves out. Pieces without an outline shrink to nothing.
uniform vec3 col : source_color;

void vertex() {
	VERTEX = CUSTOM2.xyz == vec3(0.0) ? vec3(0.0) : VERTEX + CUSTOM2.xyz;
}

void fragment() {
	ALBEDO = col;
}
