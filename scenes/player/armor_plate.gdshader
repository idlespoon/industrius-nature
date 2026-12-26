shader_type spatial;

#include "res://scenes/player/worn.gdshaderinc"

// Flight suit and hard plates on one shell. COLOR.r crosses 0.5 at a plate's border. UV and UV2.x hold the place on the
// body in its rest pose, in metres, because the vertices themselves have already moved with the bones.
uniform vec3 cloth : source_color = vec3(0.13, 0.15, 0.18);
uniform vec3 plate : source_color = vec3(0.7);
uniform vec3 glow : source_color = vec3(0.3, 0.8, 1.0);
uniform float glow_power = 2.5;
uniform int part = 0; // 0 chest, 1 arms, 2 legs
uniform float lit_from = 1.2; // chest: light only above this height
uniform vec2 neck = vec2(1000.0, 0.0); // height and depth at the neck: above a slanted line there the cloth ends

void fragment() {
	if (UV.y + (UV2.x - neck.y) * 0.5 > neck.x && abs(UV.x) < 0.13) {
		discard;
	}
	vec3 at = vec3(UV, UV2.x);
	float m = COLOR.r;
	float aa = max(fwidth(m), 0.004);
	float on_plate = smoothstep(0.5 - aa, 0.5 + aa, m);
	float line = smoothstep(0.40 - aa, 0.40 + aa, m) * (1.0 - smoothstep(0.47 - aa, 0.47 + aa, m));
	// Light is rare: the chest, and the guard on the left forearm. Every other border is a dark gap.
	float lit = part == 0 ? step(lit_from, at.y) * step(0.0, at.z) : (part == 1 ? step(0.0, at.x) : 0.0);
	// Plates are made of pieces.
	float way = part == 1 ? abs(at.x) : at.y;
	float cell = abs(fract(way / 0.094 + 0.2) - 0.5) * 0.094;
	float gap = (0.047 - cell);
	float joint = (1.0 - smoothstep(0.0011, 0.0011 + max(fwidth(way), 0.0004), gap)) * smoothstep(0.58, 0.62, m);
	float seam = smoothstep(0.62, 0.66, m) * (1.0 - smoothstep(0.68, 0.72, m));
	float edge = (1.0 - smoothstep(0.5, 0.63, m)) + (1.0 - smoothstep(0.001, 0.006, gap)) * 0.7;
	vec3 paint = plate * (1.0 - 0.3 * seam);
	float metal = 0.35;
	float rough = 0.46;
	worn_paint(at, clamp(edge, 0.0, 1.0) * on_plate, paint, metal, rough);
	paint = mix(paint, vec3(0.015), joint * 0.85);
	float close = 1.0 - smoothstep(0.0003, 0.0012, fwidth(at.y) + fwidth(at.x) + fwidth(at.z));
	float ribs = sin((part == 1 ? abs(at.x) : at.y) * 520.0) * 0.5 + 0.5;
	vec3 under = cloth * (0.78 + 0.3 * worn_noise(at * 9.0)) * mix(1.0, 0.75 + 0.4 * ribs, 0.6 * close);
	under = mix(under, vec3(0.012), line * (1.0 - lit) * 0.8);
	ALBEDO = mix(under, paint, on_plate);
	METALLIC = mix(0.0, metal, on_plate);
	ROUGHNESS = mix(0.88, rough, on_plate);
	float height = on_plate * 0.0016 - joint * 0.0014 - seam * 0.0005 * on_plate + (1.0 - on_plate) * ribs * 0.0007 * close;
	NORMAL = worn_bump(VERTEX, NORMAL, height);
	// Where the body is flat a border would become a wide patch of light.
	float steep = fwidth(m) / max(length(vec3(fwidth(at.x), fwidth(at.y), fwidth(at.z))), 0.00001);
	EMISSION = glow * line * glow_power * lit * smoothstep(2.5, 6.5, steep);
}
