extends Node

## Quests, contracts, discoveries, reputation and fabrication rank (autoload: Journal).
## The server keeps every character's state and decides everything. Clients hold a copy of their own in `mine`.
## Runs in the galaxy world only; everywhere else nothing is locked and nothing is tracked.

const Story = preload("res://game/quests/story.gd")
const Crafting = preload("res://game/quests/crafting.gd")
const Contracts = preload("res://game/quests/contracts.gd")
const Professions = preload("res://game/quests/professions.gd")
const Pursuits = preload("res://game/quests/pursuits.gd")
const Galaxy = preload("res://game/galaxy.gd")
const VehicleCatalog = preload("res://game/vehicle_catalog.gd")
const PLACES := "res://scenes/quests/quest_places.gd"
const Quality = preload("res://game/combat/quality.gd")
const Arsenal = preload("res://game/combat/arsenal.gd")
const Guards = preload("res://game/quests/guards.gd")
const Variety = preload("res://items/variety.gd")
## A quest teaches the class you play about as much as it teaches you.
const MASTERY_SHARE := 0.5
const Anomalies = preload("res://net/anomalies.gd")

## This client's own state changed.
signal changed
## Something worth a banner: kind is "quest", "done", "found", "rank", "rep", "info".
signal notice(kind: String, title: String, text: String)
## A survey pulse came back: [{at, near, label, text}].
signal scanned(from: Vector3, reach: float, echoes: Array)

const TALK_RANGE := 5.5
const LANDMARK_RANGE := 14.0
const DIVE_RANGE := 9.0
const SCAN_SEC := 4.0
const SCAN_SPACING := 50.0
const MAX_CONTRACTS := 3
const FUEL_PER_CELL := 25.0

var active := false
var anomalies: Node
var mine := {}
var spots := {} # spot id -> Node3D, on every computer
var states := {} # server: character id -> state
var _built_for: Node
var _poll := 0.0
const SONG_STEP := 0.8 # seconds between two notes of the bell flowers
## Long enough that nobody takes the bell they just rang for the first note.
const SONG_PAUSE := 1.8
var _races := {} # character id -> {puzzle: {...}} progress that is not worth saving
var _scan_at := {} # character id -> msec
var _dirty := {}
var company: Node
var rifts: Node
var homestead: Node
var guardians: Node
## Food, drink and small trade over a counter.
var counters: Node
var prospecting: Node
var last_paid := {} # server: what the latest job was made from, {item id: how many}
## Home worlds of the classes and their training yards.
var origins: Node
var _was_at := {} # character id -> site
var _pieces := {} # character id -> buildings owned at the last look
var _talking_to := "" # who the player is speaking with while an event is handled


func _ready() -> void:
	Crafting.install()
	anomalies = Anomalies.new()
	anomalies.name = "Anomalies"
	add_child(anomalies)
	rifts = load("res://net/rifts.gd").new()
	rifts.name = "Rifts"
	add_child(rifts)
	homestead = load("res://net/homestead.gd").new()
	homestead.name = "Homestead"
	add_child(homestead)
	guardians = load("res://net/guardians.gd").new()
	guardians.name = "Guardians"
	add_child(guardians)
	company = load("res://net/company.gd").new()
	company.name = "Company"
	add_child(company)
	counters = load("res://net/counters.gd").new()
	counters.name = "Counters"
	add_child(counters)
	prospecting = load("res://net/prospecting.gd").new()
	prospecting.name = "Prospecting"
	add_child(prospecting)
	origins = load("res://net/origins.gd").new()
	origins.name = "Origins"
	add_child(origins)
	multiplayer.server_disconnected.connect(_reset)


func _reset() -> void:
	mine = {}
	states.clear()
	_races.clear()
	_pieces.clear()
	if anomalies != null:
		anomalies.reset()
	if company != null:
		company.reset()
	if rifts != null:
		rifts.reset()
	if homestead != null:
		homestead.reset()
	if guardians != null:
		guardians.reset()
	if origins != null:
		origins.reset()


## Tests turn the system on without a world.
func begin() -> void:
	active = true


func _process(delta: float) -> void:
	var world: Node = Fleet.world if Fleet and Fleet.active else null
	if world != _built_for:
		_built_for = world
		spots.clear()
		_reset()
		active = world != null
		if world != null and world.is_inside_tree():
			var places: Node = load(PLACES).new()
			places.name = "QuestPlaces"
			world.add_child(places)
	if not active or not _is_server():
		return
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.5
		_look_around()
	for cid: String in _dirty.keys():
		_dirty.erase(cid)
		_send_state(cid)


func _is_server() -> bool:
	return multiplayer.multiplayer_peer == null or multiplayer.is_server()


# --- state ---------------------------------------------------------------------------------------

func fresh_state() -> Dictionary:
	return {"active": {}, "done": {}, "tracked": "", "found": {}, "codex": [], "rep": {}, "craft_xp": 0, "made": [], "blueprints": [],
		"contracts": {}, "contract_done": {}, "contract_count": 0, "sites": [], "systems": [], "scans": [], "ending": "", "case": {}, "mastery": {}, "calling": "", "prism": false, "goals": {}, "depth": 0, "tune": 0, "rifts": {}, "rift_back": [], "honors": {}, "garden": {}, "catalog": {}, "sets": {}, "meal": {}, "path": "", "assays": [], "training": {"medals": {}, "best": {}, "day": 0, "earned": 0}}


func state_of(character_id: String) -> Dictionary:
	if not states.has(character_id):
		states[character_id] = fresh_state()
		for qid: String in Story.QUESTS:
			if bool(Story.QUESTS[qid].get("auto", false)):
				_start(character_id, qid)
	return states[character_id]


## Called while a saved character is applied.
func load_blob(character_id: String, blob: Dictionary) -> void:
	if not active and Fleet and Fleet.active:
		active = true
	if blob.is_empty() or character_id.is_empty():
		states.erase(character_id)
		return
	var state := fresh_state()
	for key: String in state:
		if blob.has(key) and typeof(blob[key]) == typeof(state[key]) or (state[key] is int and blob.get(key) is float):
			state[key] = blob[key].duplicate(true) if blob[key] is Dictionary or blob[key] is Array else blob[key]
	var kept := {}
	for id: String in state.case: # a variety this build does not know becomes the plain material
		kept[Variety.safe(id)] = int(kept.get(Variety.safe(id), 0)) + int(state.case[id])
	state.case = kept
	state.craft_xp = int(state.craft_xp)
	state.contract_count = int(state.contract_count)
	for id: String in state.rep.keys():
		state.rep[id] = int(state.rep[id])
	for id: String in state.contracts:
		state.contracts[id] = Contracts.without_race(state.contracts[id])
	# Quests that no longer exist, or have fewer steps than they had, must not block the journal.
	for qid: String in state.active.keys():
		var def := quest_def(state, qid)
		var stage := int(state.active[qid].get("stage", 0))
		if def.is_empty() or stage > (def.stages as Array).size():
			state.active.erase(qid)
			state.contracts.erase(qid)
			continue
		var have := []
		var saved: Array = state.active[qid].get("have", [])
		if stage < (def.stages as Array).size():
			for i in (def.stages[stage].do as Array).size():
				have.append(int(saved[i]) if i < saved.size() else 0)
		state.active[qid] = {"stage": stage, "have": have}
	if not state.active.has(state.tracked):
		state.tracked = ""
	states[character_id] = state
	_dirty[character_id] = true


func save_blob(character_id: String) -> Dictionary:
	return (states[character_id] as Dictionary).duplicate(true) if states.has(character_id) else {}


func _touch(character_id: String) -> void:
	_dirty[character_id] = true
	if Persist:
		Persist.mark_character_dirty(character_id)


func _send_state(character_id: String) -> void:
	var player := _player_of(character_id)
	if player == null:
		return
	var peer_id := int(player.owner_peer_id)
	if _remote(peer_id):
		_receive_state.rpc_id(peer_id, state_of(character_id))
	elif not multiplayer.is_server() or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_receive_state(state_of(character_id).duplicate(true))


@rpc("authority", "reliable", "call_remote")
func _receive_state(state: Dictionary) -> void:
	mine = state
	changed.emit()


## A client that has just loaded the world asks for its state, because an earlier send may have been missed.
@rpc("any_peer", "reliable", "call_remote")
func request_state() -> void:
	var player := _sender()
	if player != null:
		_dirty[str(player.character_id)] = true
		renew_goals(player)
		anomalies.send_all(int(player.owner_peer_id))
		rifts.send_to(player)
		homestead.send_to(player)


# --- quests --------------------------------------------------------------------------------------

func quest_def(state: Dictionary, qid: String) -> Dictionary:
	if (state.get("contracts", {}) as Dictionary).has(qid):
		return state.contracts[qid]
	return Story.QUESTS.get(qid, {})


func offered(state: Dictionary, qid: String) -> bool:
	if state.done.has(qid) or state.active.has(qid):
		return false
	# A class's own quests are only for whoever began on that class's world.
	if Story.QUESTS[qid].has("class") and str(Story.QUESTS[qid].class) != str(state.path):
		return false
	# Hunting work needs the camps, and those need the enemies.
	if Story.QUESTS[qid].has("camp") and not ResourceLoader.exists("res://scenes/enemies/encounter.gd"):
		return false
	for need: String in Story.QUESTS[qid].get("after", []):
		if not state.done.has(need):
			return false
	var trust: Array = Story.QUESTS[qid].get("trust", [])
	if not trust.is_empty() and rep_of(state, str(trust[0])) < int(trust[1]):
		return false
	return true


## A new character who begins on a class's own world gets that class's quest marked "first" instead of A Cold Start.
## Does nothing for anybody who has already finished something. True when a quest began.
func start_path(cid: String, class_id: String) -> bool:
	var state := state_of(cid)
	if not state.done.is_empty() or not str(state.path).is_empty():
		return false
	for qid: String in Story.QUESTS:
		var def: Dictionary = Story.QUESTS[qid]
		if str(def.get("class", "")) == class_id and bool(def.get("first", false)):
			state.path = class_id
			for old: String in state.active.keys():
				if bool(quest_def(state, old).get("auto", false)):
					state.active.erase(old)
			_start(cid, qid)
			return true
	return false


## Quests that another one stands in for: they count as done and pay nothing.
func skip(state: Dictionary, quests: Array) -> void:
	for qid: String in quests:
		state.active.erase(qid)
		if not state.done.has(qid):
			state.done[qid] = ""


func ready_to_finish(state: Dictionary, qid: String) -> bool:
	return state.active.has(qid) and int(state.active[qid].stage) >= (quest_def(state, qid).stages as Array).size()


## The step a quest is at, or {} when only the report is left.
func current_stage(state: Dictionary, qid: String) -> Dictionary:
	var stages: Array = quest_def(state, qid).get("stages", [])
	var at := int(state.active.get(qid, {}).get("stage", 0))
	return stages[at] if at < stages.size() else {}


func _start(cid: String, qid: String) -> void:
	var state: Dictionary = states[cid]
	state.active[qid] = {"stage": 0, "have": []}
	_enter_stage(cid, qid, 0)
	var def := quest_def(state, qid)
	# Whoever takes a job wants to be shown the way to it. A secret found on the way does not get in between.
	if str(def.get("kind", "")) != "secret" or not state.active.has(state.tracked):
		state.tracked = qid
	_touch(cid)
	if not bool(def.get("auto", false)):
		_tell(cid, "quest", str(def.title), str(def.get("stages", [{}])[0].get("text", "")))
	_settle(cid, qid)


## Ammunition for the way, when the job has any.
func _supply(player: Node, qid: String) -> void:
	if not Guards.SUPPLIES.has(qid):
		return
	var gets := {}
	for entry: Dictionary in player.inventory.items.values():
		var fits := str((Arsenal.WEAPONS.get(entry.item.def_id, {}) as Dictionary).get("ammo", ""))
		if Guards.SUPPLIES[qid].has(fits):
			gets[fits] = int(Guards.SUPPLIES[qid][fits])
	if gets.is_empty():
		gets["med_gel"] = 1
	var said := PackedStringArray()
	for id: String in gets:
		give(player, id, gets[id])
		said.append("%s x%d" % [Story.item_name(id), gets[id]])
	_tell(str(player.character_id), "found", "For the way", ", ".join(said))


