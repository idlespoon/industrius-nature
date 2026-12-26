shader_type spatial;
render_mode shadows_disabled;
// Whatever lies in the low places of an uncharted world: water, lava or worse.

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.1, 0.4, 0.5);
uniform float glow = 0.1;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * 0.012;
	float a = texture(noise_tex, at.xz * 0.021 + vec2(t, -t * 0.7)).r;
	float b = texture(noise_tex, at.xz * 0.052 - vec2(t * 0.8, t)).r;
	float both = a * 0.6 + b * 0.4;
	float hot = smoothstep(0.42, 0.6, both);
	float lava = step(1.5, glow);
	ALBEDO = mix(color * (0.55 + both * 0.7), mix(vec3(0.05, 0.03, 0.03), color, hot), lava);
	EMISSION = color * glow * mix(0.35 + 0.65 * both, hot * hot, lava);
	NORMAL_MAP = vec3(0.5 + (a - 0.5) * 0.5, 0.5 + (b - 0.5) * 0.5, 1.0);
	NORMAL_MAP_DEPTH = 0.5;
	ROUGHNESS = mix(0.06, 0.85, lava);
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
