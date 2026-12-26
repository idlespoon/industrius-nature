extends Node

## Anomalies: places where the old network leaks through for a while. Each wild world has one at a time, in a
## new spot every quarter of an hour. Players calm them by holding the ground or by catching loose lights,
## and are paid in Choir Fragments. The server decides everything. The Journal owns this node, so its path is
## the same on every computer.

signal moved

const Story = preload("res://game/quests/story.gd")
const Crafting = preload("res://game/quests/crafting.gd")
const Galaxy = preload("res://game/galaxy.gd")
const Pursuits = preload("res://game/quests/pursuits.gd")
const ENCOUNTER := "res://scenes/enemies/encounter.gd"
const SLOT_SEC := 900.0
const HOLD_RANGE := 10.0
const HOLD_SEC := 40.0
const LIGHTS := 6
const LIGHT_RANGE := 2.6
const CATCH_SEC := 70.0
const SHARE_RANGE := 45.0
const ENEMY_WAVES := [0.05, 0.5]

const SITES := {
	"cinder": {"danger": 1.0, "level": 3, "wave": ["watcher", "watcher", "strider"], "goods": "lunite_ore"},
	"rustfall": {"danger": 1.4, "level": 6, "wave": ["raptor", "raptor", "raider_gunner"], "goods": "cobalt_ore"},
	"nocturne": {"danger": 1.6, "level": 7, "wave": ["syndicate_trooper", "syndicate_trooper", "watcher"], "goods": "cobalt_ore"},
	"frosthollow": {"danger": 1.8, "level": 9, "wave": ["gnasher", "gnasher", "drifter_moth"], "goods": "cryo_crystal"},
	"zephyr": {"danger": 1.9, "level": 10, "wave": ["drifter_moth", "raider_gunner", "drifter_moth"], "goods": "lunite_ore"},
	"glowmire": {"danger": 2.3, "level": 13, "wave": ["void_adept", "gnasher", "gnasher:elite"], "goods": "lumen_resin"},
}

## On every computer: site -> {slot, kind, at (world), lights (world points), left (indexes), charge, done}
var here := {}
var now_override := -1.0
var _camps := {}
var _wait := 0.0
var _waves := {}
var _until := {} # server: site -> seconds left to catch the lights
var _sent := {}


func reset() -> void:
	here.clear()
	_camps.clear()
	_waves.clear()
	_until.clear()
	_sent.clear()


## Every computer needs the enemy camps at the same path. Made together with the other quest places.
func add_camps(hosts: Dictionary) -> void:
	if not ResourceLoader.exists(ENCOUNTER):
		return
	for site: String in SITES:
		var camp: Node3D = load(ENCOUNTER).new()
		camp.name = "AnomalyCamp"
		var none: Array[String] = []
		camp.members = none
		camp.level = int(SITES[site].level)
		camp.wake_range = 230.0
		hosts[site].add_child(camp)
		_camps[site] = camp


func slot_of(site: String) -> int:
	var now := now_override if now_override >= 0.0 else preload("res://game/clock.gd").now()
	return int(now / SLOT_SEC + SITES.keys().find(site) * 0.25)


func seconds_left(site: String) -> float:
	var now := now_override if now_override >= 0.0 else preload("res://game/clock.gd").now()
	var turns := now / SLOT_SEC + SITES.keys().find(site) * 0.25
	return (ceilf(turns) - turns) * SLOT_SEC


func _process(delta: float) -> void:
	if not Journal.active or not Journal._is_server() or Fleet.world == null:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.25
		step(0.25)


## One look at every world.
func step(delta: float) -> void:
	for site: String in SITES:
		var slot := slot_of(site)
		if not here.has(site) or int(here[site].slot) != slot and not _busy(site, slot):
			_open(site, slot)
		var spot: Dictionary = here[site]
		if spot.is_empty() or bool(spot.get("done", true)):
			continue
		var close: Array = _people(spot.at, SHARE_RANGE)
		if str(spot.kind) == "hold":
			_hold(site, spot, close, delta)
		else:
			_catch(site, spot, close, delta)


