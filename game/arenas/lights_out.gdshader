shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
// Lights Out: covers the screen, except close to your own tank and around the balls of Cauldron Ball. Glowing things shine through a little.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec3 dark : source_color;
uniform float shine_from = 1.0;   // how bright a thing must be to show in the dark
uniform float shine_to = 2.2;
uniform float amount = 0.0;
uniform vec2 centre;          // metres
uniform float radius = 13.5;  // metres
uniform vec2 balls[4];        // metres
uniform int lit = 0;          // how many of them there are
uniform float ball_radius = 4.2;
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
void fragment() {
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	vec3 w = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	float hidden = smoothstep(radius * 0.45, radius, distance(w.xz, centre));
	for (int i = 0; i < lit; i++) {
		hidden = min(hidden, smoothstep(ball_radius * 0.5, ball_radius, distance(w.xz, balls[i])));
	}
	vec3 s = texture(screen_tex, SCREEN_UV).rgb;
	float bright = smoothstep(shine_from, shine_to, max(s.r, max(s.g, s.b)));
	ALBEDO = dark;
	ALPHA = amount * hidden * mix(0.985, 0.55, bright);
}
