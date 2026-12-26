shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Pools and puddles: small water, seen from above.
#include "res://scenes/world/water_waves.gdshaderinc"

uniform sampler2D ripples : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 color : source_color = vec4(0.1, 0.3, 0.35, 0.8);
uniform float glow = 0.0;
uniform float clock = 0.0;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 a = texture(ripples, world.xz * 0.16 + vec2(clock * 0.02, clock * 0.014)).rgb;
	vec3 b = texture(ripples, world.xz * 0.37 - vec2(clock * 0.03, clock * 0.022)).rgb;
	float beams = caustic(world.xz * 1.2, clock, length(VERTEX));
	float rim = smoothstep(0.93, 1.0, length(UV * 2.0 - 1.0) + (b.r - 0.5) * 0.08);
	NORMAL_MAP = mix(a, b, 0.5);
	NORMAL_MAP_DEPTH = 0.5;
	ALBEDO = color.rgb * (1.0 + beams * 0.6) + min(vec3(0.25), color.rgb * 1.5 + 0.01) * rim;
	ALPHA = clamp(color.a + beams * 0.08, 0.0, 1.0) * (1.0 - rim * 0.35);
	EMISSION = color.rgb * glow * (1.0 + beams * 0.7);
	ROUGHNESS = 0.05;
}
