shader_type spatial;
render_mode unshaded, depth_draw_always, shadows_disabled;
// A tank that is hard to see: tracing paper. It shows the floor behind it, so overlapping parts don't add up.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec3 tint : source_color;
uniform vec3 sheet = vec3(0.9, 0.88, 0.82);  // the paper itself. Darker on a pale floor
uniform float gone = 0.5;   // 1 can't be seen at all
void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VIEW) < 0.0) n = -n;
	float edge = 1.0 - dot(n, VIEW);
	float light = 0.45 + 0.55 * clamp(dot(n, normalize(vec3(-0.35, 0.85, 0.4))), 0.0, 1.0);
	vec3 paper = mix(sheet, tint, 0.6) * light + edge * edge * 0.3 * sheet.b;
	float solid = (1.0 - gone) * (0.95 + 0.6 * edge);
	ALBEDO = mix(textureLod(screen_tex, SCREEN_UV, 0.0).rgb, paper, clamp(solid, 0.0, 1.0));
	ALPHA = 1.0;
}
