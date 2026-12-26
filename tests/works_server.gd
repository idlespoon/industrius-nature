extends SceneTree

## A normal server for trying useful furniture and illegal freight: 5000 credits each, every placed piece is
## twenty minutes old at once, a new med kit finds its owner hurt, and patrols always look closely.

var _paid := {}
var _aged := {}


func _initialize() -> void:
	await process_frame
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	var fleet := root.get_node("Fleet")
	while true:
		await create_timer(0.2).timeout
		for node in get_nodes_in_group("player"):
			var peer := int(node.owner_peer_id)
			if not _paid.has(peer):
				_paid[peer] = true
				root.get_node("Economy").add_credits(peer, 5000)
				node._push_credits()
		for piece in get_nodes_in_group("building"):
			if _aged.has(piece.entity_id):
				continue
			_aged[piece.entity_id] = true
			piece.built_unix = int(piece.built_unix) - 1200
			if str(piece.def_id) == "med_kit_wall":
				for node in get_nodes_in_group("player"):
					node._health.current = 30.0
					node._push_stats()
		for slot: int in fleet.ships:
			var data: Dictionary = fleet.ships[slot]
			data.fuel = 100.0
			if str(data.mode) == "flying" and str(data.system) == "halcyon" and data.cargo.has("ghost_cores"):
				fleet.patrol_scan(data, 0.0)
