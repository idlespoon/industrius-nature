extends RefCounted

## The uncharted frontier: star systems and planets that nobody drew. Everything about them follows from their
## number, so the same planet is the same for every player and after every restart, and nothing has to be sent or
## saved. This file only decides what a world is; scenes/places/wild.gd builds one when a ship arrives, and
## net/wilds.gd decides when.

const SYSTEMS := 48
const SPOTS: Array[Vector3] = [Vector3(0, 0, 6000), Vector3(1500, 0, 6000), Vector3(3000, 0, 6000), Vector3(4500, 0, 6000)] ## Where a world lies while somebody is on it.
const NOWHERE := Vector3(-9000000, 0, 0)

const FIRST := ["Al", "Bel", "Cor", "Dra", "Er", "Fen", "Gal", "Hes", "Ix", "Jun", "Kar", "Lor", "Mer", "Nax", "Or", "Pel", "Qui", "Ras", "Sol", "Tir", "Um", "Var", "Wen", "Xan", "Yl", "Zer", "Tha", "Bri", "Ost", "Cael"]
const MIDDLE := ["a", "e", "i", "o", "u", "ae", "ia", "or", "en", "ath", "un", "is", "ar", "el", "om"]
const LAST := ["dis", "ra", "thus", "mir", "vex", "lon", "nea", "ros", "tis", "dun", "phar", "vane", "x", "goth", "lume", "rin", "bos", "tara", "mond", "zar"]

