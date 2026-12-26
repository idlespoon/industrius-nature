extends "res://tests/run_structure_tests.gd"

## Settlements that players found: who may build, joining, pay, the stall, travellers, guards, saving and a world
## that closes. Also on an uncharted world.

const Towns = preload("res://game/towns.gd")
const Market = preload("res://game/market.gd")
const DAY := 86400.0


func _parts() -> void:
	_rules()
	await _play("cinder")
	var wilds: Node = fleet.get("wilds")
	if wilds == null:
		return
	for id: String in Galaxy.SITES:
		if land._wild(id):
			wilds.open(id)
			for i in 1500:
				if world.sites.get(id) != null and world.sites[id].built:
					break
				await physics_frame
			await _play(id)
			return


func _town(money: int, roles: Array) -> Dictionary:
	var town := Towns.blank()
	town.money = money
	for role: String in roles:
		Towns.hire(town, role, 0.0, 0)
	return town


func _good(id: int, def_id: String, many: int, price: int, by := "ann") -> Dictionary:
	return {"id": id, "item": {"def_id": def_id, "quantity": many, "uid": "u%d" % id}, "price": price, "by": by, "by_name": by}


func _rules() -> void:
	# Pay: a day ahead, and whoever is not paid leaves.
	var town := _town(1000, ["keeper", "banker", "guard_1", "guard_2"])
	ok(town.money == 1000 - 380 and Towns.wages(town) == 380, "the first day is paid when they start: %d left" % town.money)
	ok(town.staff.guard_1.name != town.staff.guard_2.name, "two guards are two people")
	var out := Towns.advance(town, DAY * 0.5, {}, 1)
	ok(out.left.is_empty() and town.money == 620, "nothing more is due during the day")
	out = Towns.advance(town, DAY + 1.0, {}, 1)
	ok(out.left.is_empty() and town.money == 240 and town.staff.size() == 4, "the second day is paid: %d left" % town.money)
	out = Towns.advance(town, 2.0 * DAY + 1.0, {}, 1)
	ok(town.money >= 0 and town.staff.size() + out.left.size() == 4 and not out.left.is_empty(), "240 credits do not pay for everybody: %s left, %d credits" % [out.left, town.money])
	# A year away in one go.
	town = _town(10060, ["keeper"])
	town.goods.append(_good(1, "iron_plate", 500, 5))
	Towns.advance(town, 365.0 * DAY, {"iron_plate": 5}, 1)
	ok(town.staff.is_empty() and town.money == 40, "10000 credits last 166 more days: %d left" % town.money)
	ok(int(town.due.ann) <= Towns.CATCH_UP * Towns.TRAVELLERS and int(town.due.ann) + 5 * int(town.goods[0].item.quantity if not town.goods.is_empty() else 0) == 2500, "what is sold and what is left add up: %s" % town.due)
	# The same in one go and in small steps.
	var one := _town(1000, ["keeper"])
	var two := _town(1000, ["keeper"])
	for each: Dictionary in [one, two]:
		each.goods = [_good(1, "iron_plate", 200, 7), _good(2, "circuit_board", 4, 90, "bob"), _good(3, "stone", 50, 999)]
	var prices := {"iron_plate": 7, "circuit_board": 90, "stone": 2}
	Towns.advance(one, 2.0 * DAY, prices, 3)
	for i in 480:
		Towns.advance(two, i * 360.0, prices, 3)
	Towns.advance(two, 2.0 * DAY, prices, 3)
	ok(one.due == two.due and one.money == two.money, "away or beside it, travellers buy the same: %s, %s" % [one.due, two.due])
	ok(one.goods.any(func(good: Dictionary) -> bool: return good.item.def_id == "stone" and good.item.quantity == 50), "nobody pays 999 for a stone")
	ok(int(one.due.get("ann", 0)) + int(one.due.get("bob", 0)) <= 2 * 24 * 90, "travellers have little money: %s in two days" % one.due)
	# Nobody at the stall, nothing sold.
	town = _town(0, [])
	town.goods = [_good(1, "iron_plate", 20, 5)]
	Towns.advance(town, 9.0 * DAY, prices, 1)
	ok(town.due.is_empty() and int(town.goods[0].item.quantity) == 20, "without a shopkeeper the goods wait")
	# Damaged saves.
	var known := func(id: String) -> bool: return id == "iron_plate"
	var back := Towns.clean({"rule": "junk", "money": -5, "staff": {"king": {}, "guard_1": {"until": 9e15}, "banker": 4}, "goods": [4, _good(1, "junk", 2, 2), _good(2, "iron_plate", 2, -2)], "members": [], "due": {"ann": 5, "bob": -1}}, 1000.0, known)
	ok(back.rule == "members" and back.money == 0 and back.staff.keys() == ["guard_1"] and back.staff.guard_1.until == 1000.0 + DAY and back.goods.size() == 1 and back.goods[0].price == 1 and back.due == {"ann": 5}, "a damaged record is put right: %s" % back)
	ok(Towns.clean(null, 0.0, known) == Towns.blank(), "and an empty one too")


