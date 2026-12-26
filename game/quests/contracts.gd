extends RefCounted

## Repeatable work. Every board posts four jobs each half hour, the same ones for everybody. Bigger jobs and
## better pay come with the player's level and with more dangerous worlds.

const Crafting = preload("res://game/quests/crafting.gd")
const Story = preload("res://game/quests/story.gd")
const Galaxy = preload("res://game/galaxy.gd")

const SLOT_SEC := 1800.0
const BOARDS := {
	"ind_board": {"faction": "compact", "danger": 1.0, "goods": ["iron_plate", "wood_plank", "stone_brick", "fastener", "iron_ingot", "concrete", "sunroot", "meal_ash_stew"], "ore": ["wood", "stone", "iron_ore", "copper_ore"]},
	"cin_board": {"faction": "compact", "danger": 1.3, "goods": ["steel_component", "lunite_ingot", "iron_gear", "alloy_plate", "ashbean", "meal_harbour_broth"], "ore": ["iron_ore", "stone", "lunite_ore"]},
	"mer_board": {"faction": "freehold", "danger": 1.4, "goods": ["circuit_board", "copper_wire", "fuel_cell", "power_cell", "machine_frame", "meal_surveyors_hash"], "ore": []},
	"rus_board": {"faction": "freehold", "danger": 1.7, "goods": ["cobalt_ingot", "copper_coil", "circuit_board", "rustgourd", "meal_stuffed_gourd"], "ore": ["copper_ore", "cobalt_ore"]},
	"fro_board": {"faction": "wayfinders", "danger": 2.1, "goods": ["power_cell", "steel_component", "cryo_lens", "rimeberry", "meal_rime_tart"], "ore": ["cryo_crystal", "iron_ore"]},
	"glo_board": {"faction": "wayfinders", "danger": 2.6, "goods": ["cryo_lens", "power_cell", "lumen_gel", "lampfruit", "meal_lantern_curry"], "ore": ["lumen_resin", "copper_ore"]},
	"tid_board": {"faction": "freehold", "danger": 1.5, "goods": ["fuel_cell", "copper_wire", "steel_ingot", "circuit_board", "brineleaf", "meal_harbour_broth"], "ore": []},
	"noc_board": {"faction": "freehold", "danger": 1.8, "goods": ["circuit_board", "power_cell", "fuel_cell", "machine_frame", "nightcap", "meal_midnight_noodles"], "ore": []},
}
const EXTRA_VALUE := {"concrete": 5}

## Tests set this. Otherwise it is the real clock.
static var now_override := -1.0


static func slot() -> int:
	return int((now_override if now_override >= 0.0 else preload("res://game/clock.gd").now()) / SLOT_SEC)


## Which jobs were taken is only remembered for as long as they can still be on a board.
static func prune(done: Dictionary) -> void:
	for id: String in done.keys():
		if int(id.get_slice("-", 2)) < slot() - 1:
			done.erase(id)


