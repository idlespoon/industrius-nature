extends Node

## Rifts: where an anomaly was calmed, a door stays open for a while. Behind it is a string of rooms that is
## made for one group and is gone when they leave. The server decides everything, and sends a rift's number
## only to the people inside, whose computers build the same rooms from it. The Journal owns this node.

signal changed

const Layout = preload("res://game/quests/rift_layout.gd")
const Rooms = preload("res://scenes/quests/rift_rooms.gd")
const Thing = preload("res://scenes/quests/rift_thing.gd")
const Pursuits = preload("res://game/quests/pursuits.gd")
const Story = preload("res://game/quests/story.gd")

const FLOOR := 1100.0
const STEP := 60.0
const LIMIT := 11
const PEOPLE := 5
## An empty rift waits this long for somebody who dropped out.
const EMPTY_SEC := 600.0
const RING := 5.0
const RING_SEC := 24.0
const FALL_COST := 0.1
const LEAST_PAY := 0.5
const LORE := ["rift_1", "rift_2", "rift_3", "rift_4", "rift_5"]

var host: Node3D
var doors := {} # site -> the door that stands in the world
var runs := {} # server: id -> rift
var mine := {} # client: the rift this player is in, or empty
var _wait := 0.0


func reset() -> void:
	runs.clear()
	doors.clear()
	mine = {}
	host = null


## Called with the other quest places, the same on every computer.
func add_places(hosts: Dictionary, parent: Node) -> void:
	host = Node3D.new()
	host.name = "Rifts"
	parent.add_child(host)
	for site: String in Journal.anomalies.SITES:
		var door: Node3D = Thing.make("RiftDoor", 0, "enter", "Enter the rift", Vector3(2.2, 3.0, 2.2))
		door.site = site
		hosts[site].add_child(door)
		doors[site] = door


## True in the layer of the sky that rifts are built in.
static func up_here(point: Vector3) -> bool:
	return point.y > FLOOR - 30.0 and point.y < FLOOR + LIMIT * STEP - 20.0


static func origin(site: String, id: int) -> Vector3:
	return (Journal.Galaxy.SITES[site].at as Vector3) + Vector3(0, FLOOR + (id - 1) * STEP, 0)


func door_open(site: String) -> bool:
	return bool((Journal.anomalies.here.get(site, {}) as Dictionary).get("calmed", false))


# --- the server's side ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not Journal.active or not Journal._is_server() or host == null or not is_instance_valid(host):
		return
	_wait += delta
	if _wait >= 0.25:
		step(_wait)
		_wait = 0.0


## Which rift a point lies in, by its height.
func run_at(point: Vector3) -> Dictionary:
	return runs.get(roundi((point.y - FLOOR) / STEP) + 1, {}) if up_here(point) else {}


func inside(run: Dictionary) -> Array:
	return Journal.company._players().filter(func(p: Node3D) -> bool: return up_here(p.global_position) and run_at(p.global_position) == run and run.members.has(str(p.character_id)))


## The rift of this door that belongs to the player or to somebody in their group.
func _run_for(player: Node, site: String, turn: int) -> Dictionary:
	var cid := str(player.character_id)
	var group: int = Journal.company.group_of(cid)
	var friends: Array = Journal.company.groups[group].members if group != 0 else []
	var own := {}
	for run: Dictionary in runs.values():
		if str(run.site) != site or int(run.turn) != turn:
			continue
		if run.members.has(cid):
			own = run
		# Friends who are inside count for more than a rift that was started alone.
		if not inside(run).is_empty() and friends.any(func(f: String) -> bool: return run.members.has(f)):
			return run
	return own


func enter(player: Node3D, site: String) -> String:
	if not door_open(site):
		return "The door has closed. Calm the next anomaly to open another."
	var spot: Dictionary = Journal.anomalies.here[site]
	var run := _run_for(player, site, int(spot.slot))
	if run.is_empty():
		run = _open(site, spot)
		if run.is_empty():
			return "Every rift is taken. Try again in a minute."
	if inside(run).size() >= PEOPLE:
		return "Five people are in there already."
	var cid := str(player.character_id)
	var state: Dictionary = Journal.state_of(cid)
	var at := player.global_position
	state["rift_back"] = [at.x, at.y, at.z]
	Vehicles.server_leave(int(player.owner_peer_id), true)
	run.members[cid] = true
	run.empty = 0.0
	run.people = maxi(int(run.people), inside(run).size() + 1)
	Journal._touch(cid)
	_send(run, player)
	_move(player, run)
	return ""


