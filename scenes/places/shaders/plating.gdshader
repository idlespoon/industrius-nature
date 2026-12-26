shader_type spatial;
render_mode cull_disabled;

// The skin of a great old ship: plates in rows, seams, rivets, and rust that has run down from them.
// UV is in metres: along the hull, and up over it.

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 clean : source_color = vec3(0.5, 0.48, 0.45);
uniform vec3 rust : source_color = vec3(0.34, 0.14, 0.07);
uniform vec2 plate = vec2(3.0, 1.7);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 at = UV / plate;
	float row = floor(at.y);
	at.x += 0.5 * mod(row, 2.0);
	vec2 cell = vec2(floor(at.x), row);
	vec2 in_plate = fract(at);
	vec2 edge = min(in_plate, 1.0 - in_plate) * plate; // metres from the nearest seam
	float near = min(edge.x, edge.y);
	float soft = max(fwidth(UV.x) + fwidth(UV.y), 0.004);
	float seam = 1.0 - smoothstep(0.025, 0.025 + soft + 0.02, near);
	seam *= clamp(0.12 / soft, 0.0, 1.0); // seams melt away in the distance instead of flickering
	float tone = hash(cell);
	float dirt = texture(grain, UV * 0.045).r;
	float fine = texture(grain, UV * 0.31).r;
	// Streaks hang from the upper seam of a plate and get thinner on the way down.
	float strand = texture(grain, vec2(UV.x * 0.42 + tone, UV.y * 0.02)).r;
	float down = 1.0 - in_plate.y;
	float run = smoothstep(0.5, 0.75, strand) * (1.0 - smoothstep(0.1, 0.95, down));
	float eaten = smoothstep(0.52, 0.72, dirt * 0.75 + fine * 0.25 + (tone - 0.5) * 0.22);
	float rusty = clamp(eaten * 0.85 + run * 0.6 + (1.0 - smoothstep(0.0, 0.22, near)) * 0.25 * fine, 0.0, 1.0);
	vec3 paint = clean * (0.82 + 0.3 * tone) * (0.88 + 0.24 * fine);
	if (tone > 0.93) {
		paint *= 0.45; // a plate that was mended
	}
	vec3 look = mix(paint, rust * (0.75 + 0.6 * fine), rusty);
	vec2 rivet = vec2(mod(UV.x, 0.42) - 0.21, edge.y - 0.12);
	float head = (1.0 - smoothstep(0.022, 0.034, length(rivet))) * clamp(0.02 / soft, 0.0, 1.0);
	ALBEDO = mix(look, look * 0.25, seam) + head * 0.08;
	METALLIC = 0.45 * (1.0 - rusty);
	ROUGHNESS = mix(0.5, 0.92, rusty);
}
