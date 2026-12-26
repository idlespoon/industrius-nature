extends SceneTree

## Structures on open ground: where they fit on every world, buying, placing, rights, furniture, the shop
## counter, packing up and saving. Uses the real world without a network.

const Galaxy = preload("res://game/galaxy.gd")
const Catalog = preload("res://game/structure_catalog.gd")

var failed := 0
var checks := 0
var fleet: Node
var land: Node
var world: Node3D


class Actor extends Node3D:
	var owner_peer_id := 2
	var character_id := "ann"
	var display_name := "Ann#0001"
	var velocity := Vector3.ZERO
	var inventory := InventoryGrid.new()
	var said := ""
	var combat_flags := 0
	var level := 1

	func _init(peer: int, id: String) -> void:
		owner_peer_id = peer
		character_id = id
		display_name = id.capitalize()
		inventory.setup(8, 10, "bag_" + id)
		add_to_group("player")

	func _push_inventory() -> void:
		pass

	func _push_credits() -> void:
		pass

	func _mark_persist_dirty() -> void:
		pass

	func show_build_message(text: String) -> void:
		said = text


func ok(good: bool, text: String) -> void:
	checks += 1
	if not good:
		failed += 1
		print("FAIL ", text)


func _initialize() -> void:
	await process_frame
	fleet = root.get_node("Fleet")
	land = fleet.structures
	root.get_node("Journal").set_process(false)
	world = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(world)
	for i in 30:
		await physics_frame
	_catalog()
	_slots()
	await _ground()
	_edges()
	await _rocks()
	await _tenants()
	await _life()
	await _uncharted()
	print("%s run_structure_tests checks=%d failed=%d" % ["OK" if failed == 0 else "FAIL", checks, failed])
	quit(1 if failed else 0)


func _catalog() -> void:
	var registry: Node = root.get_node("BuildingRegistry")
	for type: String in Catalog.ORDER:
		var spec: Dictionary = Catalog.TYPES[type]
		ok(registry.has_def(Catalog.PREFIX + type) and Items.catalog().has_def(Catalog.DEED + type), "%s has a piece and a deed" % type)
		ok(spec.inner.x % 2 == 1 and spec.outer.x % 2 == 1, "%s has a middle for its door" % type)
		ok(Catalog.type_of(Catalog.DEED + type) == type, "a deed knows its type")
		for row: Array in Catalog.SAMPLES[type]:
			var def: Dictionary = registry.get_def(row[0])
			ok(not def.is_empty(), "%s sample %s exists" % [type, row[0]])
	ok(Catalog.type_of("sofa").is_empty() and Catalog.ORDER.size() == Catalog.TYPES.size(), "nothing else is a structure")


## Every set of rooms has a place of its own inside the play area.
func _slots() -> void:
	for index in land.LIMIT:
		var data: Dictionary = land._blank(index, "hall")
		data.site = Galaxy.SITES.keys()[index % Galaxy.SITES.size()]
		land.structures[index] = data
	for index: int in land.structures:
		var spot: Vector3 = land.inside_point(index)
		if land.index_at(spot) != index or Galaxy.site_at(spot) != str(land.structures[index].site) or not Galaxy.PLAY_BOUNDS.has_point(spot) or Galaxy.ship_slot_at(spot) >= 0 or fleet.homes.index_at(spot) >= 0:
			ok(false, "structure %d has rooms of its own" % index)
	land.structures.clear()


## There is room for a small and for the largest structure near the pads of every world.
func _ground() -> void:
	for site: String in Galaxy.SITES:
		var pad: Vector3 = world.pad_position(site, 0)
		if str(Galaxy.SITES[site].kind) == "station":
			ok(not str(land.survey("cabin", pad + Vector3(20, 0, 20), 0).problem).is_empty(), "nothing is built on the station")
			continue
		if site == Galaxy.HOME_SITE:
			for at: Vector2 in land.VALLEY_ROAD:
				var middle := Vector3(at.x, world.ground_height(site, at.x, at.y), at.y)
				ok(not str(land.survey("cabin", middle, 0).problem).is_empty(), "the valley road stays open at %s" % at)
		ok(not str(land.survey("cabin", pad, 0).problem).is_empty(), "%s pads stay clear" % site)
		for type: String in ["cabin", "hall"]:
			var began := Time.get_ticks_msec()
			var found: Dictionary = land.find_spot(type, pad)
			ok(not found.is_empty(), "%s has room for a %s" % [site, type])
			if not found.is_empty():
				print("SPOT %s %s %s, %d m from the pad, yaw %d, step %.2f, %d ms" % [site, type, found.position - Galaxy.SITES[site].at, found.position.distance_to(pad), found.yaw, found.ground, Time.get_ticks_msec() - began])
		for town: Vector3 in land.SETTLEMENTS.get(site, []):
			var square: Vector3 = Galaxy.SITES[site].at + Vector3(town.x, 0, town.y)
			square.y = world.ground_height(site, square.x, square.z)
			ok(str(land.survey("cabin", square, 0).problem).contains("settlement"), "%s: no houses in town" % site)
		_map(site)
		await _climb(site)


