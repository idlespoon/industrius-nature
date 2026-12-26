shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never;
// A world seen through a daytime sky: pale, with only its sunlit side showing, the rest melts into the blue.
uniform vec3 low : source_color;
uniform vec3 high : source_color;
uniform vec3 star_dir = vec3(-0.63, 0.67, 0.39);
uniform float bands = 1.0;
varying vec3 p;
float hash(vec3 q) { q = fract(q * 0.3183099 + 0.1); q *= 17.0; return fract(q.x * q.y * q.z * (q.x + q.y + q.z)); }
float noise(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm(vec3 q) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * noise(q); q = q * 2.1 + 3.7; a *= 0.5; }
	return v;
}
void vertex() { p = VERTEX; }
void fragment() {
	vec3 q = normalize(p);
	float swirl = fbm(q * 4.0);
	float stripe = fbm(vec3(q.y * 9.0 + swirl * 0.9, 3.0, 1.0)) * 0.7 + fbm(vec3(q.x * 4.0, q.y * 26.0, q.z * 4.0)) * 0.3;
	float spots = fbm(q * 3.0 + swirl);
	vec3 color = mix(low, high, smoothstep(0.3, 0.68, mix(spots, stripe, bands)));
	vec3 n = normalize(mat3(MODEL_MATRIX) * q);
	float day = dot(n, normalize(star_dir));
	float lit = smoothstep(-0.12, 0.75, day);
	vec3 seen = normalize(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(p, 1.0)).xyz);
	float edge = smoothstep(0.0, 0.16, dot(n, seen));
	ALBEDO = color * (0.45 + 0.55 * lit);
	ALPHA = lit * 0.62 * edge;
}
