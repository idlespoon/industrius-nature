shader_type spatial;
// The skin of a station, in metres: plates of slightly different shades, seams, and rows of lit windows. Far away
// the windows melt into an even glow, so that nothing flickers.
uniform vec3 paint : source_color = vec3(0.42, 0.45, 0.5);
uniform float windows = 0.0; // how many of them are lit, 0 to 1
uniform bool cells = false; // dark blue solar cells instead of plates
varying float far;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float seam(vec2 at, vec2 size, float wide) {
	vec2 edge = min(fract(at / size), 1.0 - fract(at / size)) * size;
	vec2 blur = fwidth(at) + 0.001;
	vec2 line = 1.0 - smoothstep(vec2(wide), vec2(wide) + blur, edge);
	return max(line.x, line.y) * clamp(1.0 - max(blur.x, blur.y) / (wide * 14.0), 0.0, 1.0);
}

void fragment() {
	vec2 at = UV;
	float grain = max(fwidth(at).x, fwidth(at).y);
	if (cells) {
		ALBEDO = mix(vec3(0.012, 0.022, 0.07), vec3(0.28, 0.3, 0.34), seam(at, vec2(3.0, 2.2), 0.09));
		METALLIC = 0.6;
		ROUGHNESS = 0.24;
	} else {
		vec2 big = vec2(9.0, 6.0);
		vec2 row = at / big;
		row.x += 0.5 * mod(floor(row.y), 2.0);
		float shade = hash(floor(row) + 3.0);
		float fine = hash(floor(at / vec2(3.0, 2.0)) + 17.0);
		float near = clamp(1.0 - grain / 3.0, 0.0, 1.0);
		vec3 tone = paint * mix(1.0, 0.72 + 0.4 * shade + 0.16 * fine, near);
		tone = mix(tone, paint * 0.3, 0.8 * seam(row * big, big, 0.07));
		tone = mix(tone, vec3(0.2, 0.085, 0.03), near * step(0.97, shade) * 0.75);
		ALBEDO = tone;
		METALLIC = 0.35;
		ROUGHNESS = 0.5 + 0.2 * fine;
		if (windows > 0.0) {
			vec2 pane = at / vec2(1.25, 3.0);
			vec2 id = floor(pane);
			vec2 in_pane = fract(pane);
			float glass = step(0.18, in_pane.x) * step(in_pane.x, 0.82) * step(0.4, in_pane.y) * step(in_pane.y, 0.64);
			glass *= step(0.38, hash(floor(row * vec2(1.0, 2.0)) + 71.0)); // service plates have none
			float lit = step(1.0 - windows, hash(id + 5.0) * 0.6 + hash(floor(id / vec2(7.0, 1.0)) + 9.0) * 0.4);
			vec3 warm = mix(vec3(1.0, 0.72, 0.4), vec3(0.86, 0.92, 1.0), step(0.88, hash(id + 31.0)));
			float close = clamp(1.0 - (grain - 0.35) / 0.9, 0.0, 1.0);
			ALBEDO = mix(ALBEDO, vec3(0.02), glass * close);
			ROUGHNESS = mix(ROUGHNESS, 0.15, glass * close);
			// From afar whole decks are seen as warm lines, and from still further as one even glow.
			float deck = fract(at.y / 12.0);
			float line = mix(0.55, 2.6 * smoothstep(0.55, 0.62, deck) * smoothstep(0.88, 0.81, deck) + 0.12, clamp(1.0 - (grain - 2.0) / 3.0, 0.0, 1.0));
			EMISSION = mix(vec3(1.0, 0.78, 0.5) * windows * 0.22 * line, warm * lit * glass * 1.7, close);
		}
	}
}
