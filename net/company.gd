extends Node

## People who play together. A group is for tonight: up to five players who see each other's health and share
## quest progress while they are close. A company lasts: a name, ranks and a shared store, saved with the world.
## The server decides everything; clients send wishes and get back what they may see.
## The Journal owns this node, so its path is the same on every computer.

signal changed
## Server: members, ranks or the name of a company changed, or the last member left and it is gone.
signal crew_changed(crew_id: String)
signal crew_ended(crew_id: String)

const Crafting = preload("res://game/quests/crafting.gd")
const Galaxy = preload("res://game/galaxy.gd")
const Quality = preload("res://game/combat/quality.gd")
const Ventures = preload("res://game/quests/ventures.gd")
const Variety = preload("res://items/variety.gd")

const GROUP_LIMIT := 5
## How close group members have to be to share progress, places and experience.
const REACH := 100.0
const INVITE_SEC := 60.0
## Someone who drops out keeps their place this long.
const AWAY_SEC := 600.0
const CREW_PRICE := 250
const STORE_CREDITS := 1000000
const LOG_LINES := 20
const CAPTAIN := 0
const OFFICER := 1
const MEMBER := 2
const RECRUIT := 3
const RANKS := ["Captain", "Officer", "Member", "Recruit"]
const RANK_NOTES := ["Runs the company and gives out ranks", "Invites and removes people, uses the store", "Uses the store", "Puts things into the store"]

# Server.
var groups := {} # group id -> {"lead": cid, "members": [cid]}
var crews := {} # crew id -> {"name", "members": {cid: {"name", "rank"}}, "goods": {id: count}, "gear": [item], "credits", "log": [text]}
var _invites := {} # cid -> {"kind": "group" or "crew", "id", "by": name, "left": seconds}
var _away := {} # cid -> seconds since they left
var _names := {} # cid -> the name people know them by
var _next := 1
var _wait := 0.0
var _sent := {} # peer -> hash of what they saw last

# Client: what the server last said.
var view := {}


func reset() -> void:
	groups.clear()
	_invites.clear()
	_away.clear()
	_sent.clear()
	view = {}


func _process(delta: float) -> void:
	if not Journal.active or not Journal._is_server():
		return
	_wait += delta
	if _wait >= 0.5:
		step(_wait)
		_wait = 0.0


# --- lookups -------------------------------------------------------------------------------------

func group_of(cid: String) -> int:
	for id: int in groups:
		if (groups[id].members as Array).has(cid):
			return id
	return 0


func crew_of(cid: String) -> String:
	for id: String in crews:
		if (crews[id].members as Dictionary).has(cid):
			return id
	return ""


## For guild halls and anything else that belongs to a company. All of these are for the server.
## A company keeps its id for as long as it exists, also when the name or the captain changes.
func crew_exists(crew_id: String) -> bool:
	return crews.has(crew_id)


func is_in_crew(cid: String, crew_id: String) -> bool:
	return crews.has(crew_id) and (crews[crew_id].members as Dictionary).has(cid)


## CAPTAIN 0, OFFICER 1, MEMBER 2, RECRUIT 3, or 99 for somebody who is not in that company. Lower may do more.
func rank_in(cid: String, crew_id: String) -> int:
	return int(crews[crew_id].members[cid].rank) if is_in_crew(cid, crew_id) else 99


## 1 to 10, from the renown of everything its members did. 0 when there is no such company.
func crew_level(crew_id: String) -> int:
	return Ventures.level(int(crews[crew_id].renown)) if crews.has(crew_id) else 0


func crew_name(crew_id: String) -> String:
	return str(crews[crew_id].name) if crews.has(crew_id) else ""


## True when two players are in one group and close enough to work together.
func together(a: Node, b: Node) -> bool:
	if a == null or b == null or a == b or not a is Node3D or not b is Node3D:
		return false
	var id := group_of(str(a.character_id))
	return id != 0 and (groups[id].members as Array).has(str(b.character_id)) and (a as Node3D).global_position.distance_to((b as Node3D).global_position) < REACH


