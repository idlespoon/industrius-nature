extends "res://tests/space_tour.gd"

## Two players and structures. tests/structure_duo.sh runs it: alpha builds, bravo visits and shops,
## and after a server restart alpha comes back. part_types shows every type, for pictures.

const Catalog = preload("res://game/structure_catalog.gd")


func shot(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await super.shot(label)


func land() -> Node:
	return fleet.structures


func order(kind: String, id := "", value := 0, index := -1) -> void:
	land().request_order.rpc_id(1, index, kind, id, value)
	await wait(0.4)


func mine_of(type: String) -> int:
	for index: int in land().structures:
		if land().structures[index].type == type and land().structures[index].owner == me.character_id:
			return index
	return -1


func press_key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await wait(0.1)


func panel(what: String) -> bool:
	return await until(func() -> bool: return view.land.visible and view.land.action == what, 4.0)


## Through the door of a structure the player stands in front of.
func go_in(index: int) -> void:
	use("Out_%d/Door" % index)
	note(await until(func() -> bool: return land().index_at(me.global_position) == index, 5.0), "went into %s" % land().structures[index].name)
	await wait(0.8)


func go_out(index: int) -> void:
	await _walk([land().origin(index) + Vector3(0, 0, -1.6)])
	use("In_%d/Exit" % index)
	note(await until(func() -> bool: return land().index_at(me.global_position) < 0, 5.0), "went out again")
	await wait(0.6)


func pictures(label: String, turns: Array) -> void:
	for i in turns.size():
		look(turns[i], -0.12)
		await wait(0.5)
		await shot("%s_%d" % [label, i])


func part_build() -> void:
	await with_view()
	await press_key(KEY_F10)
	note(await panel("structure_test"), "F10 opens the test menu, also aboard the ship")
	await shot("test_menu")
	await order("test_credits")
	view.land.close()
	# A cabin first, to get to the ground.
	await order("test_spawn", "cabin")
	note(await until(func() -> bool: return mine_of("cabin") >= 0 and me.global_position.y < 100.0, 6.0), "the test menu built a cabin and took me there")
	await wait(1.0)
	await pictures("cabin", [me.rotation.y, land().structures[mine_of("cabin")].yaw * PI / 180.0])
	# A house the normal way, with a deed.
	await order("test_deed", "house")
	view.land.close()
	note(await until(func() -> bool: return me.inventory.count_def("deed_house") == 1, 4.0), "the deed is in the bag")
	var found: Dictionary = land().find_spot("house", me.global_position)
	note(not found.is_empty(), "the client finds free ground too, %d m away" % found.position.distance_to(me.global_position))
	var spot: Vector3 = found.position
	# The real build mode, aimed at the same spot. There is none without a window.
	var build: Node = me.get_node_or_null("BuildMode")
	if build != null:
		build.toggle()
		build.select_category(Array(build.categories()).find("structures"))
		for i in build._ids().size():
			if build.current_id() != "structure_house":
				build.cycle(1)
		var way: Vector3 = spot - me.global_position
		look(atan2(-way.x, -way.z), -0.12)
		await wait(0.8)
		await shot("preview")
		note(build.active and build.current_id() == "structure_house" and build.last_position.distance_to(me.global_position) > 5.0, "build mode shows the house, fits here: %s, %s" % [build.last_valid, build.last_error])
		build.toggle()
	root.get_node("Construction").request_place.rpc_id(1, "structure_house", spot.x, spot.y, spot.z, float(found.yaw), "tour-house", 0)
	if not await until(func() -> bool: return mine_of("house") >= 0, 5.0):
		note(false, "placed a house")
		return
	note(me.inventory.count_def("deed_house") == 0 or await until(func() -> bool: return me.inventory.count_def("deed_house") == 0, 3.0), "placed a house, the deed is used up")
	# To the door with the test menu: a level 1 player who gets stuck on the way is eaten by wildlife.
	var index := mine_of("house")
	await _to_door(index)
	await go_in(index)
	await pictures("house_empty", [0.0, PI])
	# Free materials from here on; the deed above was a real one.
	if not me.dev_cheat: # it is a switch
		me.request_dev_cheat.rpc_id(1)
	var at: Vector3 = land().origin(index)
	var before: int = land().pieces_in(index).size()
	root.get_node("Construction").request_place.rpc_id(1, "sofa", at.x, at.y, at.z - 7.0, 0.0, "tour-sofa", 6)
	note(await until(func() -> bool: return land().pieces_in(index).size() == before + 1, 5.0), "placed a gilded sofa")
	root.get_node("Construction").request_place.rpc_id(1, "hab_dome", at.x, at.y, at.z - 12.0, 0.0, "tour-dome", 0)
	await wait(0.6)
	note(land().pieces_in(index).size() == before + 1, "a dome does not fit inside")
	await _walk([at + Vector3(1.4, 0, -2.0)])
	use("In_%d/Panel" % index)
	note(await panel("structure"), "the panel opened")
	await shot("panel_general")
	await order("name", "The Burrow", 0, index)
	await order("trim", "", 4, index)
	await order("deck", "", 7, index)
	await order("paint", "", 6, index)
	for tab: String in ["people", "paint", "trim"]:
		view.land.tab = tab
		view.land._refresh()
		await wait(0.2)
		await shot("panel_" + tab)
	view.land.close()
	var data: Dictionary = land().structures[index]
	note(data.name == "The Burrow" and int(data.trim) == 4 and int(data.deck) == 7 and int(data.paint) == 6, "named and painted: %s" % data.name)
	await pictures("house_done", [0.0, 0.7])
	await go_out(index)
	await _walk([land().door_point(land().structures[index])])
	# A shop with something on the counter.
	await order("test_spawn", "shop")
	note(await until(func() -> bool: return mine_of("shop") >= 0 and me.global_position.distance_to(land().door_point(land().structures[mine_of("shop")])) < 4.0, 6.0), "built a shop")
	var shop := mine_of("shop")
	await wait(0.6)
	await go_in(shop)
	await order("test_furnish")
	view.land.close()
	note(await until(func() -> bool: return land().pieces_in(shop).size() == Catalog.SAMPLES.shop.size(), 5.0), "the test menu furnished it")
	var uid := ""
	for id: String in me.inventory.items:
		if me.inventory.items[id].item.def_id == "ration_pack":
			uid = id
	note(not uid.is_empty(), "there is something to sell")
	await order("stock", uid, 5, shop)
	note(await panel("counter") and (view.land.state.stock as Array).size() == 1, "it is on the counter: %s" % view.land.state.said)
	await shot("counter_owner")
	view.land.tab = "add"
	view.land._refresh()
	await wait(0.2)
	await shot("counter_add")
	view.land.close()
	await order("open", "", 1, shop)
	view.land.close()
	await _walk([land().origin(shop) + Vector3(2.5, 0, -4.5)])
	await pictures("shop", [0.0, 0.8])
	note(await until(func() -> bool: return get_nodes_in_group("player").any(func(p: Node3D) -> bool: return p != me and land().index_at(p.global_position) == shop), 45.0), "bravo came into the shop")
	await shot("shop_visitor")
	# The sale reaches the till.
	await wait(4.0)
	await order("till", "", 0, shop)
	note(str(view.land.state.get("said", "")).begins_with("You took 10 credits"), "the till: %s" % view.land.state.get("said", ""))
	view.land.close()
	await wait(2.0)


## Bravo: cannot enter alpha's house, but the shop is open.
func part_visit() -> void:
	await with_view()
	var known := func(type: String) -> int:
		for index: int in land().structures:
			if land().structures[index].type == type and land().structures[index].owner != me.character_id:
				return index
		return -1
	note(await until(func() -> bool: return known.call("shop") >= 0 and bool(land().structures[known.call("shop")].open), 70.0), "alpha's open shop is known")
	var house: int = known.call("house")
	var shop: int = known.call("shop")
	note(house >= 0 and land().structures[house].name == "The Burrow", "alpha's house has its name")
	await _to_door(house)
	use("Out_%d/Door" % house)
	await wait(1.2)
	note(land().index_at(me.global_position) < 0, "alpha's house is locked")
	await _to_door(shop)
	await go_in(shop)
	use("In_%d/Counter" % shop)
	await _walk([land().origin(shop) + Vector3(0, 0, -5.6)])
	use("In_%d/Counter" % shop)
	note(await panel("counter"), "the counter opened")
	await shot("counter_guest")
	var had: int = me.inventory.count_def("ration_pack")
	var goods: Array = view.land.state.get("stock", [])
	note(goods.size() == 1, "goods are listed")
	if goods.size() == 1:
		await order("buy", str(int(goods[0].id)), 2, shop)
		note(await until(func() -> bool: return me.inventory.count_def("ration_pack") == had + 2, 4.0), "bought two: %s" % view.land.state.said)
	view.land.close()
	await wait(6.0)


## The test menu can take a player to any structure.
func _to_door(index: int) -> void:
	var door: Vector3 = land().door_point(land().structures[index])
	land().request_order.rpc_id(1, -1, "test_goto", str(index), 0)
	note(await until(func() -> bool: return me.global_position.distance_to(door) < 3.0, 5.0), "stands at the door of %s" % land().structures[index].name)
	await wait(0.6)


## A furnished house, the person who moves in, and what they say to the owner.
func part_tenant() -> void:
	await with_view()
	if not me.dev_cheat: # it is a switch
		me.request_dev_cheat.rpc_id(1)
	await order("test_spawn", "house")
	view.land.close()
	note(await until(func() -> bool: return mine_of("house") >= 0 and me.global_position.y < 100.0, 6.0), "built a house")
	var index := mine_of("house")
	await go_in(index)
	await order("test_tenant")
	note(str(view.land.state.said).contains("Missing"), "an empty house: %s" % view.land.state.said)
	await order("test_furnish")
	await until(func() -> bool: return land().pieces_in(index).size() == Catalog.SAMPLES.house.size(), 5.0)
	await order("test_tenant")
	view.land.close()
	var moved := await until(func() -> bool: return not (land().structures[index].tenant as Dictionary).is_empty(), 5.0)
	note(moved, "somebody moved in: %s" % land().structures[index].tenant)
	if not moved:
		return
	var body: Node3D = land().inside_of(index).get_node("Tenant")
	var began := body.position
	var far := 0.0
	for i in 60:
		await wait(0.5)
		far = maxf(far, body.position.distance_to(began))
	note(far > 1.0, "walks about, %.1f m" % far)
	await pictures("tenant", [0.0, 0.7])
	# Up to them, as they walk.
	note(await until(func() -> bool:
		var away := body.global_position - me.global_position
		away.y = 0
		look(atan2(-away.x, -away.z))
		if away.length() > 1.6:
			Input.action_press("move_forward")
			return false
		Input.action_release("move_forward")
		return true, 25.0), "walked up to them")
	Input.action_release("move_forward")
	use("In_%d/Tenant" % index)
	note(await until(func() -> bool: return view.land.visible and view.land.action == "tenant", 4.0), "they talk")
	note(not (view.land.state.get("home", {}).get("job", {}) as Dictionary).is_empty(), "and have a job: %s" % view.land.state.get("home", {}))
	await wait(0.4)
	await shot("tenant_talk")
	view.land.close()


## Walks straight to a point and says whether it got there in time.
func _stroll(goal: Vector3, seconds: float) -> bool:
	var there := await until(func() -> bool:
		var away := goal - me.global_position
		away.y = 0
		look(atan2(-away.x, -away.z))
		Input.action_press("move_forward")
		return away.length() < 0.6, seconds)
	Input.action_release("move_forward")
	return there


## Houses on the steepest ground around: one with a deep foundation, one dug into the hill. For pictures.
func part_slopes() -> void:
	await with_view()
	if not me.dev_cheat: # it is a switch
		me.request_dev_cheat.rpc_id(1)
	await order("test_spawn", "cabin")
	view.land.close()
	await until(func() -> bool: return mine_of("cabin") >= 0 and me.global_position.y < 100.0, 6.0)
	await wait(1.0)
	for want: String in ["drop", "buried"]:
		await _to_door(mine_of("cabin")) # look for both from the same place
		var best := {}
		var why := {}
		for x in range(-33, 34, 6):
			for z in range(-33, 34, 6):
				var top := me.global_position + Vector3(x, 60, z)
				var hit: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top, top - Vector3(0, 120, 0), 1))
				if hit.is_empty() or Vector2(x, z).length() > 33.0:
					continue
				for yaw: int in [0, 90, 180, 270]:
					var found: Dictionary = land().survey("house", hit.position, yaw)
					why[found.problem] = int(why.get(found.problem, 0)) + 1
					if str(found.problem).is_empty() and float(found[want]) > float(best.get(want, 0.0)):
						found.yaw = yaw
						best = found
		# The first house may take the only free spot near the pads.
		note(not best.is_empty() or want == "buried", "%s: %.1f m, from %s, %s" % [want, best.get(want, 0.0), me.global_position, why])
		if best.is_empty():
			continue
		var before: Array = land().structures.keys()
		var had := before.size()
		root.get_node("Construction").request_place.rpc_id(1, "structure_house", best.position.x, best.position.y, best.position.z, float(best.yaw), "slope-" + want, 0)
		note(await until(func() -> bool: return land().structures.size() == had + 1, 5.0), "placed it")
		var fresh: Array = land().structures.keys().filter(func(one: int) -> bool: return not before.has(one))
		if fresh.is_empty():
			continue
		var index: int = fresh[0]
		await order("test_goto", str(index))
		await wait(1.0)
		var data: Dictionary = land().structures[index]
		var turn := Basis(Vector3.UP, deg_to_rad(data.yaw))
		# In, out, away from the door on foot and back to it.
		await _to_door(index)
		await go_in(index)
		await go_out(index)
		var door: Vector3 = land().door_point(data)
		var ways := 0
		for out: Vector3 in [Vector3(0, 0, 5), Vector3(3.5, 0, 3.5), Vector3(-3.5, 0, 3.5), Vector3(5, 0, 0), Vector3(-5, 0, 0)]:
			ways += int(await _stroll(door + turn * out, 4.0) and await _stroll(door, 5.0))
		if float(data.steps) > 0.0:
			var foot := door + turn * Vector3(0, 0, float(data.steps) + 3.0)
			note(await _stroll(foot, 8.0), "walks down the stairs, %.1f m down" % (door.y - me.global_position.y))
			note(await _stroll(door, 8.0) and absf(me.global_position.y - door.y) < 0.6, "and up again to the door")
			ways += 1
		note(ways > 0, "the door can be reached on foot, %d of 5 ways" % ways)
		for side: Array in [[Vector3(4, 0, 11), 0.2], [Vector3(16, 0, 4), 1.4]]:
			await _stroll(door + turn * (side[0] as Vector3), 5.0)
			var way: Vector3 = land().at(data) - me.global_position
			look(atan2(-way.x, -way.z), -0.05)
			await wait(0.8)
			note(me.global_position.y > -20.0 and me.global_position.y < 200.0, "still on the ground")
			await shot("slope_%s_%d" % [want, int(side[1])])


