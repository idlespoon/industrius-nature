shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// A hexagon energy field that brightens at its rim.
uniform vec3 tint : source_color = vec3(0.3, 0.8, 1.0);
uniform float cells = 26.0;

float hex_edge(vec2 p) {
	vec2 s = vec2(1.0, 1.7320508);
	vec4 c = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - c.xy * s, p - (c.zw + 0.5) * s);
	vec2 q = abs(dot(h.xy, h.xy) < dot(h.zw, h.zw) ? h.xy : h.zw);
	return max(dot(q, s * 0.5), q.x);
}

void fragment() {
	float rim = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0001, 1.0), 2.5);
	float edge = smoothstep(0.42, 0.5, hex_edge(vec2(UV.x * 2.0, UV.y) * cells));
	float wave = 0.6 + 0.4 * sin(UV.y * 30.0 - TIME * 3.0);
	ALBEDO = tint * 1.6;
	// The shell in front of the wearer's own camera must not cover the view.
	float near = smoothstep(1.5, 5.0, -VERTEX.z);
	float inner = FRONT_FACING ? 1.0 : 0.45;
	ALPHA = clamp(rim * 0.75 + edge * 0.22 * wave + 0.03, 0.0, 1.0) * mix(0.05, 1.0, near) * inner;
}