## Things done before the quest began count when they can only be done once.
func _enter_stage(cid: String, qid: String, at: int) -> void:
	var state: Dictionary = states[cid]
	var have := []
	var stages: Array = quest_def(state, qid).stages
	if at < stages.size():
		for do: Dictionary in stages[at].do:
			var count := 0
			var target := str(do.target)
			match str(do.type):
				"visit", "use", "solve":
					for id: String in (state.found if not bool(do.get("again", false)) else {}):
						if id == target or (target.begins_with("*") and Story.SPOTS.has(id) and str(Story.SPOTS[id].kind) == target.substr(1)):
							count += 1
				"land":
					count = 1 if state.sites.has(target) else 0
				"warp":
					count = 1 if state.systems.has(target) else 0
				"craft":
					var player := _player_of(cid)
					if player != null and str(do.target) == "resonance_core":
						count = held(player, target)
			have.append(mini(count, int(do.need)))
	state.active[qid] = {"stage": at, "have": have}


## Moves on through every finished step, and closes quests that nobody has to be told about.
func _settle(cid: String, qid: String) -> void:
	var state: Dictionary = states[cid]
	var def := quest_def(state, qid)
	var stages: Array = def.stages
	while state.active.has(qid):
		var at := int(state.active[qid].stage)
		if at >= stages.size():
			if str(def.get("finish", "")).is_empty():
				_finish(cid, qid, "")
			return
		var done := true
		for i in (stages[at].do as Array).size():
			if int(state.active[qid].have[i]) < int(stages[at].do[i].need):
				done = false
		if not done:
			return
		_enter_stage(cid, qid, at + 1)
		_touch(cid)
		if at + 1 < stages.size():
			_tell(cid, "quest", str(def.title), str(stages[at + 1].text))
		elif not str(def.get("finish", "")).is_empty() and not _same(str(def.finish), _talking_to):
			_tell(cid, "quest", str(def.title), "Report to %s." % who_name(str(def.finish)))


func _finish(cid: String, qid: String, option: String) -> void:
	var state: Dictionary = states[cid]
	var def := quest_def(state, qid)
	var contract := str(def.get("kind", "")) == "contract"
	state.active.erase(qid)
	if contract:
		state.contracts.erase(qid)
		state.contract_done[qid] = 1
		state.contract_count = int(state.contract_count) + 1
		Contracts.prune(state.contract_done)
		event(_player_of(cid), "contract", qid)
	else:
		state.done[qid] = option
		skip(state, def.get("settles", []))
	if qid == "the_answer":
		state.ending = option
	if str(state.tracked) == qid:
		state.tracked = _next_to_track(state)
	var lines := PackedStringArray()
	lines.append_array(_reward(cid, def.get("reward", {}), contract))
	lines.append_array(_gear(cid, qid, option, int((def.get("reward", {}) as Dictionary).get("xp", 0))))
	for entry: Dictionary in def.get("options", []):
		if str(entry.id) == option:
			lines.append_array(_reward(cid, entry.get("reward", {}), false))
	_touch(cid)
	_tell(cid, "done", str(def.title), "  ".join(lines))
	var player := _player_of(cid)
	if player != null and Persist and Persist._booted:
		Persist.commit_related([cid], false)


func _next_to_track(state: Dictionary) -> String:
	var best := ""
	for qid: String in state.active:
		if best.is_empty() or str(quest_def(state, qid).get("kind", "")) == "main":
			best = qid
	return best


## Pays out and says what was paid.
## Equipment, and practice for the player's class. The weapons system hands it out.
func _gear(cid: String, qid: String, chosen: String, xp: int) -> PackedStringArray:
	var said := PackedStringArray()
	var player := _player_of(cid)
	if player == null or not player.has_node("Kit"):
		return said
	var pieces := []
	for entry: Array in Story.GEAR.get(qid, []):
		pieces.append({"id": entry[0], "quality": entry[1]})
		said.append("%s %s" % [Quality.NAMES[int(entry[1])], Story.item_name(str(entry[0]))])
	var ammo: Dictionary = (Story.GEAR_AMMO.get(qid, {}) as Dictionary).duplicate()
	if Guards.CHOICES.has(qid) and Arsenal.WEAPONS.has(chosen):
		pieces.append({"id": chosen, "quality": 1})
		said.append("%s %s" % [Quality.NAMES[1], Story.item_name(chosen)])
		var fits := str(Arsenal.WEAPONS[chosen].get("ammo", ""))
		if Guards.CHOICE_AMMO.has(fits):
			ammo[fits] = int(ammo.get(fits, 0)) + int(Guards.CHOICE_AMMO[fits])
	for id: String in ammo:
		said.append("%s x%d" % [Story.item_name(id), int(ammo[id])])
	player.get_node("Kit").grant({"gear": pieces, "items": ammo, "mastery": int(xp * MASTERY_SHARE)})
	return said


func _reward(cid: String, reward: Dictionary, contract: bool) -> PackedStringArray:
	var said := PackedStringArray()
	var state: Dictionary = states[cid]
	var player := _player_of(cid)
	if player == null:
		return said
	var credits := int(reward.get("credits", 0))
	if credits > 0:
		if contract:
			credits = ceili(credits * contract_pay(state, (reward.get("rep", {}) as Dictionary).keys()))
		Economy.add_credits(int(player.owner_peer_id), credits)
		player._push_credits()
		said.append("+%d credits" % credits)
	if int(reward.get("xp", 0)) > 0:
		player.server_add_xp(int(reward.xp))
		said.append("+%d XP" % int(reward.xp))
	for entry: Array in reward.get("items", []):
		give(player, str(entry[0]), int(entry[1]))
		said.append("%s x%d" % [Story.item_name(str(entry[0])), int(entry[1])])
	for faction: String in reward.get("rep", {}):
		add_rep(cid, faction, int(reward.rep[faction]))
		said.append("%s %+d" % [str(Story.FACTIONS[faction].name), int(reward.rep[faction])])
	for id: String in reward.get("blueprints", []):
		teach(cid, id)
		said.append("Blueprint: %s" % str(Crafting.BLUEPRINTS[id].title))
	for id: String in reward.get("codex", []):
		_learn(cid, id)
	return said


## What a finished contract pays, as a share of what the board says.
func contract_pay(state: Dictionary, factions: Array) -> float:
	var out := 1.25 if str(state.ending) == "wake" else 1.0
	if factions.any(func(id: String) -> bool: return rep_of(state, id) >= 3):
		out += 0.1
	return out + (0.1 if gifted(state, "freehold") else 0.0)


func give(player: Node, def_id: String, qty: int) -> void:
	var def: ItemDef = Items.catalog().get_def(def_id)
	if def == null:
		return
	while qty > 0:
		var stack := mini(qty, def.max_stack)
		qty -= stack
		var left: ItemInstance = player.inventory.add_or_stack(Items.catalog().make_instance(def_id, stack))
		if left != null:
			# A full bag never costs a reward: it lands at the player's feet.
			var spawner := get_tree().get_first_node_in_group("world_item_spawner")
			if spawner != null:
				spawner.spawn_instance(left, player.global_position + Vector3(0, 0.1, 0) + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU))
	player._push_inventory()
	player._mark_persist_dirty()


func add_rep(cid: String, faction: String, amount: int) -> void:
	var state := state_of(cid)
	var before := Story.rep_rank(int(state.rep.get(faction, 0)))
	state.rep[faction] = maxi(0, int(state.rep.get(faction, 0)) + amount)
	var now := Story.rep_rank(int(state.rep[faction]))
	if now > before:
		_tell(cid, "rep", str(Story.FACTIONS[faction].name), "You are now %s. Their traders offer more." % Story.REP_NAMES[now])
	_honor(cid, state, faction)
	_touch(cid)


func teach(cid: String, blueprint: String) -> void:
	var state := state_of(cid)
	if not state.blueprints.has(blueprint):
		state.blueprints.append(blueprint)
		_touch(cid)


func _learn(cid: String, id: String) -> void:
	var state := state_of(cid)
	if Story.CODEX.has(id) and not state.codex.has(id):
		state.codex.append(id)
		_touch(cid)


## Something happened in the world. Every open quest that cares counts it.
func event(player: Node, kind: String, target: String, qty := 1, more := {}) -> void:
	if not active or player == null or not _is_server():
		return
	var cid := str(player.character_id)
	var state := state_of(cid)
	var site := str(more.get("site", Galaxy.site_at((player as Node3D).global_position) if player is Node3D and player.is_inside_tree() else ""))
	# Goals of the day are everybody's own work.
	if not bool(more.get("shared", false)):
		_pursue(player, cid, state, kind, target, qty, site, more)
	if kind != "kill":
		company.note_work(player, kind, qty, more)
	for qid: String in state.active.keys():
		var stage := current_stage(state, qid)
		if stage.is_empty():
			continue
		var moved := false
		for i in (stage.do as Array).size():
			var do: Dictionary = stage.do[i]
			var have := int(state.active[qid].have[i])
			if str(do.type) != kind or have >= int(do.need) or not _wants(do, target, site, more):
				continue
			state.active[qid].have[i] = mini(int(do.need), have + qty)
			moved = true
		if moved:
			_touch(cid)
			_settle(cid, qid)


func _wants(do: Dictionary, target: String, site: String, more: Dictionary) -> bool:
	if not str(do.get("domain", "")).is_empty() and str(more.get("domain", "")) != str(do.domain):
		return false
	if not str(do.get("site", "")).is_empty() and str(do.site) != site:
		return false
	var wanted := str(do.target)
	if wanted.is_empty() or wanted == target:
		return true
	if wanted.begins_with("*"):
		return Story.SPOTS.has(target) and str(Story.SPOTS[target].kind) == wanted.substr(1)
	if wanted.begins_with("rank:"):
		return str(more.get("rank", "")) == wanted.substr(5)
	return false


# --- goals of the day and the week, and depth ----------------------------------------------------

func _pursue(player: Node, cid: String, state: Dictionary, kind: String, target: String, qty: int, site: String, more: Dictionary) -> void:
	renew_goals(player)
	for part: String in ["daily", "weekly"]:
		var goals: Dictionary = state.goals.get(part, {})
		for id: String in goals.keys():
			var goal := Pursuits.goal(id)
			if goal.is_empty() or str(goal.type) != kind or int(goals[id]) >= int(goal.need) or not _wants({"target": str(goal.get("target", ""))}, target, site, more):
				continue
			goals[id] = mini(int(goal.need), int(goals[id]) + qty)
			_touch(cid)
			if int(goals[id]) < int(goal.need):
				continue
			var won := _reward(cid, Pursuits.reward(id, int(player.level)), false)
			if Pursuits.all_done(goals):
				won.append_array(_reward(cid, {"items": [[Professions.PRISM, 1 if part == "daily" else 3]]}, false))
			_tell(cid, "done", str(goal.title), "  ".join(won))


func renew_goals(player: Node) -> void:
	var cid := str(player.character_id)
	var state := state_of(cid)
	if not state.has("goals"):
		state["goals"] = {}
	if Pursuits.renew(state.goals, int(player.level)):
		_touch(cid)


## Past the last rank, standing still counts: every 500 points bring a crate.
const HONOR_STEP := 500


func _honor(cid: String, state: Dictionary, faction: String) -> void:
	if not state.has("honors"):
		state["honors"] = {}
	var earned := int(maxi(0, int(state.rep[faction]) - int(Story.REP_STEPS[-1])) / float(HONOR_STEP))
	var player := _player_of(cid)
	if player == null or not player.has_node("Kit"):
		return
	while int(state.honors.get(faction, 0)) < earned:
		state.honors[faction] = int(state.honors.get(faction, 0)) + 1
		var piece := Pursuits.gear(9, int(player.level))
		if not piece.is_empty():
			player.get_node("Kit").grant({"gear": [piece]})
		var won := _reward(cid, {"credits": 250, "items": [[Professions.PRISM, 1]]}, false)
		if not piece.is_empty():
			won.append("%s %s" % [Quality.NAMES[int(piece.quality)], Story.item_name(str(piece.id))])
		_tell(cid, "rep", "A crate from the %s" % Story.FACTIONS[faction].name, "  ".join(won))


