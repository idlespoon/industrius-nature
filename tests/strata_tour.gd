extends "res://tests/structure_tour.gd"

## The whole way from a scan to a finished product with two players and a restart. Run it with tests/strata_duo.sh.
## Alpha scans, samples, builds over the deposit and runs a refinery; bravo stands beside it and may not touch it.

const Strata = preload("res://game/strata.gd")
const Variety = preload("res://items/variety.gd")
const Galaxy = preload("res://game/galaxy.gd")

var scans := []
var samples := []


func journal() -> Node:
	return root.get_node("Journal")


func listen() -> void:
	journal().prospecting.scanned.connect(func(result: Dictionary) -> void: scans.append(result))
	journal().prospecting.sampled.connect(func(result: Dictionary) -> void: samples.append(result))


func skill() -> int:
	return int((journal().mine.get("mastery", {}) as Dictionary).get("prospecting", 0))


func site() -> String:
	return Galaxy.site_at(me.global_position)


## To a point of this world, on the ground.
func go(flat: Vector2) -> void:
	var middle: Vector3 = Galaxy.SITES[site()].at
	var from := middle + Vector3(flat.x, 250.0, flat.y)
	var hit := me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 500, 0), 1))
	var to: Vector3 = hit.position if not hit.is_empty() else middle + Vector3(flat.x, 2.0, flat.y)
	root.get_node("DevConsole").send("tp %.1f %.1f %.1f" % [to.x, to.y + 0.3, to.z])
	note(await until(func() -> bool: return Vector2(me.global_position.x - to.x, me.global_position.z - to.z).length() < 2.0, 6.0), "stands at %s, wants %s" % [me.global_position.snappedf(0.1), to.snappedf(0.1)])
	await wait(1.2)


func scan(material: String) -> Dictionary:
	await wait(3.0)
	var had := scans.size()
	journal().prospecting.request_scan.rpc_id(1, material)
	if not await until(func() -> bool: return scans.size() > had, 5.0):
		note(false, "an answer to a scan for " + material)
		return {}
	return scans[-1]


func admin() -> void:
	var salt := PackedByteArray()
	salt.resize(16)
	var key := PackedByteArray()
	key.resize(32)
	root.get_node("DevConsole").choose_password.rpc_id(1, salt, key)
	await wait(0.5)
	root.get_node("DevConsole").send("level 10")
	root.get_node("DevConsole").send("fabrication 6")
	await wait(0.8)


## Puts a machine right over a point with a deed from the bag, as a player does in build mode.
func place_over(type: String, flat: Vector2) -> void:
	var middle: Vector3 = Galaxy.SITES[site()].at
	if bag("deed_" + type) == 0:
		await order("test_deed", type)
		view.land.close()
	note(await until(func() -> bool: return bag("deed_" + type) == 1, 4.0), "a deed for a %s" % type)
	for ring in 6:
		for i in maxi(1, ring * 6):
			var at := flat + Vector2.from_angle(i * TAU / maxi(1, ring * 6)) * ring * 2.0
			var from := middle + Vector3(at.x, 250.0, at.y)
			var hit := me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 500, 0), 1))
			for yaw: int in [0, 90, 180, 270]:
				if hit.is_empty() or not str(land().survey(type, hit.position, yaw).problem).is_empty():
					continue
				root.get_node("Construction").request_place.rpc_id(1, "structure_" + type, hit.position.x, hit.position.y, hit.position.z, float(yaw), "tour-" + type, 0)
				note(await until(func() -> bool: return mine_of(type) >= 0, 5.0), "placed a %s %d m from the middle: %s" % [type, ring * 2, land().works.says(type, hit.position)])
				await wait(0.5)
				return
	note(false, "there is room for a %s over the deposit" % type)


func bag(plain: String) -> int:
	return me.inventory.count_def(plain)


