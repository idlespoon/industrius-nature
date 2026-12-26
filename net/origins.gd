extends Node

## Brings a new character to the world of its class, and runs the yards where classes train. The Journal owns this
## node. The server decides; clients draw the holograms, the arrival card and the trial panel.

const Data = preload("res://game/quests/origins.gd")
const ClassHomes = preload("res://game/class_homes.gd")
const Galaxy = preload("res://game/galaxy.gd")
const Abilities = preload("res://game/combat/abilities.gd")
const Hud = preload("res://scenes/origins/origins_hud.gd")
const TARGET := "res://scenes/origins/hologram.gd"
## Somebody this close to a yard's middle trains there.
const REACH := 17.0
const SHOT_SEC := 1.3
const SHOT_HURTS := 5.0
## Powers come back faster in a yard, so that practice is not waiting.
const QUICK := 3.0
const RETRY_SEC := 6.0

## class -> {at, targets, drone}. The same on every computer.
var yards := {}
## peer -> {class, cool, casts, shot}
var _here := {}
## peer -> {class, left, felled}
var _trials := {}
## character -> class, for those whose ship found no room yet
var _waiting := {}
var _retry := 0.0
var _hud: CanvasLayer


func _ready() -> void:
	multiplayer.peer_disconnected.connect(func(peer: int) -> void:
		_here.erase(peer)
		_trials.erase(peer))


func reset() -> void:
	yards.clear()
	_here.clear()
	_trials.clear()
	_waiting.clear()


# --- arrival -------------------------------------------------------------------------------------

## A class was chosen. True for a character that has not begun anything yet and whose class has a world.
func begins(player: Node, class_id: String) -> bool:
	if OS.get_environment("CLASS_HOMES") == "off" or not Journal.active or not Fleet.active or not ClassHomes.HOMES.has(class_id):
		return false
	var state: Dictionary = Journal.state_of(str(player.character_id))
	return state.done.is_empty() and str(state.path).is_empty() and int(player.level) <= 2


## Takes the ship to the world of the class and the player down to it. Tries again while there is no room.
func arrive(player: Node3D, class_id: String) -> void:
	var cid := str(player.character_id)
	var site := str(ClassHomes.home(class_id).site)
	var ship: Dictionary = Fleet.ship_of(cid)
	if ship.is_empty() or not Fleet.bring_to(ship, site):
		if not _waiting.has(cid):
			Fleet.tell(int(player.owner_peer_id), "Every berth at %s is taken. You go there as soon as one is free." % str(Galaxy.SITES[site].name))
		_waiting[cid] = class_id
		return
	_waiting.erase(cid)
	var peer := int(player.owner_peer_id)
	if Fleet._remote(peer):
		_show_arrival.rpc_id(peer, class_id)
	Journal.start_path(cid, class_id)
	Fleet.pods.ride_down(player, ship)


func _try_again(delta: float) -> void:
	_retry -= delta
	if _waiting.is_empty() or _retry > 0.0:
		return
	_retry = RETRY_SEC
	for cid: String in _waiting.keys():
		var player := Journal._player_of(cid) as Node3D
		if player == null or not begins(player, str(_waiting[cid])):
			_waiting.erase(cid)
		else:
			arrive(player, str(_waiting[cid]))


@rpc("authority", "reliable", "call_remote")
func _show_arrival(class_id: String) -> void:
	_panel().arrive(class_id)


func _panel() -> CanvasLayer:
	if not is_instance_valid(_hud):
		_hud = Hud.new()
		add_child(_hud)
	return _hud


# --- yards ---------------------------------------------------------------------------------------

