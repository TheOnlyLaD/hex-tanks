shader_type canvas_item;
// Redraws a cardboard card picture in another style, so new cards need only one picture.
// ink: a tinted woodcut on parchment. sweet: brighter and rounder, with raspberry shadows. Otherwise: the same scene at night, with bright things glowing.
uniform bool ink = false;
uniform bool sweet = false;

float grey(vec3 c) { return dot(c, vec3(0.3, 0.59, 0.11)); }

void fragment() {
	vec4 here = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE * 2.5;
	float g = grey(here.rgb);
	float r = grey(texture(TEXTURE, UV + vec2(px.x, 0.0)).rgb), l = grey(texture(TEXTURE, UV - vec2(px.x, 0.0)).rgb);
	float d = grey(texture(TEXTURE, UV + vec2(0.0, px.y)).rgb), u = grey(texture(TEXTURE, UV - vec2(0.0, px.y)).rgb);
	float edge = length(vec2(r - l, d - u));
	vec2 at = UV / TEXTURE_PIXEL_SIZE;
	vec3 c;
	if (ink) {
		vec3 flat_colour = floor(here.rgb * 5.0 + 0.5) / 5.0;
		c = mix(vec3(g), flat_colour, 0.9);
		c = mix(vec3(0.95, 0.88, 0.7) * (0.55 + 0.5 * g), c, 0.72);
		float pen = smoothstep(0.35, 0.65, abs(fract((at.x + at.y) / 9.0) - 0.5) * 2.0);
		c = mix(c, vec3(0.2, 0.12, 0.08), pen * 0.6 * smoothstep(0.42, 0.2, g));
		c = mix(c, vec3(0.16, 0.09, 0.06), smoothstep(0.12, 0.3, edge) * 0.85);
	} else if (sweet) {
		c = mix(vec3(g), here.rgb, 1.3);
		c = mix(vec3(0.42, 0.13, 0.24) + 0.75 * c, c, smoothstep(0.05, 0.6, g));
		c = pow(clamp(c, 0.0, 1.0), vec3(0.82));
		c = mix(c, vec3(0.3, 0.1, 0.12), smoothstep(0.2, 0.5, edge) * 0.35);
	} else {
		float top = max(here.r, max(here.g, here.b)), low = min(here.r, min(here.g, here.b));
		float vivid = (top - low) / max(top, 0.01);
		float shine = smoothstep(0.45, 0.8, vivid) * smoothstep(0.5, 0.9, top);  // strong colours keep glowing
		vec3 dim = mix(vec3(g), here.rgb, 0.45) * vec3(0.42, 0.4, 0.85) + vec3(0.02, 0.01, 0.07);
		c = mix(dim, here.rgb * vec3(0.88, 0.85, 1.02), smoothstep(0.72, 0.95, top) * 0.92);  // pale things catch the moonlight
		c = mix(c, here.rgb * 1.12, shine);
		c += vec3(0.55, 0.45, 1.0) * smoothstep(0.2, 0.5, edge) * 0.25;
	}
	COLOR = vec4(c, here.a) * COLOR;
}
