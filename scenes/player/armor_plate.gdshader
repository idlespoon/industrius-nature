shader_type spatial;

// Flight suit and hard plates on one shell. COLOR.r crosses 0.5 at a plate's border.
uniform vec3 cloth : source_color = vec3(0.13, 0.15, 0.18);
uniform vec3 plate : source_color = vec3(0.7);
uniform vec3 glow : source_color = vec3(0.3, 0.8, 1.0);
uniform float glow_power = 2.5;

varying vec3 rest;

void vertex() {
	rest = VERTEX;
}

void fragment() {
	float m = COLOR.r;
	float aa = max(fwidth(m), 0.004);
	float on_plate = smoothstep(0.5 - aa, 0.5 + aa, m);
	float line = smoothstep(0.40 - aa, 0.40 + aa, m) * (1.0 - smoothstep(0.47 - aa, 0.47 + aa, m));
	float weave = 0.9 + 0.1 * sin(rest.x * 900.0) * sin(rest.y * 900.0);
	float seam = 1.0 - 0.35 * smoothstep(0.62, 0.66, m) * (1.0 - smoothstep(0.68, 0.72, m));
	ALBEDO = mix(cloth * weave, plate * seam, on_plate);
	METALLIC = mix(0.0, 0.5, on_plate);
	ROUGHNESS = mix(0.85, 0.36, on_plate);
	EMISSION = glow * line * glow_power;
}
