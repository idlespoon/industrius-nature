shader_type spatial;

// Leather, a rubber sole with treads, straps and a padded cuff. COLOR.r names the part, UV2 is the place seen from
// above in metres, UV the way around and the height.
uniform vec3 leather : source_color = vec3(0.16, 0.1, 0.07);
uniform vec3 cap : source_color = vec3(0.12, 0.08, 0.05);
uniform float cap_metal = 0.0;
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_power = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float line(float d, float w) {
	float aa = max(fwidth(d), 0.0002);
	return 1.0 - smoothstep(w - aa, w + aa, abs(d));
}

void fragment() {
	float part = COLOR.r;
	vec2 at = UV2;
	float h = UV.y;
	float sole = 1.0 - smoothstep(0.1, 0.15, part);
	float welt = smoothstep(0.1, 0.15, part) * (1.0 - smoothstep(0.35, 0.4, part));
	float strap = smoothstep(0.6, 0.66, part) * (1.0 - smoothstep(0.84, 0.9, part));
	float cuff = smoothstep(0.86, 0.92, part);
	float grain = noise(vec2(UV.x * 260.0, (h + at.y) * 700.0));
	float worn = noise(vec2(UV.x * 14.0, (h + at.y) * 34.0));
	vec3 color = leather * (0.82 + 0.22 * grain) * (0.85 + 0.35 * worn);
	float rough = 0.62 + 0.18 * grain - 0.12 * worn;
	float metal = 0.0;
	// The toe cap, with a row of stitches behind it.
	float edge = at.y - 0.158 + at.x * at.x * 6.0;
	float aa = max(fwidth(edge), 0.0004);
	float on_cap = smoothstep(-aa, aa, edge) * (1.0 - sole) * (1.0 - strap) * (1.0 - cuff);
	color = mix(color, cap * (0.9 + 0.15 * worn), on_cap);
	metal = mix(metal, cap_metal, on_cap);
	rough = mix(rough, mix(0.5, 0.38, cap_metal * 2.0), on_cap);
	color *= 1.0 - 0.55 * line(edge, 0.0012) * (1.0 - sole);
	float stitch = line(edge + 0.005, 0.0007) * step(0.45, fract(at.x * 190.0));
	// The seam up the back and along the sides.
	float back = line(UV.x - 0.75, 0.004) * step(0.03, h);
	color *= 1.0 - 0.45 * back * (1.0 - sole);
	color = mix(color, leather * 2.4 + 0.05, stitch * (1.0 - sole) * 0.7);
	// Straps are darker and smoother, with a buckle on the outside.
	color = mix(color, leather * 0.5, strap);
	rough = mix(rough, 0.5, strap);
	float off = abs(fract(UV.x + 0.5) - 0.5);
	float frame = smoothstep(0.010, 0.012, off);
	float inside = smoothstep(0.66, 0.75, part);
	float buckle = strap * (1.0 - smoothstep(0.018, 0.020, off)) * (1.0 - (1.0 - frame) * inside * 0.85);
	color = mix(color, vec3(0.34, 0.32, 0.29), buckle);
	metal = mix(metal, 0.85, buckle);
	rough = mix(rough, 0.35, buckle);
	color = mix(color, leather * 0.62 * (0.85 + 0.3 * grain), cuff);
	rough = mix(rough, 0.95, cuff);
	// Rubber with treads.
	float lug = smoothstep(0.35, 0.45, abs(fract(UV.x * 30.0) - 0.5) * 2.0);
	vec3 rubber = vec3(0.035, 0.034, 0.033) * (0.8 + 0.4 * grain) * mix(0.45, 1.0, mix(lug, 1.0, smoothstep(0.012, 0.016, h)));
	color = mix(color, rubber, sole);
	color = mix(color, vec3(0.06, 0.055, 0.05), welt);
	rough = mix(rough, 0.9, max(sole, welt));
	metal *= 1.0 - max(sole, welt);
	ALBEDO = color;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
	EMISSION = glow * glow_power * welt;
}
