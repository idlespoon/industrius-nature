extends SceneTree

## The energy blade as players see it: hilt only, growing when the server says it is lit, and shrinking again.
## Runs the drawing node directly, because tests have no window.

const BladeLight = preload("res://scenes/combat/blade_light.gd")

class Holder extends Node3D:
	var held_def := ""
	var combat_flags := 0

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for id: String in ["arc_blade_azure", "arc_blade_verdant", "arc_blade_violet", "arc_blade_solar", "arc_blade_crimson", "arc_staff"]:
		var holder := Holder.new()
		root.add_child(holder)
		var light := BladeLight.new()
		light.player = holder
		holder.add_child(light)
		await _frames(2)
		var model := _hold(holder, id)
		await _frames(2)
		var core := model.get_node("Core") as MeshInstance3D
		var full: Transform3D = core.get_meta("full")
		var lamp := model.find_child("OmniLight3D*", true, false) as OmniLight3D
		_check(not core.visible and not lamp.visible, "%s starts as a hilt" % id)
		holder.combat_flags = BladeLight.LIT | 64
		for i in 60:
			light._process(0.02)
		_check(core.visible and lamp.visible and core.transform.is_equal_approx(full), "%s lights up to its full length" % id)
		holder.combat_flags = 0
		light._process(0.02)
		_check(core.visible and core.scale.y < 1.0, "%s shrinks back" % id)
		for i in 60:
			light._process(0.02)
		_check(not core.visible, "%s goes out" % id)
		# Switching weapons and joining somebody who is already fighting.
		model.free()
		_hold(holder, "shock_baton")
		await _frames(2)
		holder.get_node("HeldItem").free()
		holder.combat_flags = BladeLight.LIT
		var again := _hold(holder, id)
		await _frames(1)
		_check((again.get_node("Core") as MeshInstance3D).visible, "%s is lit at once in the hand of a fighter" % id)
		holder.free()
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _hold(holder: Holder, id: String) -> Node3D:
	var model: Node3D = load("res://art/weapons/%s.tscn" % id).instantiate()
	model.name = "HeldItem"
	model.set_meta("held_id", id)
	holder.held_def = id
	# The game adds what is held without an owner, so names are found across owners.
	holder.add_child(model)
	return model


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(condition: bool, message: String) -> void:
	print(("PASS " if condition else "FAIL ") + message)
	if not condition:
		_failures += 1