## A company hall for two. Needs a build with companies.
func part_captain() -> void:
	await with_view()
	await order("test_credits")
	await order("test_spawn", "hall")
	view.land.close()
	note(await until(func() -> bool: return mine_of("hall") >= 0, 6.0), "built a hall")
	var hall := mine_of("hall")
	await wait(0.8)
	await go_in(hall)
	var company: Node = root.get_node("Journal").company
	company.request.rpc_id(1, "crew_new", "Test Works", 0)
	note(await until(func() -> bool: return not (company.view.get("crew", {}) as Dictionary).is_empty(), 5.0), "founded a company")
	await order("crew", "", 1, hall)
	view.land.close()
	note(not str(land().structures[hall].crew).is_empty(), "lent the hall to it")
	var other := func() -> Node3D:
		for player: Node3D in get_nodes_in_group("player"):
			if player != me:
				return player
		return null
	note(await until(func() -> bool: return other.call() != null, 30.0), "bravo is in the game")
	await wait(8.0) # bravo tries the closed door first
	company.request.rpc_id(1, "crew_invite", "bravo", 0)
	note(await until(func() -> bool: return other.call() != null and land().index_at(other.call().global_position) == hall, 40.0), "bravo came in")
	company.request.rpc_id(1, "crew_rank", "bravo", 2)
	note(await until(func() -> bool: return land().pieces_in(hall).size() == 1, 20.0), "bravo put a stool down")
	await pictures("hall_company", [0.0])
	await wait(2.0)


