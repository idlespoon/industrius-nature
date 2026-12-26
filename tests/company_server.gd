extends SceneTree

## A normal server for tours, except that whoever joins for the first time gets 1000 credits, enough to found a company,
## and as many energy cells as CELLS says. GIVE (item:count,...), DONE (quest,...) and REP (points) prepare a character for a later quest.

var _paid := {}


func _initialize() -> void:
	await process_frame
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	while true:
		await create_timer(0.5).timeout
		if OS.has_environment("RIFT"):
			var calls: Node = root.get_node("Journal").anomalies
			for site: String in calls.here:
				if calls.here[site].has("at") and not calls.here[site].has("calmed"):
					calls.here[site].merge({"done": true, "calmed": true, "charge": 1.0, "depth": int(OS.get_environment("RIFT"))}, true)
					calls._share(site)
		if OS.has_environment("FUEL"):
			var ships: Dictionary = root.get_node("Fleet").ships
			for slot: int in ships:
				ships[slot].fuel = maxf(float(ships[slot].fuel), 60.0)
		for node in get_nodes_in_group("player"):
			var cid := str(node.character_id)
			if not _paid.has(cid) and not cid.is_empty():
				_paid[cid] = true
				root.get_node("Economy").add_credits(int(node.owner_peer_id), int(OS.get_environment("CREDITS")) if OS.has_environment("CREDITS") else 1000)
				node._push_credits()
				var left := int(OS.get_environment("CELLS"))
				while left > 0:
					node.inventory.add_or_stack(root.get_node("ItemCatalog").make_instance("energy_cell", mini(left, 100)))
					left -= 100
				for gift: String in OS.get_environment("GIVE").split(",", false):
					node.inventory.add_or_stack(root.get_node("ItemCatalog").make_instance(gift.get_slice(":", 0), int(gift.get_slice(":", 1))))
				node._push_inventory()
				var journal: Node = root.get_node("Journal")
				var state: Dictionary = journal.state_of(cid)
				for qid: String in OS.get_environment("DONE").split(",", false):
					state.active.erase(qid)
					state.done[qid] = "tour"
				if OS.has_environment("REP"):
					for faction: String in ["compact", "freehold", "wayfinders"]:
						journal.add_rep(cid, faction, maxi(0, int(OS.get_environment("REP")) - int(state.rep.get(faction, 0))))
				journal._touch(cid)
