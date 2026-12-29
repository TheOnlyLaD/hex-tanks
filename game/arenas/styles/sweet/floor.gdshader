shader_type spatial;
// Sweet Shop floor: smooth icing with the map's drawing piped on in a paler one. House rules are syrup, frosting and caramel.
// `p` is the arena position, 1280 x 720 like the simulation. The lava and hole edges are exactly the simulation's.
#include "../cardboard/noise.gdshaderinc"
#include "../cardboard/patterns.gdshaderinc"
#include "../../map_floor.gdshaderinc"
uniform sampler2D rune : filter_linear_mipmap_anisotropic;
uniform vec3 icing : source_color;
uniform vec3 line_col : source_color;
uniform vec3 choc : source_color;
uniform vec3 swap_col : source_color;
uniform vec3 portal_x : source_color;
uniform vec3 portal_y : source_color;
uniform float moon = 0.0;
uniform float ice = 0.0;
uniform float hole = 0.0;
uniform float wrap = 0.0;
uniform float lava = 0.0;          // how far the lava has crept in, in arena units
uniform vec2 charred = vec2(0.0);    // how far in it was a moment ago, and how scorched that floor still is
uniform float swap = -1.0;         // part of the swap timer left, 0..1, or -1 without that rule
uniform vec4 scorch[16];           // x, y, radius, strength
varying vec2 p;

void vertex() { p = VERTEX.xz * 20.0 + vec2(640.0, 360.0); }