func part_dig() -> void:
	await with_view()
	listen()
	await admin()
	# Out of the ship and onto open ground.
	await order("test_spawn", "well")
	view.land.close()
	note(await until(func() -> bool: return mine_of("well") >= 0 and me.global_position.y < 100.0, 8.0), "outside on %s" % site())
	var oil := Strata.OIL
	var before := skill()
	var found := await scan(oil)
	if found.is_empty():
		return
	note(found.cells.size() == 625 and str(found.site) == site() and skill() > before, "a scan came back, best %.2f, skill %d" % [found.best, skill()])
	# Follow it: the richest deposit of this world.
	var spots := Strata.deposits(site(), oil).duplicate()
	spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.power > b.power)
	await go(spots[0].at)
	found = await scan(oil)
	var peak: Vector2 = found.peak
	note(float(found.best) >= float(spots[0].power) - 0.02 and peak.length() < 6.0, "above the deposit the scan is brightest underfoot: %.2f at %s" % [found.best, peak])
	note(is_equal_approx(Strata.density(site(), oil, me.global_position - Galaxy.SITES[site()].at + Vector3(peak.x, 0, peak.y)), float(found.best)) or absf(Strata.density(site(), oil, me.global_position - Galaxy.SITES[site()].at) - float(found.best)) < 0.05, "this computer reads the same ground as the server")
	journal().prospecting.request_sample.rpc_id(1, oil)
	note(await until(func() -> bool: return samples.any(func(one: Dictionary) -> bool: return one.has("got")), 12.0), "the drill finished: %s" % [samples])
	var got: Dictionary = samples[-1]
	await wait(0.6)
	note(str(got.get("variety", "")).begins_with("crude_oil~") and bag(oil) == int(got.get("got", -1)) and str(got.variety) in journal().mine.assays, "a sample is in the bag and in the notes: %s" % got)
	# Walking off stops the drill.
	journal().prospecting.request_sample.rpc_id(1, oil)
	await wait(1.0)
	await _stroll(me.global_position + Vector3(6, 0, 0), 2.0)
	note(await until(func() -> bool: return samples.any(func(one: Dictionary) -> bool: return str(one.get("problem", "")).contains("moved")), 4.0), "walking away stops the drill")
	# Machines over it.
	await go(spots[0].at)
	await place_over("pumpjack", spots[0].at)
	for type: String in ["generator", "refinery"]:
		await go(spots[0].at)
		await order("test_spawn", type)
		view.land.close()
		note(await until(func() -> bool: return mine_of(type) >= 0, 8.0), "built a " + type)
	var pump: Dictionary = land().structures[mine_of("pumpjack")]
	print("at pump jack ", land().at(pump).distance_to(Galaxy.SITES[site()].at + Vector3(spots[0].at.x, land().at(pump).y - Galaxy.SITES[site()].at.y, spots[0].at.y)), " m from the middle; ", land().works.says("pumpjack", land().at(pump)))
	await _look_at("refinery")
	note(await _press("Always", "Refined Fuel"), "orders fuel without an end")
	note(_words().contains("Making Refined Fuel"), "the order stands")
	note(await _press("Share") and await until(func() -> bool: return _words().contains("Shared: yes"), 4.0), "the owner shares it")
	await shot("panel_refinery")
	view.land.state.level = 1 # the same window as somebody it is shared with sees it
	view.land._refresh()
	note(_words().contains("shares this with you") and not _words().contains("Shared:") and not _words().contains("Pick what it makes") and _words().contains("Ready:"), "a guest sees goods, not orders")
	await shot("panel_guest")
	view.land.close()
	await order("test_works")
	view.land.close()
	await _look_at("pumpjack")
	note(_words().contains("Crude Oil"), "the panel names the oil: %s" % _words().replace("\n", " | ").left(300))
	await shot("panel_pumpjack")
	view.land.close()
	await _look_at("refinery")
	var words := _words()
	note(words.contains("Running") and words.contains("Ready: "), "fuel came out of oil nobody carried: %s" % words.replace("\n", " | ").left(400))
	note(await _press("Take it") and bag("refined_fuel") > 10, "%d fuel in the bag" % bag("refined_fuel"))
	view.land.close()
	var fuel := bag("refined_fuel")
	await _look_at("generator")
	await shot("panel_generator")
	await order("fuel", "refined_fuel", 5, mine_of("generator"))
	print("at generator says ", view.land.state.get("said", ""))
	view.land.close()
	# A product with a name: iron ore of one variety through the same refinery.
	root.get_node("DevConsole").send("give iron ore 40")
	await wait(0.8)
	note(bag("iron_ore") == 40, "plain ore in the bag for the next order, %d" % bag("iron_ore"))
	await _look_at("refinery")
	await order("make", "refine_iron", 10, mine_of("refinery"))
	await order("supply", "", 0, mine_of("refinery"))
	note(str(view.land.state.said).contains("went into"), "supplied by hand: %s" % view.land.state.said)
	view.land.close()
	await order("test_works")
	view.land.close()
	await _look_at("refinery")
	await order("take", "", 0, mine_of("refinery"))
	note(bag("iron_ingot") >= 20, "%d ingots from the refinery" % bag("iron_ingot"))
	await order("make", "refine_fuel", 0, mine_of("refinery"))
	view.land.close()
	print("at end skill %d assays %s bag oil %d fuel %d of %d" % [skill(), journal().mine.assays, bag("crude_oil"), bag("refined_fuel"), fuel])
	await wait(12.0) # bravo is still looking


