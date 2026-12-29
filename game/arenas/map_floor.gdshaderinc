// What a map adds to the floor, for every style's floor and desk: gaps, patches and the tracks of sliding boxes.
// ArenaView fills these in from Maps. `p` is the arena position, 1280 x 720. Boxes are x, y, end x, end y.
global uniform float blink_rate;   // 1, or slower for players who turned flashes down
uniform int gap_n = 0;
uniform vec4 gaps[16];
uniform int patch_n = 0;
uniform vec4 patches[8];
uniform vec3 patch_kind[8];        // 0 belt, 1 glue, 2 slick, 3 turn, 4 fan, 5 spring; then the push, or the spin
uniform int track_n = 0;
uniform vec4 tracks[4];
uniform int trap_n = 0;            // trapdoors, only in the floor: the desk below is always cut open
uniform vec4 traps[8];
uniform vec2 trap_state[8];        // how far open, 0 to 1, and 1 while about to open
uniform int rail_n = 0;            // railway tracks, right across the arena
uniform vec4 rails[4];
uniform float rail_warn[4];        // 1 while a train is coming
uniform int well_n = 0;            // planets: x, y, reach, size
uniform vec4 wells[4];

uniform bool rink_on = false;      // the floor an Ice Cream Truck has frozen, see Rink
uniform sampler2D rink : filter_linear, repeat_disable;

float box_far(vec2 p, vec4 b) {    // below 0 inside
	vec2 q = max(b.xy - p, p - b.zw);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}
float gap_far(vec2 p) {
	float d = 1e5;
	for (int i = 0; i < gap_n; i++) d = min(d, box_far(p, gaps[i]));
	return d;
}
// A dashed line around a box, for the way a sliding box takes.
float track_line(vec2 p, float aa) {
	float on = 0.0;
	for (int i = 0; i < track_n; i++) {
		float dash = step(0.45, fract((p.x + p.y) / 26.0));
		on = max(on, dash * (1.0 - smoothstep(2.0, 2.0 + aa, abs(box_far(p, tracks[i])))));
	}
	return on;
}
// Chevrons that move exactly as fast as the belt pushes.
float chevrons(vec2 p, vec4 b, vec2 push, float aa) {
	float speed = length(push);
	vec2 way = push / speed;
	vec2 c = p - (b.xy + b.zw) * 0.5;
	float across = abs(dot(c, vec2(-way.y, way.x)));
	float at = fract((dot(c, way) + across * 0.8 - TIME * speed) / 90.0);
	float half_wide = abs(dot((b.zw - b.xy) * 0.5, vec2(-way.y, way.x)));
	return smoothstep(0.0, aa / 90.0, at) * (1.0 - smoothstep(0.2, 0.2 + aa / 90.0, at)) * step(across, half_wide - 14.0);
}

float ring_line(float d, float w, float aa) { return 1.0 - smoothstep(w, w + aa, abs(d)); }

// Is this spot in the open part of a trapdoor? Its two halves slide apart.
bool trap_gone(vec2 p) {
	for (int i = 0; i < trap_n; i++) {
		vec4 b = traps[i];
		if (box_far(p, b) < 0.0 && abs(p.x - (b.x + b.z) * 0.5) < (b.z - b.x) * 0.5 * trap_state[i].x) return true;
	}
	return false;
}

float rink_noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(0.0, 1.0, 57.0, 58.0) + i.x + i.y * 57.0) * 43758.5);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

