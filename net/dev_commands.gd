extends Node

## What can be typed in the admin console: the list, the names it knows, and what each line does on the server.
## A command is a function _do_<name>(player, words) that returns yes(text) or no(text).
## Nobody gets here without being admin: see DevConsole.run_line.

const Story = preload("res://game/quests/story.gd")
const Crafting = preload("res://game/quests/crafting.gd")
const Galaxy = preload("res://game/galaxy.gd")
const Items_ = preload("res://items/items.gd")
const Quality = preload("res://game/combat/quality.gd")
const Arsenal = preload("res://game/combat/arsenal.gd")
const Abilities = preload("res://game/combat/abilities.gd")
const Talents = preload("res://game/combat/talents.gd")
const Bestiary = preload("res://game/combat/bestiary.gd")
const VehicleCatalog = preload("res://game/vehicle_catalog.gd")
const Water = preload("res://game/water.gd")
const StructureCatalog = preload("res://game/structure_catalog.gd")
const Strata = preload("res://game/strata.gd")
const Professions = preload("res://game/quests/professions.gd")
const Day = preload("res://scenes/places/day.gd")
const WIDE := "res://game/wide_worlds.gd"
const HOMES := "res://game/class_homes.gd"
const LANDING := "res://game/landing_sites.gd"
const PAD := "call:console" # these vehicles are the first to go when there are too many
const MOST_ITEMS := 5000
const MOST_CREDITS := 100000000
const TIMES := {"dawn": 6.5, "morning": 9.0, "noon": 12.0, "afternoon": 15.5, "dusk": 18.7, "night": 0.0}
const WEATHERS := ["clear", "fog", "rain", "storm", "snow"]
const VALLEY := {"quartermaster": "Mara, quartermaster", "surveyor": "Bram, surveyor", "banker": "Iris, banker"}

## name: [what may follow, what it does, the kinds of names Tab completes after it, an example]
const LIST := {
	"help": ["[command]", "This list, or more about one command.", ["command"], "help tp"],
	"clear": ["", "Empties this window.", [], "clear"],
	"admin": ["", "Asks for the admin password. The first time, you choose one.", [], "admin"],
	"password": ["", "Changes the admin password, on the computer that hosts.", [], "password"],
	"find": ["text", "Looks for a name among items, places, quests, enemies and vehicles.", [], "find relay"],
	"players": ["", "Who is here.", [], "players"],
	"give": ["item [count] [quality]", "Puts items in your bag. Quality: tuned, refined, prototype or relic.", ["item"], "give iron plate 20"],
	"take": ["item [count]", "Removes items from your bag.", ["item"], "take iron plate 5"],
	"credits": ["[amount | set amount]", "Adds credits. A minus takes them away.", [], "credits 500"],
	"tp": ["place | person | quest | ship | home | back | x y z", "Takes you there. quest goes to the next step of the tracked quest.", ["place"], "tp oriel"],
	"home": ["[class]", "Your class's home world, with its first mission from the start. With a class, you change to it first.", ["class"], "home vanguard"],
	"landing": ["[world] [number]", "The landing sites of an uncharted world, yours if you name none. With a number, takes you to one.", ["site"], "landing halcyon_w0 3"],
	"pod": ["[up | down [site] | skip]", "Takes the pod between the ground and your ship. pod skip arrives at once.", ["pod", "site"], "pod down cinder"],
	"where": ["", "Where you are, with the numbers for tp.", [], "where"],
	"ship": ["[site]", "Docks your ship at a site. Without a name, tells you about it.", ["site"], "ship cinder"],
	"systems": ["[name | number]", "Lists every star system. With a name or number, the worlds in it.", ["system"], "systems 2"],
	"jump": ["system", "Your ship appears in that star system, with you aboard. Name or number.", ["system"], "jump kestrel"],
	"fuel": ["", "Fills up and repairs your ship.", [], "fuel"],
	"quest": ["list | start | step | next | finish | reset | track", "quest list [text], quest start NAME, quest step NAME 2, quest next [NAME] completes the step it is at, quest finish [NAME] [choice], quest reset NAME, quest track NAME. Without a name it is the tracked one.", ["quest_word", "quest"], "quest next"],
	"rep": ["faction amount", "Changes how much a faction trusts you.", ["faction"], "rep compact 100"],
	"blueprint": ["name | all", "Teaches a blueprint.", ["blueprint"], "blueprint all"],
	"fabrication": ["1-10", "Sets your crafting rank.", [], "fabrication 5"],
	"level": ["1-20", "Sets your level.", [], "level 10"],
	"xp": ["amount", "Gives experience.", [], "xp 500"],
	"class": ["name", "Changes your class. A class you never had comes with its starting gear.", ["class"], "class vanguard"],
	"talents": ["[count | reset]", "Gives talent points, or takes back all you spent.", [], "talents 5"],
	"mastery": ["0-12", "Sets the mastery rank of your class.", [], "mastery 3"],
	"prospect": ["material | rank 1-10", "Takes you to the best deposit of a material on this world, with the deeds and fuel for machines there. rank sets your Prospecting.", ["prospect"], "prospect crude oil"],
	"heal": ["", "Full health, shield and flux.", [], "heal"],
	"god": ["[on | off]", "Nothing hurts you.", ["switch"], "god on"],
	"ammo": ["", "Loads the weapon in your hand and gives two stacks for it.", [], "ammo"],
	"free": ["[on | off]", "Free building and crafting, which was the F9 key.", ["switch"], "free on"],
	"spawn": ["enemy [normal | elite | boss] [level] [count]", "Puts enemies in front of you.", ["enemy", "rank"], "spawn raider elite 5 2"],
	"kill": ["[metres]", "Defeats every enemy near you, 40 metres if you say nothing.", [], "kill 60"],
	"vehicle": ["name", "Puts a vehicle in front of you. Boats need water.", ["vehicle"], "vehicle scout_rover"],
	"despawn": ["", "Takes away the enemies and empty vehicles made here.", [], "despawn"],
	"time": ["[0-24 | dawn | noon | dusk | night | off]", "The time of day, for everybody. It stands still until time off. Without a word, says how late it is.", ["time"], "time dusk"],
	"weather": ["clear | fog | rain | storm | snow | off", "The weather outside, for everybody. Only a look.", ["weather"], "weather rain"],
	"building": ["list | go | new | finish | clear | menu", "Your own buildings. building list, building go 3, building new cabin, building finish [3] ends waiting times, building clear 3 removes an empty one, building clear 3 all also removes what is inside for good, building menu is F10.", ["building_word", "building"], "building new cabin"],
	"settlement": ["[new [name] | staff | days N | go N]", "Lists the settlements. new founds yours here, with everybody hired. staff hires who is missing. days lets that many days of pay and sales pass.", ["settlement"], "settlement new Hope"],
	"state": ["[person]", "Shows everything about a character: health, speed, stance, weapon and so on.", ["person"], "state"],
	"rift": ["[site | leave] [depth]", "Opens a rift where the anomalies are, here or at a site, and takes you in.", ["site"], "rift cinder"],
	"stamina": ["[on | off]", "You never get tired.", ["switch"], "stamina on"],
	"slow": ["[0.1-1 | off]", "Slow motion, only while you are alone in the game.", [], "slow 0.3"],
	"report": ["text | open", "Notes a bug on this computer with a picture, the place and the last log lines. Nothing is sent. report open shows the folder. Works without admin.", [], "report the desk sticks out of the wall"],
}

var _going := {} # character id -> the world they wait for
var _back := {} # character id -> where they were before the last jump


# --- help and completion, on every computer ----------------------------------------------------

func help(about: String) -> String:
	about = about.to_lower()
	if LIST.has(about):
		return "%s %s\n%s\nExample: %s" % [about, LIST[about][0], LIST[about][1], LIST[about][3]]
	var out := PackedStringArray()
	for name_: String in LIST:
		if about.is_empty() or name_.contains(about) or str(LIST[name_][1]).to_lower().contains(about):
			out.append("%s   %s Example: %s" % [("%s %s" % [name_, LIST[name_][0]]).strip_edges(), str(LIST[name_][1]).get_slice(". ", 0).trim_suffix(".") + ".", LIST[name_][3]])
	return "\n".join(out) if not out.is_empty() else "Nothing called %s. Type help for the whole list." % about


func hint(text: String) -> String:
	var word := text.strip_edges(true, false).get_slice(" ", 0).to_lower()
	return "%s %s   %s" % [word, LIST[word][0], LIST[word][1]] if LIST.has(word) else ""


## {head: what stays, word: what was typed, names: what it could become}
func complete(text: String) -> Dictionary:
	var words := text.split(" ", false)
	var word := "" if text.is_empty() or text.ends_with(" ") else str(words[-1])
	var head := text.left(text.length() - word.length())
	var at := words.size() - (0 if word.is_empty() else 1)
	var names := {}
	if at == 0:
		for name_: String in LIST:
			names[name_] = name_
	else:
		var kinds: Array = LIST.get(str(words[0]).to_lower(), ["", "", [], ""])[2]
		if at > kinds.size():
			return {"head": head, "word": word, "names": []}
		names = _names(str(kinds[at - 1]))
	return {"head": head, "word": word, "names": _matching(names, word)}


static func _plain(text: String) -> String:
	return text.to_lower().strip_edges().replace(" ", "_").replace("-", "_").replace("'", "")