func _open(site: String, spot: Dictionary) -> Dictionary:
	var id := 1
	while runs.has(id):
		id += 1
	if id > LIMIT:
		return {}
	var depth := int(spot.get("depth", 0))
	var run := {
		"id": id, "site": site, "turn": int(spot.slot), "depth": depth, "number": int(spot.slot) * 11 + Journal.anomalies.SITES.keys().find(site),
		"at": 1, "charge": 0.0, "lit": [], "wrong": 0, "vault": false, "done": false, "falls": 0, "people": 1,
		"members": {}, "homes": {}, "down": {}, "empty": 0.0, "sent": 0, "pause": 4.0, "clock": 0.0, "again": false, "friend": false, "knocks": {},
	}
	run["plan"] = Layout.make(run.number, float(Journal.anomalies.SITES[site].danger), depth)
	runs[id] = run
	run["rooms"] = _build(run)
	return run


func _build(run: Dictionary) -> Node3D:
	var rooms: Node3D = Rooms.new()
	rooms.setup(run)
	rooms.position = origin(str(run.site), int(run.id))
	host.add_child(rooms)
	rooms.apply(run)
	return rooms


func _entrance(run: Dictionary, player: Node) -> Vector3:
	return origin(str(run.site), int(run.id)) + Vector3((int(player.owner_peer_id) % 3 - 1) * 1.1, 0.1, 1.6)


func _move(player: Node3D, run: Dictionary) -> void:
	Fleet.move_player(player, _entrance(run, player), atan2(-float(run.plan.rooms[0].way.x), -float(run.plan.rooms[0].way.y)))


func use(player: Node3D, action: String, id: int, site: String, arg: int) -> void:
	if action == "enter":
		var problem := enter(player, site)
		if not problem.is_empty():
			Journal._tell(str(player.character_id), "info", "The rift", problem)
		return
	var run: Dictionary = runs.get(id, {})
	if run.is_empty() or not run.members.has(str(player.character_id)):
		return
	match action:
		"leave":
			leave(player)
		"lamp":
			_lamp(run, arg)
		"panel":
			if not run.vault:
				run.vault = true
				_share(run)
				for one: Node in inside(run):
					Journal._tell(str(one.character_id), "found", "Something slides open", "A wall that was not a wall. It is on no plan.")
		"knock":
			_knock(player, run)
		"hoard", "vault_hoard":
			_take(player, run, action == "vault_hoard")


## Back to where they went in.
func leave(player: Node3D) -> void:
	var cid := str(player.character_id)
	var state: Dictionary = Journal.state_of(cid)
	for run: Dictionary in runs.values():
		if run.homes.has(cid):
			player.set("_respawn_at", run.homes[cid])
			run.homes.erase(cid)
		if is_instance_valid(run.rooms):
			for camp: Node in run.rooms.camps:
				camp.forget(int(player.owner_peer_id))
	var back: Variant = state.get("rift_back")
	state["rift_back"] = []
	Journal._touch(cid)
	if back is Array and back.size() == 3 and Vector3(back[0], back[1], back[2]).is_finite() and not up_here(Vector3(back[0], back[1], back[2])):
		Fleet.move_player(player, Vector3(back[0], float(back[1]) + 0.2, back[2]), 0.0)
	else:
		var own: Dictionary = Fleet.ship_of(cid)
		if own.is_empty():
			Fleet.move_player(player, Journal.Galaxy.SITES[Journal.Galaxy.HOME_SITE].at + Vector3(0, 3, 0), 0.0)
		else:
			Fleet.board(player, own)
	if Journal._remote(int(player.owner_peer_id)):
		_receive.rpc_id(int(player.owner_peer_id), {})
	elif multiplayer.has_multiplayer_peer() and int(player.owner_peer_id) == multiplayer.get_unique_id():
		mine = {}
		changed.emit()


