extends SceneTree

## Drops whoever joins out of the world in several places and checks that they are brought back, and that caves,
## dives and long drops onto real ground are left alone. Prints PASS and FAIL lines itself.

func _initialize() -> void:
	await process_frame
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	var fleet := root.get_node("Fleet")
	while get_nodes_in_group("player").is_empty():
		await create_timer(0.5).timeout
	await create_timer(6.0).timeout
	var player: CharacterBody3D = get_nodes_in_group("player")[0]
	var sites: Dictionary = fleet.Galaxy.SITES
	for row: Array in [
		["past the edge of the valley", Vector3(330, 30, 60), "industria"], ["under the valley", Vector3(10, -40, 40), "industria"],
		["past the edge of Rustfall", sites.rustfall.at + Vector3(260, 40, 0), "rustfall"], ["under Glowmire", sites.glowmire.at + Vector3(-20, -70, 10), "glowmire"],
		["out of a home", Vector3(600, 640, 420), "ship"], ["out of the world sideways", Vector3(-900, 50, 0), "ship"],
	]:
		fleet.move_player(player, row[1], 0.0)
		var began := Time.get_ticks_msec()
		var back := false
		while Time.get_ticks_msec() - began < 9000 and not back:
			await create_timer(0.1).timeout
			var at := player.global_position
			back = at.y > 1900.0 if row[2] == "ship" else (at.distance_to(fleet.world.pad_exit(row[2], 0).position) < 6.0)
		print("%s fell %s, back after %.1f s at %s" % ["PASS" if back else "FAIL", row[0], (Time.get_ticks_msec() - began) / 1000.0, player.global_position])
		await create_timer(1.0).timeout
	# A long drop onto real ground, and a room far below the ground.
	for row: Array in [["a long drop in the valley", Vector3(8, 130, 40)], ["the vault under Cinder", sites.cinder.at + Vector3(-10, -44, -30)]]:
		fleet.move_player(player, row[1], 0.0)
		await create_timer(6.0).timeout
		var flat := Vector2(player.global_position.x - row[1].x, player.global_position.z - row[1].z).length()
		print("%s %s is left alone, at %s" % ["PASS" if flat < 12.0 and player.is_on_floor() else "FAIL", row[0], player.global_position])
	# With a vehicle. The rider comes back alive and on foot, and the vehicle goes back to its pad.
	var vehicles := root.get_node("Vehicles")
	var ride: Node3D = vehicles.all().filter(func(v: Node3D) -> bool: return str(v.def.domain) == "ground" and v.global_position.distance_to(sites.rustfall.at) < 200.0)[0]
	fleet.move_player(player, ride.global_position + Vector3(2.5, 0.5, 0), 0.0)
	await create_timer(1.0).timeout
	var peer := int(player.owner_peer_id)
	print("%s sits in the %s" % ["PASS" if vehicles.server_enter(ride, peer) else "FAIL", ride.kind])
	ride.place(sites.rustfall.at + Vector3(20, -40, 30), 0.0)
	# A vehicle finds its own way back up. If it ever does not, the rider must still be brought back.
	await create_timer(12.0).timeout
	var ok: bool = player.global_position.distance_to(sites.rustfall.at) < 200.0 and player.global_position.y > -6.0 and player._health.alive
	print("%s sank through the ground in it, now at %s, still riding: %s" % ["PASS" if ok else "FAIL", player.global_position, vehicles.vehicle_of(peer) != null])
	print("FALL TEST DONE")
