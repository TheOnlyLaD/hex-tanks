shader_type spatial;
// The arena floor: hexagonal tiles, the ring, scorch marks, ice, the hungry hole and lava.
// `p` is the arena position, 1280 x 720 like the simulation. Colours come from arena_style.gd.
// The danger edges (lava, hole) are drawn exactly where the simulation puts them.
#include "../../map_floor.gdshaderinc"
uniform vec3 tile_a : source_color;
uniform vec3 tile_b : source_color;
uniform vec3 line_col : source_color;
uniform vec3 ice_deep : source_color;
uniform vec3 ice_light : source_color;
uniform vec3 ice_crack : source_color;
uniform vec3 lava_hot : source_color;
uniform vec3 lava_mid : source_color;
uniform vec3 lava_crust : source_color;
uniform vec3 hole_glow : source_color;
uniform vec3 portal_x : source_color;
uniform vec3 portal_y : source_color;
uniform vec3 swap_col : source_color;
uniform float ice = 0.0;
uniform float hole = 0.0;
uniform float wrap = 0.0;
uniform float lava = 0.0;          // how far the lava has crept in, in arena units
uniform vec2 charred = vec2(0.0);    // how far in it was a moment ago, and how scorched that floor still is
uniform float swap = -1.0;         // part of the swap timer left, 0..1, or -1 without that rule
uniform vec4 scorch[16];           // x, y, radius, strength
varying vec2 p;

