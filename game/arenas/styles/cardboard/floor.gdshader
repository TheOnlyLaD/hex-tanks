shader_type spatial;
// Cardboard Craft floor: a cutting mat. Rules are paper, film and tissue laid on it, with hard cut edges.
// `p` is the arena position, 1280 x 720 like the simulation. The lava and hole edges are exactly the simulation's.
#include "noise.gdshaderinc"
#include "patterns.gdshaderinc"
#include "../../map_floor.gdshaderinc"
uniform vec3 mat_col : source_color;
uniform vec3 line_col : source_color;
uniform vec3 cut : source_color;
uniform vec3 film : source_color;
uniform vec3 tissue_a : source_color;
uniform vec3 tissue_b : source_color;
uniform vec3 tissue_c : source_color;
uniform vec3 tissue_edge : source_color;
uniform vec3 swirl_a : source_color;
uniform vec3 swirl_b : source_color;
uniform vec3 timer_col : source_color;
uniform vec3 burnt : source_color;
uniform float moon = 0.0;
uniform float ice = 0.0;
uniform float hole = 0.0;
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
	float grain = n2(p * 0.7) * 0.6 + n2(p * 0.23) * 0.4;
	float steps = floor(TIME * 12.0) / 12.0;  // paper moves in little jumps

	vec2 print = printed(c, aa * 0.5, grain);
	vec3 col = mix(mat_col * (0.93 + 0.14 * grain) * print.y, line_col, print.x);
	float rough = 0.9;
	float spec = 0.2;

	if (moon > 0.0) {  // printed craters: flat, soft and low in contrast, so they don't look like holes
		vec2 cell = floor(p / 160.0);
		for (int i = 0; i < 9; i++) {
			vec2 g = cell + vec2(float(i % 3) - 1.0, float(i / 3) - 1.0);
			vec2 rnd = fract(sin(vec2(dot(g, vec2(127.1, 311.7)), dot(g, vec2(269.5, 183.3)))) * 43758.5);
			if (rnd.x < 0.25) continue;
			vec2 v = p - (g + 0.2 + 0.6 * rnd) * 160.0;
			float r = 16.0 + 34.0 * rnd.y;
			float inside = 1.0 - smoothstep(r, r + aa, length(v));
			float lit = 1.0 - smoothstep(r * 0.82, r * 0.82 + aa, length(v - vec2(0.09, 0.12) * r));
			col = mix(col, mat_col * 1.12, inside);
			col = mix(col, mat_col * (0.84 + 0.05 * grain), inside * lit);
		}
	}

	for (int i = 0; i < patch_n; i++) {  // things lying on the mat
		if (patch_kind[i].x > 2.5) continue;
		vec4 b = patches[i];
		float in_by = -box_far(p, b);
		if (patch_kind[i].x != 1.0) col *= mix(1.0, 0.72, smoothstep(-9.0, 0.0, -box_far(p - vec2(3.0, 4.0), b)) * step(in_by, 0.0));
		if (in_by < -aa) continue;
		float on = smoothstep(-aa * 0.5, aa * 0.5, in_by);
		if (patch_kind[i].x < 0.5) {  // belt: a strip of card with arrows that move as fast as it pushes
			vec3 strip = mix(vec3(0.17, 0.16, 0.2) * (0.9 + 0.2 * grain), cut, 0.5 * chevrons(p, b, patch_kind[i].yz, aa * 0.5));
			col = mix(col, mix(cut * 0.8, strip, smoothstep(3.0, 3.0 + aa * 0.5, in_by)), on);
		} else if (patch_kind[i].x < 1.5) {  // glue: a pale wobbly puddle with threads and bubbles
			vec2 half_size = (b.zw - b.xy) * 0.5;
			vec2 q = max(abs(p - (b.xy + b.zw) * 0.5) - half_size + 45.0, 0.0);
			float edge = min(in_by, 45.0 - length(q)) - 2.0 - 8.0 * n2(p * 0.035);
			float wet = smoothstep(0.0, aa * 0.5, edge);
			vec3 goo = mix(vec3(0.93, 0.88, 0.66), vec3(0.8, 0.72, 0.46), smoothstep(16.0, 0.0, edge));
			float shine = smoothstep(0.62, 0.64, n2(p * vec2(0.022, 0.05) + 5.0)) * step(12.0, edge);
			goo = mix(goo, vec3(1.0, 0.98, 0.9), shine * 0.7);
			vec2 cell = floor(p / 30.0);
			vec2 rnd = vec2(vn(vec3(cell * 7.3, 1.5)), vn(vec3(cell * 5.1, 9.5)));
			goo = mix(goo, vec3(0.72, 0.63, 0.38), 0.8 * stroke(length((fract(p / 30.0) - 0.3 - 0.4 * rnd) * 30.0) - 2.0 - 3.0 * rnd.y, 0.7, aa * 0.5) * step(0.5, rnd.x) * step(10.0, edge));
			col = mix(col, goo * 0.86, wet * 0.85);
			rough = mix(rough, 0.25, wet);
			spec = mix(spec, 0.5, wet);
		} else {  // slick: a sheet of shiny film
			float shine = smoothstep(0.35, 0.4, abs(fract((p.x + p.y) / 120.0) - 0.5));
			col = mix(col, mix(film, vec3(1.0), 0.28 * shine), on * 0.72);
			col = mix(col, cut, on * (1.0 - smoothstep(2.0, 2.0 + aa * 0.5, in_by)) * 0.8);
			rough = mix(rough, 0.14, on);
			spec = mix(spec, 0.7, on);
		}
	}
	col = mix(col, cut, 0.6 * track_line(p, aa * 0.5));

	// the ring in the middle, a strip of paper that gets used up under Musical Tanks
	float ring = pattern == 0 ? 1.0 - smoothstep(0.9, 0.9 + aa * 0.5, abs(d - 236.0)) : 0.0;
	col = mix(col, line_col, ring * 0.5);
	if (swap >= 0.0) {
		float turn = fract(atan(c.x, -c.y) / TAU);
		float band = 1.0 - smoothstep(9.0, 9.0 + aa * 0.5, abs(d - 236.0));
		float inner = 1.0 - smoothstep(7.0, 7.0 + aa * 0.5, abs(d - 236.0));
		float on = step(turn, swap);
		if (swap < 0.22) on *= step(0.4, fract(TIME * blink_rate * 5.0));
		col = mix(col, col * 0.62, band * (1.0 - on));
		col = mix(col, mix(cut, timer_col * (0.9 + 0.15 * grain), inner), band * on);
	}

	if (ice > 0.0) {  // cling film: shiny, with creases
		vec2 q = vec2(c.x * 0.94 + c.y * 0.34, c.y * 0.94 - c.x * 0.34);
		float bend = n2(q * 0.006) * 5.0;
		float crease = 1.0 - smoothstep(0.0, 0.028, abs(n2(vec2(q.x * 0.004, q.y * 0.024) + bend) - 0.5));
		crease = max(crease, 0.7 * (1.0 - smoothstep(0.0, 0.02, abs(n2(vec2(q.x * 0.018, q.y * 0.007) + bend + 7.0) - 0.5))));
		float sheen = smoothstep(0.55, 0.8, n2(vec2((p.x + p.y) * 0.009, 3.0)));
		col = mix(col, film, 0.68 + 0.14 * sheen);
		col = mix(col, vec3(0.9, 0.97, 1.0), crease * 0.42);
		rough = 0.14;
		spec = 0.7;
	}

	vec4 cone = rink_paint(p, aa * 0.5, 0.74);
	col = mix(col, cone.rgb, cone.a);
	rough = mix(rough, 0.2, cone.a);
	col = map_paint(col, p, aa * 0.5, cut, vec3(0.85, 0.1, 0.06));  // over the ice, or it would hide trains, trapdoors and springs
	col = mix(cut, col, smoothstep(5.0, 5.0 + aa * 0.5, rim));  // the cut edge of a gap

	for (int i = 0; i < 16; i++) {  // burnt patches with ragged edges
		if (scorch[i].w <= 0.0) continue;
		vec2 v = p - scorch[i].xy;
		float a = atan(v.y, v.x);
		float r = length(v) / (scorch[i].z * (0.45 + 0.4 * scorch[i].w)) + 0.3 * vn(vec3(cos(a) * 5.0, sin(a) * 5.0, scorch[i].x));
		col = mix(col, burnt, min(1.0, scorch[i].w * 2.0) * (0.45 * step(r, 1.0) + 0.35 * step(r, 0.62)));
	}

	if (hole > 0.0) {  // paper swirls, turning in steps
		float turn = atan(c.y, c.x) * 3.0 + 1500.0 / (d + 60.0) + steps * 3.0;
		float arms = sin(turn);
		float reach = smoothstep(200.0, 60.0, d);
		col = mix(col, swirl_a * (0.9 + 0.2 * grain), step(1.0 - reach * 1.7, arms) * step(d, 200.0));
		col = mix(col, swirl_b * (0.9 + 0.2 * grain), step(1.0 - reach * 1.1, sin(turn + 0.5)) * step(d, 150.0));
		col = mix(col, cut, 1.0 - smoothstep(4.0, 4.0 + aa * 0.5, d - 34.0));
	}
	col *= 1.0 - 0.45 * charred.y * smoothstep(0.0, 26.0, charred.x - to_edge);
	if (lava > 0.0) {  // layers of torn tissue paper
		float e = lava - to_edge;  // above 0 it burns
		vec2 drift = vec2(sin(steps * 0.7), cos(steps * 0.53)) * 9.0;
		float v = n2((p + drift) * 0.015) * 0.7 + n2((p - drift) * 0.036 + 9.0) * 0.3 + (n2(p * 0.35) - 0.5) * 0.035;
		float at = v * 7.0;
		float level = floor(at);
		vec3 sheet = mod(level, 3.0) < 0.5 ? tissue_a : (mod(level, 3.0) < 1.5 ? tissue_b : tissue_c);
		sheet *= 0.82 + 0.3 * n2(vec2(p.x * 0.05 + p.y * 0.12, level * 9.0 + p.y * 0.03));
		sheet = mix(sheet, tissue_edge, (1.0 - smoothstep(0.05, 0.09, fract(at))) * 0.55);
		sheet *= mix(0.72, 1.0, smoothstep(0.0, 0.25, 1.0 - fract(at)));
		float lip = 9.0 + 5.0 * n2(p * 0.12);
		sheet = mix(tissue_edge, sheet, smoothstep(lip - 0.5, lip + 0.5, e));
		col *= mix(1.0, 0.55, smoothstep(-16.0, 0.0, e));  // its shadow on the mat
		float on = smoothstep(-aa * 0.3, aa * 0.3, e);
		col = mix(col, sheet, on);
		rough = mix(rough, 0.95, on);
		spec = mix(spec, 0.1, on);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
