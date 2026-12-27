// What is printed on the floor. Each map has its own, all quiet enough for tanks and bolts to stand out.
// Needs noise.gdshaderinc. `c` is the place from the middle, in arena units. Returns: how much of the line colour, and how bright the mat is.
uniform int pattern = 0;

float stroke(float d, float w, float aa) { return 1.0 - smoothstep(w, w + aa, abs(d)); }
float near_line(float v, float every) { return (fract(v / every - 0.5) - 0.5) * every; }   // distance to the nearest of evenly spaced lines
float seg(vec2 v, vec2 a, vec2 b) { vec2 e = b - a; return length(v - a - e * clamp(dot(v - a, e) / dot(e, e), 0.0, 1.0)); }

vec2 printed(vec2 c, float aa, float grain) {
	float line = 0.0;
	float tone = 1.0;
	float d = length(c);
	if (pattern == 0) {  // cutting mat
		line = max(stroke(min(abs(near_line(c.x, 20.0)), abs(near_line(c.y, 20.0))), 0.4, aa) * 0.26, stroke(min(abs(near_line(c.x, 80.0)), abs(near_line(c.y, 80.0))), 0.8, aa) * 0.6);
	} else if (pattern == 1) {  // notebook: ruled lines and a margin
		line = stroke(near_line(c.y, 36.0), 0.9, aa) * 0.5;
		line = max(line, stroke(abs(c.x + 520.0) - 3.0, 1.0, aa) * 0.8);
		vec2 h = vec2(c.x + 590.0, near_line(c.y, 144.0));
		tone = 1.0 - 0.3 * (1.0 - smoothstep(11.0, 11.0 + aa, length(h)));
	} else if (pattern == 2) {  // blueprint: fine squares and a technical drawing
		line = stroke(min(abs(near_line(c.x, 32.0)), abs(near_line(c.y, 32.0))), 0.4, aa) * 0.25;
		line = max(line, 0.6 * stroke(d - 130.0, 1.0, aa));
		line = max(line, 0.6 * stroke(d - 330.0, 1.0, aa) * step(0.35, fract(atan(c.y, c.x) * 24.0 / TAU)));
		line = max(line, 0.6 * stroke(min(abs(c.x), abs(c.y)), 0.8, aa) * step(0.3, fract((c.x + c.y) / 34.0)));
		line = max(line, 0.6 * stroke(max(abs(c.x) - 610.0, abs(c.y) - 330.0), 1.2, aa));
	} else if (pattern == 3) {  // felt: flecks of wool
		float a = n2(c * 0.16), b = n2(c * vec2(0.5, 0.09) + 40.0);
		line = step(0.8, a) * 0.22 + step(0.82, b) * 0.18;
		tone = 0.95 + 0.1 * n2(c * 0.05);
	} else if (pattern == 4) {  // checked cloth
		vec2 s = step(0.5, fract(c / 96.0 + 0.25));
		line = (s.x + s.y) * 0.13;
		tone = 1.0 - 0.05 * step(0.5, fract((c.x + c.y) / 6.0));
	} else if (pattern == 5) {  // quilt: diamonds with stitches
		vec2 q = vec2(c.x + c.y * 1.3, c.x - c.y * 1.3) / 1.64;
		float a = near_line(q.x, 90.0), b = near_line(q.y, 90.0);
		tone = 0.88 + 0.16 * smoothstep(0.0, 26.0, min(abs(a), abs(b)));
		line = 0.6 * max(stroke(a, 1.0, aa) * step(0.45, fract(q.y / 14.0)), stroke(b, 1.0, aa) * step(0.45, fract(q.x / 14.0)));
	} else if (pattern == 6) {  // chalkboard: smudges and sums
		tone = 0.88 + 0.26 * n2(c * vec2(0.006, 0.02));
		vec2 q = vec2(abs(c.x) - 470.0, c.y + 110.0 * (c.y < 0.0 ? 1.0 : -1.0));
		float chalk = 0.55 + 0.45 * step(0.4, n2(c * 0.6));
		float f;
		if (c.x < 0.0 && c.y < 0.0) f = min(min(seg(q, vec2(-60, 0), vec2(-20, 0)), seg(q, vec2(-40, -20), vec2(-40, 20))), min(seg(q, vec2(20, -8), vec2(60, -8)), seg(q, vec2(20, 8), vec2(60, 8))));
		else if (c.x > 0.0 && c.y < 0.0) f = min(min(seg(q, vec2(-50, 40), vec2(50, 40)), seg(q, vec2(50, 40), vec2(0, -45))), seg(q, vec2(0, -45), vec2(-50, 40)));
		else if (c.x < 0.0) f = min(abs(length(q) - 45.0), min(length(q - vec2(-15, -12)) - 2.0, min(length(q - vec2(15, -12)) - 2.0, max(abs(length(q) - 26.0), 6.0 - q.y))));
		else f = min(seg(q, vec2(-40, -30), vec2(40, 30)), seg(q, vec2(-40, 30), vec2(40, -30)));
		line = stroke(f, 2.0, aa) * chalk * 0.6;
	} else if (pattern == 7) {  // wrapping paper: dots and rings
		vec2 g = c / 80.0;
		float odd = mod(floor(g.y + 0.5), 2.0);
		vec2 v = (fract(g + vec2(0.5 + odd * 0.5, 0.5)) - 0.5) * 80.0;
		line = 0.3 * (1.0 - smoothstep(9.0, 9.0 + aa, length(v))) + 0.3 * stroke(length(v) - 17.0, 1.2, aa);
	} else if (pattern == 8) {  // clock face
		float a = atan(c.y, c.x) / TAU;
		float five = near_line(a, 1.0 / 12.0) * TAU * d, one = near_line(a, 1.0 / 60.0) * TAU * d;
		line = 0.75 * stroke(five, 5.0, aa) * step(285.0, d) * step(d, 330.0);
		line = max(line, 0.5 * stroke(one, 1.2, aa) * step(312.0, d) * step(d, 330.0));
		line = max(line, 0.6 * stroke(d - 342.0, 2.0, aa));
		tone = d < 342.0 ? 1.1 : 0.9;
	} else if (pattern == 9) {  // a record
		float shine = pow(abs(sin(atan(c.y, c.x) + 0.6)), 12.0);
		tone = 0.9 + 0.12 * sin(d * 0.9) * step(150.0, d) + 0.3 * shine * step(150.0, d);
		line = 0.35 * stroke(abs(d - 300.0), 2.0, aa) + 0.35 * stroke(d - 420.0, 2.0, aa);
		if (d < 150.0) line = max(0.45 + 0.1 * grain, 0.95 * stroke(d - 138.0, 1.5, aa));
	} else if (pattern == 10 || pattern == 11) {  // roads: a town, or one crossing
		float rx = 1e4, ry = 1e4;
		if (pattern == 10) {
			rx = abs(c.x) > 540.0 ? 1e4 : abs(near_line(c.x, 210.0));
			ry = abs(c.y) > 300.0 ? 1e4 : abs(near_line(c.y + 80.0, 160.0));
		} else { rx = abs(c.x); ry = abs(c.y); }
		float wide = pattern == 10 ? 34.0 : 62.0;
		float road = min(rx, ry) - wide;
		float on = 1.0 - smoothstep(0.0, aa, road);
		tone = mix(1.04 + 0.05 * grain, 0.72, on);
		float cross = max(rx, ry) - wide;  // no middle line where roads meet
		float mid = max(stroke(rx, 1.4, aa) * step(0.5, fract(c.y / 36.0)), stroke(ry, 1.4, aa) * step(0.5, fract(c.x / 36.0)));
		line = 0.6 * mid * step(4.0, cross) + 0.4 * stroke(road, 1.2, aa);
	} else if (pattern == 12) {  // map paper: height lines and folds
		float h = n2(c * 0.0055 + 20.0) * 0.8 + n2(c * 0.013) * 0.2;
		float k = h * 11.0;
		line = 0.42 * (1.0 - smoothstep(0.0, 1.0, abs(fract(k) - 0.5) / fwidth(k) - 0.6));
		tone = 0.9 + 0.2 * h;
		float fold = min(abs(near_line(c.x, 320.0)), abs(c.y));
		tone *= 1.0 - 0.1 * (1.0 - smoothstep(0.0, 6.0, fold));
	} else if (pattern == 13) {  // pinwheel rays
		tone = 0.93 + 0.12 * step(0.5, fract(atan(c.y, c.x) * 8.0 / TAU + d * 0.0011));
		line = 0.4 * stroke(near_line(d, 118.0), 1.0, aa) * step(0.4, fract(atan(c.y, c.x) * 30.0 / TAU));
	} else if (pattern == 14) {  // straw mats
		vec2 g = c / vec2(320.0, 160.0) + vec2(0.0, 0.5);
		float odd = mod(floor(g.y), 2.0);
		g.x += odd * 0.5;
		vec2 v = abs(fract(g) - 0.5) * vec2(320.0, 160.0);
		line = 0.45 * (1.0 - smoothstep(0.0, aa, 72.0 - v.y)) + 0.25 * stroke(v.x - 160.0, 1.5, aa);
		tone = 0.96 + 0.07 * step(0.5, fract(c.x / 8.0));
	} else if (pattern == 15) {  // an airmail envelope
		vec2 e = vec2(640.0, 360.0) - abs(c);
		float at = min(e.x, e.y);
		float bar = fract((c.x + c.y) / 80.0);
		float border = 1.0 - smoothstep(26.0, 26.0 + aa, at);
		line = border * (bar < 0.3 ? 0.75 : 0.0);
		tone = border > 0.5 && bar > 0.5 && bar < 0.8 ? 0.65 : 1.0;
		line = max(line, 0.35 * stroke(min(seg(vec2(abs(c.x), c.y), vec2(0, 60), vec2(614, -334)), 1e4), 1.2, aa));
	} else if (pattern == 16) {  // factory floor: plates with bolts
		vec2 v = abs(vec2(near_line(c.x, 120.0), near_line(c.y, 120.0)));
		tone = 0.95 + 0.08 * mod(floor(c.x / 120.0 + 0.0) + floor(c.y / 120.0), 2.0);
		line = 0.4 * stroke(min(v.x, v.y), 1.0, aa) + 0.4 * (1.0 - smoothstep(2.6, 2.6 + aa, length(v - 12.0)));
	} else if (pattern == 18) {  // deep space: small stars and torn clouds
		float cloud = n2(c * 0.006 + 9.0) * 0.65 + n2(c * 0.017) * 0.35;
		tone = 0.9 + 0.16 * step(0.5, cloud) + 0.16 * step(0.6, cloud);
		vec2 cell = floor(c / 52.0);
		vec2 rnd = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5);
		vec2 v = abs(c - (cell + 0.2 + 0.6 * rnd) * 52.0);
		line = 0.6 * step(v.x + v.y + 0.4 * v.x * v.y, 2.0 + 4.0 * rnd.y) * step(0.45, rnd.x);
	} else if (pattern == 19) {  // the face of the moon
		tone = 0.92 + 0.14 * n2(c * 0.01);
		for (int i = 0; i < 9; i++) {
			vec2 g = floor(c / 150.0) + vec2(float(i % 3) - 1.0, float(i / 3) - 1.0);
			vec2 rnd = fract(sin(vec2(dot(g, vec2(127.1, 311.7)), dot(g, vec2(269.5, 183.3)))) * 43758.5);
			vec2 v = c - (g + 0.2 + 0.6 * rnd) * 150.0;
			float r = 12.0 + 38.0 * rnd.y * rnd.x;
			tone = mix(tone, 1.12, 1.0 - smoothstep(r, r + aa, length(v)));
			tone = mix(tone, 0.86, 1.0 - smoothstep(r * 0.84, r * 0.84 + aa, length(v - vec2(0.08, 0.11) * r)));
		}
	} else if (pattern == 20) {  // creaky floorboards
		float row = floor(c.y / 40.0);
		float off = fract(sin(row * 12.7) * 437.5) * 300.0;
		float along = near_line(c.x + off, 300.0);
		float id = floor((c.x + off) / 300.0 + 0.5) + row * 7.0;
		tone = 0.86 + 0.2 * fract(sin(id * 78.2) * 437.5) + 0.1 * n2(vec2(c.x * 0.02 + id * 3.0, c.y * 0.35));
		tone *= 1.0 - 0.4 * max(stroke(near_line(c.y, 40.0), 1.0, aa), stroke(along, 1.0, aa));
		line = 0.35 * (1.0 - smoothstep(1.8, 1.8 + aa, length(vec2(abs(along) - 9.0, abs(near_line(c.y + 20.0, 40.0)) - 9.0))));
	} else if (pattern == 21) {  // a long hall carpet with diamonds
		float band = abs(c.y);
		vec2 q = vec2(near_line(c.x, 120.0), near_line(c.y, 120.0));
		float far = abs(q.x) + abs(q.y);
		tone = 0.92 + 0.14 * step(far, 44.0) - 0.12 * step(far, 24.0);
		line = 0.4 * stroke(far - 44.0, 1.4, aa) + 0.3 * step(far, 7.0);
		line = max(line, 0.6 * stroke(abs(band - 330.0), 2.0, aa));
	} else if (pattern == 22) {  // chequered tiles
		vec2 g = floor(c / 80.0);
		tone = 0.86 + 0.24 * mod(g.x + g.y, 2.0) + 0.06 * n2(c * 0.03);
		tone *= 1.0 - 0.25 * stroke(min(abs(near_line(c.x, 80.0)), abs(near_line(c.y, 80.0))), 0.8, aa);
	} else if (pattern == 23) {  // big top: wide rays from the middle, and a ring of stars
		tone = 0.9 + 0.18 * step(0.5, fract(atan(c.y, c.x) * 12.0 / TAU));
		line = 0.5 * stroke(abs(d - 330.0), 2.0, aa);
	} else if (pattern == 24) {  // a bouncy castle's puffed-up seams
		float a = near_line(c.x, 64.0);
		tone = 0.82 + 0.26 * smoothstep(0.0, 24.0, abs(a)) + 0.06 * mod(floor(c.x / 64.0 + 0.5), 2.0);
		line = 0.25 * stroke(near_line(c.y, 180.0), 1.2, aa);
	} else {  // a meadow of cut paper: tufts of grass
		vec2 cell = floor(c / 56.0);
		vec2 rnd = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5);
		vec2 v = c - (cell + 0.25 + 0.5 * rnd) * 56.0;
		float f = min(seg(v, vec2(0), vec2(0, -11)), min(seg(v, vec2(-2, 0), vec2(-8, -8)), seg(v, vec2(2, 0), vec2(8, -8))));
		line = 0.45 * stroke(f, 1.1, aa) * step(0.35, rnd.x);
		tone = 0.95 + 0.1 * n2(c * 0.012);
	}
	return vec2(line, tone);
}
