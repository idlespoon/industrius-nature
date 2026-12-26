shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, depth_draw_never;
// The air rushing past a pod: streaks of cloud away from the middle, and on the way down the glow of its own heat.

uniform float cloud = 0.0;
uniform float heat = 0.0;
uniform float flow = 0.0; // metres of air that went by, falling pods count down
uniform vec3 tint : source_color = vec3(1.0);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p, float wrap) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float x1 = mod(i.x + 1.0, wrap);
	i.x = mod(i.x, wrap);
	return mix(mix(hash(i), hash(vec2(x1, i.y)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(vec2(x1, i.y + 1.0)), f.x), f.y);
}

void fragment() {
	vec2 at = (SCREEN_UV - vec2(0.5, 0.36)) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	float far = length(at) + 0.02;
	float way = (atan(at.y, at.x) / 6.28318 + 0.5);
	float depth = 0.35 / far;
	float thin = noise(vec2(way * 64.0, depth * 1.6 + flow * 0.05), 64.0);
	float wide = noise(vec2(way * 14.0, depth * 1.1 + flow * 0.03), 14.0);
	float streak = smoothstep(0.52, 0.95, thin * 0.55 + wide * 0.6) * smoothstep(0.03, 0.4, far);
	// Tongues of fire lick up from under the window.
	float lick = noise(vec2(SCREEN_UV.x * 9.0, SCREEN_UV.y * 2.5 + flow * 0.06), 1000.0) * 0.6 + noise(vec2(SCREEN_UV.x * 27.0, SCREEN_UV.y * 6.0 + flow * 0.12), 1000.0) * 0.4;
	float fire = heat * smoothstep(0.18, 1.0, SCREEN_UV.y + (lick - 0.5) * 0.55) ;
	vec3 hot = mix(vec3(1.0, 0.24, 0.05), vec3(1.0, 0.8, 0.45), smoothstep(0.45, 1.0, fire));
	float white = streak * cloud;
	ALPHA = clamp(white * 0.75 + fire * 0.85, 0.0, 0.95);
	ALBEDO = mix(tint, hot * (1.0 + fire * 1.6), clamp(fire * 1.4, 0.0, 1.0));
}
