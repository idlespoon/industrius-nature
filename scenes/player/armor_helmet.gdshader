shader_type spatial;
render_mode cull_disabled;

#include "res://scenes/player/worn.gdshaderinc"

// One rounded shape, painted and cut into five kinds of headgear.
uniform vec3 plate : source_color = vec3(0.8);
uniform vec3 cloth : source_color = vec3(0.1);
uniform vec3 glow : source_color = vec3(0.3, 0.8, 1.0);
uniform vec3 half_size = vec3(0.1);
uniform int kind = 0;

varying vec3 p;

void vertex() {
	p = VERTEX / half_size;
}

float inside(float d) {
	float aa = max(fwidth(d), 0.001);
	return smoothstep(-aa, aa, d);
}

void fragment() {
	vec3 color = plate;
	float metal = 0.5;
	float rough = 0.34;
	vec3 light = vec3(0.0);
	float front = p.z;
	float x = abs(p.x);
	if (kind == 0) {
		// A wide visor with a lit rim.
		float d = min(min(p.y + 0.16, 0.42 - p.y - x * 0.12), front - 0.12);
		float v = inside(d);
		color = mix(color, vec3(0.012, 0.02, 0.028), v);
		rough = mix(rough, 0.06, v);
		metal = mix(metal, 0.9, v);
		light = glow * 2.2 * inside(d + 0.035) * (1.0 - v) + glow * 0.12 * v;
		color = mix(color, cloth, inside(-0.72 - p.y));
		color = mix(color, cloth, inside(0.035 - x) * inside(p.y - 0.46));
	} else if (kind == 1) {
		// A narrow slit, a centre ridge and vents.
		float slit = min(min(p.y - 0.06, 0.2 - p.y), front - 0.2);
		light = glow * 3.2 * inside(slit);
		float brow = min(min(p.y + 0.02, 0.3 - p.y), front - 0.1);
		color = mix(color, cloth, inside(brow));
		float vent = min(min(-0.3 - p.y, p.y + 0.78), 0.3 - x) * step(0.35, front);
		color = mix(color, cloth * 0.6, inside(vent) * step(0.5, fract(p.y * 9.0)));
		color = mix(color, cloth, inside(0.05 - x) * inside(p.y - 0.32));
	} else if (kind == 2) {
		// Covers the lower face, with a lit eye band.
		float jaw = min(min(-0.12 - p.y + x * 0.1, p.y + 0.86), front + 0.1);
		float band = min(min(p.y - 0.02, 0.3 - p.y), front - 0.25);
		if (jaw < 0.0 && band < 0.0) {
			discard;
		}
		float b = step(0.0, band);
		color = mix(cloth * 1.3, vec3(0.02), b);
		light = glow * b * 1.5 + glow * 2.0 * inside(0.03 - abs(jaw - 0.05)) * step(0.0, jaw);
		rough = mix(0.5, 0.08, b);
	} else if (kind == 3) {
		// An open hood.
		float open = min(min(p.y + 0.86, 0.6 - p.y - x * 0.25), 0.72 - x) * step(0.05, front);
		if (open > 0.0 && front > 0.05) {
			discard;
		}
		color = FRONT_FACING ? cloth : cloth * 0.45;
		metal = 0.0;
		rough = 0.9;
		light = glow * 1.8 * step(-0.05, open) * step(0.1, front);
	} else {
		// Only the collar ring of the glass dome is solid.
		if (p.y > -0.68) {
			discard;
		}
		light = glow * 1.5 * step(-0.74, p.y);
	}
	// The paint is worn, visor glass and cloth are not. The shell has a seam over the crown and one around the jaw.
	float painted = 1.0 - smoothstep(0.02, 0.12, distance(color, plate));
	float gap = min(abs(p.y + 0.52), abs(p.z + 0.18) + step(p.y, -0.5));
	vec3 worn = color;
	float worn_metal = metal - 0.15;
	float worn_rough = rough + 0.1;
	worn_paint(p * half_size + 1.3, 1.0 - smoothstep(0.012, 0.05, gap), worn, worn_metal, worn_rough);
	worn = mix(worn, vec3(0.015), 1.0 - smoothstep(0.008, 0.016, gap));
	color = mix(color, worn, painted);
	metal = mix(metal, worn_metal, painted);
	rough = mix(rough, worn_rough, painted);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = color;
	METALLIC = metal;
	ROUGHNESS = rough;
	EMISSION = light;
}
