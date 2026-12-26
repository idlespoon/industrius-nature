extends RefCounted

## The quiet half of the game, data only: plants to pick, crops to grow in planters, meals with a lasting effect,
## relics to dig up and put on a shelf, and the catalog of everything worth looking at.
## net/homestead.gd runs it on the server.

const Bestiary = preload("res://game/combat/bestiary.gd")
const Counters = preload("res://game/quests/counters.gd")
const ENV := "res://assets/scifi_runtime/spacekit/env/"
const ESS := "res://assets/scifi_runtime/essentials/"
const KIT := "res://assets/scifi_runtime/kit/"
const NATURE := "res://assets/scifi_runtime/worlds/kenney/"

## One wild plant for each world. "minutes" is how long it takes in a planter, also while nobody is there.
const CROPS := {
	"sunroot": {"name": "Sunroot", "site": "industria", "minutes": 8, "yield": [3, 5], "color": Color(1.0, 0.68, 0.2), "model": "Plant_1", "icon": "items.carrot",
		"text": "A sweet root that turns its leaves after the sun, a little too quickly for comfort."},
	"ashbean": {"name": "Ashbean", "site": "cinder", "minutes": 10, "yield": [3, 5], "color": Color(0.75, 0.35, 0.28), "model": "Bush_2", "icon": "items.coffee_plant",
		"text": "Grows in the crater, in dust, without air. The settlers brought one bean. Nobody told it that this was impossible."},
	"rustgourd": {"name": "Rustgourd", "site": "rustfall", "minutes": 12, "yield": [2, 4], "color": Color(0.9, 0.42, 0.16), "model": "Bush_1", "icon": "items.pineapple",
		"text": "It collects iron from the sand in its shell. Knock on it: a ripe one rings."},
	"rimeberry": {"name": "Rimeberry", "site": "frosthollow", "minutes": 14, "yield": [3, 6], "color": Color(0.45, 0.8, 1.0), "model": "Bush_3", "icon": "items.blueberry",
		"text": "Only sweet below freezing. Warm hands spoil it, so the people here pick it with spoons."},
	"lampfruit": {"name": "Lampfruit", "site": "glowmire", "minutes": 16, "yield": [2, 3], "color": Color(0.85, 0.45, 1.0), "model": "Plant_3", "icon": "items.eggplant",
		"text": "It shines when it is ripe, and a little brighter when somebody is lonely. That is only a rumour."},
	"brineleaf": {"name": "Brineleaf", "site": "tidewater", "minutes": 10, "yield": [3, 5], "color": Color(0.25, 0.8, 0.6), "model": "Plant_2", "icon": "resources.lotus_leaf",
		"text": "Salty, crisp, and always pointing at the nearest sea. Sailors carry a pot of it instead of a compass."},
	"nightcap": {"name": "Nightcap", "site": "nocturne", "minutes": 14, "yield": [3, 4], "color": Color(0.55, 0.5, 0.95), "model": "Plant_3", "icon": "items.mushroom_boletus",
		"text": "A mushroom that opens at midnight. In Nocturne it is always midnight, so it is very tired."},
}

## Wild plants grow back for each player on their own, so nobody has to race for them.
const REGROW := 900
const WILD := 8
## Seconds a dug-up spot rests. The first time it gives a relic, afterwards shards to sell.
const SETTLE := 7200
const SHARD := "fossil_shard"

