shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// Living Manuscript floor: a page. The map's drawing is in pale ink, house rules are painted over it with ink edges.
// `p` is the arena position, 1280 x 720 like the simulation. The lava and hole edges are exactly the simulation's.
#include "../cardboard/noise.gdshaderinc"
#include "../cardboard/patterns.gdshaderinc"
#include "../../map_floor.gdshaderinc"
#include "../../../shaders/ink_light.gdshaderinc"
uniform sampler2D rune : filter_linear_mipmap_anisotropic;
uniform vec3 page : source_color;
uniform vec3 line_col : source_color;
uniform vec3 ink : source_color;
uniform float moon = 0.0;
uniform float ice = 0.0;
uniform float hole = 0.0;
uniform float lava = 0.0;          // how far the lava has crept in, in arena units
uniform vec2 charred = vec2(0.0);    // how far in it was a moment ago, and how scorched that floor still is
uniform float swap = -1.0;         // part of the swap timer left, 0..1, or -1 without that rule
uniform vec4 scorch[16];           // x, y, radius, strength
varying vec2 p;

void vertex() {
	p = VERTEX.xz * 20.0 + vec2(640.0, 360.0);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 c = p - vec2(640.0, 360.0);
	float d = length(c);
	if (hole > 0.5 && d < 34.0) discard;
	float rim = gap_far(p);
	if (rim < 0.0 || trap_gone(p)) discard;
	float to_edge = min(min(p.x, 1280.0 - p.x), min(p.y, 720.0 - p.y));
	float aa = (fwidth(p.x) + fwidth(p.y)) * 0.5 + 0.001;
	float grain = n2(p * 0.35);
	float steps = floor(TIME * 8.0) / 8.0;   // drawings move a few times a second
	vec2 hand = vec2(n2(p * 0.05 + steps), n2(p * 0.05 + 40.0 + steps)) * 4.0 - 2.0;  // a line redrawn by hand each time

	vec3 col = page * (0.95 + 0.05 * grain) * (0.92 + 0.12 * n2(p * 0.007 + 3.0));
	col *= mix(0.9, 1.0, smoothstep(0.0, 70.0, to_edge + 30.0 * n2(p * 0.02)));   // the page is darker near its edges
	vec2 print = pattern == 0 ? vec2(texture(rune, c / 640.0 + 0.5).r * step(max(abs(c.x), abs(c.y)), 319.0), 1.0) : printed(c, aa, grain);
	col = mix(col * mix(1.0, print.y, 0.6), line_col, min(1.0, print.x * 0.62) * (0.7 + 0.3 * grain));

	if (moon > 0.0) {
		vec2 cell = floor(p / 160.0);
		for (int i = 0; i < 9; i++) {
			vec2 at = cell + vec2(float(i % 3) - 1.0, float(i / 3) - 1.0);
			vec2 rnd = fract(sin(vec2(dot(at, vec2(127.1, 311.7)), dot(at, vec2(269.5, 183.3)))) * 43758.5);
			if (rnd.x < 0.25) continue;
			float r = 16.0 + 34.0 * rnd.y;
			vec2 v = p - (at + 0.2 + 0.6 * rnd) * 160.0;
			col = mix(col, page * 0.9, 1.0 - smoothstep(r, r + aa, length(v)));
			col = mix(col, line_col, 0.4 * stroke(length(v) - r, 0.9, aa));
			col = mix(col, line_col, 0.3 * stroke(length(v + vec2(0.1, 0.14) * r) - r * 0.8, 0.7, aa) * step(0.0, v.x + v.y));
		}
	}

	for (int i = 0; i < patch_n; i++) {
		vec4 b = patches[i];
		float in_by = -box_far(p + hand * 0.4, b);
		if (in_by < 0.0 || patch_kind[i].x > 2.5) continue;
		if (patch_kind[i].x < 0.5) {  // belt: a banner with marching arrows
			col = mix(vec3(0.5, 0.36, 0.2) * (0.92 + 0.1 * grain), page, 0.75 * chevrons(p, b, patch_kind[i].yz, aa));
		} else if (patch_kind[i].x < 1.5) {  // glue: spilled honey
			float n = n2(p * 0.03);
			col = mix(vec3(0.62, 0.36, 0.06), vec3(0.72, 0.46, 0.1), step(0.5, n));
			col = mix(col, ink, 0.6 * (1.0 - smoothstep(0.012, 0.03, abs(n - 0.5))));
		} else {  // slick: a blue wash with quick strokes
			col = mix(col, vec3(0.42, 0.62, 0.72), 0.75);
			col = mix(col, vec3(0.9, 0.94, 0.92), 0.8 * stroke(near_line(c.x + c.y, 74.0), 1.6, aa) * step(0.45, n2(vec2(c.x - c.y, floor((c.x + c.y) / 74.0 + 0.5) * 50.0) * 0.02)));
		}
		col = mix(ink, col, smoothstep(2.2, 2.2 + aa, in_by));
	}
	col = mix(col, ink, 0.7 * track_line(p, aa));

	if (swap >= 0.0) {
		float turn = fract(atan(c.x, -c.y) / TAU);
		float far = abs(d - 236.0);
		float on = step(turn, swap);
		if (swap < 0.22) on *= step(0.4, fract(TIME * blink_rate * 5.0));
		vec3 fill = mix(page * 0.8, vec3(0.75, 0.33, 0.05), on);
		col = mix(col, mix(fill, ink, smoothstep(6.0, 6.0 + aa, far)), 1.0 - smoothstep(8.0, 8.0 + aa, far));
	}

	if (ice > 0.0) {  // a pale blue wash with cracks drawn in
		float crack = 1.0 - smoothstep(0.0, 0.012, abs(n2(p * 0.017) - 0.5));
		crack = max(crack, 0.6 * (1.0 - smoothstep(0.0, 0.014, abs(n2(p * 0.036 + 9.0) - 0.5))));
		col = mix(col, vec3(0.5, 0.68, 0.74) * (0.9 + 0.2 * n2(p * 0.012 + 3.0)), 0.72);
		col = mix(col, vec3(0.16, 0.3, 0.42), crack * 0.45);
	}

	vec4 cone = rink_paint(p, aa, 0.93);
	col = mix(col, cone.rgb, cone.a);
	col = map_paint(col, p + hand * 0.3, aa, ink, vec3(0.75, 0.06, 0.03));   // lines are ink here, not pale

	for (int i = 0; i < 16; i++) {  // blots
		if (scorch[i].w <= 0.0) continue;
		vec2 v = p - scorch[i].xy;
		float r = length(v) / (scorch[i].z * (0.5 + 0.35 * scorch[i].w)) + 0.35 * vn(vec3(normalize(v + 0.01) * 4.0, scorch[i].x));
		col = mix(col, vec3(0.2, 0.13, 0.09), min(1.0, scorch[i].w * 2.0) * (0.3 * step(r, 1.0) + 0.3 * step(r, 0.66)));
	}

	if (hole > 0.0) {  // a whirl of ink
		float arms = sin(atan(c.y, c.x) * 3.0 + 1500.0 / (d + 60.0) + steps * 3.0);
		float reach = smoothstep(190.0, 50.0, d);
		col = mix(col, vec3(0.13, 0.1, 0.22), 0.85 * step(1.0 - reach * 1.5, arms) * step(d, 185.0));
		col = mix(col, ink, 1.0 - smoothstep(5.0, 5.0 + aa, d - 34.0));
	}
	col = mix(ink, col, smoothstep(4.0, 4.0 + aa, rim));

	col *= 1.0 - 0.45 * charred.y * smoothstep(0.0, 26.0, charred.x - to_edge);
	if (lava > 0.0) {  // red ink soaks in from the edges
		float e = lava - to_edge;  // above 0 it burns
		float on = smoothstep(-aa * 0.5, aa * 0.5, e);
		vec2 drift = vec2(sin(steps * 0.7), cos(steps * 0.53)) * 9.0;
		float n = n2((p + drift) * 0.02) * 0.7 + n2((p - drift) * 0.05) * 0.3;
		vec3 flood = mix(vec3(0.5, 0.05, 0.03), vec3(0.66, 0.11, 0.04), step(0.5, n));
		flood = mix(flood, vec3(0.93, 0.6, 0.16), 1.0 - smoothstep(0.012, 0.028, abs(n - 0.5)));
		flood = mix(vec3(0.95, 0.66, 0.2), flood, smoothstep(6.0, 6.0 + aa, e));
		flood = mix(ink, flood, smoothstep(2.5, 2.5 + aa, e));
		col = mix(col, flood, on);
	}
	ALBEDO = col;
}
