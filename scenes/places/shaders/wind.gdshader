shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Air that rises: thin streaks that wind up the side of a tube.

uniform vec3 tint : source_color = vec3(0.8, 0.95, 1.0);

void fragment() {
	vec2 p = vec2(UV.x * 9.0 + UV.y * 5.0, UV.y * 7.0 + TIME * 0.9);
	float lane = floor(p.x);
	float own = fract(sin(lane * 91.7) * 437.5);
	float thin = smoothstep(0.5, 0.42, abs(fract(p.x) - 0.5) * 6.0);
	float dash = smoothstep(0.55, 0.95, sin((p.y + own * 6.0) * 2.4));
	float ends = smoothstep(0.0, 0.12, UV.y) * smoothstep(1.0, 0.85, UV.y);
	ALBEDO = tint * thin * dash * ends * 0.5;
}
