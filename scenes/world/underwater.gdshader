shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// Drawn over the whole view while the camera is under water: moving light on everything below the surface.
#include "res://scenes/world/water_waves.gdshaderinc"

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D ripples : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
uniform float surface = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float raw = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	behind.xyz /= behind.w;
	vec3 at = (INV_VIEW_MATRIX * vec4(behind.xyz, 1.0)).xyz;
	float down = surface - at.y;
	float beams = caustic(ripples, at.xz + at.y * 0.35, clock);
	ALBEDO = vec3(0.35, 0.6, 0.55) * beams * step(0.0, down) * exp(-max(down, 0.0) * 0.09) * exp(-length(behind.xyz) * 0.05);
}
