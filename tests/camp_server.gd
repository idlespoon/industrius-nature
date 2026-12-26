extends SceneTree

## A normal server that puts everyone who joins beside the camps of CAMP_SITE, one after another, and prints
## what lives there. The client half is part_camps in space_tour.gd.

func _initialize() -> void:
	await process_frame
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	var fleet := root.get_node("Fleet")
	while get_nodes_in_group("player").is_empty():
		await create_timer(0.5).timeout
	await create_timer(12.0).timeout
	var galaxy = load("res://game/galaxy.gd")
	for camp: Node3D in get_nodes_in_group("encounter"):
		if galaxy.site_at(camp.global_position) != OS.get_environment("CAMP_SITE"):
			continue
		for player: Node3D in get_nodes_in_group("player"):
			if player.get("_health") != null:
				player._health.current = 100000.0
			fleet.move_player(player, camp.global_position + Vector3(3, 1.5, 3), 0.0)
		await create_timer(5.0).timeout
		print("CAMP ", camp.get_path(), " server has ", camp.get_children().filter(func(n: Node) -> bool: return n is CharacterBody3D).size())
