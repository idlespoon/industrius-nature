shader_type spatial;
render_mode cull_disabled;
// Grass, pebbles and small plants round the eye. Tiles of them move along with the player; this puts every one on
// the ground, leaves out those that do not belong there and lets them shrink into the ground far away.
#include "wind.gdshaderinc"

uniform sampler2D land_tex : filter_nearest, repeat_disable; // height, how much grows here, wear
uniform vec2 land_from; // the world position of the first point
uniform float land_step = 1.0;
uniform vec3 root : source_color = vec3(0.09, 0.12, 0.03);
uniform vec3 tip : source_color = vec3(0.3, 0.38, 0.1);
uniform vec3 tip_two : source_color = vec3(0.42, 0.4, 0.16);
uniform sampler2D patch_noise : repeat_enable, filter_linear_mipmap;
uniform float fill = 1.0; // how much of the places is taken
uniform float clump = 0.5; // 0 evenly spread, 1 only in patches
uniform float patch_size = 0.02;
uniform float patch_shift = 0.0;
uniform float gone_from = 30.0;
uniform float gone_at = 46.0;
uniform float near_from = 0.0;
uniform float tall = 1.0;
uniform float give = 0.5;
uniform float steepest = 0.75; // the least upright ground it stands on
uniform float stone = 0.0; // 1 for things that do not bend and stand on bare ground
uniform float low_at = -10000.0; // the water line
uniform vec4 built[64]; // ground that something stands on: middle x, middle z, half width, half depth
uniform vec2 built_turn[64]; // cosine and sine of how it is turned
uniform int built_count = 0;
uniform float textured = 0.0;
uniform float paired = 0.0; // petals have a picture of their own, marked red
uniform sampler2D picture_two : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 tone;
varying float up_blade;
varying float dry;
varying vec3 own;
varying vec3 spot;

