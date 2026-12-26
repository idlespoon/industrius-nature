shader_type spatial;
render_mode cull_disabled, depth_draw_always, diffuse_burley, specular_schlick_ggx;

#include "res://scenes/world/water_waves.gdshaderinc"

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D ripples : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 shallow : source_color = vec3(0.16, 0.78, 0.74);
uniform vec3 deep : source_color = vec3(0.01, 0.09, 0.19);
uniform float clock = 0.0;
// People and creatures in the water: where, and how big. The foam of the shore does not cling to them.
uniform vec4 swimmers[8];
varying vec3 world;
varying float crest;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float near = 1.0 - smoothstep(60.0, 160.0, distance(world.xz, CAMERA_POSITION_WORLD.xz));
	vec3 wave = sea_wave(world.xz, clock) * near;
	VERTEX.y += wave.x;
	crest = wave.x;
	NORMAL = normalize(vec3(-wave.y * 1.6, 1.0, -wave.z * 1.6));
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float raw = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	behind.xyz /= behind.w;
	vec3 bed = (INV_VIEW_MATRIX * vec4(behind.xyz, 1.0)).xyz;
	float thick = max(0.0, VERTEX.z - behind.z);
	float down = max(0.0, world.y - bed.y);
	vec3 a = texture(ripples, world.xz * 0.045 + vec2(clock * 0.018, clock * 0.012)).rgb;
	vec3 b = texture(ripples, world.xz * 0.11 - vec2(clock * 0.026, clock * 0.018)).rgb;
	NORMAL_MAP = mix(a, b, 0.5);
	SPECULAR = 0.6;
	if (CAMERA_POSITION_WORLD.y < world.y - 0.05) {
		// From below: a bright, restless ceiling.
		float shine = caustic(world.xz * 0.6, clock, length(VERTEX));
		ALBEDO = mix(shallow, vec3(0.8, 1.0, 1.0), shine);
		NORMAL_MAP_DEPTH = 1.0;
		ALPHA = 0.55 + shine * 0.3;
		EMISSION = shallow * 0.12 + vec3(0.35, 0.5, 0.5) * shine;
		ROUGHNESS = 0.2;
	} else {
		float murk = 1.0 - exp(-thick * 0.16);
		// Light on the ground under shallow water.
		float body = 1.0;
		for (int i = 0; i < 8; i++) {
			body *= swimmers[i].w > 0.0 ? smoothstep(swimmers[i].w * 0.75, swimmers[i].w, distance(bed, swimmers[i].xyz)) : 1.0;
		}
		float beams = 0.6 * body * caustic(bed.xz, clock, -behind.z) * exp(-down * 0.4) * smoothstep(0.05, 0.5, down);
		// Foam where the water touches something, and lines of it that run up the beach.
		float rough = (a.r - 0.5) * 1.2;
		float touch = (1.0 - smoothstep(0.0, 0.6, thick + rough)) * 0.75 * body;
		float run = sin(down * 5.5 + clock * 1.3 + (b.r - 0.5) * 7.0);
		float lines = smoothstep(0.72, 0.98, run) * (1.0 - smoothstep(0.25, 1.5, down)) * (0.55 + b.g * 0.6) * body;
		float caps = smoothstep(0.13, 0.2, crest + (b.r - 0.5) * 0.5) * 0.16;
		float foam = clamp(max(max(touch, lines * 0.8), caps), 0.0, 1.0);
		NORMAL_MAP_DEPTH = 0.75;
		ALBEDO = mix(mix(shallow, deep, murk) + vec3(0.7, 0.9, 0.8) * beams, vec3(0.9, 1.0, 1.0), foam);
		ALPHA = clamp(murk * 0.75 + 0.3 + foam + beams * 0.35, 0.0, 0.97);
		ROUGHNESS = 0.08 + foam * 0.6;
		EMISSION = shallow * 0.05;
	}
}
