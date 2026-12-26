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

// Lines of light, where two moving patterns meet.
float caustic(sampler2D ripples, vec2 at, float t) {
	float a = texture(ripples, at * 0.11 + vec2(t * 0.021, t * 0.013)).r;
	float b = texture(ripples, at * 0.13 - vec2(t * 0.017, t * 0.024)).g;
	return pow(1.0 - clamp(abs(a - b) * 2.6, 0.0, 1.0), 7.0);
}