func part_member() -> void:
	await with_view()
	note(await until(func() -> bool: return land().structures.values().any(func(d: Dictionary) -> bool: return d.type == "hall" and not str(d.crew).is_empty()), 60.0), "alpha's company hall is known")
	var hall: int = land().structures.keys()[0]
	await _to_door(hall)
	use("Out_%d/Door" % hall)
	await wait(1.0)
	note(land().index_at(me.global_position) < 0, "closed to somebody without a company")
	var company: Node = root.get_node("Journal").company
	note(await until(func() -> bool:
		company.request.rpc_id(1, "accept", "", 0)
		OS.delay_msec(200)
		return not (company.view.get("crew", {}) as Dictionary).is_empty(), 30.0), "joined the company")
	await go_in(hall)
	if not me.dev_cheat: # it is a switch
		me.request_dev_cheat.rpc_id(1)
	var at: Vector3 = land().origin(hall)
	note(await until(func() -> bool: return land().level(hall, me.character_id) == 2, 15.0), "a member may decorate")
	root.get_node("Construction").request_place.rpc_id(1, "stool", at.x, at.y, at.z - 9.0, 0.0, "member-stool", 0)
	note(await until(func() -> bool: return land().pieces_in(hall).size() == 1, 5.0), "placed a stool in the hall")
	await wait(3.0)