## Around a place: no ground comes through an open floor, and it is never higher in front than the ledge allowed.
func _open_floor(site: String, type: String, middle: Vector3, ledge: float) -> void:
	var space := world.get_world_3d().direct_space_state
	var half: Vector2 = land.Catalog.half(type)
	var free := 0
	var worst := -INF
	var step := 0.0
	var stairs := 0
	for x in range(-60, 61, 12):
		for z in range(-60, 61, 12):
			var from := middle + Vector3(x, 30, z)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 60, 0), 1))
			if hit.is_empty():
				continue
			var yaw: int = [0, 90, 180, 270][posmod(x + z, 4)] if (x + z) % 24 == 0 else 45
			var found: Dictionary = land.survey(type, hit.position, yaw)
			if not str(found.problem).is_empty():
				continue
			free += 1
			stairs += int(float(found.steps) > 0.0)
			if float(found.steps) <= 0.0:
				step = maxf(step, -float(found.ground))
			for i in 60:
				var on := Vector3(randf_range(-half.x, half.x), 20, randf_range(-half.y, half.y)).rotated(Vector3.UP, deg_to_rad(yaw)) + found.position as Vector3
				var soil := space.intersect_ray(PhysicsRayQueryParameters3D.create(on, on - Vector3(0, 40, 0), 1))
				if not soil.is_empty() and land._is_ground(soil.collider):
					worst = maxf(worst, soil.position.y - found.position.y)
	print("FLOOR %s %s: %d places, %d with stairs, ground at most %.2f m above the floor, step at most %.2f m" % [site, type, free, stairs, worst, step])
	ok(free > 0 and worst < 0.02 and step <= ledge, "%s: the floor of a %s is clear and can be reached" % [site, type])


