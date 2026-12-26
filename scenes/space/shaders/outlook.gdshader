shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled;
// Behind a ship's windows: the landing site as a camera outside sees it, or haze that clears into space.

uniform sampler2D picture : filter_linear, repeat_disable;
uniform vec3 veil_color : source_color = vec3(0.0);
uniform float veil = 0.0;
uniform float live = 0.0;

void fragment() {
	vec3 seen = texture(picture, SCREEN_UV).rgb;
	ALBEDO = mix(veil_color, seen, live);
	ALPHA = max(live, veil);
}
