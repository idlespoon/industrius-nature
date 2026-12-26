shader_type spatial;
// Colony wall panels: pale plates with dark seams, placed by world position so any building can wear them.
uniform vec3 plate : source_color = vec3(0.74, 0.78, 0.82);
uniform vec3 seam : source_color = vec3(0.1, 0.12, 0.15);
uniform vec3 stripe : source_color = vec3(0.9, 0.42, 0.12);
uniform float stripe_y = -1000.0;
uniform vec2 cell = vec2(2.4, 1.5);
uniform float metal = 0.25;
varying vec3 spot;
varying vec3 facing;

void vertex() {
	spot = VERTEX;
	facing = NORMAL;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

void fragment() {
	vec3 n = abs(normalize(facing));
	vec2 uv = n.y > 0.6 ? spot.xz : (n.x > n.z ? spot.zy : spot.xy);
	vec2 tile = uv / cell;
	vec2 inside = abs(fract(tile) - 0.5) * cell;
	vec2 gap = cell * 0.5 - inside;
	float soft = fwidth(uv.x) + fwidth(uv.y);
	float width = 0.012;
	float line = (1.0 - smoothstep(width, width + max(soft, 0.004), min(gap.x, gap.y))) * clamp(0.03 / max(soft, 0.001), 0.15, 1.0);
	float bolt = (1.0 - smoothstep(0.016, 0.026, length(gap - vec2(0.09)))) * clamp(0.02 / max(soft, 0.001), 0.0, 1.0);
	float shade = 0.92 + 0.12 * hash(floor(tile));
	vec3 color = plate * shade;
	if (n.y < 0.6 && abs(spot.y - stripe_y) < 0.11) {
		color = stripe;
	}
	ALBEDO = mix(color, seam, max(line, bolt * 0.6));
	METALLIC = metal;
	ROUGHNESS = mix(0.62, 0.85, line);
	SPECULAR = 0.35;
}
