shader_type spatial;
render_mode ambient_light_disabled;
// A planet seen from space. Light comes from the system's star, not from scene lights.

uniform vec3 low : source_color = vec3(0.1, 0.3, 0.5);
uniform vec3 mid : source_color = vec3(0.3, 0.4, 0.2);
uniform vec3 high : source_color = vec3(0.9);
uniform vec3 air : source_color = vec3(0.4, 0.7, 1.0);
uniform vec3 star_dir = vec3(0.4, 0.35, 0.85);
uniform vec3 star_color : source_color = vec3(1.0);
uniform float clouds = 0.5;
uniform float bands = 0.0;
uniform float seed = 0.0;
uniform float glow = 0.0;
varying vec3 local_pos;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm(vec3 p, int steps) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < steps; i++) {
		v += a * noise(p);
		p = p * 2.07 + 5.3;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	local_pos = normalize(VERTEX);
}

void fragment() {
	vec3 p = local_pos;
	vec3 at = p * 2.6 + seed;
	float h = fbm(at + fbm(at * 1.7, 3) * 0.8, 6);
	vec3 land = mix(low, mid, smoothstep(0.46, 0.53, h));
	land = mix(land, high, smoothstep(0.62, 0.74, h + abs(p.y) * 0.16));
	float stripe = fbm(vec3(p.y * 9.0 + fbm(p * 3.0, 3) * 1.1, seed, 2.0), 4);
	vec3 gas = mix(mix(low, mid, smoothstep(0.3, 0.6, stripe)), high, smoothstep(0.55, 0.75, stripe));
	vec3 ground = mix(land, gas, bands);
	float c = fbm(p * 3.4 + vec3(TIME * 0.004, 0.0, seed), 5);
	ground = mix(ground, vec3(0.95), smoothstep(0.52, 0.72, c) * clouds);
	vec3 n = normalize(mat3(MODEL_MATRIX) * p);
	float bump = (fbm(at * 5.0, 3) - 0.5) * 0.35 * (1.0 - bands);
	float lit = clamp(dot(n, normalize(star_dir)) + bump * 0.5, 0.0, 1.0);
	vec3 seen = normalize(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(local_pos, 1.0)).xyz);
	float rim = pow(1.0 - clamp(dot(n, seen), 0.0, 1.0), 3.0);
	vec3 col = ground * star_color * (lit * 1.25 + 0.012);
	col += air * rim * (smoothstep(-0.25, 0.5, dot(n, normalize(star_dir))) * 0.9 + 0.03);
	col += mid * glow * smoothstep(0.46, 0.5, h) * (1.0 - lit) * 1.5;
	ALBEDO = vec3(0.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = col;
}
