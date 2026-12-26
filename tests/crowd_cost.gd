extends SceneTree

## What 20 walking characters near the camera cost each frame, with and without the layer that fits bodies to the ground.
## With --fixed-fps no frame waits for the next, so the time between two is the work in it.
## The variants take turns, so that other programs on the computer disturb both alike.
##   godot --headless --fixed-fps 60 --path . -s tests/crowd_cost.gd

const BodyMotion = preload("res://scenes/player/body_motion.gd")
const COUNT := 20


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	BodyMotion.force = true
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(400, 1, 400)
	ground.position.y = -0.5
	ground.add_child(shape)
	world.add_child(ground)
	var crowd: Array[CharacterBody3D] = []
	for i in COUNT:
		var p: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
		p.owner_peer_id = 4 + i
		world.add_child(p)
		p.global_position = Vector3(i % 5 * 3.0, 0.05, i / 5 * 3.0)
		crowd.append(p)
	for _i in 60:
		await process_frame
	var layers: Array[Node] = []
	for p in crowd:
		layers.append(p.find_child("BodyMotion", true, false))
	var times := {"all": [], "without the layer": [], "without animation": []}
	var frame := 0
	for round_no in 18:
		var what: String = times.keys()[round_no % 3]
		for i in COUNT:
			layers[i].active = what == "all"
			(crowd[i].find_child("LocomotionTree", true, false) as AnimationTree).active = what != "without animation"
		for i in 40:
			frame += 1
			for n in COUNT:
				crowd[n]._wish = Vector2(0, -1).rotated(frame * 0.01)
				crowd[n]._yaw = 0.0
			var began := Time.get_ticks_usec()
			await process_frame
			if i > 8:
				(times[what] as Array).append((Time.get_ticks_usec() - began) * 0.001)
	for what: String in times:
		var list: Array = times[what]
		list.sort()
		print("%-20s middle %.2f ms, slowest tenth %.2f ms, for %d characters" % [what, list[list.size() / 2], list[int(list.size() * 0.9)], COUNT])
	print("OK")
	quit()
