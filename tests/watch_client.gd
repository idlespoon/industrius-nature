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
	var looks := ""
	var still := {}
	var pace := {} # fastest seen, so that a slow frame of a busy computer does not count as a jump
	var before := Time.get_ticks_usec()
	while is_instance_valid(other):
		# After a frame was made, when the place between two messages from the server has been worked out.
		await process_frame
		if not is_instance_valid(other):
			break
		var look := _look(other)
		if look != looks:
			looks = look
			print("WATCH looks: ", look)
		var act := int(other._motion.shown()[0])
		if OS.has_environment("TRACE") and act in Motion.CLIMBS:
			var play = other._playback
			print("TRACE %d ms delta %.0f step %d raw %s shown %s clock %.2f newest %.2f late %.2f" % [Time.get_ticks_msec(), root.get_process_delta_time() * 1000.0, other.net_step, play._places[-1].snappedf(0.01) if play._places.size() > 0 else "-", other.global_position.snappedf(0.01), play._clock, play._times[-1] if play._times.size() > 0 else 0.0, play.late])
		var by := other.global_position.distance_to(last)
		var took := maxf(float(Time.get_ticks_usec() - before) / 1e6, 0.001)
		before = Time.get_ticks_usec()
		if act in Motion.CLIMBS:
			seen[act] = int(seen.get(act, 0)) + 1
			still[act] = int(still.get(act, 0)) + int(by < 0.002)
			if by < 3.0:
				jumps[act] = maxf(float(jumps.get(act, 0.0)), by)
				pace[act] = maxf(float(pace.get(act, 0.0)), by / maxf(took, 1.0 / 60.0))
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
				print("WATCH    movement %d: %d frames, %d without moving, longest %.2f m in one frame, fastest %.1f m/s" % [kind, seen[kind], still[kind], jumps.get(kind, 0.0), pace.get(kind, 0.0)])
			seen.clear()
			still.clear()
			jumps.clear()
			pace.clear()
		last = other.global_position
	quit()


## What this computer really built for somebody else, not what the server says about them.
func _look(other: Node) -> String:
	var model := other.get_node_or_null("Visual/Model")
	if model == null:
		return "no body"
	var hair := model.find_child("Hair", true, false) as MeshInstance3D
	var hold := other.find_child("HeldItem", true, false) as Node3D
	var skin := "?"
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var material := mesh.get_surface_override_material(0) as BaseMaterial3D
		if material != null and material.albedo_texture != null and "BaseColor" in material.albedo_texture.resource_path:
			skin = material.albedo_texture.resource_path.get_file()
	return "body %s, skin %s, hair %s, in the hand %s with %d meshes" % [model.scene_file_path.get_file(), skin, hair.mesh.resource_path.get_file() if hair != null and hair.mesh != null else "none", hold.get_meta("held_id", "?") if hold != null else "nothing", hold.find_children("*", "MeshInstance3D", true, false).size() if hold != null else 0]
