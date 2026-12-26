shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_front, shadows_disabled;
// The glow of a planet's air beyond its edge, on a ball a little larger than the planet. It fades to nothing at the rim.

uniform vec3 air : source_color = vec3(0.4, 0.7, 1.0);
uniform vec3 star_dir = vec3(0.4, 0.35, 0.85);
uniform float rim = 1.05; // how much larger this ball is than the planet

void fragment() {
	vec3 heart = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	float wide = length(MODEL_MATRIX[0].xyz) / rim * 1.0;
	vec3 way = normalize(VERTEX);
	vec3 closest = way * dot(heart, way);
	float high = (length(closest - heart) / wide - 1.0) / (rim - 1.0); // 0 at the ground, 1 at the top of the air
	vec3 up = normalize(mat3(INV_VIEW_MATRIX) * (closest - heart));
	float lighted = smoothstep(-0.25, 0.5, dot(up, normalize(star_dir)));
	float thick = exp(-max(high, 0.0) * 5.0) * (1.0 - smoothstep(0.6, 1.0, high));
	ALBEDO = air * thick * lighted * 0.75;
}