## Every computer needs the holograms at the same path. Made together with the other quest places.
func add_places(places: Node) -> void:
	for class_id: String in Data.YARDS:
		var yard: Dictionary = Data.YARDS[class_id]
		var host: Node3D = places._hosts[yard.site]
		var middle := Marker3D.new()
		middle.name = "Yard_" + class_id
		places._put(middle, str(yard.site), ["yard_" + class_id], yard.at)
		host.add_child(middle)
		var made := {"at": middle, "targets": [], "drone": null}
		var spots: Array = yard.ring
		for i in spots.size() + 1:
			var target: Node3D = load(TARGET).new()
			var drone := i == spots.size()
			var seen: Vector2 = Vector2(0, 9.0) if drone else spots[i]
			var spot := Data.spot_in(yard, seen) - (yard.at as Vector2)
			target.name = "Drone" if drone else "Hologram%d" % i
			target.class_id = class_id
			target.kind_id = "watcher" if drone else str(yard.foe)
			target.solid = drone
			target.position = Vector3(spot.x, 0, spot.y)
			var back := (yard.gate as Vector2) - (yard.at as Vector2) - spot
			target.rotation.y = atan2(-back.x, -back.y)
			middle.add_child(target)
			if drone:
				made.drone = target
			else:
				made.targets.append(target)
		yards[class_id] = made


## The yard that this player stands in, or "".
func yard_of(player: Node3D) -> String:
	for class_id: String in yards:
		var at: Node3D = yards[class_id].at
		if is_instance_valid(at) and at.global_position.distance_to(player.global_position) < REACH:
			return class_id
	return ""


func _physics_process(delta: float) -> void:
	if yards.is_empty() or not Journal.active or not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	_try_again(delta)
	for player: Node3D in get_tree().get_nodes_in_group("player"):
		var peer := int(player.owner_peer_id)
		var where := yard_of(player) if player.is_alive() else ""
		if where.is_empty():
			_here.erase(peer)
			if _trials.has(peer):
				_end_trial(player, false)
			continue
		if not _here.has(peer):
			_here[peer] = {"class": where, "cool": (player.get_node("Kit").cooldowns as Array).duplicate(), "casts": [], "shot": SHOT_SEC, "struck": []}
		_watch(player, _here[peer], delta)
		if _trials.has(peer):
			_trials[peer].left = float(_trials[peer].left) - delta
			if float(_trials[peer].left) <= 0.0:
				_end_trial(player, true)


## Sees which power was used from its recharge, speeds up the recharge, and lets the drone shoot.
func _watch(player: Node3D, seen: Dictionary, delta: float) -> void:
	var kit: Node = player.get_node("Kit")
	var used: Array[int] = []
	for i in kit.cooldowns.size():
		if float(kit.cooldowns[i]) > float(seen.cool[i]) + 0.5:
			used.append(i)
	# Changing class sets all of them at once.
	if used.size() == 1:
		_cast(player, seen, used[0])
	for i in kit.cooldowns.size():
		kit.cooldowns[i] = maxf(0.0, float(kit.cooldowns[i]) - delta * QUICK)
	kit.flux = minf(kit.max_flux, float(kit.flux) + 14.0 * delta)
	seen.cool = (kit.cooldowns as Array).duplicate()
	var now := Time.get_ticks_msec()
	seen.struck = (seen.struck as Array).filter(func(hit: Array) -> bool: return now - int(hit[1]) < 150)
	for cast: Dictionary in (seen.casts as Array).duplicate():
		if now > int(cast.until):
			seen.casts.erase(cast)
			_missed(player, cast)
	if not _goals(player, "endure").is_empty():
		seen.shot = float(seen.shot) - delta
		if float(seen.shot) <= 0.0:
			seen.shot = SHOT_SEC
			_shoot(player, str(seen["class"]))


## The drills of one kind that this player's missions ask for now.
func _goals(player: Node, what: String) -> Array[String]:
	var out: Array[String] = []
	var state: Dictionary = Journal.state_of(str(player.character_id))
	for qid: String in state.active:
		var goals: Array = Journal.current_stage(state, qid).get("do", [])
		for i in goals.size():
			if str(goals[i].type) == "train" and int(state.active[qid].have[i]) < int(goals[i].need) and str(Data.DRILLS[goals[i].target].do) == what:
				out.append(str(goals[i].target))
	return out


