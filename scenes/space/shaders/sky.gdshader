shader_type sky;
render_mode use_half_res_pass;
// One sky for every place: stars, dust and nebula in space, a coloured atmosphere with real cloud layers on the ground.
// scenes/look/look.gd sets what day and night do not.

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

uniform float cover = 0.0;       // how much of the sky the clouds fill, 0 to 1
uniform vec3 cloud_tint : source_color = vec3(1.0);
uniform float wispy = 0.0;       // 0 heaps of cloud, 1 torn streaks
uniform float veils = 0.4;       // thin ice cloud far above the rest
uniform float aurora = 0.0;
uniform vec3 aurora_color : source_color = vec3(0.15, 0.9, 0.55);
uniform vec3 land : source_color = vec3(0.2, 0.2, 0.18); // the ground that light bounces off
uniform float glare = 1.0;       // dust and damp around the sun
uniform float storm = 0.0;
uniform sampler2D weather_tex : repeat_enable, filter_linear_mipmap;
uniform sampler3D puff_tex : repeat_enable, filter_linear_mipmap;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// Between the stars: torn gas on the walls of a tunnel, and light that runs past in threads. Everything is measured
// along the tunnel, so it rushes by at the edge of the picture and hardly moves ahead.
vec3 tunnel(vec3 nose) {
	float side = max(length(nose.xy), 0.002);
	float depth = -nose.z / side; // in widths of the tunnel
	float around = atan(nose.x, nose.y) / 6.2831853 + 0.5;
	float open = smoothstep(0.03, 0.4, side); // too fine to draw right ahead
	float slow = TIME * 0.55;
	float twist = around + depth * 0.035;
	float bend = textureLod(weather_tex, vec2(twist * 2.0, depth * 0.05 + slow * 0.32), 1.0).g;
	float gas = textureLod(weather_tex, vec2(twist * 3.0 + bend * 0.12, depth * 0.11 + slow + bend * 0.2), 0.0).r;
	float veil = textureLod(weather_tex, vec2(twist * 5.0 - bend * 0.1, depth * 0.2 + slow * 1.7), 0.0).g;
	float thick = smoothstep(0.3, 0.8, gas * 0.65 + veil * 0.45);
	vec3 col = mix(vec3(0.004, 0.008, 0.03), mix(vec3(0.02, 0.1, 0.34), vec3(0.16, 0.06, 0.36), smoothstep(0.35, 0.65, bend)), thick * open) * 0.62;
	col += vec3(0.1, 0.42, 0.8) * pow(thick, 4.0) * open * 0.3;
	for (int i = 0; i < 3; i++) {
		float many = 46.0 + float(i) * 37.0;
		float at = around * many;
		float lane = hash(vec3(floor(at), 3.0 + float(i) * 5.0, 9.0));
		float run = fract(lane * 7.0 + depth * (0.16 + 0.1 * lane) + TIME * (1.1 + lane * 1.3));
		float thin = clamp(0.055 / side, 0.06, 0.5); // the same width near and far
		float line = smoothstep(thin, 0.0, abs(fract(at) - 0.5)) * smoothstep(0.0, 0.5, run) * smoothstep(1.0, 0.72, run);
		line *= step(0.45, lane) * smoothstep(0.05, 0.3, side) * (0.35 + 0.65 * fract(lane * 13.0));
		col += line * mix(vec3(0.35, 0.75, 1.5), vec3(1.1, 1.0, 1.5), fract(lane * 5.0)) * 1.3;
	}
	float ahead = max(-nose.z, 0.0);
	return col + (vec3(0.25, 0.5, 1.1) * exp(-side * 5.5) + vec3(1.0, 1.1, 1.4) * exp(-side * 26.0) * 1.6) * smoothstep(0.0, 0.3, ahead);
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
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + 11.7;
		a *= 0.5;
	}
	return v;
}