## After the restart.
func part_back() -> void:
	note(land().structures.size() == 3, "all three structures are saved, %d" % land().structures.size())
	var index := mine_of("house")
	if index < 0:
		note(false, "the house is back")
		return
	var data: Dictionary = land().structures[index]
	note(data.name == "The Burrow" and int(data.trim) == 4 and int(data.paint) == 6, "with its name and finishes")
	note(land().pieces_in(index).size() == 1 and land().pieces_in(mine_of("shop")).size() == Catalog.SAMPLES.shop.size(), "with its furniture")
	note(land().index_at(me.global_position) == mine_of("shop"), "back in the shop where I left")
	await pictures("back", [0.0])


## One of every type, furnished, inside and out.
func part_types() -> void:
	await with_view()
	for type: String in ["house", "manor", "shop", "workshop", "hall"]:
		await order("test_spawn", type)
		if not await until(func() -> bool: return mine_of(type) >= 0 and me.global_position.y < 100.0, 30.0):
			note(false, "built a " + type)
			continue
		var index := mine_of(type)
		var data: Dictionary = land().structures[index]
		await wait(1.0)
		var away: Vector3 = land().door_point(data) + Vector3(5, 0, 11).rotated(Vector3.UP, deg_to_rad(data.yaw))
		await _walk([away])
		look(deg_to_rad(data.yaw) + 0.25, -0.05)
		await wait(0.8)
		await shot("type_%s_out" % type)
		await _walk([land().door_point(data)])
		await go_in(index)
		await order("test_furnish")
		view.land.close()
		note(await until(func() -> bool: return land().pieces_in(index).size() == Catalog.SAMPLES[type].size(), 25.0), "%s furnished" % type)
		await wait(1.0)
		await pictures("type_%s_in" % type, [0.0, 0.6, -0.6])
		await go_out(index)


## Every type in the real world: how long the picture stands still when the first one goes up, and pictures of
## the fronts from a free camera by day and at night. HOLD=20 waits that long first, for reading the models ahead.
func part_fronts() -> void:
	await with_view()
	var sky: Node = root.get_node("DevConsole").sky
	sky._turn_to(10.5, "")
	await order("test_spawn", "generator") # to get to the ground
	note(await until(func() -> bool: return mine_of("generator") >= 0 and me.global_position.y < 100.0, 30.0), "on the ground")
	view.land.close()
	await wait(maxf(3.0, float(OS.get_environment("HOLD"))))
	print("at models read ahead: ", load("res://scenes/structures/models_ahead.gd").ready())
	print("at %s" % await _longest(func() -> bool: return false, 3.0, "without building"))
	var cam := Camera3D.new()
	cam.fov = 60
	root.add_child(cam)
	for type: String in Catalog.ORDER:
		land().request_order.rpc_id(1, -1, "test_spawn", type, 0)
		print("at %s" % await _longest(func() -> bool: return mine_of(type) >= 0 and land().outside_of(mine_of(type)) != null, 30.0, "first " + type))
		view.land.close()
		if mine_of(type) < 0:
			note(false, "built a " + type)
			continue
		var data: Dictionary = land().structures[mine_of(type)]
		var pose := Transform3D(Basis(Vector3.UP, deg_to_rad(data.yaw)), land().at(data))
		var half: Vector2 = Catalog.half(type)
		await wait(1.0)
		note(land()._drawn.drawn_in(pose.basis, half, pose.origin) == 0, "no tree drawn inside the %s" % type)
		var views := {"front": [Vector3(half.x * 0.8, 2.6, half.y + half.x + 7.0), Vector3(0, 2.4, 0)], "back": [Vector3(-half.x - 5.0, 5.0, -half.y - 8.0), Vector3(0, 2.0, 0)], "close": [Vector3(-2.2, 1.7, half.y + 4.5), Vector3(0.8, 1.9, half.y - 1.0)],
			"side": [Vector3(-half.x - 9.0, 4.0, half.y + 5.0), Vector3(0, 2.0, 0)], "high": [Vector3(half.x + 7.0, 11.0, half.y + 11.0), Vector3(0, 2.0, 0)]}
		cam.make_current()
		var layers := root.find_children("*", "CanvasLayer", true, false).filter(func(layer: CanvasLayer) -> bool: return layer.visible)
		for layer: CanvasLayer in layers:
			layer.visible = false
		for hour: float in [10.5, 23.0]:
			sky._turn_to(hour, "")
			await wait(1.4)
			print("at hour %.1f: %.2f dark" % [hour, land()._darkness()])
			for layer: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):
				layer.visible = false
			for name: String in views:
				if hour > 20.0 and name == "high":
					continue
				var from: Vector3 = pose * (views[name][0] as Vector3)
				var hit: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3(0, 30, 0), from - Vector3(0, 30, 0), 1))
				if not hit.is_empty():
					from.y = maxf(from.y, hit.position.y + 1.6)
				cam.look_at_from_position(from, pose * (views[name][1] as Vector3))
				await wait(0.5)
				await shot("front_%s_%s_%s" % [type, name, "day" if hour < 20.0 else "night"])
		sky._turn_to(10.5, "")
		for layer: CanvasLayer in layers:
			layer.visible = true
	sky._turn_to(-1.0, "")
	note(not land()._drawn._gone.is_empty(), "%d trees made room" % land()._drawn._gone.size())
	# All of them together, from above their middle.
	var middle := Vector3.ZERO
	for type: String in Catalog.ORDER:
		middle += land().at(land().structures[mine_of(type)]) / Catalog.ORDER.size()
	for hour: float in [10.5, 23.0]:
		sky._turn_to(hour, "")
		await wait(1.4)
		for i in 4:
			cam.look_at_from_position(middle + Vector3(55, 26, 0).rotated(Vector3.UP, i * PI * 0.5), middle)
			await wait(0.6)
			await shot("town_%d_%s" % [i, "day" if hour < 20.0 else "night"])
	sky._turn_to(-1.0, "")
	# Packed up, as far as this player can tell: every tree is drawn again as it was.
	var drawn: RefCounted = land()._drawn
	var kept: Dictionary = land().structures.duplicate()
	land().structures.clear()
	land()._tidy()
	note(drawn._gone.is_empty() and drawn._trees.all(func(row: Array) -> bool: return row[1].get_instance_transform(row[2]).is_equal_approx(row[3])), "all %d trees are back" % drawn._trees.size())
	land().structures.merge(kept)
	land()._tidy()
	cam.queue_free()
	await wait(0.3)


