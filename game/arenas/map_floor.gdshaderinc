// What a map adds to the floor, for every style's floor and desk: gaps, patches and the tracks of sliding boxes.
// ArenaView fills these in from Maps. `p` is the arena position, 1280 x 720. Boxes are x, y, end x, end y.
uniform int gap_n = 0;
uniform vec4 gaps[16];
uniform int patch_n = 0;
uniform vec4 patches[8];
uniform vec3 patch_kind[8];        // 0 belt, 1 glue, 2 slick; then the belt's push
uniform int track_n = 0;
uniform vec4 tracks[4];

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
