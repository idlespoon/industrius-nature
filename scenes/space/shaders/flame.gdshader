shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
// The fire of an engine: a white core that thins out into a coloured veil, brightest at the nozzle, with soft
// edges and knots of heat that run down it.
uniform vec3 tone : source_color = vec3(0.4, 0.75, 1.0);
uniform float long = 6.0; // metres, before it is stretched
uniform float way = 1.0; // 1: the nozzle is at the lower end of the mesh, -1: at the upper end
varying float down;

void vertex() {
	down = clamp(0.5 + way * VERTEX.y / long, 0.0, 1.0);
}

void fragment() {
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float body = pow(face, 1.6);
	float tail = pow(1.0 - down, 1.7);
	float knots = 0.82 + 0.18 * sin(down * 34.0 - TIME * 46.0) * (1.0 - down);
	float core = pow(face, 5.0) * pow(1.0 - down, 2.6);
	ALBEDO = tone * body * tail * 2.4 * knots + vec3(1.0) * core * 3.0;
	ALPHA = 1.0;
}
