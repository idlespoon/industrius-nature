shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// A curtain of light. UV.x runs along it and UV.y goes from its foot (0) to its top (1).
uniform vec3 low : source_color = vec3(0.25, 1.0, 0.6);
uniform vec3 high : source_color = vec3(0.7, 0.3, 1.0);
uniform float power = 0.7;
uniform float shift = 0.0;

float wave(float x) { return 0.5 + 0.25 * sin(x) + 0.15 * sin(x * 2.3 + 1.7) + 0.1 * sin(x * 5.1 + 0.6); }

void vertex() {
	float x = UV.x * 9.0 + shift;
	VERTEX += NORMAL * (22.0 * sin(x + TIME * 0.11) + 9.0 * sin(x * 2.7 - TIME * 0.17)) * (0.4 + 0.6 * UV.y);
}

void fragment() {
	float x = UV.x * 60.0 + shift * 7.0;
	float rays = wave(x + TIME * 0.35) * wave(x * 3.1 - TIME * 0.5);
	float body = wave(UV.x * 8.0 + shift - TIME * 0.06);
	float up = smoothstep(0.0, 0.07, UV.y) * pow(max(1.0 - UV.y, 0.0), 1.8);
	float ends = smoothstep(0.0, 0.15, UV.x) * smoothstep(1.0, 0.85, UV.x);
	ALBEDO = mix(low, high, smoothstep(0.1, 0.8, UV.y)) * (0.35 + 1.6 * rays) * body * up * ends * power;
}
