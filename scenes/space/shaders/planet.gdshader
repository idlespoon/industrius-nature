shader_type spatial;
render_mode ambient_light_disabled;
// A planet seen from space, from a far point of light to a horizon that fills the window. Light comes from the
// system's star, not from scene lights. Detail grows with the size on the screen and never beyond a pixel, so
// nothing shimmers; everything hangs on the ball itself, so nothing swims.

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
uniform float craters = 0.0;
uniform float wet = 0.0; // the low land is sea
varying vec3 local_pos;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
// Value and slope of smooth noise.
vec4 noised(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	vec3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec3 du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
	float a = hash(i);
	float b = hash(i + vec3(1, 0, 0));
	float c = hash(i + vec3(0, 1, 0));
	float d = hash(i + vec3(1, 1, 0));
	float e = hash(i + vec3(0, 0, 1));
	float g = hash(i + vec3(1, 0, 1));
	float h = hash(i + vec3(0, 1, 1));
	float j = hash(i + vec3(1, 1, 1));
	float k1 = b - a;
	float k2 = c - a;
	float k3 = e - a;
	float k4 = a - b - c + d;
	float k5 = a - c - e + h;
	float k6 = a - b - e + g;
	float k7 = -a + b + c - d + e - g - h + j;
	return vec4(a + k1 * u.x + k2 * u.y + k3 * u.z + k4 * u.x * u.y + k5 * u.y * u.z + k6 * u.z * u.x + k7 * u.x * u.y * u.z,
		du * vec3(k1 + k4 * u.y + k6 * u.z + k7 * u.y * u.z, k2 + k5 * u.z + k4 * u.x + k7 * u.z * u.x, k3 + k6 * u.x + k5 * u.y + k7 * u.x * u.y));
}
// px is how wide a pixel is on the ball: an octave finer than two pixels fades out instead of shimmering.
vec4 fbm(vec3 p, float px, int steps, float keep) {
	vec4 v = vec4(0.0);
	float a = 0.5;
	float s = 1.0;
	for (int i = 0; i < steps; i++) {
		float seen = 1.0 - smoothstep(0.25, 0.7, px * s);
		if (seen <= 0.0) { v.x += a * 0.5; a *= keep; continue; }
		vec4 n = noised(p * s + float(i) * 5.3);
		v.x += a * mix(0.5, n.x, seen);
		v.yzw += a * s * n.yzw * seen;
		s *= 2.07;
		a *= keep;
	}
	return v;
}

vec4 pits(vec3 p, float px) { // craters of several sizes: height and slope
	vec4 v = vec4(0.0);
	float s = 5.0;
	float a = 1.0;
	for (int i = 0; i < 6; i++) {
		float seen = 1.0 - smoothstep(0.12, 0.4, px * s);
		if (seen <= 0.0) break;
		vec3 q = p * s;
		vec3 c = floor(q);
		for (int k = 0; k < 8; k++) {
			vec3 o = c + vec3(float(k & 1), float((k >> 1) & 1), float((k >> 2) & 1)) - step(fract(q), vec3(0.5));
			float h = hash(o + float(i) * 17.0);
			if (h < 0.45) continue;
			vec3 spot = o + 0.5 + (vec3(hash(o + 1.7), hash(o + 5.1), hash(o + 9.3)) - 0.5) * 0.5;
			float r = 0.16 + 0.24 * fract(h * 53.0);
			vec3 way = q - spot;
			float d = length(way) / r;
			if (d > 1.7) continue;
			float bowl = d < 1.0 ? (d * d - 1.0) * 0.55 : 0.0;
			float lip = exp(-(d - 1.0) * (d - 1.0) * 20.25) * 0.42;
			float db = d < 1.0 ? 1.1 * d : 0.0;
			float dl = -lip * 2.0 * (d - 1.0) * 20.25;
			v += vec4((bowl + lip) * a, way / max(length(way), 0.001) * (db + dl) * a * 0.45) * seen;
		}
		s *= 2.1;
		a *= 0.72;
	}
	return v;
}

void vertex() {
	local_pos = normalize(VERTEX);
}

