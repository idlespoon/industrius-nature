shader_type canvas_item;
// Stars, a nebula and a planet at night, for the start menu. Drawn once per pixel, no textures.

uniform float aspect = 1.78;
uniform vec3 deep : source_color = vec3(0.006, 0.011, 0.024);
uniform vec3 cloud_a : source_color = vec3(0.05, 0.22, 0.30);
uniform vec3 cloud_b : source_color = vec3(0.24, 0.11, 0.07);
uniform vec3 air : source_color = vec3(0.26, 0.70, 1.0);

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float hash3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec2 p) {
	float sum = 0.0;
	float size = 0.5;
	for (int i = 0; i < 6; i++) {
		sum += noise(p) * size;
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.03 + 17.0;
		size *= 0.5;
	}
	return sum;
}

float fbm3(vec3 p, int octaves) {
	float sum = 0.0;
	float size = 0.5;
	for (int i = 0; i < octaves; i++) {
		sum += noise3(p) * size;
		p = p.yzx * 2.07 + 11.3;
		size *= 0.5;
	}
	return sum;
}

// Many faint ones, few bright ones, each with its own tint. A bright one has a soft glow around it.
vec3 stars(vec2 p, float cells, float rare, float grain) {
	vec2 cell = floor(p * cells);
	float pick = hash(cell);
	if (pick < rare) {
		return vec3(0.0);
	}
	vec2 spot = vec2(hash(cell + 3.1), hash(cell + 7.7)) * 0.5 + 0.25;
	float away = length(fract(p * cells) - spot) / cells;
	float power = pow(hash(cell + 1.3), 5.0);
	float twinkle = 0.85 + 0.15 * sin(TIME * (0.4 + pick * 1.5) + pick * 90.0);
	float point = smoothstep(grain * (0.8 + power), 0.0, away) * (0.25 + power);
	float halo = power * 0.10 * exp(-away * cells * 9.0) * smoothstep(0.25, 0.1, away * cells);
	vec3 tint = mix(vec3(1.0, 0.80, 0.62), vec3(0.66, 0.82, 1.0), hash(cell + 9.4));
	return mix(vec3(1.0), tint, 0.6) * (point + halo) * twinkle;
}

// Towns and roads: lit dots in the cells of a grid through the planet, so nothing is stretched at the edge.
float towns(vec3 n, float cells, float share) {
	vec3 q = n * cells;
	vec3 cell = floor(q);
	if (hash3(cell) > share) {
		return 0.0;
	}
	vec3 spot = vec3(hash3(cell + 3.7), hash3(cell + 8.2), hash3(cell + 5.9)) * 0.4 + 0.3;
	float away = length(fract(q) - spot);
	return smoothstep(0.30, 0.0, away) * (0.3 + 0.7 * hash3(cell + 2.2));
}

void fragment() {
	vec2 p = vec2(UV.x * aspect, UV.y);
	float grain = fwidth(p.y) * 1.3;
	vec2 drift = p + vec2(TIME * 0.0012, 0.0);
	vec2 bent = drift + 0.25 * vec2(fbm(drift * 1.6 + 3.0), fbm(drift * 1.6 + 9.0));
	float band = exp(-pow(abs((p.y - 0.62 + (p.x - 0.9) * 0.42) * 2.6), 2.0));
	float cloud = fbm(bent * 2.4 + 4.0);
	vec3 color = deep;
	color += cloud_a * pow(cloud, 2.6) * (0.35 + 1.5 * band);
	color += cloud_b * pow(fbm(bent * 1.9 + 30.0), 3.2) * (0.4 + 1.6 * band);
	color *= 1.0 - 0.55 * band * smoothstep(0.5, 0.75, fbm(bent * 4.0 + 60.0));
	color += stars(drift, 14.0, 0.45, grain * 1.5) + stars(drift + 5.0, 38.0, 0.45, grain) * 0.7 + stars(drift + 11.0, 90.0, 0.62 - 0.3 * band, grain * 0.8) * 0.45;

	// A planet under the ship, seen from its night side. The sun is just behind its upper right edge.
	vec2 middle = vec2(aspect * 0.66, 2.02);
	float radius = 1.34;
	vec2 away = (p - middle) * vec2(1.0, -1.0) / radius;
	float r = length(away);
	vec3 sun = normalize(vec3(0.80, 0.42, -0.42));
	float edge = (r - 1.0) * radius;
	vec2 dir = away / max(r, 0.0001);
	float day = smoothstep(-0.45, 1.0, dot(vec3(dir, 0.0), sun));
	if (r < 1.0) {
		vec3 n = vec3(away, sqrt(1.0 - r * r));
		float turn = TIME * 0.0035;
		vec3 m = vec3(n.x, n.y * cos(turn) - n.z * sin(turn), n.y * sin(turn) + n.z * cos(turn));
		float land = smoothstep(0.44, 0.56, fbm3(m * 2.6 + 2.0, 6));
		float rough = fbm3(m * 11.0, 5);
		float weather = smoothstep(0.50, 0.78, fbm3(m * vec3(3.0, 5.0, 3.0) + 20.0 + fbm3(m * 4.0, 3), 6));
		float lit = smoothstep(-0.10, 0.55, dot(n, sun));
		vec3 ground = mix(vec3(0.010, 0.035, 0.065), mix(vec3(0.05, 0.085, 0.075), vec3(0.13, 0.11, 0.085), rough), land);
		vec3 face = ground * (0.10 + 2.2 * lit);
		face = mix(face, vec3(0.62, 0.72, 0.80) * (0.035 + 1.0 * lit), weather * 0.75);
		float people = land * smoothstep(0.46, 0.68, fbm3(m * 7.0 + 40.0, 4));
		float seen = 1.0 - smoothstep(0.5, 1.6, fwidth(m.x + m.y) * 150.0 + fwidth(m.z) * 150.0);
		float lamps = towns(m, 90.0, 0.25 + 0.5 * people) * people * 1.3 + towns(m + 3.0, 170.0, 0.65 * people) * people * mix(0.3, 0.9, seen);
		lamps += people * people * 0.10;
		face += vec3(1.0, 0.62, 0.27) * lamps * (1.0 - lit) * (1.0 - weather * 0.8);
		float skim = pow(1.0 - n.z, 3.0);
		face += air * skim * (0.10 + 1.15 * day * day);
		// One pixel of the edge is blended, so that it does not look cut out.
		color = face;
	}
	// The air shines over the edge as well, so that no dark line is left between planet and sky.
	float rim = r < 1.0 ? exp(edge * 90.0) : 1.0;
	float above = max(edge, 0.0);
	float shell = exp(-above * 34.0) * 0.75 + exp(-above * 9.0) * 0.20;
	color += air * shell * (0.03 + 1.1 * day * day) * rim;
	color += vec3(1.0, 0.86, 0.68) * exp(-above * 60.0) * pow(day, 9.0) * 0.6 * rim;

	// Calmer behind the buttons.
	color *= mix(0.42, 1.0, smoothstep(0.0, 0.62, UV.x));
	// Breaks up the steps in dark gradients.
	color += (hash(FRAGCOORD.xy) - 0.5) / 255.0;
	COLOR = vec4(color, 1.0);
}