## The ids that fit: those that start like it, or else those that have it anywhere, also in the shown name.
func _matching(names: Dictionary, typed: String) -> Array[String]:
	var want := _plain(typed)
	var starts: Array[String] = []
	var holds: Array[String] = []
	for id: String in names:
		var shown := _plain(str(names[id]))
		if _plain(id).begins_with(want) or shown.begins_with(want):
			starts.append(id)
		elif _plain(id).contains(want) or shown.contains(want):
			holds.append(id)
	var out := starts if not starts.is_empty() else holds
	out.sort()
	return out


## id -> shown name
func _names(kind: String) -> Dictionary:
	var out := {}
	match kind:
		"command":
			for id: String in LIST:
				out[id] = id
		"item":
			for def: ItemDef in Items_.catalog().all_defs():
				out[def.id] = def.display_name
		"site":
			for id: String in Galaxy.SITES:
				out[id] = str(Galaxy.SITES[id].name)
		"system":
			for id: String in Galaxy.SYSTEMS:
				out[id] = str(Galaxy.SYSTEMS[id].name)
		"place":
			for id: String in ["quest", "ship", "home", "back"]:
				out[id] = id
			out.merge(_names("site"))
			for id: String in Story.NPCS:
				out[id] = str(Story.NPCS[id].name)
			var far := _far_places()
			for id: String in far:
				out[id] = str(far[id][1])
			out.merge(VALLEY)
			for id: String in Story.SPOTS:
				out[id] = str(Story.SPOTS[id].get("title", id))
			for id: String in _camps():
				out[id] = id
			for one: Node in get_tree().get_nodes_in_group("player"):
				if not str(one.display_name).is_empty():
					out[_plain(str(one.display_name))] = str(one.display_name)
		"quest_word":
			for id: String in ["list", "start", "step", "next", "finish", "reset", "track"]:
				out[id] = id
		"quest":
			for id: String in Story.QUESTS:
				out[id] = str(Story.QUESTS[id].title)
			var mine: Dictionary = Journal.mine
			for id: String in mine.get("contracts", {}):
				out[id] = str(mine.contracts[id].title)
		"person":
			for one: Node in get_tree().get_nodes_in_group("player"):
				out[_plain(str(one.display_name))] = str(one.display_name)
		"prospect":
			out["rank"] = "rank"
			for material: String in Strata.COLORS:
				out[material] = Story.item_name(material)
		"building_word":
			for id: String in ["list", "go", "new", "finish", "clear", "menu"]:
				out[id] = id
		"building":
			for index: int in Fleet.structures.structures:
				if Fleet.structures.level(index, str(DevConsole.my_id())) == Fleet.structures.OWNER:
					out[str(index)] = str(Fleet.structures.structures[index].name)
			for type: String in StructureCatalog.TYPES:
				out[type] = str(StructureCatalog.TYPES[type].name)
		"faction":
			for id: String in Story.FACTIONS:
				out[id] = str(Story.FACTIONS[id].name)
		"blueprint":
			out["all"] = "all"
			for id: String in Crafting.BLUEPRINTS:
				out[id] = str(Crafting.BLUEPRINTS[id].title)
		"class":
			for id: String in Abilities.CLASSES:
				out[id] = str(Abilities.CLASSES[id].title)
		"enemy":
			for id: String in Bestiary.KINDS:
				out[id] = str(Bestiary.KINDS[id].name)
		"rank":
			for id: String in Bestiary.RANKS:
				out[id] = id
		"vehicle":
			for id: String in VehicleCatalog.kinds():
				out[id] = str(VehicleCatalog.def(id).label)
		"switch":
			out = {"on": "on", "off": "off"}
		"settlement":
			for id: String in ["new", "staff", "days", "go"]:
				out[id] = id
		"pod":
			for id: String in ["up", "down", "skip"]:
				out[id] = id
		"time":
			for id: String in TIMES:
				out[id] = id
			out["off"] = "off"
		"weather":
			for id: String in WEATHERS:
				out[id] = id
			out["off"] = "off"
	return out


# --- running, on the server --------------------------------------------------------------------

func yes(text: String, client := {}) -> Dictionary:
	return {"ok": true, "text": text, "client": client}


func no(text: String) -> Dictionary:
	return {"ok": false, "text": text}


func run(player: Node3D, line: String) -> Dictionary:
	var words := line.split(" ", false)
	if words.is_empty():
		return no("Type help for a list.")
	var name_ := str(words[0]).to_lower()
	if not LIST.has(name_) or not has_method("_do_" + name_):
		var near := _matching(_names("command"), name_)
		return no("There is no command %s.%s" % [name_, " Did you mean %s?" % " or ".join(near.slice(0, 4)) if not near.is_empty() else " Type help for a list."])
	# A pod carries on by itself, so nobody may be taken out of it halfway.
	if name_ in ["tp", "jump", "rift", "home", "landing", "settlement"] and not _ride(player).is_empty():
		return no("You are in a pod. pod skip arrives at once.")
	return call("_do_" + name_, player, Array(words.slice(1)))


## Finds one name: {id} or {problem}.
func _pick(names: Dictionary, typed: String, what: String) -> Dictionary:
	var want := _plain(typed)
	if want.is_empty():
		return {"problem": "Which %s? Tab goes through the names." % what}
	for id: String in names:
		if _plain(id) == want:
			return {"id": id}
	for id: String in names:
		if _plain(str(names[id])) == want:
			return {"id": id}
	var fits := _matching(names, typed)
	if fits.size() == 1:
		return {"id": fits[0]}
	if fits.is_empty():
		return {"problem": "No %s is called %s." % [what, typed]}
	var shown := PackedStringArray()
	for id: String in fits.slice(0, 12):
		shown.append(id if _plain(str(names[id])) == _plain(id) else "%s (%s)" % [id, names[id]])
	return {"problem": "%d fit %s: %s%s" % [fits.size(), typed, ", ".join(shown), " and more" if fits.size() > 12 else ""]}


## Takes a whole number off the end of the words.
func _last_number(words: Array, otherwise: int) -> int:
	if not words.is_empty() and str(words[-1]).is_valid_int():
		return int(words.pop_back())
	return otherwise


func _number(words: Array) -> Variant:
	return int(words[0]) if words.size() == 1 and str(words[0]).is_valid_int() else null


func _switch(words: Array, now: bool) -> bool:
	return not now if words.is_empty() else str(words[0]).to_lower() in ["on", "1", "yes"]


func _do_find(_player: Node3D, words: Array) -> Dictionary:
	if words.is_empty():
		return no("find what?")
	var out := PackedStringArray()
	var want := _plain(" ".join(words))
	for kind: String in ["item", "place", "quest", "enemy", "vehicle", "blueprint", "class", "faction"]:
		var names := _names(kind)
		var hits := PackedStringArray()
		for id: String in names:
			if _plain(id).contains(want) or _plain(str(names[id])).contains(want):
				hits.append("%s (%s)" % [id, names[id]])
		if not hits.is_empty():
			out.append("%s: %s%s" % [kind, ", ".join(hits.slice(0, 15)), " and %d more" % (hits.size() - 15) if hits.size() > 15 else ""])
	return yes("\n".join(out)) if not out.is_empty() else no("Nothing is called that.")


func _do_players(_player: Node3D, _words: Array) -> Dictionary:
	var out := PackedStringArray()
	for one: Node3D in get_tree().get_nodes_in_group("player"):
		out.append("%s, level %d, %s%s" % [one.display_name, one.level, _place_name(one.global_position), ", admin" if DevConsole.is_admin(int(one.owner_peer_id)) else ""])
	return yes("\n".join(out))


func _do_building(player: Node3D, words: Array) -> Dictionary:
	var land: Node = Fleet.structures
	var cid := str(player.character_id)
	var what := str(words.pop_front()).to_lower() if not words.is_empty() else "list"
	var mine: Array[int] = land.owned_by(cid)
	match what:
		"menu":
			return yes("Opening the buildings menu.", {"open": "buildings"})
		"list":
			var out := PackedStringArray()
			for index in mine:
				var data: Dictionary = land.structures[index]
				out.append("%d  %s, %s on %s, %d pieces inside%s" % [index, data.name, land.spec(data).name, Galaxy.SITES[str(data.site)].name, land.pieces_in(index).size(), ", " + str(data.work.state).to_lower() if _is_machine(data) and not str(data.work.get("state", "")).is_empty() else ""])
			return yes("\n".join(out)) if not out.is_empty() else no("You have no buildings. building new cabin makes one.")
		"new":
			return _new_building(player, words)
	if not what in ["go", "finish", "clear"]:
		return no(help("building"))
	var whole := what == "clear" and words.size() > 1 and str(words[-1]).to_lower() == "all"
	if whole:
		words.pop_back()
	if what == "finish" and words.is_empty():
		return _finish_work(mine)
	var names := {}
	for index in mine:
		names[str(index)] = str(land.structures[index].name)
	var found := _pick(names, " ".join(words), "building of yours")
	if found.has("problem"):
		return no(found.problem)
	var one := int(found.id)
	var data: Dictionary = land.structures[one]
	match what:
		"go":
			_go(player, land.door_point(data), deg_to_rad(float(data.yaw)))
			return _arrived(player)
		"finish":
			return _finish_work([one] as Array[int])
	return _clear_building(player, one, whole)


