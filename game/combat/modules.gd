extends RefCounted

## Suit modules: protection against a planet's heat, cold and bad air. Each is built and improved from materials,
## and each also helps in a fight. A suit has room for two, and a third from level 12, so a trip needs a plan.
## game/hazards.gd names the hazards; player.hazard_guard(kind) answers with guard() for what is fitted.

const TOP := 3
const GUARD := [0.0, 0.5, 0.75, 0.95]
const THIRD_AT := 12

## bonus is for each rank.
const MODULES := {
	"heat": {"name": "Coolant Mesh", "text": "Protects against heat.", "bonus": {"flux_regen": 0.06}, "gain": "%d%% faster flux", "part": "copper_coil"},
	"cold": {"name": "Ember Lining", "text": "Protects against cold.", "bonus": {"health": 8.0}, "gain": "%d more health", "part": "wildlife_hide"},
	"toxic": {"name": "Air Scrubber", "text": "Protects against toxic air.", "bonus": {"regen": 0.2}, "gain": "%.1f health each second", "part": "charcoal"},
}


static func room(level: int) -> int:
	return 3 if level >= THIRD_AT else 2


static func guard(ranks: Dictionary, fitted: Array, kind: String) -> float:
	return float(GUARD[clampi(int(ranks.get(kind, 0)), 0, TOP)]) if kind in fitted else 0.0


## What the next rank costs, or {} at the top.
static func cost(id: String, rank: int) -> Dictionary:
	if not MODULES.has(id) or rank >= TOP:
		return {}
	var out := {"iron_plate": 2 + 2 * rank, "circuit_board": 1 + rank}
	out[MODULES[id].part] = 2 + 2 * rank
	if rank == TOP - 1:
		out["steel_component"] = 2
	return out


static func gain(id: String, rank: int) -> String:
	var value: float = (MODULES[id].bonus as Dictionary).values()[0] * rank
	return str(MODULES[id].gain) % (value * 100.0 if id == "heat" else value)
