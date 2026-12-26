shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
// One streak of dust: bright at its middle, gone at both ends and far away.
uniform float strength = 0.0;
varying float along;
varying float gone;

void vertex() {
	along = VERTEX.z * 2.0;
	float ahead = MODEL_MATRIX[3].z - NODE_POSITION_WORLD.z;
	gone = smoothstep(150.0, 95.0, abs(ahead));
}

void fragment() {
	ALBEDO = vec3(0.62, 0.78, 1.0);
	ALPHA = (1.0 - along * along) * gone * strength * 0.55;
}