## Deeper anomalies open one by one, for people who have finished the story or reached level 10.
func can_tune(state: Dictionary, level: int) -> bool:
	return level >= 10 or not str(state.get("ending", "")).is_empty()


@rpc("any_peer", "reliable", "call_remote")
func request_tune(depth: int) -> void:
	var player := _sender()
	if player != null:
		tune(player, depth)


func tune(player: Node, depth: int) -> bool:
	var state := state_of(str(player.character_id))
	if not can_tune(state, int(player.level)) or depth < 0 or depth > mini(Pursuits.MAX_DEPTH, int(state.get("depth", 0)) + 1):
		return false
	state["tune"] = depth
	_touch(str(player.character_id))
	return true


# --- what the rest of the game reports -----------------------------------------------------------

func note_kill(enemy: Node, killer: Node) -> void:
	if not active or not _is_server():
		return
	var kind := str(enemy.get("kind_id")) if enemy.get("kind_id") != null else ("scavenger" if int(enemy.get("kind")) == 1 else "wildlife")
	var rank := str(enemy.get("rank_id")) if enemy.get("rank_id") != null else "normal"
	var at: Vector3 = (enemy as Node3D).global_position
	var there := []
	# Everyone who is there shares the credit, so groups do not compete for it.
	for player in get_tree().get_nodes_in_group("player"):
		if player == killer or (player as Node3D).global_position.distance_to(at) < 40.0 or company.together(player, killer):
			event(player, "kill", kind, 1, {"rank": rank, "site": Galaxy.site_at(at)})
			there.append(player)
	company.note_kill(there, rank)


## Called with what one swing yields. Returns the extra pieces a better tool brings.
func harvest_bonus(player: Node, def_id := "") -> int:
	if not active or not player.has_method("_equipped_def"):
		return 0
	var def: ItemDef = player._equipped_def()
	var more := Crafting.tool_bonus(def.id) if def else 0
	var skill := Professions.mastery_of(def_id)
	if not skill.is_empty() and randf() < Professions.extra(mastery_rank(state_of(str(player.character_id)), skill)):
		more += 1
	return more


func mastery_rank(state: Dictionary, skill: String) -> int:
	return Professions.rank(int((state.get("mastery", {}) as Dictionary).get(skill, 0)))


func note_harvest(player: Node, def_id: String, qty: int) -> void:
	event(player, "harvest", def_id, qty)
	if _is_server():
		for mate: Node in company.mates(player):
			event(mate, "harvest", def_id, qty, {"shared": true})
	var skill := Professions.mastery_of(def_id)
	if not active or skill.is_empty() or not _is_server():
		return
	var cid := str(player.character_id)
	var state := state_of(cid)
	if not state.has("mastery"):
		state["mastery"] = {}
	var before := mastery_rank(state, skill)
	state.mastery[skill] = int(state.mastery.get(skill, 0)) + qty
	var now := mastery_rank(state, skill)
	if now > before:
		_tell(cid, "rank", "%s rank %d" % [Professions.MASTERIES[skill].title, now], "%d%% chance of one more each time." % roundi(Professions.extra(now) * 100.0))
	if randf() < Professions.prism_chance(now) * (1.5 if gifted(state, "wayfinders") else 1.0):
		give(player, Professions.PRISM, 1)
		_tell(cid, "found", "Echo Prism", "It hums in your hand. Weapons and armor made with it come out Refined or better.")
	_touch(cid)


## A job finished at a station, or a kit was made by hand. station is null for the latter.
func note_craft(cid: String, recipe: Dictionary, station: Node = null) -> void:
	if not active or cid.is_empty() or recipe.is_empty() or not _is_server():
		return
	var state := state_of(cid)
	var before := Crafting.rank(int(state.craft_xp))
	var out: Dictionary = recipe.outputs[0]
	var sort := Professions.kind(str(out.def_id))
	var calling := str(state.get("calling", ""))
	if station != null and str(out.def_id) != "resonance_core" and sort in ["material", "supply"]:
		if sort == "supply" and calling == "provisioner":
			station.output_inventory.add_or_stack(Items.catalog().make_instance(str(out.def_id), int(out.qty)))
		if randf() < Crafting.extra_chance(before) + (0.15 if calling == "metallurgist" and str(station.get("station_type")) == "furnace" else 0.0):
			station.output_inventory.add_or_stack(Items.catalog().make_instance(str(out.def_id), 1))
	var learned := int(Crafting.TIER_XP[clampi(recipe_tier(recipe), 0, 4)])
	var made: Array = state.made
	if not made.has(str(recipe.id)):
		made.append(str(recipe.id))
		learned *= Crafting.FIRST_TIME
	state.craft_xp = int(state.craft_xp) + roundi(learned * (1.25 if gifted(state, "compact") else 1.0))
	var now := Crafting.rank(int(state.craft_xp))
	if now > before:
		var perk := str(Crafting.PERKS.get(now, ""))
		_tell(cid, "rank", "Fabrication rank %d: %s" % [now, Crafting.RANK_NAMES[now - 1]], perk if not perk.is_empty() else "New recipes are within your reach.")
	_touch(cid)
	var player := _player_of(cid)
	if player != null:
		event(player, "craft", str(out.def_id), int(out.qty))


func craft_speed(cid: String, station_type := "") -> float:
	var out: float = Crafting.speed(Crafting.rank(int(state_of(cid).craft_xp))) if active and not cid.is_empty() else 1.0
	if active and not cid.is_empty() and str(state_of(cid).get("calling", "")) == "metallurgist" and station_type == "furnace":
		out *= 0.75
	return out


## What comes out of a machine. Weapons and armor get a quality from the maker's skill, and a prism if they use one.
func crafted(cid: String, def_id: String, qty: int, strength := 0.0) -> ItemInstance:
	if not active or cid.is_empty() or not _is_gear(def_id):
		return Items.catalog().make_instance(def_id, qty)
	var state := state_of(cid)
	var player := _player_of(cid)
	var prism: bool = bool(state.get("prism", false)) and player != null and player.inventory.consume_def(Professions.PRISM, 1)
	if prism:
		player._push_inventory()
		player._mark_persist_dirty()
	var item: ItemInstance = Quality.make(def_id, Professions.quality(def_id, Crafting.rank(int(state.craft_xp)), str(state.get("calling", "")), prism, strength), int(player.level) if player != null else 1)
	item.traits["made"] = 1 # traders pay for the parts only
	if Quality.of(item.traits) >= 2:
		_tell(cid, "found", Quality.title(item), "The best thing on your bench in a long while." if Quality.of(item.traits) >= 3 else "A fine piece of work.")
	return item


func recipe_tier(recipe: Dictionary) -> int:
	return maxi(int(recipe.get("tier", 1)), _arms_tier(str(recipe.get("id", ""))))


func _arms_tier(recipe_id: String) -> int:
	const PATH := "res://game/combat/arsenal.gd"
	if not (recipe_id.begins_with("arms_") or recipe_id.begins_with("armor_")) or not ResourceLoader.exists(PATH):
		return 0
	var tables: Dictionary = (load(PATH) as Script).get_script_constant_map()
	if recipe_id.begins_with("arms_"):
		return int((tables.WEAPONS as Dictionary).get(recipe_id.trim_prefix("arms_"), {}).get("tier", 1))
	return int((tables.SETS as Dictionary).get(recipe_id.trim_prefix("armor_").get_slice("_", 0), {}).get("tier", 1))


## Why this character cannot make something yet, or "".
func recipe_block(state: Dictionary, recipe_id: String) -> String:
	if not active or state.is_empty():
		return ""
	var row := Crafting.recipe_row(recipe_id)
	var need := int(row.get("rank", Crafting.ARMS_RANK[clampi(_arms_tier(recipe_id), 0, 4)]))
	var blueprint := str(row.get("blueprint", ""))
	if not blueprint.is_empty() and not state.blueprints.has(blueprint):
		return "Needs blueprint: %s" % str(Crafting.BLUEPRINTS[blueprint].title)
	if Crafting.rank(int(state.craft_xp)) < need:
		return "Needs fabrication rank %d" % need
	return ""


func block_for(cid: String, recipe_id: String) -> String:
	return recipe_block(state_of(cid), recipe_id) if active and not cid.is_empty() else ""


func _on_raider_down(slot: int, system: String) -> void:
	for player in _crew(slot):
		event(player, "raider", system, 1, {"site": ""})


func _on_salvaged(slot: int, _system: String, kind: String, _id: String) -> void:
	for player in _crew(slot):
		event(player, "salvage", kind, 1, {"site": ""})


## The logs of the lost ships stay with the ship, so they count even when they were found before anybody asked.
func _count_logs(player: Node3D, cid: String, state: Dictionary) -> void:
	var logs: Array = Fleet.ship_of(cid).get("logs", [])
	if logs.is_empty():
		return
	for system: String in logs:
		if Story.CODEX.has("fleet_" + system) and not state.codex.has("fleet_" + system):
			_learn(cid, "fleet_" + system)
			_touch(cid)
	for qid: String in state.active.keys():
		var jobs: Array = current_stage(state, qid).get("do", [])
		for i in jobs.size():
			if str(jobs[i].type) == "logs" and logs.size() > int(state.active[qid].have[i]):
				event(player, "logs", "", logs.size() - int(state.active[qid].have[i]), {"site": ""})
				return


func _on_rock_mined(slot: int, _system: String, def_id: String, qty: int) -> void:
	for player in _crew(slot):
		event(player, "mine", def_id, qty, {"site": ""})


func _on_vehicle_job(peer_id: int, kind: String, _pay: int) -> void:
	var player: Node = Fleet.player_of(peer_id)
	if player != null:
		event(player, "vehicle_job", kind)


func _crew(slot: int) -> Array:
	return get_tree().get_nodes_in_group("player").filter(func(p: Node3D) -> bool: return Galaxy.ship_slot_at(p.global_position) == slot)


## Twice a second: where is everyone, and what have they come across?
func _look_around() -> void:
	if Fleet.combat != null and Fleet.combat.has_signal("raider_down") and not Fleet.combat.is_connected("raider_down", _on_raider_down):
		Fleet.combat.connect("raider_down", _on_raider_down)
		Fleet.combat.connect("rock_mined", _on_rock_mined)
	if not Fleet.signals.salvaged.is_connected(_on_salvaged):
		Fleet.signals.salvaged.connect(_on_salvaged)
	if not Vehicles.jobs.job_finished.is_connected(_on_vehicle_job):
		Vehicles.jobs.job_finished.connect(_on_vehicle_job)
	for player: Node3D in get_tree().get_nodes_in_group("player"):
		var cid := str(player.character_id)
		if cid.is_empty() or player.is_queued_for_deletion():
			continue
		if not states.has(cid):
			_dirty[cid] = true
		var state := state_of(cid)
		var at := player.global_position
		var site := Galaxy.site_at(at)
		if not site.is_empty() and (not state.sites.has(site)):
			state.sites.append(site)
			_touch(cid)
			event(player, "land", site)
			if state.sites.size() > 1:
				_tell(cid, "found", str(Galaxy.SITES[site].name), str(Galaxy.SITES[site].note))
				player.server_add_xp(80)
		var ship: Dictionary = Fleet.ship_at(at)
		var system := str(ship.get("system", "")) if not ship.is_empty() else str(Galaxy.SITES.get(site, {}).get("system", ""))
		if not site.is_empty() and site != str(_was_at.get(cid, "")) and anomalies.here.get(site, {}).has("at") and not bool(anomalies.here[site].done):
			_tell(cid, "info", "Anomaly on %s" % str(Galaxy.SITES[site].name), "Something here is singing. Press {scan} to find it. Expect enemies of level %d." % int(anomalies.SITES[site].level))
		_was_at[cid] = site
		if not system.is_empty() and not state.systems.has(system):
			state.systems.append(system)
			_touch(cid)
			event(player, "warp", system)
		var owned := _owned(cid)
		if owned > int(_pieces.get(cid, owned)):
			event(player, "build", "", owned - int(_pieces[cid]))
		_pieces[cid] = owned
		_count_logs(player, cid, state)
		var riding: Variant = player.get("riding")
		if is_instance_valid(riding):
			event(player, "ride", str(riding.kind))
			for id: String in Story.STOPS:
				var gap: Vector3 = stop_point(id) - at
				if str(Story.STOPS[id].site) == site and Vector2(gap.x, gap.z).length() < Story.STOP_RANGE and absf(gap.y) < 60.0:
					event(player, "drive", id, 1, {"domain": str(VehicleCatalog.DEFS.get(str(riding.kind), {}).get("domain", ""))})
		for id: String in spots:
			var kind := str(Story.SPOTS[id].kind)
			if not kind in ["landmark", "salvage", "lamp"] or state.found.has(id) or not is_instance_valid(spots[id]):
				continue
			var gap: Vector3 = spots[id].global_position - at
			if kind != "landmark":
				if gap.length() < DIVE_RANGE:
					_reach_sunken(player, id)
				continue
			if absf(gap.y) < 12.0 and Vector2(gap.x, gap.z).length() < LANDMARK_RANGE:
				_find(player, id)