## Bravo: scans the same ground, reads the signs and cannot take anything.
func part_watch() -> void:
	await with_view()
	listen()
	var theirs := func(type: String) -> int:
		for index: int in land().structures:
			if land().structures[index].type == type and land().structures[index].owner != me.character_id:
				return index
		return -1
	if not await until(func() -> bool: return theirs.call("refinery") >= 0, 100.0):
		note(false, "saw the refinery of alpha")
		return
	var index: int = theirs.call("refinery")
	await _to_door(index)
	note(land().outside_of(index) != null and land().outside_of(theirs.call("pumpjack")) != null, "bravo sees the machines")
	var seen := await scan(Strata.OIL)
	note(not seen.is_empty() and float(seen.best) > 0.5, "bravo finds the same oil: %.2f" % float(seen.get("best", 0.0)))
	var data: Dictionary = land().structures[index]
	var had := bag("refined_fuel")
	land().request_order.rpc_id(1, index, "take", "", 0)
	land().request_order.rpc_id(1, index, "stop", "", 0)
	await wait(1.0)
	note(bag("refined_fuel") == had, "bravo cannot take from %s" % data.name)
	note(await until(func() -> bool: return land().works.seen.has(index) and str(land().works.seen[index][0]).is_empty(), 40.0), "bravo reads that it runs: %s" % land().works.seen)
	await shot("watch")


## Alpha at work for somebody else to look at: scans and drills in turn at the best oil of the world.
func part_model() -> void:
	await with_view()
	listen()
	await admin()
	await order("test_spawn", "well")
	view.land.close()
	await until(func() -> bool: return mine_of("well") >= 0 and me.global_position.y < 100.0, 8.0)
	root.get_node("DevConsole").send("prospect crude oil")
	note(await until(func() -> bool: return bag("deed_pumpjack") == 1 and bag("deed_refinery") == 1 and bag("refined_fuel") == 40, 8.0), "prospect brings the deeds and the fuel")
	print("at ", me.global_position, " density ", Strata.density(site(), Strata.OIL, me.global_position - Galaxy.SITES[site()].at))
	note(Strata.density(site(), Strata.OIL, me.global_position - Galaxy.SITES[site()].at) > 0.4, "and stands on the deposit")
	root.get_node("DevConsole").send("prospect rank 4")
	note(await until(func() -> bool: return skill() >= 130, 4.0), "prospect rank sets the skill, %d" % skill())
	var best := Strata.deposits(site(), Strata.OIL).duplicate()
	best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.power > b.power)
	await place_over("pumpjack", best[0].at)
	await wait(1.0)
	var door := land().door_point(land().structures[mine_of("pumpjack")]) as Vector3
	var out: Vector3 = door - land().at(land().structures[mine_of("pumpjack")])
	await _stroll(door + Vector3(out.x, 0, out.z).normalized() * 4.0, 3.0)
	for i in 9:
		await scan(Strata.OIL)
		await wait(1.5)
		journal().prospecting.request_sample.rpc_id(1, Strata.OIL)
		await wait(6.8)
		print("at sample ", samples[-1] if not samples.is_empty() else {})


func _face(to: Vector3) -> void:
	var way := to - me.global_position
	look(atan2(-way.x, -way.z) + 0.16, -0.12)


