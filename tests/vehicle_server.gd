extends SceneTree

## The dedicated server for run_vehicle_net_probe.gd and capture_ride.sh. It sets every new player down beside
## the tested vehicle. VEHICLE_NEAR="x,z" picks the one nearest to that point.

var _placed := {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	physics_frame.connect(_place)


func _place() -> void:
	var near := OS.get_environment("VEHICLE_NEAR").split_floats(",")
	for player: Node3D in get_nodes_in_group("player"):
		if _placed.get(player.name, 0) >= 3:
			continue
		var best: Node3D = null
		var gap := INF
		for vehicle: Node3D in root.get_node("Vehicles").all():
			if vehicle.kind != OS.get_environment("VEHICLE_KIND") or vehicle._still <= 0.5:
				continue
			var away := 0.0 if near.size() < 2 else Vector2(vehicle.global_position.x - near[0], vehicle.global_position.z - near[1]).length()
			if away < gap:
				gap = away
				best = vehicle
		if best:
			player.global_position = best.exit_point() + Vector3(0, 0, 0.8 * (_placed.size() - (1 if _placed.has(player.name) else 0)))
			_placed[player.name] = int(_placed.get(player.name, 0)) + 1
