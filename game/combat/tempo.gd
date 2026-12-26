extends RefCounted

## Every number that decides how close combat feels, in one place, so that it can be tuned after playing.
## Times are seconds. Shares are of the weapon's own "cooldown", so a katana is quick and a maul is slow.

# --- Blades. A tap is a light attack. Whoever keeps holding the button follows it with a heavy one.
const LIGHT: Array[Dictionary] = [
	{"wind": 0.30, "rest": 0.62, "damage": 0.95, "poise": 10.0, "stamina": 8.0},
	{"wind": 0.28, "rest": 0.62, "damage": 1.0, "poise": 10.0, "stamina": 8.0},
	{"wind": 0.42, "rest": 0.95, "damage": 1.4, "poise": 18.0, "stamina": 11.0},
]
const HEAVY := {"wind": 0.95, "rest": 1.0, "damage": 2.1, "poise": 34.0, "stamina": 20.0, "knock": 3.0, "reach": 0.4}
const HOLD_SEC := 0.24 # held this long, the heavy attack begins
## The clips of quick and of broad weapons, and the second in which each one strikes (tools/arms/clip_beats.gd).
## They play faster or slower so that this moment meets the blow.
const CLIPS := {
	"quick": [["Sword_Light_A", 0.20], ["Sword_Light_B", 0.25], ["Sword_Light_C", 0.47], ["Sword_Heavy_A", 0.38]],
	"broad": [["Sword_Regular_A", 0.25], ["Sword_Regular_B", 0.27], ["Sword_Heavy_B", 0.40], ["Sword_Heavy_C", 0.53]],
}
## Recorded moves for each way of holding a weapon: three light ones and the heavy one. A quick weapon whose blow comes
## too soon for one of them uses the clips above, and so does a computer that does not have the files.
const RECORDED := {
	"1H": [[], [], [], ["Attack1H02_R", 0.42]],
	"2H": [["Attack2H01", 0.57], ["Attack2H02", 0.76], ["Attack2H04", 0.48], ["Attack2H02", 0.83]],
	"Polearm": [["AttackPolearm04", 0.35], ["AttackPolearm01", 0.40], ["AttackPolearm02", 0.45], ["AttackPolearm03", 0.62]],
}
const GUARDS := {"1H": "Parry1H01_R", "2H": "Parry2H01", "Polearm": "ParryPolearm01"}
const GUARD_LOOP := 1.2 # the guard pose starts again after this long
const BROAD_FROM := 1.3 # weapon weight
const CLIP_SPEED := Vector2(0.6, 2.9)
const FREE_REST := 0.35 # share of the recovery after which a dodge or a block may end it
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


static func clip(w: Dictionary, at: int, wind: float, stance: String, anim: AnimationPlayer) -> String:
	wind = maxf(wind, 0.02)
	var one: Array = RECORDED.get(stance, [[], [], [], []])[at]
	if one.is_empty() or anim == null or not anim.has_animation(str(one[0])) or float(one[1]) / wind > CLIP_SPEED.y:
		one = CLIPS["broad" if float(w.get("weight", 1.0)) >= BROAD_FROM else "quick"][at]
	return "%s@%.2f" % [one[0], clampf(float(one[1]) / wind, CLIP_SPEED.x, CLIP_SPEED.y)]


static func heft(w: Dictionary) -> float:
	return 1.0 + (float(w.get("weight", 1.0)) - 1.0) * WEIGHT


## How long before the hit, after taking off the time the order needed to arrive.
static func wind_left(wind: float, round_trip: float) -> float:
	return maxf(wind * LAG_WIND_LEFT, wind - clampf(round_trip, 0.0, LAG_MAX))


## The second in which a movement such as "Sword_Light_A@1.59" strikes.
static func strike_time(action: String) -> float:
	var name := action.get_slice("@", 0)
	var speed := maxf(action.get_slice("@", 1).to_float(), 0.1) if "@" in action else 1.0
	for table: Dictionary in [CLIPS, RECORDED]:
		for kind: String in table:
			for one: Array in table[kind]:
				if not one.is_empty() and one[0] == name:
					return float(one[1]) / speed
	return 0.2 / speed


## One movement may be a quick light attack and a slow heavy one.
static func is_heavy(action: String) -> bool:
	var name := action.get_slice("@", 0)
	if name == "Attack2H02" and action.get_slice("@", 1).to_float() > 1.8:
		return false
	for table: Dictionary in [CLIPS, RECORDED]:
		for kind: String in table:
			if not table[kind][3].is_empty() and table[kind][3][0] == name:
				return true
	return false


static func is_light(action: String) -> bool:
	var name := action.get_slice("@", 0)
	for table: Dictionary in [CLIPS, RECORDED]:
		for kind: String in table:
			for one: Array in table[kind].slice(0, 3):
				if not one.is_empty() and one[0] == name:
					return true
	return false
