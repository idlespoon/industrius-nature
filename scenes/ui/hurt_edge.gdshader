shader_type canvas_item;
// Red edges of the screen when the player is hit or nearly dead.
uniform float strength = 0.0;

void fragment() {
	vec2 p = abs(UV - 0.5) * 2.0;
	float edge = smoothstep(0.55, 1.25, length(p * vec2(0.9, 1.0)));
	COLOR = vec4(0.85, 0.08, 0.05, edge * strength * 0.8);
}
