// The patterns of Looks.PAINTS, worked out from the place on the tank. Needs noise.gdshaderinc.
uniform int pattern = 0;       // a position in Looks.PAINTS
uniform vec3 origin = vec3(0.0); // where this piece sits on the hull

float star(vec2 p, float r) {
	float a = atan(p.x, p.y);
	float k = abs(fract(a / 6.2832 * 5.0) - 0.5) * 2.0; // 1 at the points
	return step(length(p), r * mix(0.42, 1.0, k * k));
}

float heart(vec2 p, float r) {
	p = p / r;
	p.y = p.y * 1.1 + 0.15 - sqrt(abs(p.x)) * 0.55;
	return step(dot(p, p), 0.62);
}

// One motif in the middle of each cell, every second row shifted.
vec2 cell(vec2 p, vec2 size) {
	float row = floor(p.y / size.y);
	p.x += mod(row, 2.0) * size.x * 0.5;
	return (fract(p / size) - 0.5) * size;
}

float paint(vec3 p, vec3 n) {
	vec3 a = abs(n);
	bool top = a.y > a.x && a.y > a.z;
	bool front = !top && a.x > a.z;
	vec2 q = top ? vec2(p.z, p.x) : (front ? vec2(p.z, p.y) : vec2(p.x, p.y)); // across, then along or up
	if (pattern == 1) return top || front ? step(abs(abs(p.z) - 0.2), 0.12) : step(abs(p.y - 0.7), 0.08);
	if (pattern == 2) return step(length(cell(q + vec2(0.0, 0.1), vec2(0.56, 0.44))), 0.15);
	if (pattern == 3) return mod(floor(q.x / 0.24) + floor((q.y + 0.02) / 0.24), 2.0);
	if (pattern == 4) { // slanting torn stripes, thin toward the middle
		float across = top ? abs(p.z) : 0.71 + (0.9 - p.y);
		float w = p.x * 3.4 + across * 1.1 + vn(p * 3.0) * 0.5;
		return front ? step(0.62, fract(p.z * 3.0 + vn(p * 3.0) * 0.5)) : step(1.0 - 0.52 * smoothstep(0.1, 0.8, across), fract(w));
	}
	if (pattern == 5) { // tongues reaching back from the nose
		float s = top ? p.z : (front ? p.z : p.y * 1.3);
		float tongue = abs(fract(s * 2.6) - 0.5) * 2.0;
		return step(0.12 + 0.7 * tongue * tongue + 0.12 * sin(s * 9.0), p.x);
	}
	if (pattern == 6) return star(cell(q + vec2(0.1, 0.05), vec2(0.62, 0.5)), 0.27);
	if (pattern == 7) { // a few card patches with stitches around them
		vec2 id = floor(q / vec2(0.62, 0.5));
		vec2 c = (fract(q / vec2(0.62, 0.5)) - 0.5) * vec2(0.62, 0.5);
		if (h31(vec3(id, 3.0)) < 0.45) return 0.0;
		float edge = max(abs(c.x) - 0.2, abs(c.y) - 0.15);
		float stitch = step(abs(edge - 0.035), 0.012) * step(0.45, fract((c.x + c.y) * 14.0));
		return max(step(edge, 0.0), stitch);
	}
	if (pattern == 8) return step(abs(fract((q.y + abs(fract(q.x * 1.8) - 0.5) * 0.4) / 0.46) - 0.5), 0.17);
	if (pattern == 9) return heart(cell(q + vec2(0.0, 0.06), vec2(0.58, 0.5)), 0.24);
	if (pattern == 10) { // rows of round scales, each with a dark rim
		vec2 size = vec2(0.36, 0.2);
		float rim = 0.0;
		for (int i = 0; i < 2; i++) { // the lower row lies on top of the one above
			float row = floor(q.y / size.y) - float(1 - i);
			vec2 c = vec2(q.x / size.x + mod(row, 2.0) * 0.5, 0.0);
			c = vec2((fract(c.x) - 0.5) * size.x, q.y - (row + 1.0) * size.y);
			float d = length(c * vec2(1.0, 0.9));
			if (c.y <= 0.0 || i == 0) rim = max(rim, step(abs(d - 0.19), 0.028));
		}
		return rim;
	}
	if (pattern == 11) { // a dashed trail that winds along, and crosses to dig at
		float trail = step(abs(q.x - 0.3 * sin(q.y * 3.2)), 0.065) * step(0.4, fract(q.y * 3.2));
		vec2 c = abs(cell(q + vec2(0.45, 0.2), vec2(0.9, 0.62)));
		return max(trail, step(abs(c.x - c.y), 0.075) * step(max(c.x, c.y), 0.18));
	}
	if (pattern == 12) { // tape along and across, with torn ends
		float along = step(abs(q.x + 0.02 * sin(q.y * 9.0)), 0.17);
		float across = step(abs(q.y - 0.25), 0.14);
		return max(top || front ? along : 0.0, top ? across : (front ? 0.0 : step(abs(p.x - 0.25), 0.14)));
	}
	if (pattern == 13) { // a curl in every cell
		vec2 c = cell(q + vec2(0.05, 0.05), vec2(0.62, 0.52));
		float d = length(c);
		return step(d, 0.235) * step(fract(d / 0.115 - atan(c.y, c.x) / 6.2832), 0.5);
	}
	return 0.0;
}