vec3 land(ivec2 c) {
	return texelFetch(land_tex, clamp(c, ivec2(0), textureSize(land_tex, 0) - 1), 0).rgb;
}

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 r = fract(sin(vec3(dot(at.xz, vec2(12.9898, 78.233)), dot(at.xz, vec2(39.346, 11.135)), dot(at.xz, vec2(73.156, 52.235)))) * vec3(4375.85453, 2345.678, 5678.123));
	vec2 g = (at.xz - land_from) / land_step;
	ivec2 c = ivec2(floor(g));
	vec2 f = g - vec2(c);
	vec3 a = land(c);
	vec3 b = land(c + ivec2(1, 0));
	vec3 d = land(c + ivec2(0, 1));
	vec3 e = land(c + ivec2(1, 1));
	float y;
	vec2 slope;
	if (f.x + f.y <= 1.0) {
		y = a.x + (b.x - a.x) * f.x + (d.x - a.x) * f.y;
		slope = vec2(b.x - a.x, d.x - a.x);
	} else {
		y = e.x + (d.x - e.x) * (1.0 - f.x) + (b.x - e.x) * (1.0 - f.y);
		slope = vec2(e.x - d.x, e.x - b.x);
	}
	vec3 up = normalize(vec3(-slope.x, land_step, -slope.y));
	float grows = mix(mix(a.y, b.y, f.x), mix(d.y, e.y, f.x), f.y);
	float worn = mix(mix(a.z, b.z, f.x), mix(d.z, e.z, f.x), f.y);
	float patchy = textureLod(patch_noise, at.xz * patch_size + patch_shift, 0.0).r;
	float want = fill * mix(1.0, smoothstep(0.42, 0.62, patchy), clump) * (stone > 0.5 ? mix(0.55, 1.0, 1.0 - grows) * step(0.02, worn) : grows);
	float far = distance(vec3(at.x, y, at.z), MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	// The last ones thin out one by one, and each sinks away slowly.
	float edge = mix(gone_from, gone_at, r.z);
	float show = step(r.x, want) * smoothstep(edge, edge - 5.0, far) * smoothstep(steepest, steepest + 0.06, up.y + (r.y - 0.5) * 0.06) * step(low_at + 0.15, y);
	for (int i = 0; i < built_count; i++) {
		vec2 off = at.xz - built[i].xy;
		off = vec2(off.x * built_turn[i].x - off.y * built_turn[i].y, off.x * built_turn[i].y + off.y * built_turn[i].x);
		if (abs(off.x) < built[i].z && abs(off.y) < built[i].w) show = 0.0;
	}
	if (near_from > 0.0) show *= smoothstep(near_from - 4.0, near_from + 4.0, far + r.z * 4.0);
	float size = (0.65 + 0.7 * r.y) * mix(0.7, 1.15, patchy) * tall;
	own = COLOR.rgb;
	up_blade = clamp(UV2.y, 0.0, 1.0);
	mat3 turned = mat3(MODEL_MATRIX);
	vec3 p = turned * VERTEX * size * show;
	float high = max(p.y, 0.0);
	// Upright mostly, but leaning a little with the slope.
	vec3 stem = normalize(mix(vec3(0.0, 1.0, 0.0), up, stone > 0.5 ? 0.9 : 0.35));
	p = p.x * normalize(cross(stem, vec3(0.0, 0.0, 1.0))) + stem * p.y + p.z * normalize(cross(vec3(1.0, 0.0, 0.0), stem));
	vec3 push = vec3(0.0);
	if (stone < 0.5) {
		push = gust(at, 1.0, 1.0) * high * give;
		// Feet and hulls part the grass a little.
		vec3 away = at - MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
		float near = 1.0 - smoothstep(0.3, 1.1, length(away.xz));
		push += vec3(away.x, 0.0, away.z) * near * high * 0.5;
		push.y -= dot(push, push) * 0.6;
	}
	vec3 world = vec3(at.x, y - (1.0 - up.y) * 0.25 * (1.0 - stone), at.z) + p + push;
	if (show <= 0.001) world = vec3(at.x, y - 5.0, at.z);
	spot = world;
	VERTEX = (world - at) * turned; // squares are only turned and moved
	vec3 n = stone > 0.5 ? normalize(turned * NORMAL) : normalize(up * 1.6 + turned * NORMAL * 0.55);
	NORMAL = normalize(n * turned);
	dry = smoothstep(0.35, 0.75, textureLod(patch_noise, at.xz * 0.013 + 0.37, 0.0).r + (r.z - 0.5) * 0.25);
	tone = mix(tip, tip_two, dry) * mix(0.8, 1.18, r.x);
}

void fragment() {
	vec3 col = mix(root, tone, pow(clamp(up_blade, 0.0, 1.0), 0.75));
	if (textured > 0.5) {
		bool petal = paired > 0.5 && own.r > 0.5;
		vec4 leaf = petal ? texture(picture_two, UV) : texture(picture, UV);
		if (leaf.a < 0.35) discard;
		float light = dot(leaf.rgb, vec3(0.3, 0.6, 0.1));
		col = stone > 0.5 ? leaf.rgb : mix(leaf.rgb, tone * min(light * 4.0, 1.15), 0.75) * mix(0.5, 1.0, up_blade);
		if (petal) col = leaf.rgb;
	}
	if (stone > 0.5) { // speckled, with paler tops
		float speck = texture(patch_noise, spot.xz * 1.7 + spot.y * 0.9).r * 0.6 + texture(patch_noise, spot.zy * 5.3).r * 0.4;
		col = mix(root, tone, 0.35 + 0.65 * up_blade) * (0.45 + speck * 1.15);
	}
	ALBEDO = col;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = stone > 0.5 ? 0.92 : 0.7;
	SPECULAR = stone > 0.5 ? 0.25 : 0.12 * up_blade;
	AO = mix(0.75, 1.0, up_blade);
	AO_LIGHT_AFFECT = 0.4;
	if (stone < 0.5) BACKLIGHT = col * vec3(0.9, 1.0, 0.4) * up_blade * 0.7;
}
