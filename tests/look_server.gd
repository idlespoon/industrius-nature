extends SceneTree

## A server that puts the player where the touring client asks: the client writes "x y z" into goto.txt.

func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	var order := OS.get_environment("TOUR_OUT") + "/goto.txt"
	while true:
		await create_timer(0.15).timeout
		if not FileAccess.file_exists(order) or get_nodes_in_group("player").is_empty():
			continue
		var text := FileAccess.get_file_as_string(order)
		DirAccess.remove_absolute(order)
		if text == "decks":
			var ship: Dictionary = root.get_node("Fleet").ship(0)
			ship.upgrades.decks = 2
			root.get_node("Fleet")._broadcast()
			continue
		var at := text.split_floats(" ")
		root.get_node("Fleet").move_player(get_nodes_in_group("player")[0], Vector3(at[0], at[1], at[2]), 0.0)
