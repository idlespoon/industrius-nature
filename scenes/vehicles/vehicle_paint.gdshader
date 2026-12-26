shader_type spatial;

// A new finish on a vehicle model: colored areas take the paint, greys, glass and lamps stay as they are.

uniform sampler2D color_map : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 color : source_color = vec4(1.0);
uniform sampler2D glow_map : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 glow : source_color = vec4(0.0);
uniform float glow_energy = 1.0;
uniform vec4 paint : source_color = vec4(1.0);
uniform float metal = 0.1;
uniform float rough = 0.5;
uniform bool use_vertex_color = false;

void fragment() {
	vec3 base = texture(color_map, UV).rgb * color.rgb;
	if (use_vertex_color) {
		base *= COLOR.rgb;
	}
	float high = max(base.r, max(base.g, base.b));
	float low = min(base.r, min(base.g, base.b));
	float strong = (high - low) / max(high, 0.001);
	// Glass is teal: least red, and nearly as much green as blue. Blue bodies have less green.
	float glass = step(base.r, low + 0.001) * step(base.r * 1.6, base.b) * step(base.b * 0.62, base.g);
	float covered = smoothstep(0.25, 0.45, strong) * (1.0 - glass) * smoothstep(0.02, 0.06, high);
	vec3 coat = paint.rgb * mix(0.35, 1.0, smoothstep(0.0, 0.7, high));
	ALBEDO = mix(base, coat, covered);
	METALLIC = metal * covered;
	ROUGHNESS = mix(0.6, rough, covered);
	EMISSION = texture(glow_map, UV).rgb * glow.rgb * glow_energy;
}
