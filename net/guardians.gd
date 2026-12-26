extends Node

## Runs the fights of game/quests/guards.gd on the server. A fight ends when everybody has left or fallen, and
## starts again when somebody with the goal comes back. Everyone near enough with the goal is paid for a win.
## The Journal owns this node.

const Guards = preload("res://game/quests/guards.gd")
const Galaxy = preload("res://game/galaxy.gd")
const ENCOUNTER := "res://scenes/enemies/encounter.gd"
const SHARE_RANGE := 45.0
const STAY_RANGE := 70.0
## Guards know where the thief is. Whoever ends up this far below or away cannot get back by itself.
const NOTICE_RANGE := 45.0
const LOST_BELOW := 5.0
const LOST_AWAY := 42.0

var _camps := {}
## guard -> {wait: seconds until the first wave, sent: waves so far, health: what the last wave had}
var fights := {}
var _tick := 0.0


func reset() -> void:
	_camps.clear()
	fights.clear()


## Every computer needs the camps at the same path. Made together with the other quest places.
func add_places(places: Node) -> void:
	if not ResourceLoader.exists(ENCOUNTER):
		return
	for id: String in Guards.GUARDS:
		var spec: Dictionary = Guards.GUARDS[id]
		var camp: Node3D = load(ENCOUNTER).new()
		camp.name = "Guard_" + id
		var none: Array[String] = []
		camp.members = none
		camp.level = int(spec.level)
		camp.wake_range = STAY_RANGE
		var spot: Dictionary = Journal.Story.SPOTS[spec.spot]
		places._put(camp, str(spec.site), [] if spec.has("at") else [str(spec.spot)], spec.get("at", spot.at), float(spec.get("y", spot.get("y", 2.0))))
		places._hosts[spec.site].add_child(camp)
		_camps[id] = camp


func place_of(id: String) -> Vector3:
	return _camps[id].global_position if is_instance_valid(_camps.get(id)) else Vector3.INF


## Someone used a spot for the first time.
func used(spot: String) -> void:
	for id: String in Guards.GUARDS:
		if str(Guards.GUARDS[id].get("woken", "")) == spot:
			wake(id)


func wake(id: String) -> void:
	if fights.has(id) or not is_instance_valid(_camps.get(id)):
		return
	fights[id] = {"wait": float(Guards.GUARDS[id].delay), "sent": 0, "health": 0.0, "hushed": []}


func _process(delta: float) -> void:
	if _camps.is_empty() or not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	_tick += delta
	if _tick >= 0.25:
		step(_tick)
		_tick = 0.0


func step(delta: float) -> void:
	for id: String in _camps:
		if not is_instance_valid(_camps[id]):
			continue
		if not fights.has(id) and _near(id, float(Guards.GUARDS[id].reach)).any(func(player: Node) -> bool: return _wants(player, id)):
			wake(id)
		if fights.has(id):
			_run(id, fights[id], delta)


func _run(id: String, fight: Dictionary, delta: float) -> void:
	var spec: Dictionary = Guards.GUARDS[id]
	var camp: Node3D = _camps[id]
	var close := _near(id, STAY_RANGE)
	if close.is_empty():
		_clear(camp)
		_over(id)
		return
	if float(fight.wait) > 0.0:
		fight.wait = float(fight.wait) - delta
		if float(fight.wait) > 0.0:
			return
		for player: Node in close:
			Journal._tell(str(player.character_id), "danger", str(spec.title), str(spec.text))
	_hush(id, fight)
	var waves: Array = spec.waves
	_bring_back(camp)
	var left := living(id)
	if int(fight.sent) < waves.size():
		var wave: Array = waves[fight.sent]
		if int(fight.sent) > 0 and left > float(fight.health) * float(wave[0]):
			return
		fight.sent = int(fight.sent) + 1
		var foes: Array = wave[1]
		var from: Vector2 = wave[3] if wave.size() > 3 else Vector2.ZERO
		for i in foes.size():
			var ring := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + int(fight.sent) * 0.5) / foes.size()) * float(wave[2])
			camp._add(str(foes[i]), Vector3(from.x, 0.0, from.y) + ring)
			var foe: Node3D = camp._alive[camp._next]
			foe.aggro_range = maxf(foe.aggro_range, NOTICE_RANGE)
			foe.leash_range = STAY_RANGE
			foe.set_meta("came_in", foe.global_position)
		fight.health = living(id)
	elif left <= 0.0:
		_over(id)
		for player: Node in close:
			if (player as Node3D).global_position.distance_to(camp.global_position) < SHARE_RANGE:
				Journal.event(player, "guard", id)


## Other camps nearby keep out of it, unless somebody shoots them. Two fights at once are more than a newcomer can win.
func _hush(id: String, fight: Dictionary) -> void:
	var camp: Node3D = _camps[id]
	for foe: Node in get_tree().get_nodes_in_group("enemy"):
		if "calm" in foe and not foe.calm and foe.get_parent() not in _camps.values() and (foe as Node3D).global_position.distance_to(camp.global_position) < STAY_RANGE:
			foe.calm = true
			fight.hushed.append(foe)


func _over(id: String) -> void:
	for foe: Variant in fights[id].hushed:
		if is_instance_valid(foe):
			foe.calm = false
	fights.erase(id)


## Nobody may be left in a gorge where no player can finish the fight.
func _bring_back(camp: Node3D) -> void:
	for foe: Variant in camp._alive.values():
		if not is_instance_valid(foe) or foe.health.current <= 0.0 or not foe.has_meta("came_in"):
			continue
		var way: Vector3 = foe.global_position - camp.global_position
		if way.y < -LOST_BELOW or Vector2(way.x, way.z).length() > LOST_AWAY:
			foe.global_position = foe.get_meta("came_in")
			foe.velocity = Vector3.ZERO


## Health of everyone who still stands.
func living(id: String) -> float:
	var out := 0.0
	for foe: Variant in _camps[id]._alive.values():
		if is_instance_valid(foe) and foe.health.current > 0.0:
			out += float(foe.health.current)
	return out


func _clear(camp: Node3D) -> void:
	for foe: Variant in camp._alive.values():
		if is_instance_valid(foe):
			foe.queue_free()
	camp._alive.clear()


func _near(id: String, reach: float) -> Array:
	return get_tree().get_nodes_in_group("player").filter(func(player: Node3D) -> bool:
		return not str(player.character_id).is_empty() and player.is_alive() and player.global_position.distance_to(_camps[id].global_position) < reach)


func _wants(player: Node, id: String) -> bool:
	var state: Dictionary = Journal.state_of(str(player.character_id))
	for qid: String in state.active:
		var goals: Array = Journal.current_stage(state, qid).get("do", [])
		for i in goals.size():
			if str(goals[i].type) == "guard" and str(goals[i].target) == id and int(state.active[qid].have[i]) < int(goals[i].need):
				return true
	return false
