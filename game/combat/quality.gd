extends RefCounted

## Item quality, random bonuses and upgrades. Stored in ItemInstance.traits as {"q": 0-4, "bonus": {...}, "up": 0-10}.

const Arsenal = preload("res://game/combat/arsenal.gd")

const Relics = preload("res://game/combat/relics.gd")

const NAMES := ["Standard", "Tuned", "Refined", "Prototype", "Relic"]
const COLORS := [Color(0.75, 0.78, 0.8), Color(0.4, 0.95, 0.5), Color(0.35, 0.65, 1.0), Color(0.75, 0.42, 1.0), Color(1.0, 0.72, 0.2)]
const MAX_UPGRADE := 10

## key: [lowest, highest, text]. Percent keys are shares of 1.
const WEAPON_BONUS := {
	"damage": [0.04, 0.1, "+%d%% damage"], "crit_chance": [0.02, 0.06, "+%d%% critical chance"], "crit": [0.1, 0.3, "+%d%% critical damage"],
	"rate": [0.03, 0.09, "%d%% faster attacks"], "lifesteal": [0.01, 0.03, "Heal for %d%% of damage"], "power": [0.03, 0.09, "+%d%% power damage"],
	"kill_flux": [2.0, 7.0, "+%d flux for each defeat"], "burn_hit": [1.0, 4.0, "Burns for %d each second"], "reload": [0.08, 0.2, "%d%% faster reload"],
}
const ARMOR_BONUS := {
	"health": [5.0, 18.0, "+%d health"], "shield": [5.0, 18.0, "+%d shield"], "flux": [5.0, 15.0, "+%d flux"], "speed": [0.01, 0.03, "+%d%% speed"],
	"resist": [0.01, 0.03, "+%d%% armor"], "cooldown": [0.02, 0.05, "Powers recharge %d%% faster"], "flux_regen": [0.04, 0.12, "Flux returns %d%% faster"],
	"heal": [0.04, 0.1, "+%d%% healing"], "luck": [0.04, 0.12, "+%d%% quality gear chance"], "gun": [0.02, 0.05, "+%d%% gun damage"], "melee": [0.02, 0.06, "+%d%% blade damage"],
}


static func applies(def_id: String) -> bool:
	var w := Arsenal.weapon(def_id)
	return str(w.get("kind", "")) in ["gun", "blade"] or not Arsenal.armor_info(def_id).is_empty()


## Picks a quality from 0 to 4. luck raises the chance of better results.
static func roll_quality(luck: float) -> int:
	var roll := randf() / (1.0 + maxf(0.0, luck))
	if roll < 0.012:
		return 4
	if roll < 0.06:
		return 3
	if roll < 0.2:
		return 2
	return 1 if roll < 0.55 else 0


static func make(def_id: String, quality: int, item_level: int = 1) -> ItemInstance:
	var item: ItemInstance = Items.catalog().make_instance(def_id, 1)
	if quality <= 0 or not applies(def_id):
		return item
	var pool: Dictionary = WEAPON_BONUS if Arsenal.WEAPONS.has(def_id) else ARMOR_BONUS
	var keys: Array = pool.keys()
	if not Arsenal.is_gun(def_id):
		keys.erase("reload")
	keys.shuffle()
	var bonus := {}
	for key: String in keys.slice(0, quality):
		var low := float(pool[key][0])
		var high := float(pool[key][1])
		var value := lerpf(low, high, randf()) * (1.0 + 0.04 * clampi(item_level - 1, 0, 20))
		bonus[key] = snappedf(value, 0.01) if high < 1.0 else roundf(value)
	item.traits = {"q": quality, "bonus": bonus}
	if quality >= NAMES.size() - 1 and Arsenal.WEAPONS.has(def_id):
		item.traits["relic"] = Relics.RELICS.keys().pick_random()
	return item


static func of(traits: Dictionary) -> int:
	return clampi(int(traits.get("q", 0)), 0, NAMES.size() - 1)


static func color(traits: Dictionary) -> Color:
	return COLORS[of(traits)]


## Multiplies the item's own damage or protection.
static func strength(traits: Dictionary) -> float:
	return 1.0 + 0.08 * of(traits) + 0.05 * clampi(int(traits.get("up", 0)), 0, MAX_UPGRADE)


static func title(item: ItemInstance) -> String:
	var def: ItemDef = Items.catalog().get_def(item.def_id)
	var text := def.display_name if def else item.def_id
	if of(item.traits) > 0:
		text = "%s %s" % [NAMES[of(item.traits)], text]
	if not Relics.relic(item.traits).is_empty():
		text += " " + str(Relics.relic(item.traits).name)
	if int(item.traits.get("up", 0)) > 0:
		text += " +%d" % int(item.traits.up)
	return text


static func lines(item: ItemInstance) -> PackedStringArray:
	var out := PackedStringArray()
	if not Relics.relic(item.traits).is_empty():
		out.append(str(Relics.relic(item.traits).text))
	if strength(item.traits) > 1.0:
		out.append("+%d%% base strength" % roundi((strength(item.traits) - 1.0) * 100.0))
	var bonus: Dictionary = item.traits.get("bonus", {})
	for key: String in bonus:
		var entry: Array = WEAPON_BONUS.get(key, ARMOR_BONUS.get(key, []))
		if not entry.is_empty():
			var value := float(bonus[key])
			out.append(str(entry[2]) % roundi(value * 100.0 if float(entry[1]) < 1.0 else value))
	return out


static func tier(def_id: String) -> int:
	var info := Arsenal.armor_info(def_id)
	return int(Arsenal.SETS[info.set].tier) if not info.is_empty() else int(Arsenal.weapon(def_id).get("tier", 1))


## Materials for the next upgrade, as {def_id: amount}.
static func upgrade_cost(item: ItemInstance) -> Dictionary:
	var next := int(item.traits.get("up", 0)) + 1
	var out := {"scrap_metal": 2 + next * 2, "circuit_board": ceili(next * 0.5)}
	if next > 3:
		out["iron_plate"] = next - 2
	if next > 6:
		out["steel_component"] = next - 5
	return out


static func upgrade_credits(item: ItemInstance) -> int:
	return 20 * (int(item.traits.get("up", 0)) + 1) * tier(item.def_id)


static func salvage_yield(item: ItemInstance) -> Dictionary:
	var worth := tier(item.def_id) + of(item.traits)
	var out := {"scrap_metal": 1 + worth, "circuit_board": maxi(1, int(worth * 0.5))}
	if worth >= 4:
		out["steel_component"] = worth - 3
	return out
