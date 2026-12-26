extends SceneTree

## Prints how far the back leans and which movements are mixed, frame by frame, while somebody runs and jumps, stops or
## starts. A jump of many degrees from one line to the next is a pop.

const BodyMotion = preload("res://scenes/player/body_motion.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	BodyMotion.force = true
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var p: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	p.owner_peer_id = 4
	world.add_child(p)
	p.global_position = Vector3(0, 0.05, 0)
	var skeleton: Skeleton3D = p.find_child("Skeleton3D", true, false)
	var last := 0.0
	var worst := 0.0
	for frame in 190:
		p._wish = Vector2(0, -1) if frame < 140 else Vector2.ZERO
		p._gait = 1
		if frame == 64:
			p._jump = true
		await process_frame
		var low := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("pelvis")).origin
		var high := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin
		var pitch := rad_to_deg(atan2(-(high.z - low.z), high.y - low.y))
		if frame > 60:
			var tree: AnimationTree = p.find_child("LocomotionTree", true, false)
			var playback: AnimationNodeStateMachinePlayback = tree.get("parameters/Locomotion/playback")
			worst = maxf(worst, absf(pitch - last))
			if frame < 84 or absf(pitch - last) > 3.0:
				print("%d  back %.1f (%+.1f)  %s %.2f from %s  y %.2f v %.1f" % [frame, pitch, pitch - last, playback.get_current_node(), playback.get_current_play_position(), playback.get_fading_from_node(), p.global_position.y, p.velocity.y])
		last = pitch
	print("worst %.1f degrees in one frame" % worst)
	print("OK" if worst < 6.0 else "FAIL")
	quit()