## What a kind of world is made of. Hues run from 0 to 1. ground, sky and glow are [hue, spread, saturation, value].
const KINDS := {
	"verdant": {"word": "Verdant world", "ground": [0.27, 0.09, 0.5, 0.34], "sky": [0.56, 0.1, 0.55, 0.72], "plant": [0.3, 0.2, 0.6, 0.45], "glow": [0.12, 0.5, 0.6, 1.0],
		"form": "hills", "relief": 19.0, "sea": [0.52, 0.06, 0.6, 0.35, 0.05], "air": 1.0, "fog": 0.0026, "sun": 1.7, "ambient": 0.75, "plants": 150, "species": 4,
		"props": ["Tree_Blob_1", "Tree_Blob_2", "Tree_Swirl_1", "Tree_Spiral_2", "Bush_1", "Bush_3", "Grass_1", "Grass_2", "Plant_2"], "ore": {"iron_deposit": 7, "copper_deposit": 6, "tree": 16, "lumen_growth": 3},
		"foes": ["gnasher", "skitter", "drifter_moth"], "sound": "night", "grains": 500, "storm": 0.4, "beasts": 4,
		"note": "Mild air, deep growth. Something large moved when you arrived."},
	"scorched": {"word": "Scorched world", "ground": [0.03, 0.03, 0.35, 0.13], "sky": [0.03, 0.03, 0.75, 0.42], "plant": [0.02, 0.05, 0.6, 0.2], "glow": [0.06, 0.03, 0.9, 1.0],
		"form": "ridges", "relief": 21.0, "sea": [0.05, 0.02, 0.9, 1.0, 2.6], "air": 0.9, "fog": 0.0052, "sun": 1.5, "ambient": 0.7, "plants": 40, "species": 2, "vein": 0.9, "hazard": "heat",
		"props": ["Tree_Lava_1", "Tree_Lava_2", "Tree_Lava_3"], "ore": {"iron_deposit": 12, "cobalt_deposit": 8, "copper_deposit": 7},
		"foes": ["watcher", "gnasher", "strider"], "sound": "wind", "grains": 1100, "storm": 1.2, "beasts": 1,
		"note": "Rock that never quite cooled. The ore is rich, and your suit will not last here for ever."},
	"glacial": {"word": "Frozen world", "ground": [0.57, 0.05, 0.12, 0.82], "sky": [0.55, 0.12, 0.35, 0.6], "plant": [0.55, 0.1, 0.35, 0.6], "glow": [0.5, 0.12, 0.6, 1.0],
		"form": "hills", "relief": 24.0, "sea": [0.56, 0.03, 0.5, 0.6, 0.1], "air": 0.85, "fog": 0.0048, "sun": 1.3, "ambient": 0.68, "plants": 50, "species": 2, "vein": 0.5, "hazard": "cold",
		"props": ["Tree_Floating_1", "Tree_Floating_2", "Tree_Floating_3", "Bush_2"], "ore": {"cryo_deposit": 8, "iron_deposit": 7, "cobalt_deposit": 4},
		"foes": ["shellback", "gnasher", "watcher"], "sound": "wind", "grains": 1900, "storm": 1.6, "beasts": 3,
		"note": "Snow over old ice. By night the cold goes through any glove."},
	"toxic": {"word": "Toxic world", "ground": [0.2, 0.06, 0.45, 0.2], "sky": [0.18, 0.05, 0.6, 0.5], "plant": [0.78, 0.15, 0.5, 0.35], "glow": [0.24, 0.06, 0.8, 1.0],
		"form": "pools", "relief": 13.0, "sea": [0.23, 0.04, 0.85, 0.7, 0.9], "air": 0.95, "fog": 0.0085, "sun": 1.0, "ambient": 0.75, "plants": 110, "species": 4, "hazard": "toxic",
		"props": ["Tree_Spiral_1", "Tree_Spiral_3", "Plant_1", "Plant_3", "Tree_Swirl_2"], "ore": {"copper_deposit": 9, "lumen_growth": 8, "scrap_pile": 5},
		"foes": ["skitter", "drifter_moth", "gnasher"], "sound": "night", "grains": 1500, "storm": 0.8, "beasts": 5,
		"note": "The air is alive, and it does not agree with you. Resin grows here in armfuls."},
	"dunes": {"word": "Desert world", "ground": [0.09, 0.05, 0.5, 0.62], "sky": [0.08, 0.5, 0.35, 0.75], "plant": [0.12, 0.2, 0.4, 0.4], "glow": [0.1, 0.4, 0.7, 1.0],
		"form": "dunes", "relief": 13.0, "air": 1.0, "fog": 0.0034, "sun": 2.1, "ambient": 0.75, "plants": 45, "species": 3, "hazard": "heat",
		"props": ["Tree_Spikes_1", "Tree_Spikes_2", "Grass_3"], "ore": {"cobalt_deposit": 7, "copper_deposit": 9, "scrap_pile": 9},
		"foes": ["raider", "stinger", "raider_gunner"], "sound": "wind", "grains": 1500, "storm": 1.8, "beasts": 2,
		"note": "Sand that walks. People came here once, and left in a hurry."},
	"shard": {"word": "Crystal world", "ground": [0.7, 0.3, 0.3, 0.24], "sky": [0.72, 0.3, 0.6, 0.2], "plant": [0.6, 0.4, 0.6, 0.6], "glow": [0.6, 0.45, 0.65, 1.0],
		"form": "terraces", "relief": 26.0, "air": 0.55, "stars": 1.0, "fog": 0.0028, "sun": 1.2, "ambient": 0.85, "plants": 30, "species": 2, "vein": 1.1,
		"props": ["Tree_Light_1", "Tree_Light_2"], "ore": {"lunite_deposit": 9, "cryo_deposit": 5, "cobalt_deposit": 4}, "crystals": 26,
		"foes": ["watcher", "void_adept", "drifter_moth"], "sound": "night", "grains": 700, "storm": 0.4, "beasts": 2,
		"note": "It rings when you walk on it. The survey stopped after one page."},
	"fungal": {"word": "Fungal world", "ground": [0.9, 0.12, 0.3, 0.24], "sky": [0.85, 0.12, 0.4, 0.45], "plant": [0.95, 0.4, 0.5, 0.6], "glow": [0.48, 0.3, 0.7, 1.0],
		"form": "hills", "relief": 16.0, "sea": [0.8, 0.1, 0.5, 0.2, 0.15], "air": 0.9, "stars": 0.3, "fog": 0.006, "sun": 1.1, "ambient": 0.85, "plants": 160, "species": 5, "caps": true,
		"props": ["Plant_1", "Plant_2", "Bush_3", "Tree_Blob_3"], "ore": {"lumen_growth": 8, "iron_deposit": 6, "copper_deposit": 6},
		"foes": ["skitter", "gnasher", "drifter_moth"], "sound": "night", "grains": 1300, "storm": 0.5, "beasts": 5,
		"note": "Caps as wide as houses. It is one plant. All of it."},
	"husk": {"word": "Dead moon", "ground": [0.08, 0.5, 0.08, 0.36], "sky": [0.6, 0.4, 0.4, 0.03], "plant": [0.1, 0.1, 0.1, 0.3], "glow": [0.55, 0.5, 0.6, 1.0],
		"form": "craters", "relief": 15.0, "air": 0.0, "stars": 1.0, "fog": 0.0006, "sun": 2.1, "ambient": 0.5, "plants": 0, "species": 0, "hazard": "cold",
		"props": [], "ore": {"lunite_deposit": 8, "iron_deposit": 12, "scrap_pile": 9},
		"foes": ["watcher", "stinger", "strider"], "sound": "suit", "grains": 0, "storm": 0.0, "beasts": 0,
		"note": "No air and no sound. Somebody has been here before you, a long time before you."},
}
const HAZARD_WORDS := {"heat": "Extreme heat", "cold": "Extreme cold", "toxic": "Toxic air"}


