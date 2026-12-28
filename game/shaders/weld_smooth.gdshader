shader_type spatial;
// The smooth paints of Midnight Magic and Sweet Shop for joined pieces, see weld.gd. CUSTOM0: colour. CUSTOM1: light it gives off.
uniform float rough = 0.5;
uniform float metal = 0.0;
uniform float gloss = 0.5;
uniform float rim = 0.0;
uniform float rim_tint = 0.0;
varying flat vec3 paint;
varying flat vec3 shine;

void vertex() {
	paint = CUSTOM0.rgb;
	shine = CUSTOM1.rgb;
}

void fragment() {
	ALBEDO = paint;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = gloss;
	RIM = rim;
	RIM_TINT = rim_tint;
	EMISSION = shine;
}
