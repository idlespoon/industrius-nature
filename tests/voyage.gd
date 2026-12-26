extends "res://tests/structure_tour.gd"

const LandingSites = preload("res://game/landing_sites.gd")

## A new player with a new ship, from star to star: find a system that the fuel allows, jump, fly to a world on
## autopilot, land, walk out, look for ground to build on, board and leave again. tests/voyage.sh runs it.
## VOYAGE is how many systems to see, VOYAGE_HALF 0 or 1 goes to the western or the eastern stars first.

const FLOOR := 45.0


func ship() -> Dictionary:
	return fleet.ship_of(str(me.character_id)) if me != null else fleet.ship(0)


func part_voyage() -> void:
	await with_view()
	var systems: Dictionary = fleet.Galaxy.SYSTEMS
	var many := int(OS.get_environment("VOYAGE")) if not OS.get_environment("VOYAGE").is_empty() else 13
	var east := OS.get_environment("VOYAGE_HALF") == "1"
	var seen := {}
	var good := 0
	var built := false
	print("at start: %d fuel, %d credits, %s" % [ship().fuel, int(me.get("_credits") if me.get("_credits") != null else -1), ship().site])
	while seen.size() < many:
		var here := str(ship().system)
		var next := _next(systems, here, seen, east)
		if next.is_empty():
			note(false, "there is another star in reach of " + here)
			return
		var before := failed
		var cost: float = fleet.jump_cost(ship(), next)
		var began := Time.get_ticks_msec()
		if ship().mode == "docked":
			await until(func() -> bool: return float(ship().fuel) >= minf(cost, FLOOR), 100.0)
			if int(ship().pilot) == 0:
				use_mine("PilotSeat")
				await until(func() -> bool: return int(ship().pilot) != 0, 4.0)
			fleet.request_flight.rpc_id(1, "launch", "")
			if not await until(func() -> bool: return ship().mode == "flying", 40.0):
				note(false, "launched from %s (%s, pilot %s): %s" % [ship().site, ship().mode, ship().pilot, said()])
				return
			print("at in space %.1f s after boarding the seat" % ((Time.get_ticks_msec() - began) / 1000.0))
		var fuel := float(ship().fuel)
		fleet.request_flight.rpc_id(1, "jump", next)
		if not await until(func() -> bool: return ship().mode != "flying", 5.0):
			print("at the first jump order did nothing, once more")
			fleet.request_flight.rpc_id(1, "jump", next)
		if not await until(func() -> bool: return ship().mode == "flying" and ship().system == next, 25.0):
			note(false, "jumped from %s to %s for %d of %d fuel (%s): %s" % [here, next, cost, fuel, ship().mode, said()])
			return
		var goals := _bodies_with_sites(next)
		var wild := goals.filter(func(id: String) -> bool: return fleet.Galaxy.is_wild(str(systems[next].bodies[id].site)))
		var body: String = (wild if not wild.is_empty() else goals)[good % (wild if not wild.is_empty() else goals).size()]
		var site := str(systems[next].bodies[body].site)
		seen[next] = site
		fleet.request_flight.rpc_id(1, "course", body)
		var pick: int = seen.size() % 8 if fleet.Galaxy.is_wild(site) else 0 # each time another landing site
		var close := await until(func() -> bool: return fleet.landable(ship()) == body, 100.0)
		if close:
			fleet.request_flight.rpc_id(1, "land", str(pick) if pick > 0 else "")
		if not close or not await until(func() -> bool: return ship().mode == "docked", 30.0):
			note(false, "landed on %s in %s (%s, hull %d): %s" % [body, next, ship().mode, ship().hp, said()])
			continue
		fleet.request_leave_seat.rpc_id(1)
		await wait(0.5)
		var origin: Vector3 = fleet.origin(ship())
		var door: Vector3 = fleet.Layout.airlock_point(fleet.hull_spec(ship()))
		if not await _walk([Vector3(origin.x, 0, me.global_position.z), origin + Vector3(0, 0, 8), origin + door]):
			return
		var out_at := Time.get_ticks_msec()
		while me.global_position.y > 1000.0 and Time.get_ticks_msec() - out_at < 20000:
			# On a busy computer the server may have put the player back a few steps: walk up again, as anybody would.
			if me.global_position.distance_to(origin + door) > 1.6:
				print("at the airlock once more, put back to %s" % (me.global_position - origin))
				await _walk([origin + door])
			print("at the airlock on this screen: %s" % me.global_position)
			use_mine("Airlock")
			await wait(1.0)
		var waited := (Time.get_ticks_msec() - out_at) / 1000.0
		await wait(1.0)
		var pad: Vector3 = current_scene.pad_position(site, int(ship().pad))
		note(me.global_position.distance_to(pad) < 12.0, "%s: stands beside the ship on %s after %.1f s at the airlock" % [next, site, waited])
		if pick > 0:
			var there: Dictionary = LandingSites.of(site)[pick]
			var mid: Vector3 = fleet.Galaxy.SITES[site].at
			note(LandingSites.of_pad(int(ship().pad)) == pick and (me.global_position - mid - there.at).length() < 32.0, "%s: came down at landing site %d, %s" % [site, pick, there.name])
			note(absf(me.global_position.y - float(there.at.y)) < 1.2, "%s: the ground there is where the map says, %.2f and %.2f" % [site, me.global_position.y, there.at.y])
		var ground := "a settled world"
		if fleet.Galaxy.is_wild(site):
			var spot: Dictionary = land().find_spot("cabin", me.global_position)
			note(not spot.is_empty(), "%s: there is room for a cabin" % site)
			ground = "" if spot.is_empty() else "cabin %d m away" % spot.position.distance_to(me.global_position)
			if not built and not spot.is_empty():
				built = await _cabin(spot)
		var way: float = current_scene._hatch_side(site)
		for again in 3: # a busy server may still have the player a step behind
			if again > 0:
				print("at the hatch once more, at %s" % me.global_position)
			await _walk([pad + Vector3(0, 0, 16 * way), pad + Vector3(0, 0, 5 * way)])
			await wait(0.3)
			print("at the hatch on this screen: %s" % me.global_position)
			use_mine("Hatch")
			if await until(func() -> bool: return me.global_position.y > 1000.0, 4.0):
				break
		if me.global_position.y < 1000.0:
			note(false, "boarded again at %s, stands at %s, pad %s: %s" % [site, me.global_position, pad, said()])
			return
		await _walk([origin + Vector3(0, 0, door.z - 1), origin + Vector3(0, 0, -10.6)])
		if failed == before:
			good += 1
		print("SYSTEM %d %s | %s | %d fuel | hull %d | %s | %d s" % [seen.size(), systems[next].name, fleet.Galaxy.SITES[site].name, cost, ship().hp, ground, (Time.get_ticks_msec() - began) / 1000])
	note(good >= many, "%d of %d star systems visited, landed on, walked on and left" % [good, seen.size()])


