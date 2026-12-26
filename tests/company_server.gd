extends SceneTree

## A normal server for tours, except that whoever joins for the first time gets 1000 credits, enough to found a company,
## and as many energy cells as CELLS says.

var _paid := {}


func _initialize() -> void:
	await process_frame
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	while true:
		await create_timer(0.5).timeout
		for node in get_nodes_in_group("player"):
			var cid := str(node.character_id)
			if not _paid.has(cid) and not cid.is_empty():
				_paid[cid] = true
				root.get_node("Economy").add_credits(int(node.owner_peer_id), 1000)
				node._push_credits()
				var left := int(OS.get_environment("CELLS"))
				while left > 0:
					node.inventory.add_or_stack(root.get_node("ItemCatalog").make_instance("energy_cell", mini(left, 100)))
					left -= 100
				node._push_inventory()