## Everybody else in the group who is close and on their feet.
func mates(player: Node) -> Array:
	if groups.is_empty() or player == null:
		return []
	return _players().filter(func(p: Node) -> bool: return together(player, p) and (not p.has_method("is_alive") or p.is_alive()))


func _players() -> Array:
	return get_tree().get_nodes_in_group("player").filter(func(p: Node) -> bool: return not str(p.character_id).is_empty() and not p.is_queued_for_deletion())


func _name_of(cid: String) -> String:
	var player: Node = Journal._player_of(cid)
	if player != null:
		_names[cid] = str(player.display_name) if not str(player.display_name).is_empty() else cid
	return str(_names.get(cid, cid))


func _tell(cid: String, title: String, text: String) -> void:
	Journal._tell(cid, "info", title, text)


func _tell_group(id: int, title: String, text: String, but := "") -> void:
	if groups.has(id):
		for cid: String in groups[id].members:
			if cid != but:
				_tell(cid, title, text)


# --- wishes --------------------------------------------------------------------------------------

@rpc("any_peer", "reliable", "call_remote")
func request(what: String, arg: String, qty: int) -> void:
	var player: Node = Journal._sender()
	if player != null and what.length() < 24 and arg.length() < 120:
		act(player, what, arg, qty)


func act(player: Node, what: String, arg := "", qty := 0) -> bool:
	var cid := str(player.character_id)
	if cid.is_empty():
		return false
	var ok := false
	match what:
		"invite":
			ok = _invite(cid, "group", arg)
		"accept":
			ok = _accept(cid)
		"decline":
			ok = _invites.erase(cid)
		"leave":
			ok = _leave(cid, false)
		"kick":
			var id := group_of(cid)
			ok = id != 0 and str(groups[id].lead) == cid and arg != cid and (groups[id].members as Array).has(arg) and _leave(arg, true)
		"share":
			ok = _share_quest(player, arg)
		"crew_new":
			ok = _found_crew(player, arg)
		"crew_invite":
			ok = _invite(cid, "crew", arg)
		"crew_leave":
			ok = _leave_crew(cid)
		"crew_kick":
			ok = _kick_crew(cid, arg)
		"crew_rank":
			ok = _set_rank(cid, arg, qty)
		"put", "put_all", "put_gear", "put_credits", "take", "take_gear", "take_credits":
			ok = _use_store(player, what, arg, qty)
	if ok:
		_sent.clear()
		var crew := crew_of(cid)
		if what.begins_with("crew_") and crews.has(crew):
			crew_changed.emit(crew)
	return ok


func _invite(cid: String, kind: String, whom: String) -> bool:
	if whom == cid or Journal._player_of(whom) == null:
		return false
	if _invites.has(whom):
		_tell(cid, "Not now", "%s is still thinking about another invitation." % _name_of(whom))
		return false
	var id: Variant = 0
	if kind == "group":
		if group_of(whom) != 0:
			_tell(cid, "Already in a group", "%s plays with others right now." % _name_of(whom))
			return false
		var own := group_of(cid)
		if own != 0 and (groups[own].members as Array).size() >= GROUP_LIMIT:
			_tell(cid, "The group is full", "Five is the most.")
			return false
		id = own
	else:
		id = crew_of(cid)
		if str(id).is_empty() or _rank(cid) > OFFICER:
			return false
		if not crew_of(whom).is_empty():
			_tell(cid, "Already in a company", "%s flies for somebody else." % _name_of(whom))
			return false
		if (crews[id].members as Dictionary).size() >= Ventures.member_room(crew_level(str(id))):
			_tell(cid, "The company is full", "%d people are the most at its level. Renown makes room for more." % Ventures.member_room(crew_level(str(id))))
			return false
	_invites[whom] = {"kind": kind, "id": id, "from": cid, "by": _name_of(cid), "left": INVITE_SEC}
	_tell(whom, "%s invites you" % _name_of(cid), "Join their %s with {accept_invite}, or answer in the journal ({quests}) under People." % ("group" if kind == "group" else "company, " + str(crews[id].name)))
	_tell(cid, "Invitation sent", "%s has a minute to answer." % _name_of(whom))
	return true