float hash(vec2 v) { v = fract(v * vec2(0.1031, 0.1030)); v += dot(v, v.yx + 33.33); return fract((v.x + v.y) * v.x * 13.7); }
float noise(vec2 v) {
	vec2 i = floor(v), f = fract(v);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// xy: position in the tile, zw: which tile
vec4 hex(vec2 v) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 c = floor(vec4(v, v - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(v - c.xy * s, v - (c.zw + 0.5) * s);
	return dot(h.xy, h.xy) < dot(h.zw, h.zw) ? vec4(h.xy, c.xy) : vec4(h.zw, c.zw + 0.5);
}

void vertex() { p = VERTEX.xz * 20.0 + vec2(640.0, 360.0); }

void fragment() {
	vec2 c = p - vec2(640.0, 360.0);
	float d = length(c);
	if (hole > 0.5 && d < 34.0) discard;
	float rim = gap_far(p);
	if (rim < 0.0 || trap_gone(p)) discard;
	float to_edge = min(min(p.x, 1280.0 - p.x), min(p.y, 720.0 - p.y));
	float aa = fwidth(p.x) + 0.001;

	vec4 h = hex(c / 62.0);
	vec2 q = abs(h.xy);
	float seam = (0.5 - max(dot(q, vec2(0.5, 0.8660254)), q.x)) * 62.0;
	float tone = hash(h.zw * 7.3 + 40.0);
	vec3 col = mix(tile_a, tile_b, tone);
	col *= 0.93 + 0.14 * noise(p * 0.03);
	col *= mix(0.62, 1.0, smoothstep(1.2, 1.2 + aa + 0.8, seam));
	col *= mix(1.10, 1.0, smoothstep(3.0, 3.0 + aa + 1.0, seam));  // a light bevel inside each tile
	float rough = 0.8;
	vec3 glow = vec3(0.0);

	for (int i = 0; i < patch_n; i++) {
		float in_by = -box_far(p, patches[i]);
		if (in_by < 0.0 || patch_kind[i].x > 2.5) continue;
		if (patch_kind[i].x < 0.5) {
			float v = chevrons(p, patches[i], patch_kind[i].yz, aa);
			col = mix(vec3(0.03, 0.03, 0.04), line_col, v * 0.6);
			glow += line_col * v * 0.25;
		} else if (patch_kind[i].x < 1.5) {
			col = mix(vec3(0.16, 0.3, 0.05), vec3(0.3, 0.45, 0.08), noise(p * 0.05)) ;
			rough = 0.25;
		} else {
			col = mix(col, vec3(0.3, 0.6, 0.75), 0.6);
			rough = 0.12;
		}
		col *= mix(0.4, 1.0, smoothstep(3.0, 3.0 + aa, in_by));
	}
	vec4 cone = rink_paint(p, aa, 0.55);
	col = mix(col, cone.rgb, cone.a);
	rough = mix(rough, 0.2, cone.a);
	col = map_paint(col, p, aa, mix(line_col, vec3(1.0), 0.4), vec3(1.0, 0.15, 0.1));
	col = mix(col, line_col, 0.6 * track_line(p, aa));
	col = mix(line_col * 0.8, col, smoothstep(5.0, 5.0 + aa, rim));

	// an inlaid ring in the middle, which is also the countdown of Musical Tanks
	float ring = 1.0 - smoothstep(3.0, 3.0 + aa, abs(d - 236.0));
	ring = max(ring, 1.0 - smoothstep(1.2, 1.2 + aa, abs(d - 222.0)));
	col = mix(col, line_col, ring * 0.38);
	if (swap >= 0.0) {
		float turn = fract(atan(c.x, -c.y) / TAU);
		float band = 1.0 - smoothstep(7.0, 7.0 + aa, abs(d - 229.0));
		float on = step(turn, swap);
		float hurry = swap < 0.22 ? 0.6 + 0.4 * sin(TIME * blink_rate * 22.0) : 1.0;
		col = mix(col, swap_col * mix(0.25, 1.0, on), band * 0.9);
		glow += swap_col * band * on * hurry * 0.9;
	}

	if (ice > 0.0) {
		float n = noise(p * 0.011 + 3.0);
		vec3 frozen = mix(ice_deep, ice_light, smoothstep(0.3, 0.7, n));
		float streak = smoothstep(0.62, 0.8, noise(vec2(p.x + p.y, (p.x - p.y) * 0.14) * 0.02));
		frozen += streak * 0.045;
		float crack = 1.0 - smoothstep(0.0, 0.022, abs(noise(p * 0.017) - 0.5));
		crack = max(crack, 0.6 * (1.0 - smoothstep(0.0, 0.018, abs(noise(p * 0.036 + 9.0) - 0.5))));
		frozen = mix(frozen, ice_crack, crack * 0.28);
		frozen = mix(frozen, ice_crack, 0.4 * smoothstep(34.0, 0.0, to_edge + 26.0 * noise(p * 0.05)));
		col = mix(col, frozen, 0.9 * ice);
		rough = mix(rough, 0.16, ice);
	}

	for (int i = 0; i < 16; i++) {
		if (scorch[i].w <= 0.0) continue;
		vec2 v = p - scorch[i].xy;
		float r = length(v) / scorch[i].z;
		r += 0.22 * noise(vec2(atan(v.y, v.x) * 3.0, scorch[i].x)) ;
		col *= 1.0 - 0.55 * scorch[i].w * (1.0 - smoothstep(0.35, 0.95, r));
	}

	if (hole > 0.0) {
		float pull = 1.0 - smoothstep(34.0, 215.0, d);
		float arms = 0.5 + 0.5 * sin(atan(c.y, c.x) * 4.0 + 420.0 / (d + 22.0) * 3.0 + TIME * 4.0);
		col = mix(col, hole_glow * 0.10, pull * 0.85 * hole);
		glow += hole_glow * arms * pull * pull * 0.55 * hole;
		glow += hole_glow * (1.0 - smoothstep(0.0, 6.0, d - 34.0)) * 3.0 * hole;
	}
	if (wrap > 0.0) {
		float ex = min(p.x, 1280.0 - p.x), ey = min(p.y, 720.0 - p.y);
		glow += portal_x * smoothstep(34.0, 0.0, ex) * 0.7 * wrap;
		glow += portal_y * smoothstep(34.0, 0.0, ey) * 0.7 * wrap;
	}
	col *= 1.0 - 0.45 * charred.y * smoothstep(0.0, 26.0, charred.x - to_edge);
	if (lava > 0.0) {
		float e = lava - to_edge;  // above 0 it burns
		float on = smoothstep(-aa, aa, e);
		vec2 drift = vec2(noise(p * 0.02 + TIME * 0.22), noise(p * 0.02 - TIME * 0.18 + 7.0)) * 30.0;
		float n = noise((p + drift) * 0.030) * 0.65 + noise((p - drift) * 0.066) * 0.35;
		float vein = 1.0 - smoothstep(0.0, 0.055, abs(n - 0.5));
		vec3 molten = mix(lava_crust, lava_mid, 0.05 + 0.38 * smoothstep(0.52, 0.75, n));
		col = mix(col * mix(1.0, 0.45, smoothstep(-30.0, 0.0, e)), molten * 0.7, on);
		glow = mix(glow, mix(lava_mid * 0.05, mix(lava_mid, lava_hot, vein * vein) * 0.8, vein), on);
		glow += lava_hot * (1.0 - smoothstep(2.0, 6.0, abs(e - 3.0))) * 2.4;   // the exact edge, always bright
		glow += lava_mid * smoothstep(-40.0, 0.0, e) * (1.0 - on) * 0.35;
		rough = mix(rough, 1.0, on);
	}
	ALBEDO = col;
	EMISSION = glow;
	ROUGHNESS = rough;
	SPECULAR = mix(0.2, 0.6, ice);
}
