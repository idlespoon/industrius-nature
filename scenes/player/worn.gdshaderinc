// Paint that has seen use: chips along edges, scratches, grime in the hollows, and bumps from a height in metres.

float worn_hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float worn_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(worn_hash(i), worn_hash(i + vec3(1, 0, 0)), f.x), mix(worn_hash(i + vec3(0, 1, 0)), worn_hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(worn_hash(i + vec3(0, 0, 1)), worn_hash(i + vec3(1, 0, 1)), f.x), mix(worn_hash(i + vec3(0, 1, 1)), worn_hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// at is the place on the piece in metres, edge is 1 on a border and 0 away from it.
void worn_paint(vec3 at, float edge, inout vec3 color, inout float metal, inout float rough) {
	float big = worn_noise(at * 14.0);
	float fine = worn_noise(at * 70.0) * 0.6 + worn_noise(at * 160.0) * 0.4;
	float chip = smoothstep(0.86, 0.94, fine * 0.62 + edge * 0.42 + big * 0.2);
	float scratch = smoothstep(0.93, 0.97, worn_noise(vec3(at.x * 30.0 + at.y * 22.0, at.y * 260.0 - at.x * 190.0, at.z * 30.0))) * smoothstep(0.5, 0.7, big);
	float bare = clamp(chip + scratch * 0.55, 0.0, 1.0);
	float grime = smoothstep(0.35, 0.8, worn_noise(at * 6.0) * 0.65 + worn_noise(at * 23.0) * 0.35);
	float dull = dot(color, vec3(0.3, 0.59, 0.11));
	color = mix(vec3(dull), color, 0.82) * mix(1.04, 0.66, grime * 0.8);
	color = mix(color, vec3(0.36, 0.34, 0.32), bare);
	metal = mix(metal, 0.85, bare);
	rough = clamp(mix(rough + grime * 0.28 + (fine - 0.5) * 0.14, 0.42, bare), 0.05, 1.0);
}

// Tilts a normal in view space by the slope of a height in metres.
vec3 worn_bump(vec3 view_at, vec3 normal, float height) {
	vec3 dx = dFdx(view_at);
	vec3 dy = dFdy(view_at);
	vec3 a = cross(dy, normal);
	vec3 b = cross(normal, dx);
	float det = dot(dx, a);
	vec3 slope = sign(det) * (dFdx(height) * a + dFdy(height) * b);
	return normalize(abs(det) * normal - slope);
}
