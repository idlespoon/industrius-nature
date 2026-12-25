shader_type spatial;
render_mode cull_disabled, depth_draw_always, diffuse_burley, specular_schlick_ggx;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D ripples : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 shallow : source_color = vec3(0.16, 0.78, 0.74);
uniform vec3 deep : source_color = vec3(0.01, 0.09, 0.19);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (sin(world.x * 0.11 + TIME * 0.9) + sin(world.z * 0.14 + TIME * 0.7)) * 0.05;
}

void fragment() {
	float raw = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float thick = max(0.0, VERTEX.z - behind.z / behind.w);
	float murk = 1.0 - exp(-thick * 0.16);
	vec3 a = texture(ripples, world.xz * 0.045 + vec2(TIME * 0.012, TIME * 0.008)).rgb;
	vec3 b = texture(ripples, world.xz * 0.11 - vec2(TIME * 0.016, TIME * 0.011)).rgb;
	NORMAL_MAP = mix(a, b, 0.5);
	NORMAL_MAP_DEPTH = 0.55;
	float line = thick + (a.r - 0.5) * 1.2;
	float foam = (1.0 - smoothstep(0.0, 0.7, line)) * 0.75;
	ALBEDO = mix(mix(shallow, deep, murk), vec3(0.9, 1.0, 1.0), foam);
	ALPHA = clamp(murk * 0.75 + 0.3 + foam, 0.0, 0.97);
	ROUGHNESS = 0.08 + foam * 0.6;
	SPECULAR = 0.6;
	EMISSION = shallow * 0.05;
}
