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
	for type: String in ["pumpjack", "generator", "refinery"]:
		await go(spots[0].at)
		await order("test_spawn", type)
		view.land.close()
		note(await until(func() -> bool: return mine_of(type) >= 0, 8.0), "built a " + type)
	var pump: Dictionary = land().structures[mine_of("pumpjack")]
	print("at pump jack ", land().at(pump).distance_to(Galaxy.SITES[site()].at + Vector3(spots[0].at.x, land().at(pump).y - Galaxy.SITES[site()].at.y, spots[0].at.y)), " m from the middle; ", land().works.says("pumpjack", land().at(pump)))
	await _look_at("refinery")
	note(await _press("Always", "Refined Fuel"), "orders fuel without an end")
	note(_words().contains("Making Refined Fuel"), "the order stands")
	await shot("panel_refinery")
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
