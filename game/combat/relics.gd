extends RefCounted

## What makes a build: bonuses for wearing pieces of one armor set, and the special effect of every relic weapon.
## Set bonuses use the same keys as talents. A relic's effect is stored in ItemInstance.traits as {"relic": id}.

const SETS := {
	"nomad": {2: {"text": "+6% speed", "gives": {"speed": 0.06}}, 4: {"text": "Recover 2% health each second when out of danger, better finds", "gives": {"wander": 0.02, "luck": 0.15}}},
	"aegis": {2: {"text": "+6% gun damage", "gives": {"gun": 0.06}}, 4: {"text": "20% faster reload, +30 shield", "gives": {"reload": 0.2, "shield": 30.0}}},
	"bastion": {2: {"text": "+25 health", "gives": {"health": 25.0}}, 4: {"text": "+5% armor, +15% blast size and damage", "gives": {"resist": 0.05, "blast": 0.15}}},
	"shade": {2: {"text": "+4% critical chance", "gives": {"crit_chance": 0.04}}, 4: {"text": "+35% critical damage", "gives": {"crit": 0.35}}},
	"lifeline": {2: {"text": "+15% healing", "gives": {"heal": 0.15}}, 4: {"text": "Recover 1.5 health each second, powers recharge 8% faster", "gives": {"regen": 1.5, "cooldown": 0.08}}},
	"luminar": {2: {"text": "Flux returns 15% faster", "gives": {"flux_regen": 0.15}}, 4: {"text": "+10% blade damage, guarding costs 30% less", "gives": {"melee": 0.1, "guard": 0.3}}},
	"umbral": {2: {"text": "+8% power damage", "gives": {"power": 0.08}}, 4: {"text": "Heal for 2% of the damage you deal, +6 flux for each defeat", "gives": {"lifesteal": 0.02, "kill_flux": 6.0}}},
	"voidwalker": {2: {"text": "Shield recharges 25% faster", "gives": {"shield_regen": 0.25}}, 4: {"text": "Reactions are 40% stronger, +25 shield", "gives": {"react": 0.4, "shield": 25.0}}},
}

## "every" counts hits; "defeat" happens when an enemy falls.
const RELICS := {
	"arc": {"name": "of the Storm", "text": "Every fourth hit jumps to two more enemies for half its damage", "every": 4},
	"winter": {"name": "of Winter", "text": "Every fourth hit chills the enemy for 3 seconds", "every": 4},
	"static": {"name": "of Static", "text": "Every fifth hit stuns the enemy for a moment", "every": 5},
	"pyre": {"name": "of the Pyre", "text": "Enemies you defeat explode"},
	"hunger": {"name": "of Hunger", "text": "Each defeat restores 12% of your health"},
}


## The bonuses of every set with at least two pieces worn. pieces is {set: count}.
static func set_bonus(pieces: Dictionary) -> Dictionary:
	var out := {}
	for id: String in pieces:
		for need: int in SETS.get(id, {}):
			if int(pieces[id]) >= need:
				var gives: Dictionary = SETS[id][need].gives
				for key: String in gives:
					out[key] = float(out.get(key, 0.0)) + float(gives[key])
	return out


static func relic(traits: Dictionary) -> Dictionary:
	return RELICS.get(str(traits.get("relic", "")), {})