func _new_building(player: Node3D, words: Array) -> Dictionary:
	var land: Node = Fleet.structures
	var types := {}
	for type: String in StructureCatalog.TYPES:
		types[type] = str(StructureCatalog.TYPES[type].name)
	var found := _pick(types, " ".join(words), "building")
	if found.has("problem"):
		return no(found.problem)
	var site := Galaxy.site_at(player.global_position)
	if site.is_empty() or player.global_position.y > 300.0:
		return no("Stand outside on a planet first.")
	var spot: Dictionary = land.find_spot(found.id, player.global_position)
	if spot.is_empty():
		return no("There is no free ground near here.")
	var index: int = land.raise(str(player.character_id), str(player.display_name), found.id, spot, 0)
	if index < 0:
		return no("All the land is taken.")
	_go(player, land.door_point(land.structures[index]), deg_to_rad(float(land.structures[index].yaw)))
	Persist.commit_related([str(player.character_id)], true)
	return yes("%s is ready, number %d. You stand at its door." % [types[found.id], index])


func _do_settlement(player: Node3D, words: Array) -> Dictionary:
	var land: Node = Fleet.structures
	var towns: Object = land.get("towns")
	if towns == null:
		return no("This version has no settlements yet.")
	var cid := str(player.character_id)
	var own := -1
	for index: int in towns.all():
		if str(land.structures[index].owner) == cid:
			own = index
	var what := str(words.pop_front()).to_lower() if not words.is_empty() else "list"
	match what:
		"list":
			var out := PackedStringArray()
			for index: int in towns.all():
				out.append(_town_line(index))
			return yes("\n".join(out) if not out.is_empty() else "Nobody has founded a settlement yet. settlement new founds yours here.")
		"new":
			if own >= 0:
				return no("You have founded %s already. settlement go %d takes you there, building clear %d all gives it up." % [land.structures[own].name, own, own])
			var label: String = land._clean(" ".join(words), 32)
			if not words.is_empty() and label.length() < 3:
				return no("A name has 3 to 32 letters.")
			var made := _new_building(player, ["settlement"])
			if not made.ok:
				return made
			for index: int in towns.all():
				if str(land.structures[index].owner) == cid:
					own = index
			if not label.is_empty():
				land.structures[own].name = label
			return _hire_all(own)
		"staff":
			return _hire_all(own) if own >= 0 else no("You have no settlement. settlement new founds one here.")
		"days":
			if own < 0:
				return no("You have no settlement. settlement new founds one here.")
			var days: Variant = _number(words)
			if days == null or days < 1 or days > 30:
				return no("settlement days 1 to 30")
			# Its own clocks go back, so that the time until now is that much longer.
			var town: Dictionary = land.structures[own].town
			for role: String in town.staff:
				town.staff[role].until = float(town.staff[role].until) - days * 86400.0
			town.sold_at = maxf(0.0, float(town.sold_at) - days * 86400.0)
			towns.turn(land.Clock.now())
			return _town_changed(own)
		"go":
			var index: Variant = _number(words) if not words.is_empty() else own
			if index == null or not index in towns.all():
				return no("settlement go NUMBER. settlement lists them.")
			var data: Dictionary = land.structures[index]
			var opening := _open(player, str(data.site), _do_settlement.bind(["go", str(index)]))
			if not opening.is_empty():
				return opening
			_go(player, land.door_point(data), deg_to_rad(float(data.yaw)))
			return _arrived(player)
	return no(help("settlement"))


## Everybody works there from now on, and the chest pays them for ten days.
func _hire_all(index: int) -> Dictionary:
	var land: Node = Fleet.structures
	var town: Dictionary = land.structures[index].town
	var rules: GDScript = land.towns.Towns
	town.money = rules.MONEY_ROOM
	for role: String in rules.STAFF:
		if not town.staff.has(role):
			rules.hire(town, role, land.Clock.now(), randi())
			land.towns.guards.erase("%d:%s" % [index, role])
	town.left = ""
	town.money = rules.wages(town) * 10
	return _town_changed(index)


func _town_changed(index: int) -> Dictionary:
	Fleet.structures.refresh()
	Fleet.structures.broadcast()
	Persist.mark_world_dirty()
	return yes(_town_line(index))


func _town_line(index: int) -> String:
	var data: Dictionary = Fleet.structures.structures[index]
	var due := 0
	for money: int in data.town.due.values():
		due += money
	return "%d  %s by %s, %s, %d members, %d people at work, chest %d, stall %d goods, sold for %d" % [index, data.name, data.owner_name, Galaxy.SITES[str(data.site)].name if Galaxy.SITES.has(str(data.site)) else str(data.site), data.town.members.size() + 1, data.town.staff.size(), int(data.town.money), data.town.goods.size(), due]


static func _is_machine(data: Dictionary) -> bool:
	return data.get("work") is Dictionary and data.work.has("at")


## Machines inside finish everything they were told to make. Generators are filled, and all that runs on their
## power works two days at once: machines that share power only move on together.
func _finish_work(list: Array[int]) -> Dictionary:
	var land: Node = Fleet.structures
	var jobs := 0
	var works := 0
	if list.any(func(index: int) -> bool: return _is_machine(land.structures[index])):
		works = _run_machines(land, str(land.structures[list[0]].owner))
	for index in list:
		var rooms: Node3D = land.inside_of(index)
		for station: Node in (rooms.stations if rooms != null else []):
			var now := Production.now()
			var before: int = station.queue.size()
			for job: Dictionary in station.queue:
				job["duration_sec"] = 0.1
				if float(job.get("completes_unix", 0.0)) > 0.0:
					job["completes_unix"] = now - 1.0
			Production._advance_station(station, now + 1.0)
			jobs += before - station.queue.size()
	if jobs + works == 0:
		return no("Nothing was waiting there.")
	return yes("%d jobs finished%s." % [jobs, ", and %d machines outside worked two days" % works if works > 0 else ""])


func _run_machines(land: Node, cid: String) -> int:
	var mine: Array = land.structures.values().filter(func(data: Dictionary) -> bool: return str(data.owner) == cid and _is_machine(data))
	for data: Dictionary in mine:
		if str(data.type) == "generator":
			data.work.fuel = land.works.Works.FUEL_ROOM
	land.works.turn(land.Clock.now())
	for data: Dictionary in mine:
		data.work.at = float(data.work.at) - 48.0 * 3600.0
	land.works.turn(land.Clock.now())
	return mine.size()


func _clear_building(player: Node3D, index: int, whole: bool) -> Dictionary:
	var land: Node = Fleet.structures
	var problem: String = land.pack_problem(index)
	if problem == "Somebody is still inside.":
		return no(problem)
	if not problem.is_empty() and not whole:
		return no("%s Or type building clear %d all: that removes everything inside for good." % [problem, index])
	if land.index_at(player.global_position) == index:
		land.leave(player, index)
	var spawner := get_tree().get_first_node_in_group("building_spawner")
	var pieces: Array = land.pieces_in(index)
	for piece: Node in pieces:
		piece.remove_from_group("building")
		if spawner != null:
			spawner.despawn_piece(piece)
		else:
			piece.queue_free()
	var title := str(land.structures[index].name)
	land.structures.erase(index)
	land.refresh()
	land.broadcast()
	Persist.commit_related([str(player.character_id)], true)
	return yes("%s is gone%s." % [title, ", with %d pieces" % pieces.size() if not pieces.is_empty() else ""])


func _do_state(player: Node3D, words: Array) -> Dictionary:
	if not words.is_empty():
		var found := _pick(_names("person"), " ".join(words), "person here")
		if found.has("problem"):
			return no(found.problem)
		for one: Node3D in get_tree().get_nodes_in_group("player"):
			if _plain(str(one.display_name)) == str(found.id):
				player = one
	return yes(facts(player))


## About one character, for "state" and for bug reports.
func facts(player: Node3D) -> String:
	var at := player.global_position
	var held: ItemDef = player._equipped_def()
	var out := PackedStringArray([
		"%s, level %d %s, %s, tp %.1f %.1f %.1f" % [player.display_name, player.level, player.class_id, _place_name(at), at.x, at.y, at.z],
		"Health %d of %d, shield %d of %d, flux %d of %d" % [player._health.current, player._health.max_health, player._kit.shield, player._kit.max_shield, player._kit.flux, player._kit.max_flux],
		"Speed %.1f, %s, stance %s, pace %s" % [player.velocity.length(), "on the ground" if player.is_on_floor() else "in the air", player._stance, player._gait],
		"In hand: %s%s" % [held.display_name if held != null else "nothing", ", %d loaded" % player.magazine if held != null and held.magazine_size > 0 else ""],
	])
	var body: Node = DevConsole.body_of(player)
	if body != null:
		var how := PackedStringArray()
		for id: String in ["STEADY", "TIRED", "WOUNDED", "LOADED"]:
			if body.get(id) != null and body.has(body.get(id)):
				how.append({"STEADY": "ready to fight", "TIRED": "tired", "WOUNDED": "wounded", "LOADED": "heavy bag"}[id])
		out.append("Stamina %.0f of %.0f%s, act %s" % [body.stamina, body.get("MAX_STAMINA"), ", " + ", ".join(how) if not how.is_empty() else "", body.get("act")])
	if is_instance_valid(player.riding):
		out.append("Riding: %s" % player.riding.kind)
	if not str(player.held_by).is_empty():
		out.append("Held by: %s" % player.held_by)
	var on := PackedStringArray()
	if DevConsole.is_god(int(player.owner_peer_id)):
		on.append("god")
	if DevConsole.is_tireless(int(player.owner_peer_id)):
		on.append("stamina")
	if player.dev_cheat:
		on.append("free")
	if Engine.time_scale != 1.0:
		on.append("slow %.2f" % Engine.time_scale)
	if not on.is_empty():
		out.append("Switched on: " + ", ".join(on))
	var state: Dictionary = Journal.state_of(str(player.character_id))
	if state.active.has(str(state.tracked)):
		out.append("Quest: " + _quest_line(state, str(state.tracked)))
	return "\n".join(out)