# --- places --------------------------------------------------------------------------------------

func _find(player: Node, id: String) -> bool:
	var cid := str(player.character_id)
	var state := state_of(cid)
	if state.found.has(id):
		return false
	state.found[id] = 1
	var spec: Dictionary = Story.SPOTS[id]
	var kind := str(spec.kind)
	if spec.has("codex"):
		_learn(cid, str(spec.codex))
	match kind:
		"landmark":
			player.server_add_xp(60)
			_tell(cid, "found", str(spec.title), "Landmark discovered. +60 XP")
			event(player, "visit", id)
		"echo":
			_learn(cid, "echo_first")
			player.server_add_xp(120)
			add_rep(cid, "wayfinders", 10)
			event(player, "use", id)
			_open_secret(cid, "echoes")
		"salvage":
			player.server_add_xp(90)
			var got := PackedStringArray()
			for entry: Array in spec.get("loot", []):
				give(player, str(entry[0]), int(entry[1]))
				got.append("%s x%d" % [Story.item_name(str(entry[0])), int(entry[1])])
			_tell(cid, "found", str(spec.title), "The grabber brings up %s." % ", ".join(got) if not got.is_empty() else "Added to your codex ({quests})")
			event(player, "use", id)
		"cache":
			player.server_add_xp(90)
			for entry: Array in spec.loot:
				give(player, str(entry[0]), int(entry[1]))
			event(player, "use", id)
			_open_secret(cid, "buried_past")
		"room":
			player.server_add_xp(150)
			event(player, "use", id)
			_open_secret(cid, "rooms_below")
		_:
			player.server_add_xp(30)
			event(player, "use", id)
	if not kind in ["salvage", "cache"]:
		for entry: Array in spec.get("loot", []):
			give(player, str(entry[0]), int(entry[1]))
	guardians.used(id)
	_touch(cid)
	# What one of a group finds, everybody finds who is there.
	for mate: Node in company.mates(player):
		var needs := str(spec.get("needs", ""))
		if not kind in ["echo", "cache"] and (needs.is_empty() or state_of(str(mate.character_id)).found.has(needs)):
			if _find(mate, id) and kind != "landmark":
				_tell(str(mate.character_id), "found", str(spec.title), "%s found it. It is in your codex ({quests})." % company._name_of(cid))
	return true


## Things on the sea floor are worked from inside a submarine, just by coming close.
func _reach_sunken(player: Node, id: String) -> void:
	var cid := str(player.character_id)
	var spec: Dictionary = Story.SPOTS[id]
	if str(spec.kind) == "salvage":
		if not str(spec.get("needs", "")).is_empty() and not state_of(cid).found.has(spec.needs):
			return
		_find(player, id)
		return
	var run := _progress(cid, "lamps")
	if state_of(cid).found.has("lamps") or (not run.keys.is_empty() and str(run.keys[-1]) == id):
		return
	var order := lamp_order()
	if order[run.keys.size()] != id:
		if not run.keys.is_empty() or str(run.get("wrong", "")) != id:
			_tell(cid, "info", str(spec.title), "It flickers and goes out, and so does everything else you lit.")
		run.keys = []
		run["wrong"] = id
		return
	run.keys.append(id)
	run["wrong"] = ""
	_glow(id, 90.0)
	if run.keys.size() == order.size():
		_solve(player, "lamps")
	else:
		_tell(cid, "info", str(spec.title), "The old lamp wakes. %d of %d." % [run.keys.size(), order.size()])


## The deepest lamp comes first.
func lamp_order() -> Array[String]:
	var out := Story.spots_of("lamp")
	out.sort_custom(func(a: String, b: String) -> bool: return spots[a].global_position.y < spots[b].global_position.y)
	return out


func _open_secret(cid: String, qid: String) -> void:
	if not state_of(cid).active.has(qid) and not state_of(cid).done.has(qid):
		_start(cid, qid)


func _owned(cid: String) -> int:
	return get_tree().get_nodes_in_group("building").filter(func(b: Node) -> bool: return str(b.get("owner_character_id")) == cid).size()


## Someone pressed E on a spot.
func use_spot(player: Node, id: String) -> void:
	if not active or not _is_server() or not Story.SPOTS.has(id):
		return
	var spec: Dictionary = Story.SPOTS[id]
	var cid := str(player.character_id)
	var state := state_of(cid)
	match str(spec.kind):
		"landmark", "salvage", "lamp":
			pass # found by coming close
		"board", "relay", "lock":
			talk(player, id)
		"pylon":
			_play_pylon(player, id)
		"crystal":
			_strike_crystal(player, id)
		"stone":
			_start_song(player, id)
		"bell":
			_ring_bell(player, id)
		"echo":
			_find(player, id)
			_show(player, id, str(spec.text), [], "Echo %d of %d" % [_count_found(state, "echo"), Story.spots_of("echo").size()])
		"cache":
			if _find(player, id):
				var got := PackedStringArray()
				for entry: Array in spec.loot:
					got.append("%s x%d" % [Story.item_name(str(entry[0])), int(entry[1])])
				_show(player, id, "Hidden well, and packed for someone in trouble. You take %s." % ", ".join(got), [], "Hidden cache")
			else:
				_show(player, id, "Empty now. You leave it closed, as you found it.", [], "Hidden cache")
		_:
			var needs := str(spec.get("needs", ""))
			if not needs.is_empty() and not state.found.has(needs):
				_show(player, id, str(spec.locked), [], "Sealed")
				return
			var cover := str(spec.get("buff", ""))
			if not cover.is_empty() and not state.found.has(id) and not player.get_node("Kit").has_buff(cover):
				_show(player, id, str(spec.seen), [], str(spec.title))
				return
			var errand := _errand(state, id)
			var text := str(Story.CODEX.get(str(spec.get("codex", "")), {}).get("text", spec.get("say", "")))
			if _find(player, id) or errand.is_empty():
				_show(player, id, text if errand.is_empty() else text + "\n\n" + str(errand.say), [], "Added to your codex ({quests})")
			else:
				event(player, "use", id)
				_show(player, id, str(errand.say), [], str(errand.title))


## A goal that sends the player back to a place, even when it was found long ago ("again" in story.gd).
func _errand(state: Dictionary, id: String) -> Dictionary:
	for qid: String in state.active:
		var goals: Array = current_stage(state, qid).get("do", [])
		for i in goals.size():
			if bool(goals[i].get("again", false)) and str(goals[i].target) == id and int(state.active[qid].have[i]) < int(goals[i].need):
				return goals[i]
	return {}


func _count_found(state: Dictionary, kind: String) -> int:
	return (state.found as Dictionary).keys().filter(func(id: String) -> bool: return Story.SPOTS.has(id) and str(Story.SPOTS[id].kind) == kind).size()


func _solve(player: Node, puzzle: String) -> void:
	var cid := str(player.character_id)
	var state := state_of(cid)
	(_races.get(cid, {}) as Dictionary).erase(puzzle)
	if state.found.has(puzzle):
		return
	state.found[puzzle] = 1
	player.server_add_xp(150)
	_touch(cid)
	_tell(cid, "found", "Puzzle solved", str(Story.PUZZLES[puzzle].solved))
	event(player, "solve", puzzle)
	for mate: Node in company.mates(player):
		_solve(mate, puzzle)


func _progress(cid: String, puzzle: String) -> Dictionary:
	if not _races.has(cid):
		_races[cid] = {}
	if not _races[cid].has(puzzle):
		_races[cid][puzzle] = {"keys": [], "until": 0}
	return _races[cid][puzzle]


func _play_pylon(player: Node, id: String) -> void:
	var cid := str(player.character_id)
	var spec: Dictionary = Story.SPOTS[id]
	var answer: Array = Story.PUZZLES.pylons.answer
	_glow(id, 6.0)
	if state_of(cid).found.has("pylons"):
		return
	var run := _progress(cid, "pylons")
	run.keys.append(str(spec.key))
	var at: int = run.keys.size() - 1
	if str(answer[at]) != str(spec.key):
		run.keys = []
		_tell(cid, "info", str(spec.title), "A sour note. All four pylons fall silent.")
	elif run.keys.size() == answer.size():
		_solve(player, "pylons")
	else:
		_tell(cid, "info", str(spec.title), "The note holds. %d of 4." % run.keys.size())


func _strike_crystal(player: Node, id: String) -> void:
	var cid := str(player.character_id)
	var puzzle: Dictionary = Story.PUZZLES.crystals
	var spec: Dictionary = Story.SPOTS[id]
	var now := Time.get_ticks_msec()
	if state_of(cid).found.has("crystals"):
		_glow(id, 8.0)
		return
	var run := _progress(cid, "crystals")
	if now > int(run.until):
		run.keys = []
		run.until = now + int(float(puzzle.seconds) * 1000.0)
	_glow(id, (int(run.until) - now) / 1000.0)
	if not run.keys.has(spec.key):
		run.keys.append(spec.key)
	if run.keys.size() >= int(puzzle.count):
		_solve(player, "crystals")
	else:
		_tell(cid, "info", str(spec.title), "%d of 5 singing. %d seconds left." % [run.keys.size(), ceili((int(run.until) - now) / 1000.0)])


## The flowers sing a phrase and wait for it to come back. Every phrase is one note longer than the last.
func _start_song(player: Node, id: String) -> void:
	var cid := str(player.character_id)
	if _find(player, id):
		_open_secret(cid, "seven_bells")
	if state_of(cid).found.has("bells"):
		_show(player, id, str(Story.CODEX.bell_word.text), [], "The stone is warm")
		return
	var run := _progress(cid, "bells")
	if Time.get_ticks_msec() < int(run.until):
		return # still singing
	_sing(player, run)


func _sing(player: Node, run: Dictionary) -> void:
	var cid := str(player.character_id)
	var long: int = Story.PUZZLES.bells.phrases[int(run.get("round", 0))]
	run.keys = []
	run.phrase = []
	for i in long:
		var next := randi_range(1, 7)
		while i > 0 and next == int(run.phrase[-1]):
			next = randi_range(1, 7)
		run.phrase.append(next)
	run.until = Time.get_ticks_msec() + int((long * SONG_STEP + SONG_PAUSE) * 1000.0)
	_tell(cid, "info", "The flowers sing", "Listen, and watch which ones light up. %d notes." % long)
	for i in long:
		get_tree().create_timer(SONG_PAUSE + SONG_STEP * i).timeout.connect(_glow.bind("glo_bell_%d" % run.phrase[i], 0.55))