## Bravo beside alpha, with a window, takes pictures of what others see.
func part_look() -> void:
	await with_view()
	var seen := []
	journal().prospecting.seen.connect(func(who: Node3D, _material: String, seconds: float) -> void: seen.append([who, seconds]))
	var jack := func() -> int:
		for index: int in land().structures:
			if land().structures[index].type == "pumpjack":
				return index
		return -1
	note(await until(func() -> bool: return get_nodes_in_group("player").size() > 1 and jack.call() >= 0, 60.0), "alpha and the pump jack are there")
	var other: Node3D = null
	for one: Node3D in get_nodes_in_group("player"):
		if one != me:
			other = one
	if not other:
		note(false, "alpha is there")
		return
	await _to_door(jack.call())
	note(await until(func() -> bool: return me.global_position.distance_to(other.global_position) < 8.0, 10.0), "bravo stands beside alpha, %.1f m" % me.global_position.distance_to(other.global_position))
	await wait(3.0) # alpha has walked to its place
	var way := (other.global_position - me.global_position) * Vector3(1, 0, 1)
	await _stroll(other.global_position + way.normalized().rotated(Vector3.UP, PI * 0.5) * 3.2, 4.0)
	seen.clear()
	for i in 2:
		note(await until(func() -> bool: return seen.any(func(one: Array) -> bool: return one[0] == other and one[1] == 0.0), 16.0), "bravo is told that alpha scans")
		_face(other.global_position)
		await wait(1.0)
		await shot("other_scan_%d" % i)
		note(await until(func() -> bool: return seen.any(func(one: Array) -> bool: return one[0] == other and one[1] > 0.0), 16.0), "and that alpha drills")
		_face(other.global_position)
		await wait(2.0)
		await shot("other_drill_%d" % i)
		seen.clear()


## Alpha again after the server restarted on the same save.
func part_after() -> void:
	await with_view()
	listen()
	note(skill() >= 14 and (journal().mine.assays as Array).any(func(id: String) -> bool: return id.begins_with("crude_oil~")), "the skill and the notes are still there: %d, %s" % [skill(), journal().mine.assays])
	note(bag("iron_ingot") >= 20 and bag("refined_fuel") > 0 and bag("crude_oil") > 0, "so is the bag: %d ingots, %d fuel, %d oil" % [bag("iron_ingot"), bag("refined_fuel"), bag("crude_oil")])
	for type: String in ["pumpjack", "generator", "refinery", "well"]:
		note(mine_of(type) >= 0 and land().outside_of(mine_of(type)) != null, "the %s is back" % type)
	await _look_at("refinery")
	note(_words().contains("Making Refined Fuel"), "the order without an end still stands: %s" % _words().replace("\n", " | ").left(300))
	view.land.close()
	await order("test_works")
	view.land.close()
	await _look_at("refinery")
	var fuel := bag("refined_fuel")
	await order("take", "", 0, mine_of("refinery"))
	note(bag("refined_fuel") > fuel, "and it made more, %d" % (bag("refined_fuel") - fuel))
	view.land.close()


func _crew() -> Dictionary:
	return journal().company.view.get("crew", {})


func _rank_of(cid: String) -> int:
	for one: Dictionary in _crew().get("members", []):
		if str(one.id) == cid:
			return int(one.rank)
	return 99


## Alpha founds a company, takes bravo in, and shares a well with it.
func part_lend() -> void:
	await with_view()
	await admin()
	root.get_node("DevConsole").send("credits 20000")
	for type: String in ["well", "generator"]:
		await order("test_spawn", type)
		view.land.close()
		note(await until(func() -> bool: return mine_of(type) >= 0 and me.global_position.y < 100.0, 8.0), "built a " + type)
	await order("test_works")
	view.land.close()
	var company: Node = journal().company
	note(await until(func() -> bool: return get_nodes_in_group("player").size() > 1, 90.0), "bravo is here")
	company.request.rpc_id(1, "crew_new", "Deep Water", 0)
	note(await until(func() -> bool: return _rank_of(me.character_id) == 0, 6.0), "alpha has a company")
	company.request.rpc_id(1, "crew_invite", "bravo", 0)
	note(await until(func() -> bool: return _rank_of("bravo") == 3, 30.0), "bravo joined as a recruit")
	company.request.rpc_id(1, "crew_rank", "bravo", 2)
	note(await until(func() -> bool: return _rank_of("bravo") == 2, 6.0), "bravo is a member now")
	await wait(12.0) # bravo tries it while it is private
	await _look_at("well")
	var ready := _words()
	note(ready.contains("Ready: ") and not ready.contains("Ready: nothing") and await _press("Share"), "alpha shares the well")
	view.land.close()
	await wait(20.0) # bravo takes the water
	await _look_at("well")
	note(_words().contains("Shared: yes"), "alpha still sees the water left: %s" % _words().replace("\n", " | ").left(200))
	note(await _press("Stop sharing"), "alpha stops sharing")
	view.land.close()
	await wait(12.0)


