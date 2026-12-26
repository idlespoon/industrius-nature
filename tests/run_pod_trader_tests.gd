extends SceneTree

## The lone trader of an uncharted world, for somebody whose ship waits in orbit above it. No network.

const Galaxy = preload("res://game/galaxy.gd")

var fleet: Node
var failed := 0


func ok(good: bool, text: String) -> void:
	failed += 0 if good else 1
	print(("PASS " if good else "FAIL ") + text)


func _initialize() -> void:
	await process_frame
	fleet = root.get_node("Fleet")
	var world: Node3D = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	for _i in 30:
		await physics_frame
	var site: String = Galaxy.SITES.keys().filter(func(id: String) -> bool: return Galaxy.is_wild(id) and bool(Galaxy.SITES[id].get("trader", false)))[0]
	ok(fleet.wilds.open(site), "%s has a trader and opens" % site)
	for _i in 3000:
		if fleet.wilds.is_ready(site):
			break
		await physics_frame
	var desk: Node3D = world.sites[site].find_child("TraderTerminal", true, false)
	ok(desk != null, "the trader has a terminal")
	if desk != null:
		await _trade(world, site, desk)
	print("OK" if failed == 0 else "FAIL %d checks" % failed)
	quit(1 if failed else 0)


func _trade(world: Node3D, site: String, desk: Node3D) -> void:
	var economy := root.get_node("Economy")
	var hal: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	hal.name = "501"
	hal.owner_peer_id = 501
	hal.character_id = "hal"
	hal.position = desk.global_position + Vector3(0, 0.5, 1.4)
	world.get_node("Players").add_child(hal)
	var mine: Dictionary = fleet.create_ship("hal", "Heron")
	fleet.pods.hold(mine, site, true)
	economy.set_credits(501, 500)
	await physics_frame
	ok(mine.mode == "orbit" and Galaxy.site_at(hal.global_position) == site, "the ship is in orbit, its owner on the ground")
	ok(desk.apply_interact_for_test(501, Vector3.INF), "the terminal is in reach")
	var said: String = fleet.trade(501, "buy_good", "rations", 2)
	ok(int(mine.cargo.get("rations", 0)) == 2 and economy.credits_of(501) < 500, "freight goes up to the ship: %s" % said)
	var left: int = economy.credits_of(501)
	said = fleet.trade(501, "sell_good", "rations", 2)
	ok(mine.cargo.is_empty() and economy.credits_of(501) > left, "and is sold from it: %s" % said)
	fleet._order(mine, "launch", "")
	fleet.trade(501, "buy_good", "rations", 1)
	ok(mine.cargo.is_empty(), "nothing goes to a ship in flight")