func _accept(cid: String) -> bool:
	if not _invites.has(cid):
		return false
	var ask: Dictionary = _invites[cid]
	_invites.erase(cid)
	var from := str(ask.from)
	if str(ask.kind) == "crew":
		var crew := str(ask.id)
		if not crews.has(crew) or not crew_of(cid).is_empty() or (crews[crew].members as Dictionary).size() >= Ventures.member_room(crew_level(crew)):
			_tell(cid, "Too late", "That company cannot take you any more.")
			return false
		crews[crew].members[cid] = {"name": _name_of(cid), "rank": RECRUIT}
		_note(crew, "%s joined" % _name_of(cid))
		crew_changed.emit(crew)
		_tell_crew(crew, "Welcome aboard", "%s joined %s." % [_name_of(cid), crews[crew].name])
		_save([])
		return true
	if group_of(cid) != 0:
		return false
	# The group may have changed since: join whatever the inviter plays in now.
	var id := group_of(from)
	if id == 0:
		if Journal._player_of(from) == null:
			_tell(cid, "Too late", "%s is gone." % str(ask.by))
			return false
		id = _next
		_next += 1
		groups[id] = {"lead": from, "members": [from]}
	if (groups[id].members as Array).size() >= GROUP_LIMIT:
		_tell(cid, "Too late", "The group is full.")
		return false
	groups[id].members.append(cid)
	_tell_group(id, "Group", "%s joined. Close together, you share quest progress and experience." % _name_of(cid))
	return true


func _leave(cid: String, thrown_out: bool) -> bool:
	var id := group_of(cid)
	if id == 0:
		return false
	var members: Array = groups[id].members
	members.erase(cid)
	_away.erase(cid)
	_tell(cid, "Group", "You were removed from the group." if thrown_out else "You left the group.")
	if members.size() < 2:
		for last: String in members:
			_tell(last, "Group", "%s left. The group is over." % _name_of(cid))
		groups.erase(id)
		return true
	_tell_group(id, "Group", "%s left." % _name_of(cid))
	if str(groups[id].lead) == cid:
		_new_lead(id)
	return true


## The first one who is here leads.
func _new_lead(id: int) -> void:
	for cid: String in groups[id].members:
		if Journal._player_of(cid) != null:
			groups[id].lead = cid
			_tell_group(id, "Group", "%s leads now." % _name_of(cid))
			return


## Gives a quest or contract to everybody in the group who is close and may have it.
func _share_quest(player: Node, qid: String) -> bool:
	var cid := str(player.character_id)
	var state: Dictionary = Journal.state_of(cid)
	if not state.active.has(qid):
		return false
	var def: Dictionary = Journal.quest_def(state, qid)
	var got := PackedStringArray()
	for mate: Node in mates(player):
		if Journal.accept_shared(mate, qid, def):
			got.append(_name_of(str(mate.character_id)))
			_tell(str(mate.character_id), "%s shares a job" % _name_of(cid), str(def.title))
	_tell(cid, "Shared" if not got.is_empty() else "Nobody could take it", "%s: %s" % [str(def.title), ", ".join(got)] if not got.is_empty() else "They have it, had it, are too far away, or do not know enough yet.")
	return not got.is_empty()


# --- crews ---------------------------------------------------------------------------------------

func _rank(cid: String) -> int:
	var crew := crew_of(cid)
	return int(crews[crew].members[cid].rank) if not crew.is_empty() else 99