// The ice of an Ice Cream Truck: strawberry and vanilla in swirls under a gloss, with sprinkles, and a thick white rim. Nothing like
// the ice of the house rule, because this one belongs to somebody. `light` dims it for styles with a dark floor.
vec4 rink_paint(vec2 p, float aa, float light) {
	if (!rink_on) return vec4(0.0);
	float v = texture(rink, p / vec2(1280.0, 720.0)).r + (rink_noise(p * 0.07) - 0.5) * 0.22;
	float on = smoothstep(0.42, 0.42 + 0.02 * max(1.0, aa), v);
	if (on <= 0.0) return vec4(0.0);
	float swirl = sin((p.x + p.y * 0.6) * 0.035 + rink_noise(p * 0.018) * 7.0);
	vec3 col = mix(vec3(0.76, 0.93, 0.97), vec3(0.94, 0.84, 0.90), smoothstep(-0.1, 0.1, swirl));
	col = mix(col, vec3(1.0), 0.55 * smoothstep(0.93, 1.0, sin((p.x - p.y) * 0.03 + rink_noise(p * 0.01 + 4.0) * 5.0)));  // gloss
	vec2 cell = floor(p / 34.0);
	float r = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5);
	vec2 q = p - (cell + 0.3 + 0.4 * vec2(r, fract(r * 7.3))) * 34.0;
	float a = r * 6.28;
	q = vec2(q.x * cos(a) + q.y * sin(a), q.y * cos(a) - q.x * sin(a));
	float bit = 1.0 - smoothstep(1.7, 1.7 + aa, length(vec2(max(abs(q.x) - 4.0, 0.0), q.y)));
	vec3 sugar = r < 0.33 ? vec3(0.95, 0.35, 0.45) : (r < 0.66 ? vec3(0.98, 0.78, 0.25) : vec3(0.35, 0.72, 0.9));
	col = mix(col, sugar, 0.55 * bit * step(0.6, fract(r * 13.0)));
	col = mix(vec3(1.0), col, smoothstep(0.52, 0.60, v));
	return vec4(col * light, on * mix(1.0, 0.7, smoothstep(0.55, 0.75, v)));  // see-through inside its rim, so that it is not the brightest thing around
}

