shader_type spatial;
// What a window shows from inside a room: sky, clouds and far hills by the way one looks, so that all windows of a
// house agree with each other and the view slides as people walk by.

uniform float dark = 0.0; // outside, from 0 by day to 1 at night

float wave(float a, float seed) {
	return sin(a * 3.0 + seed) * 0.5 + sin(a * 7.0 + seed * 2.3) * 0.3 + sin(a * 17.0 + seed * 4.1) * 0.13;
}

// The tops of a row of firs, each with a height of its own.
float firs(float a, float many, float seed) {
	float along = (a / 6.2832 + 0.5) * many + seed;
	float own = fract(sin(floor(along) * 12.9898 + seed) * 43758.5453);
	float across = abs(fract(along) - 0.5) * 2.0;
	return (0.35 + 0.65 * own) * (1.0 - across * 0.8);
}

void fragment() {
	vec3 way = (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz;
	float a = atan(way.x, way.z);
	float up = way.y / max(length(way.xz), 0.001);
	float soft = fwidth(up) + 0.003;
	vec3 sky = mix(vec3(0.62, 0.76, 0.88), vec3(0.2, 0.42, 0.72), clamp(up * 1.4, 0.0, 1.0));
	float cloud = wave(a, 1.0) + sin(up * 21.0 + a * 4.0) * 0.45 + sin(up * 47.0 - a * 9.0) * 0.2;
	sky = mix(sky, vec3(0.93, 0.94, 0.95), smoothstep(0.1, 0.9, cloud) * 0.6);
	vec3 night = mix(vec3(0.035, 0.05, 0.09), vec3(0.008, 0.012, 0.03), clamp(up * 1.6, 0.0, 1.0));
	vec3 view = mix(sky, night, dark);
	float light = mix(1.0, 0.05, dark);
	float far = 0.1 + 0.05 * wave(a, 0.0);
	view = mix(view, mix(vec3(0.4, 0.5, 0.58), vec3(0.27, 0.36, 0.42), clamp(up * 8.0, 0.0, 1.0)) * light, 1.0 - smoothstep(far - soft, far + soft, up));
	float wood = 0.012 + 0.01 * wave(a, 2.0) + 0.032 * firs(a, 170.0, 3.0);
	view = mix(view, vec3(0.2, 0.3, 0.27) * light, 1.0 - smoothstep(wood - soft, wood + soft, up));
	wood = -0.004 + 0.012 * wave(a, 5.0) + 0.04 * firs(a, 113.0, 8.0);
	view = mix(view, vec3(0.1, 0.17, 0.11) * light, 1.0 - smoothstep(wood - soft, wood + soft, up));
	// A meadow in front, paler with the distance, with swells in it.
	float edge = -0.018 + 0.006 * wave(a, 7.0);
	float swell = sin(1.4 / (0.06 - min(up, 0.0)) + a * 5.0) * 0.5 + 0.5;
	vec3 land = mix(vec3(0.33, 0.37, 0.13), vec3(0.42, 0.46, 0.24), smoothstep(-0.4, 0.0, up)) * (0.85 + 0.2 * swell);
	view = mix(view, land * light, 1.0 - smoothstep(edge - soft, edge + soft, up));
	ALBEDO = vec3(0.02);
	ROUGHNESS = 0.15;
	EMISSION = view * mix(0.6, 1.0, dark);
}