## How much of the open ground takes a homestead when the door may turn. MAP=1 draws it: . is free, letters say why not.
## Somebody walks from the foot of the stairs to the door and back, on the longest flights that fit.
func _climb(site: String) -> void:
	var middle: Vector3 = Galaxy.SITES[site].at
	var tried := 0
	var good := 0
	var longest := 0.0
	for z in range(-126, 127, 14):
		for x in range(-126, 127, 14):
			if tried >= 6:
				break
			var top := middle + Vector3(x + 0.013, 0, z + 0.017)
			var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top + Vector3(0, 150, 0), top - Vector3(0, 90, 0), 1))
			if hit.is_empty():
				continue
			for yaw: int in [0, 90, 180, 270]:
				var found: Dictionary = land.survey("cabin", hit.position, yaw)
				if not str(found.problem).is_empty() or float(found.steps) < 1.0:
					continue
				tried += 1
				longest = maxf(longest, found.steps)
				found.yaw = yaw
				var index: int = land.raise("climber", "Climber", "cabin", found, 0)
				await physics_frame
				await physics_frame
				good += int(await _walk_up(index))
				land.structures.erase(index)
				land.refresh()
				await physics_frame
				break
	print("STAIRS %s %d of %d climbed, longest %.1f m" % [site, good, tried, longest])
	ok(good == tried, "%s: every flight of stairs can be walked, %d of %d" % [site, good, tried])


func _walk_up(index: int) -> bool:
	var data: Dictionary = land.structures[index]
	var turn := Basis(Vector3.UP, deg_to_rad(float(data.yaw)))
	var base: Vector3 = land.at(data)
	var half: Vector2 = Catalog.half(str(data.type))
	var walker := CharacterBody3D.new()
	walker.collision_layer = 0
	walker.floor_max_angle = deg_to_rad(45.0)
	walker.floor_snap_length = 0.4
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.35
	shape.shape.height = 1.8
	shape.position.y = 0.9
	walker.add_child(shape)
	world.add_child(walker)
	var door := base + turn * Vector3(0, 0.05, half.y + 1.0)
	var foot := base + turn * Vector3(0, 0, half.y + 2.4 + float(data.steps) + 1.2)
	walker.global_position = door
	var fine := true
	for goal: Vector3 in [foot, door]:
		var ticks := 0
		while Vector2(goal.x - walker.global_position.x, goal.z - walker.global_position.z).length() > 0.4 and ticks < 500:
			var way := goal - walker.global_position
			way.y = 0.0
			way = way.normalized() * 5.0
			walker.velocity = Vector3(way.x, walker.velocity.y - 0.4 if not walker.is_on_floor() else -0.5, way.z)
			walker.move_and_slide()
			ticks += 1
			if ticks % 40 == 0:
				await physics_frame
		fine = fine and ticks < 500
	fine = fine and absf(walker.global_position.y - base.y) < 0.4
	if not fine:
		print("STUCK %s at %s, door %s, foot %s, steps %.1f" % [data.site, walker.global_position, door, foot, data.steps])
		for hit in walker.get_slide_collision_count():
			print("  against %s, normal %s" % [walker.get_slide_collision(hit).get_collider(), walker.get_slide_collision(hit).get_normal()])
	walker.queue_free()
	return fine


func _map(site: String) -> void:
	var middle: Vector3 = Galaxy.SITES[site].at
	var why := {}
	var free := 0
	var all := 0
	var count := {}
	for z in range(-126, 127, 12):
		var line := ""
		for x in range(-126, 127, 12):
			var top := middle + Vector3(x + 0.013, 0, z + 0.017)
			var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top + Vector3(0, 150, 0), top - Vector3(0, 90, 0), 1))
			if hit.is_empty():
				line += " "
				continue
			var problem := ""
			for yaw: int in [0, 90, 180, 270, 45, 135, 225, 315]:
				problem = land.survey("house", hit.position, yaw).problem
				if not problem.contains("too steep"):
					break
			all += 1
			free += int(problem.is_empty())
			count[problem] = int(count.get(problem, 0)) + 1
			if not problem.is_empty() and not why.has(problem):
				why[problem] = char(97 + why.size())
			line += "." if problem.is_empty() else str(why[problem])
		if OS.has_environment("MAP"):
			print("MAP %s %5d %s" % [site, z, line])
	print("FREE %s %d%% of %d spots, %s" % [site, 100 * free / maxi(1, all), all, count])


