extends SceneTree

## Fights that belong to a story: they wake when they should, on open ground, in waves, and only a win counts.

const Guards = preload("res://game/quests/guards.gd")
const GROUND_LAYER := 1

var _failures := 0
var _journal: Node
var _guards: Node
var _player: Node3D


func _initialize() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL ", what)


func _run() -> void:
	await process_frame
	_journal = root.get_node("Journal")
	_guards = _journal.guardians
	change_scene_to_file("res://scenes/world/galaxy.tscn")
	for i in 60:
		await physics_frame
	_journal.set_process(false)
	_guards.set_process(false)
	_player = load("res://scenes/player/player.tscn").instantiate()
	_player.owner_peer_id = 10
	_player.character_id = "p"
	current_scene.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	await physics_frame
	_test_choices()
	for id: String in Guards.GUARDS:
		await _test_guard(id)
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _test_choices() -> void:
	var classes: Dictionary = load("res://game/combat/abilities.gd").CLASSES
	var weapons: Dictionary = load("res://game/combat/arsenal.gd").WEAPONS
	for qid: String in Guards.CHOICES:
		for id: String in classes:
			var arms: Array = Guards.choices(qid, id)
			_check(Guards.CHOICES[qid].has(id) and arms.size() == 3, "%s has three weapons to choose from" % id)
			for arm: String in arms:
				_check(weapons.has(arm) and int(weapons[arm].tier) <= 2, "%s is a weapon for a beginner" % arm)
				_check(not classes[id].loadout.has(arm), "%s does not start with the %s" % [id, arm])


## The quest and the stage that ask for this fight.
func _goal(id: String) -> Array:
	for qid: String in _journal.Story.QUESTS:
		var stages: Array = _journal.Story.QUESTS[qid].stages
		for at in stages.size():
			for do: Dictionary in stages[at].do:
				if str(do.type) == "guard" and str(do.target) == id:
					return [qid, at]
	return []


func _foes(id: String) -> Array:
	return _guards._camps[id]._alive.values().filter(func(foe: Variant) -> bool: return is_instance_valid(foe) and foe.health.current > 0.0)


func _hurt(foe: Node, share: float) -> void:
	foe.health.current = float(foe.health.current) * (1.0 - share)


func _drop(id: String) -> void:
	for foe: Node in _foes(id):
		foe.health.current = 0.0
		_guards._camps[id].member_died(foe)
		foe.queue_free()


func _test_guard(id: String) -> void:
	var spec: Dictionary = Guards.GUARDS[id]
	var place: Vector3 = _guards.place_of(id)
	var state: Dictionary = _journal.state_of("p")
	state.active.clear()
	state.done.clear()
	_check(_journal.spots.has(spec.spot), id + " belongs to a place")
	var spot: Vector3 = _journal.spots[spec.spot].global_position
	print("%s at %s, its place at %s" % [id, place, spot])
	_player.global_position = place + Vector3(0, 0.5, float(spec.reach) * 0.6)
	_guards.step(0.3)
	_check(not _guards.fights.has(id), id + " sleeps while nobody has the goal")
	var goal := _goal(id)
	var woken := spec.has("woken")
	_check(goal.is_empty() == woken, id + " is either a goal or a surprise")
	if woken:
		_guards.used("ind_log")
		_check(not _guards.fights.has(id), id + " waits for the right place")
		_guards.used(str(spec.woken))
	else:
		_journal._enter_stage("p", goal[0], goal[1])
		_guards.step(0.3)
	_check(_guards.fights.has(id), id + " wakes")
	_check(_foes(id).is_empty(), id + " gives a moment to get ready")
	# Everybody leaves: it ends, and it starts afresh for whoever comes back.
	_guards.step(float(spec.delay) + 0.1)
	var first: Array = spec.waves[0]
	_check(_foes(id).size() == (first[1] as Array).size(), "%s: the first wave comes, %d" % [id, _foes(id).size()])
	_player.global_position = place + Vector3(0, 500, 0)
	_guards.step(0.3)
	await physics_frame
	_check(_foes(id).is_empty() and not _guards.fights.has(id), id + " ends when nobody is there")
	_check(woken or int(state.active[goal[0]].have[0]) == 0, id + " is not won by running away")
	_player.global_position = place + Vector3(0, 0.5, float(spec.reach) * 0.6)
	if woken:
		_guards.wake(id)
	_guards.step(0.3)
	_guards.step(float(spec.delay) + 0.1)
	var neighbour: Node3D = _guards._camps[id]._make(9999, "watcher", "normal", 1, Vector3.ZERO)
	var yard := Node3D.new()
	root.add_child(yard)
	yard.global_position = place + Vector3(12, 2, 0)
	yard.add_child(neighbour)
	neighbour.global_position = yard.global_position
	_guards.step(0.3)
	_check(neighbour.calm and not _foes(id)[0].calm, id + ": other camps keep out of it")
	for i in (spec.waves as Array).size():
		var wave: Array = spec.waves[i]
		_check(_foes(id).size() >= (wave[1] as Array).size(), "%s: wave %d is there" % [id, i + 1])
		for foe: Node3D in _foes(id):
			_check(_stands(foe), "%s: %s stands on open ground at %s" % [id, foe.kind_id, foe.global_position])
		if i + 1 < (spec.waves as Array).size():
			var before := _foes(id).size()
			_guards.step(0.3)
			_check(_foes(id).size() == before, id + ": the next wave waits")
			for foe: Node in _foes(id):
				_hurt(foe, 0.75)
			_guards.step(0.3)
		_check(woken or int(state.active[goal[0]].have[0]) == 0, id + " is not won yet")
	# One of them falls into a hole: it comes back instead of leaving the fight without an end.
	var lost: Node3D = _foes(id)[0]
	lost.global_position = place + Vector3(3.0, -12.0, 3.0)
	_guards.step(0.3)
	_check(lost.global_position.y > place.y - 5.0, "%s: whoever falls comes back, to %s" % [id, lost.global_position])
	_drop(id)
	_guards.step(0.3)
	_check(not _guards.fights.has(id), id + " is over")
	_check(not neighbour.calm, id + ": and wake up again afterwards")
	yard.free()
	if not woken:
		_check(int(state.active[goal[0]].stage) == int(goal[1]) + 1, id + " counts when it is won")
	_guards.step(0.3)
	_check(not _guards.fights.has(id), id + " does not come back for somebody who won")
	await physics_frame


## Not inside anything, and with a floor close below.
func _stands(foe: Node3D) -> bool:
	var space := foe.get_world_3d().direct_space_state
	var ball := PhysicsShapeQueryParameters3D.new()
	ball.shape = SphereShape3D.new()
	ball.shape.radius = 0.3
	ball.transform.origin = foe.global_position + Vector3.UP * 0.8
	ball.collision_mask = GROUND_LAYER
	var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(foe.global_position + Vector3.UP * 0.5, foe.global_position + Vector3.DOWN * 4.0, GROUND_LAYER))
	return space.intersect_shape(ball, 1).is_empty() and not down.is_empty()