const MEAL_MINUTES := 20
## "bonus" uses the words of talents and gear. A table for the group feeds everybody close by.
const MEALS := {
	"root_mash": {"name": "Sunroot Mash", "in": {"sunroot": 3}, "bonus": {"health": 25.0}, "text": "25 more health"},
	"ash_stew": {"name": "Ash and Sunroot Stew", "in": {"sunroot": 2, "ashbean": 2}, "bonus": {"health": 40.0, "regen": 0.8}, "text": "40 more health, and wounds close by themselves"},
	"harbour_broth": {"name": "Harbour Broth", "in": {"brineleaf": 2, "sunroot": 2}, "bonus": {"speed": 0.08}, "text": "8% faster on your feet"},
	"stuffed_gourd": {"name": "Stuffed Gourd", "in": {"rustgourd": 2, "ashbean": 1}, "bonus": {"melee": 0.12, "resist": 0.04}, "text": "12% stronger blades, 4% less damage taken"},
	"rime_tart": {"name": "Rimeberry Tart", "in": {"rimeberry": 3, "sunroot": 1}, "bonus": {"shield": 30.0, "shield_regen": 0.25}, "text": "30 more shield, and it returns faster"},
	"lantern_curry": {"name": "Lantern Curry", "in": {"lampfruit": 2, "ashbean": 2}, "bonus": {"power": 0.12, "flux": 25.0}, "text": "12% stronger powers, 25 more flux"},
	"midnight_noodles": {"name": "Midnight Noodles", "in": {"nightcap": 2, "brineleaf": 1, "ashbean": 1}, "bonus": {"gun": 0.08, "crit_chance": 0.04}, "text": "8% stronger guns, 4% more critical hits"},
	"surveyors_hash": {"name": "Surveyor's Hash", "in": {"rustgourd": 1, "rimeberry": 2, "sunroot": 2}, "bonus": {"xp": 0.12, "loot": 0.1}, "text": "12% more experience, 10% more loot"},
	"seven_skies": {"name": "Seven Skies Supper", "minutes": 40, "table": true,
		"in": {"sunroot": 1, "ashbean": 1, "rustgourd": 1, "rimeberry": 1, "lampfruit": 1, "brineleaf": 1, "nightcap": 1},
		"bonus": {"health": 40.0, "gun": 0.06, "melee": 0.06, "power": 0.06, "speed": 0.05, "xp": 0.08}, "text": "a little better at everything, for your whole group, for 40 minutes"},
}

## Three things lie under each world. They are placed as furniture and come back when the furniture is taken down.
## id: name, site, model, size on the shelf, text
const RELICS := {
	"relic_grazer": ["Grazer Bones", "industria", NATURE + "bones.glb", Vector3(1.1, 0.5, 1.1), "Something large ate grass in this valley, long before anybody was here to call it a valley."],
	"relic_mug": ["The First Mug", "industria", ESS + "Prop_Mug.gltf", Vector3(0.36, 0.34, 0.26), "The handle is worn on the left side. The first surveyor was left-handed, and drank a lot of tea."],
	"relic_globe": ["Schoolroom Globe", "industria", ESS + "Prop_Planet_Earth.gltf", Vector3(0.8, 0.8, 0.8), "A blue world that is on none of our charts. Somebody has marked a small town with a cross."],
	"relic_skyiron": ["Skyiron", "cinder", NATURE + "meteor_half.glb", Vector3(0.9, 0.7, 0.9), "It came down so fast that it is still a little warm. It is not. But everybody says so."],
	"relic_mine": ["Dead Mine", "cinder", ESS + "Prop_Mine.gltf", Vector3(0.6, 0.35, 0.6), "From a war that nobody wrote down. The fuse has been taken out by somebody with very steady hands."],
	"relic_ember_globe": ["Ember Globe", "cinder", ESS + "Prop_Planet_Red.gltf", Vector3(0.8, 0.8, 0.8), "A model of Cinder with oceans. It has a date on the bottom, and the date has not happened yet."],
	"relic_armored": ["Armored Crawler", "rustfall", ESS + "Enemy_Trilobite.gltf", Vector3(1.4, 0.7, 1.4), "The machines called trilobites were not designed. They were copied, and this is what from."],
	"relic_crystal_nest": ["Crystal Nest", "rustfall", NATURE + "rock_crystals.glb", Vector3(1.0, 0.8, 1.0), "Six crystals around a hollow as big as a fist. Whatever sat there got up and left."],
	"relic_keycard": ["Captain's Card", "rustfall", ESS + "Prop_KeyCard.gltf", Vector3(0.4, 0.3, 0.3), "It opens a door on the twelfth ship. The door is under four metres of sand, and somebody has already been in."],
	"relic_worm": ["Ice Worm", "frosthollow", KIT + "Alien_Scolitex.gltf", Vector3(0.9, 1.1, 0.9), "It has been asleep for so long that asleep is no longer the right word."],
	"relic_ice_globe": ["Pale Globe", "frosthollow", ESS + "Prop_Planet_Icy.gltf", Vector3(0.8, 0.8, 0.8), "All ice, except for one warm spot. The spot is exactly where you dug this up."],
	"relic_stone_egg": ["Stone Egg", "frosthollow", NATURE + "meteor.glb", Vector3(0.7, 0.7, 0.7), "Heavy, round, and perfectly cold. The Wayfinders ask you to please not keep it near a heater."],
	"relic_raven": ["Root Raven", "glowmire", KIT + "Alien_Cephalocorax.gltf", Vector3(0.9, 1.2, 0.9), "Half bird, half root. It is still not clear which half was in charge."],
	"relic_grower": ["Quiet Grower", "glowmire", KIT + "Alien_Paciforix.gltf", Vector3(0.9, 1.2, 0.9), "The jungle grew around it with great care, the way you would tuck in a child."],
	"relic_strange_globe": ["Nobody's Globe", "glowmire", ESS + "Prop_Planet_Alien.gltf", Vector3(0.8, 0.8, 0.8), "The continents on it move when you do not look. Slowly. Politely."],
	"relic_shell": ["Harbour Shell", "tidewater", ESS + "Enemy_QuadShell.gltf", Vector3(1.0, 0.8, 1.0), "Hold it to your ear and you hear the sea. Beside the sea, you hear a workshop."],
	"relic_chart": ["Drowned Chart", "tidewater", ESS + "Prop_HologramMap1.gltf", Vector3(1.2, 0.7, 0.8), "A sea chart that still shows the harbour lights of the night of the Quiet. All on. All of them on."],
	"relic_moon": ["Ringed Lantern", "tidewater", ESS + "Prop_Planet_Ringed.gltf", Vector3(1.0, 0.8, 1.0), "A lighthouse keeper made it for a child who was afraid of the deep. It is worn from being held."],
	"relic_oculus": ["Clouded Eye", "nocturne", KIT + "Alien_Oculichrysalis.gltf", Vector3(0.7, 1.2, 0.7), "Everything in the dark grew eyes, sooner or later. This one grew only an eye."],
	"relic_rings": ["Orbit Toy", "nocturne", ESS + "Prop_PlanetRings.gltf", Vector3(0.9, 0.7, 0.9), "The small planet goes round as long as somebody turns the crank. The crank is missing."],
	"relic_syringe": ["Bottled Morning", "nocturne", ESS + "Prop_Syringe.gltf", Vector3(0.5, 0.4, 0.4), "The label says: ONE SUNRISE, GENUINE. It is empty. It is still a little warm."],
}