func _cast(player: Node3D, seen: Dictionary, power: int) -> void:
	for id in _goals(player, "use"):
		if int(Data.DRILLS[id].power) == power:
			Journal.event(player, "train", id)
	for id in _goals(player, "catch"):
		var drill: Dictionary = Data.DRILLS[id]
		if int(drill.power) != power:
			continue
		var cast := {"drill": id, "until": Time.get_ticks_msec() + int(float(drill.window) * 1000.0), "caught": {}}
		seen.casts.append(cast)
		# A power that strikes at once has struck before its recharge shows.
		for hit: Array in seen.struck:
			_catch(player, seen, cast, hit[0])


func _catch(player: Node3D, seen: Dictionary, cast: Dictionary, target: Node) -> void:
	cast.caught[target.get_instance_id()] = true
	if (cast.caught as Dictionary).size() >= int(Data.DRILLS[cast.drill].many) and seen.casts.has(cast):
		seen.casts.erase(cast)
		Journal.event(player, "train", str(cast.drill))


func _missed(player: Node, cast: Dictionary) -> void:
	var drill: Dictionary = Data.DRILLS[cast.drill]
	Fleet.tell(int(player.owner_peer_id), "%d of %d. %s" % [(cast.caught as Dictionary).size(), int(drill.many), str(drill.hint)] if int(drill.many) > 1 else "Missed. %s" % str(drill.hint))


## A hologram was struck or brought down by this player.
func struck(target: Node, peer: int, down: bool) -> void:
	var player: Node3D = Fleet.player_of(peer)
	if player == null or not _here.has(peer):
		return
	var seen: Dictionary = _here[peer]
	seen.struck.append([target, Time.get_ticks_msec()])
	for cast: Dictionary in (seen.casts as Array).duplicate():
		_catch(player, seen, cast, target)
	for id in _goals(player, "hits"):
		Journal.event(player, "train", id)
	if not down:
		return
	for id in _goals(player, "down"):
		Journal.event(player, "train", id)
	if _trials.has(peer):
		_trials[peer].felled = int(_trials[peer].felled) + 1
		_tell_trial(peer)
	elif str(player.class_id) == str(seen["class"]):
		_practise(player)


## Every hologram teaches a little, up to a daily amount.
func _practise(player: Node) -> void:
	var book := _book(player)
	var today := int(Time.get_unix_time_from_system() / 86400.0)
	if int(book.get("day", 0)) != today:
		book.day = today
		book.earned = 0
	if int(book.get("earned", 0)) >= Data.PRACTICE_DAY:
		return
	book.earned = int(book.get("earned", 0)) + Data.PRACTICE_PAY
	player.get_node("Kit").gain_xp(Data.PRACTICE_PAY)
	Journal._touch(str(player.character_id))


func _book(player: Node) -> Dictionary:
	return Journal.state_of(str(player.character_id)).training


func _shoot(player: Node3D, class_id: String) -> void:
	var drone: Node3D = yards[class_id].drone
	var kit: Node = player.get_node("Kit")
	var from: Vector3 = drone.muzzle()
	var to: Vector3 = player.global_position + Vector3(0, 1.1, 0)
	kit.fx_line.rpc(from, to, Color(1.0, 0.45, 0.25))
	for id in _goals(player, "endure"):
		var buff := str(Data.DRILLS[id].buff)
		var covered: bool = kit.has_buff(buff) if buff != "dome" else get_tree().get_nodes_in_group("shield_dome").any(func(dome: Node3D) -> bool: return dome.global_position.distance_to(player.global_position) < kit.Deployable.DOME_RADIUS)
		if covered:
			Journal.event(player, "train", id)
	# Practice hurts, but it does not kill.
	if float(player._health.current) > player._health.max_health * 0.35:
		player.server_receive_damage(SHOT_HURTS, 0)


