extends RefCounted

## Who moves into a house a player has furnished, what they pay and the small jobs they give.
## Only rules and texts; net/structures.gd keeps the tenants and scenes/structures/tenant.gd shows them.

const Furnishings = preload("res://game/furnishings.gd")

const NEEDS_POINTS := 5 # pieces of furniture, bed and light included
const SETTLE_SECONDS := 60.0 # how long a house has to be ready before somebody moves in
const NOTICE_SECONDS := 180.0 # how long a tenant puts up with missing furniture
const RENT_PER_HOUR := 15
const RENT_HOURS := 8 # rent waits in the box for this long, then it stops growing
const JOB_SECONDS := 7200.0

## The first kind whose furniture is there in the largest number moves in; a settler takes any house.
const KINDS := {
	"engineer": {
		"title": "Engineer", "likes": ["crew_workbench", "crew_furnace", "crew_fabricator", "computer", "fan_big", "barrel_coolant", "barrel_fuel"], "hint": "machines, a computer or a workbench",
		"names": ["Orrin Vale", "Tamsin Rook", "Bex Halloran"], "look": 0,
		"lines": ["A house with its own machines. I had stopped looking for one.", "That hum in the wall is a good hum. I will tell you when it is not.", "I sleep better next to something I can repair."],
		"wants": {"copper_wire": 12, "fastener": 20, "circuit_board": 3},
	},
	"botanist": {
		"title": "Botanist", "likes": ["planter", "specimen_pod", "specimen_oculus", "specimen_cyclop"], "hint": "planters and specimens",
		"names": ["Ilse Marrow", "Dov Fenwick", "Nerys Calloway"], "look": 1,
		"lines": ["The planter by the wall likes you. It leans when you come in.", "Give me light and water and I will make any world smell of rain.", "Please do not feed the specimens. They pretend to be hungry."],
		"wants": {"wood_plank": 20, "stone_brick": 16, "copper_ore": 20},
	},
	"trader": {
		"title": "Trader", "likes": ["shelf_low", "shelf_tall", "supply_chest", "locker", "cargo_crate", "cargo_crate_large", "crate_tarp", "ammo_box"], "hint": "shelves, chests and crates",
		"names": ["Cassian Drew", "Maud Ostrander", "Piet Lanning"], "look": 2,
		"lines": ["Shelves! You have no idea how rare a straight shelf is out here.", "Buy where it is dull, sell where it is dangerous. That is the whole trade.", "I count everything twice. The second time is for pleasure."],
		"wants": {"iron_plate": 5, "iron_ingot": 8, "scrap_metal": 18},
	},
	"navigator": {
		"title": "Navigator", "likes": ["holo_map", "holo_planet", "model_ship", "command_chair", "poster_nebula", "poster_planet", "screen"], "hint": "star maps, globes, screens and a model ship",
		"names": ["Sela Whitlock", "Joram Pike", "Anneke Strand"], "look": 3,
		"lines": ["I fly every route on that map before I fall asleep.", "Planets are fine places to wait for the next ship.", "Somebody drew this chart with great care and one mistake. I will not say where."],
		"wants": {"circuit_board": 3, "copper_ingot": 8, "steel_component": 2},
	},
	"settler": {
		"title": "Settler", "likes": [], "hint": "any cosy house",
		"names": ["Wren Abbot", "Tobin Marsh", "Hesper Lowe"], "look": 4,
		"lines": ["Four walls and a warm light. That is all I asked for.", "You can hear the wind and not feel it. That is what a house is.", "I keep the floor swept. It seemed the least I could do."],
		"wants": {"wood_plank": 20, "fastener": 18, "stone_brick": 16},
	},
}


static func is_bed(def_id: String) -> bool:
	return def_id == "bunk"


static func is_light(def_id: String) -> bool:
	return def_id.begins_with("lamp_") or def_id.begins_with("neon_")


## pieces: the furniture in a house by its id. Returns what is missing, in words, or who would like to live there.
static func judge(pieces: Array) -> Dictionary:
	var out := {"kind": "", "missing": PackedStringArray()}
	if not pieces.any(is_bed):
		out.missing.append("a bunk")
	if not pieces.any(is_light):
		out.missing.append("a light")
	if pieces.size() < NEEDS_POINTS:
		out.missing.append("%d more pieces of furniture" % (NEEDS_POINTS - pieces.size()))
	if not out.missing.is_empty():
		return out
	out.kind = "settler"
	var most := 1
	for kind: String in KINDS:
		var liked := pieces.filter(func(id: String) -> bool: return id in KINDS[kind].likes).size()
		if liked > most:
			most = liked
			out.kind = kind
	return out


## A tenant who moves in now. pick makes the choice of the name the same in tests.
static func move_in(kind: String, now: float, pick: int) -> Dictionary:
	var names: Array = KINDS[kind].names
	return {"kind": kind, "name": names[posmod(pick, names.size())], "since": now, "paid": now, "job": {}, "job_at": now, "bad": 0.0}


## Credits in the rent box. It stops growing after RENT_HOURS, so an empty house earns no more than a day's visit.
static func rent(tenant: Dictionary, now: float) -> int:
	return floori(clampf((now - float(tenant.paid)) / 3600.0, 0.0, RENT_HOURS) * RENT_PER_HOUR)


## The job a tenant has right now: {item, qty, pay}. Empty while they need nothing.
## Pays a little more than the material costs at a terminal, once in a while.
static func job(tenant: Dictionary, now: float, prices: Dictionary, pick: int) -> Dictionary:
	if not (tenant.job as Dictionary).is_empty():
		return tenant.job
	if now < float(tenant.job_at):
		return {}
	var wants: Dictionary = KINDS[str(tenant.kind)].wants
	var item: String = wants.keys()[posmod(pick, wants.size())]
	return {"item": item, "qty": int(wants[item]), "pay": roundi(int(wants[item]) * int(prices[item]) * 1.25) + 12}


## Saved numbers come back as floats and may be damaged. Returns an empty dictionary when it makes no sense.
static func clean(saved: Variant, prices: Dictionary) -> Dictionary:
	if not saved is Dictionary or not KINDS.has(str(saved.get("kind", ""))):
		return {}
	var out := move_in(str(saved.kind), 0.0, 0)
	out.name = str(saved.get("name", out.name)).left(40)
	for key: String in ["since", "paid", "job_at"]:
		out[key] = float(saved.get(key, 0.0)) if typeof(saved.get(key)) in [TYPE_INT, TYPE_FLOAT] else 0.0
	var task: Variant = saved.get("job", {})
	if task is Dictionary and prices.has(str(task.get("item", ""))) and int(task.get("qty", 0)) > 0:
		out.job = {"item": str(task.item), "qty": int(task.qty), "pay": clampi(int(task.get("pay", 0)), 0, 500)}
	return out