## Two players: this one only watches with a window while the other one builds, see part_builder.
func part_watch() -> void:
	await with_view()
	await order("test_spawn", "generator") # to get to the ground
	note(await until(func() -> bool: return mine_of("generator") >= 0 and me.global_position.y < 100.0, 30.0), "on the ground")
	view.land.close()
	note(await until(func() -> bool: return load("res://scenes/structures/models_ahead.gd").ready(), 40.0), "models read ahead")
	var cam := Camera3D.new()
	cam.fov = 60
	root.add_child(cam)
	for type: String in ["cabin", "shop", "hall"]:
		var seen := func() -> int:
			for index: int in land().structures:
				if land().structures[index].type == type and land().structures[index].owner != me.character_id and land().outside_of(index) != null:
					return index
			return -1
		print("at %s" % await _longest(func() -> bool: return seen.call() >= 0, 60.0, "a %s of somebody else" % type))
		var index: int = seen.call()
		note(index >= 0, "saw the other player's %s" % type)
		if index < 0:
			continue
		var data: Dictionary = land().structures[index]
		var pose := Transform3D(Basis(Vector3.UP, deg_to_rad(data.yaw)), land().at(data))
		note(land()._drawn.drawn_in(pose.basis, Catalog.half(type), pose.origin) == 0, "no tree drawn inside it")
		# Not from within the building across the way.
		var eye := pose * Vector3(1.0, 2.6, Catalog.half(type).y + 0.8)
		var from := pose * Vector3(6, 3.4, Catalog.half(type).y + 11.0)
		var hit: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, from, 1))
		cam.look_at_from_position(from if hit.is_empty() else eye.lerp(hit.position, 0.9), pose * Vector3(0, 2.2, 0))
		cam.make_current()
		await wait(0.8)
		await shot("other_%s" % type)
	note(await until(func() -> bool: return not land().structures.values().any(func(d: Dictionary) -> bool: return d.owner != me.character_id), 60.0), "the other player packed everything up")
	await wait(0.5)
	note(land()._drawn._gone.size() == 0 or mine_of("generator") >= 0, "%d trees still away for my generator" % land()._drawn._gone.size())
	await shot("other_gone")
	cam.queue_free()


func part_builder() -> void:
	await with_view()
	note(await until(func() -> bool: return land().structures.values().any(func(d: Dictionary) -> bool: return d.type == "generator"), 90.0), "the other player is here")
	await wait(30.0) # until that one has read the models
	for type: String in ["cabin", "shop", "hall"]:
		await order("test_spawn", type)
		note(await until(func() -> bool: return mine_of(type) >= 0, 20.0), "built a " + type)
		await wait(9.0)
	for type: String in ["cabin", "shop", "hall"]:
		var index := mine_of(type)
		await _to_door(index)
		await go_in(index) # only somebody inside can pack up
		await order("pack", "", 0, index)
		if land().structures.has(index): # it asks again
			await order("pack", "", 1, index)
		note(await until(func() -> bool: return mine_of(type) < 0, 5.0), "packed up the " + type)
	await wait(4.0)


