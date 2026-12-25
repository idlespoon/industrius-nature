extends SceneTree

## The dedicated server for run_vehicle_net_probe.gd. It sets every new player down beside the tested vehicle.

var _placed := {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	physics_frame.connect(_place)


func _place() -> void:
	var vehicles := root.get_node("Vehicles")
	for player: Node3D in get_nodes_in_group("player"):
		if _placed.has(player.name):
			continue
		for vehicle: Node3D in vehicles.all():
			if vehicle.kind == OS.get_environment("VEHICLE_KIND") and vehicle._still > 0.5:
				var spot: Vector3 = vehicle.exit_point()
				player.global_position = spot + Vector3(0, 0, 0.8 * _placed.size())
				_placed[player.name] = true