func _ring_bell(player: Node, id: String) -> void:
	var cid := str(player.character_id)
	var run := _progress(cid, "bells")
	if Time.get_ticks_msec() < int(run.until):
		return # it is still singing, and does not listen
	_glow(id, 0.55)
	if state_of(cid).found.has("bells") or (run.get("phrase", []) as Array).is_empty():
		return
	run.keys.append(int(str(Story.SPOTS[id].key).trim_prefix("bell_")))
	var at: int = run.keys.size() - 1
	if int(run.phrase[at]) != int(run.keys[at]):
		run.phrase = []
		_tell(cid, "info", "The flowers close", "Not what they sang. Touch the stone and they will try another phrase.")
	elif run.keys.size() == run.phrase.size():
		run.round = int(run.get("round", 0)) + 1
		if int(run.round) >= Story.PUZZLES.bells.phrases.size():
			_solve(player, "bells")
		else:
			_tell(cid, "info", "They heard you", "Phrase %d of %d. Listen again." % [int(run.round) + 1, Story.PUZZLES.bells.phrases.size()])
			_sing(player, run)


func _glow(id: String, seconds: float) -> void:
	_show_glow(id, seconds)
	for peer_id in multiplayer.get_peers() if multiplayer.has_multiplayer_peer() else PackedInt32Array():
		_show_glow.rpc_id(peer_id, id, seconds)


@rpc("authority", "reliable", "call_remote")
func _show_glow(id: String, seconds: float) -> void:
	if spots.has(id) and is_instance_valid(spots[id]):
		spots[id].light_up(seconds)


# --- conversations -------------------------------------------------------------------------------

func who_name(who: String) -> String:
	if who.begins_with("hs:"):
		return homestead.title(who)
	if Story.NPCS.has(who):
		return str(Story.NPCS[who].name)
	if Story.SPOTS.has(who):
		return str(Story.SPOTS[who].title)
	return str({"quartermaster": "Mara", "surveyor": "Bram", "banker": "Iris", "board": "any contract board"}.get(who, who.capitalize()))


func _is_board(who: String) -> bool:
	return str(Story.SPOTS.get(who, {}).get("kind", "")) == "board"


func _same(wanted: String, who: String) -> bool:
	return wanted == who or (wanted == "board" and _is_board(who))


## Everything a character or board has to say to this player. extra holds choices of its own, such as the bank.
func talk(player: Node, who: String, greeting := "", extra: Array = []) -> void:
	var cid := str(player.character_id)
	var state := state_of(cid)
	var said := ""
	for qid: String in state.active.keys():
		for do: Dictionary in current_stage(state, qid).get("do", []):
			if str(do.type) == "talk" and str(do.target) == who and do.has("say"):
				said = str(do.say)
	_talking_to = who
	event(player, "talk", who)
	_talking_to = ""
	var line := said
	if line.is_empty():
		if not str(state.path).is_empty() and not state.done.has("dead_station") and Story.ARRIVALS.has(who):
			greeting = str(Story.ARRIVALS[who])
		line = greeting if not greeting.is_empty() else str(Story.NPCS.get(who, {}).get("greet", Story.GREETINGS.get(who, "")))
	if _is_board(who):
		line = "Work posted at %s. New jobs go up every half hour. You can carry %d at a time.\nFinished contracts: %d" % [str(Galaxy.SITES[str(Story.SPOTS[who].site)].name), MAX_CONTRACTS, int(state.contract_count)]
	elif who == "glo_relay":
		line = "It is dark, and taller than it looked from the hill. The air around it feels like a held breath."
	elif not _rings_of(who).is_empty():
		line = str(Story.PUZZLES[_rings_of(who)].about)
	_show(player, who, line, _menu(player, who) + extra)


func _menu(player: Node, who: String) -> Array:
	var state := state_of(str(player.character_id))
	var out := []
	for qid: String in state.active:
		var def := quest_def(state, qid)
		if ready_to_finish(state, qid) and _same(str(def.get("finish", "")), who):
			out.append(_choice(who, "end", qid, "The work is done. Please sign it off." if _is_board(who) else str(def.get("report", "It's done.")), "Finish: %s" % str(def.title)))
			continue
		var stage := current_stage(state, qid)
		for i in (stage.get("do", []) as Array).size():
			var do: Dictionary = stage.do[i]
			if str(do.type) != "bring" or not _same(str(do.to), who) or int(state.active[qid].have[i]) >= int(do.need):
				continue
			var carried := held(player, str(do.target))
			if carried >= int(do.need):
				out.append(_choice(who, "give", "%s:%d" % [qid, i], "Hand over %d %s" % [int(do.need), Story.item_name(str(do.target))]))
	for qid: String in Story.QUESTS:
		if str(Story.QUESTS[qid].get("giver", "")) == who and offered(state, qid):
			out.append(_choice(who, "ask", qid, "You have work for me?", "Job: %s" % str(Story.QUESTS[qid].title)))
	if _is_board(who):
		var offers := Contracts.offers(who, int(player.level))
		for i in offers.size():
			if not state.contracts.has(offers[i].id) and not state.contract_done.has(offers[i].id):
				out.append(_choice(who, "job", str(i), "%s  (%d credits)" % [str(offers[i].title), int(offers[i].reward.credits)]))
	for offer: Array in origins.offers(player, who):
		out.append(_choice(who, "origin", offer[0], offer[1]))
	if counters.serves(who):
		out.append(_choice(who, "counter", "menu", str(counters.Data.COUNTERS[who].ask)))
	var shop := str(Story.NPCS.get(who, {}).get("shop", ""))
	if not shop.is_empty():
		out.append(_choice(who, "shop", "", "Show me what you sell"))
		out.append(_choice(who, "sell", "", "I have materials to sell"))
		if not _spare_gear(player).is_empty():
			out.append(_choice(who, "sell_gear", "", "I have spare weapons and armor to sell"))
	if Crafting.FRAGMENT_TRADERS.has(who):
		out.append(_choice(who, "swap", "", "Trade Choir Fragments"))
	var rings := _rings_of(who)
	if not rings.is_empty() and not state.found.has(rings):
		out.append(_choice(who, "ring", "", str(Story.PUZZLES[rings].start)))
	if who == "glo_relay" and not state.found.has("choir"):
		out.append(_choice(who, "quiz", "0:", "Put your hand on the relay"))
	var topics: Array = Story.TOPICS.get(who, [])
	for i in topics.size():
		out.append(_choice(who, "topic", str(i), str(topics[i][0])))
	return out


## Said with an offer when the enemies on the way are stronger than whoever is asking.
func _level_hint(wanted: int, level: int) -> String:
	if wanted <= level:
		return ""
	return "\n\nSuggested level %d. You are level %d. Contracts, side quests and anomalies will get you there." % [wanted, level]


## "label" is what the player says, "tag" is the small note beside it, for example the name of the quest.
func _choice(who: String, verb: String, arg: String, label: String, tag := "") -> Dictionary:
	return {"id": "jn|%s|%s|%s" % [who, verb, arg], "label": label, "tag": tag}


func _show(player: Node, who: String, line: String, choices: Array = [], role := "", title := "") -> void:
	if role.is_empty():
		role = str(Story.NPCS.get(who, {}).get("role", {"quartermaster": "Quartermaster of Industria", "surveyor": "Surveyor", "banker": "Banker"}.get(who, "")))
	var payload := {"npc_id": who, "name": title if not title.is_empty() else who_name(who), "style": "choices", "role": role, "lines": PackedStringArray([line]), "choices": choices + [{"id": "bye", "label": "Goodbye" if Story.NPCS.has(who) or Story.TOPICS.has(who) else "Close"}]}
	last_shown = payload
	var peer_id := int(player.owner_peer_id)
	if _remote(peer_id):
		player.client_open_dialogue.rpc_id(peer_id, payload)
	else:
		player.client_open_dialogue(payload)


## The last conversation page sent. Tests read it.
var last_shown := {}


func choose(choice_id: String) -> void:
	if _is_server():
		return
	request_choice.rpc_id(1, choice_id)


@rpc("any_peer", "reliable", "call_remote")
func request_choice(choice_id: String) -> void:
	var player := _sender()
	if player != null:
		pick(player, choice_id)


## A dialogue choice. Everything it asks for is checked again here.
func pick(player: Node, choice_id: String) -> void:
	var parts := choice_id.split("|")
	if not active or parts.size() != 4 or parts[0] != "jn" or not _near(player, parts[1]):
		return
	var who := parts[1]
	var arg := parts[3]
	if who.begins_with("hs:"):
		homestead.pick(player, who, parts[2], arg)
		return
	var cid := str(player.character_id)
	var state := state_of(cid)
	var back := _choice(who, "back", "", "Back")
	match parts[2]:
		"back":
			talk(player, who)
		"origin":
			origins.pick(player, who, arg, back)
		"topic":
			var topics: Array = Story.TOPICS.get(who, [])
			if arg.is_valid_int() and int(arg) >= 0 and int(arg) < topics.size():
				_show(player, who, str(topics[int(arg)][1]), [back])
		"ask":
			if Story.QUESTS.has(arg) and str(Story.QUESTS[arg].get("giver", "")) == who and offered(state, arg):
				_show(player, who, str(Story.QUESTS[arg].offer) + _level_hint(int(Story.QUESTS[arg].get("level", 0)), player.level), [_choice(who, "take", arg, "I will do it"), back])
		"take":
			if Story.QUESTS.has(arg) and str(Story.QUESTS[arg].get("giver", "")) == who and offered(state, arg):
				_start(cid, arg)
				_supply(player, arg)
				_show(player, who, "Good. %s" % str(Story.QUESTS[arg].stages[0].text), [back])
		"give":
			_talking_to = who
			_hand_over(player, who, arg.get_slice(":", 0), int(arg.get_slice(":", 1)))
			_talking_to = ""
			talk(player, who, "That is everything I asked for. Thank you.")
		"end":
			var def := quest_def(state, arg)
			if not ready_to_finish(state, arg) or not _same(str(def.get("finish", "")), who):
				return
			if Guards.CHOICES.has(arg):
				var arms := []
				for id: String in Guards.choices(arg, str(player.class_id)):
					arms.append(_choice(who, "pick", "%s:%s" % [arg, id], "%s. %s" % [Story.item_name(id), str(Arsenal.WEAPONS[id].text)]))
				_show(player, who, str(def.done), arms)
				return
			if def.has("options"):
				var options := []
				for entry: Dictionary in def.options:
					options.append(_choice(who, "pick", "%s:%s" % [arg, entry.id], str(entry.label)))
				_show(player, who, str(def.done), options)
				return
			_finish(cid, arg, "")
			_show(player, who, str(def.get("done", "Paid in full.")), [back])
		"pick":
			var qid := arg.get_slice(":", 0)
			var def := quest_def(state, qid)
			if not ready_to_finish(state, qid) or not _same(str(def.get("finish", "")), who):
				return
			if Guards.choices(qid, str(player.class_id)).has(arg.get_slice(":", 1)):
				_finish(cid, qid, arg.get_slice(":", 1))
				_show(player, who, str(def.chosen), [back])
				return
			for entry: Dictionary in def.get("options", []):
				if str(entry.id) == arg.get_slice(":", 1):
					_finish(cid, qid, str(entry.id))
					_show(player, who, str(entry.text), [back])
					return
		"job":
			if not _is_board(who):
				return
			var offers := Contracts.offers(who, int(player.level))
			if not arg.is_valid_int() or int(arg) < 0 or int(arg) >= offers.size():
				return
			var job: Dictionary = offers[int(arg)]
			_show(player, who, "%s\n\nPay: %d credits, %d XP and standing with the %s." % [str(job.summary), int(job.reward.credits), int(job.reward.xp), str(Story.FACTIONS[job.reward.rep.keys()[0]].name)], [_choice(who, "sign", str(job.id), "Take the contract"), back])
		"sign":
			_sign(player, who, arg)
		"shop":
			_show_shop(player, who, back)
		"buy":
			_buy(player, who, arg)
			_show_shop(player, who, back)
		"sell":
			if arg.is_empty() or _sell(player, who, arg):
				_show_sell(player, who, back)
		"sell_gear":
			if not arg.is_empty():
				_sell_gear(player, who, arg)
			_show_gear(player, who, back)
		"swap":
			if Crafting.FRAGMENT_TRADERS.has(who):
				_swap(player, who, arg, back)
		"counter":
			counters.pick(player, who, arg)
		"ring":
			_turn_rings(player, who, arg, back)
		"quiz":
			_ask_quiz(player, who, arg, back)


