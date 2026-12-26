extends SceneTree

## Drops three items at once, two of a kind, and waits for their models. godot --headless --path . -s tests/loot_look_check.gd
## with PLAY_WITHOUT_WINDOW=1, so that the models are read in the background as they are in a game.

func _initialize() -> void:
	await process_frame
	var items := []
	for id: String in ["scatter_shell", "scatter_shell", "iron_plate"]:
		var item: Node3D = load("res://scenes/interact/world_item.tscn").instantiate()
		item.configure({"def_id": id, "uid": id})
		var began := Time.get_ticks_msec()
		root.add_child(item)
		print("%s added in %d ms" % [id, Time.get_ticks_msec() - began])
		items.append(item)
	var stop := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < stop and items.any(func(item: Node3D) -> bool: return not item.has_node("AssetModel")):
		await process_frame
	var good := items.all(func(item: Node3D) -> bool: return item.has_node("AssetModel") and not item.is_processing())
	print("PASS all three show their model" if good else "FAIL a model is missing")
	quit(0 if good else 1)
