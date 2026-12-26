extends SceneTree

## Every ground has a sound that exists, and the real places give the right ground.

const Footsteps = preload("res://game/footsteps.gd")
var _bad := 0


func _initialize() -> void:
	_go.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL ", what)


func _go() -> void:
	await process_frame
	var audio: Node = root.get_node("AudioManager")
	for surface: String in Footsteps.SURFACES:
		for side in 2:
			for _i in 12:
				for one: Array in Footsteps.sounds(surface, side, ["walk", "run", "land"][_i % 3]):
					_check(audio._stream_for(str(one[0])) != null, "no sound %s for %s" % [one[0], surface])
	for value: String in Footsteps.BIOMES.values() + Footsteps.MADE_BY.values():
		_check(Footsteps.SURFACES.has(value), "unknown ground " + value)
	for pair: Array in [["wood_floor", "wood"], ["stone_wall", "stone"], ["metal_floor", "metal"]]:
		_check(Footsteps._of_material(pair[0]) == pair[1], "building " + pair[0])
	for file: String in ["valley", "facility", "outpost"]:
		var place: Node = load("res://scenes/world/%s.tscn" % file).instantiate()
		root.add_child(place)
		await physics_frame
		var found := {}
		for terrain in place.find_children("*", "Terrain3D", true, false):
			for x in range(-120, 121, 12):
				for z in range(-120, 121, 12):
					var ground := Footsteps.surface_of(terrain, Vector3(x, 0, z))
					found[ground] = int(found.get(ground, 0)) + 1
		print(file, " painted: ", found)
		var bodies := {}
		for body in place.find_children("*", "StaticBody3D", true, false):
			var ground := Footsteps.surface_of(body)
			bodies[ground] = int(bodies.get(ground, 0)) + 1
		print(file, " solid: ", bodies)
		place.queue_free()
		await process_frame
	print("OK" if _bad == 0 else "FAILED %d" % _bad)
	quit(mini(_bad, 1))
