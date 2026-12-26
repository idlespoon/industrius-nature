extends SceneTree

## The server of tools/play_salvage.sh: something falls near a terminal, and the player waits beside it with a
## vehicle. Once loaded, the vehicle is set down at the terminal. SALVAGE_KIND, SALVAGE_WORLD, SALVAGE_FALL.


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	call_deferred("_run")


func _run() -> void:
	var vehicles := root.get_node("Vehicles")
	while current_scene == null or not current_scene.has_node("Spawner"):
		await create_timer(0.5).timeout
	var player: Node3D = null
	while player == null:
		await create_timer(0.5).timeout
		for one: Node3D in get_nodes_in_group("player"):
			if root.multiplayer.get_peers().has(one.owner_peer_id) and vehicles._listeners.has(one.owner_peer_id):
				player = one
	var peer: int = player.owner_peer_id
	await create_timer(6.0).timeout
	var terminal: Node3D = vehicles.terminal(OS.get_environment("SALVAGE_WORLD"))
	vehicles.falls.drop(terminal, OS.get_environment("SALVAGE_FALL"))
	var fall: Dictionary = vehicles.falls.falls[terminal.key]
	fall.lands = 24.0
	vehicles.falls._share(terminal.key)
	var at: Vector3 = fall.at + Vector3(0, 1.5, 30)
	var craft: Node3D = vehicles.spawn_vehicle(OS.get_environment("SALVAGE_KIND"), at, 0.0, "tour")
	await create_timer(1.0).timeout
	player = vehicles.player_of(peer)
	player.global_position = craft.exit_point() if craft.exit_point().is_finite() else at + Vector3.UP * 3.0
	print("SALVAGE %s at %s, vehicle at %s" % [fall.kind, fall.at, craft.global_position])
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < 80000:
		await create_timer(1.0).timeout
		var have := int(vehicles.falls._loads.get("v%d" % craft.vehicle_id, {}).get("crates", 0))
		if have > 0 and Time.get_ticks_msec() - began > 55000:
			break
	var camp: Node = vehicles._host.get_node("Raiders_" + str(terminal.key))
	print("SALVAGE hull %d, load %s, raiders left %d" % [craft.hull, vehicles.falls._loads, camp._alive.size()])
	craft.place(terminal.bay + Vector3.UP, terminal.bay_yaw)
	await create_timer(6.0).timeout
	print("SALVAGE paid, load now %s" % [vehicles.falls._loads])
	quit()
