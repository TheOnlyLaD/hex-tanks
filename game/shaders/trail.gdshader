shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Bolt trails: a cone that is bright at the bolt (UV.y = 0 end) and fades out behind it.
varying vec4 tint;
varying float along;
void vertex() { tint = COLOR; along = VERTEX.y + 0.5; }
void fragment() { ALBEDO = tint.rgb * 1.4; ALPHA = along * along * 0.55 * tint.a; }