func _hand_over(player: Node, who: String, qid: String, index: int) -> void:
	var cid := str(player.character_id)
	var state := state_of(cid)
	var steps: Array = current_stage(state, qid).get("do", [])
	if index < 0 or index >= steps.size():
		return
	var do: Dictionary = steps[index]
	if str(do.type) != "bring" or not _same(str(do.to), who) or int(state.active[qid].have[index]) >= int(do.need):
		return
	if not spend(player, str(do.target), int(do.need)):
		return
	state.active[qid].have[index] = int(do.need)
	player._push_inventory()
	player._mark_persist_dirty()
	_touch(cid)
	_settle(cid, qid)


func _sign(player: Node, who: String, id: String) -> void:
	var cid := str(player.character_id)
	var state := state_of(cid)
	if not _is_board(who) or state.contracts.has(id) or state.contract_done.has(id):
		return
	if state.contracts.size() >= MAX_CONTRACTS:
		_show(player, who, "You already carry %d contracts. Finish or drop one first ({quests})." % MAX_CONTRACTS, [_choice(who, "back", "", "Back")])
		return
	for job: Dictionary in Contracts.offers(who, int(player.level)):
		if str(job.id) != id:
			continue
		if job.has("cargo"):
			var probe: ItemInstance = Items.catalog().make_instance("sealed_cargo", int(job.cargo))
			if player.inventory.find_fit(probe).x < 0:
				_show(player, who, "You need free space in your bag for the cargo: 3 by 2.", [_choice(who, "back", "", "Back")])
				return
			give(player, "sealed_cargo", int(job.cargo))
		state.contracts[id] = job
		_start(cid, id)
		talk(player, who)
		return


## Takes a quest or contract that somebody in the group already has. False when this player may not have it.
func accept_shared(player: Node, qid: String, def: Dictionary) -> bool:
	var cid := str(player.character_id)
	var state := state_of(cid)
	if state.active.has(qid):
		return false
	if str(def.get("kind", "")) == "contract":
		if def.has("cargo") or state.contracts.has(qid) or state.contract_done.has(qid) or state.contracts.size() >= MAX_CONTRACTS:
			return false
		state.contracts[qid] = def.duplicate(true)
	elif str(def.get("kind", "")) == "secret" or not Story.QUESTS.has(qid) or not offered(state, qid):
		return false
	_start(cid, qid)
	_supply(player, qid)
	return true


# --- trade ---------------------------------------------------------------------------------------

## Rank with a faction, 0 to 4.
func rep_of(state: Dictionary, faction: String) -> int:
	return Story.rep_rank(int((state.get("rep", {}) as Dictionary).get(faction, 0)))


func gifted(state: Dictionary, faction: String) -> bool:
	return rep_of(state, faction) >= 4


## Discounts add up, but a fifth is the most for materials. Below that, assembling bought parts would print money.
func price(state: Dictionary, base: int, faction: String, def_id := "") -> int:
	var share: float = (0.8 if str(state.ending) == "rest" else 1.0) - float(Story.REP_OFF[rep_of(state, faction)])
	return maxi(1, ceili(base * (maxf(0.8, share) if Crafting.VALUES.has(def_id) else share)))


func _show_shop(player: Node, who: String, back: Dictionary) -> void:
	var faction := str(Story.NPCS.get(who, {}).get("shop", ""))
	if faction.is_empty():
		return
	var state := state_of(str(player.character_id))
	var rank := Story.rep_rank(int(state.rep.get(faction, 0)))
	var out := []
	var held_back := 0
	for row: Array in Crafting.SHOPS[faction]:
		var id := str(row[0])
		if int(row[2]) > rank:
			held_back += 1
			continue
		var label := "%s  (%d credits)" % [Story.item_name(id), price(state, int(row[1]), faction, id)]
		if id.begins_with("bp:"):
			if state.blueprints.has(id.substr(3)):
				continue
			label = "Blueprint: %s  (%d credits)" % [str(Crafting.BLUEPRINTS[id.substr(3)].title), price(state, int(row[1]), faction, id)]
		elif id.begins_with("gear:"):
			label = "%s %s  (%d credits)" % [Quality.NAMES[int(id.get_slice(":", 2))], Story.item_name(id.get_slice(":", 1)), price(state, int(row[1]), faction, id)]
		out.append(_choice(who, "buy", id, label))
	var line := "You have %d credits." % Economy.credits_of(int(player.owner_peer_id))
	if held_back > 0:
		line += " %d more for people the %s knows better. You are %s." % [held_back, str(Story.FACTIONS[faction].name), Story.REP_NAMES[rank]]
	_show(player, who, line, out + [back])


func _buy(player: Node, who: String, id: String) -> void:
	var faction := str(Story.NPCS.get(who, {}).get("shop", ""))
	if faction.is_empty():
		return
	var cid := str(player.character_id)
	var state := state_of(cid)
	var peer_id := int(player.owner_peer_id)
	for row: Array in Crafting.SHOPS[faction]:
		if str(row[0]) != id or int(row[2]) > Story.rep_rank(int(state.rep.get(faction, 0))):
			continue
		var cost := price(state, int(row[1]), faction, id)
		if not Economy.can_afford(peer_id, cost):
			_tell(cid, "info", "Not enough credits", "That costs %d." % cost)
			return
		if id.begins_with("bp:"):
			if state.blueprints.has(id.substr(3)):
				return
			teach(cid, id.substr(3))
		else:
			var made: ItemInstance = Quality.make(id.get_slice(":", 1), int(id.get_slice(":", 2)), int(player.level)) if id.begins_with("gear:") else Items.catalog().make_instance(id, 1)
			if player.inventory.add_or_stack(made) != null:
				_tell(cid, "info", "Your bag is full", "Make room and try again.")
				return
			player._push_inventory()
		Economy.add_credits(peer_id, -cost)
		player._push_credits()
		player._mark_persist_dirty()
		return


func _show_sell(player: Node, who: String, back: Dictionary) -> void:
	if str(Story.NPCS.get(who, {}).get("shop", "")).is_empty():
		return
	var out := []
	for def_id: String in Crafting.VALUES:
		var held: int = player.inventory.count_def(def_id)
		if held > 0 and out.size() < 12:
			out.append(_choice(who, "sell", def_id, "%s x%d  (%d credits)" % [Story.item_name(def_id), held, held * int(Crafting.VALUES[def_id])]))
	_show(player, who, "I buy in bulk and I pay fairly. Contracts pay better, if you can wait." if not out.is_empty() else "You have nothing I deal in.", out + [back])


func _sell(player: Node, who: String, def_id: String) -> bool:
	if str(Story.NPCS.get(who, {}).get("shop", "")).is_empty() or not Crafting.VALUES.has(def_id):
		return false
	var held: int = player.inventory.count_def(def_id)
	if held <= 0 or not player.inventory.consume_def(def_id, held):
		return false
	Economy.add_credits(int(player.owner_peer_id), held * int(Crafting.VALUES[def_id]))
	player._push_inventory()
	player._push_credits()
	player._mark_persist_dirty()
	return true


## Weapons and armor in the bag that are neither in hand nor on the hotbar. What is worn is not in the bag.
func _spare_gear(player: Node) -> Array:
	var out := []
	for uid: String in player.inventory.items:
		var item: ItemInstance = player.inventory.items[uid].item
		if _is_gear(item.def_id) and uid != str(player.equipped_uid) and not uid in player.hotbar:
			out.append(item)
	out.sort_custom(func(a: ItemInstance, b: ItemInstance) -> bool: return gear_price(a) < gear_price(b))
	return out


## Arms and armor, but not tools, which are carved from a log.
func _is_gear(def_id: String) -> bool:
	return Quality.applies(def_id) and (Quality.Arsenal.WEAPONS.has(def_id) or def_id.begins_with("armor_"))


## Less than its materials cost, so making things to sell to a trader never pays.
func gear_price(item: ItemInstance) -> int:
	return 12 * Quality.tier(item.def_id) + (0 if item.traits.has("made") else int([0, 5, 15, 40, 110][clampi(Quality.of(item.traits), 0, 4)]))


func _show_gear(player: Node, who: String, back: Dictionary) -> void:
	if str(Story.NPCS.get(who, {}).get("shop", "")).is_empty():
		return
	var out := []
	for item: ItemInstance in _spare_gear(player).slice(0, 8):
		out.append(_choice(who, "sell_gear", item.uid, "%s  (%d credits)" % [Quality.title(item), gear_price(item)]))
	_show(player, who, "I leave what is on your belt alone. The rest I can use." if not out.is_empty() else "Nothing spare in that bag.", out + [back])


func _sell_gear(player: Node, who: String, uid: String) -> void:
	if str(Story.NPCS.get(who, {}).get("shop", "")).is_empty():
		return
	for item: ItemInstance in _spare_gear(player):
		if item.uid == uid:
			player.inventory.remove(uid)
			Economy.add_credits(int(player.owner_peer_id), gear_price(item))
			player._push_inventory()
			player._push_credits()
			player._mark_persist_dirty()
			return


# --- puzzles in conversation -----------------------------------------------------------------------

## Fragments buy things that credits do not.
func _swap(player: Node, who: String, id: String, back: Dictionary) -> void:
	var state := state_of(str(player.character_id))
	var held: int = player.inventory.count_def("choir_fragment")
	var line := "You carry %d fragments. Anomalies leave them behind." % held
	var out := []
	for row: Array in Crafting.FRAGMENT_SHOP:
		var what := str(row[0])
		if what == "gear" and not player.has_node("Kit") or what.begins_with("bp:") and state.blueprints.has(what.substr(3)):
			continue
		if what == id and held >= int(row[1]):
			player.inventory.consume_def("choir_fragment", int(row[1]))
			player._push_inventory()
			player._mark_persist_dirty()
			held -= int(row[1])
			if what == "gear":
				player.get_node("Kit").grant({"gear": [Crafting.arms_crate(int(player.level))]})
			elif what.begins_with("bp:"):
				teach(str(player.character_id), what.substr(3))
			else:
				give(player, what, int(row[2]))
			line = "Done. %d fragments left." % held
			if what.begins_with("bp:"):
				continue
		elif what == id:
			line = "That takes %d fragments and you have %d." % [int(row[1]), held]
		var label := "Sealed arms crate" if what == "gear" else ("Blueprint: %s" % str(Crafting.BLUEPRINTS[what.substr(3)].title) if what.begins_with("bp:") else "%d %s" % [int(row[2]), Story.item_name(what)])
		out.append(_choice(who, "swap", what, "%s  (%d fragments)" % [label, int(row[1])]))
	_show(player, who, line, out + [back])


## The puzzle with three settings that belongs to this spot, or nothing.
static func _rings_of(who: String) -> String:
	var puzzle := str(Story.SPOTS.get(who, {}).get("puzzle", ""))
	return puzzle if str(Story.PUZZLES.get(puzzle, {}).get("type", "")) == "rings" else ""


func _turn_rings(player: Node, who: String, arg: String, back: Dictionary) -> void:
	var name_of := _rings_of(who)
	if name_of.is_empty() or state_of(str(player.character_id)).found.has(name_of):
		return
	var puzzle: Dictionary = Story.PUZZLES[name_of]
	var picked := arg.split(",", false)
	if picked.size() >= 3:
		if Array(picked) == puzzle.answer:
			_solve(player, name_of)
			_find(player, who)
			_show(player, who, str(puzzle.solved) + "\n\n" + str(Story.CODEX[str(Story.SPOTS[who].codex)].text))
		else:
			player.server_receive_damage(12.0, 0)
			_show(player, who, str(puzzle.wrong), [_choice(who, "ring", "", "Try again"), back])
		return
	var out := []
	for symbol: String in puzzle.symbols:
		out.append(_choice(who, "ring", ",".join(picked + PackedStringArray([symbol])), symbol))
	_show(player, who, "Set the %s %s.%s" % [["first", "second", "third"][picked.size()], str(puzzle.part), "" if picked.is_empty() else "  So far: %s" % ", ".join(picked)], out + [back])