## The walkable part of the valley ends at the mountains, not at the end of the ground.
func _edges() -> void:
	var walk: Dictionary = land._walkable()
	var box := Rect2(Vector2.ZERO, Vector2.ZERO)
	for square: Vector2i in walk:
		box = box.expand(Vector2(square) * land.WALK_STEP)
	print("WALK %d squares, %s to %s" % [walk.size(), box.position, box.end])
	# Nothing stands at or past the edge of any world, and no door opens onto it.
	for site: String in Galaxy.SITES:
		if str(Galaxy.SITES[site].kind) == "station":
			continue
		var middle: Vector3 = Galaxy.SITES[site].at
		var edge: float = land.edge_of(site)
		var rim := Rect2(-edge, -edge, edge * 2.0, edge * 2.0)
		if site == Galaxy.HOME_SITE:
			rim = land.VALLEY
		else:
			ok(edge > 100.0, "%s: its edge is known, %d m" % [site, edge])
		var wrong := 0
		var tried := 0
		for step in 24:
			var along := step / 23.0
			for spot: Vector2 in [Vector2(rim.position.x, lerpf(rim.position.y, rim.end.y, along)), Vector2(rim.end.x, lerpf(rim.position.y, rim.end.y, along)), Vector2(lerpf(rim.position.x, rim.end.x, along), rim.position.y), Vector2(lerpf(rim.position.x, rim.end.x, along), rim.end.y)]:
				for out: float in [0.98, 1.0, 1.05, 1.15]:
					var flat := rim.get_center() + (spot - rim.get_center()) * out
					var at := middle + Vector3(flat.x, 0, flat.y)
					var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0.013, 150, 0.017), at + Vector3(0.013, -90, 0.017), 1))
					if not hit.is_empty():
						at.y = hit.position.y
					for yaw: int in [0, 90, 180, 270]:
						tried += 1
						wrong += int(str(land.survey("cabin", at, yaw).problem).is_empty())
		ok(wrong == 0, "%s: nothing is built at its edge, %d of %d were" % [site, wrong, tried])
	ok(walk.size() > 1000, "most of the valley can be walked")
	ok(land.VALLEY.grow(12).encloses(box), "the valley is closed, walkable from %s to %s" % [box.position, box.end])


## Rocks and trees make room for a structure and come back when it is gone.
func _rocks() -> void:
	for site: String in ["cinder", "glowmire", Galaxy.HOME_SITE]:
		var done := false
		for body: StaticBody3D in land._scenery(site):
			var spot := body.global_position
			spot.y = world.ground_height(site, spot.x, spot.z) if site != Galaxy.HOME_SITE else spot.y
			for yaw: int in [0, 90, 180, 270]:
				var found: Dictionary = land.survey("cabin", spot, yaw)
				if not str(found.problem).is_empty():
					continue
				found.yaw = yaw
				var index: int = land.raise("ann", "Ann", "cabin", found, 0)
				ok(not body.visible and body.collision_layer == 0, "%s: a rock or tree makes room" % site)
				land.structures.erase(index)
				land.refresh()
				ok(body.visible and body.collision_layer == 1, "%s: and comes back" % site)
				done = true
				break
			if done:
				break
		ok(done, "%s: found a rock or tree to build on, of %d" % [site, land._scenery(site).size()])
		await physics_frame


