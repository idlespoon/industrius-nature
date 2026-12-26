extends RefCounted

## What a company works on together: three ventures a week, the same for every company, and the renown that
## all its work adds up to. Renown is never lost, and every level makes the store and the company bigger.

const Pursuits = preload("res://game/quests/pursuits.gd")
const WEEKLY := {
	"v_kill": {"title": "Clear the lanes", "text": "Defeat %d hostiles together", "type": "kill", "need": 120},
	"v_boss": {"title": "Big game", "text": "Defeat %d prime hostiles together", "type": "kill", "rank": "boss", "need": 4},
	"v_harvest": {"title": "Fill the hold", "text": "Harvest %d of anything together", "type": "harvest", "need": 400},
	"v_craft": {"title": "Works outing", "text": "Make %d things at machines together", "type": "craft", "need": 80},
	"v_contract": {"title": "Under one name", "text": "Finish %d contracts together", "type": "contract", "need": 12},
	"v_anomaly": {"title": "Deep listening", "text": "Calm %d anomalies together", "type": "anomaly", "need": 7},
	"v_rift": {"title": "Expedition", "text": "Bring down the keepers of %d rifts together", "type": "rift", "need": 5},
	"v_salvage": {"title": "Search and rescue", "text": "Work %d signals in open space together", "type": "salvage", "need": 9},
	"v_drive": {"title": "Company cars", "text": "Finish %d jobs from vehicle terminals together", "type": "vehicle_job", "need": 10},
}
const COUNT := 3
const RENOWN := 100
const CREDITS := 300
## What single pieces of work add, whoever in the company does them.
const PER_DEED := {"contract": 5, "anomaly": 5, "rift": 8, "vehicle_job": 2, "salvage": 2, "race": 2}
const LEVELS := [0, 100, 250, 500, 900, 1500, 2400, 3600, 5200, 7500]


static func pick(week: int) -> Array[String]:
	var ids: Array[String] = []
	ids.assign(WEEKLY.keys())
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("ventures %d" % week)
	while ids.size() > COUNT:
		ids.remove_at(rng.randi() % ids.size())
	return ids


## Four people have two and a half times the work of one, so that friends are always a help.
static func need(id: String, members: int) -> int:
	return roundi(float(WEEKLY[id].need) * (1.0 + 0.5 * (clampi(members, 1, 9) - 1)))


## 1 to 10.
static func level(renown: int) -> int:
	var out := 1
	for i in LEVELS.size():
		if renown >= int(LEVELS[i]):
			out = i + 1
	return out


static func store_room(at: int) -> int:
	return 500 + 250 * at


static func gear_room(at: int) -> int:
	return 10 + 5 * at


static func member_room(at: int) -> int:
	return 10 + 2 * at


static func counts(id: String, kind: String, more: Dictionary) -> bool:
	var goal: Dictionary = WEEKLY.get(id, {})
	return not goal.is_empty() and str(goal.type) == kind and (not goal.has("rank") or str(more.get("rank", "")) == str(goal.rank))