// Stars are points: each is as wide as a pixel and a bit, whatever the lens, so they neither swell nor flicker.
vec3 star_layer(vec3 d, float scale, float amount, float px, float power) {
	vec3 p = d * scale;
	vec3 cell = floor(p);
	float h = hash(cell);
	if (h < 1.0 - amount) return vec3(0.0);
	vec3 spot = normalize(cell + 0.5 + (vec3(hash(cell + 3.1), hash(cell + 7.7), hash(cell + 13.3)) - 0.5) * 0.7);
	float k = fract(h * 91.7);
	float bright = pow(k, power);
	float wide = px * (0.75 + 0.75 * bright);
	float away = length(d - spot);
	float warm = fract(h * 517.3);
	vec3 tint = mix(vec3(1.0, 0.72, 0.5), mix(vec3(1.0, 0.96, 0.9), vec3(0.62, 0.76, 1.0), smoothstep(0.35, 1.0, warm)), smoothstep(0.0, 0.35, warm));
	return tint * exp(-away * away / (wide * wide)) * (0.06 + 1.9 * bright);
}

float square(float x) {
	return x * x;
}

vec3 space_glow(vec3 d) {
	vec3 axis = normalize(vec3(0.35, 0.8, 0.15));
	float off = dot(d, axis);
	float rough = fbm(d * 3.0 + 4.0);
	float band = exp(-square(off * 2.6 + (rough - 0.5) * 0.7) * 3.2);
	float dust = smoothstep(0.42, 0.68, fbm(d * 6.5 + 31.0)) * exp(-square(off * 5.0 + (rough - 0.5) * 0.9));
	vec3 glow = mix(vec3(0.16, 0.13, 0.12), nebula * 1.2 + 0.04, 0.55) * band * (0.25 + rough) * (1.0 - dust * 0.85) * 0.42;
	float cloud = smoothstep(0.5, 0.95, fbm(d * 1.9 + 9.0) + 0.15 * rough);
	glow += nebula * cloud * cloud * 0.85 * (0.35 + 1.1 * pow(fbm(d * 7.0 + 2.0), 1.7));
	glow += nebula.brg * 0.28 * pow(fbm(d * 3.1 + 19.0), 4.0);
	return glow;
}

