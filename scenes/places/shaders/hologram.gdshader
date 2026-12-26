shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Light that hangs in the air: scan lines, a bright rim, and a slip now and then.

uniform vec3 tint : source_color = vec3(0.3, 0.8, 1.0);
uniform float power = 1.0;
uniform float swim = 0.0; // how far a body bends, for things with a tail along +Z
uniform float reach = 10.0;
varying vec3 at;

void vertex() {
	float t = TIME * 1.1;
	float back = clamp(VERTEX.z / reach + 0.5, 0.0, 1.0);
	VERTEX.y += sin(t - back * 3.0) * swim * back * back;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float slip = step(0.985, fract(sin(floor(TIME * 7.0) * 12.9) * 437.5));
	VERTEX.x += slip * sin(at.y * 9.0) * 0.12;
}

void fragment() {
	float rim = pow(clamp(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0001, 1.0), 1.6);
	float near = 1.0 - smoothstep(40.0, 110.0, length(VERTEX));
	float lines = mix(0.8, 0.55 + 0.45 * sin(at.y * 26.0 - TIME * 5.0), near);
	ALBEDO = tint * (0.16 + 1.5 * rim) * lines * power;
}
