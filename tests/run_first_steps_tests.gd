extends SceneTree

## The guide of the first minutes: the usual start, and a class that has a home world.

var _failed := 0
var _count := 0


class Kit extends Node:
	var granted := []


class Person extends Node3D:
	var _kit := Kit.new()
	var class_id := "survivor"
	var level := 1
	var xp := 0


func _check(ok: bool, what: String) -> void:
	_count += 1
	if not ok:
		_failed += 1
		print("FAIL ", what)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var session: Node = root.get_node("Session")
	session.character_id = "guide-%d" % Time.get_ticks_usec()
	var homes: GDScript = load("res://game/class_homes.gd")
	var real: Dictionary = homes.HOMES.duplicate(true)
	for id: String in real:
		var known: Dictionary = load("res://game/combat/abilities.gd").CLASSES
		_check(known.has(id), "%s is a class" % id)
		_check(load("res://game/galaxy.gd").SITES.has(str(real[id].site)), "the home of %s is a landing site" % id)
		_check(str(real[id].line).length() < 90 and not str(real[id].world).is_empty(), "%s has a name and a short line" % id)
	var guide: CanvasLayer = _guide()
	_check(guide._steps.size() == 10 and str(guide._steps[0].id) == "move", "everybody starts with the usual steps")
	guide._player.class_id = "vanguard"
	guide._player._kit.granted = ["vanguard"]
	homes.HOMES = {}
	guide._follow_class()
	_check(guide._steps.size() == 10, "a class without a home world keeps them")
	homes.HOMES = {"vanguard": {"site": "cinder", "world": "Test", "line": "Test.", "steps": [
		{"id": "arrive", "key": "{move_forward}", "text": "Walk to the gate.", "done": "walked"},
		{"id": "drill", "key": "{power_1}", "text": "Use your first power.", "done": "power"}], "then": ["bag", "seat"]}}
	guide._follow_class()
	var ids: Array = guide._steps.map(func(step: Dictionary) -> String: return str(step.id))
	_check(ids == ["arrive", "drill", "bag", "seat"], "a home world brings its own steps, then the usual ones it asks for: %s" % [ids])
	_check(guide._text.text == "Walk to the gate." and guide._count.text == "1 / 4", "and the first of them is shown")
	guide._walked = 10.0
	_check((guide._steps[0].done as Callable).call() and not (guide._steps[1].done as Callable).call(), "a step is done when the player has done it")
	for step: Dictionary in guide._steps:
		(step.done as Callable).call()
	guide._player.class_id = "medic"
	guide._follow_class()
	_check(guide._steps.size() == 4, "changing class later does not start it again")
	homes.HOMES = real
	print("OK" if _failed == 0 else "FAIL")
	print("first steps checks=%d failed=%d" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func _guide() -> CanvasLayer:
	var person := Person.new()
	person.add_child(person._kit)
	root.add_child(person)
	var guide: CanvasLayer = load("res://scenes/ui/first_steps.gd").new()
	guide.setup(person)
	root.add_child(guide)
	guide.set_process(false)
	return guide
