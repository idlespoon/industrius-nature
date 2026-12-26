extends SceneTree

## Teleporter pads on a real server with a real client. Run with tests/headless.sh <port> tests/teleport_server.gd

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)


func _initialize() -> void:
	await process_frame
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	var fleet := root.get_node("Fleet")
	var works := root.get_node("Construction")
	while get_nodes_in_group("player").is_empty():
		await create_timer(0.5).timeout
	await create_timer(5.0).timeout
	var player: CharacterBody3D = get_nodes_in_group("player")[0]
	var cid := str(player.character_id)
	var pads: Node = fleet.teleporters
	var mine: Dictionary = fleet.ship_of(cid)
	var deck: Vector3 = fleet.origin(mine)
	var homes: Node = fleet.homes
	homes.homes[0] = {"index": 0, "owner": cid, "owner_name": "Alpha", "site": "cinder", "size": 0, "trim": 0, "open": false}
	homes.homes[1] = {"index": 1, "owner": "bob", "owner_name": "Bob", "site": "rustfall", "size": 0, "trim": 0, "open": false}
	homes.changed.emit()
	var spot: Vector3 = deck + Vector3(2.4, 0, (fleet.Layout.BAY_FRONT + fleet.Layout.bay_back(fleet.hull_spec(mine))) * 0.5)
	var a: Node3D = works.furnish(cid, "teleporter", spot, 90)
	var b: Node3D = works.furnish(cid, "teleporter", homes.origin(0) + Vector3(-3, 0, -8), 0)
	var c: Node3D = works.furnish("bob", "teleporter", homes.origin(1) + Vector3(-3, 0, -8), 0)
	await create_timer(1.0).timeout
	var def: Dictionary = root.get_node("BuildingRegistry").get_def("teleporter")
	check(fleet.build_problem(def, a.global_position).is_empty() and fleet.build_problem(def, b.global_position).is_empty(), "a pad can be placed aboard and at home")
	check(not fleet.build_problem(def, Vector3(10, 1, 40)).is_empty(), "but not outdoors")
	check(pads.travel(player, a.entity_id, b.entity_id) != "", "refused from far away")
	fleet.move_player(player, spot + Vector3(0.5, 0.1, 0), 0.0)
	await create_timer(1.0).timeout
	var list: Array = pads.destinations(cid, a.entity_id)
	check(list.size() == 2, "lists the airlock and the pad at home: %s" % str(list.map(func(p: Dictionary) -> String: return p.name + ", " + p.note)))
	check(pads.travel(player, a.entity_id, c.entity_id) != "", "a stranger's pad does not answer")
	mine.mode = "flying"
	check(pads.travel(player, a.entity_id, b.entity_id) != "", "refused while flying")
	mine.mode = "docked"
	player._hurt_at = Time.get_ticks_msec()
	check(pads.travel(player, a.entity_id, b.entity_id) != "", "refused in a fight")
	player._hurt_at = -999999
	var said: String = pads.travel(player, a.entity_id, b.entity_id)
	await create_timer(3.5).timeout
	check(said == "" and player.global_position.distance_to(b.global_position) < 0.6 and player.is_on_floor(), "from the ship to the home on Cinder, still there after 3.5 s: %s %s" % [said, player.global_position - b.global_position])
	mine.mode = "flying"
	check(pads.travel(player, b.entity_id, a.entity_id) != "", "refused to a ship in flight")
	mine.mode = "docked"
	root.get_node("Journal").company.groups[77] = {"lead": cid, "members": [cid, "bob"]}
	check(pads.travel(player, b.entity_id, c.entity_id) != "", "a friend's closed pad does not answer")
	check(not pads.set_open(player, c.entity_id, true), "only its owner can open a pad")
	c.permission_mode = "PUBLIC"
	var block: Node3D = works.furnish("bob", "locker", homes.origin(1) + Vector3(-3, 0, -8), 0)
	await create_timer(0.5).timeout
	said = pads.travel(player, b.entity_id, c.entity_id)
	await create_timer(3.5).timeout
	var off := player.global_position - c.global_position
	check(said == "" and off.length() < 1.6 and Vector2(off.x, off.z).length() > 0.8, "to a friend's open pad, beside the locker on it: %s %s" % [said, off])
	root.get_node("Journal").company.groups.erase(77)
	said = pads.travel(player, c.entity_id, "ship")
	await create_timer(1.5).timeout
	check(said == "" and fleet.ship_at(player.global_position) == mine, "and back aboard by the airlock: %s" % said)
	check(pads.travel(player, c.entity_id, b.entity_id) != "", "a pad left behind no longer works")
	var saved: Dictionary = c.snapshot()
	check(saved.def_id == "teleporter" and saved.permission_mode == "PUBLIC", "a pad is saved with who may use it")
	print("TELEPORT TEST DONE")
