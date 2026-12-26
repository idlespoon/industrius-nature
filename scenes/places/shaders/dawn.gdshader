shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// The edge of the light: a low sun that never moves, dust, and the towers of the day city.

float hash(float n) { return fract(sin(n * 127.1) * 43758.5); }

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y) * vec2(2.5, 1.0);
	float up = p.y + 0.12;
	vec3 col = mix(vec3(1.0, 0.52, 0.2), vec3(0.5, 0.16, 0.24), smoothstep(0.0, 0.2, up));
	col = mix(col, vec3(0.05, 0.04, 0.14), smoothstep(0.14, 0.5, up));
	float d = length(p - vec2(0.18, -0.085));
	col += vec3(1.0, 0.6, 0.25) * (0.05 / (d + 0.03));
	col += vec3(1.0, 0.8, 0.5) * 6.0 * smoothstep(0.05, 0.046, d);
	float band = sin(p.y * 90.0 + sin(p.x * 6.0 + TIME * 0.03) * 2.0) * 0.5 + 0.5;
	col *= 1.0 - 0.16 * band * smoothstep(0.22, 0.0, abs(up - 0.08));
	// The day city.
	float cell = floor(p.x * 60.0);
	float tall = 0.012 + 0.07 * pow(hash(cell), 2.5) * smoothstep(0.75, 0.05, abs(p.x - 0.1));
	col = mix(col, vec3(0.34, 0.12, 0.1), step(up, tall) * 0.9);
	// The ground, with long light on it.
	float g = smoothstep(0.004, -0.004, up);
	vec3 low = mix(vec3(0.5, 0.2, 0.08), vec3(0.05, 0.025, 0.04), smoothstep(0.0, -0.3, up));
	low += vec3(0.9, 0.4, 0.12) * exp(-(p.x - 0.18) * (p.x - 0.18) * 49.0) * smoothstep(-0.3, 0.0, up) * 0.6;
	col = mix(col, low, g);
	ALBEDO = col;
}