func _found_crew(player: Node, wanted: String) -> bool:
	var cid := str(player.character_id)
	var name := ""
	for letter in wanted.strip_edges():
		if letter.unicode_at(0) >= 32 and not letter in "[]<>\"\\":
			name += letter
	name = name.left(24).strip_edges()
	if not crew_of(cid).is_empty():
		return false
	if name.length() < 3:
		_tell(cid, "That name is too short", "Three letters at least.")
		return false
	if crews.values().any(func(c: Dictionary) -> bool: return str(c.name).to_lower() == name.to_lower()):
		_tell(cid, "That name is taken", "Another company is called %s." % name)
		return false
	var peer := int(player.owner_peer_id)
	if not Economy.can_afford(peer, CREW_PRICE):
		_tell(cid, "Not enough credits", "Registering a company costs %d." % CREW_PRICE)
		return false
	Economy.add_credits(peer, -CREW_PRICE)
	player._push_credits()
	var id := "crew_%d_%d" % [int(Time.get_unix_time_from_system()), crews.size()]
	crews[id] = {"name": name, "members": {cid: {"name": _name_of(cid), "rank": CAPTAIN}}, "goods": {}, "gear": [], "credits": 0, "log": [], "renown": 0, "week": -1, "ventures": {}}
	_note(id, "%s founded the company" % _name_of(cid))
	_tell(cid, name, "Your company is registered. Invite people in the journal under People.")
	_save([cid])
	return true


func _leave_crew(cid: String) -> bool:
	var id := crew_of(cid)
	if id.is_empty():
		return false
	var crew: Dictionary = crews[id]
	if (crew.members as Dictionary).size() == 1 and not (crew.goods as Dictionary).is_empty() or (crew.members as Dictionary).size() == 1 and (not (crew.gear as Array).is_empty() or int(crew.credits) > 0):
		_tell(cid, "The store is not empty", "You are the last one. Take everything out before you go.")
		return false
	var was := int(crew.members[cid].rank)
	crew.members.erase(cid)
	_tell(cid, str(crew.name), "You left the company.")
	if (crew.members as Dictionary).is_empty():
		crews.erase(id)
		crew_ended.emit(id)
	else:
		crew_changed.emit.call_deferred(id)
		_note(id, "%s left" % _name_of(cid))
		if was == CAPTAIN:
			# The highest rank takes over, and among equals whoever has been there longest.
			var best := ""
			for other: String in crew.members:
				if best.is_empty() or int(crew.members[other].rank) < int(crew.members[best].rank):
					best = other
			crew.members[best].rank = CAPTAIN
			_note(id, "%s is captain now" % _name_of(best))
			_tell(best, str(crew.name), "You are the captain now.")
	_save([])
	return true


func _kick_crew(cid: String, whom: String) -> bool:
	var id := crew_of(cid)
	if id.is_empty() or whom == cid or not (crews[id].members as Dictionary).has(whom) or _rank(cid) > OFFICER or _rank(whom) <= _rank(cid):
		return false
	var name := _name_of(whom) if Journal._player_of(whom) != null else str(crews[id].members[whom].name)
	crews[id].members.erase(whom)
	_note(id, "%s removed %s" % [_name_of(cid), name])
	_tell(whom, str(crews[id].name), "You are no longer part of the company.")
	_save([])
	return true


## Only the captain changes ranks. Making somebody captain hands the crew over.
func _set_rank(cid: String, whom: String, rank: int) -> bool:
	var id := crew_of(cid)
	if id.is_empty() or _rank(cid) != CAPTAIN or whom == cid or not (crews[id].members as Dictionary).has(whom) or rank < CAPTAIN or rank > RECRUIT or _rank(whom) == rank:
		return false
	crews[id].members[whom].rank = rank
	if rank == CAPTAIN:
		crews[id].members[cid].rank = OFFICER
	_note(id, "%s is %s now" % [str(crews[id].members[whom].name), str(RANKS[rank]).to_lower()])
	_tell(whom, str(crews[id].name), "You are %s now." % str(RANKS[rank]).to_lower())
	_save([])
	return true


func _tell_crew(id: String, title: String, text: String) -> void:
	for cid: String in crews[id].members:
		_tell(cid, title, text)


func _note(id: String, text: String) -> void:
	var log: Array = crews[id].log
	log.push_front(text)
	log.resize(mini(log.size(), LOG_LINES))


