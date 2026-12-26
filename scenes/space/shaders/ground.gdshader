shader_type spatial;
// The ground of a world: real soil, stones and rock faces in the colours of that world. Everything is measured from
// the place in the world, so pieces of land that meet have no seam.

uniform vec3 flat_color : source_color = vec3(0.4);
uniform vec3 steep_color : source_color = vec3(0.25);
uniform vec3 patch_color : source_color = vec3(0.5);
uniform vec3 vein_color : source_color = vec3(0.0);
uniform float vein = 0.0;
uniform float vein_part = 0.35; // how much of the level ground has cracks
uniform float vein_size = 1.0; // above 1 long cracks far apart, under 1 a fine net like roots
uniform float rough = 0.95;
uniform float low_at = -1000.0; // under this height the ground has another colour, as where no sun comes
uniform vec3 low_color : source_color = vec3(0.1);
uniform float shore_at = -1000.0; // the water line: wet below it, sand a little above
uniform float shore_wide = 1.7;
uniform float under = 0.0; // how thick grass stands on it
uniform float snow_at = 10000.0; // the height where snow stays
uniform float wooded = 0.0; // far land only: red in the points marks where trees stand
uniform vec3 wood_color : source_color = vec3(0.07, 0.12, 0.05);
uniform vec3 shore_color : source_color = vec3(0.6, 0.52, 0.38);
uniform float strata = 0.0; // layers in the rock faces
uniform float cliff = 0.78; // how upright ground may stand before rock shows
uniform float relief = 1.0; // strength of the small bumps
uniform float contrast = 1.0; // how much the soil's own pattern shows
uniform float flat_wide = 2.6; // metres one picture covers
uniform float patch_wide = 3.1;
uniform float rock_wide = 7.0;
uniform float sparkle = 0.0;
uniform float street = 0.0; // paved, wet and full of puddles
uniform float tracks = 0.0; // red in the vertex colour marks wheel tracks
uniform vec3 track_color : source_color = vec3(0.3, 0.2, 0.14);
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D flat_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D patch_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D rock_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D flat_bump : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D patch_bump : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_bump : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world_pos;
varying vec3 world_normal;
varying float worn;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	worn = COLOR.r * tracks;
}

// A picture against its own mean: 1 on average, so that the colour of the world stays what it is.
vec4 grain(sampler2D tex, vec2 uv) {
	vec4 seen = texture(tex, uv);
	vec3 mean = textureLod(tex, uv, 8.0).rgb;
	return vec4(clamp(seen.rgb / max(mean, vec3(0.02)), 0.0, 3.0), seen.a);
}

vec3 bump(sampler2D tex, vec2 uv) { // x and z of the slope, and how rough
	vec4 n = texture(tex, uv);
	return vec3(n.x * 2.0 - 1.0, 1.0 - n.y * 2.0, n.a);
}