## An anomaly does not slip away from under somebody who is working on it. It waits one more turn at most.
func _busy(site: String, slot: int) -> bool:
	var spot: Dictionary = here[site]
	return not bool(spot.done) and slot - int(spot.slot) == 1 and not _people(spot.at, SHARE_RANGE).is_empty()


func _people(at: Vector3, reach: float) -> Array:
	return get_tree().get_nodes_in_group("player").filter(func(p: Node3D) -> bool:
		return p.global_position.distance_to(at) < reach and not str(p.character_id).is_empty() and (not p.has_method("is_alive") or p.is_alive()))


func _open(site: String, slot: int) -> void:
	var ground: Node3D = (Fleet.world.get("sites") as Dictionary).get(site) if Fleet.world.get("sites") is Dictionary else null
	here[site] = {"slot": slot, "done": true}
	if ground == null or not ground.has_method("_free_spot"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("anomaly %s %d" % [site, slot])
	var at := Vector3.INF
	for _try in 20:
		at = ground._free_spot(rng, 62.0, 122.0, 0.5)
		if at != Vector3.INF and not _crowded(ground.global_position + at):
			break
	if at == Vector3.INF:
		return
	var base: Vector3 = ground.global_position
	var lights := PackedVector3Array()
	for i in LIGHTS:
		var way := Vector2.from_angle(TAU * i / LIGHTS + rng.randf_range(-0.4, 0.4)) * rng.randf_range(9.0, 24.0)
		var x := at.x + way.x
		var z := at.z + way.y
		lights.append(base + Vector3(x, ground.height(x, z) + 1.0, z))
	here[site] = {"slot": slot, "kind": "hold" if rng.randf() < 0.5 else "catch", "at": base + at, "lights": lights, "left": range(LIGHTS), "charge": 0.0, "done": false, "depth": 0}
	_waves[site] = 0
	_until.erase(site)
	_share(site)


## Not on top of a place of the story.
func _crowded(at: Vector3) -> bool:
	for id: String in Journal.spots:
		if is_instance_valid(Journal.spots[id]) and Journal.spots[id].global_position.distance_to(at) < 16.0:
			return true
	return false


func _hold(site: String, spot: Dictionary, close: Array, delta: float) -> void:
	var inside := close.filter(func(p: Node3D) -> bool: return p.global_position.distance_to(spot.at) < HOLD_RANGE).size()
	var before := float(spot.charge)
	# More people charge it faster. Left alone it fades slowly.
	spot.charge = clampf(before + (delta / HOLD_SEC * (1.0 + 0.35 * (inside - 1)) if inside > 0 else -delta / (HOLD_SEC * 2.0) * (3.0 if _twisted(spot, "hurry") else 1.0)), 0.0, 1.0)
	if inside > 0:
		_set_depth(site, spot, close)
		_send_wave(site, spot)
	if float(spot.charge) >= 1.0:
		_calm(site, spot, close)
	elif spot.charge != before and absf(float(spot.charge) - float(_sent.get(site, 0.0))) > 0.02:
		_share(site)


func _catch(site: String, spot: Dictionary, close: Array, delta: float) -> void:
	var left: Array = spot.left
	for player: Node3D in close:
		for i: int in left.duplicate():
			if player.global_position.distance_to(spot.lights[i]) < LIGHT_RANGE:
				left.erase(i)
				if not _until.has(site):
					_set_depth(site, spot, close)
					_until[site] = 45.0 if _twisted(spot, "hurry") else CATCH_SEC
				spot.charge = float(LIGHTS - left.size()) / LIGHTS
				_send_wave(site, spot)
				_share(site)
	if left.is_empty():
		_calm(site, spot, close)
	elif _until.has(site):
		_until[site] -= delta
		if float(_until[site]) <= 0.0:
			_until.erase(site)
			spot.left = range(LIGHTS)
			spot.charge = 0.0
			_share(site)
			for player: Node in close:
				Journal._tell(str(player.character_id), "info", "The lights scatter", "They come back where they were. Be quicker.")


func _send_wave(site: String, spot: Dictionary) -> void:
	var sent := int(_waves.get(site, 0))
	var steps: Array = ENEMY_WAVES + ([0.75] if int(spot.depth) >= 3 else [])
	if sent >= steps.size() or float(spot.charge) < float(steps[sent]):
		return
	var camp: Node3D = _camps.get(site)
	if not is_instance_valid(camp):
		return
	# The next wave waits until most of the last one is down.
	if sent > 0 and camp._alive.values().filter(func(foe: Variant) -> bool: return is_instance_valid(foe) and foe.health.current > 0.0).size() > 1:
		return
	_waves[site] = sent + 1
	var depth := int(spot.depth)
	var wave: Array = (SITES[site].wave as Array).duplicate()
	if _twisted(spot, "crowd"):
		wave.append_array([wave[0], wave[1]])
	if _twisted(spot, "proud"):
		wave[0] = str(wave[0]).get_slice(":", 0) + ":elite"
	if sent == 2:
		# The third wave is one big one, and a prime at every fifth depth.
		wave = [str(wave[2]).get_slice(":", 0) + (":boss" if depth % 5 == 0 else ":elite"), wave[0]]
	camp.level = int(SITES[site].level) + depth
	for i in wave.size():
		var ring := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + sent * 0.5) / wave.size()) * 17.0
		camp._add(str(wave[i]), (spot.at as Vector3) - camp.global_position + ring)