float bright_of(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

// The colour of clear air in a direction. to_sun runs from -1 to 1.
vec3 gas_at(vec3 d, float to_sun) {
	float up = clamp(d.y, 0.0, 1.0);
	float thick = exp(-up * 5.5);
	vec3 gas = mix(sky_top, sky_horizon, pow(thick, 1.15));
	gas = mix(gas, sky_top * 0.72, smoothstep(0.3, 1.0, up) * 0.6);
	float near = max(to_sun, 0.0);
	float low = 1.0 - smoothstep(0.0, 0.55, star_dir.y);
	vec3 warm = star_color * (0.35 + bright_of(sky_horizon));
	gas += warm * glare * (pow(near, 5.0) * 0.10 + pow(near, 28.0) * 0.18 + pow(near, 180.0) * 0.45) * mix(0.55, 1.15, thick + low * 0.4);
	gas *= mix(0.88, 1.0, smoothstep(-0.8, 0.4, to_sun));
	return gas;
}

// --- clouds ---------------------------------------------------------------------------------------

const float LOW_EDGE = 900.0;
const float HIGH_EDGE = 2300.0;
const float GLOBE = 160000.0;

float shell(vec3 d, float high) { // how far along the view a height is reached over a curved world
	float b = GLOBE * d.y;
	return -b + sqrt(b * b + 2.0 * GLOBE * high + high * high);
}

float cloud_at(vec3 p, float tall, bool fine) {
	vec2 drift = vec2(TIME * 6.0, TIME * 2.5);
	vec2 w = textureLod(weather_tex, (p.xz + drift) / vec2(21000.0, mix(21000.0, 7000.0, wispy)), 0.0).rg;
	float want = cover + storm * 0.6;
	float mass = clamp((w.r - (0.86 - want * 0.72)) * 3.4, 0.0, 1.0);
	if (mass <= 0.0) return 0.0;
	float roof = mix(0.35, 1.0, mass);
	float form = smoothstep(0.0, 0.10, tall) * smoothstep(roof, roof * 0.35, tall);
	float body = mass * form;
	vec3 q = (p + vec3(drift.x * 1.2, 0.0, drift.y * 1.2)) / mix(vec3(2600.0), vec3(5200.0, 1500.0, 1700.0), wispy);
	float puff = textureLod(puff_tex, q, 0.0).r;
	if (fine) puff = mix(puff, textureLod(puff_tex, q * 3.7 + 0.31, 0.0).r, 0.34);
	return clamp(body - (1.0 - puff) * mix(0.72, 0.42, body), 0.0, 1.0) * mix(3.2, 1.2, wispy);
}

vec4 clouds(vec3 d, vec2 at) {
	if (d.y < 0.012 || cover + storm <= 0.01) return vec4(0.0);
	float from = shell(d, LOW_EDGE);
	float to = min(shell(d, HIGH_EDGE), from + 7000.0);
	const int STEPS = 100;
	// Large steps through clear air, small ones inside a cloud.
	float small = clamp((to - from) / 110.0, 16.0, 70.0);
	float large = small * 2.2;
	float dither = fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715))));
	vec3 sun = normalize(star_dir + vec3(0.0, 0.04, 0.0));
	float mu = dot(d, sun);
	float phase = mix(0.85, 0.85 + 1.6 * pow(max(mu, 0.0), 10.0), 0.6) ;
	float day = bright_of(sky_horizon);
	vec3 lit = star_color * cloud_tint * (0.2 + day * 3.0) * (1.0 - storm * 0.72);
	vec3 above = mix(sky_top, sky_horizon, 0.45) * cloud_tint * (0.95 - storm * 0.45);
	vec3 below = mix(sky_horizon * 0.42, land * day, 0.35) * cloud_tint * (1.0 - storm * 0.35);
	vec3 seen = vec3(0.0);
	float through = 1.0;
	float mean = 0.0;
	float weight = 0.0;
	float t = from + dither * small;
	bool inside = false;
	int clear = 0;
	for (int i = 0; i < STEPS && t < to; i++) {
		vec3 p = d * t;
		float high = length(p + vec3(0.0, GLOBE, 0.0)) - GLOBE;
		float tall = (high - LOW_EDGE) / (HIGH_EDGE - LOW_EDGE);
		if (!inside) {
			if (cloud_at(p, tall, false) > 0.0) {
				inside = true;
				clear = 0;
				t = max(from + dither * small, t - large + small);
			} else {
				t += large;
			}
			continue;
		}
		float stride = small;
		t += small;
		float thick = cloud_at(p, tall, true);
		if (thick <= 0.003) {
			clear++;
			if (clear > 6) inside = false;
			continue;
		}
		clear = 0;
		float shade = 0.0;
		float reach = 90.0;
		vec3 s = p;
		for (int j = 0; j < 4; j++) {
			s += sun * reach;
			float up = (length(s + vec3(0.0, GLOBE, 0.0)) - GLOBE - LOW_EDGE) / (HIGH_EDGE - LOW_EDGE);
			shade += cloud_at(s, up, false) * reach;
			reach *= 1.75;
		}
		float beam = exp(-shade * 0.0042) * 0.72 + exp(-shade * 0.0009) * 0.28;
		float powder = 1.0 - 0.55 * exp(-thick * 3.0);
		vec3 glow = lit * beam * phase * powder + mix(below, above, clamp(tall * 1.5, 0.0, 1.0)) * 0.72;
		float gone = 1.0 - exp(-thick * stride * 0.0052);
		seen += glow * gone * through;
		mean += t * gone * through;
		weight += gone * through;
		through *= 1.0 - gone;
		if (through < 0.02) break;
	}
	float full = 1.0 - through;
	if (full < 0.003) return vec4(0.0);
	// Distance drains a cloud into the air in front of it.
	float haze = exp(-mean / max(weight, 0.001) / 26000.0) * smoothstep(0.02, 0.13, d.y);
	return vec4(seen, full) * haze;
}

vec3 curtain(vec3 d) {
	if (d.y < 0.05) return vec3(0.0);
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 14; i++) {
		float high = 1.0 + float(i) * 0.055;
		vec2 p = d.xz / (d.y + 0.12) * high;
		float fold = texture(weather_tex, p * 0.045 + vec2(TIME * 0.0011, 0.0)).r;
		float ray = texture(weather_tex, vec2(p.x * 0.35 + fold * 1.6 + TIME * 0.002, p.y * 0.02)).g;
		float edge = exp(-square((fold - 0.5) * 17.0));
		float k = float(i) / 14.0;
		sum += mix(aurora_color, aurora_color.brg * vec3(1.0, 0.45, 1.0), k * k) * edge * (0.35 + ray) * exp(-k * 2.2);
	}
	return sum * 0.17 * smoothstep(0.05, 0.3, d.y);
}

