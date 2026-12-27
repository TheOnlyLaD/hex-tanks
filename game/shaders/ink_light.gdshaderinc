// Pen hatching instead of shading. Needs noise.gdshaderinc, and `wp` set to the place in the world.
varying vec3 wp;
uniform float hatch = 5.0;         // lines per metre, more or less

float pen(float v, float w) {
	float aa = fwidth(v) * 1.6;
	float on = smoothstep(1.0 - w - aa, 1.0 - w + aa, abs(fract(v) - 0.5) * 2.0);
	return mix(on, w, smoothstep(0.4, 0.9, aa));   // too fine to draw from far away: an even tone, so nothing flickers
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float l = pow(clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION, 0.75);
		float wob = vn(wp * 1.5) * 0.5;
		float k = pen((wp.x + wp.z + wp.y * 1.3) * hatch * 0.5 + wob, 0.42) * (1.0 - smoothstep(0.42, 0.5, l));
		k = max(k, pen((wp.x - wp.z - wp.y * 0.9) * hatch * 0.5 + wob, 0.36) * (1.0 - smoothstep(0.12, 0.2, l)));
		DIFFUSE_LIGHT += mix(vec3(1.0), vec3(0.3, 0.2, 0.16), k) * mix(0.8, 1.0, smoothstep(0.1, 0.5, l));
	}
}