## Adds every frontier system to the star map and every frontier world to the list of sites.
static func chart(sites: Dictionary, systems: Dictionary, order: Array) -> void:
	var known: Array[Vector2] = []
	for id: String in systems:
		known.append(systems[id].star)
	var middle := Vector2(0.4, -1.8)
	var made := 0
	var step := 0
	while made < SYSTEMS and step < 400:
		# A spiral, so that every star has others in reach of a tank of fuel.
		var out := 7.5 + 3.05 * sqrt(float(step))
		var star := middle + Vector2.from_angle(step * 2.39996) * out
		step += 1
		var rng := _rng(step * 7919)
		star += Vector2(rng.randf_range(-1.1, 1.1), rng.randf_range(-1.1, 1.1))
		if known.any(func(other: Vector2) -> bool: return other.distance_to(star) < 3.0):
			continue
		known.append(star)
		_system(made, star.snapped(Vector2.ONE * 0.1), rng, sites, systems, order)
		made += 1


static func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


static func _name(rng: RandomNumberGenerator) -> String:
	var word: String = FIRST[rng.randi() % FIRST.size()] + MIDDLE[rng.randi() % MIDDLE.size()]
	if rng.randf() < 0.35:
		word += LAST[rng.randi() % LAST.size()].left(1) + MIDDLE[rng.randi() % MIDDLE.size()]
	return word + LAST[rng.randi() % LAST.size()]


static func _system(number: int, star: Vector2, rng: RandomNumberGenerator, sites: Dictionary, systems: Dictionary, order: Array) -> void:
	var id := "far_%d" % number
	var far := star.distance_to(Vector2.ZERO)
	var label := _name(rng)
	var tone := Color.from_hsv([0.02, 0.08, 0.12, 0.58, 0.62, 0.8][rng.randi() % 6], rng.randf_range(0.15, 0.5), 1.0)
	var bodies := {}
	var count := 2 + rng.randi() % 2
	var kinds := KINDS.keys()
	for i in count:
		var site := "%s_%d" % [id, i]
		# Neighbours differ: each system goes on in the list where the one before it stopped.
		var kind: String = kinds[(number * 3 + i * 5 + rng.randi() % 2) % kinds.size()]
		var name := "%s %s" % [label, ["I", "II", "III"][i]] if rng.randf() < 0.5 else _name(rng)
		var spec: Dictionary = KINDS[kind]
		var level := clampi(4 + int(far * 0.45) + i, 5, 20)
		var note := "%s, level %d. %s" % [spec.word, level, spec.note]
		if spec.has("hazard"):
			note += " Warning: %s." % str(HAZARD_WORDS[spec.hazard]).to_lower()
		sites[site] = {"name": name, "system": id, "body": site, "kind": "wild", "biome": site, "wild": kind, "at": NOWHERE, "seed": 100000 + number * 10 + i,
			"level": level, "hazard": str(spec.get("hazard", "")), "danger": "High" if level > 11 else "Medium", "note": note}
		var look := biome(sites[site])
		var way := Vector2.from_angle(-PI * 0.5 + (i - (count - 1) * 0.5) * 0.85 + rng.randf_range(-0.15, 0.15)) * rng.randf_range(3000.0, 5200.0)
		bodies[site] = {"name": name, "kind": "moon" if kind == "husk" else "planet", "at": Vector3(way.x, rng.randf_range(-500, 500), way.y), "radius": rng.randf_range(240.0, 340.0) if kind == "husk" else rng.randf_range(460.0, 780.0),
			"colors": [(look.steep as Color).lerp(look.get("sea_color", look.steep), 0.7), look.flat, look.patch], "clouds": 0.0 if kind == "husk" else rng.randf_range(0.1, 0.7), "air": (look.horizon as Color).lightened(0.25), "site": site}
	bodies[id + "_belt"] = {"name": "%s Belt" % label, "kind": "belt", "at": Vector3(rng.randf_range(-1.0, 1.0) * 2600.0, 200, -2300), "radius": 540.0, "ore": ["iron_ore", "copper_ore", "stone", "scrap_metal"][rng.randi() % 4], "rocks": 20 + rng.randi() % 8}
	systems[id] = {"name": label, "star": star, "star_color": tone, "nebula": Color.from_hsv(rng.randf(), rng.randf_range(0.5, 0.8), rng.randf_range(0.12, 0.34)),
		"danger": "Uncharted", "pirates": 1 + rng.randi() % 3 + (1 if far > 18.0 else 0), "bodies": bodies, "wild": true}
	order.append(id)


