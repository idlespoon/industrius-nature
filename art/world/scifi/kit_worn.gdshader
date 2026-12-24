shader_type spatial;
// Kit surfaces with dust and stains laid over them in world space, so repeated pieces do not repeat
// their dirt. Set grime to 0 for a clean building.

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : filter_linear_mipmap_anisotropic;
uniform sampler2D stain_noise : filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 dust : source_color = vec4(0.32, 0.27, 0.2, 1.0);
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float grime : hint_range(0.0, 1.0) = 0.5;

varying vec3 world_at;
varying vec3 world_up;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_up = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float stain(vec2 uv) {
	return texture(stain_noise, uv * 0.11).r * 0.65 + texture(stain_noise, uv * 0.47).r * 0.35;
}

void fragment() {
	vec3 side = abs(world_up);
	float flat_side = smoothstep(0.6, 0.8, side.y);
	vec2 wall_uv = side.x > side.z ? world_at.zy : world_at.xy;
	// Streaks run down walls, patches lie on floors.
	float noise = mix(stain(wall_uv * vec2(1.0, 0.35)), stain(world_at.xz), flat_side);
	float dirt = smoothstep(0.42, 0.78, noise + flat_side * 0.1) * grime;
	vec4 base = texture(albedo_map, UV);
	vec3 orm = texture(orm_map, UV).rgb;
	ALBEDO = mix(base.rgb * tint.rgb, dust.rgb, dirt * 0.7);
	AO = orm.r;
	ROUGHNESS = clamp(mix(orm.g, 1.0, 0.25 + dirt * 0.6), 0.05, 1.0);
	METALLIC = orm.b * metallic * (1.0 - dirt);
	NORMAL_MAP = texture(normal_map, UV).rgb;
}
