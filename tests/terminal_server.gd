extends SceneTree

## The dedicated server for terminal_client.gd. Puts each new player in front of TERMINAL with some money.

var _placed := {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	physics_frame.connect(_place)


func _place() -> void:
	var from: Node3D = root.get_node("Vehicles").terminal(OS.get_environment("TERMINAL"))
	for player: Node3D in get_nodes_in_group("player"):
		if from == null or _placed.get(player.name, 0) >= 3:
			continue
		player.global_position = from.global_position + from.global_basis.z * 1.8 + Vector3.UP * 0.1
		root.get_node("Economy").set_credits(player.owner_peer_id, 1000)
		player.inventory.add_or_stack(root.get_node("ItemCatalog").make_instance("steel_component", 3))
		player._push_inventory()
		_placed[player.name] = int(_placed.get(player.name, 0)) + 1
