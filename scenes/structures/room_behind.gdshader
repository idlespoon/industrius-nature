shader_type spatial;
// A room behind a pane that is only a flat square: every point looks along the eye's line into a box and shows the
// wall, floor or furniture it meets there. COLOR is the light of the room and its strength, UV2 the size of the
// pane in metres, and the whole part of UV.x picks the furniture.

uniform float dark = 0.0; // outside, from 0 by day to 1 at night
varying vec3 side_way;
varying vec3 up_way;

void vertex() {
	up_way = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	side_way = cross(up_way, normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz));
}

// Soft shade around something that stands at a wall.
float near_to(vec2 p, vec2 low, vec2 high) {
	vec2 off = max(max(low - p, p - high), vec2(0.0));
	return 1.0 - 0.4 * (1.0 - smoothstep(0.0, 0.22, length(off)));
}

float inside(vec2 p, vec2 low, vec2 high) {
	vec2 soft = max(fwidth(p), vec2(0.0005));
	vec2 a = smoothstep(low - soft, low + soft, p) * (1.0 - smoothstep(high - soft, high + soft, p));
	return a.x * a.y;
}

void fragment() {
	float pick = floor(UV.x * 0.1 + 0.001);
	vec2 uv = vec2(UV.x - pick * 10.0, UV.y);
	vec3 from = vec3((uv.x - 0.5) * UV2.x, (0.5 - uv.y) * UV2.y, 0.0);
	vec3 way = vec3(-dot(VIEW, side_way), -dot(VIEW, up_way), -max(dot(VIEW, NORMAL), 0.02));

	// The box: wider and higher than the pane, with the floor well below it.
	float half_wide = UV2.x * 0.5 + 0.7;
	float top = UV2.y * 0.5 + 0.45;
	float ground = -UV2.y * 0.5 - 0.75;
	float deep = 3.0 + mod(pick, 2.0) * 0.8;
	float t_x = ((way.x > 0.0 ? half_wide : -half_wide) - from.x) / (abs(way.x) < 0.0001 ? 0.0001 : way.x);
	float t_y = ((way.y > 0.0 ? top : ground) - from.y) / (abs(way.y) < 0.0001 ? 0.0001 : way.y);
	float t_z = deep / -way.z;
	float t = min(min(t_x, t_y), t_z);
	vec3 hit = from + way * t;

	vec3 lamp = vec3(mix(-0.5, 0.5, mod(pick, 2.0)) * UV2.x * 0.7, top - 0.55, -deep * 0.55);
	vec3 paint;
	float shade_of = 1.0;
	// A place of its own on the back wall for the door or the picture, and one for the shelf.
	float narrow = half_wide / 2.2;
	float turn = mod(pick, 2.0) < 0.5 ? 1.0 : -1.0;
	float first = -0.85 * turn * narrow;
	float shelf = 0.9 * turn * narrow;
	bool door = pick < 1.5;
	if (t == t_z) { // the back wall: a door or a picture, and a shelf with things on it
		paint = vec3(0.78, 0.72, 0.64);
		vec2 p = hit.xy;
		if (door) {
			vec2 low = vec2(first - 0.42, ground);
			vec2 high = vec2(first + 0.42, ground + 2.05);
			shade_of = near_to(p, low, high);
			paint = mix(paint, vec3(0.5, 0.42, 0.34), inside(p, low - vec2(0.07, 0.0), high + 0.07));
			paint = mix(paint, vec3(0.32, 0.22, 0.15), inside(p, low, high));
			for (int i = 0; i < 2; i++) { // two panels
				float y = ground + 0.2 + float(i) * 0.95;
				paint = mix(paint, vec3(0.24, 0.16, 0.11), inside(p, vec2(first - 0.3, y), vec2(first + 0.3, y + 0.78)));
				paint = mix(paint, vec3(0.35, 0.25, 0.17), inside(p, vec2(first - 0.27, y + 0.03), vec2(first + 0.27, y + 0.75)));
			}
			paint = mix(paint, vec3(0.8, 0.7, 0.45), inside(p, vec2(first + 0.33, ground + 0.98), vec2(first + 0.38, ground + 1.06)));
		} else { // a picture of hills in a frame
			vec2 low = vec2(first - 0.46, 0.0);
			vec2 high = vec2(first + 0.46, 0.66);
			shade_of = near_to(p, low, high);
			paint = mix(paint, vec3(0.2, 0.15, 0.11), inside(p, low, high));
			vec3 scene = mix(vec3(0.75, 0.66, 0.5), vec3(0.42, 0.55, 0.6), smoothstep(0.2, 0.6, p.y));
			scene = mix(vec3(0.27, 0.36, 0.33), scene, smoothstep(-0.01, 0.01, p.y - 0.3 - 0.09 * sin(p.x * 7.0 + pick)));
			scene = mix(vec3(0.36, 0.4, 0.24), scene, smoothstep(-0.01, 0.01, p.y - 0.17 - 0.04 * sin(p.x * 11.0 + pick * 2.0)));
			paint = mix(paint, scene, inside(p, low + 0.06, high - 0.06));
		}
		shade_of *= near_to(p, vec2(shelf - 0.45, -0.8), vec2(shelf + 0.45, 0.4));
		for (int i = 0; i < 3; i++) {
			float y = -0.75 + float(i) * 0.5;
			paint = mix(paint, vec3(0.28, 0.2, 0.14), inside(p, vec2(shelf - 0.5, y - 0.04), vec2(shelf + 0.5, y)));
			paint = mix(paint, vec3(0.5, 0.37, 0.25), inside(p, vec2(shelf - 0.5, y - 0.012), vec2(shelf + 0.5, y)));
			float cell = floor((p.x - shelf) * 9.0);
			float tall = 0.14 + 0.2 * fract(sin(cell * 12.9 + float(i) * 7.3 + pick) * 437.5);
			vec3 thing = mix(vec3(0.5, 0.25, 0.18), vec3(0.2, 0.36, 0.42), fract(sin(cell * 4.7 + float(i) + pick) * 91.7));
			paint = mix(paint, thing, inside(p, vec2(shelf - 0.46, y), vec2(shelf + 0.46, y + tall)) * step(tall, 0.3));
		}
	} else if (t == t_y) {
		shade_of = way.y > 0.0 ? 1.0 : 1.0 - 0.45 * (1.0 - smoothstep(0.3, 1.1, length((hit.xz - vec2(-lamp.x * 0.8, -deep * 0.55)) * vec2(1.0, 1.6))));
		paint = way.y > 0.0 ? vec3(0.85, 0.82, 0.76) : mix(vec3(0.36, 0.25, 0.17), vec3(0.45, 0.32, 0.22), step(0.5, fract(hit.x * 2.5)));
	} else {
		paint = vec3(0.66, 0.6, 0.53);
	}
	// Light falls off from the lamp, and corners are darker.
	float near = distance(hit, lamp);
	float light = 0.28 + 1.5 / (1.0 + near * near * 0.9);
	light *= 0.72 + 0.28 * smoothstep(0.0, 0.5, min(min(half_wide - abs(hit.x), top - hit.y), min(hit.y - ground, deep + hit.z)) + (t == t_z ? 0.0 : 0.25));

	light *= shade_of;

	// Furniture stands on a flat of its own in the middle of the room: a table or a cupboard, and the hanging lamp.
	float t_f = deep * 0.55 / -way.z;
	if (t_f < t) {
		vec2 p = (from + way * t_f).xy;
		float x = -lamp.x * 0.8;
		float form = 0.0;
		vec3 wood = vec3(0.34, 0.23, 0.15);
		if (door) { // a table with a bowl, between two chairs
			for (int i = 0; i < 2; i++) {
				float c = x + (i == 0 ? -0.95 : 0.95);
				float chair = max(inside(p, vec2(c - 0.2, ground + 0.42), vec2(c + 0.2, ground + 0.48)), max(inside(p, vec2(c - 0.2, ground), vec2(c - 0.15, ground + 1.0)), inside(p, vec2(c + 0.15, ground), vec2(c + 0.2, ground + 1.0))));
				chair = max(chair, max(inside(p, vec2(c - 0.2, ground + 0.86), vec2(c + 0.2, ground + 1.0)), inside(p, vec2(c - 0.2, ground + 0.64), vec2(c + 0.2, ground + 0.72))));
				form = max(form, chair);
			}
			form = max(form, inside(p, vec2(x - 0.7, ground + 0.72), vec2(x + 0.7, ground + 0.79)));
			form = max(form, max(inside(p, vec2(x - 0.62, ground), vec2(x - 0.54, ground + 0.75)), inside(p, vec2(x + 0.54, ground), vec2(x + 0.62, ground + 0.75))));
			paint = mix(paint, wood, form);
			float bowl = inside(p, vec2(x - 0.16, ground + 0.79), vec2(x + 0.16, ground + 0.9));
			paint = mix(paint, vec3(0.62, 0.36, 0.2), bowl);
			form = max(form, bowl);
		} else { // a sofa: back, seat, arms and two cushions
			vec3 cloth = mod(pick, 2.0) < 0.5 ? vec3(0.27, 0.36, 0.38) : vec3(0.46, 0.3, 0.2);
			float back = inside(p, vec2(x - 0.85, ground + 0.12), vec2(x + 0.85, ground + 0.88));
			paint = mix(paint, cloth * 0.85, back);
			float seat = inside(p, vec2(x - 0.8, ground + 0.2), vec2(x + 0.8, ground + 0.46));
			paint = mix(paint, cloth * 1.15, seat);
			float arms = max(inside(p, vec2(x - 0.98, ground + 0.1), vec2(x - 0.78, ground + 0.62)), inside(p, vec2(x + 0.78, ground + 0.1), vec2(x + 0.98, ground + 0.62)));
			paint = mix(paint, cloth, arms);
			paint *= 1.0 - 0.5 * inside(p, vec2(x - 0.01, ground + 0.2), vec2(x + 0.01, ground + 0.86));
			float cushion = max(inside(p, vec2(x - 0.7, ground + 0.44), vec2(x - 0.36, ground + 0.74)), inside(p, vec2(x + 0.36, ground + 0.44), vec2(x + 0.7, ground + 0.74)));
			paint = mix(paint, vec3(0.55, 0.43, 0.28), cushion);
			float feet = max(inside(p, vec2(x - 0.9, ground), vec2(x - 0.82, ground + 0.12)), inside(p, vec2(x + 0.82, ground), vec2(x + 0.9, ground + 0.12)));
			paint = mix(paint, vec3(0.12), feet);
			form = max(max(back, arms), feet);
		}
		light = mix(light, 0.5 + 0.35 * smoothstep(ground, ground + 1.0, p.y), form);
		float cord = inside(p, vec2(lamp.x - 0.012, lamp.y + 0.1), vec2(lamp.x + 0.012, top));
		paint = mix(paint, vec3(0.05), cord);
		vec2 off = p - lamp.xy;
		float shade = inside(vec2(abs(off.x) + off.y * 0.7, off.y), vec2(-1.0, -0.12), vec2(0.2, 0.14));
		paint = mix(paint, vec3(1.0), shade);
		light = mix(light, 2.3, shade);
	}
	vec3 room = paint * light;
	// By day the room is dim; at night its own light shows it.
	ALBEDO = vec3(0.02, 0.03, 0.04);
	ROUGHNESS = 0.5;
	SPECULAR = 0.2;
	float day = 0.2;
	// The sky in the glass: hardly there from the front, strong at a slant, and it slides with whoever walks by.
	vec3 mirror = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float cloud = smoothstep(-0.2, 0.9, sin(mirror.x * 5.0 + mirror.y * 9.0) * 0.6 + sin(mirror.z * 7.0 - mirror.y * 4.0) * 0.4);
	vec3 sky = mix(vec3(0.34, 0.5, 0.68), vec3(0.8, 0.86, 0.9), cloud * 0.8) * mix(0.35, 1.0, smoothstep(-0.25, 0.15, mirror.y));
	float slant = 0.05 + 0.75 * pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 3.0);
	EMISSION = sky * slant * 0.6 * (1.0 - dark * 0.97) + (1.0 - slant * (1.0 - dark)) * room * mix(mix(vec3(1.0), COLOR.rgb, 0.4) * day, COLOR.rgb * (0.035 + COLOR.a), dark);
}
