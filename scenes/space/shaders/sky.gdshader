shader_type sky;
// One sky for every place: stars and nebula in space, a coloured atmosphere on the ground.

uniform vec3 sky_top : source_color = vec3(0.02, 0.03, 0.07);
uniform vec3 sky_horizon : source_color = vec3(0.1, 0.14, 0.25);
uniform vec3 nebula : source_color = vec3(0.1, 0.16, 0.32);
uniform vec3 star_color : source_color = vec3(1.0, 0.9, 0.72);
uniform vec3 star_dir = vec3(0.4, 0.35, 0.85);
uniform float air = 0.0;      // 0 in space, 1 under a thick atmosphere
uniform float stars = 1.0;
uniform float star_size = 0.035;
uniform float warp = 0.0;
uniform mat3 turn = mat3(1.0); // from view to star system directions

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
float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.03 + 11.7;
		a *= 0.5;
	}
	return v;
}
float star_layer(vec3 d, float scale, float amount) {
	vec3 p = d * scale;
	vec3 cell = floor(p);
	float h = hash(cell);
	if (h < 1.0 - amount) return 0.0;
	vec3 spot = cell + 0.5 + (vec3(hash(cell + 3.1), hash(cell + 7.7), hash(cell + 13.3)) - 0.5) * 0.5;
	float away = length(p - spot);
	return smoothstep(0.2, 0.0, away) * (0.35 + 0.65 * fract(h * 91.7));
}

void sky() {
	vec3 d = normalize(turn * EYEDIR);
	vec3 col = vec3(0.004, 0.005, 0.011);
	if (!AT_CUBEMAP_PASS || air < 0.9) {
		float cloud = fbm(d * 2.3 + 4.0);
		float band = exp(-pow(abs(d.y * 0.8 + d.x * 0.35), 2.0) * 9.0);
		col += nebula * (pow(cloud, 2.2) * 1.5 + band * pow(fbm(d * 5.0), 1.6) * 1.1);
		col += nebula.bgr * 0.35 * pow(fbm(d * 3.1 + 19.0), 3.5);
	}
	if (!AT_CUBEMAP_PASS) {
		float s = star_layer(d, 90.0, 0.06) + star_layer(d, 170.0, 0.05) * 0.7 + star_layer(d, 45.0, 0.02) * 1.4;
		col += vec3(s) * mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.88, 0.75), hash(floor(d * 45.0))) * stars * 1.5;
	}
	if (warp > 0.001) {
		// Measured from the ship, whose nose is always -Z, so the lines come from ahead whichever way it flies.
		vec3 nose = normalize(EYEDIR);
		float around = atan(nose.x, nose.y) * 30.0;
		float lane = hash(vec3(floor(around), 3.0, 9.0));
		float run = fract(lane * 7.0 + TIME * (1.5 + lane * 2.5) - nose.z * 0.9);
		float line = smoothstep(0.45, 0.0, abs(fract(around) - 0.5)) * smoothstep(0.55, 1.0, run) * step(0.35, lane);
		col = mix(col, vec3(0.03, 0.05, 0.14) + line * vec3(0.55, 0.8, 1.6) + vec3(0.6, 0.8, 1.4) * pow(max(-nose.z, 0.0), 24.0) * 1.2, warp);
	}
	float up = clamp(d.y, 0.0, 1.0);
	vec3 gas = mix(sky_horizon, sky_top, pow(up, 0.45));
	if (d.y < 0.0) gas = sky_horizon * mix(1.0, 0.55, min(1.0, -d.y * 3.0));
	col = mix(col, gas, air * mix(1.0, 0.75, up));
	float s = max(dot(d, normalize(star_dir)), 0.0);
	float disc = smoothstep(cos(star_size), cos(star_size * 0.8), s);
	col += star_color * (disc * 9.0 + pow(s, 900.0) * 2.0 + pow(s, 40.0) * 0.16) * (1.0 - warp);
	COLOR = col;
}