## A furnished house gets a tenant who pays, gives jobs, walks between the furniture and leaves when it goes.
func _tenants() -> void:
	var Tenants = load("res://game/tenants.gd")
	var registry: Node = root.get_node("BuildingRegistry")
	var Tenant = load("res://scenes/structures/tenant.gd")
	var economy: Node = root.get_node("Economy")
	var build: Node = root.get_node("Construction")
	for kind: String in Tenants.KINDS:
		for id: String in Tenants.KINDS[kind].likes:
			ok(not registry.get_def(id).is_empty(), "%s is furniture" % id)
		for id: String in Tenants.KINDS[kind].wants:
			ok(land.Market.SUPPLIES.has(id) and Items.catalog().get_def(id) != null, "%s can be bought" % id)
	ok(Tenants.judge(["bunk", "sofa", "rug", "stool", "mug"]).missing.size() == 1, "a dark house is not enough")
	ok(Tenants.judge(["bunk", "lamp_floor", "rug", "stool", "mug"]).kind == "settler", "a plain house brings a settler")
	ok(Tenants.judge(["bunk", "lamp_floor", "planter", "planter", "computer"]).kind == "botanist", "plants bring a botanist")
	ok(Tenants.judge(["bunk", "lamp_floor", "planter", "crew_furnace", "computer"]).kind == "engineer", "machines bring an engineer")
	ok(Tenants.clean({"kind": "ghost"}, {}).is_empty() and Tenants.clean(7, {}).is_empty(), "damaged tenants are left out")
	var ann := Actor.new(2, "ann")
	var bob := Actor.new(3, "bob")
	world.get_node("Players").add_child(ann)
	world.get_node("Players").add_child(bob)
	var index: int = land.raise("ann", "Ann", "house", land.find_spot("house", world.pad_position("cinder", 0)), 0)
	var data: Dictionary = land.structures[index]
	ann.global_position = land.inside_point(index)
	bob.global_position = land.inside_point(index)
	land.visit(1000.0)
	land.visit(5000.0)
	ok(data.tenant.is_empty(), "nobody moves into an empty house")
	for row: Array in land.Catalog.SAMPLES["house"]:
		build.furnish("ann", row[0], land.origin(index) + row[1], row[2], row[3])
	await physics_frame
	var now: float = land.Clock.now() - 4000.0
	land.visit(now)
	ok(data.tenant.is_empty(), "it takes a while")
	land.visit(now + 61.0)
	ok(not data.tenant.is_empty(), "a tenant moves in")
	if data.tenant.is_empty():
		return
	var body: Node3D = land.inside_of(index).get_node_or_null("Tenant")
	ok(body != null and body.display_name == data.tenant.name, "%s stands in the house" % data.tenant.name)
	# Walking.
	body._plan()
	ok(body.route.size() >= 3, "has somewhere to walk, %d stops" % body.route.size())
	var boxes := []
	for piece: Node3D in land.pieces_in(index):
		var def: Dictionary = registry.get_def(piece.def_id)
		var away: Vector3 = piece.global_position - land.origin(index)
		if def.size.y >= 0.15 and away.y - def.size.y * 0.5 <= 2.1:
			boxes.append([Vector2(away.x, away.z), Vector2(def.size.x, def.size.z) * 0.5, piece.global_rotation.y])
	var hits := 0
	var last: Vector3 = body.where(0.0).at
	var jump := 0.0
	for step in 1200:
		var here: Vector3 = body.where(step * 0.25).at
		jump = maxf(jump, here.distance_to(last))
		last = here
		hits += int(not land.Catalog.in_room("house", here, 0.0) or not Tenant._free(Vector2(here.x, here.z), boxes.map(func(b: Array) -> Array: return [b[0], b[1] - Vector2.ONE * 0.3, b[2]])))
	ok(hits == 0 and jump < 0.4, "never walks through furniture or walls, %d hits, longest step %.2f" % [hits, jump])
	# Rent.
	economy.set_credits(2, 0)
	economy.set_credits(3, 0)
	land.order(3, index, "rent")
	ok(economy.credits_of(3) == 0, "a guest cannot take the rent")
	land.order(2, index, "rent")
	var first: int = economy.credits_of(2)
	ok(first >= 15 and first <= 17, "an hour of rent is %d credits" % first)
	land.order(2, index, "rent")
	ok(economy.credits_of(2) == first, "only once")
	data.tenant.paid = land.Clock.now() - 40 * 3600.0
	land.order(2, index, "rent")
	ok(economy.credits_of(2) - first == 120, "the box holds 120 credits at most, %d" % (economy.credits_of(2) - first))
	land.order(2, index, "rent")
	ok(economy.credits_of(2) - first == 120, "and is empty then")
	# Jobs.
	ok(land._home(bob, data, true).job.is_empty(), "guests hear of no job")
	var task: Dictionary = land._home(ann, data, true).job
	ok(not task.is_empty(), "the owner hears of a job")
	economy.set_credits(2, 0)
	land.order(2, index, "job")
	ok(economy.credits_of(2) == 0 and not data.tenant.job.is_empty(), "no pay without the goods")
	if not task.is_empty():
		var qty: int = task.qty
		while qty > 0:
			var part: int = mini(qty, Items.catalog().get_def(task.item).max_stack)
			ann.inventory.add_or_stack(Items.catalog().make_instance(task.item, part))
			qty -= part
		land.order(2, index, "job")
		ok(economy.credits_of(2) == task.pay and ann.inventory.count_def(task.item) == 0, "%d %s for %d credits" % [task.qty, task.item, task.pay])
		ok(land._home(ann, data, true).job.is_empty(), "the next job takes a while")
	# Saving.
	var saved: Array = JSON.parse_string(JSON.stringify(land.snapshots()))
	var who: String = data.tenant.name
	land.restore(saved)
	data = land.structures[index]
	ok(data.tenant.get("name", "") == who and land.inside_of(index).has_node("Tenant"), "%s still lives there after a restart" % who)
	ok(land._public(data, "bob").tenant.keys() == ["kind", "name"], "others learn only who lives there")
	# Leaving.
	ok(land._pack(ann, index).begins_with("Pick up"), "a furnished house is not packed up")
	for piece: Node in land.pieces_in(index):
		piece.get_parent().remove_child(piece)
		piece.queue_free()
	now = land.Clock.now()
	data.tenant.paid = now - 7200.0
	land.visit(now)
	ok(not data.tenant.is_empty(), "a tenant gives you time")
	land.visit(now + 181.0)
	ok(data.tenant.is_empty() and not land.inside_of(index).has_node("Tenant"), "and leaves an empty house")
	ok(int(data.till) == 30, "what they owed stays in the box, %d" % int(data.till))
	economy.set_credits(2, 0)
	land.order(2, index, "rent")
	ok(economy.credits_of(2) == 30 and land.pack_problem(index) == "Somebody is still inside.", "the owner takes it: %s" % land.pack_problem(index))
	land.structures.clear()
	land.refresh()
	for actor: Node in [ann, bob]:
		actor.get_parent().remove_child(actor)
		actor.queue_free()
	economy.set_credits(2, 0)
	economy.set_credits(3, 0)