const CREATURES := {
	"watcher": "It does not want to hurt you. It wants to know where you are, all the time, forever.",
	"stinger": "Three shots, a pause, three shots. Somebody taught it to count.",
	"strider": "Four legs, one eye, no patience.",
	"shellback": "It closes when it is afraid. Then it fires, which is unusual for something afraid.",
	"raptor": "It runs like an animal because the engineers had watched one, once, from very close.",
	"trilobite": "A siege engine in the shape of something that lived in a sea.",
	"mech_scout": "Painted orange by its third owner. The first two did not sell it.",
	"mech_siege": "Red, slow, and very sure of itself.",
	"skitter": "Mostly legs. The rest is opinion.",
	"gnasher": "It hunts in packs, sleeps in heaps, and snores.",
	"drifter_moth": "It follows lamps, engines, and people who hum.",
	"brood_giant": "Three metres of mother. Be polite about the children.",
	"raider": "Somebody who had a bad year, and then a worse idea.",
	"raider_gunner": "Counts the money afterwards, and never gets the same number twice.",
	"enforcer": "Has a pension plan, and mentions it.",
	"syndicate_trooper": "Paid by the hour, so there is never any hurry.",
	"void_adept": "Listened to a relay for too long, and answered.",
}

## What a full page of the catalog pays. Relics count for each world, and all together once more.
const SETS := {
	"machines": {"title": "Things that were built", "of": ["watcher", "stinger", "strider", "shellback", "raptor", "trilobite", "mech_scout", "mech_siege"], "reward": {"xp": 900, "credits": 500, "items": [["circuit_board", 6]]}},
	"beasts": {"title": "Things that were born", "of": ["skitter", "gnasher", "drifter_moth", "brood_giant"], "reward": {"xp": 600, "credits": 350, "items": [["lumen_gel", 1]]}},
	"outlaws": {"title": "People to avoid", "of": ["raider", "raider_gunner", "enforcer", "syndicate_trooper", "void_adept"], "reward": {"xp": 700, "credits": 450, "items": [["med_gel", 4]]}},
	"greens": {"title": "Everything that grows", "of": ["sunroot", "ashbean", "rustgourd", "rimeberry", "lampfruit", "brineleaf", "nightcap"], "reward": {"xp": 900, "credits": 400, "items": [["seed_lampfruit", 4], ["echo_prism", 1]]}},
	"buildings": {"title": "Somebody was here", "of": [], "reward": {"xp": 1000, "credits": 600, "items": [["choir_fragment", 5]]}},
	"relics": {"title": "Everything under the ground", "of": [], "reward": {"xp": 2500, "credits": 1500, "items": [["resonance_core", 1]]}},
}
const RELIC_SITE_REWARD := {"xp": 250, "credits": 150}


