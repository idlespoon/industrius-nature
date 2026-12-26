shader_type spatial;
render_mode cull_disabled;
// A body that swims in the air. The tail is at +Z.

uniform vec3 back : source_color = vec3(0.16, 0.24, 0.36);
uniform vec3 belly : source_color = vec3(0.86, 0.84, 0.78);
uniform float reach = 26.0;
varying vec3 own;

void vertex() {
	own = VERTEX;
	float t = TIME * 0.9;
	float tail = clamp(VERTEX.z / reach + 0.5, 0.0, 1.0);
	VERTEX.y += sin(t - tail * 2.6) * 2.4 * tail * tail;
	VERTEX.y += sin(t * 0.8 + 1.0) * max(abs(VERTEX.x) - 2.8, 0.0) * 0.28;
}

void fragment() {
	float line = own.y + sin(own.z * 0.5) * 0.3;
	float groove = 0.5 + 0.5 * sin(own.x * 9.0);
	vec3 low = belly * (0.75 + 0.25 * groove);
	ALBEDO = mix(low, back, smoothstep(-0.9, 0.3, line));
	float spots = step(0.93, fract(sin(dot(floor(own.xz * 1.6), vec2(12.9, 78.2))) * 437.5)) * smoothstep(0.0, 1.0, line);
	EMISSION = vec3(0.4, 0.9, 1.0) * spots * 0.7;
	ROUGHNESS = 0.6;
}
