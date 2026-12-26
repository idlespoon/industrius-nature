shader_type spatial;
// Planet ground: two colours by slope and height, broken up with noise so it does not look flat.

uniform vec3 flat_color : source_color = vec3(0.4);
uniform vec3 steep_color : source_color = vec3(0.25);
uniform vec3 patch_color : source_color = vec3(0.5);
uniform vec3 vein_color : source_color = vec3(0.0);
uniform float vein = 0.0;
uniform float rough = 0.95;
uniform float low_at = -1000.0; // under this height the ground has another colour, as where no sun comes
uniform vec3 low_color : source_color = vec3(0.1);
uniform float tracks = 0.0; // 1 where the red of the mesh says how much of a wheel track this is
uniform vec3 track_color : source_color = vec3(0.4, 0.3, 0.2);
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
}

void fragment() {
	vec2 uv = world_pos.xz;
	float broad = texture(noise_tex, uv * 0.011).r;
	float fine = texture(noise_tex, uv * 0.19).r;
	float grit = texture(noise_tex, uv * 0.83).r;
	float steep = smoothstep(0.86, 0.66, world_normal.y + (fine - 0.5) * 0.16);
	vec3 col = mix(flat_color, patch_color, smoothstep(0.42, 0.62, broad + (fine - 0.5) * 0.25));
	col = mix(col, steep_color, steep);
	col = mix(low_color * (0.7 + broad * 0.7), col, smoothstep(low_at - 2.5, low_at + 1.0, world_pos.y));
	col = mix(col, track_color * (0.85 + 0.3 * broad), smoothstep(0.25, 0.75, COLOR.r + (fine - 0.5) * 0.5) * tracks);
	col *= 0.72 + fine * 0.34 + grit * 0.22;
	float line = 1.0 - smoothstep(0.0, 0.035, abs(texture(noise_tex, uv * 0.026 + 0.37).r - 0.5));
	EMISSION = vein_color * line * vein * (0.4 + fine) * (1.0 - steep);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.25;
	NORMAL_MAP = texture(detail_normal, uv * 0.16).rgb;
	NORMAL_MAP_DEPTH = 0.9;
}