func _life() -> void:
	var economy: Node = root.get_node("Economy")
	var build: Node = root.get_node("Construction")
	var session: Node = root.get_node("Session")
	var ann := Actor.new(2, "ann")
	var bob := Actor.new(3, "bob")
	world.get_node("Players").add_child(ann)
	world.get_node("Players").add_child(bob)
	# The land office.
	ann.global_position = land.office_point(world, "industria")
	economy.set_credits(2, 100)
	land.order(2, -1, "deed", "cabin")
	ok(ann.inventory.count_def("deed_cabin") == 0, "a deed costs money")
	economy.set_credits(2, 3000)
	land.order(2, -1, "deed", "cabin")
	ok(ann.inventory.count_def("deed_cabin") == 1 and economy.credits_of(2) == 2750, "bought a deed")
	bob.global_position = Vector3(0, 0, -20)
	economy.set_credits(3, 3000)
	land.order(3, -1, "deed", "cabin")
	ok(bob.inventory.count_def("deed_cabin") == 0, "deeds are sold at the office only")
	# Placing.
	var found: Dictionary = land.find_spot("cabin", ann.global_position)
	var spot: Vector3 = found.position
	ann.global_position = spot + Vector3(0, 0, 14).rotated(Vector3.UP, deg_to_rad(found.yaw))
	var made: Dictionary = build.request_place_local(2, "structure_cabin", spot, found.yaw, "a1")
	ok(bool(made.ok) and land.structures.size() == 1 and ann.inventory.count_def("deed_cabin") == 0, "placed the cabin: %s" % made.reason)
	made = build.request_place_local(2, "structure_cabin", spot + Vector3(30, 0, 0), found.yaw, "a2")
	ok(not made.ok, "a second one needs a second deed")
	ok(not str(land.survey("cabin", spot + Vector3(6, 0, 0), 0).problem).is_empty(), "structures keep their distance")
	ok(not fleet.build_problem({"role": "decor", "size": Vector3.ONE}, spot + Vector3(0, 1, 0)).is_empty(), "nothing is built into a structure")
	if land.structures.is_empty():
		return
	var index: int = land.structures.keys()[0]
	var data: Dictionary = land.structures[index]
	await physics_frame
	await physics_frame
	# Doors.
	var slot: int = land.SLOT_BASE + index
	var door: Node3D = land.outside_of(index).get_node("Door")
	ok(door.can_reach(land.door_point(data)), "the door is in reach from outside")
	bob.global_position = land.door_point(data)
	fleet.use_console(slot, "structure_door", 3)
	ok(land.index_at(bob.global_position) < 0, "a closed door stops a stranger")
	ann.global_position = land.door_point(data)
	fleet.use_console(slot, "structure_door", 2)
	ok(land.index_at(ann.global_position) == index, "the owner walks in")
	# Rights.
	land.order(2, index, "add", "bob")
	fleet.use_console(slot, "structure_door", 3)
	ok(land.index_at(bob.global_position) == index, "a guest on the list walks in")
	var rooms: Node3D = land.inside_of(index)
	ok(rooms.vault.get_parent().can_use("ann") and not rooms.vault.get_parent().can_use("bob"), "the vault is closed to guests")
	var middle: Vector3 = land.origin(index) + Vector3(0, 0, -7)
	ann.inventory.add_or_stack(Items.catalog().make_instance("scrap_metal", 20))
	bob.inventory.add_or_stack(Items.catalog().make_instance("scrap_metal", 20))
	bob.global_position = middle + Vector3(2, 0, 2)
	ann.global_position = middle + Vector3(-2, 0, 2)
	ok(not build.request_place_local(3, "sofa", middle, 0, "b1").ok, "a guest does not decorate")
	made = build.request_place_local(2, "locker", middle, 0, "a3", 2)
	ok(made.ok, "the owner decorates: %s" % made.reason)
	var locker: Node = build.find_piece(made.entity_id)
	ok(locker != null and not locker.can_use("bob") and locker.can_use("ann"), "a guest does not open the locker")
	land.order(3, index, "rights", "bob", 2)
	ok(int(data.people.bob.level) == 1, "a guest cannot promote himself")
	land.order(2, index, "rights", "bob", 2)
	made = build.request_place_local(3, "stool", middle + Vector3(3, 0, -1), 0, "b2")
	ok(made.ok and locker.can_use("bob") and rooms.vault.get_parent().can_use("bob"), "a helper decorates and opens the vault: %s" % made.reason)
	ok(not build.request_place_local(2, "wood_wall", middle, 0, "a4").ok, "no walls inside")
	land.order(2, index, "trim", "", 6)
	land.order(2, index, "name", "The  Burrow")
	ok(int(data.trim) == 6 and economy.credits_of(2) == 2350 and data.name == "The  Burrow", "finish and name: %d" % economy.credits_of(2))
	var stood: Vector3 = land.outside_of(index).position
	# Saving.
	rooms.vault.seed_item("ration_pack", 2, 0, 0)
	var persist: Node = root.get_node("Persist")
	var blob: Dictionary = JSON.parse_string(JSON.stringify(persist.capture_world_blob(world)))
	ok(blob.structures.size() == 1 and blob.storages.has("structure_vault_%d" % index), "structure and vault are in the save")
	land.structures.clear()
	land.refresh()
	ok(land.outside_of(index) == null, "a structure that is gone leaves nothing behind")
	land.restore(blob.structures)
	data = land.structures[index]
	ok(data.name == "The  Burrow" and int(data.people.bob.level) == 2 and int(data.trim) == 6 and typeof(data.yaw) == TYPE_INT, "a structure is saved whole")
	ok(land.outside_of(index) != null and land.outside_of(index).position.distance_to(stood) < 0.01, "it stands where it stood: %s, %s" % [stood, land.outside_of(index).position])
	land.restore([{"index": -1}, {"index": 200, "type": "cabin"}, "x", {"index": 1, "type": "castle", "site": "cinder"}] + blob.structures)
	ok(land.structures.size() == 1, "broken records are dropped")
	ok(land.snapshots().size() == 2, "a structure of a world this build does not know is kept in the save")
	data = land.structures[index]
	# Packing up.
	ann.global_position = land.inside_point(index)
	land.order(2, index, "pack")
	ok(land.structures.size() == 1, "furniture keeps it from being packed")
	for piece: Node in land.pieces_in(index):
		build.pickup_local(2, piece.entity_id, "p" + piece.entity_id)
	ann.global_position = middle
	for piece: Node in land.pieces_in(index):
		build.pickup_local(2, piece.entity_id, "q" + piece.entity_id)
	ok(land.pieces_in(index).is_empty(), "the owner picks up everything, a helper's things too")
	land.inside_of(index).vault.inventory.setup(10, 8, "x")
	bob.global_position = land.door_point(data)
	land.order(2, index, "pack")
	ok(land.structures.is_empty() and ann.inventory.count_def("deed_cabin") == 1 and land.index_at(ann.global_position) < 0, "packed up, back outside with the deed")
	# The shop. The test menu only works where cheats are allowed.
	session.dev_cheats = false
	land.order(2, -1, "test_spawn", "shop")
	ok(land.structures.is_empty(), "no test tools on a normal server")
	session.dev_cheats = true
	land.restore(blob.structures)
	land.structures.clear()
	land.refresh()
	for type: String in Catalog.ORDER:
		land.order(2, -1, "test_spawn", type)
		var last: Dictionary = land.structures.get(land.structures.size() - 1, {})
		ok(str(last.get("type", "")) == type, "test menu builds a %s" % type)
		if last.is_empty():
			continue
		await physics_frame
		await physics_frame
		ok(land.index_at(ann.global_position) < 0 and ann.global_position.distance_to(land.door_point(last)) < 0.1, "%s: taken to the door" % type)
		var at := int(last.index)
		ann.global_position = land.inside_point(at)
		land.order(2, -1, "test_furnish")
		ok(land.pieces_in(at).size() == Catalog.SAMPLES[type].size(), "%s is furnished" % type)
		for row: Array in Catalog.SAMPLES[type]:
			var def: Dictionary = root.get_node("BuildingRegistry").get_def(row[0])
			var high: float = row[1].y - def.size.y * 0.5 if str(def.mount) == "ceiling" else row[1].y + def.size.y * 0.5
			var problem: String = land.build_problem(def, land.origin(at) + Vector3(row[1].x, high, row[1].z))
			ok(problem.is_empty(), "%s sample %s stands well: %s" % [type, row[0], problem])
	_shop(ann, bob, economy)
	var workshop: Node3D = land.inside_of(4)
	ok(workshop.stations.size() == 3 and workshop.stations[0].get_parent().can_use("ann") and not workshop.stations[0].get_parent().can_use("bob"), "three machines, closed with the door")
	land.structures[4].open = true
	ok(workshop.stations[0].get_parent().can_use("bob"), "an open workshop shares its machines")
	ann.inventory.add_or_stack(Items.catalog().make_instance("deed_house", 1))
	ok(not land.owner_problem("ann").is_empty(), "there is a limit for each player")
	_hall(ann, bob, economy)
	land._drop(0)