## The new look where it is seen from up close: in build mode, through windows from both sides, in back-to-back
## frames, in the rooms of a workshop, on steep ground, and a settlement by day and at night.
func part_details() -> void:
	await with_view()
	var sky: Node = root.get_node("DevConsole").sky
	sky._turn_to(10.5, "")
	await order("test_spawn", "generator")
	note(await until(func() -> bool: return mine_of("generator") >= 0 and me.global_position.y < 100.0, 30.0), "on the ground")
	view.land.close()
	note(await until(func() -> bool: return load("res://scenes/structures/models_ahead.gd").ready(), 40.0), "models read ahead")
	var build: Node = me.get_node_or_null("BuildMode")
	for type: String in Catalog.ORDER:
		await order("test_deed", type)
		view.land.close()
		var found: Dictionary = land().find_spot(type, me.global_position)
		if build == null or found.is_empty():
			note(false, "no preview of a " + type)
			continue
		build.toggle()
		build.select_category(Array(build.categories()).find("structures"))
		for i in build._ids().size():
			if build.current_id() != "structure_" + type:
				build.cycle(1)
		var way: Vector3 = found.position - me.global_position
		look(atan2(-way.x, -way.z), -0.12)
		await wait(0.8)
		note(build.current_id() == "structure_" + type, "preview of a %s, fits here: %s" % [type, build.last_valid])
		await shot("preview_" + type)
		build.toggle()
		await wait(0.2)
	var own := root.get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	cam.fov = 60
	root.add_child(cam)
	for type: String in ["cabin", "manor", "shop", "hall"]:
		await order("test_spawn", type)
		view.land.close()
		if not await until(func() -> bool: return mine_of(type) >= 0 and land().outside_of(mine_of(type)) != null, 20.0):
			note(false, "built a " + type)
			continue
		await wait(1.0)
		var data: Dictionary = land().structures[mine_of(type)]
		var pose := Transform3D(Basis(Vector3.UP, deg_to_rad(data.yaw)), land().at(data))
		var half: Vector2 = Catalog.half(type)
		var pane: float = Catalog.spec(type).outer.x * 2.0 - 2.0 # the middle of the last window
		cam.make_current()
		for hour: float in [10.5, 23.0]:
			sky._turn_to(hour, "")
			await wait(1.4)
			var time := "day" if hour < 20.0 else "night"
			for i in 3: # past one window
				cam.look_at_from_position(pose * Vector3(pane + [-2.6, 0.0, 2.6][i], 1.9, half.y + 2.4), pose * Vector3(pane, 2.1, half.y - 1.0))
				await wait(0.4)
				await shot("window_%s_%s_%d" % [type, time, i])
			cam.look_at_from_position(pose * Vector3(0.6, 1.7, half.y + 4.2), pose * Vector3(0, 3.0, half.y))
			await wait(0.4)
			await shot("name_%s_%s" % [type, time])
			cam.look_at_from_position(_above(pose * Vector3(-half.x - 9.0, 0.5, half.y + 9.0)), pose * Vector3(0, 0.0, 0))
			await wait(0.4)
			await shot("foot_%s_%s" % [type, time])
			cam.look_at_from_position(_above(pose * Vector3(half.x + 9.0, 0.5, -half.y - 9.0)), pose * Vector3(0, 0.0, 0))
			await wait(0.4)
			await shot("foot_back_%s_%s" % [type, time])
			await _flicker(cam, pose, half, "%s_%s" % [type, time])
	sky._turn_to(-1.0, "")
	own.make_current()
	await order("test_spawn", "workshop")
	view.land.close()
	if note_ok(await until(func() -> bool: return mine_of("workshop") >= 0, 20.0), "built a workshop"):
		await _to_door(mine_of("workshop"))
		print("at %s" % await _longest(func() -> bool: return false, 1.0, "before the workshop door"))
		use("Out_%d/Door" % mine_of("workshop"))
		print("at %s" % await _longest(func() -> bool: return land().index_at(me.global_position) == mine_of("workshop"), 6.0, "going into the workshop"))
		await pictures("workshop_room", [0.0, PI * 0.5, PI, -PI * 0.5])
	await order("test_spawn", "settlement")
	view.land.close()
	if note_ok(await until(func() -> bool: return mine_of("settlement") >= 0, 20.0), "founded a settlement"):
		await wait(1.0)
		var town: Dictionary = land().structures[mine_of("settlement")]
		var square := Transform3D(Basis(Vector3.UP, deg_to_rad(town.yaw)), land().at(town))
		cam.make_current()
		for hour: float in [10.5, 23.0]:
			sky._turn_to(hour, "")
			await wait(1.4)
			for i in 2:
				cam.look_at_from_position(square * [Vector3(7, 3.0, 14), Vector3(-11, 7.0, 13)][i], square * Vector3(0, 1.5, 0))
				await wait(0.5)
				await shot("settlement_%s_%d" % ["day" if hour < 20.0 else "night", i])
		sky._turn_to(-1.0, "")
	cam.queue_free()


## At a walker's eyes, wherever the ground is.
func _above(at: Vector3) -> Vector3:
	var hit: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 40, 0), at - Vector3(0, 40, 0), 1))
	return at if hit.is_empty() else hit.position + Vector3(0, 1.8, 0)


## The rooms of every type, corners in view.
func part_rooms() -> void:
	await with_view()
	await order("test_spawn", "generator")
	view.land.close()
	if not OS.has_environment("AT_ONCE"):
		note(await until(func() -> bool: return load("res://scenes/structures/models_ahead.gd").ready(), 60.0), "rooms prepared ahead")
	for type: String in Catalog.ORDER:
		await order("test_spawn", type)
		view.land.close()
		if note_ok(await until(func() -> bool: return mine_of(type) >= 0 and me.global_position.y < 100.0, 30.0), "built a " + type):
			await wait(1.0)
			await _to_door(mine_of(type))
			use("Out_%d/Door" % mine_of(type))
			print("at %s" % await _longest(func() -> bool: return land().index_at(me.global_position) == mine_of(type) and Engine.get_process_frames() % 90 == 0, 6.0, "going into the " + type))
			await pictures("room_" + type, [0.6, PI + 0.6])
			await go_out(mine_of(type))
	await order("test_spawn", "settlement")
	view.land.close()
	await wait(2.0)
	for worn: Node in root.find_children("Worn*", "MeshInstance3D", true, false):
		print("at worn ground %s made %s" % [worn.global_position, worn.mesh != null])
	await pictures("square", [0.0, PI])


