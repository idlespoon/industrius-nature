extends SceneTree

## The server for tests/places_walk.sh: an ordinary galaxy server that also puts the player wherever the
## test asks, through a file, so that a walk does not have to begin with a flight.

var order := OS.get_environment("WALK_OUT") + "/goto.txt"


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	while true:
		await create_timer(0.1).timeout
		if FileAccess.file_exists(order):
			var spot := FileAccess.get_file_as_string(order).split_floats(",")
			var players := get_nodes_in_group("player")
			if spot.size() < 3 or players.is_empty():
				continue
			root.get_node("Fleet").move_player(players[0], Vector3(spot[0], spot[1], spot[2]), 0.0)
			DirAccess.remove_absolute(order)
