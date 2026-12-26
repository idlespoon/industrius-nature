extends SceneTree

## Extra ship decks on a real server with a real client. Run with tests/headless.sh <port> tests/decks_server.gd

var fleet: Node
var player: CharacterBody3D


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)


func aboard() -> Vector3:
	return player.global_position - fleet.origin(fleet.ship_of(str(player.character_id)))


func lift() -> void:
	fleet.use_console(int(fleet.ship_of(str(player.character_id)).slot), "lift", int(player.owner_peer_id))
	await create_timer(1.5).timeout


func _initialize() -> void:
	await process_frame
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	fleet = root.get_node("Fleet")
	var works := root.get_node("Construction")
	while get_nodes_in_group("player").is_empty():
		await create_timer(0.5).timeout
	await create_timer(5.0).timeout
	player = get_nodes_in_group("player")[0]
	var peer := int(player.owner_peer_id)
	var mine: Dictionary = fleet.ship_of(str(player.character_id))
	var deck: Vector3 = fleet.origin(mine)
	var inside: Node3D = fleet.world.interior(int(mine.slot))
	var hold: Node3D = inside.hold
	var before := {}
	for piece in get_nodes_in_group("building"):
		before[piece.entity_id] = piece.global_position
	var chair: Dictionary = root.get_node("BuildingRegistry").get_def("command_chair")
	var down := deck + Vector3(3, -8 + 0.82, 0)
	check(not fleet.build_problem(chair, down).is_empty(), "nothing can be built under a ship without a deck")
	check(inside.get_node_or_null("Decks") == null, "a ship without decks has no lift")
	root.get_node("Economy").set_credits(peer, 9000) if root.get_node("Economy").has_method("set_credits") else player.set("credits", 9000)
	for level in 3:
		check(fleet._yard_order(peer, mine, "upgrade", "decks").contains("level %d" % (level + 1)), "the yard sells level %d" % (level + 1))
		fleet._broadcast()
		await create_timer(1.0).timeout
		check(fleet.build_problem(chair, down).is_empty(), "the lower deck can be furnished at level %d" % (level + 1))
		check(fleet.build_problem(chair, down + Vector3(0, 0, 10)).is_empty() == (level >= 1), "and its far half: %s" % (level >= 1))
		check(fleet.build_problem(chair, down + Vector3(0, 16, 0)).is_empty() == (level >= 2), "and the glass deck: %s" % (level >= 2))
	check(not fleet.build_problem(chair, deck + Vector3(0, -8 + 0.82, -6)).is_empty(), "the lift stays clear")
	check(inside == fleet.world.interior(int(mine.slot)) and inside.hold == hold, "the ship and its hold were not rebuilt")
	await lift()
	check(aboard().distance_to(Vector3(0, -8, -4.8)) < 0.5 and player.is_on_floor(), "the lift goes to the lower deck: %s" % aboard())
	var zone: Dictionary = fleet.build_zone(deck + Vector3(3, -8, 0), [])
	var said: Dictionary = works.request_place_local(peer, "command_chair", deck + Vector3(3, -8, -1), 0.0, "deck_1")
	var made: Node3D = works.find_piece(str(said.get("entity_id", "")))
	check(bool(said.get("ok", false)) and made != null and absf(made.global_position.y - deck.y + 8 - 0.82) < 0.05, "a chair placed there stands on that deck: %s %s, floor %s" % [said, made.global_position - deck if made else null, float(zone.base_y) - deck.y])
	await lift()
	check(aboard().distance_to(Vector3(0, 8, -4.8)) < 0.5 and player.is_on_floor(), "then to the glass deck: %s" % aboard())
	await lift()
	check(absf(aboard().y) < 0.2 and player.is_on_floor() and aboard().z > fleet.Layout.bay_back(fleet.hull_spec(mine)), "and back beside the airlock: %s" % aboard())
	var moved := 0
	for piece in get_nodes_in_group("building"):
		if before.has(piece.entity_id) and before[piece.entity_id] != piece.global_position:
			moved += 1
	check(moved == 0 and not before.is_empty(), "none of %d pieces moved" % before.size())
	check(fleet._change_hull(peer, mine, "drover").contains("yours"), "a bigger hull keeps the decks")
	fleet._broadcast()
	await create_timer(1.5).timeout
	check(fleet.world.interior(int(mine.slot)).get_node_or_null("Decks") != null and made != null and fleet.Layout.in_bay(fleet.hull_spec(mine), made.global_position - deck), "with the chair still on its deck")
	var saved: Array = JSON.parse_string(JSON.stringify(fleet.snapshots()))
	fleet.restore(saved)
	check(fleet.upgrade(fleet.ship(int(mine.slot)), "decks") == 3, "decks are saved")
	print("DECKS TEST DONE")
