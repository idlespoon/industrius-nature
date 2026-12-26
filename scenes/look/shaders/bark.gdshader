shader_type spatial;
// Trunks, which bend with their leaves, darken towards the roots and carry moss on one side.
#include "wind.gdshaderinc"

uniform sampler2D bark_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 moss : source_color = vec3(0.2, 0.26, 0.08);
uniform float mossy = 0.35;
uniform float give = 0.004;
varying float high;
varying vec3 side;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float scale = length(MODEL_MATRIX[1].xyz);
	high = VERTEX.y * scale;
	side = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 push = gust(at, max(high, 0.0), give);
	VERTEX += (push * mat3(MODEL_MATRIX)) / (scale * scale);
}

void fragment() {
	vec3 col = texture(bark_tex, UV).rgb * tint;
	float grow = smoothstep(0.1, 0.9, side.z * 0.5 + 0.4 + side.y * 0.4) * smoothstep(3.2, 0.0, high) * mossy;
	col = mix(col, moss * (0.6 + col.g), grow);
	ALBEDO = mix(vec3(dot(col, vec3(0.3, 0.55, 0.15))), col, 0.55) * mix(0.55, 1.0, smoothstep(0.0, 0.8, high));
	NORMAL_MAP = texture(bark_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 1.2;
	ROUGHNESS = 0.93;
	SPECULAR = 0.2;
}
