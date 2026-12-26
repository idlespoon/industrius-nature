extends RefCounted

## Creatures and small machines a player can catch with a Bond Snare, name, level and call to fight along.
## They are ordinary kinds from the bestiary. One walks with its owner at a time.

const Bestiary = preload("res://game/combat/bestiary.gd")

const MOST := 6
const TOP_LEVEL := 20
const NAME_LENGTH := 16
## A wild one has to be weaker than this share of its health.
const WEAK := 0.4
const REST_SEC := 25.0

## need: the owner's level. ease: added to the chance.
const SPECIES := {
	"skitter": {"text": "Quick and small. Bites often.", "need": 1, "ease": 0.25, "hp": 4.0, "damage": 1.5},
	"watcher": {"text": "Shoots from a distance and floats over anything.", "need": 3, "ease": 0.1, "hp": 1.8, "damage": 1.3},
	"scrap_hound": {"text": "Fast, sturdy and loyal to whoever repairs it.", "need": 5, "ease": 0.05, "hp": 1.9, "damage": 1.3},
	"raptor": {"text": "Heavy claws. Hard to win over.", "need": 8, "ease": -0.15, "hp": 1.1, "damage": 0.9},
}


## Why this enemy cannot be caught, or "" when it can.
static func refusal(enemy: Node, owner_level: int, owned: int) -> String:
	var id := str(enemy.get("kind_id"))
	if not SPECIES.has(id):
		return "This one cannot be bonded"
	if str(enemy.get("rank_id")) != "normal":
		return "Too strong-willed. Look for an ordinary one"
	if owner_level < int(SPECIES[id].need):
		return "You need level %d to bond a %s" % [SPECIES[id].need, Bestiary.kind(id).name]
	if owned >= MOST:
		return "You already have %d companions. Release one first (N, Companions)" % MOST
	if share(enemy) > WEAK:
		return "It is still too strong. Weaken it below %d%% health" % roundi(WEAK * 100)
	return ""


static func share(enemy: Node) -> float:
	return float(enemy.health.current) / maxf(1.0, float(enemy.health.max_health))


static func chance(id: String, health_share: float, stunned: bool) -> float:
	return clampf(lerpf(0.85, 0.45, clampf(health_share / WEAK, 0.0, 1.0)) + float(SPECIES[id].ease) + (0.2 if stunned else 0.0), 0.15, 1.0)


static func make(id: String) -> Dictionary:
	return {"kind": id, "name": str(Bestiary.kind(id).name), "level": 1, "xp": 0}


## Fights it has to win for the next level.
static func need(level: int) -> int:
	return 3 + 2 * level


## Counts one win. Returns true when it gained a level. It never grows past its owner.
static func win(one: Dictionary, owner_level: int) -> bool:
	if int(one.level) >= mini(TOP_LEVEL, owner_level):
		return false
	one.xp = int(one.xp) + 1
	if int(one.xp) < need(int(one.level)):
		return false
	one.xp = 0
	one.level = int(one.level) + 1
	return true


static func max_health(one: Dictionary) -> float:
	return float(Bestiary.kind(one.kind).hp) * float(SPECIES[one.kind].hp) * (1.0 + 0.14 * (int(one.level) - 1))


static func damage(one: Dictionary) -> float:
	return float(Bestiary.kind(one.kind).damage) * float(SPECIES[one.kind].damage) * (1.0 + 0.12 * (int(one.level) - 1))


## Letters, digits, spaces, dashes and apostrophes, or the species name when nothing is left.
static func clean_name(text: String, id: String) -> String:
	var out := ""
	for letter in text.left(64):
		if letter in " -'" or letter.to_lower() != letter.to_upper() or letter.is_valid_int():
			out += letter
	out = out.strip_edges().left(NAME_LENGTH).strip_edges()
	return out if not out.is_empty() else str(Bestiary.kind(id).name)


## Drops anything a broken or edited save could hold.
static func from_save(list: Variant) -> Array:
	var out: Array = []
	if not list is Array:
		return out
	for entry: Variant in list:
		if entry is Dictionary and SPECIES.has(str(entry.get("kind", ""))) and out.size() < MOST:
			var id := str(entry.kind)
			out.append({"kind": id, "name": clean_name(str(entry.get("name", "")), id), "level": clampi(int(entry.get("level", 1)), 1, TOP_LEVEL), "xp": maxi(0, int(entry.get("xp", 0)))})
	return out
