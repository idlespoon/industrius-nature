extends RefCounted

## Fights that belong to a story: who wakes, where, and in which order. net/guardians.gd runs them.
##
## "spot" is the place of the story they belong to, "at" is where they stand: metres from the middle of the world,
## or the spot itself when it is missing. A goal of the type "guard" starts one as soon as a player with that goal
## is within "reach", "delay" seconds later. "woken" starts one for whoever uses that spot for the first time.
## Each wave is [what must be left of the wave before it, 0 to 1, who comes, how far out they start, and from where
## when it is not the middle]. Whoever falls off a ledge or wanders away comes back in that way.

const Origins = preload("res://game/quests/origins.gd")

static var GUARDS := {
	"cart": {"site": "industria", "spot": "ind_cart", "level": 1, "reach": 9.0, "delay": 5.0, "title": "Hob's cart", "text": "Something under the cart has noticed you.",
		"waves": [[1.0, ["skitter", "skitter"], 4.0], [0.5, ["skitter", "skitter"], 6.0]]},
	"vents": {"site": "industria", "spot": "ind_order", "woken": "ind_order", "at": Vector2(8.8, -151.6), "y": 1.2, "level": 1, "reach": 14.0, "delay": 4.0, "title": "The dead station", "text": "Claws, in the walls.",
		"waves": [[1.0, ["skitter", "skitter", "skitter"], 1.6]]},
	"station": {"site": "industria", "spot": "ind_station", "at": Vector2(0, -124), "y": 2.0, "level": 3, "reach": 23.0, "delay": 1.5, "title": "The night watch", "text": "Something heavy stands up in the yard. It has waited forty years for a thief.",
		"waves": [[1.0, ["strider:elite/volatile"], 0.0], [0.65, ["watcher", "watcher"], 9.0], [0.5, ["skitter", "skitter", "skitter"], 10.0]]},
	"song": {"site": "cinder", "spot": "cin_shard", "level": 3, "reach": 16.0, "delay": 8.0, "title": "Somebody else was listening", "text": "Raiders on the ramp. They heard the song too.",
		"waves": [[1.0, ["raider", "raider"], 1.8, Vector2(0, 27)], [0.3, ["raider_gunner"], 0.0, Vector2(0, 27)], [0.4, ["raider:elite/warding"], 0.0, Vector2(0, 27)]]},
}

## Honest Work pays with a weapon that the player chooses. Three for each class, none of which it starts with.
const CHOICES := {
	"honest_work": {
		"survivor": ["ranger_carbine", "scatter_cannon", "mono_katana"],
		"vanguard": ["drum_cannon", "mono_katana", "ranger_carbine"],
		"trooper": ["scatter_cannon", "longreach_rifle", "shock_baton"],
		"ghost": ["arc_crossbow", "vector_pistol", "wasp_smg"],
		"scout": ["ranger_carbine", "scatter_cannon", "mono_katana"],
		"medic": ["ranger_carbine", "vector_pistol", "arc_crossbow"],
		"builder": ["drum_cannon", "ranger_carbine", "wasp_smg"],
		"smith": ["drum_cannon", "scatter_cannon", "shock_baton"],
		"luminar": ["vector_pistol", "ranger_carbine", "shock_baton"],
		"umbral": ["ember_pistol", "wasp_smg", "shock_baton"],
	},
}
const CHOICE_AMMO := {"energy_cell": 120, "scatter_shell": 30, "rail_slug": 20}

## What somebody who gives the job hands out for it: this much for every kind of ammunition that the player's weapons
## take, and a gel for whoever carries only blades. Newcomers miss a lot, and a gun without shells ends a fight.
const SUPPLIES := {"dead_station": {"energy_cell": 100, "scatter_shell": 40, "rail_slug": 16}}


static func _static_init() -> void:
	Origins.add_to(GUARDS, Origins.GUARDS)


static func choices(qid: String, class_id: String) -> Array:
	var all: Dictionary = CHOICES.get(qid, {})
	return all.get(class_id, all.get("survivor", []))
