extends SceneTree

## A normal server for tours, except that whoever joins gets what has to be gathered for a resonance core,
## and nothing that has to be made. Spare gear goes first, as it would into a locker: a bag holds 8 by 10. Same arguments as the game.

const RAW := {"wood": 40, "iron_ore": 14, "copper_ore": 8, "scrap_metal": 4, "lunite_ore": 4, "cobalt_ore": 4, "cryo_crystal": 2, "lumen_resin": 3}
var _paid := {}


func _initialize() -> void:
	await process_frame
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	while true:
		await create_timer(0.5).timeout
		for node in get_nodes_in_group("player"):
			var peer := int(node.owner_peer_id)
			if not _paid.has(peer) and not str(node.character_id).is_empty():
				_paid[peer] = true
				var bag: Object = root.get_node("ItemCatalog")
				for uid: String in node.inventory.items.keys():
					var id := str(node.inventory.items[uid].item.def_id)
					if id.begins_with("armor_") or id in ["pulse_pistol", "scatter_shell", "arc_blade_azure", "primitive_axe", "primitive_pickaxe", "ration_pack", "frag_grenade"]:
						node.inventory.remove(uid)
				if node.inventory.count_def("alloy_plate") > 0:
					node._push_inventory()
					continue # a save from halfway
				for id: String in RAW:
					var left: Object = node.inventory.add_or_stack(bag.make_instance(id, int(RAW[id])))
					print("core materials: %s x%d%s" % [id, RAW[id], "" if left == null else ", NO ROOM for %d" % left.quantity])
				node._push_inventory()