func _ask_quiz(player: Node, who: String, arg: String, back: Dictionary) -> void:
	var puzzle: Dictionary = Story.PUZZLES.choir
	var cid := str(player.character_id)
	var state := state_of(cid)
	if who != "glo_relay" or state.found.has("choir"):
		return
	if not state.found.has("fro_shard"):
		_show(player, who, "It is listening, but it says nothing. You have the feeling it is waiting for you to know more.", [back])
		return
	var answers := arg.get_slice(":", 1).split(",", false)
	var questions: Array = puzzle.questions
	# Wrong answers only show at the end, so guessing one at a time does not work.
	if answers.size() >= questions.size():
		for i in questions.size():
			if int(answers[i]) != int(questions[i].answer):
				_show(player, who, "'That is not what I remember,' it says, without anger. 'Read it again, and come back.'", [back])
				return
		_solve(player, "choir")
		_show(player, who, str(puzzle.solved), [back])
		return
	var ask: Dictionary = questions[answers.size()]
	var out := []
	for i in (ask.options as Array).size():
		out.append(_choice(who, "quiz", "0:" + ",".join(answers + PackedStringArray([str(i)])), str(ask.options[i])))
	_show(player, who, str(ask.ask), out + [back])


# --- the player's own controls ---------------------------------------------------------------------

@rpc("any_peer", "reliable", "call_remote")
func request_track(qid: String) -> void:
	var player := _sender()
	if player == null:
		return
	var state := state_of(str(player.character_id))
	if state.active.has(qid):
		state.tracked = qid
		_touch(str(player.character_id))


@rpc("any_peer", "reliable", "call_remote")
func request_drop(qid: String) -> void:
	var player := _sender()
	if player != null:
		drop(player, qid)


## Contracts can be given up. The cargo goes back to its owner.
func drop(player: Node, qid: String) -> void:
	var cid := str(player.character_id)
	var state := state_of(cid)
	if not state.contracts.has(qid):
		return
	var cargo := int(state.contracts[qid].get("cargo", 0))
	if cargo > 0:
		player.inventory.consume_def("sealed_cargo", mini(cargo, player.inventory.count_def("sealed_cargo")))
		player._push_inventory()
	state.contracts.erase(qid)
	state.active.erase(qid)
	state.contract_done[qid] = 1
	if str(state.tracked) == qid:
		state.tracked = _next_to_track(state)
	_touch(cid)


func scan_reach(state: Dictionary, inventory: InventoryGrid) -> float:
	var reach := 45.0
	if inventory.count_def("scanner_mk3") > 0:
		reach = 130.0
	elif inventory.count_def("scanner_mk2") > 0:
		reach = 80.0
	return reach * ((1.5 if str(state.get("ending", "")) == "free" else 1.0) + (0.25 if gifted(state, "wayfinders") else 0.0))


@rpc("any_peer", "reliable", "call_remote")
func request_scan() -> void:
	var player := _sender()
	if player != null:
		scan(player)


## Answers with a direction from far away, and with the exact place from close by. quiet: only when there is something.
func scan(player: Node3D, quiet := false) -> Array:
	var cid := str(player.character_id)
	var now := Time.get_ticks_msec()
	if not active or now - int(_scan_at.get(cid, -100000)) < int(SCAN_SEC * 1000.0) - 200:
		return []
	_scan_at[cid] = now
	var state := state_of(cid)
	var here := player.global_position
	var site := Galaxy.site_at(here)
	var reach := scan_reach(state, player.inventory)
	var echoes: Array = rifts.echoes(player)
	echoes.append_array(homestead.scanned(player, reach))
	for id: String in spots if not rifts.up_here(here) else {}:
		var spec: Dictionary = Story.SPOTS[id]
		if str(spec.site) != site or state.found.has(id) or not is_instance_valid(spots[id]):
			continue
		if not bool(spec.get("hidden", false)) and not str(spec.kind) in ["landmark", "terminal"]:
			continue
		var gap := here.distance_to(spots[id].global_position)
		if gap > reach:
			continue
		var close := gap < reach * 0.55
		echoes.append({"at": spots[id].global_position if close else here + (spots[id].global_position - here).normalized() * reach * 0.55, "near": close, "gap": snappedf(gap, 1.0), "label": str(spec.kind).capitalize() if close else "Faint signal"})
	var loose: Dictionary = anomalies.here.get(site, {})
	if loose.has("at") and not bool(loose.done) and not rifts.up_here(here):
		echoes.append({"at": loose.at, "near": true, "gap": snappedf(here.distance_to(loose.at), 1.0), "label": "Anomaly, level %d" % int(anomalies.SITES[site].level)})
	if not site.is_empty():
		var far := true
		for old: Array in state.scans:
			if Vector3(old[0], old[1], old[2]).distance_to(here) < SCAN_SPACING:
				far = false
		if far:
			state.scans.append([here.x, here.y, here.z])
			if state.scans.size() > 12:
				state.scans.pop_front()
			event(player, "scan", site)
			for mate: Node in company.mates(player):
				event(mate, "scan", site, 1, {"shared": true})
			_touch(cid)
	if quiet and echoes.is_empty():
		return echoes
	var peer_id := int(player.owner_peer_id)
	if _remote(peer_id):
		_receive_scan.rpc_id(peer_id, here, reach, echoes)
	else:
		_receive_scan(here, reach, echoes)
	return echoes


@rpc("authority", "reliable", "call_remote")
func _receive_scan(from: Vector3, reach: float, echoes: Array) -> void:
	scanned.emit(from, reach, echoes)


# --- the materials case --------------------------------------------------------------------------

## Every maker carries a case for crafting materials, apart from the bag. Machines draw from both.
func case_room(state: Dictionary) -> int:
	return (100 + 50 * Crafting.rank(int(state.get("craft_xp", 0)))) * (2 if gifted(state, "compact") else 1)


func _case_of(player: Node) -> Dictionary:
	var state := state_of(str(player.character_id))
	if not state.has("case"):
		state["case"] = {}
	return state["case"]


## Bag and case together. On a client only the own case is known.
func held(player: Node, def_id: String) -> int:
	var inside: Dictionary = _case_of(player) if _is_server() else mine.get("case", {})
	return int(player.inventory.count_def(def_id)) + Variety.count(inside, def_id)


## Takes from the bag first, then from the case. All or nothing.
func spend(player: Node, def_id: String, qty: int) -> bool:
	return not spend_what(player, def_id, qty).is_empty()


## The same, and says which varieties it took. {} when there is not enough.
func spend_what(player: Node, def_id: String, qty: int, best := false) -> Dictionary:
	if qty <= 0 or held(player, def_id) < qty:
		return {}
	var from_bag := mini(qty, int(player.inventory.count_def(def_id)))
	var out: Dictionary = player.inventory.take_def(def_id, from_bag, best)
	if qty > from_bag:
		Variety.add(out, Variety.take(_case_of(player), def_id, qty - from_bag, best))
		_touch(str(player.character_id))
	player._push_inventory()
	player._mark_persist_dirty()
	return out


## Puts materials from the bag into the case and returns how many went in. The rest stays where it is.
func stow(player: Node, def_id: String) -> int:
	var have := {} # each variety on its own
	for uid: String in player.inventory.items:
		var item: ItemInstance = player.inventory.items[uid].item
		if Variety.matches(item.def_id, def_id):
			have[item.def_id] = int(have.get(item.def_id, 0)) + item.quantity
	var out := 0
	# Named ones first: the plain id would take any of them out of the bag.
	for id: String in Variety.sorted_for(have.keys(), true):
		var moved := _case_takes(player, id, int(have[id]))
		if moved > 0 and player.inventory.consume_def(id, moved):
			var inside := _case_of(player)
			inside[id] = int(inside.get(id, 0)) + moved
			out += moved
	return out


func _case_takes(player: Node, def_id: String, qty: int) -> int:
	if not Crafting.VALUES.has(Variety.base(def_id)):
		return 0
	return clampi(case_room(state_of(str(player.character_id))) - int(_case_of(player).get(def_id, 0)), 0, qty)


## A finished material goes straight from a machine into the case when the bag is full.
func stow_item(player: Node, item: ItemInstance) -> int:
	if item == null:
		return 0
	var moved := _case_takes(player, item.def_id, item.quantity)
	if moved > 0:
		var inside := _case_of(player)
		inside[item.def_id] = int(inside.get(item.def_id, 0)) + moved
		player._mark_persist_dirty()
		_touch(str(player.character_id))
	return moved


## A machine takes what lies in it, then what its maker carries. All or nothing.
func pay_inputs(player: Node, grid: InventoryGrid, inputs: Array, best := false) -> bool:
	last_paid = {}
	for entry: Dictionary in inputs:
		if int(entry.qty) <= 0 or grid.count_def(str(entry.def_id)) + held(player, str(entry.def_id)) < int(entry.qty):
			return false
	for entry: Dictionary in inputs:
		var ready := mini(int(entry.qty), grid.count_def(str(entry.def_id)))
		if ready > 0:
			Variety.add(last_paid, grid.take_def(str(entry.def_id), ready, best))
		if int(entry.qty) > ready:
			Variety.add(last_paid, spend_what(player, str(entry.def_id), int(entry.qty) - ready, best))
	return true


@rpc("any_peer", "reliable", "call_remote")
func request_calling(id: String) -> void:
	var player := _sender()
	if player != null:
		choose_calling(player, id)


## The first calling is free, a change costs money. "prism" switches the use of prisms on or off.
func choose_calling(player: Node, id: String) -> bool:
	var cid := str(player.character_id)
	var state := state_of(cid)
	if id == "prism":
		state["prism"] = not bool(state.get("prism", false))
		_touch(cid)
		return true
	if not Professions.CALLINGS.has(id) or str(state.get("calling", "")) == id or Crafting.rank(int(state.craft_xp)) < Professions.CALLING_RANK:
		return false
	if not str(state.get("calling", "")).is_empty():
		var peer := int(player.owner_peer_id)
		if Economy.credits_of(peer) < Professions.CHANGE_PRICE:
			_tell(cid, "info", "Not enough credits", "Changing your calling costs %d." % Professions.CHANGE_PRICE)
			return false
		Economy.add_credits(peer, -Professions.CHANGE_PRICE)
		player._push_credits()
	state["calling"] = id
	player._mark_persist_dirty()
	_tell(cid, "rank", "Your calling: %s" % Professions.CALLINGS[id].title, str(Professions.CALLINGS[id].text))
	_touch(cid)
	return true


const REFUSALS := {"ingredients": "Materials are missing.", "queue_full": "Eight jobs are waiting already.", "unauthorized": "Come closer to the machine."}


func explain_refusal(player: Node, reason: String, recipe_id: String) -> void:
	if player == null or not active:
		return
	var cid := str(player.character_id)
	var why := recipe_block(state_of(cid), recipe_id)
	_tell(cid, "info", "Cannot start that", why if reason == "skill" and not why.is_empty() else str(REFUSALS.get(reason, "The machine will not take that job.")))


@rpc("any_peer", "reliable", "call_remote")
func request_case(what: String, def_id: String) -> void:
	var player := _sender()
	if player != null:
		use_case(player, what, def_id)


func use_case(player: Node, what: String, def_id := "") -> void:
	var cid := str(player.character_id)
	match what:
		"stow":
			var moved := 0
			for id: String in (Crafting.VALUES.keys() if def_id.is_empty() else [def_id]):
				moved += stow(player, id)
			_tell(cid, "info", "Materials case", "%d materials put away." % moved if moved > 0 else "Nothing to put away, or no room left for it.")
		"take":
			var inside := _case_of(player)
			var def: ItemDef = Items.catalog().get_def(def_id)
			if int(inside.get(def_id, 0)) <= 0 or def == null:
				return
			var part := mini(int(inside[def_id]), def.max_stack)
			var left: ItemInstance = player.inventory.add_or_stack(Items.catalog().make_instance(def_id, part))
			var out := part - (left.quantity if left != null else 0)
			if out <= 0:
				_tell(cid, "info", "Materials case", "No room in your bag.")
				return
			inside[def_id] = int(inside[def_id]) - out
			if int(inside[def_id]) <= 0:
				inside.erase(def_id)
		_:
			return
	player._push_inventory()
	player._mark_persist_dirty()
	_touch(cid)


