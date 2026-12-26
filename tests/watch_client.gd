extends SceneTree

## WATCH=1 CLIENT=climb_client tools/arms/steps.sh: a second player who stands by while the first one climbs, and reports
## what they see: which movements, whether the body goes up evenly, and whether it ever jumps.

const Motion = preload("res://scenes/player/motion.gd")


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	_run()


func _run() -> void:
	var other: CharacterBody3D = null
	while other == null:
		await create_timer(0.2).timeout
		for node in get_nodes_in_group("player"):
			if not node.is_local_owner():
				other = node
	await create_timer(1.0).timeout
	var last := other.global_position
	var shown := ""
	var seen := {}
	var jumps := {}
	var still := {}
	while is_instance_valid(other):
		# After a frame was made, when the place between two messages from the server has been worked out.
		await process_frame
		if not is_instance_valid(other):
			break
		var act := int(other._motion.shown()[0])
		var by := other.global_position.distance_to(last)
		if act in Motion.CLIMBS:
			seen[act] = int(seen.get(act, 0)) + 1
			still[act] = int(still.get(act, 0)) + int(by < 0.002)
			if by < 3.0:
				jumps[act] = maxf(float(jumps.get(act, 0.0)), by)
		var layer := other.find_child("BodyMotion", true, false)
		var tree: AnimationTree = other.find_child("LocomotionTree", true, false)
		if tree != null:
			var state := str((tree.get("parameters/Locomotion/playback") as AnimationNodeStateMachinePlayback).get_current_node())
			var now := "%d %s climb %s" % [act, state, (layer.climb as Dictionary).get("kind", "-") if layer != null else "?"]
			if now != shown:
				shown = now
				print("WATCH %6d ms  %s at %s" % [Time.get_ticks_msec(), now, other.global_position.snappedf(0.01)])
		if act == 0 and not seen.is_empty():
			for kind: int in seen:
				print("WATCH    movement %d: %d frames, %d without moving, longest %.2f m in one frame" % [kind, seen[kind], still[kind], jumps.get(kind, 0.0)])
			seen.clear()
			still.clear()
			jumps.clear()
		last = other.global_position
	quit()
