extends RefCounted

## Every number that decides how close combat feels, in one place, so that it can be tuned after playing.
## Times are seconds. Shares are of the weapon's own "cooldown", so a katana is quick and a maul is slow.

# --- Blades. A tap is a light attack. Holding the button turns the same movement into a heavy one.
const LIGHT: Array[Dictionary] = [
	{"clip": "attack", "wind": 0.30, "rest": 0.62, "damage": 0.95, "poise": 10.0, "stamina": 8.0},
	{"clip": "attack_b", "wind": 0.28, "rest": 0.62, "damage": 1.0, "poise": 10.0, "stamina": 8.0},
	{"clip": "attack_c", "wind": 0.42, "rest": 0.95, "damage": 1.4, "poise": 18.0, "stamina": 11.0},
]
const HEAVY := {"clip": "slam", "wind": 0.85, "rest": 1.0, "damage": 2.5, "poise": 34.0, "stamina": 22.0, "knock": 3.0, "reach": 0.4}
const HOLD_SEC := 0.24 # held this long, a light attack becomes a heavy one
const CHAIN_SEC := 0.45 # time after an attack in which the next one continues the chain
const LIGHT_MOVE := 0.55 # share of walking speed left while attacking
const HEAVY_MOVE := 0.2
const TIRED_DAMAGE := 0.6 # a light attack without stamina
const WEIGHT := 0.18 # extra poise damage and stamina for each unit of weapon weight

## The server lets an attack land earlier by the time its order was under way, but never by more than this.
const LAG_MAX := 0.1
const LAG_WIND_LEFT := 0.35 # and at least this share of the wind-up stays

# --- Guarding.
const PARRY_SEC := 0.2 # a blow that meets a guard this fresh is turned aside
const PARRY_REST := 0.35 # the guard must have been down this long before it can parry again
const PARRY_STAGGER := 1.5
const PARRY_FLUX := 12.0
const GUARD_FACING := 0.15
const GUARD_COST := 0.9 # stamina for each point of damage stopped
const BREAK_STAGGER := 0.9
const BREAK_LOCK := 1.2

# --- Poise. Hits wear it down, and whoever has none left staggers.
const POISE_WAIT := 2.5
const POISE_REGEN := 0.4 # share of the whole each second
const STAGGER_SEC := 0.85
const STEADY_SEC := 1.4 # after a stagger nothing can cause the next one for this long
const SHOT_POISE := 0.12 # poise damage for each point of damage from anything that is not a blade
const RANK_POISE := {"normal": 1.0, "elite": 1.6, "chief": 2.0, "boss": 2.6}
const RANK_STAGGER := {"normal": 1.0, "elite": 0.85, "chief": 0.75, "boss": 0.65}
const PLAYER_POISE := 30.0
const PLAYER_STAGGER := 0.4
const HEAVY_STANDS := 0.4 # share of poise damage a player takes while winding up a heavy attack

# --- Enemies show a blow before it lands. The strong ones take longer.
const ENEMY_WIND: Array = [[60.0, 0.42], [150.0, 0.55], [400.0, 0.7], [INF, 0.85]]
const ENEMY_AIM_LOCK := 0.2 # they stop turning this long before the blow, so a step aside works
const ENEMY_FACING := 0.35


static func enemy_wind(health: float) -> float:
	for entry: Array in ENEMY_WIND:
		if health < float(entry[0]):
			return float(entry[1])
	return 0.85


static func enemy_poise(health: float, rank: String) -> float:
	return (16.0 + health * 0.08) * float(RANK_POISE.get(rank, 1.0))


static func heft(w: Dictionary) -> float:
	return 1.0 + (float(w.get("weight", 1.0)) - 1.0) * WEIGHT


## How long before the hit, after taking off the time the order needed to arrive.
static func wind_left(wind: float, round_trip: float) -> float:
	return maxf(wind * LAG_WIND_LEFT, wind - clampf(round_trip, 0.0, LAG_MAX))