static func _tone(spec: Array, rng: RandomNumberGenerator, lift := 0.0) -> Color:
	return Color.from_hsv(fposmod(float(spec[0]) + rng.randf_range(-1.0, 1.0) * float(spec[1]), 1.0), clampf(float(spec[2]) * rng.randf_range(0.8, 1.2), 0.0, 1.0), clampf(float(spec[3]) * rng.randf_range(0.85, 1.15) + lift, 0.0, 1.0))


## The colours, shape and contents of a world, in the same form as the hand-made ones in planet_site.gd.
static func biome(site: Dictionary) -> Dictionary:
	var spec: Dictionary = KINDS[site.wild]
	var rng := _rng(int(site.seed) * 31)
	var ground := _tone(spec.ground, rng)
	var sky := _tone(spec.sky, rng)
	var glow := _tone(spec.glow, rng)
	var horizon := sky.lerp(ground.lightened(0.45), 0.35).lightened(0.18 * float(spec.air))
	var out := {
		"flat": ground, "steep": ground.darkened(0.42).lerp(Color(0.3, 0.27, 0.27), 0.3), "patch": Color.from_hsv(fposmod(ground.h + rng.randf_range(-0.07, 0.07), 1.0), ground.s, minf(1.0, ground.v * 1.3)),
		"vein": glow, "vein_power": float(spec.get("vein", 0.0)), "glow": glow, "plant": _tone(spec.plant, rng), "plant_two": _tone(spec.plant, rng, 0.12),
		"top": sky.darkened(0.45), "horizon": horizon, "air": spec.air, "stars": spec.get("stars", 0.0), "fog": float(spec.fog) * 0.55, "fog_color": horizon.darkened(0.12),
		"level": 68.0, "size": 1240.0, "step": 5.0, "sun": spec.sun, "ambient": spec.ambient, "form": spec.form, "relief": float(spec.relief) * rng.randf_range(0.8, 1.25), "wave": rng.randf_range(0.009, 0.015),
		"rock_tint": ground.lerp(Color(0.5, 0.48, 0.46), 0.45), "craters": 10 if str(spec.form) == "craters" else rng.randi() % 3,
		"rocks": ["Rock_1", "Rock_2", "Rock_4", "Rock_Large_%d" % (1 + rng.randi() % 3)], "plants": spec.props, "resources": spec.ore, "rough": 0.4 if str(site.wild) == "glacial" else 0.92,
	}
	if spec.has("sea"):
		out["sea"] = -2.6
		out["sea_color"] = _tone(spec.sea, rng)
		out["sea_glow"] = spec.sea[4]
	return out


## How the world looks through the day, for scenes/places/day.gd.
static func looks(site: Dictionary, look: Dictionary) -> Dictionary:
	var glow: Color = look.glow
	var top: Color = look.top
	var horizon: Color = look.horizon
	return {
		"day": {},
		"dusk": {"horizon": horizon.lerp(Color(1.0, 0.45, 0.3), 0.55), "fog": (look.fog_color as Color).lerp(Color(0.7, 0.35, 0.3), 0.5), "sun_color": Color(1.0, 0.68, 0.48), "stars": maxf(0.4, float(look.stars))},
		"night": {"top": top * 0.12, "horizon": horizon * 0.2, "fog": (look.fog_color as Color) * 0.2, "air": minf(float(look.air), 0.65), "stars": 1.0, "ambient_color": Color(0.55, 0.62, 0.9).lerp(glow, 0.2), "ambient": 0.85, "moon": 0.75, "sun_color": Color(0.72, 0.8, 1.0)},
	}