## Who moved something and the world are saved in one step, so a crash can neither copy nor lose it.
func _save(cids: Array) -> void:
	if not Persist or not Persist._booted:
		return
	if cids.is_empty():
		Persist.mark_world_dirty()
	else:
		Persist.commit_related(cids, true)


## Sets the three ventures of this week. Their size depends on how many people the company has when it begins.
func _new_week(id: String) -> void:
	var crew: Dictionary = crews[id]
	var week: int = Ventures.Pursuits.week()
	if int(crew.week) == week:
		return
	crew.week = week
	crew.ventures = {}
	for goal in Ventures.pick(week):
		crew.ventures[goal] = [0, Ventures.need(goal, (crew.members as Dictionary).size())]
	_save([])


## Called with everything a member does. What a group shares was already counted for whoever did it.
func note_work(player: Node, kind: String, qty: int, more: Dictionary) -> void:
	var id := crew_of(str(player.character_id))
	if id.is_empty() or bool(more.get("shared", false)):
		return
	_new_week(id)
	var crew: Dictionary = crews[id]
	_add_renown(id, int(Ventures.PER_DEED.get(kind, 0)))
	for goal: String in crew.ventures:
		var row: Array = crew.ventures[goal]
		if int(row[0]) >= int(row[1]) or not Ventures.counts(goal, kind, more):
			continue
		row[0] = mini(int(row[1]), int(row[0]) + qty)
		Persist.mark_world_dirty()
		if int(row[0]) < int(row[1]):
			continue
		crew.credits = mini(STORE_CREDITS, int(crew.credits) + Ventures.CREDITS * (crew.members as Dictionary).size())
		_note(id, "Finished %s" % str(Ventures.WEEKLY[goal].title))
		_tell_crew(id, str(Ventures.WEEKLY[goal].title), "%s did it. +%d renown, and %d credits for the store." % [str(crew.name), Ventures.RENOWN, Ventures.CREDITS * (crew.members as Dictionary).size()])
		_add_renown(id, Ventures.RENOWN)


## One enemy counts once for every company that had somebody there.
func note_kill(there: Array, rank: String) -> void:
	var told := {}
	for player: Node in there:
		var id := crew_of(str(player.character_id))
		if not id.is_empty() and not told.has(id):
			told[id] = true
			note_work(player, "kill", 1, {"rank": rank})


func _add_renown(id: String, points: int) -> void:
	if points <= 0:
		return
	var before := crew_level(id)
	crews[id].renown = int(crews[id].renown) + points
	Persist.mark_world_dirty()
	if crew_level(id) > before:
		_note(id, "Reached level %d" % crew_level(id))
		_tell_crew(id, "%s is level %d" % [str(crews[id].name), crew_level(id)], "More room in the store, and for more people.")
		crew_changed.emit(id)