## A hall lent to a company: who may do what, and what is left when the company ends.
func _hall(ann: Actor, bob: Actor, economy: Node) -> void:
	var company: Node = land._company()
	if company == null:
		print("SKIP no companies in this build")
		return
	var index := 5
	var data: Dictionary = land.structures[index]
	ann.global_position = land.inside_point(index)
	economy.set_credits(2, 1000)
	land.order(2, index, "crew", "", 1)
	ok(str(data.crew).is_empty(), "without a company the hall stays private")
	company.act(ann, "crew_new", "Test Works")
	land.order(2, index, "crew", "", 1)
	ok(str(data.crew) == company.crew_of("ann") and not str(data.crew).is_empty(), "the captain lends the hall")
	ok(land.level(index, "bob") == 0, "others stay outside")
	company.act(ann, "crew_invite", "bob")
	company.act(bob, "accept")
	ok(land.level(index, "bob") == 1, "a recruit may come in")
	company.act(ann, "crew_rank", "bob", 2)
	ok(land.level(index, "bob") == 2, "a member may decorate")
	company.act(bob, "crew_leave")
	ok(land.level(index, "bob") == 0, "who leaves the company loses the hall")
	var pieces: int = land.pieces_in(index).size()
	company.act(ann, "crew_leave")
	ok(str(data.crew).is_empty() and land.structures.has(index) and land.level(index, "ann") == 3 and land.pieces_in(index).size() == pieces, "when the company ends, the owner keeps the hall and everything in it")


