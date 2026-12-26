extends SceneTree

## A server for trying progression by hand: gives each new player a level, credits, parts and unique gear,
## then prints what the server holds whenever it changes. Used by tools/arms/live.sh grow.

var _given := {}
var _last := {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	_run()


func _run() -> void:
	var economy: Node = root.get_node("Economy")
	while true:
		await create_timer(0.25).timeout
		for player in get_nodes_in_group("player"):
			var kit: Node = player._kit
			if kit.granted.is_empty():
				continue
			if not _given.has(player):
				_given[player] = true
				kit.grant({"xp": 900, "mastery": 900, "talent_points": 4, "credits": 500,
					"items": {"scrap_metal": 40, "circuit_board": 10, "iron_plate": 5},
					"gear": [{"id": "vector_pistol", "quality": 4}, {"id": "ranger_carbine", "quality": 2}]})
			var gear := []
			for uid: String in player.inventory.items:
				var item: RefCounted = player.inventory.items[uid].item
				if not (item.traits as Dictionary).is_empty():
					gear.append("%s q%d +%d" % [item.def_id, int(item.traits.get("q", 0)), int(item.traits.get("up", 0))])
			var now := "level %d, talents %s, free %d, powers %s, credits %d, scrap %d, circuits %d, gear %s" % [player.level, player.skill_ranks, kit.free_talent_points(), kit.power_ranks, economy.credits_of(player.owner_peer_id), player.inventory.count_def("scrap_metal"), player.inventory.count_def("circuit_board"), gear]
			if _last.get(player, "") != now:
				_last[player] = now
				print("GROW ", now)
