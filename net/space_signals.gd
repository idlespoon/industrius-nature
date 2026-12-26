extends Node

## Things to find in open space: wrecks, drifting caches, distress calls and five lost ships.
## The server decides where they are and what they hold; clients only draw and mark them.

const Galaxy = preload("res://game/galaxy.gd")
const Market = preload("res://game/market.gd")

## Server only, for quests and tests.
signal salvaged(ship_slot: int, system: String, kind: String, id: String)

const REACH := 260.0
const LOSE_REACH := 340.0
const MAX_SPEED := 90.0
const PER_SYSTEM := 3
const RESPAWN_SEC := 300.0
const SIGNAL_RANGE := 9000.0
const NAME_RANGE := 2500.0

const KINDS := {
	"wreck": {"title": "Drifting wreck", "verb": "Salvage the wreck", "sec": 6.0, "models": ["Spitfire", "Striker", "Dispatcher"], "size": 62.0},
	"cache": {"title": "Sealed cache", "verb": "Open the cache", "sec": 3.0, "models": ["Pancake"], "size": 20.0},
	"distress": {"title": "Distress call", "verb": "Answer the call", "sec": 5.0, "models": ["Dispatcher"], "size": 66.0},
	"lost": {"title": "Silent ship", "verb": "Recover the ship's log", "sec": 8.0, "models": ["Imperial"], "size": 170.0},
}

## One lost ship in every system. Together their logs tell where the first fleet went.
const LOST := {
	"halcyon": {"name": "The Long Morning", "at": Vector3(-900, 1500, -5200), "log": "Day 1. Five ships, nine thousand sleepers. We wake the crews in shifts and wave to each other through the glass. Somebody painted a sunrise in the mess. It never moves, and nobody minds."},
	"kestrel": {"name": "The Patient Hand", "at": Vector3(-3300, 1300, -5600), "log": "Day 212. Something answered before we called. It asked how many of us were asleep. The captain gave a number. It asked whether they were dreaming."},
	"vesper": {"name": "The Quiet Orchard", "at": Vector3(3600, -1400, -5200), "log": "Day 340. We opened the sleepers' ward to check the noise. They hum. All of them, the same four notes, and the ice on the inside of the hull has grown in time with it."},
	"tidewater": {"name": "The Kind Stranger", "at": Vector3(-3500, 1500, -4700), "log": "Day 341. The Orchard has gone dark and I can still hear her. I put my sleepers down on the ocean world, where it is loud. If you find this, do not follow the song. If you must, bring somebody who sings badly."},
	"ashmere": {"name": "The Last to Leave", "at": Vector3(1900, 1700, -7400), "log": "Day 400. They were never taken. They were asked, and they said yes. I stayed to write that down. The sunrise in the mess has moved. It is higher now."},
}

var fleet: Node
var found := {} # id -> {system, kind, pos, model, turn}
var _wait := {} # system -> Array of seconds until another signal
var _filled := {}
var _next_id := 1
var _rng := RandomNumberGenerator.new()


func setup(owner_fleet: Node) -> void:
	fleet = owner_fleet
	_rng.randomize()


func reset() -> void:
	found.clear()
	_wait.clear()
	_filled.clear()


func title(entry: Dictionary) -> String:
	return str(LOST[str(entry.system)].name) if str(entry.kind) == "lost" else str(KINDS[str(entry.kind)].title)


## Signals this ship can still use. A lost ship's log is recovered once for each ship.
func open_to(data: Dictionary) -> Array:
	var list := []
	for id: String in found:
		var entry: Dictionary = found[id]
		if str(entry.system) == str(data.system) and not (str(entry.kind) == "lost" and str(data.system) in data.get("logs", [])):
			list.append(id)
	return list


func nearest(data: Dictionary, reach := REACH) -> String:
	var best := ""
	for id: String in open_to(data):
		var d: float = (found[id].pos as Vector3).distance_to(data.pos)
		if d < reach:
			reach = d
			best = id
	return best


# --- server ------------------------------------------------------------------------------------

func fill(system: String) -> void:
	if _filled.has(system):
		return
	_filled[system] = true
	_wait[system] = []
	if LOST.has(system):
		found["lost_" + system] = {"system": system, "kind": "lost", "pos": LOST[system].at * Galaxy.WIDE, "model": "Imperial", "turn": Quaternion(Vector3(0.4, 0.8, 0.3).normalized(), 1.1)}
	for i in PER_SYSTEM:
		add(system, ["wreck", "cache", "distress"][i % 3])