## A house on an uncharted world: the world closes, opens somewhere else, and the house is there again.
func _uncharted() -> void:
	var wilds: Node = fleet.get("wilds")
	if wilds == null:
		print("No uncharted worlds in this build")
		return
	land.structures.clear()
	land.refresh()
	var sites: Array = Galaxy.SITES.keys().filter(func(id: String) -> bool: return str(Galaxy.SITES[id].kind) == "wild")
	for site: String in sites.slice(0, 4):
		ok(wilds.open(site), "%s opens" % site)
		ok(await _built(site), "%s is built" % site)
		_map(site)
		await _climb(site)
		var middle: Vector3 = Galaxy.SITES[site].at
		var found: Dictionary = land.find_spot("cabin", world.pad_position(site, 0))
		ok(not found.is_empty(), "%s has room for a cabin" % site)
		if found.is_empty():
			continue
		var ann := Actor.new(2, "wanda")
		world.add_child(ann)
		var index: int = land.raise("wanda", "Wanda", "cabin", found, 2)
		await physics_frame
		var data: Dictionary = land.structures[index]
		var room: Vector3 = land.origin(index)
		ok(land.at(data).distance_to(found.position) < 0.01 and Vector3(data.x, data.y, data.z).distance_to(found.position - middle) < 0.01, "%s: kept from the middle of the world" % site)
		ok(land.outside_of(index) != null and land.inside_of(index) != null, "%s: outside and rooms are there" % site)
		land.enter(ann, index)
		ok(land.index_at(ann.global_position) == index and land.site_for(ann.global_position) == site, "%s: somebody inside counts as being on that world" % site)
		var place: int = wilds.open_worlds.find_key(site)
		wilds._close(place)
		land._watch()
		await physics_frame
		ok(land.outside_of(index) == null and land.inside_of(index) != null and land.structures.has(index), "%s closed: the house is out of the way, its rooms stay" % site)
		ok(land.origin(index) == room and land.index_at(ann.global_position) == index, "%s closed: whoever is inside stays inside" % site)
		ok(str(land.order(2, index, "pack")).begins_with("Its world") and land.structures.has(index), "%s closed: nothing is packed" % site)
		var blob: Array = land.snapshots()
		land.restore(blob)
		data = land.structures[index]
		ok(str(data.site) == site and land.inside_of(index) != null, "%s closed: saved and loaded" % site)
		# Others take its place, so it opens somewhere else.
		var others: Array = sites.slice(-1)
		wilds.open(others[0])
		land.leave(ann, index)
		ok(await _built(site), "%s opens again for somebody who leaves the house" % site)
		for i in 90:
			await physics_frame
		ok(land.standing(data) and land.outside_of(index) != null, "%s: the house stands again" % site)
		ok(Galaxy.SITES[site].at != middle, "%s: in another place, %s" % [site, Galaxy.SITES[site].at])
		ok(land.at(data).distance_to(Galaxy.SITES[site].at + found.position - middle) < 0.3, "%s: on the same spot of the world" % site)
		ok(ann.global_position.distance_to(land.door_point(data)) < 0.5, "%s: and they are in front of their door" % site)
		# The ground has changed since, as a later build might do.
		data.y = float(data.y) + 9.0
		land._settle(site)
		ok(absf(land.at(data).y - found.position.y) < 0.6, "%s: a house in the air comes down to the ground" % site)
		land.structures.erase(index)
		land.refresh()
		ann.free()
		for one: int in wilds.open_worlds.keys():
			wilds._close(one)
		await physics_frame


