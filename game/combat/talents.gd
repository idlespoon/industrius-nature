extends RefCounted

## Four talent trees that every class can spend points in. One point comes with each level, more from rewards.
## need is how many points must already be in the tree. per is the bonus for each rank.

const TREES := {
	"assault": {"name": "Assault", "color": Color(1.0, 0.45, 0.25), "talents": {
		"t_steady": {"name": "Steady Hands", "text": "+4% gun damage", "max": 5, "need": 0, "per": {"gun": 0.04}},
		"t_edge": {"name": "Deep Cuts", "text": "+5% blade damage", "max": 5, "need": 0, "per": {"melee": 0.05}},
		"t_loader": {"name": "Quick Loader", "text": "12% faster reload", "max": 3, "need": 3, "per": {"reload": 0.12}},
		"t_eye": {"name": "Critical Eye", "text": "+2% critical chance", "max": 5, "need": 3, "per": {"crit_chance": 0.02}},
		"t_blast": {"name": "Demolition", "text": "+8% blast size and damage", "max": 3, "need": 3, "per": {"blast": 0.08}},
		"t_lethal": {"name": "Lethal Focus", "text": "+15% critical damage", "max": 3, "need": 7, "per": {"crit": 0.15}},
		"t_trigger": {"name": "Hair Trigger", "text": "4% faster attacks", "max": 3, "need": 7, "per": {"rate": 0.04}},
		"t_overkill": {"name": "Overkill", "text": "Defeating an enemy raises your damage by 25% for 5 seconds", "max": 1, "need": 12, "per": {"overkill": 1.0}},
	}},
	"guardian": {"name": "Guardian", "color": Color(0.35, 0.75, 1.0), "talents": {
		"t_tough": {"name": "Toughness", "text": "+12 health", "max": 5, "need": 0, "per": {"health": 12.0}},
		"t_cell": {"name": "Capacitor", "text": "+10 shield", "max": 5, "need": 0, "per": {"shield": 10.0}},
		"t_plate": {"name": "Hard Plating", "text": "+2% armor", "max": 5, "need": 3, "per": {"resist": 0.02}},
		"t_regen": {"name": "Second Skin", "text": "Recover 0.6 health each second", "max": 3, "need": 3, "per": {"regen": 0.6}},
		"t_fast": {"name": "Fast Cells", "text": "Shield recharges 20% faster", "max": 3, "need": 3, "per": {"shield_regen": 0.2}},
		"t_reflex": {"name": "Reflex Field", "text": "Shield recharge starts 0.5 seconds sooner", "max": 3, "need": 7, "per": {"shield_delay": 0.5}},
		"t_guard": {"name": "Perfect Guard", "text": "Guarding costs 20% less flux", "max": 3, "need": 7, "per": {"guard": 0.2}},
		"t_last": {"name": "Last Stand", "text": "Once every 90 seconds, survive a killing blow with your shield restored", "max": 1, "need": 12, "per": {"last_stand": 1.0}},
	}},
	"resonance": {"name": "Resonance", "color": Color(0.72, 0.42, 1.0), "talents": {
		"t_well": {"name": "Deep Well", "text": "+10 flux", "max": 5, "need": 0, "per": {"flux": 10.0}},
		"t_focus": {"name": "Focus", "text": "+5% power damage", "max": 5, "need": 0, "per": {"power": 0.05}},
		"t_flow": {"name": "Flow", "text": "Flux returns 10% faster", "max": 5, "need": 3, "per": {"flux_regen": 0.1}},
		"t_short": {"name": "Short Circuit", "text": "Powers recharge 4% faster", "max": 5, "need": 3, "per": {"cooldown": 0.04}},
		"t_siphon": {"name": "Siphon", "text": "+6 flux for each enemy defeated", "max": 3, "need": 7, "per": {"kill_flux": 6.0}},
		"t_leech": {"name": "Life Leech", "text": "Heal for 1.5% of the damage you deal", "max": 3, "need": 7, "per": {"lifesteal": 0.015}},
		"t_catalyst": {"name": "Catalyst", "text": "Reactions such as Shatter and Overload are 25% stronger", "max": 3, "need": 7, "per": {"react": 0.25}},
		"t_echo": {"name": "Echo", "text": "One power in four costs no flux", "max": 1, "need": 12, "per": {"echo": 0.25}},
	}},
	"explorer": {"name": "Explorer", "color": Color(1.0, 0.8, 0.3), "talents": {
		"t_fleet": {"name": "Fleet Foot", "text": "+2% speed", "max": 5, "need": 0, "per": {"speed": 0.02}},
		"t_study": {"name": "Quick Study", "text": "+4% experience", "max": 5, "need": 0, "per": {"xp": 0.04}},
		"t_medic": {"name": "Field Medicine", "text": "+10% healing", "max": 3, "need": 3, "per": {"heal": 0.1}},
		"t_salvage": {"name": "Salvager", "text": "8% more loot from enemies", "max": 5, "need": 3, "per": {"loot": 0.08}},
		"t_sense": {"name": "Treasure Sense", "text": "10% better chance of quality gear", "max": 5, "need": 7, "per": {"luck": 0.1}},
		"t_wander": {"name": "Wanderer", "text": "Recover 3% health each second when out of danger", "max": 1, "need": 12, "per": {"wander": 0.03}},
	}},
}

const MASTERY_MAX := 12
const POWER_RANK_MAX := 5
const ULTIMATE_AT := 3


static func find(id: String) -> Dictionary:
	for tree: String in TREES:
		if TREES[tree].talents.has(id):
			var out: Dictionary = (TREES[tree].talents[id] as Dictionary).duplicate()
			out.tree = tree
			return out
	return {}


static func bonuses(ranks: Dictionary) -> Dictionary:
	var out := {}
	for id: String in ranks:
		var talent := find(id)
		if talent.is_empty():
			continue
		var rank := clampi(int(ranks[id]), 0, int(talent.max))
		for key: String in talent.per:
			out[key] = float(out.get(key, 0.0)) + float(talent.per[key]) * rank
	return out


static func points_in(ranks: Dictionary, tree: String) -> int:
	var total := 0
	for id: String in TREES[tree].talents:
		total += int(ranks.get(id, 0))
	return total


static func spent(ranks: Dictionary) -> int:
	var total := 0
	for id: String in ranks:
		total += int(ranks[id])
	return total


## Empty when a point may be spent, otherwise the reason it may not.
static func block_reason(ranks: Dictionary, id: String, free: int) -> String:
	var talent := find(id)
	if talent.is_empty():
		return "Unknown talent"
	if int(ranks.get(id, 0)) >= int(talent.max):
		return "Complete"
	if points_in(ranks, talent.tree) < int(talent.need):
		return "Needs %d points in %s" % [talent.need, TREES[talent.tree].name]
	if free <= 0:
		return "No points left"
	return ""


## Experience that a class needs for a mastery rank.
static func mastery_xp(rank: int) -> int:
	return 0 if rank <= 0 else int(140.0 * pow(rank, 1.6))


static func mastery_rank(xp: int) -> int:
	var rank := 0
	while rank < MASTERY_MAX and xp >= mastery_xp(rank + 1):
		rank += 1
	return rank