## The hatch, airlock or seat of the player's own ship.
func use_mine(what: String) -> void:
	var mine: Array = get_nodes_in_group("interactable").filter(func(n: Node) -> bool: return str(n.get_path()).ends_with("%s_%d/%s" % ["Hull" if what == "Hatch" else "Ship", int(ship().slot), what]))
	if mine.is_empty():
		print("at no ", what, " for ship ", ship().slot)
		return
	mine[0].request_interact.rpc_id(1)


## The nearest unseen star in this half; when none is in reach, the first step towards one.
func _next(systems: Dictionary, here: String, seen: Dictionary, east: bool) -> String:
	var middle: float = systems["halcyon"].star.x
	var from := {here: ""}
	var line: Array[String] = [here]
	var any := ""
	while not line.is_empty():
		var at: String = line.pop_front()
		var near := systems.keys().filter(func(id: String) -> bool: return not from.has(id) and fleet.Galaxy.jump_cost(at, id) <= FLOOR)
		near.sort_custom(func(a: String, b: String) -> bool: return fleet.Galaxy.jump_cost(at, a) < fleet.Galaxy.jump_cost(at, b))
		for id: String in near:
			from[id] = at
			line.append(id)
			if not seen.has(id) and id != "halcyon":
				var step: String = id
				while from[step] != here:
					step = from[step]
				if (systems[id].star.x >= middle) == east:
					return step
				if any.is_empty():
					any = step
	return any


## A cabin on this world with a real deed. The credits for it come from the test menu.
func _cabin(spot: Dictionary) -> bool:
	await order("test_deed", "cabin")
	view.land.close()
	if not await until(func() -> bool: return me.inventory.count_def("deed_cabin") > 0, 4.0):
		note(false, "has a deed")
		return true
	root.get_node("Construction").request_place.rpc_id(1, "structure_cabin", spot.position.x, spot.position.y, spot.position.z, float(spot.yaw), "voyage-cabin", 0)
	note(await until(func() -> bool: return mine_of("cabin") >= 0, 6.0), "built a cabin on an uncharted world: %s" % said())
	if mine_of("cabin") < 0:
		return true
	var index := mine_of("cabin")
	await _to_door(index)
	await go_in(index)
	await go_out(index)
	note(me.global_position.distance_to(land().door_point(land().structures[index])) < 4.0, "in front of the cabin's own door again")
	# Back to the ship by the straight way; the wildlife is not part of this test.
	var pad: Vector3 = current_scene.pad_position(str(ship().site), int(ship().pad))
	await _walk([pad + Vector3(0, 0, 16 * current_scene._hatch_side(str(ship().site)))])
	return true


func said() -> String:
	return str(me._hud._toast.text) if me.get("_hud") != null else "no messages without a window"
