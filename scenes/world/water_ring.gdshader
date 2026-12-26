shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Rings and patches of foam on the surface. INSTANCE_CUSTOM: birth, life, strength, 0 for a ring or 1 for foam.
// COLOR: size at the start, size at the end, 1 on the open sea, seed.
#include "res://scenes/world/water_waves.gdshaderinc"

uniform sampler2D ripples : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
varying flat vec4 info;
varying float seed;

void vertex() {
	float age = mod(mod(clock, 64.0) - INSTANCE_CUSTOM.x + 64.0, 64.0) / max(INSTANCE_CUSTOM.y, 0.01);
	info = vec4(age, INSTANCE_CUSTOM.zw, 0.0);
	seed = COLOR.a;
	float size = age < 1.0 ? mix(COLOR.r, COLOR.g, 1.0 - (1.0 - age) * (1.0 - age)) : 0.0;
	VERTEX.xz *= size;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sea_wave(at.xz, clock).x * COLOR.b + 0.03;
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float r = length(at);
	float age = info.x;
	float noise = texture(ripples, at * 0.35 + vec2(seed * 7.0, seed * 3.0)).r;
	float ring = smoothstep(0.12, 0.0, abs(r - 0.85)) + 0.5 * smoothstep(0.09, 0.0, abs(r - 0.55));
	float patch_of = smoothstep(1.0, 0.25, r) * smoothstep(0.35 + age * 0.35, 0.75 + age * 0.2, noise + 0.2);
	ALBEDO = vec3(0.86, 0.97, 1.0);
	ALPHA = (age < 1.0 ? 1.0 - age : 0.0) * info.y * mix(ring, patch_of, info.z) * (1.0 - smoothstep(0.92, 1.0, r));
}
