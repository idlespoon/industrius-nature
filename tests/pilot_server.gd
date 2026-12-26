extends SceneTree

## A normal server for flying tours: tanks stay full, everyone starts with 5000 credits and every distress call is a trap.

var _paid := {}


func _initialize() -> void:
	await process_frame
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	var fleet := root.get_node("Fleet")
	while true:
		await create_timer(0.5).timeout
		for slot: int in fleet.ships:
			fleet.ships[slot].fuel = 100.0
		for id: String in fleet.signals.found:
			if str(fleet.signals.found[id].kind) == "distress":
				fleet.signals.found[id].trap = true
		for node in get_nodes_in_group("player"):
			var peer := int(node.owner_peer_id)
			if not _paid.has(peer):
				_paid[peer] = true
				root.get_node("Economy").add_credits(peer, 5000)
				node._push_credits()