void fragment() {
	vec3 p = normalize(local_pos);
	float px = max(length(dFdx(local_pos)), length(dFdy(local_pos)));
	vec3 sun = normalize(star_dir);
	mat3 turned = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	vec3 n = turned * p;
	vec3 seen = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float day = dot(n, sun);
	float facing = clamp(dot(n, seen), 0.0, 1.0);

	vec3 ground;
	vec3 slope = vec3(0.0);
	float sea = 0.0;
	float h = 0.5;
	if (bands > 0.5) {
		vec3 swirl = fbm(p * vec3(3.0, 5.0, 3.0) + seed, px * 4.0, 5, 0.5).yzw * 0.05;
		vec3 q = p + swirl;
		float stripe = fbm(vec3(q.y * 7.0, seed, 2.0) + q * 0.35, px * 7.0, 6, 0.55).x;
		float shred = fbm(vec3(q.x * 5.0, q.y * 34.0, q.z * 5.0) + seed, px * 34.0, 7, 0.55).x;
		h = stripe * 0.72 + shred * 0.3;
		ground = mix(mix(low, mid, smoothstep(0.34, 0.55, h)), high, smoothstep(0.53, 0.72, h));
		vec3 eye = normalize(vec3(0.62, -0.32, 0.72));
		float storm = length((p - eye) * vec3(1.0, 1.9, 1.0));
		ground = mix(ground, mix(low, high, 0.35 + 0.4 * sin(storm * 80.0 + shred * 9.0) * 0.5 * (1.0 - smoothstep(0.004, 0.02, px))), smoothstep(0.17, 0.12, storm) * 0.7);
	} else {
		vec3 at = p * 2.1 + seed;
		vec3 warp = fbm(at * 1.3 + 7.0, px * 2.7, 2, 0.4).yzw;
		vec4 big = fbm(at + warp * 0.13, px * 2.1, 12, 0.53);
		h = big.x;
		slope = big.yzw * 2.1;
		if (craters > 0.0) {
			vec4 hit = pits(p + seed, px);
			h += hit.x * 0.13 * craters;
			slope = slope * 0.35 + hit.yzw * 1.1 * craters;
		}
		float soft = fwidth(h);
		float coast = smoothstep(0.492 - soft, 0.500 + soft, h);
		sea = wet * (1.0 - coast);
		float up = smoothstep(0.50, 0.70, h);
		float dry = fbm(at * 2.3 + 31.0, px * 5.0, 6, 0.55).x;
		vec3 plain = mix(mid, mix(mid, high, mix(0.45, 0.16, wet)), smoothstep(0.42, 0.62, dry));
		vec3 land = mix(plain, mix(mid, low, 0.4) * 0.7, smoothstep(0.5, 0.36, dry) * 0.6);
		// Where it rains, only the highest land and the poles are white.
		land = mix(land, high, mix(smoothstep(0.35, 0.95, up + (dry - 0.5) * 0.5), smoothstep(0.55, 1.1, up + (dry - 0.5) * 0.8), wet));
		land = mix(land, vec3(0.86, 0.9, 0.95), wet * smoothstep(1.25, 1.5, (h - 0.5) * 5.0 + (dry - 0.5) * 0.6 + max(0.0, abs(p.y) - 0.6) * 1.8));
		vec3 deep = mix(low * 0.55, low * 1.15, smoothstep(0.38, 0.497, h));
		ground = mix(mix(deep, mix(low, mid, smoothstep(0.36, 0.52, h)) , 1.0 - wet), land, mix(smoothstep(0.42, 0.56, h), coast, wet));
		ground = mix(ground, mix(low, mid, 0.6) * 1.35, wet * coast * (1.0 - smoothstep(0.500 - soft, 0.512 + soft, h)) * 0.6);
		float ice = smoothstep(0.80, 0.90, abs(p.y) + (dry - 0.5) * 0.35) * (1.0 - craters) * (1.0 - glow);
		ground = mix(ground, mix(high, vec3(0.9), 0.6), ice * 0.85);
		slope *= 1.0 - sea;
		ground *= 0.66 + 0.68 * dry;
		ground = mix(vec3(dot(ground, vec3(0.3, 0.59, 0.11))), ground, 0.8); // the air between takes some of the colour
	}
	vec3 tilt = slope - p * dot(slope, p);
	vec3 nn = normalize(n - turned * tilt * 0.13 * (1.0 - bands));
	float edge = smoothstep(-0.06, 0.16, day);
	float lit = clamp(dot(nn, sun), 0.0, 1.0) * edge;

	// Clouds turn slowly with the ball and throw their shadow on the land.
	float white = 0.0;
	float cloud_lit = 0.0;
	if (clouds > 0.01) {
		float turn = TIME * 0.0012;
		mat3 roll = mat3(vec3(cos(turn), 0.0, sin(turn)), vec3(0.0, 1.0, 0.0), vec3(-sin(turn), 0.0, cos(turn)));
		vec3 c = roll * p * vec3(1.0, 1.55, 1.0) * 1.9 + seed * 1.7;
		vec3 curl = fbm(c * 1.4 + 3.0, px * 3.0, 3, 0.36).yzw;
		vec4 mass = fbm(c + curl.yzx * 0.13, px * 2.9, 11, 0.56);
		// Broken fields: small cells eat into the big banks, and thin veils reach out between them.
		float cells = fbm(c * 4.3 + curl.zxy * 0.35 + 11.0, px * 12.5, 8, 0.62).x;
		float line = mix(0.70, 0.485, clouds);
		float bank = mass.x + (cells - 0.6) * 0.34;
		white = max(smoothstep(line, line + 0.17, bank), smoothstep(line - 0.10, line + 0.14, bank) * 0.34);
		vec3 g = transpose(roll) * (mass.yzw * vec3(1.0, 1.55, 1.0));
		vec3 way = turned * (g - p * dot(g, p));
		cloud_lit = clamp(dot(normalize(n - way * 0.10), sun), 0.0, 1.0) * edge * mix(0.74, 1.06, smoothstep(line, line + 0.3, bank));
		vec3 toward = roll * normalize(p + (transpose(turned) * sun - p * day) * 0.012) * vec3(1.0, 1.55, 1.0) * 1.9 + seed * 1.7;
		float over = smoothstep(line, line + 0.15, fbm(toward + curl.yzx * 0.13, px * 2.9 + 0.03, 7, 0.56).x);
		lit *= 1.0 - over * 0.5;
		white *= mix(0.92, 0.75, bands);
	}
	vec3 dusk = mix(vec3(1.0, 0.45, 0.2), vec3(1.0), smoothstep(-0.02, 0.32, day));
	vec3 shine = mix(vec3(dot(star_color, vec3(0.33))), star_color, 0.45) * 1.1 * mix(vec3(1.0), dusk, clamp(length(air), 0.0, 1.0));
	vec3 col = ground * shine * lit * 1.5;
	if (sea > 0.0) {
		vec3 half_way = normalize(sun + seen);
		col += shine * sea * (1.0 - white) * edge * (pow(max(dot(n, half_way), 0.0), 520.0) * 0.7 + pow(max(dot(n, half_way), 0.0), 40.0) * 0.07);
	}
	col = mix(col, vec3(0.95, 0.96, 1.0) * shine * (cloud_lit * 1.45), white);
	// The air: thin overhead, thick towards the edge, blue by day and red where the sun goes down.
	float path = pow(1.0 - facing, 3.2);
	float lighted = smoothstep(-0.18, 0.4, day);
	col = mix(col, air * shine * lighted * 0.95, clamp(path * 0.85 + 0.07 * length(air), 0.0, 0.92) * step(0.02, length(air)));
	col += air * dusk * pow(1.0 - facing, 7.0) * lighted * 0.7;
	col += ground * 0.004;
	col += mid * glow * smoothstep(0.47, 0.5, h) * (1.0 - smoothstep(0.5, 0.53, h)) * (1.0 - lighted * 0.8) * 2.2;
	ALBEDO = vec3(0.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = col;
}
