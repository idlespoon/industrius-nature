extends SceneTree

## The server of tools/play_saffra.sh. It carries the player far out on Saffra with a rifle, raises a house and a few
## raiders there, and parks a rover. What the server saw comes at the end.

const OUT := Vector2(-1230, -60)
const FOE := Vector2(-1226, -22)

var _site: Node3D
var _down := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	call_deferred("_run")


func _on(at: Vector2, up := 0.2) -> Vector3:
	return _site.position + Vector3(at.x, _site.height(at.x, at.y) + up, at.y)


## The same camp on the server and on the player's side, as the planets' own camps are.
static func add_camp(site: Node3D) -> Node3D:
	var camp: Node3D = load("res://scenes/enemies/encounter.gd").new()
	camp.name = "FarPlayCamp"
	camp.members = ["raider", "raider", "raider_gunner"] as Array[String]
	camp.respawn_sec = 9999.0
	camp.radius = 6.0
	camp.position = Vector3(FOE.x, site.height(FOE.x, FOE.y) + 0.2, FOE.y)
	site.get_node("Places").add_child(camp)
	return camp


func _run() -> void:
	while current_scene == null or not current_scene.has_node("Spawner"):
		await create_timer(0.5).timeout
	_site = current_scene.sites.saffra
	var camp := add_camp(_site)
	var me: Node3D
	while me == null:
		await create_timer(0.5).timeout
		for node: Node3D in get_nodes_in_group("player"):
			if root.multiplayer.get_peers().has(node.owner_peer_id) and not str(node.character_id).is_empty():
				me = node
	await create_timer(3.0).timeout
	var catalog := root.get_node("ItemCatalog")
	var gun: Object = catalog.make_instance(OS.get_environment("PLAY_GUN"), 1)
	me.inventory.add_or_stack(gun)
	me.inventory.add_or_stack(catalog.make_instance("energy_cell", 100))
	for uid: String in me.inventory.items:
		if me.inventory.items[uid].item.def_id == OS.get_environment("PLAY_GUN"):
			me.equipped_uid = uid
	me._autoload_magazine()
	me._push_inventory()
	me._push_stats()
	me.sync_equipment.rpc(me.equipped_uid)
	current_scene.ready_ground("saffra", _on(OUT))
	root.get_node("Fleet").move_player(me, _on(OUT), 0.0)
	print("PLAY carried, holding ", me.equipped_uid)
	await create_timer(1.5).timeout
	var homes: Node = root.get_node("Fleet").structures
	var found: Dictionary = homes.find_spot("cabin", _on(OUT + Vector2(26, 4)))
	if found.is_empty():
		print("PLAY no room for a house")
	else:
		var index: int = homes.raise(str(me.character_id), "Wanderer", "cabin", found, 1)
		var data: Dictionary = homes.structures[index]
		print("PLAY house at %s, its door at %s" % [found.position - _site.position, homes.door_point(data) - _site.position])
	var way := Vector2(330, 0)
	root.get_node("Vehicles").spawn_vehicle("scout_rover", _on(OUT + Vector2(10, -16), 0.7), atan2(-way.x, -way.y))
	while root.multiplayer.get_peers().has(me.owner_peer_id if is_instance_valid(me) else -1):
		await create_timer(1.0).timeout
		if is_instance_valid(me):
			var at := me.global_position - _site.position
			print("PLAY at %s, %.2f m over the ground, floor %s, raiders %d, corrections %d" % [at.snappedf(0.1), at.y - _site.height(at.x, at.z), me.is_on_floor(), camp._alive.values().filter(func(e: Variant) -> bool: return is_instance_valid(e) and e.health.alive).size(), me._diag_corr_count])
	quit()