// Trapdoors, railway tracks, spinning floors, fans, springs and the pull of planets, over whatever is on the floor.
// `pale` is for lines and `alarm` for warnings.
vec3 map_paint(vec3 col, vec2 p, float aa, vec3 pale, vec3 alarm) {
	float blink = step(0.5, fract(TIME * blink_rate * 4.0));
	for (int i = 0; i < well_n; i++) {
		vec2 v = p - wells[i].xy;
		float d = length(v);
		float in_by = 1.0 - d / wells[i].z;
		if (in_by <= 0.0) continue;
		float every = 46.0;
		float at = (fract((d + TIME * 26.0) / every) - 0.5) * every;
		float dash = step(0.35, fract(atan(v.y, v.x) * 14.0 / 6.28318 + d * 0.004));
		col = mix(col, pale, ring_line(at, 0.9, aa) * dash * 0.55 * smoothstep(0.0, 0.3, in_by));
	}
	for (int i = 0; i < rail_n; i++) {
		vec4 b = rails[i];
		float in_by = -box_far(p, b);
		if (in_by < -10.0) continue;
		bool flat_way = b.z - b.x > b.w - b.y;
		float along = flat_way ? p.x : p.y;
		float across = flat_way ? p.y - (b.y + b.w) * 0.5 : p.x - (b.x + b.z) * 0.5;
		float half_wide = (flat_way ? b.w - b.y : b.z - b.x) * 0.5;
		col = mix(col, vec3(0.36, 0.31, 0.27), step(abs(across), half_wide) * 0.75);
		float tie = (1.0 - smoothstep(6.0, 6.0 + aa, abs(fract(along / 34.0) - 0.5) * 34.0)) * step(abs(across), half_wide - 3.0);
		col = mix(col, vec3(0.6, 0.42, 0.26), tie);
		col = mix(col, vec3(0.8, 0.8, 0.78), ring_line(abs(across) - half_wide * 0.55, 2.4, aa));
		// A train is coming: all of the track flashes and its edges become one thick line, as a close camera may not show the train yet.
		col = mix(col, alarm, step(abs(across), half_wide) * rail_warn[i] * (0.15 + 0.4 * blink));
		float edge = ring_line(abs(across) - half_wide - 3.0, 2.6 + 2.0 * rail_warn[i], aa) * max(step(0.5, fract(along / 30.0)), rail_warn[i]);
		col = mix(col, mix(pale, alarm, rail_warn[i]), edge * mix(0.75, 1.0, rail_warn[i]));
	}
	for (int i = 0; i < patch_n; i++) {
		if (patch_kind[i].x < 2.5) continue;
		vec4 b = patches[i];
		vec2 c = p - (b.xy + b.zw) * 0.5;
		vec2 half_size = (b.zw - b.xy) * 0.5;
		if (patch_kind[i].x < 3.5) {  // a spinning floor: wedges that turn as fast as it carries you
			float d = length(c);
			if (d > half_size.x) continue;
			float a = atan(c.y, c.x) - TIME * patch_kind[i].y;
			float wedge = step(0.5, fract(a * 8.0 / 6.28318));
			col = mix(col * 0.86, mix(col, pale, 0.3), wedge * step(d, half_size.x - 14.0));
			col = mix(col, pale, 0.8 * ring_line(d - half_size.x + 5.0, 2.5, aa));
			col = mix(col, pale, 0.5 * ring_line(d - half_size.x * 0.3, 1.5, aa));
			float ar = half_size.x - 26.0;  // arrows near the edge
			float at = fract(a * 8.0 / 6.28318) - 0.75 + abs(d - ar) * 0.006 * sign(patch_kind[i].y);
			col = mix(col, pale, step(abs(at), 0.05) * step(abs(d - ar), 11.0) * 0.9);
		} else if (patch_kind[i].x < 4.5) {  // a fan: streaks rushing along
			float in_by = -box_far(p, b);
			if (in_by < 0.0) continue;
			vec2 way = normalize(patch_kind[i].yz);
			float along = dot(c, way), across = dot(c, vec2(-way.y, way.x));
			float lane = floor(across / 13.0);
			float r = fract(sin(lane * 91.7) * 43758.5);
			float at = fract(along / 190.0 + r - TIME * (1.7 + r));
			float streak = step(at, 0.3) * smoothstep(0.0, 0.3, at) * step(abs(fract(across / 13.0) - 0.5) * 13.0, 1.5);
			col = mix(col, pale, 0.12 + 0.6 * streak);
			col = mix(col, pale, 0.6 * ring_line(in_by - 2.0, 1.2, aa) * step(0.5, fract((p.x + p.y) / 18.0)));
		} else {  // a spring pad: a big arrow over coils
			float in_by = -box_far(p, b);
			if (in_by < 0.0) continue;
			vec2 way = normalize(patch_kind[i].yz);
			float along = dot(c, way), across = abs(dot(c, vec2(-way.y, way.x)));
			float beat = 0.5 + 0.5 * sin(TIME * 5.0);
			vec3 pad = vec3(0.93, 0.5, 0.6);
			col = mix(pale, pad, smoothstep(3.0, 3.0 + aa, in_by));
			float ahead = min(abs(dot(half_size, abs(way))), 24.0);
			float arrow = step(abs(along + across * 0.9 - ahead * (0.25 + 0.3 * beat)), 5.5) + step(abs(along + across * 0.9 + ahead * (0.45 - 0.3 * beat)), 5.5);
			col = mix(col, pale, min(1.0, arrow) * step(7.0, in_by));
		}
	}
	for (int i = 0; i < trap_n; i++) {
		vec4 b = traps[i];
		float in_by = -box_far(p, b);
		if (in_by < -6.0) continue;
		float wide = (b.z - b.x) * 0.5;
		float from = abs(p.x - (b.x + b.z) * 0.5);
		if (in_by > 0.0) {
			float board = fract((p.y - b.y) / 26.0);
			col = mix(vec3(0.42, 0.29, 0.2), vec3(0.5, 0.36, 0.25), step(0.5, fract((p.y - b.y) / 52.0)));
			col *= 1.0 - 0.4 * step(board, 0.07);
			float half_way = from - wide * trap_state[i].x;
			col = mix(col, pale * 0.9, 1.0 - smoothstep(2.5, 2.5 + aa, half_way));
			col = mix(col, vec3(0.75, 0.7, 0.62), ring_line(length(vec2(half_way - 16.0, p.y - (b.y + b.w) * 0.5)) - 6.0, 1.8, aa));
		}
		float edge = 1.0 - smoothstep(2.5, 2.5 + aa, abs(in_by));
		col = mix(col, mix(pale, alarm, trap_state[i].y * blink), edge);
	}
	return col;
}
