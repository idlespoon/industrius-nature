// The same waves as in water_waves.gd. Returns the height, and the slope along x and z.
vec3 sea_wave(vec2 at, float t) {
	float a = at.x * 0.31 + at.y * 0.17 + t * 1.1;
	float b = at.y * 0.42 - at.x * 0.21 + t * 1.4;
	float c = at.x * 0.9 - at.y * 0.7 + t * 2.1;
	return vec3(
		0.075 * sin(a) + 0.05 * sin(b) + 0.025 * sin(c),
		0.075 * 0.31 * cos(a) - 0.05 * 0.21 * cos(b) + 0.025 * 0.9 * cos(c),
		0.075 * 0.17 * cos(a) + 0.05 * 0.42 * cos(b) - 0.025 * 0.7 * cos(c));
}

float bent_lines(vec2 p, float t) {
	p += vec2(sin(p.y * 1.7 + t * 0.9), sin(p.x * 1.5 - t * 0.8)) * 0.55;
	p += vec2(sin(p.y * 2.9 - t * 1.3), sin(p.x * 3.3 + t * 1.1)) * 0.28;
	return abs(sin(p.x * 1.6) + sin(p.y * 1.9 + p.x * 0.6));
}

// The moving net of light that waves draw. Far away it blurs into an even glow, so that it does not flicker.
float caustic(vec2 at, float t, float far) {
	float a = bent_lines(at * 1.3, t);
	float b = bent_lines(vec2(at.y * 1.1 - at.x * 0.7, at.x * 1.2 + at.y * 0.6) + vec2(3.7, 1.9), t * 1.13);
	float net = exp(-a * 5.0) * 0.6 + exp(-b * 5.0) * 0.6 + exp(-(a + b) * 2.0) * 0.5;
	return mix(min(net, 1.0), 0.2, smoothstep(18.0, 60.0, far));
}