## Bravo, the other side of it.
func part_borrow() -> void:
	await with_view()
	var well := func() -> int:
		for index: int in land().structures:
			if land().structures[index].type == "well" and land().structures[index].owner != me.character_id:
				return index
		return -1
	note(await until(func() -> bool: return str((journal().company.view.get("invite", {}) as Dictionary).get("kind", "")) == "crew", 150.0), "an invitation came")
	journal().company.request.rpc_id(1, "accept", "", 0)
	note(await until(func() -> bool: return _rank_of(me.character_id) == 2, 15.0), "in the company, as a member")
	var index: int = well.call()
	await _to_door(index)
	use("Out_%d/Door" % index)
	land().request_order.rpc_id(1, index, "take", "", 0)
	note(not await panel("works") and bag("water") == 0, "a private well stays shut")
	var opened := false
	for i in 20:
		use("Out_%d/Door" % index)
		if await until(func() -> bool: return view.land.visible and view.land.action == "works", 1.0):
			opened = true
			break
	note(opened and _words().contains("shares this with you") and not _words().contains("Shared:"), "the shared well opens: %s" % _words().replace("\n", " | ").left(260))
	note(await _press("Take it") and await until(func() -> bool: return bag("water") > 0, 4.0), "%d water in the bag of bravo" % bag("water"))
	var had := bag("water")
	land().request_order.rpc_id(1, index, "share", "", 0)
	land().request_order.rpc_id(1, index, "pack", "", 0)
	await wait(1.0)
	note(land().structures.has(index), "bravo cannot pack it up")
	view.land.close()
	var shut := false
	for i in 20:
		await wait(1.5)
		use("Out_%d/Door" % index)
		if not await until(func() -> bool: return view.land.visible, 1.0):
			shut = true
			break
		view.land.close()
	land().request_order.rpc_id(1, index, "take", "", 0)
	await wait(0.6)
	note(shut and bag("water") == had, "shut again after alpha stopped sharing")


## Pictures of everything a player sees. Needs a window.
func part_show() -> void:
	await with_view()
	listen()
	await admin()
	await order("test_spawn", "well")
	view.land.close()
	note(await until(func() -> bool: return mine_of("well") >= 0 and me.global_position.y < 100.0, 8.0), "outside on %s" % site())
	var hud: Node = get_first_node_in_group("scanner_hud")
	note(hud != null, "the scanner is on the screen")
	if hud == null:
		return
	await wait(1.0)
	hud.open_list()
	await wait(0.4)
	await shot("1_list")
	hud.choose(Strata.OIL)
	await wait(2.0)
	await shot("2_first_scan")
	var spots := Strata.deposits(site(), Strata.OIL).duplicate()
	spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.length() < b.at.length())
	var spot: Vector2 = spots[0].at
	await go(spot + Vector2(0, 26))
	await wait(2.0)
	hud.scan()
	await wait(2.2)
	look(0.0, -0.25)
	await wait(0.6)
	await shot("3_deposit_ahead")
	await go(spot)
	hud.sample()
	await wait(3.0)
	await shot("4_drilling")
	await wait(4.5)
	await shot("5_sampled")
	await place_over("pumpjack", spot)
	for type: String in ["generator", "refinery", "gas_tap"]:
		await go(spot)
		await order("test_spawn", type)
		view.land.close()
		note(await until(func() -> bool: return mine_of(type) >= 0, 8.0), "built a " + type)
	await _look_at("refinery")
	await shot("6_refinery_orders")
	await _press("Always", "Refined Fuel")
	view.land.close()
	await order("test_works")
	view.land.close()
	for type: String in ["pumpjack", "gas_tap", "refinery"]:
		await _to_door(mine_of(type))
		var data: Dictionary = land().structures[mine_of(type)]
		await _stroll(land().door_point(data) + Vector3(3.5, 0, 2.5 if type != "refinery" else 5.0).rotated(Vector3.UP, deg_to_rad(data.yaw)), 5.0)
		look(deg_to_rad(data.yaw) + 0.45, -0.02 if type != "refinery" else 0.06)
		await wait(2.5)
		await shot("7_" + type)
		await wait(0.9)
		await shot("7_%s_later" % type)
	for type: String in ["pumpjack", "refinery"]:
		await _look_at(type)
		await shot("8_panel_" + type)
		view.land.close()
	hud._ready_at = 0
	hud.scan()
	await wait(2.0)
	await shot("9_scan_between_machines")


## Without a window the test hands take the place of the real panels, so put those there.
func with_view() -> void:
	if view != null and not "land" in view:
		view = null
	await super.with_view()