@rpc("any_peer", "reliable", "call_remote")
func request_use(def_id: String) -> void:
	var player := _sender()
	if player != null:
		use_item(player, def_id)


func use_item(player: Node, def_id: String) -> bool:
	var cid := str(player.character_id)
	match def_id:
		"fuel_cell":
			var ship: Dictionary = Fleet.ship_of(cid)
			if ship.is_empty() or float(ship.fuel) >= Galaxy.MAX_FUEL - 1.0:
				_tell(cid, "info", "Fuel cell", "Your ship's tank is already full.")
				return false
			if not player.inventory.consume_def("fuel_cell", 1):
				return false
			ship.fuel = minf(Galaxy.MAX_FUEL, float(ship.fuel) + FUEL_PER_CELL)
			Fleet.broadcast()
			if Persist:
				Persist.mark_world_dirty()
			_tell(cid, "info", "Fuel cell", "Your ship's tank is at %d%%." % int(ship.fuel))
		"ration_pack":
			var health: Health = player._health
			if health == null or not health.alive or health.current >= health.max_health - 1.0:
				return false
			if not player.inventory.consume_def("ration_pack", 1):
				return false
			health.current = minf(health.max_health, health.current + 35.0)
			player._push_stats()
		_:
			if not homestead.eat(player, homestead.Data.meal_of(def_id)):
				return false
	player._push_inventory()
	player._mark_persist_dirty()
	return true


# --- helpers -------------------------------------------------------------------------------------

func _sender() -> Node3D:
	if not active or not multiplayer.is_server():
		return null
	return Fleet.player_of(multiplayer.get_remote_sender_id())


func _player_of(cid: String) -> Node:
	for player in get_tree().get_nodes_in_group("player"):
		if str(player.character_id) == cid and not player.is_queued_for_deletion():
			return player
	return null


func _remote(peer_id: int) -> bool:
	return peer_id > 1 and multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) and multiplayer.get_peers().has(peer_id)


func _near(player: Node3D, who: String) -> bool:
	if who.begins_with("hs:"):
		return homestead.near(player, who)
	if spots.has(who) and is_instance_valid(spots[who]):
		return spots[who].global_position.distance_to(player.global_position) < TALK_RANGE
	for npc: Node3D in get_tree().get_nodes_in_group("town_npc"):
		if str(npc.get("npc_id")) == who and npc.global_position.distance_to(player.global_position) < TALK_RANGE:
			return true
	return false


func _tell(cid: String, kind: String, title: String, text: String) -> void:
	var player := _player_of(cid)
	if player == null:
		return
	var peer_id := int(player.owner_peer_id)
	if _remote(peer_id):
		_receive_notice.rpc_id(peer_id, kind, title, text)
	else:
		_receive_notice(kind, title, text)


@rpc("authority", "reliable", "call_remote")
func _receive_notice(kind: String, title: String, text: String) -> void:
	notice.emit(kind, title, text)


# --- for the player's screen -----------------------------------------------------------------------

## The tracked quest in the form the tracker on the right side draws.
func tracked_view(inventory: InventoryGrid) -> Dictionary:
	if not active or mine.is_empty() or not mine.active.has(mine.tracked):
		return {}
	return quest_view(str(mine.tracked), inventory)


func quest_view(qid: String, inventory: InventoryGrid) -> Dictionary:
	var def := quest_def(mine, qid)
	var stage := current_stage(mine, qid)
	var rows := []
	var done := 0
	if stage.is_empty():
		rows.append({"id": "finish", "title": "Report to %s" % who_name(str(def.finish)), "icon_id": "general.ui_checkmark", "have": 0, "need": 1, "done": false})
	else:
		var steps: Array = stage.do
		for i in steps.size():
			var do: Dictionary = steps[i]
			var have := int(mine.active[qid].have[i])
			var complete := have >= int(do.need)
			if str(do.type) == "bring" and not complete:
				have = mini(int(do.need), inventory.count_def(str(do.target)) + int((mine.get("case", {}) as Dictionary).get(str(do.target), 0)))
			var icon := ""
			var item: ItemDef = Items.catalog().get_def(str(do.target))
			if item != null:
				icon = item.icon_id
			else:
				icon = str({"talk": "general.message_open", "kill": "general.ui_crosshair", "raider": "general.ui_crosshair", "guard": "general.ui_crosshair", "train": "general.ui_crosshair", "course": "general.flag", "visit": "general.flag", "drive": "industrial.rocket_module", "anomaly": "items.atomic_sign", "rift": "items.atomic_sign", "vault": "items.atomic_sign", "ride": "industrial.rocket_module", "salvage": "items.crate_supply", "logs": "industrial.vr_headset", "land": "industrial.planet_ring", "warp": "industrial.rocket_module", "scan": "industrial.matter_manipulator", "plant": "locations.seed_plant", "water": "locations.seed_plant", "cook": "items.meat_haunch", "eat": "items.meat_haunch", "dig": "skills.bone"}.get(str(do.type), "general.ui_info"))
			rows.append({"id": str(i), "title": str(do.title), "icon_id": icon, "have": have, "need": int(do.need), "done": complete})
			done += 1 if complete else 0
	return {"id": qid, "title": str(def.title), "hint": str(stage.get("text", "")), "summary": str(stage.get("text", def.get("summary", ""))), "objectives": rows, "done": done, "total": rows.size(), "complete": false}


## Where the tracked quest wants the player to go: {site, at, label}. "at" is missing when it is anywhere on a site.
func waypoints(inventory: InventoryGrid) -> Array:
	var out := []
	if not active or mine.is_empty() or not mine.active.has(mine.tracked):
		return out
	var qid := str(mine.tracked)
	var def := quest_def(mine, qid)
	var stage := current_stage(mine, qid)
	if stage.is_empty():
		_add_waypoint(out, str(def.finish), "Report")
		return out
	for i in (stage.do as Array).size():
		var do: Dictionary = stage.do[i]
		if int(mine.active[qid].have[i]) >= int(do.need) or bool(do.get("vague", false)):
			continue
		match str(do.type):
			"talk", "use", "visit":
				_add_waypoint(out, str(do.target), str(do.title))
			"guard":
				var place: Vector3 = guardians.place_of(str(do.target))
				if place != Vector3.INF:
					out.append({"site": str(Guards.GUARDS[do.target].site), "at": place + Vector3(0, 2.0, 0), "label": str(do.title)})
			"train":
				out.append_array(origins.marks(str(do.target), str(do.title)))
			"course":
				out.append_array(origins.course_marks(str(do.target), str(do.title)))
			"solve":
				_add_waypoint(out, str(do.get("spot", "")), str(do.title))
			"bring":
				if inventory.count_def(str(do.target)) + int((mine.get("case", {}) as Dictionary).get(str(do.target), 0)) >= int(do.need):
					_add_waypoint(out, str(do.to), str(do.title))
			"drive":
				out.append({"site": str(Story.STOPS[do.target].site), "at": stop_point(str(do.target)), "label": str(do.title)})
			"anomaly":
				for site: String in anomalies.here:
					var spot: Dictionary = anomalies.here[site]
					if spot.has("at") and not bool(spot.done) and str(do.target) in ["", site]:
						out.append({"site": site, "at": (spot.at as Vector3) + Vector3(0, 3.0, 0), "label": "Anomaly"})
			"rift", "vault":
				for site: String in anomalies.here:
					var door: Dictionary = anomalies.here[site]
					if rifts.door_open(site) or door.has("at") and not bool(door.done):
						out.append({"site": site, "at": (door.at as Vector3) + Vector3(0, 3.0, 0), "label": "Door to a rift" if rifts.door_open(site) else "Anomaly"})
			"harvest", "cook" when str(do.type) == "cook" or homestead.Data.CROPS.has(str(do.target)):
				out.append_array(homestead.marks(str(do.type), str(do.target), str(do.title)))
			"ride":
				_add_vehicle(out, str(do.target), str(do.title))
			"land":
				out.append({"site": str(do.target), "label": str(do.title)})
			_:
				if not str(do.get("site", "")).is_empty():
					out.append({"site": str(do.site), "label": str(do.title)})
	return out


## The next bend of the road from here to there: {at (flat), left (metres still to walk)}. Empty when straight on is fine.
func along_road(site: String, from: Vector3, to: Vector3) -> Dictionary:
	var road: Array = Story.ROADS.get(site, [])
	var middle: Vector3 = Galaxy.SITES[site].at if Galaxy.SITES.has(site) else Vector3.ZERO
	var here := Vector2(from.x - middle.x, from.z - middle.z)
	var there := Vector2(to.x - middle.x, to.z - middle.z)
	if road.is_empty() or here.distance_to(there) < 30.0:
		return {}
	var near := func(spot: Vector2) -> int:
		var best := 0
		for i in road.size():
			if spot.distance_to(road[i]) < spot.distance_to(road[best]):
				best = i
		return best
	var at: int = near.call(here)
	var last: int = near.call(there)
	if absi(last - at) < 3:
		return {}
	var step := signi(last - at)
	if here.distance_to(road[at]) < 14.0:
		at += step
	if here.distance_to(road[at]) < 9.0:
		at += step
	var left := here.distance_to(road[at]) + there.distance_to(road[last])
	for i in range(at, last, step):
		left += (road[i] as Vector2).distance_to(road[i + step])
	return {"at": middle + Vector3(road[at].x, 0, road[at].y), "left": left}


func _add_waypoint(out: Array, who: String, label: String) -> void:
	if spots.has(who) and is_instance_valid(spots[who]):
		if not bool(Story.SPOTS[who].get("hidden", false)):
			var point := {"site": str(Story.SPOTS[who].site), "at": spots[who].global_position + Vector3(0, 1.6, 0), "label": label}
			if Story.SPOTS[who].has("door"):
				point["door"] = Story.SPOTS[who].door
			out.append(point)
		return
	if who == "board":
		var here := Galaxy.site_at(get_viewport().get_camera_3d().global_position) if get_viewport().get_camera_3d() else ""
		for id: String in Story.spots_of("board"):
			if str(Story.SPOTS[id].site) == here:
				_add_waypoint(out, id, label)
		return
	for npc: Node3D in get_tree().get_nodes_in_group("town_npc"):
		if str(npc.get("npc_id")) == who:
			var mark := {"site": Galaxy.site_at(npc.global_position), "at": npc.global_position + Vector3(0, 2.3, 0), "label": label}
			if Story.NPCS.get(who, {}).has("door"):
				mark["door"] = Story.NPCS[who].door
			out.append(mark)
			return


## Points at the nearest vehicle of a kind.
func _add_vehicle(out: Array, kind: String, label: String) -> void:
	var camera := get_viewport().get_camera_3d()
	var best: Node3D = null
	for vehicle: Node3D in get_tree().get_nodes_in_group("vehicle"):
		if str(vehicle.kind) == kind and camera != null and (best == null or camera.global_position.distance_to(vehicle.global_position) < camera.global_position.distance_to(best.global_position)):
			best = vehicle
	if best != null:
		out.append({"site": Galaxy.site_at(best.global_position), "at": best.global_position + Vector3(0, 2.0, 0), "label": label})


## Where a delivery goes, a little above the ground or the water.
func stop_point(id: String) -> Vector3:
	var stop: Dictionary = Story.STOPS[id]
	var at: Vector3 = (Galaxy.SITES[stop.site].at as Vector3) + Vector3(stop.at.x, float(stop.get("y", 2.0)), stop.at.y)
	if not stop.has("y") and _built_for != null and is_instance_valid(_built_for) and _built_for.has_method("ground_height"):
		at.y = _built_for.ground_height(str(stop.site), at.x, at.z) + 2.0
	return at
