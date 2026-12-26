extends SceneTree

## A ship on its pad stays still whatever the pilot does, and the jump and engine effects follow the ship.

var failed := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failed += 1


class Hull extends Node3D:
	pass


func _initialize() -> void:
	await process_frame
	var fleet := root.get_node("Fleet")
	var world := Node3D.new()
	root.add_child(world)
	fleet.ships.clear()
	var data: Dictionary = fleet.create_ship("ann", "Test")
	data.pilot = 7
	fleet.apply_pilot_input(7, Vector3(1, 1, 1), 1.0, true, true)
	_check(data.stick == Vector3.ZERO and float(data.throttle) == 0.0 and not data.boost and not data.firing, "the server ignores the stick, throttle, boost and guns on a pad")
	for _i in 60:
		fleet.step_ship(data, 1.0 / 30.0)
	_check(float(data.speed) == 0.0 and data.rot == Quaternion.IDENTITY, "a docked ship does not move or turn")
	for order in ["land", "course", "salvage", "jump"]:
		_check(not str(fleet._order(data, order, "cinder")).is_empty(), "%s is refused on a pad" % order)
	data.mode = fleet.FLYING
	fleet.apply_pilot_input(7, Vector3(1, 0, 0), 0.7, true, false)
	_check(data.stick.x == 1.0 and is_equal_approx(data.throttle, 0.7) and data.boost, "in flight they work")
	var view: Node = load("res://scenes/space/space_view.gd").new()
	view.slot = 99
	var holder := Hull.new()
	root.add_child(holder)
	view._add_thrusters(holder, 12.0, Color.CYAN)
	var flame: Node3D = holder.get_meta("flames")[0]
	var seen := {}
	for row: Array in [["docked at full throttle", {"slot": 1, "mode": "docked", "throttle": 1.0}], ["no throttle", {"slot": 1, "mode": "flying", "throttle": 0.0, "speed": 300.0}], ["half", {"slot": 1, "mode": "flying", "throttle": 0.5}], ["full", {"slot": 1, "mode": "flying", "throttle": 1.0}], ["boost", {"slot": 1, "mode": "flying", "throttle": 1.0, "boost": true}], ["raider at rest", {"speed": 0.0}], ["raider in a hurry", {"speed": 130.0}]]:
		var power: float = view._power(row[1])
		holder.set_meta("burn", power)
		view._burn(holder, power)
		seen[row[0]] = flame.scale.y if flame.visible else 0.0
	_check(seen["docked at full throttle"] == 0.0 and seen["no throttle"] == 0.0 and seen["raider at rest"] == 0.0, "no flames on a pad or without throttle")
	_check(seen.half > 0.4 and seen.full > seen.half and seen.boost > seen.full and seen["raider in a hurry"] > 0.9, "flames grow with the throttle and more with boost: %s" % seen)
	view.free()
	var code := FileAccess.get_file_as_string("res://scenes/space/shaders/sky.gdshader").get_slice("if (warp > 0.001)", 1).get_slice("float up =", 0)
	_check(code.contains("EYEDIR") and not code.contains("d.z") and not code.contains("d.x"), "the jump streams from the ship's nose, not from a point in the star system")
	fleet.ships.clear()
	print("OK" if failed == 0 else "FAIL %d checks" % failed)
	quit(1 if failed else 0)
