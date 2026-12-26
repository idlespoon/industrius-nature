shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_always;
// A sea of clouds: slow swells seen from above, and a dark lid from below.

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 crest : source_color = vec3(1.0, 0.95, 0.9);
uniform vec3 hollow : source_color = vec3(0.62, 0.6, 0.74);
varying vec3 at;
varying float high;

float cloud(vec2 p) {
	float t = TIME * 0.0016;
	float a = textureLod(noise_tex, p * 0.0042 + vec2(t, t * 0.4), 1.0).r;
	float b = textureLod(noise_tex, p * 0.013 - vec2(t * 1.6, -t), 1.0).r;
	float c = textureLod(noise_tex, p * 0.041 + vec2(-t, t * 3.0), 0.0).r;
	return a * 0.6 + b * 0.28 + c * 0.12;
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	high = cloud(world.xz);
	VERTEX.y += (high - 0.5) * 6.0;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float h = cloud(at.xz);
	float e = 1.2;
	vec3 n = normalize(vec3((h - cloud(at.xz + vec2(e, 0.0))) * 9.0, e, (h - cloud(at.xz + vec2(0.0, e))) * 9.0));
	vec3 col = mix(hollow, crest, smoothstep(0.36, 0.6, h));
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 there = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float gap = -there.z / there.w + VERTEX.z;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALPHA = clamp(gap * 0.22, 0.0, 1.0) * 0.98;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (!FRONT_FACING) { // the lid
		col = vec3(0.05, 0.06, 0.085) * (0.6 + h);
		NORMAL = -NORMAL;
	} else {
		BACKLIGHT = vec3(0.35, 0.3, 0.28);
	}
	ALBEDO = col;
}