func add(system: String, kind: String, at := Vector3.INF) -> String:
	var id := "s%d" % _next_id
	_next_id += 1
	var models: Array = KINDS[kind].models
	found[id] = {
		"system": system, "kind": kind, "pos": at if at.is_finite() else _open_spot(system), "model": models[_rng.randi() % models.size()],
		"turn": Quaternion(Vector3(_rng.randf_range(-1, 1), 1, _rng.randf_range(-1, 1)).normalized(), _rng.randf() * TAU),
		"trap": _rng.randf() < 0.5,
	}
	return id


## Away from planets and rocks, somewhere a pilot passes on the way to another place.
func _open_spot(system: String) -> Vector3:
	var at := Vector3.ZERO
	for _try in 40:
		var ends: Array = Galaxy.SYSTEMS[system].bodies.keys().map(func(id: String) -> Vector3: return Galaxy.orbit_point(system, id))
		ends.append(Galaxy.arrival_point(system, 0))
		at = ends[_rng.randi() % ends.size()].lerp(ends[_rng.randi() % ends.size()], _rng.randf_range(0.1, 0.9))
		at += Vector3(_rng.randf_range(-1600, 1600), _rng.randf_range(-700, 900), _rng.randf_range(-1600, 1600))
		var clear := true
		var bodies: Dictionary = Galaxy.SYSTEMS[system].bodies
		for id: String in bodies:
			if at.distance_to(bodies[id].at) < float(bodies[id].radius) * 1.4 + 420.0:
				clear = false
		for id: String in found:
			if str(found[id].system) == system and at.distance_to(found[id].pos) < 700.0:
				clear = false
		if clear:
			break
	return at


func step(delta: float) -> void:
	var changed := false
	var busy := {}
	for slot: int in fleet.ships:
		var data: Dictionary = fleet.ships[slot]
		if str(data.mode) != "flying":
			data.erase("work")
			continue
		var system := str(data.system)
		if not _filled.has(system):
			fill(system)
			changed = true
		busy[system] = true
		if data.has("work"):
			_work(data, delta)
	for system: String in busy:
		var waits: Array = _wait[system]
		for i in range(waits.size() - 1, -1, -1):
			waits[i] = float(waits[i]) - delta
			if float(waits[i]) <= 0.0:
				waits.remove_at(i)
				add(system, ["wreck", "wreck", "cache", "distress"][_rng.randi() % 4])
				changed = true
	if changed:
		_send()


## The pilot's order. Empty text when the drone is on its way.
func start(data: Dictionary) -> String:
	if data.has("work"):
		return "The drone is already out."
	var id := nearest(data)
	if id.is_empty():
		return "Nothing within reach of the drone. Fly closer to a signal."
	if float(data.speed) > MAX_SPEED:
		return "Slow down below %d to launch the drone." % int(MAX_SPEED)
	var entry: Dictionary = found[id]
	data.course = ""
	data.work = {"id": id, "left": float(KINDS[str(entry.kind)].sec)}
	if str(entry.kind) == "distress" and bool(entry.get("trap", false)) and not bool(entry.get("sprung", false)):
		entry.sprung = true
		for side in [-1.0, 1.0]:
			fleet.combat.spawn_raider(str(data.system), (entry.pos as Vector3) + Vector3(side * 420.0, 120.0, -320.0))
		fleet._event(data, "alert", "It is a trap. Raiders closing in.")
	else:
		fleet._event(data, "drone", "Drone away. Stay close to %s." % title(entry))
	return ""


func _work(data: Dictionary, delta: float) -> void:
	var id := str(data.work.id)
	if not found.has(id):
		data.erase("work")
		fleet._broadcast()
		return
	var entry: Dictionary = found[id]
	if (data.pos as Vector3).distance_to(entry.pos) > LOSE_REACH:
		data.erase("work")
		fleet._event(data, "alert", "Too far away. The drone came back empty.")
		fleet._broadcast()
		return
	data.work.left = float(data.work.left) - delta
	if float(data.work.left) > 0.0:
		return
	data.erase("work")
	_reward(id, entry, data)
	fleet._broadcast()
	Persist.mark_world_dirty()