static func offers(board: String, level: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not BOARDS.has(board):
		return out
	var here: Dictionary = BOARDS[board]
	var site := str(Story.SPOTS[board].site)
	var kinds := ["supply", "bounty", "survey", "haul", "harvest", "raiders", "asteroids", "salvage"]
	if site == "meridian":
		kinds = ["supply", "supply", "haul", "raiders", "asteroids", "salvage"]
	elif site == "tidewater":
		kinds = ["supply", "haul", "drive", "drive", "survey", "raiders", "asteroids", "salvage"]
	elif (here.ore as Array).is_empty():
		kinds.erase("harvest")
	if site in ["cinder", "rustfall", "frosthollow", "glowmire"]:
		kinds.append_array(["anomaly", "drive"])
	elif site == "nocturne":
		kinds.append("anomaly")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s %d" % [board, slot()])
	# Fisher-Yates with the board's own dice, so that every computer posts the same jobs.
	for i in range(kinds.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: String = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = swap
	for i in 4:
		out.append(_make(board, site, here, kinds[i], i, level, rng))
	return out


static func _residents(site: String) -> int:
	var out := 0
	for camp: Dictionary in Story.CAMPS.values():
		if str(camp.site) == site:
			out += (camp.members as Array).filter(func(m: String) -> bool: return not m.ends_with(":boss")).size()
	return maxi(out, 3)


static func _make(board: String, site: String, here: Dictionary, kind: String, index: int, level: int, rng: RandomNumberGenerator) -> Dictionary:
	var grow := 1.0 + clampi(level, 1, 20) * 0.06
	var danger := float(here.danger)
	var place := str(Galaxy.SITES[site].name)
	var do := {}
	var title := ""
	var summary := ""
	var pay := 0.0
	var finish := "board"
	var cargo := 0
	match kind:
		"supply":
			var item := str(here.goods[rng.randi() % (here.goods as Array).size()])
			var value := float(Crafting.VALUES.get(item, EXTRA_VALUE.get(item, 5)))
			var need := clampi(roundi(rng.randf_range(70, 110) * grow / value), 1, 12)
			var def: ItemDef = Items.catalog().get_def(item)
			if def != null:
				need = mini(need, def.max_stack * 2)
			title = "Supply: %d %s" % [need, Story.item_name(item)]
			summary = "%s is short of supplies. Bring %d %s to any contract board." % [place, need, Story.item_name(item)]
			do = {"type": "bring", "target": item, "need": need, "to": "board", "title": "Bring %s" % Story.item_name(item)}
			pay = 35.0 + value * need * 1.7
		"harvest":
			var ore := str(here.ore[rng.randi() % (here.ore as Array).size()])
			var need := roundi(rng.randf_range(10, 18) * grow)
			title = "Harvest: %d %s" % [need, Story.item_name(ore)]
			summary = "Prove the deposits are worth a crew. Harvest %d %s. You keep what you dig." % [need, Story.item_name(ore)]
			do = {"type": "harvest", "target": ore, "need": need, "title": "Harvest %s" % Story.item_name(ore)}
			pay = 40.0 + need * float(Crafting.VALUES.get(ore, 2)) * 0.8
		"bounty":
			# Never more than live there, or the rest of the job would be waiting for them to come back.
			var need := mini(rng.randi_range(4, 8), _residents(site))
			title = "Bounty: %d hostiles" % need
			summary = "Hostiles are pressing in around %s. Put down %d of them, any kind." % [place, need]
			do = {"type": "kill", "target": "", "site": site, "need": need, "title": "Defeat hostiles at %s" % place}
			pay = need * 17.0 * danger
		"survey":
			var need := rng.randi_range(3, 5)
			title = "Survey: take %d scanner readings" % need
			summary = "Take %d scanner readings ({scan}) around %s, at least 50 metres apart." % [need, place]
			do = {"type": "scan", "target": "", "site": site, "need": need, "title": "Survey %s" % place}
			pay = need * 22.0 * danger
		"haul":
			var others := BOARDS.keys().filter(func(id: String) -> bool: return id != board)
			finish = str(others[rng.randi() % others.size()])
			var to_site := str(Story.SPOTS[finish].site)
			var to := str(Galaxy.SITES[to_site].name)
			cargo = 1
			title = "Haul: cargo for %s" % to
			summary = "Fly a sealed crate to the contract board at %s. Do not open it." % to
			do = {"type": "bring", "target": "sealed_cargo", "need": 1, "to": finish, "title": "Deliver the cargo to %s" % to}
			pay = 90.0 + 20.0 * Galaxy.distance_ly(str(Galaxy.SITES[site].system), str(Galaxy.SITES[to_site].system))
		"drive":
			title = "Delivery round: %s" % place
			summary = _round_text(site)
			pay = 150.0
		"anomaly":
			var need := rng.randi_range(1, 2)
			title = "Containment: %d anomal%s" % [need, "y" if need == 1 else "ies"]
			summary = "Something keeps singing in the hills and the crews cannot sleep. Calm %d anomal%s on any world. A scanner pulse ({scan}) points the way." % [need, "y" if need == 1 else "ies"]
			do = {"type": "anomaly", "target": "", "need": need, "title": "Calm anomalies"}
			pay = need * 85.0 * danger
		"salvage":
			var need := rng.randi_range(2, 3)
			title = "Recovery: %d signals" % need
			summary = "Something is blinking out in the dark again. Work %d signals in open space: wrecks, caches or calls for help." % need
			do = {"type": "salvage", "target": "", "need": need, "title": "Work signals in open space"}
			pay = need * 65.0
		"raiders":
			var need := rng.randi_range(2, 4)
			title = "Escort: hold off %d raiders" % need
			summary = "Raiders are hunting freighters. Destroy %d of their ships in any system." % need
			do = {"type": "raider", "target": "", "need": need, "title": "Destroy raider ships"}
			pay = need * 60.0
		_:
			var need := rng.randi_range(8, 16)
			title = "Prospecting: %d ore from asteroids" % need
			summary = "Shoot asteroids apart with your ship's guns and bring in %d units of anything." % need
			do = {"type": "mine", "target": "", "need": need, "title": "Mine asteroids"}
			pay = need * 11.0
	pay = roundf(pay * grow / 5.0) * 5.0
	var job := {
		"id": "job-%s-%d-%d" % [board, slot(), index], "title": title, "kind": "contract", "summary": summary, "finish": finish,
		"stages": [{"text": summary, "do": [do] if kind != "drive" else _round(site, rng.randi())}], "done": "Paid in full. Good work travels ahead of you.",
		"reward": {"credits": int(pay), "xp": roundi(pay * (0.5 + 0.5 * danger)), "rep": {str(here.faction): 15 + roundi(danger * 5.0)}},
	}
	if cargo > 0:
		job["cargo"] = cargo
	return job


static func _round_text(site: String) -> String:
	return "Parcels for people who live too far out to walk. %s Drive close to each marker and stay in the vehicle." % ("Boats lie at the pier, and other vehicles stand near the harbour and the landing pads." if site == "tidewater" else "Vehicles are parked near the landing pads.")


## Two places to drive to. On Tidewater both can be reached with the same vehicle.
static func _round(site: String, dice: int) -> Array:
	var domains := []
	for id: String in Story.STOPS:
		var domain := str(Story.STOPS[id].get("domain", ""))
		if str(Story.STOPS[id].site) == site and not domain in domains:
			domains.append(domain)
	var out := []
	for id: String in Story.STOPS:
		var stop: Dictionary = Story.STOPS[id]
		if str(stop.site) == site and str(stop.get("domain", "")) == str(domains[dice % domains.size()]):
			out.append({"type": "drive", "target": id, "domain": str(stop.get("domain", "")), "need": 1, "title": "%s to %s" % [{"water": "By boat", "sky": "By air", "ground": "On land"}.get(str(stop.get("domain", "")), "Drive"), stop.title]})
	return out


## There used to be races. A contract for one that is still in a save becomes a delivery round for the same pay.
static func without_race(job: Dictionary) -> Dictionary:
	for stage: Dictionary in job.get("stages", []):
		for do: Dictionary in stage.get("do", []):
			if str(do.get("type", "")) == "race":
				var site := str(do.target).get_slice("_", 0)
				job.title = "Delivery round: %s" % Galaxy.SITES[site].name
				job.summary = _round_text(site)
				job.stages = [{"text": job.summary, "do": _round(site, hash(str(job.id)))}]
				return job
	return job