# --- trials --------------------------------------------------------------------------------------

## What a trainer offers besides quests and talk: [choice id parts, label].
func offers(player: Node, who: String) -> Array:
	var class_id := str(Data.PEOPLE.get(who, {}).get("trains", ""))
	if class_id.is_empty() or not yards.has(class_id):
		return []
	var title := str(Abilities.class_def(class_id).title)
	if str(player.class_id) != class_id:
		return [["about", "Could I train here?"]] if not title.is_empty() else []
	var book := _book(player)
	var best := int((book.get("best", {}) as Dictionary).get(class_id, 0))
	return [["trial", "Run the one-minute trial" + ("  (best %d, %s)" % [best, str(Data.MEDAL_NAMES[medal(best)]).to_lower()] if best > 0 else "")]]


func pick(player: Node3D, who: String, what: String, back: Dictionary) -> void:
	var class_id := str(Data.PEOPLE.get(who, {}).get("trains", ""))
	if class_id.is_empty():
		return
	if what == "about":
		Journal._show(player, who, "This yard is for the %s. You are welcome to shoot at the light, it does not mind. If you ever take the class ({class_menu}), come back and I will teach you properly." % str(Abilities.class_def(class_id).title), [back])
	elif what == "trial" and str(player.class_id) == class_id:
		Journal._show(player, who, "One minute. Bring down as many as you can. %d is bronze, %d is silver, and %d is gold. Your powers come back faster in here, so use all of them." % Data.MEDALS, [Journal._choice(who, "origin", "go", "Start the clock"), back])
	elif what == "go" and str(player.class_id) == class_id and yard_of(player) == class_id:
		_trials[int(player.owner_peer_id)] = {"class": class_id, "left": Data.TRIAL_SEC + 3.0, "felled": 0}
		_tell_trial(int(player.owner_peer_id))
		if player.has_method("client_close_dialogue"):
			player.client_close_dialogue.rpc_id(int(player.owner_peer_id))


static func medal(felled: int) -> int:
	var out := 0
	for i in Data.MEDALS.size():
		if felled >= int(Data.MEDALS[i]):
			out = i + 1
	return out


func _tell_trial(peer: int) -> void:
	if Fleet._remote(peer):
		_show_trial.rpc_id(peer, float(_trials[peer].left), int(_trials[peer].felled))


func _end_trial(player: Node3D, whole: bool) -> void:
	var peer := int(player.owner_peer_id)
	var run: Dictionary = _trials[peer]
	_trials.erase(peer)
	if Fleet._remote(peer):
		_show_trial.rpc_id(peer, 0.0, int(run.felled))
	if not whole:
		return
	var book := _book(player)
	var felled := int(run.felled)
	var class_id := str(run["class"])
	var got := medal(felled)
	var had := int((book.medals as Dictionary).get(class_id, 0))
	var pay := 0
	for i in range(had, got):
		pay += int(Data.MEDAL_PAY[i])
	book.medals[class_id] = maxi(had, got)
	book.best[class_id] = maxi(felled, int((book.best as Dictionary).get(class_id, 0)))
	if pay > 0:
		player.get_node("Kit").gain_xp(pay)
	Journal._touch(str(player.character_id))
	var next := "" if got >= 3 else " %d more for %s." % [int(Data.MEDALS[got]) - felled, str(Data.MEDAL_NAMES[got + 1]).to_lower()]
	Journal._tell(str(player.character_id), "done", "Trial: %d holograms" % felled, "%s.%s%s" % [Data.MEDAL_NAMES[got], "  +%d class experience" % pay if pay > 0 else "", next])


@rpc("authority", "reliable", "call_remote")
func _show_trial(left: float, felled: int) -> void:
	_panel().trial(left, felled)
