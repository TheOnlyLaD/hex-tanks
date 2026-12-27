shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
// Where a meteor will land. The outer ring is the real blast radius. The disc fills it at the moment of impact.
global uniform float blink_rate;   // 1, or slower for players who turned flashes down
uniform vec3 col : source_color;
uniform vec3 disc_col : source_color = vec3(0.0);
uniform float dashes = 0.0;           // cuts the ring into this many dashes, 0 for a solid one
instance uniform float fall = 1.0;   // 1 just appeared, 0 lands now
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float aa = fwidth(d);
	float disc = 1.0 - smoothstep(-aa, aa, d - (1.0 - fall));
	float ring = smoothstep(0.88 - aa, 0.88, d) * (1.0 - smoothstep(1.0 - aa, 1.0, d));
	if (dashes > 0.0) ring *= step(0.35, fract(atan(UV.y - 0.5, UV.x - 0.5) / TAU * dashes));
	float blink = 0.7 + 0.3 * sin(TIME * blink_rate * mix(40.0, 12.0, fall));
	ALBEDO = mix(disc_col, col * 1.5, ring);
	ALPHA = max(disc * 0.55, ring * blink) * smoothstep(1.0, 0.93, fall);
}
