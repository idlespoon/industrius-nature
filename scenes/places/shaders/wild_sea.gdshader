shader_type spatial;
render_mode shadows_disabled, depth_draw_always;
// Whatever lies in the low places of an uncharted world: water, lava or worse. Water is clear at the shore and dark
// where it is deep, its ripples smooth out with the distance, and a broken line of foam runs along the land.

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 color : source_color = vec3(0.1, 0.4, 0.5);
uniform float glow = 0.1;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 slope(vec2 uv, float wide) {
	float here = texture(noise_tex, uv).r;
	return vec2(texture(noise_tex, uv + vec2(wide, 0.0)).r - here, texture(noise_tex, uv + vec2(0.0, wide)).r - here);
}

void fragment() {
	float t = TIME * 0.012;
	float far = length(VERTEX);
	float lava = step(1.5, glow);
	float a = texture(noise_tex, at.xz * 0.021 + vec2(t, -t * 0.7)).r;
	float b = texture(noise_tex, at.xz * 0.052 - vec2(t * 0.8, t)).r;
	float both = a * 0.6 + b * 0.4;
	float hot = smoothstep(0.42, 0.6, both);
	vec3 molten = mix(vec3(0.05, 0.03, 0.03), color, hot);

	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float through = max(far * (behind.z / behind.w / VERTEX.z - 1.0), 0.0);
	float upright = abs(normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz).y);
	float deep = through * mix(0.25, 1.0, upright); // metres of water, roughly, straight down
	vec3 body = mix(color * 1.25, color * vec3(0.32, 0.42, 0.5), 1.0 - exp(-deep * 0.45));
	body *= 0.86 + texture(noise_tex, at.xz * 0.0043 + t * 0.1).r * 0.28;

	vec2 waves = slope(at.xz * 0.23 + vec2(t * 3.0, t * 1.7), 0.012) * (1.0 - smoothstep(25.0, 90.0, far));
	waves += slope(at.xz * 0.071 - vec2(t * 1.9, -t * 1.2), 0.012) * (1.0 - 0.85 * smoothstep(40.0, 260.0, far));
	waves += slope(at.xz * 0.013 + vec2(t * 0.5, t * 0.6), 0.012) * 1.2 * (1.0 - smoothstep(400.0, 1200.0, far));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-waves.x * 1.5, 1.0, -waves.y * 1.5)), 0.0)).xyz);

	float lace = texture(noise_tex, at.xz * 0.31 + vec2(-t, t) * 2.0).r * 0.6 + b * 0.4;
	float reach = 0.32 + 0.12 * sin(TIME * 0.7 + a * 9.0);
	float foam = smoothstep(reach, 0.02, deep) * smoothstep(0.40, 0.58, lace + 0.25 * smoothstep(0.2, 0.0, deep)) * (1.0 - smoothstep(50.0, 160.0, far)) * (1.0 - lava);

	ALBEDO = mix(mix(body, vec3(0.8, 0.86, 0.88), foam * 0.75), molten, lava);
	EMISSION = mix(body * glow * 0.6, color * glow * hot * hot, lava);
	ROUGHNESS = mix(mix(0.07, 0.24, smoothstep(60.0, 700.0, far)), 0.85, lava);
	SPECULAR = 0.5;
	ALPHA = mix(clamp(1.0 - exp(-deep * 1.3) + foam, 0.0, 1.0) * smoothstep(0.0, 0.05, deep), 1.0, lava);
	ALPHA = max(ALPHA, smoothstep(250.0, 600.0, far) * step(0.02, deep));
}
