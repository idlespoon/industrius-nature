shader_type canvas_item;
// Stars, a nebula and a planet's lit edge, for the start menu. Drawn once per pixel, no textures.

uniform float aspect = 1.78;
uniform vec3 deep : source_color = vec3(0.008, 0.014, 0.03);
uniform vec3 cloud_a : source_color = vec3(0.05, 0.20, 0.27);
uniform vec3 cloud_b : source_color = vec3(0.20, 0.10, 0.06);
uniform vec3 air : source_color = vec3(0.30, 0.80, 1.0);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float sum = 0.0;
	float size = 0.5;
	for (int i = 0; i < 5; i++) {
		sum += noise(p) * size;
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.03 + 17.0;
		size *= 0.5;
	}
	return sum;
}

float stars(vec2 p, float cells, float rare) {
	vec2 cell = floor(p * cells);
	float pick = hash(cell);
	if (pick < rare) {
		return 0.0;
	}
	vec2 spot = vec2(hash(cell + 3.1), hash(cell + 7.7)) * 0.7 + 0.15;
	float away = length(fract(p * cells) - spot);
	float twinkle = 0.7 + 0.3 * sin(TIME * (0.6 + pick * 2.0) + pick * 90.0);
	return smoothstep(0.09, 0.0, away) * twinkle * hash(cell + 1.3);
}

void fragment() {
	vec2 p = vec2(UV.x * aspect, UV.y);
	vec2 drift = p + vec2(TIME * 0.0015, 0.0);
	float cloud = fbm(drift * 2.2 + 4.0);
	vec3 color = deep;
	color += cloud_a * pow(cloud, 2.2) * 1.1;
	color += cloud_b * pow(fbm(drift * 1.7 + 30.0), 3.0) * 1.4;
	color += vec3(0.85, 0.93, 1.0) * (stars(drift, 26.0, 0.72) + stars(drift + 5.0, 52.0, 0.80) * 0.6);
	// A planet fills the lower edge of the screen, lit from the right.
	vec2 middle = vec2(aspect * 0.60, 2.32);
	float radius = 1.55;
	vec2 away = p - middle;
	float d = length(away) - radius;
	vec2 dir = normalize(away);
	float lit = clamp(dir.x * 0.8 + 0.55, 0.0, 1.0);
	if (d < 0.0) {
		float land = fbm(vec2(atan(dir.x, -dir.y) * 9.0 + TIME * 0.004, d * 14.0));
		float cities = step(0.86, hash(floor(vec2(atan(dir.x, -dir.y) * 260.0, d * 170.0)))) * smoothstep(0.52, 0.66, land);
		vec3 ground = mix(vec3(0.008, 0.02, 0.035), vec3(0.03, 0.08, 0.10), land);
		color = ground * (0.35 + lit) + vec3(1.0, 0.66, 0.28) * cities * (1.0 - lit) * 0.7;
		color += air * exp(d * 16.0) * 0.55 * lit;
	} else {
		color += air * exp(-d * 26.0) * 0.85 * lit;
	}
	COLOR = vec4(color, 1.0);
}
