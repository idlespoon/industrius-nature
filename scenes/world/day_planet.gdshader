shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never;
// A world seen through a daytime sky: its night side melts into the blue.
uniform vec3 low : source_color;
uniform vec3 high : source_color;
uniform vec3 star_dir = vec3(0.5, 0.5, 0.3);
uniform float bands = 1.0;
varying vec3 p;
float hash(vec3 q) { q = fract(q * 0.3183099 + 0.1); q *= 17.0; return fract(q.x * q.y * q.z * (q.x + q.y + q.z)); }
float noise(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() { p = VERTEX; }
void fragment() {
	vec3 q = normalize(p);
	float swirl = noise(q * 4.0) * 0.6 + noise(q * 9.0) * 0.3;
	float stripe = noise(vec3(q.y * 11.0 + swirl, 3.0, 1.0));
	float spots = noise(q * 5.0) * 0.6 + noise(q * 12.0) * 0.4;
	vec3 color = mix(low, high, smoothstep(0.25, 0.75, mix(spots, stripe, bands)));
	float lit = clamp(dot(normalize(mat3(MODEL_MATRIX) * q), normalize(star_dir)) * 1.2 + 0.25, 0.0, 1.0);
	ALBEDO = color * (0.55 + 0.6 * lit);
	ALPHA = lit * 0.8;
}
