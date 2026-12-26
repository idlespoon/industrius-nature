extends SceneTree

## A player who walks up to the vehicle terminal of a site, looks at the window and calls a vehicle.
## TERMINAL is the terminal's key, VEHICLE_SHOTS the picture folder. Needs terminal_server.gd.

func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	call_deferred("_run")


func _run() -> void:
	var vehicles := root.get_node("Vehicles")
	var key := OS.get_environment("TERMINAL")
	var me: Node3D
	var from: Node3D
	for _i in 400:
		await create_timer(0.05).timeout
		me = vehicles.player_of(root.multiplayer.get_unique_id()) if current_scene and current_scene.has_node("Spawner") else null
		from = vehicles.terminal(key)
		if me and from and me.global_position.distance_to(from.global_position) < 3.0:
			break
	if me == null or from == null:
		print("TERMINAL no player or terminal")
		quit(1)
		return
	await create_timer(2.0).timeout
	print("TERMINAL ground %s player %s" % [from.global_position, me.global_position])
	await _shot(key + "_stand")
	from.request_interact.rpc_id(1)
	await create_timer(1.0).timeout
	print("TERMINAL window open %s" % vehicles.blocks_input())
	var panel: CanvasLayer = vehicles._panel
	panel._choose("coupe" if (from.domains as Array).has("ground") else "cutter")
	await create_timer(0.6).timeout
	await _shot(key + "_window")
	panel._go.pressed.emit()
	await create_timer(1.5).timeout
	print("TERMINAL reply: ", panel._note.text, " | ", panel._purse.text)
	await _shot(key + "_bought")
	panel._improve("paint", 6)
	panel._improve("hull", 0)
	await create_timer(1.5).timeout
	print("TERMINAL workshop: ", panel._note.text, " | ", panel._purse.text, " | ", vehicles.workshop.mine)
	await _shot(key + "_shop")
	print("TERMINAL escape closes it: ", me.handle_cancel() and not vehicles.blocks_input())
	await create_timer(0.5).timeout
	var bay: Vector3 = from.bay
	var here: Array = vehicles.all().filter(func(v: Node3D) -> bool: return str(v.kind) in ["coupe", "cutter"] and v.global_position.distance_to(bay) < 8.0)
	print("TERMINAL vehicle in bay: %s" % [here.map(func(v: Node3D) -> Array: return [v.kind, v.global_position])])
	await _shot(key + "_bay")
	quit()


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("VEHICLE_SHOTS").path_join("terminal_" + label + ".png"))