func note_ok(good: bool, text: String) -> bool:
	note(good, text)
	return good


## Moves the eye by two centimetres a frame past a front and counts points that jump away and straight back, which
## is what flickering faces do. The picture shows them in red.
func _flicker(cam: Camera3D, pose: Transform3D, half: Vector2, label: String) -> void:
	var frames: Array[Image] = []
	for i in 14:
		cam.look_at_from_position(pose * Vector3(-4.0 + i * 0.02, 2.4, half.y + 9.0), pose * Vector3(-0.5 + i * 0.02, 2.6, half.y - 1.0))
		await process_frame
		await RenderingServer.frame_post_draw
		if i >= 8: # the first ones settle
			var image := root.get_texture().get_image()
			image.convert(Image.FORMAT_L8)
			frames.append(image)
	var size := frames[0].get_size()
	var shown := root.get_texture().get_image()
	shown.convert(Image.FORMAT_RGB8)
	var bytes := frames.map(func(image: Image) -> PackedByteArray: return image.get_data())
	var jumps := 0
	for at in range(0, size.x * size.y, 3):
		for i in frames.size() - 2:
			var a: int = bytes[i][at]
			var b: int = bytes[i + 1][at]
			var c: int = bytes[i + 2][at]
			if absi(a - b) > 40 and absi(c - b) > 40 and absi(a - c) < 14:
				jumps += 1
				shown.set_pixel(at % size.x, at / size.x, Color.RED)
				break
	shown.save_png(OS.get_environment("TOUR_OUT").path_join("flicker_%s.png" % label))
	print("at %s: %d of %d points jump" % [label, jumps, size.x * size.y / 3])


## The longest frame until something is there and for 1.5 seconds more.
func _longest(done: Callable, seconds: float, what: String) -> String:
	var worst := 0
	var all := 0
	var frames := 0
	var ends := Time.get_ticks_msec() + int(seconds * 1000)
	var there := false
	while Time.get_ticks_msec() < ends:
		var from := Time.get_ticks_usec()
		await process_frame
		var took := Time.get_ticks_usec() - from
		worst = maxi(worst, took)
		all += took
		frames += 1
		if not there and done.call():
			there = true
			ends = Time.get_ticks_msec() + 1500
	return "%s: longest frame %.0f ms, usual %.0f ms" % [what, worst / 1000.0, all / 1000.0 / maxi(1, frames)]


## The signs at the first two landing pads, from both sides.
func part_signs() -> void:
	await with_view()
	await order("test_spawn", "cabin") # to get to the ground
	note(await until(func() -> bool: return mine_of("cabin") >= 0 and me.global_position.y < 100.0, 30.0), "on the ground")
	view.land.close()
	var galaxy: Node3D = land().fleet.world
	var way: float = galaxy._hatch_side("industria")
	var cam := Camera3D.new()
	root.add_child(cam)
	var places := {"trade": galaxy.pad_position("industria", 0) + Vector3(-6.4, 0, 5.6 * way), "homes": galaxy.residence_door("industria"), "office": land().office_point(galaxy, "industria")}
	for what: String in places:
		for side: float in [1.0, -1.0]:
			cam.look_at_from_position(places[what] + Vector3(2.5 * side, 2.2, 7.0 * side), places[what] + Vector3(0, 1.4, 0))
			cam.make_current()
			await wait(0.8)
			await shot("sign_%s_%s" % [what, "front" if side > 0.0 else "back"])
	note(galaxy.find_children("Sign", "Node3D", true, false).size() >= 2, "signs stand at the terminals")
	cam.queue_free()
	await wait(0.3)


## Presses a button in the open panel by its words, as a player does.
func _press(text: String, in_row := "") -> bool:
	for button: Button in view.land.find_children("*", "Button", true, false):
		if button.text == text and not button.disabled and (in_row.is_empty() or button.get_parent().find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.text.begins_with(in_row))):
			button.pressed.emit()
			await wait(0.7)
			return true
	return false


## Waits for the panel to say something, and tells what it says instead.
func _shows(text: String) -> bool:
	var good := await until(func() -> bool: return _words().contains(text), 6.0)
	if not good:
		print("at panel saying ", _words().replace("\n", " / ").left(400))
	return good


func _words() -> String:
	return "\n".join(view.land.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text))


func _look_at(type: String) -> void:
	await _to_door(mine_of(type))
	use("Out_%d/Door" % mine_of(type))
	note(await panel("works"), "the panel of the %s opens" % type)


