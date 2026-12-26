extends SceneTree

## A server that puts the only player where the picture script asks, through a file. See tests/homes_tour.gd.

var _last := ""


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	_serve()


func _serve() -> void:
	var path := OS.get_environment("TOUR_OUT") + "/go.txt"
	DirAccess.remove_absolute(path)
	while true:
		await create_timer(0.1).timeout
		if not FileAccess.file_exists(path):
			continue
		var asked := FileAccess.get_file_as_string(path)
		if asked == _last or not asked.ends_with(";"):
			continue
		_last = asked
		var words := asked.trim_suffix(";").split(" ")
		for player: Node3D in get_nodes_in_group("player"):
			if str(player.character_id).is_empty():
				continue
			if str(player.class_id) != words[0]:
				player.class_id = words[0]
				player.get_node("Kit").class_changed()
				root.get_node("Journal").state_of(str(player.character_id)).active.clear()
				root.get_node("Journal").start_path(str(player.character_id), words[0])
				root.get_node("Journal").origins._arm(player)
			root.get_node("Fleet").move_player(player, Vector3(float(words[1]), float(words[2]), float(words[3])), float(words[4]))