func _play(site: String) -> void:
	land.structures.clear()
	land.refresh()
	var economy: Node = root.get_node("Economy")
	var ann := Actor.new(5, "ann")
	var bob := Actor.new(6, "bob")
	var cat := Actor.new(7, "cat")
	for one: Actor in [ann, bob, cat]:
		world.add_child(one)
		economy.add_credits(one.owner_peer_id, 5000)
	var middle: Vector3 = world.pad_position(site, 1)
	# Cat lives here already.
	var hut: Dictionary = land.find_spot("cabin", middle)
	var cabin: int = land.raise("cat", "Cat", "cabin", hut, 0)
	await physics_frame
	await physics_frame
	var found: Dictionary = land.find_spot("settlement", hut.position)
	ok(not found.is_empty(), "%s has room for a settlement" % site)
	if found.is_empty():
		return
	for type: String in ["cabin", "hall", "settlement", "factory"]:
		var from := Time.get_ticks_usec()
		land.find_spot(type, hut.position)
		var search := Time.get_ticks_usec() - from
		from = Time.get_ticks_usec()
		for i in 20:
			land.survey(type, found.position, int(found.yaw))
		print("COST %s %s: looking for a place %.1f ms, one check %.2f ms" % [site, type, search / 1000.0, (Time.get_ticks_usec() - from) / 20000.0])
	_open_floor(site, "settlement", hut.position, 0.6)
	for type: String in ["well", "mine", "generator", "factory"]:
		_open_floor(site, type, hut.position, 1.6)
	ok(land.owner_problem("ann", "settlement", found.position).is_empty(), "anybody may found one")
	var index: int = land.raise("ann", "Ann", "settlement", found, 0)
	await physics_frame
	await physics_frame
	var data: Dictionary = land.structures[index]
	var here: Vector3 = land.at(data)
	ok(index >= 200 and land.outside_of(index) != null and land.inside_of(index) == null and data.name == "Ann's Landing", "%s: the marker stands, it is called %s" % [site, data.name])
	for one: Actor in [ann, bob, cat]:
		one.global_position = here + Vector3(0, 0, 3)
	# Its ground.
	ok(land.towns.at(here + Vector3(40, 0, 0)) == index and land.towns.at(here + Vector3(70, 0, 0)) < 0, "it reaches 60 metres")
	ok(land.owner_problem("bob", "settlement", here + Vector3(100, 0, 0)).contains("Too close"), "no second one next to it")
	ok(land.owner_problem("ann", "settlement", here + Vector3(4000, 0, 0)).contains("already"), "one for each founder")
	ok(land.owner_problem("bob", "cabin", here + Vector3(30, 0, 0)).contains("Join it"), "strangers build elsewhere: %s" % land.owner_problem("bob", "cabin", here + Vector3(30, 0, 0)))
	ok(fleet.guest_problem("bob", here + Vector3(10, 0, 10)).contains("Join it"), "that goes for walls and fences too")
	ok(land.owner_problem("bob", "cabin", here + Vector3(80, 0, 0)).is_empty() and land.owner_problem("ann", "cabin", here + Vector3(30, 0, 0)).is_empty(), "outside of it and as its founder it is free")
	ok(cabin < 0 or here.distance_to(hut.position) > 60.0 or fleet.guest_problem("cat", here + Vector3(10, 0, 10)).is_empty(), "who lived here before may go on building")
	# Joining and leaving.
	ok(land.order(6, index, "rename", "Bobtown").contains("Only"), "a stranger can't rename it")
	ok(land.order(6, index, "join").contains("Welcome") and land.owner_problem("bob", "cabin", here + Vector3(30, 0, 0)).is_empty(), "who joins may build")
	land.order(5, index, "rule", "founder")
	ok(land.owner_problem("bob", "cabin", here + Vector3(30, 0, 0)).contains("Only the founder"), "unless the founder decides otherwise")
	land.order(5, index, "rule", "all")
	land.order(6, index, "leave")
	ok(fleet.guest_problem("bob", here).is_empty(), "or lets everybody build")
	land.order(5, index, "rule", "members")
	land.order(5, index, "joining")
	ok(land.order(6, index, "join").contains("nobody"), "a closed settlement takes nobody in")
	land.order(5, index, "add", "bob")
	ok(land.towns.belongs(index, "bob"), "but its founder can")
	ok(land.order(5, index, "rename", "  ").contains("3 to 32") and land.order(5, index, "rename", "Amber Rest").contains("Amber Rest"), "it gets a name")
	var pump: Dictionary = data.duplicate(true) # a machine of the founder on the same square
	pump.type = "well"
	pump.work = {"share": false}
	ok(not land.works.helps("bob", pump), "machines in a settlement are private")
	pump.work.share = true
	ok(land.works.helps("bob", pump) and not land.works.helps("cat", pump), "until the owner shares them, and then only members use them")
	pump.owner = "cat"
	ok(not land.works.helps("bob", pump), "the owner has to belong there too")
	var told: Array = land.settlements(site)
	ok(told.size() == 1 and told[0].name == "Amber Rest" and told[0].members == 2 and told[0].position.is_equal_approx(here - Galaxy.SITES[site].at), "maps can show it: %s" % [told])
	var seen: Dictionary = land._public(data, "cat")
	ok(seen.town.members.is_empty() and seen.town.count == 1 and not seen.town.has("money") and not seen.town.has("goods"), "strangers do not learn what is in the chest")
	# Hiring.
	ok(land.order(5, index, "hire", "banker").contains("first day"), "nobody works for nothing")
	var had: int = economy.credits_of(6)
	land.order(6, index, "give", "", 1000)
	ok(economy.credits_of(6) == had - 1000 and int(data.town.money) == 1000, "a member fills the chest")
	ok(land.order(6, index, "take", "", 500).contains("Only") and land.order(6, index, "hire", "keeper").contains("Only"), "but does not empty it")
	for role in ["keeper", "banker", "guard_1"]:
		ok(land.order(5, index, "hire", role).contains("starts"), "%s starts" % role)
	ok(land.order(5, index, "hire", "keeper").contains("taken") and int(data.town.money) == 1000 - 260, "once each")
	# The stall.
	bob.inventory.add_or_stack(Items.catalog().make_instance("iron_plate", 20))
	var uid: String = bob.inventory.items.keys()[0]
	ok(land.order(7, index, "stall_add", uid, 5).contains("Only members"), "strangers do not sell here")
	land.order(6, index, "stall_add", uid, 9)
	ok(bob.inventory.count_def("iron_plate") == 0 and data.town.goods.size() == 1, "Bob's plates are on the stall")
	var good := str(int(data.town.goods[0].id))
	had = economy.credits_of(7)
	ok(land.order(7, index, "stall_buy", good, 3).contains("bought 3") and cat.inventory.count_def("iron_plate") == 3 and economy.credits_of(7) == had - 27, "Cat buys three")
	ok(land.order(5, index, "pack").contains("out of the chest"), "a settlement with credits in its chest stays")
	had = economy.credits_of(6)
	land.order(6, index, "earnings")
	ok(economy.credits_of(6) == had + 27, "Bob gets his 27 credits")
	bob.global_position = here + Vector3(0, 0, 40)
	ok(land.order(6, index, "stall_back", good) == "not here", "only from beside it")
	bob.global_position = here
	# Guards.
	await _guards(index, ann, bob, cat)
	# Saved, also while its world is closed.
	var wilds: Node = fleet.get("wilds")
	if land._wild(site):
		for one: Actor in [ann, bob, cat]:
			one.global_position = Vector3(0, 5, 0)
		wilds._close(wilds.open_worlds.find_key(site))
		land._watch()
		await physics_frame
		ok(land.outside_of(index) == null and land.structures.has(index) and land.settlements(site).size() == 1, "%s closed: the square is gone, the settlement is not" % site)
	var before: Dictionary = data.town.duplicate(true)
	land.restore(JSON.parse_string(JSON.stringify(land.snapshots())))
	data = land.structures[index]
	ok(data.name == "Amber Rest" and data.town.members.has("bob") and data.town.staff.size() == 3 and int(data.town.money) == int(before.money) and data.town.goods.size() == 1 and int(data.town.goods[0].item.quantity) == 17 and data.town.old == before.old, "%s: all of it comes back from a save" % site)
	# Days without anybody.
	for role: String in data.town.staff:
		data.town.staff[role].until -= 4.0 * DAY
	data.town.sold_at -= 4.0 * DAY
	land.towns.turn(preload("res://game/clock.gd").now())
	ok(data.town.staff.size() < 3 and not str(data.town.left).is_empty() and data.town.goods.size() + data.town.due.size() > 0 and land.structures.has(index), "%s: the pay ran out. %s" % [site, data.town.left])
	if land._wild(site):
		wilds.open(site)
		for i in 1500:
			if land._world_ready(site):
				break
			await physics_frame
		land._watch()
		await physics_frame
		ok(land.outside_of(index) != null, "%s: the square stands again" % site)
	# Giving it up.
	ann.global_position = here
	bob.global_position = here
	land.order(5, index, "take", "", 100000)
	land.order(5, index, "pack")
	ok(not land.structures.has(index) and ann.inventory.count_def("deed_settlement") == 1 and (cabin < 0 or land.structures.has(cabin)), "%s: given up, the deed is back and Cat's cabin stands" % site)
	# What Bob had on the stall waits until he plays again, also over a restart.
	land.restore(JSON.parse_string(JSON.stringify(land.snapshots())))
	var waits: Dictionary = land.towns.owed.get("bob", {})
	ok(not waits.is_empty() and (not waits.goods.is_empty() or int(waits.money) > 0), "%s: Bob's things wait for him: %s" % [site, waits])
	var plates := 0
	for item: Dictionary in waits.goods:
		plates += int(item.quantity)
	had = economy.credits_of(6)
	var money := int(waits.money)
	root.get_node("Persist")._character_peer["bob"] = 6
	# A bank with room for half a stack: nothing is lost and nothing comes twice.
	var room: int = Items.catalog().get_def("iron_plate").max_stack
	for i in 80:
		if bob.bank.add_or_stack(Items.catalog().make_instance("iron_plate", room)) != null:
			break
	var first: ItemInstance = bob.bank.get_item(bob.bank.items.keys()[0])
	first.quantity -= mini(3, plates)
	var full: int = bob.bank.count_def("iron_plate")
	land.towns.turn(preload("res://game/clock.gd").now())
	land.towns.turn(preload("res://game/clock.gd").now())
	var left: int = 0
	for item: Dictionary in land.towns.owed.get("bob", {"goods": []}).goods:
		left += int(item.quantity)
	ok(bob.bank.count_def("iron_plate") - full + left == plates, "%s: a full bank takes %d of %d plates, %d wait" % [site, bob.bank.count_def("iron_plate") - full, plates, left])
	plates = left
	bob.bank.setup(8, 10, "bank_bob")
	bob.bank.items.clear()
	land.towns.turn(preload("res://game/clock.gd").now())
	ok(land.towns.owed.is_empty() and bob.bank.count_def("iron_plate") == plates and economy.credits_of(6) == had + money, "%s: he finds %d plates in his bank and %d credits" % [site, plates, money])
	root.get_node("Persist")._character_peer.erase("bob")
	land.structures.clear()
	land.refresh()
	for one: Actor in [ann, bob, cat]:
		one.free()