void fragment() {
	vec2 c = p - vec2(640.0, 360.0);
	float d = length(c);
	if (hole > 0.5 && d < 34.0) discard;
	float rim = gap_far(p);
	if (rim < 0.0 || trap_gone(p)) discard;
	float to_edge = min(min(p.x, 1280.0 - p.x), min(p.y, 720.0 - p.y));
	float aa = (fwidth(p.x) + fwidth(p.y)) * 0.5 + 0.001;
	float soft = n2(p * 0.012);

	vec3 col = icing * (0.95 + 0.1 * soft);
	vec2 print = pattern == 0 ? vec2(texture(rune, c / 640.0 + 0.5).r * step(max(abs(c.x), abs(c.y)), 319.0), 1.0) : printed(c, aa, soft);
	col = mix(col * mix(1.0, print.y, 0.7), line_col, min(1.0, print.x * 0.6));
	col *= mix(0.86, 1.0, smoothstep(0.0, 26.0, to_edge));   // icing sinks a little toward the rim
	float rough = 0.55;

	if (moon > 0.0) {  // bubbles in the icing
		vec2 cell = floor(p / 160.0);
		for (int i = 0; i < 9; i++) {
			vec2 at = cell + vec2(float(i % 3) - 1.0, float(i / 3) - 1.0);
			vec2 rnd = fract(sin(vec2(dot(at, vec2(127.1, 311.7)), dot(at, vec2(269.5, 183.3)))) * 43758.5);
			if (rnd.x < 0.25) continue;
			float r = 16.0 + 34.0 * rnd.y;
			vec2 v = p - (at + 0.2 + 0.6 * rnd) * 160.0;
			col = mix(col, line_col, 0.35 * (1.0 - smoothstep(r, r + aa, length(v))));
			col = mix(col, icing * 0.84, 1.0 - smoothstep(r * 0.86, r * 0.86 + aa, length(v - vec2(0.06, 0.09) * r)));
		}
	}

	for (int i = 0; i < patch_n; i++) {
		vec4 b = patches[i];
		float in_by = -box_far(p, b);
		if (in_by < 0.0 || patch_kind[i].x > 2.5) continue;
		vec3 trim = vec3(1.0, 0.94, 0.84);
		if (patch_kind[i].x < 0.5) {  // belt: a liquorice strap with sugar arrows
			col = mix(vec3(0.045, 0.02, 0.03), trim, 0.8 * chevrons(p, b, patch_kind[i].yz, aa));
		} else if (patch_kind[i].x < 1.5) {  // glue: runny caramel
			float n = n2(p * 0.03 + vec2(TIME * 0.08, 0.0));
			col = mix(vec3(0.42, 0.15, 0.01), vec3(0.62, 0.27, 0.02), smoothstep(0.35, 0.65, n));
			col = mix(col, vec3(1.0, 0.75, 0.35), 0.5 * (1.0 - smoothstep(0.012, 0.03, abs(n - 0.6))));
			rough = 0.15;
		} else {  // slick: a sheet of blue jelly
			col = vec3(0.12, 0.5, 0.75);
			col = mix(col, vec3(0.75, 0.95, 1.0), 0.6 * stroke(near_line(c.x + c.y, 92.0), 3.0, aa) + 0.3 * stroke(near_line(c.x + c.y + 12.0, 92.0), 1.5, aa));
			rough = 0.12;
		}
		col = mix(trim, col, smoothstep(3.0, 3.0 + aa, in_by));
	}
	col = mix(col, choc, 0.75 * track_line(p, aa));

	if (swap >= 0.0) {
		float turn = fract(atan(c.x, -c.y) / TAU);
		float far = abs(d - 236.0);
		float on = step(turn, swap);
		if (swap < 0.22) on *= step(0.4, fract(TIME * blink_rate * 5.0));
		col = mix(col, mix(choc, mix(icing * 0.6, swap_col, on), 1.0 - smoothstep(6.0, 6.0 + aa, far)), 1.0 - smoothstep(8.5, 8.5 + aa, far));
	}

	if (ice > 0.0) {  // blue frosting with sugar cracks
		float crack = 1.0 - smoothstep(0.0, 0.014, abs(n2(p * 0.017) - 0.5));
		crack = max(crack, 0.6 * (1.0 - smoothstep(0.0, 0.016, abs(n2(p * 0.036 + 9.0) - 0.5))));
		col = mix(col, vec3(0.27, 0.5, 0.62) * (0.85 + 0.35 * n2(p * 0.011 + 3.0)), 0.8);
		col = mix(col, vec3(0.85, 0.96, 1.0), crack * 0.45);
		rough = 0.14;
	}

	vec4 cone = rink_paint(p, aa, 0.72);
	col = mix(col, cone.rgb, cone.a);
	rough = mix(rough, 0.2, cone.a);
	col = map_paint(col, p, aa, vec3(1.0, 0.95, 0.87), vec3(0.85, 0.02, 0.02));   // over the ice, so a train is never missed
	col = mix(vec3(1.0, 0.95, 0.87), col, smoothstep(5.0, 5.0 + aa, rim));

	for (int i = 0; i < 16; i++) {  // burnt sugar
		if (scorch[i].w <= 0.0) continue;
		vec2 v = p - scorch[i].xy;
		float r = length(v) / scorch[i].z + 0.22 * vn(vec3(normalize(v + 0.01) * 3.0, scorch[i].x));
		col = mix(col, vec3(0.14, 0.045, 0.02), scorch[i].w * 0.65 * (1.0 - smoothstep(0.4, 0.9, r)));
	}

	vec3 glow = vec3(0.0);
	if (hole > 0.0) {  // chocolate going down the drain
		float arms = sin(atan(c.y, c.x) * 4.0 + 1260.0 / (d + 22.0) + TIME * 4.0);
		float reach = smoothstep(200.0, 40.0, d);
		col = mix(col, choc * 0.8, 0.9 * step(d, 200.0) * smoothstep(-0.1, 0.1, arms - 1.1 + reach * 1.6));
		col = mix(col, choc * 0.3, 1.0 - smoothstep(6.0, 6.0 + aa, d - 34.0));
	}
	if (wrap > 0.0) {
		col = mix(col, portal_x, 0.75 * smoothstep(34.0, 0.0, min(p.x, 1280.0 - p.x)));
		col = mix(col, portal_y, 0.75 * smoothstep(34.0, 0.0, min(p.y, 720.0 - p.y)));
	}
	col *= 1.0 - 0.45 * charred.y * smoothstep(0.0, 26.0, charred.x - to_edge);
	if (lava > 0.0) {  // boiling cherry syrup
		float e = lava - to_edge;  // above 0 it burns
		float on = smoothstep(-aa, aa, e);
		vec2 drift = vec2(n2(p * 0.02 + TIME * 0.22), n2(p * 0.02 - TIME * 0.18 + 7.0)) * 30.0;
		float n = n2((p + drift) * 0.030) * 0.65 + n2((p - drift) * 0.066) * 0.35;
		vec3 syrup = mix(vec3(0.42, 0.005, 0.01), vec3(0.72, 0.03, 0.015), smoothstep(0.35, 0.6, n));
		vec3 hot = mix(syrup, vec3(1.0, 0.5, 0.08), 1.0 - smoothstep(0.0, 0.05, abs(n - 0.5)));
		hot = mix(vec3(1.0, 0.85, 0.35), hot, smoothstep(6.0, 6.0 + aa, e));   // the exact edge, always bright
		col = mix(col, hot, on);
		glow = hot * on * 0.4;
		rough = mix(rough, 0.25, on);
	}
	ALBEDO = col;
	EMISSION = glow;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}
