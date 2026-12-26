shader_type spatial;
render_mode blend_mul, unshaded, shadows_disabled, depth_draw_never;
// Laid over the big flat wall panels of a ship: plates with seams and bolts, scuffs, and dirt that gathers low down.

varying vec3 spot;
varying vec3 face;

void vertex() {
	spot = VERTEX;
	face = NORMAL;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

float blot(vec2 p) {
	vec2 c = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(c), hash(c + vec2(1.0, 0.0)), f.x), mix(hash(c + vec2(0.0, 1.0)), hash(c + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 at = vec2(spot.z + 2.0, spot.y - 0.85);
	float flat_part = smoothstep(0.9, 0.98, abs(normalize(face).x));
	float soft = max(max(fwidth(at.x), fwidth(at.y)), 0.0015);
	vec2 size = vec2(1.333, 1.08);
	vec2 plate = at / size;
	vec2 cell = floor(plate);
	vec2 edge = (0.5 - abs(fract(plate) - 0.5)) * size;
	float seam = (1.0 - smoothstep(0.006, 0.006 + soft, min(edge.x, edge.y))) * clamp(0.012 / soft, 0.0, 1.0);
	float bolt = 1.0 - smoothstep(0.013, 0.013 + soft, length(edge - 0.06));
	float tone = mix(0.60, 0.68, hash(cell));
	float dirt = blot(at * 2.3) * 0.55 + blot(at * 7.0) * 0.3 + blot(at * 23.0) * 0.15;
	float scuff = smoothstep(0.62, 0.8, blot(vec2(at.x * 3.0, at.y * 38.0))) * smoothstep(0.9, 0.2, at.y);
	tone *= 1.0 - 0.16 * smoothstep(0.4, 0.75, dirt) - 0.22 * smoothstep(0.7, 0.0, at.y) * dirt - 0.12 * scuff;
	tone *= 1.0 - 0.10 * smoothstep(0.05, 0.0, min(edge.x, edge.y));
	tone *= (1.0 - 0.7 * seam) * (1.0 - 0.45 * bolt);
	ALBEDO = mix(vec3(1.0), vec3(0.96, 0.99, 1.04) * tone, flat_part);
}
