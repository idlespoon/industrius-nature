shader_type spatial;
render_mode cull_disabled;
// Rock for caves and boulders: mapped from three sides, so steep walls do not smear.

uniform vec3 rock : source_color = vec3(0.3, 0.29, 0.28);
uniform vec3 dark : source_color = vec3(0.12, 0.12, 0.13);
uniform vec3 dust : source_color = vec3(0.45, 0.43, 0.4);
uniform vec3 vein_color : source_color = vec3(0.0);
uniform float vein = 0.0;
uniform float rough = 0.9;
uniform float shine = 0.25;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 at;
varying vec3 side;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float three(float scale, vec3 w) {
	return texture(noise_tex, at.zy * scale).r * w.x + texture(noise_tex, at.xz * scale).r * w.y + texture(noise_tex, at.xy * scale).r * w.z;
}

void fragment() {
	vec3 w = pow(abs(side), vec3(4.0));
	w /= w.x + w.y + w.z;
	float broad = three(0.031, w);
	float fine = three(0.21, w);
	float grit = three(0.9, w);
	vec3 col = mix(dark, rock, smoothstep(0.3, 0.72, broad * 0.75 + fine * 0.25));
	float strata = texture(noise_tex, vec2(at.y * 0.12 + broad * 0.25, 0.3)).r;
	col *= 0.75 + strata * 0.5;
	col = mix(col, dust, smoothstep(0.75, 0.97, side.y) * 0.75);
	col *= 0.6 + fine * 0.45 + grit * 0.35;
	float line = 1.0 - smoothstep(0.0, 0.011, abs(three(0.031, w) - 0.5));
	EMISSION = vein_color * line * vein * smoothstep(0.5, 0.66, fine) * smoothstep(0.5, 0.6, broad);
	ALBEDO = col;
	ROUGHNESS = clamp(rough - grit * 0.15, 0.05, 1.0);
	SPECULAR = shine;
	vec3 n = texture(detail_normal, at.zy * 0.23).rgb * w.x + texture(detail_normal, at.xz * 0.23).rgb * w.y + texture(detail_normal, at.xy * 0.23).rgb * w.z;
	vec3 tilt = (n * 2.0 - 1.0) * 0.9;
	vec3 bent = normalize(side + vec3(tilt.x * (w.y + w.z), tilt.y * (w.x + w.z), (w.x + w.y) * tilt.y * 0.6));
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
}
