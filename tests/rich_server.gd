extends SceneTree

## A normal server for tours, except that everyone who joins gets 5000 credits once. Same arguments as the game.

var _paid := {}


func _initialize() -> void:
	await process_frame
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	while true:
		await create_timer(0.5).timeout
		for node in get_nodes_in_group("player"):
			var peer := int(node.owner_peer_id)
			if not _paid.has(peer):
				_paid[peer] = true
				root.get_node("Economy").add_credits(peer, 5000)
				node._push_credits()