func _built(site: String) -> bool:
	for i in 1200:
		var node: Node = world.sites.get(site)
		if node != null and node.built:
			return true
		await physics_frame
	return false


func _shop(ann: Actor, bob: Actor, economy: Node) -> void:
	var index := 3
	var data: Dictionary = land.structures[index]
	ann.global_position = land.inside_point(index)
	bob.global_position = land.inside_point(index)
	ann.inventory.setup(8, 10, "bag_ann")
	bob.inventory.setup(8, 10, "bag_bob")
	economy.set_credits(2, 0)
	economy.set_credits(3, 100)
	ann.inventory.add_or_stack(Items.catalog().make_instance("scrap_metal", 10))
	var uid: String = ann.inventory.items.keys()[0]
	land.order(3, index, "stock", uid, 1)
	ok(data.stock.is_empty(), "only the owner fills the counter")
	land.order(2, index, "stock", uid, 0)
	ok(data.stock.is_empty() and ann.inventory.count_def("scrap_metal") == 10, "a price has to make sense")
	land.order(2, index, "stock", uid, 7)
	ok(data.stock.size() == 1 and ann.inventory.count_def("scrap_metal") == 0, "goods go from the bag to the counter")
	var good := str(data.stock[0].id)
	land.order(3, index, "buy", good, 3)
	ok(bob.inventory.count_def("scrap_metal") == 3 and economy.credits_of(3) == 79 and int(data.till) == 21, "sold three")
	land.order(3, index, "buy", good, 99)
	ok(bob.inventory.count_def("scrap_metal") == 10 and int(data.till) == 70 and data.stock.is_empty(), "sold the rest, and no more than there was")
	land.order(3, index, "till")
	ok(economy.credits_of(3) == 30, "a customer cannot reach into the till")
	land.order(2, index, "till")
	ok(economy.credits_of(2) == 70 and int(data.till) == 0, "the owner empties the till")