## As if the anomaly had just been calmed, but without its reward.
func _do_rift(player: Node3D, words: Array) -> Dictionary:
	var rifts: Node = Journal.get("rifts")
	if rifts == null:
		return no("This version has no rifts yet.")
	if words.size() == 1 and str(words[0]).to_lower() == "leave":
		if not rifts.up_here(player.global_position):
			return no("You are not in a rift.")
		rifts.leave(player)
		return _arrived(player)
	var depth := 0
	if not words.is_empty() and str(words[-1]).is_valid_int():
		depth = clampi(int(words.pop_back()), 0, 20)
	var have: Array = Journal.anomalies.SITES.keys()
	var site := Galaxy.site_at(player.global_position)
	if not words.is_empty():
		var found := _pick(_names("site"), " ".join(words), "site")
		if found.has("problem"):
			return no(found.problem)
		site = str(found.id)
	elif not site in have:
		site = str(have[0])
	if not site in have:
		return no("There are no rifts there. They open at: %s." % ", ".join(have))
	if rifts.up_here(player.global_position):
		return no("You are in a rift already. rift leave takes you out.")
	var slot: int = Journal.anomalies.slot_of(site)
	if int(Journal.anomalies.here.get(site, {}).get("slot", -1)) != slot:
		Journal.anomalies._open(site, slot)
	var spot: Dictionary = Journal.anomalies.here.get(site, {})
	if not spot.has("kind"):
		return no("No anomaly fits there right now. Try another site.")
	spot["done"] = true
	spot["calmed"] = true
	spot["depth"] = depth
	Journal.anomalies._share(site)
	# The one they left before is used again, so it has to go first when another depth is asked for.
	for run: Dictionary in rifts.runs.values():
		if str(run.site) == site and run.members.has(str(player.character_id)) and rifts.inside(run).is_empty() and (int(run.depth) != depth or bool(run.done)):
			var rooms: Node = run.rooms
			rifts._close(run)
			# The next one gets the same name, which both computers have to agree on.
			if rooms.get_parent() != null:
				rooms.get_parent().remove_child(rooms)
	_back[str(player.character_id)] = player.global_position
	var problem: String = rifts.enter(player, site)
	return no(problem) if not problem.is_empty() else yes("You are in a rift of %s, depth %d. rift leave takes you out." % [Galaxy.SITES[site].name, depth])


func _do_stamina(player: Node3D, words: Array) -> Dictionary:
	if DevConsole.body_of(player) == null:
		return no("Nobody gets tired in this version of the game yet.")
	var peer := int(player.owner_peer_id)
	DevConsole.set_tireless(peer, _switch(words, DevConsole.is_tireless(peer)))
	return yes("You never get tired now." if DevConsole.is_tireless(peer) else "You get tired again.")


func _do_slow(_player: Node3D, words: Array) -> Dictionary:
	var word := str(words[0]).to_lower() if words.size() == 1 else ("0.3" if words.is_empty() and Engine.time_scale == 1.0 else "off")
	if word != "off" and (not word.is_valid_float() or float(word) < 0.1 or float(word) > 1.0):
		return no("slow 0.1 to 1, or slow off")
	if word != "off" and multiplayer.get_peers().size() > 1:
		return no("Somebody else is playing here, and it would slow them down too.")
	DevConsole.set_pace(1.0 if word == "off" else float(word))
	return yes("Everything runs at %d percent." % roundi(Engine.time_scale * 100.0))


# --- things ------------------------------------------------------------------------------------

func _changed(player: Node3D) -> void:
	player._push_inventory()
	player._mark_persist_dirty()


func _do_give(player: Node3D, words: Array) -> Dictionary:
	var quality := 0
	var count := 1
	# "relic 2" and "2 relic" are both fine.
	for i in 2:
		if words.size() > 1:
			var at := Quality.NAMES.find(str(words[-1]).capitalize())
			if at >= 0:
				quality = at
				words.pop_back()
			else:
				count = _last_number(words, count)
	var found := _pick(_names("item"), " ".join(words), "item")
	if found.has("problem"):
		return no(found.problem)
	if count < 1 or count > MOST_ITEMS:
		return no("Between 1 and %d at a time." % MOST_ITEMS)
	var def: ItemDef = Items_.catalog().get_def(found.id)
	var gear := Quality.applies(def.id)
	var left := count
	while left > 0:
		var item: ItemInstance = Quality.make(def.id, quality, int(player.level)) if gear else Items_.catalog().make_instance(def.id, mini(left, def.max_stack))
		var size := item.quantity
		var rest: ItemInstance = player.inventory.add_or_stack(item)
		left -= size - (rest.quantity if rest != null else 0)
		if rest != null:
			break
	_changed(player)
	var got := "%s%s x%d" % [str(Quality.NAMES[quality]) + " " if gear and quality > 0 else "", def.display_name, count - left]
	if left > 0:
		return no("Your bag is full. You got %s of %d." % [got, count]) if left < count else no("There is no room in your bag for %s." % def.display_name)
	return yes("You got %s.%s" % [got, " Quality only works on weapons and armor." if quality > 0 and not gear else ""])


func _do_take(player: Node3D, words: Array) -> Dictionary:
	var count := _last_number(words, -1) if words.size() > 1 else -1
	var found := _pick(_names("item"), " ".join(words), "item")
	if found.has("problem"):
		return no(found.problem)
	var have: int = player.inventory.count_def(found.id)
	count = have if count < 0 else mini(count, have)
	if count < 1:
		return no("You have none of that.")
	player.inventory.consume_def(found.id, count)
	_changed(player)
	return yes("Took %d of %d." % [count, have])


func _do_credits(player: Node3D, words: Array) -> Dictionary:
	var now := int(Economy.credits_of(player.owner_peer_id))
	if words.is_empty():
		return yes("You have %d credits." % now)
	var fixed := str(words[0]).to_lower() == "set"
	if fixed:
		words.pop_front()
	var amount: Variant = _number(words)
	if amount == null:
		return no("credits 500, credits -200 or credits set 1000")
	var next := clampi(clampi(int(amount), -MOST_CREDITS, MOST_CREDITS) + (0 if fixed else now), 0, MOST_CREDITS)
	Economy.set_credits(player.owner_peer_id, next)
	player._push_credits()
	player._mark_persist_dirty()
	return yes("You have %d credits." % next)


func _do_ammo(player: Node3D, _words: Array) -> Dictionary:
	var def: ItemDef = player._equipped_def()
	if def == null or def.ammo_def.is_empty():
		return no("Hold a weapon that uses ammunition.")
	var ammo: ItemDef = Items_.catalog().get_def(def.ammo_def)
	player.magazine = def.magazine_size
	var full := false
	for i in 2:
		full = player.inventory.add_or_stack(Items_.catalog().make_instance(ammo.id, ammo.max_stack)) != null
	_changed(player)
	player._push_stats()
	return yes("%s is loaded. %s" % [def.display_name, "Your bag is full." if full else "%s x%d in your bag." % [ammo.display_name, ammo.max_stack * 2]])


func _do_free(player: Node3D, words: Array) -> Dictionary:
	player.set_free_build(_switch(words, player.dev_cheat))
	return yes("Free building and crafting is %s." % ("on" if player.dev_cheat else "off"))


# --- places ------------------------------------------------------------------------------------

func _place_name(at: Vector3) -> String:
	var site := Galaxy.site_at(at)
	if not site.is_empty():
		return str(Galaxy.SITES[site].name)
	var ship := Fleet.ship_at(at)
	return "aboard %s" % ship.name if not ship.is_empty() else "somewhere else"


func _do_where(player: Node3D, _words: Array) -> Dictionary:
	var at := player.global_position
	return yes("%s, tp %.1f %.1f %.1f" % [_place_name(at), at.x, at.y, at.z])


## Gets the player out of a seat, and there. With face, they stand beside that point and look at it.
func _go(player: Node3D, to: Vector3, yaw: float) -> void:
	var peer := int(player.owner_peer_id)
	_back[str(player.character_id)] = player.global_position
	Vehicles.server_leave(peer, true)
	var ship := Fleet.piloted_by(peer)
	if not ship.is_empty():
		Fleet._leave_seat(ship)
	Fleet.move_player(player, to, yaw)


## Free ground beside a point, or the surface of the water above it.
func _beside(player: Node3D, at: Vector3) -> Vector3:
	var top := Water.surface(get_tree(), at)
	if not is_nan(top) and top > at.y + 1.5:
		return Vector3(at.x, top - 1.0, at.z)
	var space := player.get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.4
	body.height = 1.7
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = body
	room.collision_mask = 1
	for reach: float in [2.2, 3.5, 5.0, 1.2, 0.0]:
		for i in 8:
			var spot := at + Vector3(sin(TAU * i / 8.0), 0, cos(TAU * i / 8.0)) * reach
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 1.6, spot + Vector3.DOWN * 6.0, 1))
			if hit.is_empty() or (hit.normal as Vector3).y < 0.7:
				continue
			spot = (hit.position as Vector3) + Vector3.UP * 0.12
			room.transform.origin = spot + Vector3.UP * 0.95
			# Not on the far side of a wall either.
			if space.intersect_shape(room, 1).is_empty() and (reach < 1.5 or space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.4, spot + Vector3.UP * 1.4, 1)).is_empty()):
				return spot
	return at + Vector3.UP * 0.3


func _go_beside(player: Node3D, at: Vector3) -> void:
	var to := _beside(player, at)
	_go(player, to, atan2(to.x - at.x, to.z - at.z))