func _guards(index: int, ann: Actor, bob: Actor, cat: Actor) -> void:
	for one: Actor in [ann, bob, cat]:
		one.global_position += Vector3(0, 0, 500)
	var data: Dictionary = land.structures[index]
	var post: Vector3 = land.towns.stand(data, "guard_1")
	var out: Vector3 = (post - land.at(data)).normalized()
	out.y = 0.0
	# Wild worlds have boulders, so the enemy stands where the guard can see it.
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	for i in 7:
		var way := out.rotated(Vector3.UP, (ceili(i / 2.0) * (1 if i % 2 == 0 else -1)) * 0.3)
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(post + Vector3.UP * 1.4, post + way * 12.0 + Vector3.UP * 1.5, 1)).is_empty():
			out = way
			break
	var foe := _foe(post + out * 12.0 + Vector3.UP * 0.5)
	await physics_frame
	var full: float = foe.health.current
	var items: int = get_nodes_in_group("world_item").size()
	for i in 6:
		land.towns.watch(0.5)
	ok(foe.health.current < full, "a guard shoots at %s, %d of %d health left" % [foe.kind_id, foe.health.current, full])
	for i in 60:
		if foe.health.alive:
			land.towns.watch(0.5)
	ok(not foe.health.alive and get_nodes_in_group("world_item").size() == items, "and brings it down, nothing is left behind")
	# Something strong wins.
	var brute := _foe(post + out * 1.5)
	brute.health.current = 1e6
	brute.attack_damage = 90.0
	await physics_frame
	for i in 20:
		land.towns.watch(0.5)
	ok(float(land.towns.guards["%d:guard_1" % index].down) > 0.0, "a guard can lose")
	brute.free()
	for i in 380:
		land.towns.watch(0.5)
	ok(float(land.towns.guards["%d:guard_1" % index].down) <= 0.0, "and is back later")
	for one: Actor in [ann, bob, cat]:
		one.global_position -= Vector3(0, 0, 500)


func _foe(at: Vector3) -> Node3D:
	var foe: Node3D = load("res://scenes/enemies/robot.gd").new()
	foe.kind_id = "stinger"
	foe.position = at
	world.add_child(foe)
	foe.set_physics_process(false)
	return foe
