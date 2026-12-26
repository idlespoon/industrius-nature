extends "res://tests/run_structure_tests.gd"

## Houses on uncharted worlds, which open and close and lie somewhere else each time.


func _parts() -> void:
	await _uncharted()


## A house on an uncharted world: the world closes, opens somewhere else, and the house is there again.
func _uncharted() -> void:
	var wilds: Node = fleet.get("wilds")
	if wilds == null:
		print("No uncharted worlds in this build")
		return
	land.structures.clear()
	land.refresh()
	var sites: Array = Galaxy.SITES.keys().filter(func(id: String) -> bool: return str(Galaxy.SITES[id].kind) == "wild")
	for site: String in sites.slice(0, 2):
		ok(wilds.open(site), "%s opens" % site)
		ok(await _built(site), "%s is built" % site)
		await _climb(site)
		var middle: Vector3 = Galaxy.SITES[site].at
		var found: Dictionary = land.find_spot("cabin", world.pad_position(site, 0))
		ok(not found.is_empty(), "%s has room for a cabin" % site)
		if found.is_empty():
			continue
		var ann := Actor.new(7, "wanda")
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
		var said := str(land.order(7, index, "pack"))
		ok(said.begins_with("Its world") and land.structures.has(index), "%s closed: nothing is packed, %s" % [site, said])
		var blob: Array = land.snapshots()
		land.restore(blob)
		data = land.structures[index]
		ok(str(data.site) == site and land.inside_of(index) != null, "%s closed: saved and loaded" % site)
		# Others take its place, so it opens somewhere else.
		var others: Array = sites.slice(-1)
		wilds.open(others[0])
		land.leave(ann, index)
		if wilds.has_method("has_built"):
			for i in 1200:
				if land._world_ready(site):
					break
				await physics_frame
			for i in 30:
				await physics_frame
			ok(land.index_at(ann.global_position) == index, "%s: nobody is moved out before their own game has the world" % site)
			wilds._has[7] = {site: true} # and now it has
		ok(await _built(site), "%s opens again for somebody who leaves the house" % site)
		for i in 90:
			await physics_frame
		ok(land.standing(data) and land.outside_of(index) != null, "%s: the house stands again" % site)
		ok(Galaxy.SITES[site].at != middle, "%s: in another place, %s" % [site, Galaxy.SITES[site].at])
		ok(land.at(data).distance_to(Galaxy.SITES[site].at + found.position - middle) < 0.3, "%s: on the same spot of the world" % site)
		ok(ann.global_position.distance_to(land.door_point(data)) < 0.5, "%s: and they are in front of their door" % site)
		# The ground has changed since, as a later build might do.
		data.y = float(data.y) + 9.0
		land.outside_of(index).free()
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
