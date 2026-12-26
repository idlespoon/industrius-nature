extends Node

## Things that fall from the sky: satellites, cargo pods and meteors. Now and then one comes down in the wilds of
## a world with players on it. What is left of it holds crates. A vehicle parked beside it loads as many as it can
## carry, raiders come for them too, and any vehicle terminal pays for the ones brought back. On foot a person
## carries one. The server decides everything. Lives under the Vehicles autoload.

const Catalog = preload("res://game/vehicle_catalog.gd")
const Galaxy = preload("res://game/galaxy.gd")
const Anomalies = preload("res://net/anomalies.gd")
const RaceCourse = preload("res://scenes/world/race_course.gd")
const Look = preload("res://scenes/vehicles/skyfall_look.gd")
const Hud = preload("res://scenes/vehicles/skyfall_hud.gd")
const ENCOUNTER := "res://scenes/enemies/encounter.gd"

const FIRST_WAIT := Vector2(150.0, 300.0)
const WAIT := Vector2(420.0, 720.0)
const FALL_SECONDS := 60.0
const STAY_SECONDS := 480.0
const WORLD_REACH := 480.0
const LOAD_REACH := 13.0
const FOOT_REACH := 6.0
const DROP_REACH := 15.0
const LOAD_SECONDS := 0.8
const STOP_SPEED := 3.0
const CREDITS := 15.0
const XP := 9.0
const KINDS := {
	"satellite": {"label": "Satellite", "crates": 10, "goods": "circuit_board"},
	"pod": {"label": "Cargo pod", "crates": 16, "goods": "steel_component"},
	"meteor": {"label": "Meteor", "crates": 12, "goods": ""},
}
## Worlds without anomalies.
const MILD := {
	"industria": {"danger": 1.0, "level": 2, "wave": ["watcher", "raptor", "watcher"], "goods": "iron_ore"},
	"tidewater": {"danger": 1.3, "level": 5, "wave": ["raider_gunner", "raptor", "watcher"], "goods": "copper_ore"},
}

signal salvage_paid(peer_id: int, crates: int, credits: int)

## On every computer: terminal key -> {id, kind, at, left, lands (seconds from when it was sent)}
var falls := {}
## Server: terminal key -> seconds until the next one.
var _waits := {}
## Server: what is being carried: "v<vehicle id>" or "p<peer>" -> {crates, danger, goods: {id: crates}}
var _loads := {}
var _count := 0
var _tick := 0.0
var _looks := {}
var _hud: CanvasLayer


func clear() -> void:
	falls.clear()
	_waits.clear()
	_loads.clear()
	_looks.clear()
	if is_instance_valid(_hud):
		_hud.queue_free()


## Every computer needs the raiders' camps at the same path, so they are made together with the terminals.
func add_camps(host: Node3D) -> void:
	if not ResourceLoader.exists(ENCOUNTER):
		return
	for terminal in _grounds():
		var camp: Node3D = load(ENCOUNTER).new()
		camp.name = "Raiders_" + str(terminal.key)
		var none: Array[String] = []
		camp.members = none
		camp.wake_range = WORLD_REACH
		camp.level = int(_world_of(terminal).level)
		host.add_child(camp)
		camp.global_position = terminal.global_position


## The terminals that things fall near: one for each world.
func _grounds() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for terminal: Node3D in get_tree().get_nodes_in_group("vehicle_terminal"):
		if (terminal.domains as Array).has("ground") and out.all(func(one: Node3D) -> bool: return one.global_position.distance_to(terminal.global_position) > WORLD_REACH):
			out.append(terminal)
	return out


func _world_of(terminal: Node3D) -> Dictionary:
	var site := Galaxy.site_at(terminal.global_position)
	return Anomalies.SITES.get(site, MILD.get(site, MILD.industria))


# --- server ------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_tick += delta
	if _tick < 0.25:
		return
	var passed := _tick
	_tick = 0.0
	if Vehicles._serving() and is_instance_valid(Vehicles._host):
		step(passed)


func step(delta: float) -> void:
	for terminal in _grounds():
		var key := str(terminal.key)
		var people := _people(terminal.global_position)
		if falls.has(key):
			_watch(key, terminal, people, delta)
			continue
		if people.is_empty():
			continue
		if not _waits.has(key):
			_waits[key] = randf_range(FIRST_WAIT.x, FIRST_WAIT.y)
		_waits[key] = float(_waits[key]) - delta
		if float(_waits[key]) <= 0.0:
			_waits[key] = 30.0
			drop(terminal)
	_carry()


func _people(at: Vector3) -> Array:
	return get_tree().get_nodes_in_group("player").filter(func(p: Node3D) -> bool:
		return p.global_position.distance_to(at) < WORLD_REACH and not str(p.character_id).is_empty())


