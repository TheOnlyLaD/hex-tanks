shader_type spatial;
// Midnight Magic floor: dark slate with the map's drawing cut into it as glowing lines. House rules are light.
// `p` is the arena position, 1280 x 720 like the simulation. The lava and hole edges are exactly the simulation's.
#include "../cardboard/noise.gdshaderinc"
#include "../cardboard/patterns.gdshaderinc"
#include "../../map_floor.gdshaderinc"
uniform sampler2D rune : filter_linear_mipmap_anisotropic;
uniform vec3 slate : source_color;
uniform vec3 line_col : source_color;
uniform vec3 lava_hot : source_color;
uniform vec3 lava_mid : source_color;
uniform vec3 hole_glow : source_color;
uniform vec3 portal_x : source_color;
uniform vec3 portal_y : source_color;
uniform vec3 swap_col : source_color;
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
	float aa = fwidth(p.x) + fwidth(p.y) + 0.001;
	float grain = n2(p * 0.12) * 0.6 + n2(p * 0.04) * 0.4;

	// slabs of slate, with thin dark seams
	vec2 q = p / vec2(80.0, 60.0);
	q.x += 0.5 * mod(floor(q.y), 2.0);
	vec2 g = (0.5 - abs(fract(q) - 0.5)) * vec2(80.0, 60.0);
	vec3 col = slate * (0.86 + 0.28 * h31(vec3(floor(q), 2.0))) * (0.9 + 0.2 * grain);
	col *= mix(0.55, 1.0, smoothstep(0.8, 0.8 + aa * 0.5, min(g.x, g.y)));
	vec2 print = pattern == 0 ? vec2(texture(rune, c / 600.0 + 0.5).r * step(max(abs(c.x), abs(c.y)), 299.0) * 0.8, 1.0) : printed(c, aa * 0.5, grain);
	col *= mix(1.0, print.y, 1.5);
	vec3 glow = line_col * print.x * (pattern == 4 || pattern == 9 ? 0.12 : 0.34);   // those two fill whole areas
	float rough = 0.42 + 0.25 * grain;

	if (moon > 0.0) {  // pale craters
		vec2 cell = floor(p / 160.0);
		for (int i = 0; i < 9; i++) {
			vec2 at = cell + vec2(float(i % 3) - 1.0, float(i / 3) - 1.0);
			vec2 rnd = fract(sin(vec2(dot(at, vec2(127.1, 311.7)), dot(at, vec2(269.5, 183.3)))) * 43758.5);
			if (rnd.x < 0.25) continue;
			float r = 16.0 + 34.0 * rnd.y;
			float v = length(p - (at + 0.2 + 0.6 * rnd) * 160.0);
			col *= mix(1.0, 0.8, 1.0 - smoothstep(r, r + aa, v));
			glow += line_col * 0.12 * stroke(v - r, 1.0, aa * 0.5);
		}
	}

	for (int i = 0; i < patch_n; i++) {
		float in_by = -box_far(p, patches[i]);
		if (in_by < 0.0 || patch_kind[i].x > 2.5) continue;
		float edge = 1.0 - smoothstep(2.5, 2.5 + aa * 0.5, in_by);
		if (patch_kind[i].x < 0.5) {  // belt: running lights
			float v = chevrons(p, patches[i], patch_kind[i].yz, aa * 0.5);
			col = vec3(0.012, 0.012, 0.03);
			glow = vec3(0.1, 0.55, 0.75) * (v * 0.6 + edge * 0.7);
		} else if (patch_kind[i].x < 1.5) {  // glue: slow green slime
			float n = n2(p * 0.03 + vec2(TIME * 0.12, 0.0));
			col = mix(vec3(0.05, 0.11, 0.02), vec3(0.1, 0.2, 0.03), n);
			glow = vec3(0.35, 0.75, 0.1) * (0.10 + 0.4 * (1.0 - smoothstep(0.0, 0.05, abs(n - 0.5))) + edge * 0.6);
			rough = 0.15;
		} else {  // slick: black ice
			col = vec3(0.05, 0.12, 0.2);
			glow = vec3(0.25, 0.6, 0.9) * (0.12 + 0.2 * smoothstep(0.35, 0.4, abs(fract((p.x + p.y) / 120.0) - 0.5)) + edge * 0.6);
			rough = 0.08;
		}
	}
	glow += vec3(1.0, 0.75, 0.3) * 0.5 * track_line(p, aa * 0.5);
	glow += line_col * 0.9 * (1.0 - smoothstep(3.5, 3.5 + aa, rim));   // the edge of a gap shines, so nobody drives in by accident

	if (swap >= 0.0) {
		float turn = fract(atan(c.x, -c.y) / TAU);
		float band = 1.0 - smoothstep(7.0, 7.0 + aa * 0.5, abs(d - 236.0));
		float on = step(turn, swap);
		if (swap < 0.22) on *= 0.55 + 0.45 * sin(TIME * blink_rate * 22.0);
		col = mix(col, vec3(0.01), band * 0.8);
		glow = mix(glow, swap_col * (0.06 + 0.9 * on), band);
	}

	if (ice > 0.0) {
		float crack = 1.0 - smoothstep(0.0, 0.022, abs(n2(p * 0.017) - 0.5));
		crack = max(crack, 0.6 * (1.0 - smoothstep(0.0, 0.018, abs(n2(p * 0.036 + 9.0) - 0.5))));
		col = mix(col, vec3(0.05, 0.13, 0.24) * (0.8 + 0.4 * n2(p * 0.011 + 3.0)), 0.85);
		glow = glow * 0.5 + vec3(0.3, 0.7, 1.0) * crack * 0.16;
		rough = 0.1;
	}

	vec4 cone = rink_paint(p, aa * 0.5, 0.42);
	col = mix(col, cone.rgb, cone.a);
	glow = mix(glow, cone.rgb * 0.35, cone.a);
	rough = mix(rough, 0.2, cone.a);
	if (trap_n + rail_n + well_n + patch_n > 0) {  // the map's own paint, over the ice so a train is never missed: pale lines and warnings shine, wood and steel do not
		vec3 pale = mix(line_col, vec3(1.0), 0.35), alarm = vec3(1.0, 0.06, 0.04);
		vec3 over = map_paint(vec3(0.0), p, aa * 0.5, pale, alarm);
		vec3 keep = map_paint(vec3(1.0), p, aa * 0.5, pale, alarm) - over;  // how much of the slate shows through
		col = col * keep + over * vec3(0.24, 0.25, 0.36);
		glow = glow * keep + over * over * over * 0.7;
	}

	for (int i = 0; i < 16; i++) {  // embers that cool down
		if (scorch[i].w <= 0.0) continue;
		vec2 v = p - scorch[i].xy;
		float r = length(v) / scorch[i].z + 0.22 * vn(vec3(normalize(v + 0.01) * 3.0, scorch[i].x));
		float on = 1.0 - smoothstep(0.35, 0.95, r);
		col *= 1.0 - 0.7 * scorch[i].w * on;
		glow *= 1.0 - 0.7 * scorch[i].w * on;
		glow += vec3(1.0, 0.25, 0.04) * pow(scorch[i].w, 6.0) * on * 0.6 * step(0.55, n2(p * 0.14));
	}

	if (hole > 0.0) {
		float pull = 1.0 - smoothstep(34.0, 215.0, d);
		float arms = 0.5 + 0.5 * sin(atan(c.y, c.x) * 4.0 + 1260.0 / (d + 22.0) + TIME * 4.0);
		glow += hole_glow * arms * pull * pull * 0.5;
		glow += hole_glow * (1.0 - smoothstep(0.0, 6.0, d - 34.0)) * 2.0;
	}
	if (wrap > 0.0) {
		glow += portal_x * smoothstep(34.0, 0.0, min(p.x, 1280.0 - p.x)) * 0.6;
		glow += portal_y * smoothstep(34.0, 0.0, min(p.y, 720.0 - p.y)) * 0.6;
	}
	col *= 1.0 - 0.45 * charred.y * smoothstep(0.0, 26.0, charred.x - to_edge);
	if (lava > 0.0) {
		float e = lava - to_edge;  // above 0 it burns
		float on = smoothstep(-aa * 0.5, aa * 0.5, e);
		vec2 drift = vec2(n2(p * 0.02 + TIME * 0.22), n2(p * 0.02 - TIME * 0.18 + 7.0)) * 30.0;
		float n = n2((p + drift) * 0.030) * 0.65 + n2((p - drift) * 0.066) * 0.35;
		float vein = 1.0 - smoothstep(0.0, 0.07, abs(n - 0.5));
		col = mix(col, vec3(0.12, 0.012, 0.01), on);
		glow = mix(glow, mix(lava_mid * 0.16, mix(lava_mid, lava_hot, vein * vein) * 0.8, vein), on);
		glow += lava_hot * (1.0 - smoothstep(2.0, 6.0, abs(e - 3.0))) * 1.6;   // the exact edge, always bright
		rough = mix(rough, 1.0, on);
	}
	ALBEDO = col;
	EMISSION = glow;
	ROUGHNESS = rough;
	SPECULAR = 0.45;
}