func _use_store(player: Node, what: String, arg: String, qty: int) -> bool:
	var cid := str(player.character_id)
	var id := crew_of(cid)
	if id.is_empty():
		return false
	if what.begins_with("take") and _rank(cid) > MEMBER:
		_tell(cid, "Not yet", "Recruits put things in. Ask your captain for a higher rank.")
		return false
	var crew: Dictionary = crews[id]
	var goods: Dictionary = crew.goods
	var peer := int(player.owner_peer_id)
	var said := ""
	match what:
		"put", "put_all":
			var moved := 0
			for def_id: String in (Crafting.VALUES.keys() if what == "put_all" else [arg]):
				if not Crafting.VALUES.has(def_id):
					continue
				# All varieties of a material share its room and lie side by side.
				var part := mini(Journal.held(player, def_id), Ventures.store_room(crew_level(id)) - Variety.count(goods, def_id))
				if what == "put":
					part = mini(part, qty)
				var given: Dictionary = Journal.spend_what(player, def_id, part) if part > 0 else {}
				if not given.is_empty():
					Variety.add(goods, given)
					moved += part
					said = "%d %s" % [part, Journal.Story.item_name(def_id)]
			if moved == 0:
				return false
			if what == "put_all":
				said = "%d materials" % moved
			said = "put in " + said
		"take":
			var part := mini(mini(int(goods.get(arg, 0)), qty), Journal._case_takes(player, arg, qty))
			if part <= 0:
				_tell(cid, "Nothing taken", "Your materials case has no room for more of that.")
				return false
			goods[arg] = int(goods[arg]) - part
			if int(goods[arg]) <= 0:
				goods.erase(arg)
			var inside: Dictionary = Journal._case_of(player)
			inside[arg] = int(inside.get(arg, 0)) + part
			Journal._touch(cid)
			said = "took %d %s" % [part, Journal.Story.item_name(arg)]
		"put_gear":
			var item: ItemInstance = player.inventory.get_item(arg)
			if item == null or arg == str(player.equipped_uid) or not Quality.applies(item.def_id) or not Journal._spare_gear(player).has(item):
				return false
			if (crew.gear as Array).size() >= Ventures.gear_room(crew_level(id)):
				_tell(cid, "The gear rack is full", "It holds %d pieces at this level." % Ventures.gear_room(crew_level(id)))
				return false
			player.inventory.remove(arg)
			crew.gear.append(item.to_dict())
			said = "put in %s" % Quality.title(item)
		"take_gear":
			for i in (crew.gear as Array).size():
				var item := ItemInstance.from_dict(crew.gear[i])
				if item.uid != arg:
					continue
				if player.inventory.add_or_stack(item) != null:
					_tell(cid, "Your bag is full", "Make room and try again.")
					return false
				crew.gear.remove_at(i)
				said = "took %s" % Quality.title(item)
				break
			if said.is_empty():
				return false
		"put_credits":
			if qty <= 0 or not Economy.can_afford(peer, qty) or int(crew.credits) + qty > STORE_CREDITS:
				return false
			Economy.add_credits(peer, -qty)
			crew.credits = int(crew.credits) + qty
			said = "put in %d credits" % qty
		"take_credits":
			if qty <= 0 or int(crew.credits) < qty:
				return false
			crew.credits = int(crew.credits) - qty
			Economy.add_credits(peer, qty)
			said = "took %d credits" % qty
	_note(id, "%s %s" % [_name_of(cid), said])
	player._push_inventory()
	player._push_credits()
	player._mark_persist_dirty()
	_save([cid])
	return true


func snapshot() -> Dictionary:
	return crews.duplicate(true)


## JSON turns whole numbers into fractions, and a hand-edited save may hold anything.
func restore(saved: Variant) -> void:
	crews.clear()
	if not saved is Dictionary:
		return
	for id: String in saved:
		var from: Variant = saved[id]
		if not from is Dictionary or not from.get("members") is Dictionary or (from.members as Dictionary).is_empty():
			continue
		var crew := {"name": str(from.get("name", "Company")), "members": {}, "goods": {}, "gear": [], "credits": maxi(0, int(from.get("credits", 0))), "log": [], "renown": maxi(0, int(from.get("renown", 0))), "week": int(from.get("week", -1)), "ventures": {}}
		for cid: String in from.members:
			crew.members[cid] = {"name": str(from.members[cid].get("name", cid)), "rank": clampi(int(from.members[cid].get("rank", RECRUIT)), CAPTAIN, RECRUIT)}
			_names[cid] = str(crew.members[cid].name)
		for def_id: String in (from.get("goods", {}) as Dictionary):
			var known := Variety.safe(def_id)
			if Crafting.VALUES.has(Variety.base(known)) and int(from.goods[def_id]) > 0:
				crew.goods[known] = int(crew.goods.get(known, 0)) + int(from.goods[def_id])
		for entry: Variant in from.get("gear", []):
			if entry is Dictionary and Items.catalog().has_def(str(entry.get("def_id", ""))):
				crew.gear.append(entry)
		for line: Variant in from.get("log", []):
			crew.log.append(str(line))
		for goal: Variant in (from.get("ventures", {}) if from.get("ventures") is Dictionary else {}):
			var row: Variant = from.ventures[goal]
			if Ventures.WEEKLY.has(goal) and row is Array and row.size() == 2:
				crew.ventures[goal] = [int(row[0]), maxi(1, int(row[1]))]
		crews[id] = crew


