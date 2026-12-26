shader_type spatial;

// A coverall: woven cloth with folds, a belt, a zip, pockets, padded knees and elbows, and gloves. UV and UV2.x hold the
// place on the body in its rest pose, in metres. UV2.y is the glove.
uniform vec3 cloth : source_color = vec3(0.2, 0.22, 0.26);
uniform vec3 trim : source_color = vec3(0.6, 0.35, 0.1);
uniform vec4 tall = vec4(0.95, 0.54, 1.3, 1.5); // pelvis, knee, chest, neck
uniform vec4 wide = vec4(0.18, 0.45, 0.7, 0.09); // shoulder, elbow, hand, middle of the thigh
uniform vec2 deep = vec2(-0.05, -0.03); // how far back elbow and knee lie
uniform vec2 neck = vec2(1000.0, 0.0); // height and depth at the neck: above a slanted line there the cloth ends

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float box(vec2 p, vec2 half_size, float round) {
	vec2 d = abs(p) - half_size + round;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - round;
}

float inside(float d) {
	float aa = clamp(fwidth(d), 0.0003, 0.02); // a pattern that ends at once would draw a line there
	return 1.0 - smoothstep(-aa, aa, d);
}

float seam(float d, float w) {
	return inside(abs(d) - w);
}

void fragment() {
	if (UV.y + (UV2.x - neck.y) * 0.5 > neck.x && abs(UV.x) < 0.13) {
		discard;
	}
	vec3 at = vec3(UV, UV2.x);
	float x = abs(at.x);
	float side = sign(at.x);
	float glove = smoothstep(wide.z - 0.012, wide.z - 0.008, x);
	float up = step(tall.z - 0.12, at.y); // hips can be as wide as shoulders
	float arm = smoothstep(wide.x + 0.02, wide.x + 0.05, x) * up;
	float belt_y = tall.x + 0.035;
	float leg = (1.0 - arm) * step(at.y, belt_y);
	// Folds gather where the body bends. They run around the limb, never quite straight.
	float round_it = noise(at * vec3(9.0, 9.0, 11.0) + 3.0);
	float knee = exp(-pow(abs((at.y - tall.y) / 0.085), 2.0)) * leg * smoothstep(0.03, -0.05, at.z);
	float shin = exp(-pow(abs((at.y - tall.y + 0.2) / 0.07), 2.0)) * leg;
	float hip = exp(-pow(abs((at.y - tall.x + 0.09) / 0.05), 2.0)) * leg;
	float elbow = exp(-pow(abs((x - wide.y) / 0.07), 2.0)) * arm;
	float wrist = exp(-pow(abs((x - wide.z + 0.07) / 0.04), 2.0)) * arm;
	float waist = exp(-pow(abs((at.y - belt_y - 0.055) / 0.045), 2.0)) * (1.0 - arm);
	float pit = exp(-pow(abs((x - wide.x) / 0.05), 2.0)) * (1.0 - glove) * 0.7 * up;
	float much = clamp(knee + shin * 0.75 + hip * 0.7 + elbow + wrist * 0.8 + waist * 0.9 + pit, 0.0, 1.0);
	float bend = round_it * 21.0;
	float wave = mix(sin(at.y * 118.0 + bend), sin(x * 118.0 + bend), step(0.5, arm)) * 0.5 + 0.5;
	much *= smoothstep(0.32, 0.62, noise(at * vec3(8.0, 13.0, 8.0) + 11.0));
	float height = (pow(wave, 1.6) * 0.0058 * much + noise(at * 26.0) * 0.0034 * (0.4 + much)) * (1.0 - glove);
	// Pockets: two on the chest, two on the thighs. Pads on knees and elbows.
	float chest = box(vec2(x - 0.075, at.y - tall.z + 0.005), vec2(0.042, 0.05), 0.008) + step(at.z, 0.0);
	float flap = box(vec2(x - 0.075, at.y - tall.z - 0.036), vec2(0.045, 0.016), 0.005) + step(at.z, 0.0);
	float cargo = box(vec2(at.z + 0.0, at.y - tall.y - 0.19), vec2(0.062, 0.075), 0.01) + step(x, wide.w + 0.012) + arm;
	float lid = box(vec2(at.z + 0.0, at.y - tall.y - 0.25), vec2(0.066, 0.02), 0.006) + step(x, wide.w + 0.012) + arm;
	float pad = box(vec2(x - wide.w, at.y - tall.y - 0.005), vec2(0.05, 0.075), 0.03) + step(at.z, deep.y + 0.015) + arm;
	float patch_d = box(vec2(x - wide.y, at.y - tall.w + 0.05), vec2(0.06, 0.09), 0.03) + step(deep.x - 0.004, at.z) + (1.0 - arm);
	float raised = max(max(inside(chest), inside(cargo)), inside(pad) * 0.8);
	float lids = max(inside(flap), inside(lid));
	float belt = (1.0 - arm) * inside(abs(at.y - belt_y) - 0.021);
	height += raised * 0.002 + lids * 0.0024 + belt * 0.004;
	// Ribs across the pads.
	height += inside(pad) * 0.0008 * smoothstep(0.2, 0.6, abs(fract(at.y * 62.0) - 0.5) * 2.0);
	float zip = seam(at.x, 0.0035) * step(0.0, at.z) * step(belt_y, at.y);
	float placket = inside(x - 0.014) * step(0.0, at.z) * step(belt_y, at.y);
	height += placket * 0.0016;
	float yoke = seam(at.y - tall.z - 0.085, 0.0011) * (1.0 - arm);
	float sleeve = seam(x - wide.x - 0.015, 0.0012) * up;
	float outer = seam(at.z + 0.012, 0.0011) * max(leg, 0.0) * step(wide.w, x);
	float lines = max(max(yoke, sleeve), outer);
	height -= lines * 0.0012;
	float weave = sin((at.x + at.y) * 2600.0) * sin((at.y - at.x + at.z) * 2600.0);
	float far = smoothstep(0.0003, 0.0012, fwidth(at.y) + fwidth(at.x) + fwidth(at.z));
	// A border of stitches around each pocket.
	float rim = max(max(seam(chest + 0.004, 0.0007), seam(cargo + 0.004, 0.0007)), max(seam(flap + 0.003, 0.0006), seam(lid + 0.003, 0.0006))) * step(0.4, fract((at.x + at.y + at.z) * 170.0));

	float dirt = noise(at * 5.0) * 0.6 + noise(at * 17.0) * 0.4;
	vec3 color = cloth * (0.86 + 0.26 * dirt) * (1.0 + 0.1 * weave * (1.0 - far));
	color *= mix(1.0, 0.72 + 0.4 * wave, much * 0.55);
	color = mix(color, color * 0.82, max(raised, lids));
	vec3 tough = mix(trim, cloth, 0.25) * 0.8;
	color = mix(color, tough * (0.8 + 0.3 * dirt), max(inside(pad), inside(patch_d)));
	color = mix(color, trim * (0.85 + 0.2 * dirt), max(smoothstep(tall.w - 0.026, tall.w - 0.024, at.y) * inside(x - wide.x - 0.015), placket * 0.75));
	color = mix(color, color * 0.4, max(lines, max(seam(chest, 0.0012), max(seam(cargo, 0.0012), max(seam(flap, 0.0012), seam(lid, 0.0012))))));
	color = mix(color, color * 1.9 + 0.03, rim * (1.0 - far));
	float rough = 0.92;
	float metal = 0.0;
	color = mix(color, vec3(0.42, 0.4, 0.36), zip);
	metal = mix(metal, 0.8, zip);
	rough = mix(rough, 0.4, zip);
	vec3 strap = vec3(0.07, 0.055, 0.045) * (0.8 + 0.5 * dirt);
	color = mix(color, strap, belt);
	rough = mix(rough, 0.55, belt);
	float plate = box(vec2(at.x, at.y - belt_y), vec2(0.026, 0.018), 0.005) + step(at.z, 0.0);
	float buckle = inside(plate) * (1.0 - 0.8 * inside(plate + 0.007));
	color = mix(color, vec3(0.45, 0.43, 0.38), buckle);
	metal = mix(metal, 0.85, buckle);
	rough = mix(rough, 0.35, buckle);
	color = mix(color, strap * 1.25, glove);
	rough = mix(rough, 0.68, glove);
	float hem = seam(x - wide.z + 0.022, 0.012) * arm;
	color = mix(color, trim * 0.8, hem);

	// The bumps bend the light: the slope of the height as it is seen on the screen.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 slope = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	// At the border of a piece the neighbouring pixels are made up, and the slope would be far too steep.
	slope /= max(abs(det), 1e-12);
	slope *= min(1.0, 0.3 / max(length(slope), 1e-6));
	NORMAL = normalize(NORMAL - slope * (1.0 - 0.6 * far));
	ALBEDO = color;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
}