## The four machines, run through their panels.
func part_works() -> void:
	await with_view()
	for type: String in Catalog.WORKS:
		await order("test_spawn", type)
		note(await until(func() -> bool: return mine_of(type) >= 0 and me.global_position.y < 100.0, 8.0), "built a " + type)
		view.land.close()
		await wait(1.0)
	var middle: Vector3 = land().at(land().structures[mine_of("generator")])
	for type: String in Catalog.WORKS:
		var data: Dictionary = land().structures[mine_of(type)]
		print("at %s %d m from the generator, says %s" % [type, middle.distance_to(land().at(data)), land().works.says(type, land().at(data))])
	await _look_at("mine")
	note(_words().contains("No power"), "a mine without fuel says so")
	await shot("panel_mine")
	view.land.close()
	await _look_at("generator")
	note(not await _press("Fill the tank"), "no fuel without wood")
	view.land.close()
	await order("test_works")
	view.land.close()
	await _look_at("mine")
	note(_words().contains("Running") and _words().contains("Ready: "), "it runs now")
	note(await _press("Take it"), "takes what is ready")
	var ore: String = land().works.ground("mine", land().at(land().structures[mine_of("mine")])).ore
	note(me.inventory.count_def(ore) > 0, "%d %s in the bag" % [me.inventory.count_def(ore), ore])
	view.land.close()
	await _look_at("well")
	note(await _press("Take it") and me.inventory.count_def("water") > 0, "%d water in the bag" % me.inventory.count_def("water"))
	view.land.close()
	await _look_at("factory")
	note(await _press("10", "Wood Plank"), "orders ten times planks")
	note(_words().contains("Making Wood Plank, 10 to go"), "the order stands")
	await shot("panel_factory")
	view.land.close()
	for type: String in Catalog.WORKS:
		await _to_door(mine_of(type))
		var data: Dictionary = land().structures[mine_of(type)]
		await _stroll(land().door_point(data) + Vector3(3.0, 0, 7.0).rotated(Vector3.UP, deg_to_rad(data.yaw)), 4.0) # as far as it goes
		look(deg_to_rad(data.yaw) + 0.3, 0.02)
		await wait(0.8)
		await shot("work_" + type)
	var outside: Node = land().outside_of(mine_of("generator"))
	note(land().works.seen.has(mine_of("generator")), "signs reach the player: %s" % land().works.seen)
	note(outside != null and outside.running, "and the generator turns")
	await wait(6.0)


func part_works_back() -> void:
	await with_view()
	for type: String in Catalog.WORKS:
		note(mine_of(type) >= 0 and land().outside_of(mine_of(type)) != null, "the %s is back" % type)
	await _look_at("factory")
	note(_words().contains("Making Wood Plank, 10 to go"), "the order still stands")
	view.land.close()
	await _look_at("generator")
	note(_words().contains("Fuel for 4"), "the fuel is still there")
	view.land.close()


## A settlement from its marker to people at work, through its panels.
func part_town() -> void:
	await with_view()
	await order("test_credits")
	await order("test_spawn", "settlement")
	note(await until(func() -> bool: return mine_of("settlement") >= 0 and me.global_position.y < 100.0, 8.0), "founded a settlement")
	view.land.close()
	await wait(1.5)
	await shot("town_square")
	await _at_town("Door", "town")
	await _press("Rules and name")
	for field: LineEdit in view.land.find_children("*", "LineEdit", true, false):
		if field.max_length == 32:
			field.text = "Amber Rest"
	note(await _press("Change") and land().structures[mine_of("settlement")].name == "Amber Rest", "it is called Amber Rest")
	await shot("panel_town_rules")
	await _press("Settlement")
	for box: SpinBox in view.land.find_children("*", "SpinBox", true, false):
		box.value = 2000
	note(await _press("Put in") and await _shows("Chest: 2000 credits"), "2000 credits in the chest")
	await shot("panel_town")
	await _press("People at work")
	for i in 4:
		await _press("Hire")
	note(await _shows("Paid for 24 more hours"), "people work here")
	await shot("panel_town_staff")
	view.land.close()
	note(land().structures[mine_of("settlement")].town.staff.size() == 4, "all four of them")
	note(land().owns_on(str(land().structures[mine_of("settlement")].site)) and land().settlements(str(land().structures[mine_of("settlement")].site)).size() == 1, "maps know it")
	if not me.dev_cheat: # it is a switch
		me.request_dev_cheat.rpc_id(1)
	await _at_town("Stall", "stall")
	await _press("Put up for sale")
	note(await _press("Sell"), "something is on the stall")
	await _press("For sale")
	note(await _shows("credits each, from"), "and can be seen there")
	await shot("panel_stall")
	view.land.close()
	await _at_town("Bank", "")
	note(await until(func() -> bool: return me._bank_open, 4.0), "the banker opens my storage")
	await shot("panel_bank")
	if me.get("_ui") != null and me._ui.has_method("close_all"):
		me._ui.close_all()
	await _to_door(mine_of("settlement"))
	var data: Dictionary = land().structures[mine_of("settlement")]
	var turn := Basis(Vector3.UP, deg_to_rad(data.yaw))
	await _stroll(land().at(data) + turn * Vector3(5.0, 0, 13.0), 4.0)
	look(deg_to_rad(data.yaw) + 0.35, 0.08)
	await wait(2.0)
	for i in 4:
		await shot("town_people_%d" % i)
		await wait(0.3)


func part_town_back() -> void:
	await with_view()
	var index := mine_of("settlement")
	note(index >= 0 and land().structures[index].name == "Amber Rest" and land().structures[index].town.staff.size() == 4, "Amber Rest is back with everybody who works there")
	await _at_town("Door", "town")
	note(await _shows("Chest: 1620 credits"), "the chest is as it was")
	await order("test_towns")
	view.land.close()
	await _at_town("Door", "town")
	note(await _shows("Chest: 1240 credits"), "a day later everybody is paid")
	view.land.close()


## Walks up to a counter or the marker and uses it.
func _at_town(part: String, what: String) -> void:
	var index := mine_of("settlement")
	var data: Dictionary = land().structures[index]
	await _to_door(index)
	var spot: Vector3 = land().at(data) + Basis(Vector3.UP, deg_to_rad(data.yaw)) * Vector3({"Door": 0.0, "Stall": -1.2, "Bank": 1.2}[part], 0, 0.4)
	await _stroll(spot, 4.0)
	use("Out_%d/%s" % [index, part])
	if not what.is_empty():
		note(await panel(what), "the panel at the %s opens" % part)


## Without a window the world makes no panels, so the tour adds the real ones itself.
func with_view() -> void:
	if view == null or view.get("land") == null:
		view = load("res://scenes/space/space_view.gd").new()
		view.name = "SpaceView"
		current_scene._view = view
		current_scene.add_child(view)
		view.setup(current_scene)
		await wait(0.5)
