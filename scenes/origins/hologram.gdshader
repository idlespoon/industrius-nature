shader_type spatial;
render_mode blend_mix, unshaded, cull_back, depth_draw_always, shadows_disabled;

// A body of light: bright at its rim, drawn in fine lines that climb, and torn into bands when it falls apart.
uniform vec3 tint : source_color = vec3(1.0, 0.5, 0.2);
uniform float flash = 0.0;
uniform float gone = 0.0;
uniform float tall = 1.5;

varying vec3 at;

float roll(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float band = floor(world.y * 14.0);
	float slip = (roll(band + floor(TIME * 9.0)) - 0.5) * (gone * 1.3 + flash * 0.12);
	// A small glitch now and then, so that nobody takes it for a real one.
	slip += (step(0.985, roll(band * 3.1 + floor(TIME * 5.0))) * 0.05);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(slip, 0.0, 0.0, 0.0)).xyz;
	at = world;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.8);
	float near = clamp(1.0 - length(VERTEX) / 22.0, 0.0, 1.0);
	float lines = mix(0.8, 0.55 + 0.45 * smoothstep(0.25, 0.75, abs(fract(at.y * 34.0 - TIME * 0.7) - 0.5) * 2.0), near);
	float sweep = smoothstep(0.93, 1.0, fract(at.y * 0.45 - TIME * 0.33));
	float torn = step(gone * 1.05, roll(floor(at.y * 26.0) + floor(at.x * 9.0)));
	float light = (0.22 + rim * 0.95 + sweep * 0.35) * lines;
	ALBEDO = mix(tint, vec3(1.0), clamp(flash * 0.75 + rim * 0.15, 0.0, 1.0)) * (1.35 + flash * 1.4);
	ALPHA = clamp(light + flash * 0.35, 0.0, 1.0) * torn * (1.0 - gone * 0.6);
}