# --- keeping everybody up to date ----------------------------------------------------------------

func step(delta: float) -> void:
	for cid: String in _invites.keys():
		_invites[cid].left = float(_invites[cid].left) - delta
		if float(_invites[cid].left) <= 0.0 or Journal._player_of(cid) == null:
			_tell(str(_invites[cid].from), "No answer", "%s did not take the invitation." % _name_of(cid))
			_invites.erase(cid)
	for id: int in groups.keys():
		for cid: String in (groups[id].members as Array).duplicate():
			if not groups.has(id):
				break
			if Journal._player_of(cid) != null:
				if _away.erase(cid):
					_tell_group(id, "Group", "%s is back." % _name_of(cid))
				continue
			if not _away.has(cid):
				_away[cid] = 0.0
				_tell_group(id, "Group", "%s lost the connection. Their place is kept for ten minutes." % _name_of(cid))
				if str(groups[id].lead) == cid:
					_new_lead(id)
			_away[cid] = float(_away[cid]) + delta
			if float(_away[cid]) > AWAY_SEC:
				_leave(cid, false)
	for player: Node in _players():
		_show(player)


func _show(player: Node) -> void:
	var seen := sight(player)
	var peer := int(player.owner_peer_id)
	var now := hash(seen)
	if int(_sent.get(peer, 0)) == now:
		return
	_sent[peer] = now
	if Journal._remote(peer):
		_receive.rpc_id(peer, seen)
	elif not multiplayer.is_server() or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_receive(seen)


## What one player may know: the group, an open invitation, the own crew, and who else is around.
func sight(player: Node) -> Dictionary:
	var cid := str(player.character_id)
	var out := {"me": cid, "group": [], "lead": "", "invite": {}, "crew": {}, "people": []}
	var id := group_of(cid)
	if id != 0:
		out.lead = str(groups[id].lead)
		for other: String in groups[id].members:
			var them: Node = Journal._player_of(other)
			var row := {"id": other, "name": _name_of(other), "here": them != null, "level": 0, "peer": 0, "hp": 0, "max": 1, "site": "", "near": false}
			if them != null:
				row.level = int(them.level)
				row.peer = int(them.owner_peer_id)
				row.hp = ceili(float(them._health.current))
				row["max"] = maxi(1, ceili(float(them._health.max_health)))
				row.site = Galaxy.site_at((them as Node3D).global_position)
				row.near = other == cid or together(player, them)
			out.group.append(row)
	if _invites.has(cid):
		out.invite = {"kind": _invites[cid].kind, "by": _invites[cid].by, "crew": str(crews[_invites[cid].id].name) if str(_invites[cid].kind) == "crew" and crews.has(_invites[cid].id) else ""}
	var crew := crew_of(cid)
	if not crew.is_empty():
		_new_week(crew)
		var rows := []
		for other: String in crews[crew].members:
			rows.append({"id": other, "name": _name_of(other) if Journal._player_of(other) != null else str(crews[crew].members[other].name), "rank": int(crews[crew].members[other].rank), "here": Journal._player_of(other) != null})
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.rank) < int(b.rank))
		out.crew = {"id": crew, "name": crews[crew].name, "rank": _rank(cid), "members": rows, "goods": crews[crew].goods.duplicate(), "gear": crews[crew].gear.duplicate(true), "credits": crews[crew].credits, "log": crews[crew].log.duplicate(), "renown": crews[crew].renown, "ventures": crews[crew].ventures.duplicate(true)}
	for other: Node in _players():
		if other != player:
			out.people.append({"id": str(other.character_id), "name": _name_of(str(other.character_id)), "level": int(other.level), "grouped": group_of(str(other.character_id)) != 0, "crewed": not crew_of(str(other.character_id)).is_empty()})
	return out


@rpc("authority", "reliable", "call_remote")
func _receive(seen: Dictionary) -> void:
	view = seen
	changed.emit()