func step(delta: float) -> void:
	for player: Node3D in Journal.company._players():
		if not up_here(player.global_position):
			continue
		var cid := str(player.character_id)
		var run := run_at(player.global_position)
		# After a restart, or when a rift is long gone, nobody is left hanging in the sky.
		if run.is_empty() or not run.members.has(cid):
			leave(player)
			Journal._tell(cid, "info", "The rift let go of you", "You are back where you went in.")
			continue
		var home := _entrance(run, player)
		var kept: Vector3 = player.get("_respawn_at")
		if kept.distance_to(home) > 1.0:
			run.homes[cid] = kept
			player.set("_respawn_at", home)
		if player.global_position.y < home.y - 4.0:
			_move(player, run)
	for run: Dictionary in runs.values():
		_step_run(run, delta)


func _step_run(run: Dictionary, delta: float) -> void:
	var here := inside(run)
	if here.is_empty():
		run.empty += delta
		if run.empty > (EMPTY_SEC if not run.done else 60.0):
			_close(run)
		return
	run.empty = 0.0
	var up := here.filter(func(p: Node) -> bool: return not p.has_method("is_alive") or p.is_alive())
	for player: Node in here:
		var cid := str(player.character_id)
		var fallen: bool = not up.has(player)
		if fallen and not run.down.has(cid) and not run.done:
			run.falls += 1
			_share(run)
		if fallen:
			run.down[cid] = true
		else:
			run.down.erase(cid)
	if run.done:
		return
	run.clock += delta
	if up.is_empty():
		# Nobody is standing: the room starts over once somebody is back.
		run.again = true
		return
	if run.again:
		run.again = false
		_empty_camp(run)
		run.sent = 0
		run.charge = 0.0
		run.pause = 3.0
		_share(run)
	run.pause -= delta
	if run.pause > 0.0:
		return
	var room: Dictionary = run.plan.rooms[run.at]
	match str(room.kind):
		"fight", "boss":
			if run.sent == 0:
				_send_foes(run, room)
			elif living(run) == 0:
				_solved(run)
		"hold":
			_hold(run, room, up, delta)


func _hold(run: Dictionary, room: Dictionary, up: Array, delta: float) -> void:
	var middle: Vector3 = run.rooms.position + room.at
	var standing := up.filter(func(p: Node3D) -> bool: return p.global_position.distance_to(middle) < RING).size()
	var before := float(run.charge)
	run.charge = clampf(before + (delta / RING_SEC * (1.0 + 0.3 * (standing - 1)) if standing > 0 else -delta / RING_SEC * 0.5), 0.0, 1.0)
	if run.charge > 0.02 and run.sent == 0 or run.charge > 0.5 and run.sent == 1:
		_send_foes(run, room)
	if run.charge >= 1.0:
		_solved(run)
	elif int(before * 20.0) != int(run.charge * 20.0):
		_share(run)


func _send_foes(run: Dictionary, room: Dictionary) -> void:
	run.sent += 1
	if str(room.kind) == "boss":
		run.friend = inside(run).any(func(p: Node) -> bool: return Journal.state_of(str(p.character_id)).codex.has("rift_6"))
		_share(run)
	var many := 1 if str(room.kind) == "boss" and run.friend else Layout.crowd(room, int(run.people))
	var camp: Node3D = run.rooms.camps[run.at]
	camp.level = int(Journal.anomalies.SITES[run.site].level) + int(run.depth)
	for i in many:
		var spread := 0.0 if str(room.foes[i]).ends_with(":boss") else minf(float(room.size.x), float(room.size.y)) * Layout.CELL * 0.5 - 2.2
		camp._add(str(room.foes[i]) + (":calm" if str(room.kind) == "boss" and run.friend else ""), Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + run.sent * 0.5) / many) * spread)


func living(run: Dictionary) -> int:
	var count := 0
	for foe: Variant in run.rooms.camps[run.at]._alive.values():
		if not is_instance_valid(foe) or foe.health.current <= 0.0:
			continue
		# Whatever was pushed through a wall must not keep the door shut.
		if foe.global_position.y < run.rooms.position.y - 3.0:
			foe.queue_free()
			continue
		count += 1
	return count


func _empty_camp(run: Dictionary) -> void:
	for camp: Node in run.rooms.camps:
		for foe: Variant in camp._alive.values():
			if is_instance_valid(foe):
				foe.queue_free()
		camp._alive.clear()