## Places on worlds kilometres across: id -> [site, name, spot]. Empty in a version without such worlds.
func _far_places() -> Dictionary:
	var out := {}
	if ResourceLoader.exists(WIDE):
		var worlds: Dictionary = load(WIDE).get("WORLDS")
		for site: String in worlds:
			for place: Dictionary in worlds[site].places:
				out[str(place.id)] = [site, str(place.name), place.at]
	return out


## The camps this world really has: name -> node. Hand-made places give theirs short names, so the site goes in front.
func _camps() -> Dictionary:
	var out := {}
	for camp: Node3D in get_tree().get_nodes_in_group("encounter"):
		var label := str(camp.name).trim_prefix("Camp_")
		if label != str(camp.name):
			out[label if Story.CAMPS.has(label) else "camp_%s_%s" % [Galaxy.site_at(camp.global_position), label.to_snake_case()]] = camp
	return out


## Where a person, spot, camp or player is, or INF when it is not in this world.
func _where_is(id: String) -> Vector3:
	if Journal.spots.has(id) and is_instance_valid(Journal.spots[id]):
		return Journal.spots[id].global_position
	for npc: Node3D in get_tree().get_nodes_in_group("town_npc"):
		if str(npc.get("npc_id")) == id:
			return npc.global_position
	var far := _far_places()
	if far.has(id) and is_instance_valid(Fleet.world) and Fleet.world.sites.has(far[id][0]):
		var ground: Node3D = Fleet.world.sites[far[id][0]]
		return ground.global_position + Vector3(far[id][2].x, ground.height(far[id][2].x, far[id][2].y), far[id][2].y)
	var camps := _camps()
	if camps.has(id):
		return camps[id].global_position
	for one: Node3D in get_tree().get_nodes_in_group("player"):
		if _plain(str(one.display_name)) == id:
			return one.global_position
	return Vector3.INF


func _do_tp(player: Node3D, words: Array) -> Dictionary:
	if words.size() in [2, 3] and words.all(func(one: String) -> bool: return one.trim_suffix(",").is_valid_float()):
		var at := Vector3(float(words[0]), player.global_position.y, float(words[-1]))
		if words.size() == 3:
			at.y = float(words[1])
		if not at.is_finite() or at.length() > 100000.0:
			return no("That is outside the world.")
		_go(player, at, 0.0)
		return _arrived(player)
	var found := _pick(_names("place"), " ".join(words), "place")
	if found.has("problem"):
		return no(found.problem)
	var id := str(found.id)
	var cid := str(player.character_id)
	if id == "back":
		if not _back.has(cid):
			return no("You have not been anywhere yet.")
		_go(player, _back[cid], 0.0)
		return _arrived(player)
	if id == "quest":
		return _to_quest(player)
	if id == "ship":
		var ship := Fleet.ship_of(cid)
		if ship.is_empty():
			return no("You have no ship.")
		_go(player, player.global_position, 0.0)
		Fleet.board(player, ship)
		return _arrived(player)
	if id == "home":
		for site: String in Galaxy.SITES:
			var home: Dictionary = Fleet.homes.home_of(cid, site)
			if not home.is_empty():
				_go(player, Fleet.homes.inside_point(Fleet.homes.homes.find_key(home)), 0.0)
				return _arrived(player)
		return no("You have no home yet.")
	if Galaxy.SITES.has(id):
		if not is_instance_valid(Fleet.world):
			return no("This world has no other places.")
		var opening := _open(player, id, _do_tp.bind([id]))
		if not opening.is_empty():
			return opening
		var exit: Dictionary = Fleet.world.pad_exit(id, 0)
		_go(player, exit.position, float(exit.yaw))
		return _arrived(player)
	var to := _where_is(id)
	if not to.is_finite():
		return no("%s is not in this world right now." % id)
	_go_beside(player, to)
	return _arrived(player)


## Worlds beyond the map are only built when somebody goes there. Returns {} when a site can be entered now, or
## what to say while it opens. Then does `next` once it is ready.
func _open(player: Node3D, site: String, next: Callable, on_foot := true) -> Dictionary:
	var wilds: Node = Fleet.get("wilds")
	if wilds == null:
		return {}
	var cid := str(player.character_id)
	# Asked first: opening another world could close the one they wait for.
	if _going.has(cid) and not _is_ready(site, int(player.owner_peer_id) if on_foot else 1):
		return no("%s is still opening for you." % Galaxy.SITES[_going[cid]].name)
	if not wilds.open(site):
		return no("Every place for a new world is in use by somebody else.")
	if _is_ready(site, int(player.owner_peer_id) if on_foot else 1):
		return {}
	_going[cid] = site
	_wait_for(player, cid, site, next, on_foot)
	return yes("%s is opening. You go on as soon as it is ready." % Galaxy.SITES[site].name)


## Here, and on the player's own computer, which builds it too.
func _is_ready(site: String, peer_id: int) -> bool:
	var wilds: Node = Fleet.get("wilds")
	if wilds != null and wilds.has_method("has_built"):
		return wilds.is_ready(site) and wilds.has_built(peer_id, site)
	var ground: Variant = Fleet.world.sites.get(site)
	return ground == null or ground.get("built") != false


func _wait_for(player: Node3D, cid: String, site: String, next: Callable, on_foot: bool) -> void:
	var end := Time.get_ticks_msec() + 90000
	var peer := int(player.owner_peer_id) if on_foot else 1
	var asked := false
	while is_instance_valid(player) and is_instance_valid(Fleet.world) and not _is_ready(site, peer) and Time.get_ticks_msec() < end:
		if not asked and _is_ready(site, 1):
			asked = true
			DevConsole.build_world.rpc_id(peer, site)
		await get_tree().create_timer(0.25, true, false, true).timeout
	_going.erase(cid)
	if not is_instance_valid(player) or not is_instance_valid(Fleet.world):
		return
	if not _is_ready(site, peer):
		DevConsole.tell(player, "%s did not open in time." % Galaxy.SITES[site].name, false)
		return
	var out: Dictionary = next.call(player)
	DevConsole.tell(player, str(out.get("text", "")), bool(out.get("ok", false)))


func _arrived(player: Node3D) -> Dictionary:
	var at := player.global_position
	return yes("You are at %.0f %.0f %.0f, %s. tp back returns you." % [at.x, at.y, at.z, _place_name(at)])


func _to_quest(player: Node3D) -> Dictionary:
	var state: Dictionary = Journal.state_of(str(player.character_id))
	var qid := str(state.tracked)
	if not state.active.has(qid):
		return no("No quest is tracked. quest track NAME picks one.")
	var def: Dictionary = Journal.quest_def(state, qid)
	var stage: Dictionary = Journal.current_stage(state, qid)
	var wants := []
	if stage.is_empty():
		wants.append(str(def.get("finish", "")))
	else:
		for i in (stage.do as Array).size():
			var do: Dictionary = stage.do[i]
			if int(state.active[qid].have[i]) < int(do.need):
				wants.append_array([str(do.get("to", "")), str(do.get("spot", "")), str(do.target), str(do.get("site", ""))])
	for want: String in wants:
		if want == "board":
			for id: String in Story.spots_of("board"):
				if str(Story.SPOTS[id].site) == Galaxy.site_at(player.global_position):
					want = id
		if want.is_empty() or want.begins_with("*"):
			continue
		if Galaxy.SITES.has(want) or _where_is(want).is_finite():
			return _do_tp(player, [want])
	return no("This step has no fixed place: %s" % str(stage.get("text", "")))


func _do_ship(player: Node3D, words: Array) -> Dictionary:
	var data := Fleet.ship_of(str(player.character_id))
	if data.is_empty():
		return no("You have no ship.")
	if words.is_empty():
		return yes("%s, %s, fuel %d, hull %d of %d" % [data.name, str(Galaxy.SITES[data.site].name) if Galaxy.SITES.has(data.site) else "in space, " + str(data.system), int(data.fuel), int(data.hp), int(Fleet.max_hp(data))])
	var found := _pick(_names("site"), " ".join(words), "site")
	if found.has("problem"):
		return no(found.problem)
	var site := str(found.id)
	var opening := _open(player, site, _do_ship.bind([site]), false)
	if not opening.is_empty():
		return opening
	var pad := Fleet._free_pad(site, int(data.slot))
	if pad < 0:
		return no("Every pad there is taken.")
	if int(data.pilot) > 0:
		Fleet._leave_seat(data)
	data.merge({"site": site, "last_site": site, "system": str(Galaxy.SITES[site].system), "pad": pad, "mode": Fleet.DOCKED, "timer": 0.0, "target": "", "course": "", "speed": 0.0, "throttle": 0.0}, true)
	Persist.mark_world_dirty()
	Fleet._broadcast()
	return yes("%s is docked at %s." % [data.name, Galaxy.SITES[site].name])


## A system by name, or by its number on the list.
func _system(words: Array) -> Dictionary:
	var order: Array = Galaxy.SYSTEM_ORDER
	if words.size() == 1 and str(words[0]).is_valid_int():
		var number := int(words[0])
		if number < 1 or number > order.size():
			return {"problem": "The systems go from 1 to %d." % order.size()}
		return {"id": order[number - 1]}
	return _pick(_names("system"), " ".join(words), "star system")