## The deepest wish among the people who start it counts for everybody. Fixed once the first wave is out.
func _set_depth(site: String, spot: Dictionary, close: Array) -> void:
	if int(_waves.get(site, 0)) > 0:
		return
	var deep := 0
	for player: Node in close:
		deep = maxi(deep, int(Journal.state_of(str(player.character_id)).get("tune", 0)))
	spot["depth"] = deep


func _twisted(spot: Dictionary, id: String) -> bool:
	return int(spot.get("depth", 0)) > 0 and Pursuits.twist() == id


func _calm(site: String, spot: Dictionary, close: Array) -> void:
	spot.done = true
	spot.charge = 1.0
	# Where it was, a door to a rift stays open until the next one begins.
	spot["calmed"] = true
	_share(site)
	var depth := int(spot.get("depth", 0))
	var danger := float(SITES[site].danger) * Pursuits.pay(depth)
	for player: Node in close:
		var cid := str(player.character_id)
		var goods := str(SITES[site].goods)
		var won: PackedStringArray = Journal._reward(cid, {"xp": roundi(130 * danger), "credits": roundi(70 * danger), "items": [["choir_fragment", 1 + roundi(float(SITES[site].danger) + depth * 0.4)], [goods, 3 + depth]] + ([[Journal.Professions.PRISM, 1 + int(depth / 5.0)]] if depth > 0 else []), "rep": {"wayfinders": 12 + depth * 2}}, false)
		if depth > 0:
			var piece := Pursuits.gear(depth, int(player.level))
			if not piece.is_empty() and player.has_node("Kit"):
				player.get_node("Kit").grant({"gear": [piece]})
				won.append("%s %s" % [Journal.Quality.NAMES[int(piece.quality)], Story.item_name(str(piece.id))])
			var state: Dictionary = Journal.state_of(cid)
			# Coming along to a depth far below one's own opens the next step only.
			if depth > int(state.get("depth", 0)):
				state["depth"] = int(state.get("depth", 0)) + 1
				won.append("Depth %d is open" % mini(Pursuits.MAX_DEPTH, int(state.depth) + 1))
		Journal._tell(cid, "found", "Anomaly calmed" if depth == 0 else "Depth %d calmed" % depth, ", ".join(won))
		Journal.event(player, "anomaly", site)


# --- sharing with the players --------------------------------------------------------------------

func _share(site: String) -> void:
	_sent[site] = float(here[site].get("charge", 0.0))
	moved.emit()
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		for peer_id in multiplayer.get_peers():
			_receive.rpc_id(peer_id, site, here[site])


## For somebody who has just joined.
func send_all(peer_id: int) -> void:
	for site: String in here:
		if here[site].has("at"):
			_receive.rpc_id(peer_id, site, here[site])


@rpc("authority", "reliable", "call_remote")
func _receive(site: String, spot: Dictionary) -> void:
	here[site] = spot
	moved.emit()