func _lamp(run: Dictionary, lamp: int) -> void:
	var room: Dictionary = run.plan.rooms[run.at]
	if str(room.kind) != "lock" or run.lit.has(lamp) or lamp < 0 or lamp > 3 or run.done:
		return
	if int(run.plan.order[run.lit.size()]) == lamp:
		run.lit.append(lamp)
		if run.lit.size() == 4:
			_solved(run)
		else:
			_share(run)
		return
	run.lit.clear()
	run.wrong += 1
	if run.wrong <= 3 and living(run) == 0:
		_send_foes(run, room)
	_share(run)
	for player: Node in inside(run):
		Journal._tell(str(player.character_id), "info", "The lamps go out", "That was not the order. Something heard it.")


## The people behind the last door only answer those who have read all five pages. Whoever has sat at their table
## finds that the keepers leave them alone, and may knock instead of fighting.
func _knock(player: Node3D, run: Dictionary) -> void:
	var cid := str(player.character_id)
	var state: Dictionary = Journal.state_of(cid)
	if not state.codex.has(LORE[4]) or not (run.done or run.friend):
		return
	run.knocks[cid] = int(run.knocks.get(cid, 0)) + 1
	if int(run.knocks[cid]) < 4:
		Journal._tell(cid, "info", ["Knock.", "Knock, knock.", "Knock, knock, knock."][int(run.knocks[cid]) - 1], "Somebody on the other side has stopped talking.")
		return
	run.knocks[cid] = 0
	if not state.codex.has("rift_6"):
		var won: PackedStringArray = Journal._reward(cid, {"xp": 900, "items": [[Journal.Professions.PRISM, 5]], "rep": {"wayfinders": 100}, "codex": ["rift_6"]}, false)
		Journal._tell(cid, "done", "The kettle is on", "Keepers will leave you alone from now on, unless you start it. " + ", ".join(won))
	elif run.done:
		Journal._tell(cid, "info", "Four notes answer", "The kettle is on. Come by any time.")
	if not run.done and str(run.plan.rooms[run.at].kind) == "boss" and run.sent > 0:
		_empty_camp(run)
		_solved(run)


func _solved(run: Dictionary) -> void:
	run.at += 1
	run.sent = 0
	run.charge = 0.0
	run.pause = 1.0
	if run.at >= run.plan.rooms.size():
		run.at = run.plan.rooms.size() - 1
		run.done = true
		for player: Node in inside(run):
			Journal._tell(str(player.character_id), "found", "The keeper is down", "The hoard is open, and so is the way out. It took you %s." % clock_text(run.clock))
	_share(run)


static func clock_text(seconds: float) -> String:
	return "%d:%02d" % [int(seconds / 60.0), int(seconds) % 60]


func pay_share(run: Dictionary) -> float:
	return maxf(LEAST_PAY, 1.0 - FALL_COST * int(run.falls))


## Everybody has their own share, once for each door.
func _take(player: Node3D, run: Dictionary, vault: bool) -> void:
	var cid := str(player.character_id)
	var state: Dictionary = Journal.state_of(cid)
	var key := "%s %d" % [run.site, run.turn]
	var book: Dictionary = state.get("rifts", {})
	state["rifts"] = book
	var slot := "vault" if vault else "hoard"
	if (not run.vault if vault else not run.done):
		return
	if str(book.get(slot, "")) == key:
		Journal._tell(cid, "info", "Empty", "You have already had your share of this one.")
		return
	book[slot] = key
	var site: Dictionary = Journal.anomalies.SITES[run.site]
	var depth := int(run.depth)
	var share := pay_share(run)
	var danger := float(site.danger) * Pursuits.pay(depth) * share
	var won: PackedStringArray
	if vault:
		var reward := {"xp": roundi(60 * danger), "credits": roundi(50 * danger), "items": [[str(site.goods), 5 + depth], [Journal.Professions.PRISM, 1]]}
		for page: String in LORE:
			if not state.codex.has(page):
				reward["codex"] = [page]
				break
		won = Journal._reward(cid, reward, false)
		book["vaults"] = int(book.get("vaults", 0)) + 1
		Journal._tell(cid, "found", "The room on no plan", ", ".join(won))
		Journal.event(player, "vault", str(run.site))
	else:
		won = Journal._reward(cid, {"xp": roundi(260 * danger), "credits": roundi(150 * danger), "items": [["choir_fragment", maxi(1, roundi((1 + float(site.danger) + depth * 0.4) * share))], [Journal.Professions.PRISM, 1 + int(depth / 5.0)]], "rep": {"wayfinders": 16 + depth * 2}}, false)
		var piece := Pursuits.gear(depth + 2, int(player.level))
		if not piece.is_empty() and player.has_node("Kit"):
			player.get_node("Kit").grant({"gear": [piece]})
			won.append("%s %s" % [Journal.Quality.NAMES[int(piece.quality)], Story.item_name(str(piece.id))])
		book["count"] = int(book.get("count", 0)) + 1
		if not book.has("best") or float(run.clock) < float(book.best):
			book["best"] = snappedf(run.clock, 0.1)
		Journal._tell(cid, "found", "Rift closed" if depth == 0 else "Rift closed at depth %d" % depth, ", ".join(won))
		Journal.event(player, "rift", str(run.site))
	Journal._touch(cid)


