shader_type spatial;

#include "res://scenes/player/worn.gdshaderinc"

// Solid parts that sit on armor: shoulder guards and the pack.
uniform vec3 plate : source_color = vec3(0.7);
uniform vec3 size = vec3(1.0); // turns the mesh's own units into metres

varying vec3 at;

void vertex() {
	at = VERTEX * size;
}

void fragment() {
	vec3 color = plate;
	float metal = 0.35;
	float rough = 0.46;
	// Where the shape turns quickly there is an edge.
	float bend = clamp(length(fwidth(NORMAL)) / max(length(fwidth(VERTEX)), 0.0001) * 0.012, 0.0, 1.0);
	worn_paint(at + 3.7, bend * 0.8, color, metal, rough);
	ALBEDO = color;
	METALLIC = metal;
	ROUGHNESS = rough;
}
