shader_type spatial;
// The side of a tower: rows of windows, some of them lit, worked out from where a point is. One box is a building.

uniform vec3 wall : source_color = vec3(0.07, 0.075, 0.1);
uniform vec3 warm : source_color = vec3(1.0, 0.72, 0.42);
uniform vec3 cool : source_color = vec3(0.45, 0.8, 1.0);
uniform float glow = 1.6;
uniform vec3 street : source_color = vec3(0.55, 0.3, 0.75); // what the signs throw on the lowest floors
uniform float share = 0.38;
uniform vec2 pane = vec2(1.9, 3.3);
varying vec3 at;
varying vec3 way;
varying flat vec3 own;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = NORMAL;
	own = floor(MODEL_MATRIX[3].xyz * 3.0);
}

void fragment() {
	vec3 side = abs(way);
	float one = hash(own + 7.0);
	vec3 col = wall * (0.7 + 0.6 * one);
	ROUGHNESS = 0.55;
	METALLIC = 0.2;
	if (side.y < 0.5) {
		vec2 p = vec2(side.x > side.z ? at.z : at.x, at.y) / (pane * (0.85 + 0.4 * hash(own + 3.0)));
		vec2 soft = fwidth(p);
		float blur = clamp(max(soft.x, soft.y) * 2.2 - 0.4, 0.0, 1.0);
		vec2 cell = floor(p);
		vec2 f = abs(fract(p) - 0.5);
		vec2 edge = smoothstep(vec2(0.40, 0.33) + soft, vec2(0.40, 0.33) - soft, f);
		float mask = mix(edge.x * edge.y, 0.5, blur);
		vec3 key = vec3(cell, own.x + own.z * 1.7 + side.x * 5.0);
		float lit = step(1.0 - share * (0.5 + one), hash(key));
		// Some storeys are lit from end to end: offices where nobody has gone home.
		lit = max(lit, step(0.9, hash(vec3(cell.y, own.xz))) * 0.8);
		lit = mix(lit, share * 0.8, blur);
		float tone = hash(key + 11.0);
		vec3 lamp = mix(warm, cool, step(0.68, tone)) * (0.35 + 0.9 * hash(key + 23.0));
		// Blinds and furniture.
		float blind = 0.55 + 0.45 * step(hash(key + 31.0), fract(p.y));
		float faulty = step(0.985, hash(key + 41.0));
		lamp *= mix(1.0, step(0.4, fract(sin(floor(TIME * 9.0) + tone * 90.0) * 43.7)), faulty);
		EMISSION = lamp * mask * lit * glow * mix(blind, 0.8, blur);
		col = mix(col, vec3(0.02, 0.025, 0.04), mask * 0.8);
		col *= 1.0 - 0.35 * (1.0 - blur) * smoothstep(0.46, 0.49, f.y);
		ROUGHNESS = mix(0.6, 0.12, mask);
	}
	EMISSION += street * (0.35 + col * 2.0) * 0.16 * exp(-max(at.y, 0.0) * 0.16) * (0.75 + 0.5 * hash(floor(vec3(at.x, 0.0, at.z) * 0.12)));
	ALBEDO = col;
}