func _do_systems(player: Node3D, words: Array) -> Dictionary:
	var out := PackedStringArray()
	if words.is_empty():
		var data: Dictionary = Fleet.ship_of(str(player.character_id))
		var here := str(data.system) if not data.is_empty() else Galaxy.HOME_SYSTEM
		for i in Galaxy.SYSTEM_ORDER.size():
			var id := str(Galaxy.SYSTEM_ORDER[i])
			var worlds: int = Galaxy.SYSTEMS[id].bodies.values().filter(func(body: Dictionary) -> bool: return not str(body.get("site", "")).is_empty()).size()
			out.append("%d  %s, %s, %d to land on, %s" % [i + 1, Galaxy.SYSTEMS[id].name, str(Galaxy.SYSTEMS[id].danger).to_lower(), worlds, "your ship is here" if id == here else "%.1f light years" % Galaxy.distance_ly(here, id)])
		out.append("jump 2 takes your ship there. systems 2 shows its worlds.")
		return yes("\n".join(out))
	var found := _system(words)
	if found.has("problem"):
		return no(found.problem)
	for body: Dictionary in Galaxy.SYSTEMS[found.id].bodies.values():
		out.append("%s, %s%s" % [body.name, body.kind, ": tp %s or ship %s" % [body.site, body.site] if not str(body.get("site", "")).is_empty() else ""])
	return yes("%s\n%s" % [Galaxy.SYSTEMS[found.id].name, "\n".join(out)])


func _do_jump(player: Node3D, words: Array) -> Dictionary:
	if words.is_empty():
		return _do_systems(player, [])
	var data := Fleet.ship_of(str(player.character_id))
	if data.is_empty():
		return no("You have no ship.")
	var found := _system(words)
	if found.has("problem"):
		return no(found.problem)
	if Galaxy.ship_slot_at(player.global_position) != int(data.slot):
		_back[str(player.character_id)] = player.global_position
		Vehicles.server_leave(int(player.owner_peer_id), true)
		Fleet.board(player, data)
	data.merge({"site": "", "system": str(found.id), "pos": Galaxy.arrival_point(str(found.id), int(data.slot)), "rot": Quaternion.IDENTITY,
		"mode": Fleet.FLYING, "timer": 0.0, "target": "", "course": "", "speed": 0.0, "throttle": 0.0}, true)
	Persist.mark_world_dirty()
	Fleet._broadcast()
	return yes("%s is in %s. Take the pilot's seat to fly on." % [data.name, Galaxy.SYSTEMS[found.id].name])


func _do_fuel(player: Node3D, _words: Array) -> Dictionary:
	var data := Fleet.ship_of(str(player.character_id))
	if data.is_empty():
		return no("You have no ship.")
	data.fuel = Galaxy.MAX_FUEL
	data.hp = Fleet.max_hp(data)
	data.shield = Fleet.max_shield(data)
	Persist.mark_world_dirty()
	Fleet._broadcast()
	return yes("%s is fuelled and repaired." % data.name)


# --- home worlds and pods ---------------------------------------------------------------------

func _do_home(player: Node3D, words: Array) -> Dictionary:
	if not ResourceLoader.exists(HOMES):
		return no("This version has no home worlds for classes yet.")
	var class_id := str(player.class_id)
	if not words.is_empty():
		var found := _pick(_names("class"), " ".join(words), "class")
		if found.has("problem"):
			return no(found.problem)
		class_id = str(found.id)
	var home: Dictionary = load(HOMES).home(class_id)
	if home.is_empty():
		return no("The %s has no home world yet. These do: %s." % [Abilities.CLASSES[class_id].title, ", ".join(load(HOMES).HOMES.keys().filter(func(id: String) -> bool: return not load(HOMES).home(id).is_empty()))])
	if class_id != str(player.class_id):
		_do_class(player, [class_id])
	# Every mission of the class goes back to its start, and the first one begins again.
	var cid := str(player.character_id)
	var state: Dictionary = Journal.state_of(cid)
	var first := ""
	for qid: String in Story.QUESTS:
		var def: Dictionary = Story.QUESTS[qid]
		if str(def.get("class", "")) != class_id:
			continue
		_forget_steps(state, def, 0)
		state.active.erase(qid)
		state.done.erase(qid)
		if bool(def.get("first", false)):
			first = qid
	if not first.is_empty():
		if state.has("path"):
			state.path = class_id
		Journal._start(cid, first)
		state.tracked = first
	Journal._touch(cid)
	var site := str(home.site)
	var ship := _do_ship(player, [site]) if not Fleet.ship_of(cid).is_empty() else yes("")
	var there := _do_tp(player, [site])
	if not there.ok:
		return there
	return yes("%s\n%s%s" % [there.text, _quest_line(state, first) if not first.is_empty() else "No first mission is written yet.", "" if ship.ok else "\n" + str(ship.text)])


func _do_landing(player: Node3D, words: Array) -> Dictionary:
	if not ResourceLoader.exists(LANDING):
		return no("This version has no landing sites to choose from yet.")
	var number := int(words.pop_back()) if not words.is_empty() and str(words[-1]).is_valid_int() else 0
	var site := Galaxy.site_at(player.global_position)
	if not words.is_empty():
		var found := _pick(_names("site"), " ".join(words), "world")
		if found.has("problem"):
			return no(found.problem)
		site = str(found.id)
	if not Galaxy.SITES.has(site) or not Galaxy.is_wild(site):
		return no("Only uncharted worlds have landing sites to choose from. Try landing halcyon_w0.")
	var all: Array = load(LANDING).of(site)
	if number == 0:
		var out := PackedStringArray(["%s:" % Galaxy.SITES[site].name])
		for i in all.size():
			out.append("%d  %s, %s" % [i + 1, all[i].name, all[i].ground])
		out.append("landing %s 2 takes you to the second." % site)
		return yes("\n".join(out))
	if number < 1 or number > all.size():
		return no("%s has landing sites 1 to %d." % [Galaxy.SITES[site].name, all.size()])
	var opening := _open(player, site, _do_landing.bind([site, str(number)]))
	if not opening.is_empty():
		return opening
	_go_beside(player, (Galaxy.SITES[site].at as Vector3) + (all[number - 1].at as Vector3))
	return yes("%s: %s" % [all[number - 1].name, _arrived(player).text])


## The pod ride somebody is on, or {}.
func _ride(player: Node3D) -> Dictionary:
	var pods: Node = Fleet.get("pods")
	return pods.ride_of(int(player.owner_peer_id)) if pods != null and pods.has_method("ride_of") else {}


func _do_pod(player: Node3D, words: Array) -> Dictionary:
	var pods: Node = Fleet.get("pods")
	if pods == null or not pods.has_method("ride_of"):
		return no("This version has no pods yet.")
	var ship := Fleet.ship_of(str(player.character_id))
	if ship.is_empty():
		return no("You have no ship.")
	var ride := _ride(player)
	var aboard := Galaxy.ship_slot_at(player.global_position) == int(ship.slot)
	var what := str(words[0]).to_lower() if not words.is_empty() else "skip" if not ride.is_empty() else "down" if aboard else "up"
	if what == "skip":
		if ride.is_empty():
			return no("You are not in a pod.")
		if not pods._can_end(ride):
			return no("The place below is still being made ready. Try again in a moment.")
		pods._arrive(ride)
		pods._tell_all()
		return _arrived(player)
	if not ride.is_empty():
		return no("You are in a pod already. pod skip arrives at once.")
	match what:
		"up":
			if aboard:
				return no("You are aboard already. pod down takes you to the ground.")
			var site := Galaxy.site_at(player.global_position)
			var near: Node3D
			for one: Node3D in pods.stations():
				if one.get("rider") == null and Galaxy.site_at(one.global_position) == site and (near == null or one.global_position.distance_to(player.global_position) < near.global_position.distance_to(player.global_position)):
					near = one
			if near == null:
				return no("There is no pod station here. tp ship takes you aboard.")
			_go(player, near.exit_of(0), near.yaw())
			return yes("You are on your way up.") if pods.ride_up(player, ship) else no("The pod did not take you.")
		"down":
			if words.size() > 1:
				var moved := _do_ship(player, words.slice(1))
				if not moved.ok:
					return moved
			if str(ship.mode) != "orbit":
				return no("Your ship is not in orbit. pod down cinder takes it there first.")
			_go(player, player.global_position, 0.0)
			return yes("You are on your way down to %s." % Galaxy.SITES[str(ship.site)].name) if pods.ride_down(player, ship) else no("The pod did not take you.")
	return no(help("pod"))


# --- quests ------------------------------------------------------------------------------------

