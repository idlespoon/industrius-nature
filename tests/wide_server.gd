extends SceneTree

## The server of tools/play_far.sh. It carries the player to a far point of Saffra (FAR_AT, "x,z" from the middle),
## lays down an item, stands a house beside them, and says every two seconds where they are.

const HOUSE_AT := Vector3(14, 0, 0)

func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	call_deferred("_run")


func _run() -> void:
	var vehicles := root.get_node("Vehicles")
	while current_scene == null or not current_scene.has_node("Spawner"):
		await create_timer(0.5).timeout
	var site: Node3D = current_scene.sites.saffra
	var part := OS.get_environment("FAR_AT").split(",")
	var goal := site.position + Vector3(float(part[0]), 0, float(part[1]))
	goal.y = site.position.y + site.height(float(part[0]), float(part[1])) + 0.2
	var carry := OS.get_environment("FAR_CARRY") == "1"
	var seen := {}
	var first := carry
	var left_at := 0
	while true:
		await create_timer(1.0).timeout
		var here := get_nodes_in_group("player").filter(func(p: Node3D) -> bool: return root.multiplayer.get_peers().has(p.owner_peer_id) and not str(p.character_id).is_empty())
		for player: Node3D in here:
			if not seen.has(player.owner_peer_id):
				seen[player.owner_peer_id] = Time.get_ticks_msec()
				print("FAR arrived at %s, %.2f m from the far point" % [player.global_position - site.position, player.global_position.distance_to(goal)])
			elif carry and Time.get_ticks_msec() - int(seen[player.owner_peer_id]) > 6000:
				carry = false
				if current_scene.has_method("ready_ground"):
					current_scene.ready_ground("saffra", goal)
				if player.has_method("server_teleport"):
					player.server_teleport(goal, 0.0)
				else:
					player.global_position = goal
				print("FAR carried")
		if here.is_empty() and not seen.is_empty():
			if left_at == 0:
				left_at = Time.get_ticks_msec()
			if not first and Time.get_ticks_msec() - left_at > 2000:
				quit()
		if first and seen.size() == 2 and Time.get_ticks_msec() - int(seen.values()[1]) > 14000:
			print("FAR the server dies")
			OS.kill(OS.get_process_id())
		var at: Vector3 = here[0].global_position if not here.is_empty() else Vector3.INF
		print("FAR %d here, %s, tiles %d, %.2f m over the ground" % [here.size(), "%.2f from the point" % at.distance_to(goal) if at.is_finite() else "-", site._tiles.size(),
			at.y - site.position.y - site.height(at.x - site.position.x, at.z - site.position.z) if at.is_finite() else 0.0])
