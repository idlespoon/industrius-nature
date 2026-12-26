extends RefCounted

## Things to come back for: three small goals a day, three bigger ones a week, and anomalies at a chosen depth.
## Goals start by themselves and pay when they are finished. Nobody has to accept or hand in anything.

const Quality = preload("res://game/combat/quality.gd")
const Arsenal = preload("res://game/combat/arsenal.gd")

const DAY := 86400
const COUNT := 3
const DAILY := {
	"d_kill": {"title": "Clear the roads", "text": "Defeat %d hostiles anywhere", "type": "kill", "need": 15, "level": 1},
	"d_elite": {"title": "Pick on somebody bigger", "text": "Defeat %d elite hostiles", "type": "kill", "target": "rank:elite", "need": 2, "level": 6},
	"d_harvest": {"title": "Full hands", "text": "Harvest %d of anything", "type": "harvest", "need": 40, "level": 1},
	"d_craft": {"title": "Busy bench", "text": "Make %d things at a machine", "type": "craft", "need": 12, "level": 1},
	"d_contract": {"title": "Good for business", "text": "Finish %d contracts", "type": "contract", "need": 2, "level": 2},
	"d_scan": {"title": "Keep listening", "text": "Take %d scanner readings ({scan})", "type": "scan", "need": 4, "level": 1},
	"d_anomaly": {"title": "Quiet, please", "text": "Calm %d anomaly", "type": "anomaly", "need": 1, "level": 5},
	"d_rift": {"title": "Behind the door", "text": "Bring down the keeper of %d rift", "type": "rift", "need": 1, "level": 5},
	"d_salvage": {"title": "Lost and found", "text": "Work %d signals in open space", "type": "salvage", "need": 2, "level": 4},
	"d_raider": {"title": "Safe lanes", "text": "Destroy %d raider ships", "type": "raider", "need": 2, "level": 5},
	"d_mine": {"title": "Rock breaker", "text": "Mine %d ore from asteroids", "type": "mine", "need": 12, "level": 3},
	"d_drive": {"title": "Behind the wheel", "text": "Finish %d jobs from a vehicle terminal", "type": "vehicle_job", "need": 2, "level": 1},
	"d_cook": {"title": "Something warm", "text": "Cook %d meals", "type": "cook", "need": 2, "level": 2},
	"d_dig": {"title": "Cellar of the world", "text": "Dig in %d buried places", "type": "dig", "need": 2, "level": 2},
}
const WEEKLY := {
	"w_kill": {"title": "A quieter galaxy", "text": "Defeat %d hostiles anywhere", "type": "kill", "need": 100, "level": 1},
	"w_boss": {"title": "The big ones", "text": "Defeat %d prime hostiles", "type": "kill", "target": "rank:boss", "need": 3, "level": 7},
	"w_harvest": {"title": "Stock the shelves", "text": "Harvest %d of anything", "type": "harvest", "need": 250, "level": 1},
	"w_craft": {"title": "Master of the house", "text": "Make %d things at a machine", "type": "craft", "need": 60, "level": 1},
	"w_contract": {"title": "A name on every board", "text": "Finish %d contracts", "type": "contract", "need": 10, "level": 2},
	"w_anomaly": {"title": "Choir practice", "text": "Calm %d anomalies", "type": "anomaly", "need": 6, "level": 5},
	"w_rift": {"title": "Nobody left inside", "text": "Bring down the keepers of %d rifts", "type": "rift", "need": 4, "level": 5},
	"w_salvage": {"title": "Nobody left behind", "text": "Work %d signals in open space", "type": "salvage", "need": 8, "level": 4},
	"w_drive": {"title": "Known at every gate", "text": "Finish %d jobs from a vehicle terminal", "type": "vehicle_job", "need": 8, "level": 1},
	"w_cook": {"title": "Open kitchen", "text": "Cook %d meals", "type": "cook", "need": 10, "level": 2},
}

const MAX_DEPTH := 20
## One rule a day changes every anomaly that is tuned to depth 1 or more.
const TWISTS := {
	"crowd": {"title": "Crowded", "text": "Two more hostiles come with every wave."},
	"hurry": {"title": "Impatient", "text": "The ring drains three times as fast, and loose lights wait only 45 seconds."},
	"proud": {"title": "Proud", "text": "Every wave is led by an elite."},
}

## Tests set this. Otherwise it is the real clock.
static var now_override := -1.0


static func day() -> int:
	return int((now_override if now_override >= 0.0 else preload("res://game/clock.gd").now()) / DAY)


static func week() -> int:
	return int((day() + 3) / 7.0) # turns over on Mondays


static func twist() -> String:
	return str(TWISTS.keys()[day() % TWISTS.size()])


## The same goals for everybody of a similar level.
static func pick(pool: Dictionary, turn: int, level: int) -> Array[String]:
	var ids: Array[String] = []
	for id: String in pool:
		if level >= int(pool[id].level):
			ids.append(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("pursuits %s %d" % [pool.keys()[0], turn])
	var out: Array[String] = []
	while out.size() < COUNT and not ids.is_empty():
		var at := rng.randi() % ids.size()
		out.append(ids[at])
		ids.remove_at(at)
	return out


## Starts a new day or week when the old one is over. Returns true if something changed.
static func renew(own: Dictionary, level: int) -> bool:
	var changed := false
	for part: Array in [["day", "daily", DAILY, day()], ["week", "weekly", WEEKLY, week()]]:
		if int(own.get(part[0], -1)) == int(part[3]):
			# A goal that no longer exists gives its place to another one.
			var now: Dictionary = own.get(part[1], {})
			for id: String in now.keys():
				if goal(id).is_empty():
					now.erase(id)
					changed = true
					for other: String in part[2]:
						if not now.has(other) and level >= int(part[2][other].level):
							now[other] = 0
							break
			continue
		own[part[0]] = part[3]
		var fresh := {}
		for id in pick(part[2], part[3], level):
			fresh[id] = 0
		own[part[1]] = fresh
		changed = true
	return changed


static func goal(id: String) -> Dictionary:
	return DAILY.get(id, WEEKLY.get(id, {}))


static func text(id: String) -> String:
	return str(goal(id).text) % int(goal(id).need)


static func all_done(goals: Dictionary) -> bool:
	return goals.keys().all(func(id: String) -> bool: return int(goals[id]) >= int(goal(id).need))


static func reward(id: String, level: int) -> Dictionary:
	var size := 5.0 if WEEKLY.has(id) else 1.0
	return {"credits": roundi((45 + 6 * level) * size), "xp": roundi((60 + 20 * level) * size)}


# --- depth ---------------------------------------------------------------------------------------

static func pay(depth: int) -> float:
	return 1.0 + 0.3 * depth


## A weapon or piece of armor for a calmed anomaly. Deeper ones give better pieces.
static func gear(depth: int, level: int) -> Dictionary:
	var ids := []
	for id: String in Arsenal.WEAPONS:
		if str(Arsenal.WEAPONS[id].kind) in ["gun", "blade"] and Items.catalog().has_def(id):
			ids.append(id)
	for set_id: String in Arsenal.SETS:
		for slot: String in Arsenal.SLOTS:
			if Items.catalog().has_def("armor_%s_%s" % [set_id, slot]):
				ids.append("armor_%s_%s" % [set_id, slot])
	var top := 1 + int(level / 5.0)
	ids = ids.filter(func(id: String) -> bool: return Quality.tier(id) <= top)
	if ids.is_empty():
		return {}
	return {"id": ids.pick_random(), "quality": maxi(Quality.roll_quality(0.25 * depth), clampi(1 + int(depth / 6.0), 1, 3))}