static func seed_of(crop: String) -> String:
	return "seed_" + crop


static func crop_of(seed_id: String) -> String:
	var crop := seed_id.trim_prefix("seed_")
	return crop if seed_id.begins_with("seed_") and CROPS.has(crop) else ""


static func relics_of(site: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in RELICS:
		if str(RELICS[id][1]) == site:
			out.append(id)
	return out


static func crop_at(site: String) -> String:
	for id: String in CROPS:
		if str(CROPS[id].site) == site:
			return id
	return ""


## How far a crop is, 0 to 1. planted and now are seconds.
static func grown(crop: String, planted: int, now: int) -> float:
	return clampf(float(now - planted) / (float(CROPS[crop].minutes) * 60.0), 0.0, 1.0)


## A meal from the own stove, or a dish from somebody's counter. They are told, felt and kept the same way.
static func meal(id: String) -> Dictionary:
	return MEALS.get(id, Counters.DISHES.get(id, {}))


static func meal_text(id: String) -> String:
	var spec := meal(id)
	return str(spec.text) if bool(spec.get("table", false)) else "%s, for %d minutes" % [spec.text, int(spec.get("minutes", MEAL_MINUTES))]


static func items() -> Array:
	var out := []
	for id: String in CROPS:
		var c: Dictionary = CROPS[id]
		var tint := [c.color.r, c.color.g, c.color.b, 1]
		out.append({"id": id, "display_name": c.name, "category": "food", "width": 1, "height": 1, "weight": 0.2, "max_stack": 30, "color": tint, "icon_id": c.icon})
		out.append({"id": seed_of(id), "display_name": "%s Seeds" % c.name, "category": "seed", "width": 1, "height": 1, "weight": 0.05, "max_stack": 50, "color": tint, "icon_id": "locations.seed_plant"})
	for id: String in MEALS:
		out.append({"id": "meal_" + id, "display_name": MEALS[id].name, "category": "food", "width": 1, "height": 1, "weight": 0.4, "max_stack": 10, "color": [1.0, 0.8, 0.5, 1], "icon_id": "items.bread_round" if id in ["rime_tart", "stuffed_gourd"] else "items.meat_haunch"})
	out.append({"id": SHARD, "display_name": "Fossil Shard", "category": "relic", "width": 1, "height": 1, "weight": 0.4, "max_stack": 30, "color": [0.8, 0.74, 0.62, 1], "icon_id": "skills.bone"})
	for id: String in RELICS:
		out.append({"id": id, "display_name": RELICS[id][0], "category": "relic", "width": 2, "height": 2, "weight": 1.5, "max_stack": 1, "color": [0.9, 0.8, 0.55, 1], "icon_id": "skills.bone"})
	return out


## Rows for game/furnishings.gd: a stove, and a place on the shelf for every relic.
static func furniture() -> Array:
	var out := [["stove", "Field Stove", "living", "make:stove", Vector3(1.0, 0.95, 0.6), 4, {"copper_wire": 1}, {"does": "cook"}]]
	for id: String in RELICS:
		out.append([id + "_shown", str(RELICS[id][0]), "trophies", RELICS[id][2], RELICS[id][3], 0, {id: 1}, {"soft": true, "fit": true}])
	return out


static func meal_of(item: String) -> String:
	var id := item.trim_prefix("meal_")
	return id if item.begins_with("meal_") and MEALS.has(id) else ""


## Landmarks are the buildings of the catalog. Everything else is listed in the sets.
static func members(set_id: String) -> Array:
	match set_id:
		"buildings":
			return load("res://game/quests/story.gd").spots_of("landmark")
		"relics":
			return RELICS.keys()
	return SETS[set_id].of


static func entry_name(set_id: String, id: String) -> String:
	match set_id:
		"greens":
			return str(CROPS[id].name)
		"relics":
			return str(RELICS[id][0])
		"buildings":
			return str(load("res://game/quests/story.gd").SPOTS[id].title)
	return str(Bestiary.KINDS[id].name)


static func entry_text(set_id: String, id: String) -> String:
	match set_id:
		"greens":
			return str(CROPS[id].text)
		"relics":
			return str(RELICS[id][4])
		"buildings":
			var story: GDScript = load("res://game/quests/story.gd")
			return str(story.CODEX.get(story.SPOTS[id].get("codex", ""), {}).get("text", "Recorded on %s." % load("res://game/galaxy.gd").SITES[story.SPOTS[id].site].name))
	return str(CREATURES[id])