func _do_quest(player: Node3D, words: Array) -> Dictionary:
	var what := str(words.pop_front()).to_lower() if not words.is_empty() else "list"
	var cid := str(player.character_id)
	var state: Dictionary = Journal.state_of(cid)
	if what == "list":
		return _quest_list(state, _plain(" ".join(words)))
	if not what in ["start", "step", "next", "finish", "reset", "track"]:
		return no(help("quest"))
	var names := _names("quest")
	for id: String in state.contracts:
		names[id] = str(state.contracts[id].title)
	var number := _last_number(words, 0) if what == "step" else 0
	var option := ""
	if what == "finish" and words.size() > 0:
		# The last word may be the choice a quest ends with.
		for id: String in names:
			for entry: Dictionary in Journal.quest_def(state, id).get("options", []):
				if str(entry.id) == str(words[-1]).to_lower() and _pick(names, " ".join(words), "quest").has("problem"):
					option = str(entry.id)
		if not option.is_empty():
			words.pop_back()
	var found := _pick(names, " ".join(words), "quest") if not words.is_empty() or what in ["start", "reset", "track"] else {"id": str(state.tracked)}
	if found.has("problem"):
		return no(found.problem)
	var qid := str(found.id)
	var def: Dictionary = Journal.quest_def(state, qid)
	if def.is_empty():
		return no("No quest is tracked, so say which one.")
	match what:
		"start":
			if state.active.has(qid):
				return no("%s is already running. quest step %s 1 starts it over." % [def.title, qid])
			state.done.erase(qid)
			Journal._start(cid, qid)
		"track":
			if not state.active.has(qid):
				return no("You do not have that quest. quest start %s begins it." % qid)
			state.tracked = qid
		"reset":
			_forget_steps(state, def, 0)
			state.active.erase(qid)
			state.done.erase(qid)
			if str(state.tracked) == qid:
				state.tracked = Journal._next_to_track(state)
			Journal._touch(cid)
			return yes("%s is as if you never had it." % def.title)
		"step":
			if number < 1 or number > (def.stages as Array).size() + 1:
				return no("%s has steps 1 to %d. %d is the report at the end." % [def.title, def.stages.size(), def.stages.size() + 1])
			state.done.erase(qid)
			_forget_steps(state, def, number - 1)
			Journal._enter_stage(cid, qid, number - 1)
			state.tracked = qid
			if number > def.stages.size():
				Journal._settle(cid, qid)
		"next":
			if not state.active.has(qid):
				return no("You do not have that quest. quest start %s begins it." % qid)
			if Journal.ready_to_finish(state, qid):
				return no("Only the report is left. quest finish does that.")
			_complete_step(player, state, qid)
		"finish":
			var options := PackedStringArray()
			for entry: Dictionary in def.get("options", []):
				options.append(str(entry.id))
			if state.done.has(qid):
				return no("%s is already done. quest reset %s takes it back." % [def.title, qid])
			if not options.is_empty() and not option in options:
				return no("%s ends with a choice. Add one: quest finish %s %s" % [def.title, qid, " or ".join(options)])
			if not state.active.has(qid):
				state.active[qid] = {"stage": 0, "have": []}
			Journal._finish(cid, qid, option)
	Journal._touch(cid)
	return yes(_quest_line(state, qid))


func _complete_step(player: Node3D, state: Dictionary, qid: String) -> void:
	var cid := str(player.character_id)
	var at := int(state.active[qid].stage)
	var here := func() -> bool: return state.active.has(qid) and int(state.active[qid].stage) == at
	# Real places and puzzles count for the world too, such as doors that open.
	for do: Dictionary in Journal.quest_def(state, qid).stages[at].do:
		var target := str(do.target)
		if here.call() and str(do.type) in ["visit", "use"] and Story.SPOTS.has(target):
			Journal._find(player, target)
		elif here.call() and str(do.type) == "solve" and Story.PUZZLES.has(target):
			Journal._solve(player, target)
	if here.call():
		var stage: Dictionary = Journal.quest_def(state, qid).stages[at]
		for i in (stage.do as Array).size():
			state.active[qid].have[i] = int(stage.do[i].need)
		Journal._settle(cid, qid)


## What was found or visited for these steps has to be found again.
func _forget_steps(state: Dictionary, def: Dictionary, from: int) -> void:
	for i in range(from, (def.stages as Array).size()):
		for do: Dictionary in def.stages[i].do:
			var target := str(do.target)
			match str(do.type):
				"visit", "use", "solve":
					for id: String in (state.found as Dictionary).keys():
						if id == target or (target.begins_with("*") and Story.SPOTS.has(id) and str(Story.SPOTS[id].kind) == target.substr(1)):
							state.found.erase(id)
				"land":
					state.sites.erase(target)
				"warp":
					state.systems.erase(target)


func _quest_line(state: Dictionary, qid: String) -> String:
	var def: Dictionary = Journal.quest_def(state, qid)
	if state.done.has(qid) or def.is_empty():
		return "%s: done" % str(def.get("title", qid))
	if not state.active.has(qid):
		return "%s (%s): not started" % [def.title, qid]
	var at := int(state.active[qid].stage)
	var size: int = def.stages.size()
	if at >= size:
		return "%s (%s): report to %s" % [def.title, qid, Journal.who_name(str(def.get("finish", "")))]
	return "%s (%s): step %d of %d, %s" % [def.title, qid, at + 1, size, str(def.stages[at].get("text", ""))]


func _quest_list(state: Dictionary, want: String) -> Dictionary:
	var active := PackedStringArray()
	var rest := PackedStringArray()
	for qid: String in state.active:
		if want.is_empty() or _plain(_quest_line(state, qid)).contains(want):
			active.append(("* " if qid == str(state.tracked) else "  ") + _quest_line(state, qid))
	for qid: String in Story.QUESTS:
		if not state.active.has(qid) and (want.is_empty() or _plain(qid + str(Story.QUESTS[qid].title)).contains(want)):
			rest.append("%s%s" % [qid, " (done)" if state.done.has(qid) else ""])
	return yes("\n".join(active) + ("\nOthers: " + ", ".join(rest) if not rest.is_empty() else ""))


func _do_rep(player: Node3D, words: Array) -> Dictionary:
	if words.size() < 2 or not str(words[-1]).is_valid_int():
		return no("rep %s 100" % "|".join(Story.FACTIONS.keys()))
	var amount := clampi(int(words.pop_back()), -1000000, 1000000)
	var found := _pick(_names("faction"), " ".join(words), "faction")
	if found.has("problem"):
		return no(found.problem)
	var cid := str(player.character_id)
	Journal.add_rep(cid, found.id, amount)
	return yes("%s: %d" % [Story.FACTIONS[found.id].name, int(Journal.state_of(cid).rep[found.id])])


func _do_blueprint(player: Node3D, words: Array) -> Dictionary:
	var found := _pick(_names("blueprint"), " ".join(words), "blueprint")
	if found.has("problem"):
		return no(found.problem)
	var list: Array = Crafting.BLUEPRINTS.keys() if found.id == "all" else [found.id]
	for id: String in list:
		Journal.teach(str(player.character_id), id)
	return yes("You know %s." % ("all %d blueprints" % list.size() if found.id == "all" else str(Crafting.BLUEPRINTS[found.id].title)))


func _do_fabrication(player: Node3D, words: Array) -> Dictionary:
	var rank: Variant = _number(words)
	if rank == null or rank < 1 or rank > Crafting.RANK_XP.size():
		return no("fabrication 1 to %d" % Crafting.RANK_XP.size())
	var cid := str(player.character_id)
	Journal.state_of(cid).craft_xp = int(Crafting.RANK_XP[rank - 1])
	Journal._touch(cid)
	return yes("Crafting rank %d, %s." % [rank, Crafting.RANK_NAMES[rank - 1]])


# --- the character -----------------------------------------------------------------------------

func _do_level(player: Node3D, words: Array) -> Dictionary:
	var level: Variant = _number(words)
	if level == null or level < 1 or level > GameData.MAX_LEVEL:
		return no("level 1 to %d" % GameData.MAX_LEVEL)
	var step: int = level - int(player.level)
	player.level = level
	player.strength += step
	player.endurance += step
	player.xp = GameData.xp_to_reach(level)
	var health: Health = player._health
	health.max_health = 100.0 + float(player.endurance) * 10.0 + float(player._kit.hp_bonus)
	health.current = health.max_health
	var more := ""
	if Talents.spent(player.skill_ranks) > int(player.level) - 1 + int(player._kit.bonus_points):
		player.skill_ranks.clear()
		more = " You had spent more talent points than that, so they are all free again."
	player._kit._ranks_changed()
	return yes("You are level %d.%s" % [level, more])


func _do_xp(player: Node3D, words: Array) -> Dictionary:
	var amount: Variant = _number(words)
	if amount == null or amount < 1 or amount > 10000000:
		return no("xp 500")
	player.server_add_xp(amount)
	return yes("Level %d, %d XP." % [player.level, player.xp])


func _do_class(player: Node3D, words: Array) -> Dictionary:
	var found := _pick(_names("class"), " ".join(words), "class")
	if found.has("problem"):
		return no(found.problem)
	player.class_id = found.id
	player._kit.class_changed()
	player._kit._ranks_changed()
	return yes("You are a %s." % Abilities.CLASSES[found.id].title)


func _do_talents(player: Node3D, words: Array) -> Dictionary:
	if not words.is_empty() and str(words[0]).to_lower() == "reset":
		player.skill_ranks.clear()
	else:
		var count: Variant = 1 if words.is_empty() else _number(words)
		if count == null or count < 1 or count > 200:
			return no("talents 5, or talents reset")
		player._kit.bonus_points += count
	player._kit._ranks_changed()
	return yes("You have %d free talent points." % player._kit.free_talent_points())


func _do_mastery(player: Node3D, words: Array) -> Dictionary:
	var rank: Variant = _number(words)
	if rank == null or rank < 0 or rank > 12:
		return no("mastery 0 to 12")
	player._kit.mastery[str(player.class_id)] = Talents.mastery_xp(rank)
	player._kit._ranks_changed()
	return yes("%s mastery %d." % [Abilities.CLASSES[str(player.class_id)].title, rank])


