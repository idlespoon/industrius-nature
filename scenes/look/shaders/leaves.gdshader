shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, alpha_to_coverage;
// Leaves on cards. They are lit as one round crown, light shines through them, and their edges are smoothed.
#include "wind.gdshaderinc"

uniform sampler2D leaf_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 color : source_color = vec3(0.2, 0.35, 0.08);
uniform vec3 color_two : source_color = vec3(0.3, 0.42, 0.1);
uniform float painted = 0.0; // the picture has its own colours
uniform float crown_low = 2.0; // where the crown begins and ends, in the model's own metres
uniform float crown_high = 6.0;
uniform float crown_wide = 2.5;
uniform float round_light = 0.75;
uniform float give = 0.004;
uniform float flutter = 0.02;
uniform float through = 0.5;
uniform float gloss = 0.62;
uniform float lit = 0.0;
uniform float gone_from = 0.0; // metres from the eye where it starts to shrink away, 0 is never
uniform float gone_at = 0.0;
varying vec3 tone;
varying float inside;
varying float near;
varying flat float seed;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float scale = length(MODEL_MATRIX[1].xyz);
	seed = fract(sin(dot(floor(at.xz * 3.0), vec2(12.9898, 78.233))) * 43758.5453);
	if (gone_at > 0.0) {
		float far = distance(at, MAIN_CAM_INV_VIEW_MATRIX[3].xyz) + seed * 6.0;
		VERTEX *= 1.0 - smoothstep(gone_from, gone_at, far);
	}
	float tall = clamp((VERTEX.y - crown_low) / max(crown_high - crown_low, 0.01), 0.0, 1.0);
	vec3 heart = vec3(0.0, mix(crown_low, crown_high, 0.42), 0.0);
	vec3 out_way = VERTEX - heart;
	vec3 ball = normalize(out_way / vec3(crown_wide, (crown_high - crown_low) * 0.55, crown_wide) + vec3(0.0, 0.12, 0.0));
	NORMAL = normalize(mix(NORMAL, ball, round_light));
	inside = clamp(length(out_way.xz) / crown_wide * 0.75 + tall * 0.45, 0.0, 1.0);
	tone = mix(color, color_two, clamp(tall * 0.55 + seed * 0.45, 0.0, 1.0)) * mix(0.86, 1.12, fract(seed * 7.3));
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 push = gust(at, max(VERTEX.y, 0.0) * scale, give);
	push += vec3(sin(TIME * 3.1 + dot(world, vec3(1.7, 2.3, 1.1))), sin(TIME * 2.6 + dot(world, vec3(2.1, 1.3, 1.9))) * 0.7, cos(TIME * 2.9 + dot(world, vec3(1.2, 1.9, 2.4)))) * flutter * wind * inside;
	VERTEX += (push * mat3(MODEL_MATRIX)) / (scale * scale);
	near = distance(world, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
}

void fragment() {
	vec4 leaf = texture(leaf_tex, UV);
	vec2 size = vec2(textureSize(leaf_tex, 0));
	vec2 dx = dFdx(UV * size);
	vec2 dy = dFdy(UV * size);
	float level = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALPHA = clamp(leaf.a * (1.0 + level * 0.28), 0.0, 1.0);
	ALPHA *= smoothstep(1.2, 3.6, near + leaf.g * 0.6); // a branch between the eye and the player thins out
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * size;
	vec3 col = mix(tone * leaf.g * 1.45, pow(leaf.rgb, vec3(2.2)) * mix(vec3(1.0), tone * 2.2, 0.35), painted);
	col *= mix(0.42, 1.0, inside);
	ALBEDO = col;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = gloss;
	SPECULAR = 0.05;
	AO = mix(0.45, 1.0, inside);
	AO_LIGHT_AFFECT = 0.35;
	BACKLIGHT = col * vec3(1.15, 1.2, 0.55) * through;
	EMISSION = col * lit;
}
