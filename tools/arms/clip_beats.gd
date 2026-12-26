extends SceneTree

## Prints for each fighting clip how long it is and when the weapon hand moves fastest, which is when a blow should land.


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	player.owner_peer_id = 4
	root.add_child(player)
	for i in 5:
		await process_frame
	var anim: AnimationPlayer = player._anim
	if anim == null:
		print("no animations")
		quit(1)
		return
	var bones := player.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var tips: Array[int] = []
	for bone in ["hand_r", "hand_l", "foot_r"]:
		tips.append(bones.find_bone(bone))
	for clip in anim.get_animation_list():
		var name := str(clip).get_file()
		if not (name.begins_with("Sword") or name.begins_with("Attack") or name.begins_with("Parry") or name.begins_with("Hit") or name.begins_with("Idle_Shield") or name.begins_with("Melee") or name.begins_with("Shield")):
			continue
		var hand := tips[2] if name.begins_with("AttackKick") else (tips[1] if name.ends_with("_L") else tips[0])
		var animation := anim.get_animation(clip)
		var best := 0.0
		var at := 0.0
		var last := Vector3.INF
		anim.play(clip)
		var steps := int(animation.length * 60.0)
		for i in steps:
			anim.seek(i / 60.0, true)
			var spot := bones.get_bone_global_pose(hand).origin
			if last != Vector3.INF and spot.distance_to(last) > best:
				best = spot.distance_to(last)
				at = i / 60.0
			last = spot
		print("BEAT %-24s %.2f s, fastest at %.2f s, %.1f m/s" % [clip, animation.length, at, best * 60.0])
	quit()
