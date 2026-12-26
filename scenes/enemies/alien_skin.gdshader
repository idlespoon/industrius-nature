shader_type spatial;

// Turns the bright creature atlas into dark chitin. White eyes become lights.
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform vec3 glow : source_color = vec3(0.5, 1.0, 0.4);

void fragment() {
	vec3 c = texture(atlas, UV).rgb;
	float high = max(c.r, max(c.g, c.b));
	float low = min(c.r, min(c.g, c.b));
	float eye = step(0.55, low);
	float light = dot(c, vec3(0.3, 0.6, 0.1));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = mix(mix(vec3(0.03, 0.028, 0.045), glow * 0.16, clamp(light * 1.6 + (high - low) * 0.2, 0.0, 1.0)), vec3(0.0), eye);
	METALLIC = 0.35;
	ROUGHNESS = 0.28;
	// Pale markings on the hide glow faintly in slow waves, so that the creature can be made out at night.
	float marks = smoothstep(0.28, 0.6, light) * (0.65 + 0.35 * sin(TIME * 1.7 + UV.x * 9.0));
	EMISSION = glow * (eye * 3.5 + rim * 0.9 + marks * 0.4 + 0.035);
}
