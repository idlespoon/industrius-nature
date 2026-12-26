extends RefCounted

## What a character is good at beyond fighting: three gathering masteries that grow with use, and one calling
## that decides what their workshop is known for.

const Crafting = preload("res://game/quests/crafting.gd")

## Counted in things brought home.
const STEPS := [0, 20, 60, 130, 240, 400, 620, 900, 1250, 1700]
const MASTERIES := {
	"mining": {"title": "Mining", "items": ["stone", "iron_ore", "copper_ore", "lunite_ore", "cobalt_ore", "cryo_crystal"]},
	"foraging": {"title": "Foraging", "items": ["wood", "wildlife_hide", "lumen_resin", "sunroot", "ashbean", "rustgourd", "rimeberry", "lampfruit", "brineleaf", "nightcap"]},
	"salvaging": {"title": "Salvaging", "items": ["scrap_metal", "scavenger_parts"]},
}
## The skill with the scanner. It grows with scans in new places and with samples.
const PROSPECTING := "prospecting"
const PRISM := "echo_prism"

const CALLING_RANK := 4
const CHANGE_PRICE := 500
const CALLINGS := {
	"gunsmith": {"title": "Gunsmith", "text": "Weapons you make are never plain, and good ones are far more common."},
	"armorer": {"title": "Armorer", "text": "Armor you make is never plain, and good pieces are far more common."},
	"metallurgist": {"title": "Metallurgist", "text": "Furnace work takes a quarter less time, and gives one more 15% more often."},
	"provisioner": {"title": "Provisioner", "text": "Every batch of ammunition, grenades and field supplies comes out double."},
}


static func mastery_of(def_id: String) -> String:
	for id: String in MASTERIES:
		if def_id in (MASTERIES[id].items as Array):
			return id
	return ""


static func rank(points: int) -> int:
	var out := 1
	for i in STEPS.size():
		if points >= int(STEPS[i]):
			out = i + 1
	return out


## Chance to bring home one more.
static func extra(rank_now: int) -> float:
	return 0.05 * (rank_now - 1)


## Chance of a prism with each harvest.
static func prism_chance(rank_now: int) -> float:
	return 0.008 + 0.004 * rank_now


## "weapon", "armor", "supply" or "material".
static func kind(def_id: String) -> String:
	var arsenal: GDScript = load("res://game/combat/arsenal.gd")
	if def_id.begins_with("armor_"):
		return "armor"
	if arsenal.WEAPONS.has(def_id):
		return "weapon" if str(arsenal.WEAPONS[def_id].kind) in ["gun", "blade"] else "supply"
	return "supply" if arsenal.AMMO.has(def_id) else "material"


## How well a piece of gear comes out, 0 to 4.
static func quality(def_id: String, craft_rank: int, calling: String, prism: bool, strength := 0.0) -> int:
	var own: bool = calling == {"weapon": "gunsmith", "armor": "armorer"}.get(kind(def_id), "-")
	var rolls: GDScript = load("res://game/combat/quality.gd")
	var out: int = rolls.roll_quality(0.12 * craft_rank + strength + (1.5 if own else 0.0) + (2.0 if prism else 0.0))
	return maxi(out, 2 if prism else (1 if own else 0))