func _reward(id: String, entry: Dictionary, data: Dictionary) -> void:
	var system := str(entry.system)
	var kind := str(entry.kind)
	var risk := int(Galaxy.SYSTEMS[system].pirates)
	match kind:
		"wreck":
			fleet.combat._load_cargo(data, "scrap_metal", 4 + _rng.randi() % 4)
			fleet.combat._load_cargo(data, ["circuit_board", "steel_component", "copper_wire"][_rng.randi() % 3], 1 + _rng.randi() % 2)
			_freight(data, ["refined_metal", "coolant", "machine_parts"][_rng.randi() % 3], 1 + _rng.randi() % 2)
			_crew(data, 0, 15, "")
		"cache":
			var credits := 25 + 15 * risk + _rng.randi() % 30
			data.fuel = minf(Galaxy.MAX_FUEL, float(data.fuel) + 15.0)
			_crew(data, credits, 10, "The cache held %d credits and a fuel cell." % credits)
		"distress":
			if bool(entry.get("trap", false)):
				_freight(data, "medicine", 2)
				_crew(data, 40 + 20 * risk, 30, "The bait was real cargo. It is yours now.")
			else:
				_crew(data, 90 + 25 * risk, 40, "Their engine is running again. The crew sent %d credits." % (90 + 25 * risk))
		"lost":
			_recover_log(system, data)
			salvaged.emit(int(data.slot), system, kind, id)
			return
	found.erase(id)
	(_wait[system] as Array).append(RESPAWN_SEC)
	_send()
	salvaged.emit(int(data.slot), system, kind, id)


func _recover_log(system: String, data: Dictionary) -> void:
	var logs: Array = data.get("logs", [])
	if system in logs:
		return
	logs.append(system)
	data.logs = logs
	_freight(data, "relics", 1)
	_crew(data, 100, 80, "%s, log recovered. %d of %d lost ships found." % [LOST[system].name, logs.size(), LOST.size()])
	if logs.size() == LOST.size():
		_crew(data, 1500, 400, "You found the whole first fleet. Meridian pays 1500 credits for the five logs.")
	for node in _aboard(data):
		if fleet._remote(int(node.owner_peer_id)):
			_show_log.rpc_id(int(node.owner_peer_id), system, logs.size())


func _freight(data: Dictionary, good: String, qty: int) -> void:
	var room: int = fleet.freight_room(data) - Market.freight_used(data.cargo)
	var taken := mini(qty, room)
	if taken <= 0:
		fleet._event(data, "alert", "No room for %s in the freight hold." % Market.GOODS[good].name)
		return
	data.cargo[good] = int(data.cargo.get(good, 0)) + taken
	fleet._event(data, "cargo", "+%d %s to freight" % [taken, Market.GOODS[good].name])


func _aboard(data: Dictionary) -> Array:
	return fleet.get_tree().get_nodes_in_group("player").filter(func(node: Node3D) -> bool: return Galaxy.ship_slot_at(node.global_position) == int(data.slot))


func _crew(data: Dictionary, credits: int, xp: int, text: String) -> void:
	for node in _aboard(data):
		var peer_id := int(node.owner_peer_id)
		if credits > 0:
			Economy.add_credits(peer_id, credits)
			node._push_credits()
		node.server_add_xp(xp)
		if not text.is_empty():
			fleet.tell(peer_id, text)
	if not text.is_empty():
		fleet._event(data, "cargo", text)


# --- telling clients ---------------------------------------------------------------------------

func _rows() -> Array:
	var rows := []
	for id: String in found:
		var entry: Dictionary = found[id]
		rows.append([id, entry.system, entry.kind, entry.pos, entry.model, entry.turn])
	return rows


func sync_peer(peer_id: int) -> void:
	if fleet._remote(peer_id):
		_receive_signals.rpc_id(peer_id, _rows())


func _send() -> void:
	if fleet._online():
		_receive_signals.rpc(_rows())


@rpc("authority", "reliable", "call_remote")
func _receive_signals(rows: Array) -> void:
	found.clear()
	for row: Array in rows:
		found[str(row[0])] = {"system": row[1], "kind": row[2], "pos": row[3], "model": row[4], "turn": row[5]}


signal log_found(system: String, count: int)

@rpc("authority", "reliable", "call_remote")
func _show_log(system: String, count: int) -> void:
	log_found.emit(system, count)
