shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// Engine fire on two crossed sheets: white in the middle of its root, the engine's color outside, gone at the tail.

uniform vec3 color : source_color = vec3(0.35, 0.8, 1.0);
uniform float power = 3.0;
uniform float alpha = 1.0;

void fragment() {
	float across = abs(UV.x - 0.5) * 2.0;
	float back = clamp(1.0 - UV.y, 0.0, 1.0);
	float body = exp(-across * across * mix(5.0, 14.0, back)) * (1.0 - smoothstep(0.55, 1.0, across));
	float tail = pow(max(1.0 - back, 0.0), 2.2) * (1.0 - smoothstep(0.85, 0.98, back)) * smoothstep(0.0, 0.03, back);
	float wave = 0.92 + 0.08 * sin(back * 40.0 - TIME * 38.0);
	float heat = body * tail * wave;
	ALBEDO = mix(color, vec3(1.0), pow(heat, 2.0) * 0.8) * power * heat * alpha;
}
