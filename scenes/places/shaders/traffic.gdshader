shader_type spatial;
render_mode cull_disabled;
// One lane of cars. Every car is an instance; the shader drives them along the lane's -Z and round again.

uniform float lane = 300.0;
uniform float speed = 22.0;

varying float lamp;

void vertex() {
	float along = fract(INSTANCE_CUSTOM.x - TIME * speed * (0.92 + 0.0 * INSTANCE_CUSTOM.y) / lane);
	VERTEX.z += (along - 0.5) * lane;
	VERTEX.y += sin(TIME * 0.7 + INSTANCE_CUSTOM.x * 40.0) * 0.25;
	// Small at both ends, so that nobody sees them come and go.
	lamp = smoothstep(0.0, 0.04, along) * smoothstep(1.0, 0.96, along);
	if (lamp < 0.02) { VERTEX = vec3(0.0, -900.0, 0.0); }
}

void fragment() {
	ALBEDO = COLOR.a < 0.5 ? COLOR.rgb : vec3(0.0);
	EMISSION = COLOR.a > 0.5 ? COLOR.rgb * 5.0 * lamp : vec3(0.0);
	ROUGHNESS = 0.3;
	METALLIC = 0.6;
}
