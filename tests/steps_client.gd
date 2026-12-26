extends SceneTree

## The player for tools/arms/steps.sh. Walks, runs, turns and jumps with the real keys over a slow connection and
## reports how often and how far the server had to move them. Fewer and shorter is smoother.


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	_run()


func _run() -> void:
	var p: Node3D = null
	while p == null:
		await create_timer(0.2).timeout
		for node in get_nodes_in_group("player"):
			if node.is_local_owner():
				p = node
	await create_timer(4.0).timeout
	print("STEPS round trip %d ms" % roundi(p._rtt_seconds() * 1000))
	var all := 0
	for round_no in 4:
		var before: int = p._diag_corr_count
		var seen := before
		var moved := 0.0
		var worst := 0.0
		for step: Array in [["move_forward", true, 0.5], ["jump", true, 0.1], ["jump", false, 0.7], ["sprint", true, 0.8], ["jump", true, 0.1], ["jump", false, 0.8], ["move_left", true, 0.5], ["sprint", false, 0.3], ["move_left", false, 0.2], ["move_forward", false, 0.4], ["move_back", true, 0.5], ["move_back", false, 0.6]]:
			Input.action_press(step[0]) if step[1] else Input.action_release(step[0])
			var until := Time.get_ticks_msec() + int(step[2] * 1000)
			while Time.get_ticks_msec() < until:
				await physics_frame
				if p._diag_corr_count > seen:
					seen = p._diag_corr_count
					if p._diag_corr_dist > p.SNAP_CORRECT_M:
						print("STEPS   put %.1f m away, at %s" % [p._diag_corr_dist, p.global_position.snappedf(0.1)])
					moved += p._diag_corr_dist * p.CORRECT_BLEND
					worst = maxf(worst, p._diag_corr_dist)
					if OS.has_environment("TRACE"):
						print("STEPS   %5d %s %s gap %.2f at %s wall %s floor %s v %s" % [Time.get_ticks_msec() % 100000, step[0], step[1], p._diag_corr_dist, p.global_position.snappedf(0.01), p.is_on_wall(), p.is_on_floor(), p.velocity.snappedf(0.1)])
		all += p._diag_corr_count - before
		print("STEPS round %d: %d corrections, %.2f m in all, largest difference %.2f m" % [round_no + 1, p._diag_corr_count - before, moved, worst])
		p.get_node("CameraRig").rotation.y += PI * 0.5
	var ways: Array[float] = []
	for extra in [0, 6]:
		var from := p.global_position
		Input.action_press("move_forward")
		for i in 90:
			await physics_frame
			for again in extra:
				p.submit_input.rpc_id(1, 0.0, -1.0, false, false, p._sample_yaw(), 1, 0, false)
		Input.action_release("move_forward")
		await create_timer(1.5).timeout
		ways.append(p.global_position.distance_to(from))
		p.get_node("CameraRig").rotation.y += PI
	print("STEPS walked %.2f m, and %.2f m when sending seven times as many key presses" % ways)
	if ways[1] > ways[0] + 1.6:
		all += 100
	print("STEPS %s" % ("OK" if all <= 12 else "FAIL %d corrections" % all))
	quit()