## Starts a fall. Returns false when there is no good place for it.
func drop(terminal: Node3D, kind := "") -> bool:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var spots: Array[Vector3] = Vehicles.jobs._open_spots(terminal, rng).filter(func(at: Vector3) -> bool:
		return at.distance_to(terminal.bay) > 60.0 and _quiet(at) and RaceCourse.blocked_by(get_tree(), at, 5.0).is_empty())
	if spots.is_empty():
		return false
	if kind.is_empty():
		kind = KINDS.keys()[rng.randi() % KINDS.size()]
	_count += 1
	falls[terminal.key] = {"id": _count, "kind": kind, "at": spots[rng.randi() % spots.size()] + Vector3.DOWN * 0.5, "left": int(KINDS[kind].crates), "lands": FALL_SECONDS, "stays": STAY_SECONDS, "woke": false, "held": {}}
	_share(str(terminal.key))
	return true


## Away from the camps that are always there. The raiders of this place bring enough trouble.
func _quiet(at: Vector3) -> bool:
	return get_tree().get_nodes_in_group("encounter").all(func(camp: Node3D) -> bool:
		return (camp.get("members") as Array).is_empty() or camp.global_position.distance_to(at) > 42.0)


func _watch(key: String, terminal: Node3D, people: Array, delta: float) -> void:
	var fall: Dictionary = falls[key]
	if float(fall.lands) > 0.0:
		fall.lands = float(fall.lands) - delta
		if float(fall.lands) <= 0.0:
			fall.lands = 0.0
			_strike(fall)
			_share(key)
		return
	fall.stays = float(fall.stays) - delta
	if int(fall.left) <= 0 or float(fall.stays) <= 0.0:
		falls.erase(key)
		_waits[key] = randf_range(WAIT.x, WAIT.y)
		_share(key)
		return
	var held: Dictionary = fall.held
	var busy := {}
	for player: Node3D in people:
		var peer := int(player.owner_peer_id)
		var vehicle: Node3D = Vehicles.vehicle_of(peer)
		if vehicle and vehicle.driver() != peer:
			continue
		var room := 1
		var who := "p%d" % peer
		var near: bool = player.global_position.distance_to(fall.at) < FOOT_REACH and (not player.has_method("is_alive") or player.is_alive())
		if vehicle:
			who = "v%d" % vehicle.vehicle_id
			room = Catalog.cargo(vehicle.kind)
			var half: float = (vehicle.def.body as Vector3).z * 0.5
			near = vehicle.global_position.distance_to(fall.at) < LOAD_REACH + half and vehicle.velocity.length() < STOP_SPEED and not vehicle.is_wrecked()
		if not near or int(_loads.get(who, {}).get("crates", 0)) >= room:
			continue
		busy[who] = true
		if not bool(fall.woke):
			_wake(key, terminal, fall)
		held[who] = float(held.get(who, 0.0)) + delta
		if float(held[who]) >= LOAD_SECONDS and int(fall.left) > 0:
			held[who] = 0.0
			fall.left = int(fall.left) - 1
			_take(who, fall, terminal)
			_tell(peer, "carrying", [int(_loads[who].crates), room])
			_share(key)
	for who: String in held.keys():
		if not busy.has(who):
			held.erase(who)


func _take(who: String, fall: Dictionary, terminal: Node3D) -> void:
	var world := _world_of(terminal)
	var goods := str(KINDS[fall.kind].goods)
	if goods.is_empty():
		goods = str(world.goods)
	var load_: Dictionary = _loads.get_or_add(who, {"crates": 0, "worth": 0.0, "goods": {}})
	load_.crates = int(load_.crates) + 1
	load_.worth = float(load_.worth) + float(world.danger)
	load_.goods[goods] = int(load_.goods.get(goods, 0)) + 1


## Whoever stands where it comes down is warned a minute ahead, and hurt.
func _strike(fall: Dictionary) -> void:
	for enemy: Node3D in get_tree().get_nodes_in_group("enemy"):
		if enemy.global_position.distance_to(fall.at) < 12.0 and enemy.has_method("server_receive_damage"):
			enemy.server_receive_damage(200.0, 0)
	for vehicle: Node3D in Vehicles.all():
		if vehicle.global_position.distance_to(fall.at) < 8.0:
			vehicle.server_receive_damage(120.0, 0)


## Raiders want the crates as well. They come when somebody starts loading.
func _wake(key: String, terminal: Node3D, fall: Dictionary) -> void:
	fall.woke = true
	var camp := Vehicles._host.get_node_or_null("Raiders_" + key) as Node3D
	if camp == null:
		return
	var wave: Array = _world_of(terminal).wave
	for i in wave.size():
		var ring := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / wave.size()) * 22.0
		camp._add(str(wave[i]), (fall.at as Vector3) - camp.global_position + ring)


