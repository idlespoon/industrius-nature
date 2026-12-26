extends SceneTree

## Measures walking clips on our own body: how far one cycle carries it, and when the left foot comes down.
##   godot --headless --path . -s tools/moves/stride.gd -- <clip> <clip> ...   prints rows for CharacterVisual.RING_HUMAN

const Catalog = preload("res://game/character_catalog.gd")
const N := 96


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	await process_frame
	var body: Node = load(Catalog.model_path("regular_male")).instantiate()
	root.add_child(body)
	var skeleton := body.find_child("Skeleton3D", true, false) as Skeleton3D
	var player := AnimationPlayer.new()
	body.add_child(player)
	var library := AnimationLibrary.new()
	player.add_animation_library("", library)
	for title in OS.get_cmdline_user_args():
		var clip := (load("res://assets/scifi_runtime/moves/%s.res" % title) as Animation).duplicate()
		for track in clip.get_track_count():
			clip.track_set_path(track, NodePath("%s:%s" % [body.get_path_to(skeleton), str(clip.track_get_path(track)).get_slice(":", 1)]))
		library.add_animation(title, clip)
		player.play(title)
		var feet := [[], []]
		var hips := []
		for i in N:
			player.seek(clip.length * i / N, true)
			hips.append(skeleton.get_bone_global_pose(skeleton.find_bone("pelvis")).origin.y)
			for side in 2:
				feet[side].append(skeleton.get_bone_global_pose(skeleton.find_bone(["ball_l", "ball_r"][side])).origin)
		var paces := []
		var down := [-1.0, -1.0]
		var share := [0.0, 0.0]
		for side in 2:
			var low := INF
			for at: Vector3 in feet[side]:
				low = minf(low, at.y)
			var on := []
			for i in N:
				on.append(feet[side][i].y < low + 0.035)
			for i in N:
				if on[i]:
					share[side] += 1.0 / N
				if on[i] and not on[posmod(i - 1, N)] and down[side] < 0.0:
					down[side] = float(i) / N
				if on[i] and on[(i + 1) % N] and on[posmod(i - 1, N)]:
					var step: Vector3 = feet[side][(i + 1) % N] - feet[side][posmod(i - 1, N)]
					paces.append(Vector2(step.x, step.z).length() / (2.0 / N))
		# The moment in which each foot is furthest ahead, along the way that the ground runs under the carrying foot.
		var run := Vector3.ZERO
		for side in 2:
			for i in N:
				var step: Vector3 = feet[side][(i + 1) % N] - feet[side][i]
				run += step * clampf(1.0 - (feet[side][i].y - 0.02) * 25.0, 0.0, 1.0)
		run.y = 0.0
		run = -run.normalized()
		var front := []
		for side in 2:
			var best := 0
			for i in N:
				if (feet[side][i] as Vector3).dot(run) > (feet[side][best] as Vector3).dot(run):
					best = i
			front.append(float(best) / N)
		paces.sort()
		print("front %.2f %.2f " % front, "%-32s %.2f s  stride %.2f  left down %.2f  right down %.2f  on ground %.0f%% %.0f%%  hips %.2f..%.2f" % [title, clip.length, paces[paces.size() / 2] if not paces.is_empty() else 0.0, down[0], down[1], share[0] * 100, share[1] * 100, hips.min(), hips.max()])
	quit()