## Straight to a deposit with everything that belongs over it.
func _do_prospect(player: Node3D, words: Array) -> Dictionary:
	if words.is_empty():
		return no(help("prospect"))
	if str(words[0]).to_lower() == "rank":
		words.pop_front()
		var rank: Variant = _number(words)
		if rank == null or rank < 1 or rank > Professions.STEPS.size():
			return no("prospect rank 1 to %d" % Professions.STEPS.size())
		var cid := str(player.character_id)
		Journal.state_of(cid).mastery[Professions.PROSPECTING] = int(Professions.STEPS[int(rank) - 1])
		Journal._touch(cid)
		return yes("Prospecting rank %d." % int(rank))
	var site := Galaxy.site_at(player.global_position)
	if site.is_empty() or Strata.materials(site).is_empty():
		return no("Go to a world with open ground first, for example: tp industria")
	var names := {}
	for material: String in Strata.materials(site):
		names[material] = Story.item_name(material)
	var found := _pick(names, " ".join(words), "material of this world")
	if found.has("problem"):
		return no(found.problem)
	var type := Strata.machine_for(found.id)
	var spots := Strata.deposits(site, found.id).duplicate()
	spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.power > b.power)
	for spot: Dictionary in spots:
		var ground := _ground_over(type, site, spot.at)
		if not ground.is_finite():
			continue
		_go(player, ground + Vector3.UP * 0.3, 0.0)
		var short := false
		for item: Array in [[StructureCatalog.DEED + type, 1], [StructureCatalog.DEED + "generator", 1], [StructureCatalog.DEED + "refinery", 1], ["refined_fuel", 40]]:
			short = player.inventory.add_or_stack(Items_.catalog().make_instance(item[0], item[1])) != null or short
		_changed(player)
		return yes("The best %s here, %d%% rich. You got 40 fuel and three deeds: %s, generator and refinery.%s" % [names[found.id].to_lower(), roundi(float(spot.power) * 100.0), str(StructureCatalog.TYPES[type].name).to_lower(), " Your bag was too full for all of it." if short else ""])
	return no("There is no deposit of that here with room for a machine.")


## Where a machine fits over a point of a world, or Vector3.INF.
func _ground_over(type: String, site: String, flat: Vector2) -> Vector3:
	var middle: Vector3 = Galaxy.SITES[site].at
	var space: PhysicsDirectSpaceState3D = Fleet.world.get_world_3d().direct_space_state
	for ring in 7:
		for i in maxi(1, ring * 6):
			var at := flat + Vector2.from_angle(i * TAU / maxi(1, ring * 6)) * ring * 2.0
			var from := middle + Vector3(at.x, 250.0, at.y)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 500, 0), 1))
			for yaw: int in [0, 90, 180, 270]:
				if not hit.is_empty() and str(Fleet.structures.survey(type, hit.position, yaw).problem).is_empty():
					return hit.position
	return Vector3.INF


func _do_heal(player: Node3D, _words: Array) -> Dictionary:
	if not player.is_alive():
		return no("You will be back on your feet in a moment.")
	player._health.current = player._health.max_health
	player._kit.shield = player._kit.max_shield
	player._kit.flux = player._kit.max_flux
	player._kit._push_state(true)
	player._push_stats()
	return yes("Health %d, shield %d, flux %d." % [player._health.current, player._kit.shield, player._kit.flux])


func _do_god(player: Node3D, words: Array) -> Dictionary:
	var peer := int(player.owner_peer_id)
	DevConsole.set_god(peer, _switch(words, DevConsole.is_god(peer)))
	return yes("Nothing hurts you now, until you leave the game." if DevConsole.is_god(peer) else "Things hurt you again.")


# --- enemies and vehicles ----------------------------------------------------------------------

func _ahead(player: Node3D, metres: float, aside := 0.0) -> Vector3:
	var way := Vector3.FORWARD.rotated(Vector3.UP, float(player._yaw))
	var from := player.global_position + Vector3.UP * 1.2
	var space := player.get_world_3d().direct_space_state
	var to := from + way * metres + way.cross(Vector3.UP) * aside
	# Stops at a wall instead of behind it.
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
	if not wall.is_empty():
		to = from + (to - from) * maxf(0.0, (from.distance_to(wall.position) - 1.2) / from.distance_to(to))
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(to + Vector3.UP * 1.0, to + Vector3.DOWN * 25.0, 1))
	return (hit.position as Vector3) + Vector3.UP * 0.1 if not hit.is_empty() else to


func _do_spawn(player: Node3D, words: Array) -> Dictionary:
	if not is_instance_valid(DevConsole.foes):
		return no("Enemies cannot be made in this world.")
	var numbers: Array[int] = []
	while not words.is_empty() and str(words[-1]).is_valid_int():
		numbers.push_front(int(words.pop_back()))
	var rank := "normal"
	if words.size() > 1 and Bestiary.RANKS.has(str(words[-1]).to_lower()):
		rank = str(words.pop_back()).to_lower()
	var found := _pick(_names("enemy"), " ".join(words), "enemy")
	if found.has("problem"):
		return no(found.problem)
	var level := clampi(numbers[0] if numbers.size() > 0 else int(player.level), 1, 60)
	var count := clampi(numbers[1] if numbers.size() > 1 else 1, 1, 10)
	if DevConsole.foes.alive() + count > DevConsole.foes.LIMIT:
		return no("There are %d already. despawn takes them away." % DevConsole.foes.alive())
	for i in count:
		DevConsole.foes.spawn_at(found.id, rank, level, _ahead(player, 9.0, (i - (count - 1) * 0.5) * 2.5))
	return yes("%d %s, %s, level %d." % [count, Bestiary.KINDS[found.id].name, rank, level])


func _do_kill(player: Node3D, words: Array) -> Dictionary:
	var reach := clampf(float(words[0]) if not words.is_empty() and str(words[0]).is_valid_float() else 40.0, 1.0, 200.0)
	var count := 0
	for enemy: Node3D in get_tree().get_nodes_in_group("enemy"):
		if enemy.global_position.distance_to(player.global_position) <= reach and enemy.health.alive:
			enemy.server_receive_damage(10000000.0, int(player.owner_peer_id))
			count += 1
	return yes("%d defeated within %d metres." % [count, reach])


func _do_vehicle(player: Node3D, words: Array) -> Dictionary:
	var found := _pick(_names("vehicle"), " ".join(words), "vehicle")
	if found.has("problem"):
		return no(found.problem)
	var def := VehicleCatalog.def(found.id)
	if player.global_position.y > 300.0:
		return no("Go outside first: it would not fit in here.")
	var wet := str(def.domain) == VehicleCatalog.WATER
	var yaw := float(player._yaw)
	var reach := maxf(7.0, float(def.length) + 3.0)
	var dry := 0
	# Straight ahead, or else a little to the side of what stands there.
	for aside: float in [0.0, 7.0, -7.0, 14.0, -14.0]:
		var at := _ahead(player, reach, aside)
		if wet:
			var top := Water.surface(get_tree(), at)
			if is_nan(top) or top - at.y < 1.0:
				dry += 1
				continue
			at.y = top
		else:
			at = Vehicles.open_spot(found.id, at, yaw)
		if not _room_for(float(def.length), at):
			continue
		if Vehicles.spawn_vehicle(found.id, at, yaw, PAD) == null:
			return no("There are too many vehicles. despawn takes away those made here.")
		return yes("%s, ready to go." % def.label)
	return no("Stand at the shore and look at the water." if dry == 5 else "There is not enough room in front of you.")


## Nothing may land on somebody or on another vehicle and press them into the ground.
func _room_for(length: float, at: Vector3) -> bool:
	var vehicles: Array = Vehicles.all()
	for other: Node3D in get_tree().get_nodes_in_group("player") + vehicles:
		var need := length * 0.5 + (float(other.def.length) * 0.5 if other in vehicles else 1.0)
		if absf(other.global_position.y - at.y) < 5.0 and Vector2(other.global_position.x - at.x, other.global_position.z - at.z).length() < need:
			return false
	return true


func _do_despawn(_player: Node3D, _words: Array) -> Dictionary:
	var foes: int = DevConsole.foes.clear_all() if is_instance_valid(DevConsole.foes) else 0
	var count := 0
	for vehicle: Node3D in Vehicles.all():
		if str(vehicle.pad_key) == PAD and not vehicle.is_queued_for_deletion() and Vehicles.remove_vehicle(vehicle):
			count += 1
	return yes("Took away %d enemies and %d vehicles." % [foes, count])


# --- sky ---------------------------------------------------------------------------------------

func _do_time(_player: Node3D, words: Array) -> Dictionary:
	if words.is_empty():
		return yes("It is %s%s." % [_clock(Day.hour()), ", and stands still until time off" if DevConsole.sky.hour >= 0.0 else ""])
	var word := str(words[0]).to_lower() if words.size() == 1 else ""
	var hour := -1.0
	if TIMES.has(word):
		hour = float(TIMES[word])
	elif word.replace(":", ".").is_valid_float():
		hour = float(word.get_slice(":", 0)) + (float(word.get_slice(":", 1)) / 60.0 if word.contains(":") else 0.0)
		if hour < 0.0 or hour > 24.0:
			return no("time 0 to 24")
	elif word != "off":
		return no("time " + str(LIST.time[0]))
	var out := _sky(hour, DevConsole.sky.weather, "It is %s outside now." % _clock(hour))
	if out.ok and hour < 0.0: # the clock can be read again only now
		out.text = "Time goes on. It is %s." % _clock(Day.hour())
	return out


func _clock(hour: float) -> String:
	return "%02d:%02d" % [int(hour) % 24, int(fmod(hour, 1.0) * 60.0)]


func _do_weather(_player: Node3D, words: Array) -> Dictionary:
	var word := str(words[0]).to_lower() if words.size() == 1 else ""
	if not word in WEATHERS and word != "off":
		return no("weather " + str(LIST.weather[0]))
	return _sky(DevConsole.sky.hour, "" if word in ["off", "clear"] else word, "Weather: %s." % word)


func _sky(hour: float, weather: String, text: String) -> Dictionary:
	if not is_instance_valid(Fleet.world):
		return no("This world has no sky of its own.")
	DevConsole.sky.change(hour, weather)
	return yes(text)