func _close(run: Dictionary) -> void:
	runs.erase(run.id)
	_empty_camp(run)
	run.rooms.queue_free()


# --- sharing with the people inside --------------------------------------------------------------

func _public(run: Dictionary) -> Dictionary:
	var out := {}
	for key: String in ["id", "site", "turn", "depth", "number", "at", "charge", "lit", "wrong", "vault", "done", "falls", "clock", "friend"]:
		out[key] = run[key]
	return out


func _share(run: Dictionary) -> void:
	run.rooms.apply(run)
	for player: Node in inside(run):
		_send(run, player)


func _send(run: Dictionary, player: Node) -> void:
	if Journal._remote(int(player.owner_peer_id)):
		_receive.rpc_id(int(player.owner_peer_id), _public(run))
	elif multiplayer.has_multiplayer_peer() and int(player.owner_peer_id) == multiplayer.get_unique_id():
		mine = run
		changed.emit()


## For somebody who comes back while their rift still stands.
func send_to(player: Node3D) -> void:
	var run := run_at(player.global_position)
	if not run.is_empty() and run.members.has(str(player.character_id)):
		_send(run, player)


@rpc("authority", "reliable", "call_remote")
func _receive(run: Dictionary) -> void:
	if host == null or not is_instance_valid(host):
		return
	var same: bool = not run.is_empty() and not mine.is_empty() and int(run.id) == int(mine.id) and int(run.number) == int(mine.number) and is_instance_valid(mine.rooms)
	if not same and not mine.is_empty() and is_instance_valid(mine.rooms):
		host.remove_child(mine.rooms)
		mine.rooms.queue_free()
	if run.is_empty():
		mine = {}
	else:
		run["plan"] = mine.plan if same else Layout.make(int(run.number), float(Journal.anomalies.SITES[run.site].danger), int(run.depth))
		run["rooms"] = mine.rooms if same else null
		mine = run
		if not same:
			mine.rooms = _build(run)
		else:
			mine.rooms.apply(run)
	changed.emit()


## What a survey pulse says inside: a direction towards the loose plate, never its place.
func echoes(player: Node3D) -> Array:
	var run := run_at(player.global_position)
	if run.is_empty() or run.vault:
		return []
	var at: Vector3 = run.rooms.position + run.plan.panel[0] + Vector3.UP
	var gap := player.global_position.distance_to(at)
	if gap > 26.0:
		return []
	return [{"at": at if gap < 9.0 else player.global_position + (at - player.global_position).normalized() * 8.0, "near": gap < 9.0, "gap": snappedf(gap, 1.0), "label": "hollow wall"}]


func hint(run: Dictionary) -> String:
	var room: Dictionary = run.plan.rooms[run.at]
	var text: String = Layout.TITLES[room.kind]
	if run.done:
		return "Take your share and leave"
	if str(room.kind) == "hold":
		text += ", %d%%" % roundi(float(run.charge) * 100.0)
	elif str(room.kind) == "boss" and bool(run.get("friend", false)):
		text = "The keeper is waiting. Knock on the last door, or fight"
	elif str(room.kind) == "lock":
		text += ", %d of 4" % run.lit.size()
	return text