## Loads reach a terminal, or are lost.
func _carry() -> void:
	for who: String in _loads.keys():
		var id := int(who.substr(1))
		var at := Vector3.INF
		var crew: Array[int] = []
		if who.begins_with("v"):
			var vehicle: Node3D = Vehicles.find(id)
			if vehicle == null or vehicle.is_wrecked():
				_loads.erase(who)
				continue
			for peer: int in vehicle.seats:
				if peer != 0:
					crew.append(peer)
			if vehicle.driver() != 0 and vehicle.velocity.length() < STOP_SPEED:
				at = vehicle.global_position
		else:
			var player := Vehicles.player_of(id)
			if player == null or (player.has_method("is_alive") and not player.is_alive()):
				_loads.erase(who)
				_tell(id, "carrying", [0, 1])
				continue
			# A person with a crate who climbs into a vehicle brings it along.
			var ride: Node3D = Vehicles.vehicle_of(id)
			at = player.global_position if ride == null or ride.velocity.length() < STOP_SPEED else Vector3.INF
			crew = [id]
		if not at.is_finite():
			continue
		for terminal: Node3D in get_tree().get_nodes_in_group("vehicle_terminal"):
			if minf(at.distance_to(terminal.bay), at.distance_to(terminal.global_position)) < DROP_REACH:
				_pay(who, crew)
				break


## Everyone aboard earns the same, so it is worth bringing a gunner.
func _pay(who: String, crew: Array[int]) -> void:
	var load_: Dictionary = _loads[who]
	_loads.erase(who)
	var credits := roundi(float(load_.worth) * CREDITS)
	var xp := roundi(float(load_.worth) * XP)
	for peer in crew:
		var player := Vehicles.player_of(peer)
		if player == null:
			continue
		Economy.add_credits(peer, credits)
		player._push_credits()
		player.server_add_xp(xp)
		var said := PackedStringArray(["+%d credits" % credits, "+%d XP" % xp])
		for id: String in load_.goods:
			var count := ceili(int(load_.goods[id]) / 3.0)
			Journal.give(player, id, count)
			var item: ItemDef = Items.catalog().get_def(id)
			said.append("%s x%d" % [item.display_name if item else id, count])
		if Persist:
			Persist.mark_peer_dirty(peer)
		salvage_paid.emit(peer, int(load_.crates), credits)
		_tell(peer, "paid", [int(load_.crates), "   ".join(said)])


# --- sharing -----------------------------------------------------------------------------------

func _describe(key: String) -> Dictionary:
	if not falls.has(key):
		return {}
	var fall: Dictionary = falls[key]
	return {"id": fall.id, "kind": fall.kind, "at": fall.at, "left": fall.left, "lands": fall.lands}


func _share(key: String) -> void:
	for peer: int in Vehicles._listeners:
		_tell(peer, "receive", [key, _describe(key)])


func send_all(peer_id: int) -> void:
	for key: String in falls:
		_tell(peer_id, "receive", [key, _describe(key)])


func _tell(peer_id: int, method: String, args: Array) -> void:
	if multiplayer.get_peers().has(peer_id):
		callv("rpc_id", [peer_id, method] + args)


@rpc("authority", "reliable", "call_remote")
func receive(key: String, fall: Dictionary) -> void:
	var before: Dictionary = falls.get(key, {})
	if fall.is_empty():
		falls.erase(key)
	else:
		falls[key] = fall
	if DisplayServer.get_name() == "headless" or not is_instance_valid(Vehicles._host):
		return
	if is_instance_valid(_looks.get(key)) and (fall.is_empty() or int(before.get("id", 0)) != int(fall.id)):
		_looks[key].leave()
		_looks.erase(key)
	if fall.is_empty():
		return
	if not is_instance_valid(_looks.get(key)):
		var look := Look.new()
		Vehicles._host.add_child(look)
		look.build(fall)
		_looks[key] = look
	_looks[key].update(fall)
	hud().news(key, fall, before.is_empty() or int(before.id) != int(fall.id))


func hud() -> CanvasLayer:
	if not is_instance_valid(_hud):
		_hud = Hud.new()
		add_child(_hud)
	return _hud


@rpc("authority", "reliable", "call_remote")
func carrying(crates: int, room: int) -> void:
	if DisplayServer.get_name() != "headless":
		hud().carry(crates, room)
		AudioHooks.play_ui("click")


@rpc("authority", "reliable", "call_remote")
func paid(crates: int, text: String) -> void:
	if DisplayServer.get_name() != "headless":
		hud().paid(crates, text)
		AudioHooks.play_ui("level_up")