void sky() {
	vec3 d = normalize(turn * EYEDIR);
	if (AT_HALF_RES_PASS) {
		vec4 c = air > 0.05 && !AT_CUBEMAP_PASS ? clouds(d, FRAGCOORD.xy) : vec4(0.0);
		COLOR = c.rgb;
		ALPHA = c.a;
	} else {
		vec3 sun = normalize(star_dir);
		float s = dot(d, sun);
		float px = max(length(dFdx(EYEDIR)) + length(dFdy(EYEDIR)), 0.0002) * 0.5;
		vec3 col = vec3(0.0022, 0.0026, 0.0042);
		if (air < 0.97 || stars > 0.02) {
			vec3 far = space_glow(d);
			if (!AT_CUBEMAP_PASS) {
				far += (star_layer(d, 24.0, 0.045, px, 6.0) * 2.4 + star_layer(d, 70.0, 0.045, px, 14.0) * 1.3 + star_layer(d, 160.0, 0.06, px, 6.0) * 0.3);
			}
			col += far * stars * (1.0 - 0.85 * air * smoothstep(0.02, 0.35, bright_of(sky_horizon)));
		}
		// Measured from the ship, whose nose is always -Z, so the tunnel comes from ahead whichever way it flies.
		if (warp > 0.001) col = mix(col, tunnel(normalize(EYEDIR)), warp);
		float up = clamp(d.y, 0.0, 1.0);
		if (aurora > 0.0 && !AT_CUBEMAP_PASS) col += curtain(d) * aurora;
		float through = 1.0;
		if (air > 0.001) {
			vec3 gas = gas_at(d, s);
			float night = smoothstep(0.25, 0.02, bright_of(sky_horizon));
			col = mix(col * (1.0 - 0.55 * air), gas, air * mix(1.0, mix(0.96, 0.45, night), smoothstep(0.0, 0.5, up)));
			if (AT_CUBEMAP_PASS) {
				float grey = clamp((cover - 0.25) * 1.2 + storm, 0.0, 0.85) * smoothstep(0.0, 0.25, d.y);
				col = mix(col, vec3(bright_of(sky_horizon)) * mix(cloud_tint, vec3(1.0), 0.4) * (0.8 - storm * 0.45), grey * air);
			} else if (d.y > 0.0) {
				if (veils > 0.0) { // ice cloud
					vec2 p = d.xz / (d.y + 0.16);
					float a = texture(weather_tex, p * vec2(0.021, 0.06) + TIME * 0.00006).g;
					float b = texture(weather_tex, p * vec2(0.11, 0.33) + a * 0.25 + 0.4).r;
					float thin = smoothstep(0.42, 0.85, a * 0.62 + b * 0.42) * veils * smoothstep(0.03, 0.3, d.y) * (1.0 - storm);
					col = mix(col, star_color * cloud_tint * (0.12 + bright_of(sky_horizon) * 1.05), thin * 0.5 * air);
				}
				vec4 c = HALF_RES_COLOR * air;
				col = col * (1.0 - c.a) + c.rgb;
				through = 1.0 - smoothstep(0.0, 0.85, c.a);
			}
			if (d.y < 0.0) {
				float down = clamp(-d.y * 4.0, 0.0, 1.0);
				col = mix(gas, mix(sky_horizon * 0.35, land * (0.12 + bright_of(sky_horizon) * 1.2), 0.75), down * air);
			}
		}
		float edge = max(star_size, px);
		float away = acos(clamp(s, -1.0, 1.0));
		float disc = smoothstep(edge + px, edge - px, away) * smoothstep(-0.03, 0.01, d.y + (1.0 - air));
		float limb = sqrt(max(0.0, 1.0 - pow(min(away / edge, 1.0), 2.0)));
		float halo = exp(-away / max(star_size, 0.004) * 1.1) * 0.9 + exp(-away * 13.0) * 0.09;
		vec3 blaze = star_color * (disc * mix(5.0, 14.0, limb) + halo * mix(1.0, 0.5, air)) * (1.0 - warp);
		if (AT_CUBEMAP_PASS) blaze = min(blaze, vec3(2.0));
		col += blaze * through;
		COLOR = col;
	}
}
