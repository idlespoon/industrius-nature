// The same wind for everything that grows, so that a trunk and its leaves, and the grass below, move together.
uniform sampler2D wind_noise : repeat_enable, filter_linear;
uniform float wind = 1.0;

// How far the wind pushes a point at this height over the ground, in metres. at is where the plant stands.
vec3 gust(vec3 at, float high, float give) {
	vec2 way = normalize(vec2(1.0, 0.35));
	float slow = textureLod(wind_noise, at.xz * 0.0055 - way * TIME * 0.035, 0.0).r;
	float quick = textureLod(wind_noise, at.xz * 0.03 - way * TIME * 0.11, 0.0).r;
	float push = 0.25 + smoothstep(0.35, 0.75, slow) * 0.9 + (quick - 0.5) * 0.6;
	float sway = sin(TIME * 1.35 + dot(at.xz, vec2(0.41, 0.29))) * 0.22;
	float bend = high * high * give * wind;
	return vec3(way.x, 0.0, way.y) * (push + sway) * bend + vec3(-way.y, 0.0, way.x) * sway * bend * 0.6;
}