void fragment() {
	vec2 at = world_pos.xz;
	float far = length(VERTEX);
	float close = 1.0 - smoothstep(18.0, 70.0, far);
	float middle = 1.0 - smoothstep(90.0, 420.0, far);
	vec3 n = normalize(world_normal);
	float vast = texture(noise_tex, at * 0.0021 + 0.13).r;
	float broad = texture(noise_tex, at * 0.0097).r;
	float medium = texture(noise_tex, at * 0.041 + 0.61).r;
	float fine = texture(noise_tex, at * 0.19).r;

	// Two sizes of the same picture, turned against each other, hide that it repeats.
	mat2 spin = mat2(vec2(0.819, 0.574), vec2(-0.574, 0.819));
	vec2 flat_uv = at / flat_wide;
	vec2 patch_uv = spin * at / patch_wide;
	vec4 soil = grain(flat_tex, flat_uv);
	vec4 soil_big = grain(flat_tex, spin * flat_uv * 0.23);
	vec4 bits = grain(patch_tex, patch_uv);
	vec4 bits_big = grain(patch_tex, patch_uv * 0.21);
	float body = contrast * mix(0.55, 1.0, close);
	vec3 soil_look = mix(vec3(1.0), mix(soil.rgb, vec3(1.0), 1.0 - middle), body) * mix(vec3(1.0), soil_big.rgb, 0.5 * contrast * middle);
	vec3 bits_look = mix(vec3(1.0), mix(bits.rgb, vec3(1.0), 1.0 - middle), body) * mix(vec3(1.0), bits_big.rgb, 0.5 * contrast * middle);

	// Where the second soil lies: big shapes with ragged edges, higher grains showing through first.
	float where = broad * 0.55 + medium * 0.35 + vast * 0.25 + (fine - 0.5) * 0.12 * middle;
	float ragged = mix(0.34, 0.07, close);
	float two = smoothstep(-ragged, ragged, where - 0.575 + (bits.a - soil.a) * 0.09 * close);
	vec3 col = mix(flat_color * soil_look, patch_color * bits_look, two * mix(0.6, 1.0, close));

	// Rock where it is too steep for soil to lie, seen from the side it faces.
	float lean = n.y + (medium - 0.5) * 0.16 + (fine - 0.5) * 0.10 * middle;
	float steep = smoothstep(cliff + 0.035, cliff - 0.045, lean - (soil.a - 0.5) * 0.06 * close);
	vec3 rock_look = vec3(1.0);
	vec3 rock_slope = vec3(0.0);
	float rock_rough = 0.9;
	if (steep > 0.004) {
		vec3 w = pow(abs(n), vec3(5.0));
		w /= w.x + w.y + w.z;
		vec4 a = grain(rock_tex, world_pos.zy / rock_wide);
		vec4 b = grain(rock_tex, at / rock_wide);
		vec4 c = grain(rock_tex, world_pos.xy / rock_wide);
		vec4 a2 = grain(rock_tex, world_pos.zy / rock_wide * 0.19 + 0.3);
		vec4 c2 = grain(rock_tex, world_pos.xy / rock_wide * 0.19 + 0.3);
		vec3 cracks = grain(rock_tex, world_pos.zy / rock_wide * 0.031 + 0.6).rgb * w.x + grain(rock_tex, at / rock_wide * 0.031).rgb * w.y + grain(rock_tex, world_pos.xy / rock_wide * 0.031 + 0.6).rgb * w.z;
		rock_look = a.rgb * w.x + b.rgb * w.y + c.rgb * w.z;
		rock_look = mix(vec3(1.0), rock_look, 0.35 + 0.65 * middle) * mix(vec3(1.0), a2.rgb * w.x + b.rgb * w.y + c2.rgb * w.z, 0.75) * mix(vec3(1.0), cracks * cracks, 0.65 * smoothstep(60.0, 400.0, far));
		vec3 na = bump(rock_bump, world_pos.zy / rock_wide);
		vec3 nb = bump(rock_bump, at / rock_wide);
		vec3 nc = bump(rock_bump, world_pos.xy / rock_wide);
		rock_slope = vec3(0.0, na.y, na.x) * w.x + vec3(nb.x, 0.0, nb.y) * w.y + vec3(nc.x, nc.y, 0.0) * w.z;
		// Ledges and clefts tens of metres wide, where the small bumps are too fine to see.
		float off = smoothstep(50.0, 260.0, far);
		if (off > 0.0) {
			vec3 fa = bump(rock_bump, world_pos.zy / rock_wide * 0.13 + 0.3);
			vec3 fc = bump(rock_bump, world_pos.xy / rock_wide * 0.13 + 0.3);
			vec3 ga = bump(rock_bump, world_pos.zy / rock_wide * 0.041 + 0.1);
			vec3 gc = bump(rock_bump, world_pos.xy / rock_wide * 0.041 + 0.1);
			vec3 ledge = vec3(0.0, fa.y + ga.y, fa.x + ga.x) * w.x + vec3(fc.x + gc.x, fc.y + gc.y, 0.0) * w.z;
			rock_slope = mix(rock_slope, ledge * 1.5, off);
		}
		rock_rough = na.z * w.x + nb.z * w.y + nc.z * w.z;
		float high = world_pos.y + (medium - 0.5) * 0.35 + (broad - 0.5) * 0.8 + (vast - 0.5) * 5.0;
		float bands = texture(noise_tex, vec2(high * 0.017, 0.37)).r * 0.65 + texture(noise_tex, vec2(high * 0.085, 0.71)).r * 0.35;
		bands = smoothstep(0.4, 0.6, bands);
		// Far off only the thick layers are left, or they would shimmer.
		bands = mix(bands, smoothstep(0.35, 0.65, texture(noise_tex, vec2(high * 0.006, 0.53)).r), smoothstep(150.0, 700.0, far));
		rock_look *= mix(1.0, 0.5 + bands * 0.95, strata);
	}
	vec3 rock = steep_color * rock_look;
	rock = mix(rock, mix(rock, flat_color * soil_look, 0.55), smoothstep(0.55, 0.9, n.y) * (1.0 - steep * 0.5)); // dust on the ledges
	col = mix(col, rock, steep);
	// Grass shades the soil between its blades.
	col *= mix(1.0, 0.62, under * (1.0 - steep) * (1.0 - smoothstep(30.0, 85.0, far)));
	col = mix(col, wood_color * (0.55 + medium * 0.9), wooded * COLOR.r * 0.88);
	if (snow_at < 9000.0) {
		float snow = smoothstep(snow_at, snow_at + 45.0, world_pos.y + (broad - 0.5) * 60.0 + (medium - 0.5) * 25.0) * smoothstep(0.42, 0.72, n.y + (medium - 0.5) * 0.2);
		col = mix(col, vec3(0.80, 0.85, 0.92), snow);
	}

	// Whole hillsides are drier or lusher than the next.
	float lush = smoothstep(0.40, 0.62, vast * 0.6 + broad * 0.4) * (1.0 - middle * 0.55);
	col = mix(col, mix(col, vec3(dot(col, vec3(0.45, 0.5, 0.05))) * vec3(1.18, 1.0, 0.62), 0.6), (1.0 - lush) * 0.75 * under * (1.0 - steep));

	// Weather and distance: broad light and dark, a little warmer here and cooler there.
	col *= (0.78 + vast * 0.24 + broad * 0.20) * mix(1.0, 0.82 + medium * 0.36, mix(0.35, 0.8, middle));
	col *= mix(vec3(1.05, 1.0, 0.94), vec3(0.95, 1.0, 1.06), vast);
	col = mix(low_color * (0.7 + broad * 0.7), col, smoothstep(low_at - 2.5, low_at + 1.0, world_pos.y));
	float wet = 0.0;
	float sand = 0.0;
	if (shore_at > -900.0) {
		float over = (world_pos.y - shore_at) / mix(1.0, mix(0.35, 1.7, smoothstep(0.38, 0.62, broad)), step(shore_wide, 3.0)) + (medium - 0.5) * 1.1;
		sand = (1.0 - smoothstep(0.3 * shore_wide, shore_wide, over)) * (1.0 - steep);
		// Sand is its own grain: speckled close by, in broad drifts farther off.
		float speck = (texture(noise_tex, at * 1.7).r - 0.5) * 0.34 * close + (texture(noise_tex, at * 6.3).r - 0.5) * 0.5 * (1.0 - smoothstep(5.0, 22.0, far));
		col = mix(col, shore_color * mix(vec3(1.0), soil_look, 0.25) * (0.85 + broad * 0.3 + speck), sand);
		wet = 1.0 - smoothstep(0.05, 0.55, over);
		col *= mix(1.0, 0.52, wet);
	}
	col = mix(col, track_color * soil_look, clamp(worn, 0.0, 1.0) * (1.0 - steep));

	// Cracks, in fields on level ground, thin and dark-rimmed.
	EMISSION = vec3(0.0);
	if (vein > 0.0) {
		float field = smoothstep(1.0 - vein_part - 0.16, 1.0 - vein_part + 0.12, broad * 0.5 + vast * 0.5 + 0.12) * (1.0 - steep) * smoothstep(0.86, 0.97, n.y) * mix(1.0, 0.4, smoothstep(40.0, 260.0, far));
		float d = abs(texture(noise_tex, at * 0.019 / vein_size + 0.37 + (fine - 0.5) * 0.012).r - 0.5);
		float width = max(0.008, fwidth(d) * 0.8);
		float line = smoothstep(width * 2.2, width * 0.4, d) * smoothstep(0.42, 0.66, medium + 0.08);
		col *= 1.0 - 0.6 * smoothstep(0.05, 0.0, d) * field;
		EMISSION = vein_color * field * vein * (line * (0.5 + fine) * 0.8 + exp(-d * 60.0) * 0.07);
	}
	float pool = 0.0;
	float joint = 0.0;
	if (street > 0.0) {
		vec2 slab = at / 2.4;
		slab.x += 0.5 * mod(floor(slab.y), 2.0);
		vec2 gap = (0.5 - abs(fract(slab) - 0.5)) * 2.4;
		float soft = max(fwidth(at.x) + fwidth(at.y), 0.004);
		joint = (1.0 - smoothstep(0.02, 0.02 + soft, min(gap.x, gap.y))) * clamp(0.05 / soft, 0.0, 1.0) * street * (1.0 - steep);
		vec2 which = floor(slab);
		float own = fract(sin(dot(which, vec2(41.3, 289.1))) * 43758.5);
		col = mix(col, flat_color * mix(0.75, 1.15, own) * mix(vec3(1.0), soil_look, 0.35), street * (1.0 - steep));
		col *= 1.0 - joint * 0.6;
		pool = smoothstep(0.47, 0.56, broad * 0.35 + medium * 0.65 - joint * 0.02 + (own - 0.5) * 0.05) * street * smoothstep(0.985, 0.998, n.y);
		col *= mix(1.0, 0.5, pool);
	}
	ALBEDO = col;

	vec3 nf = bump(flat_bump, flat_uv);
	vec3 np = bump(patch_bump, patch_uv);
	np.xy = np.xy * spin;
	vec3 soft = mix(vec3(nf.x, 0.0, nf.y), vec3(np.x, 0.0, np.y), two);
	vec3 slope = mix(soft * 0.8 * close, rock_slope * mix(0.9, 1.1, middle), steep) * relief;
	vec3 small = texture(detail_normal, at * 0.021).rgb * 2.0 - 1.0; // hollows a few metres wide
	slope += vec3(small.x, 0.0, small.y) * 0.22 * middle * relief * (1.0 - steep);
	// Ripples that the wind left in dry sand.
	if (sand > 0.01) {
		vec2 wind = vec2(0.83, 0.56);
		float phase = dot(at, wind) * 15.0 + (medium - 0.5) * 26.0 + (fine - 0.5) * 7.0;
		float seen = (1.0 - smoothstep(0.5, 1.6, fwidth(phase))) * smoothstep(0.42, 0.6, broad * 0.5 + medium * 0.5) * (1.0 - wet) * sand;
		slope += vec3(wind.x, 0.0, wind.y) * cos(phase) * 0.17 * seen;
	}
	// Ridges and gullies on far mountains, which have too few points to show them.
	float away = smoothstep(180.0, 700.0, far);
	if (away > 0.0) {
		vec3 big = texture(detail_normal, at * 0.0016 + 0.2).rgb * 2.0 - 1.0;
		vec3 next = texture(detail_normal, spin * at * 0.0053).rgb * 2.0 - 1.0;
		slope += vec3(big.x + next.x * 0.7, 0.0, big.y + next.y * 0.7) * away * 1.1;
	}
	slope *= mix(1.0, 0.22, street * (1.0 - steep)) * (1.0 - pool);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + slope), 0.0)).xyz);
	float dull = mix(mix(nf.z, np.z, two), rock_rough, steep);
	ROUGHNESS = clamp(mix(rough, rough * (0.75 + dull * 0.35), close) * mix(1.0, 0.35, wet), 0.08, 1.0);
	SPECULAR = mix(0.22, 0.5, wet);
	ROUGHNESS = mix(mix(ROUGHNESS, 0.38, street * (1.0 - steep)), 0.06, pool);
	SPECULAR = mix(SPECULAR, 0.6, street);
	AO = mix(1.0, 0.65 + 0.35 * mix(soil.a, bits.a, two), close * contrast);
	AO_LIGHT_AFFECT = 0.25;
	if (sparkle > 0.0) { // snow
		vec3 eye = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
		float s = texture(noise_tex, at * 3.1 + eye.xz * 0.35).r;
		ROUGHNESS = mix(ROUGHNESS, 0.25, smoothstep(0.74, 0.86, s) * close * sparkle);
	}
}
