extends "res://tests/space_tour.gd"

## A client that walks the hand-made places with a real server: through every door and back, up to every
## person and cache, and along the routes below. Run it with tests/places_walk.sh <port> <site>.

## Routes a player will take, as x,z spots from the middle of the site.
const ROUTES := {
	"cinder": [["pads to the camp", 2.0, Vector2(-15, 12), [Vector2(-15, 0), Vector2(0, -8)]]],
}
var site := ""
var base := Vector3.ZERO


func _go(to: Vector3) -> bool:
	var file := FileAccess.open(OS.get_environment("WALK_OUT") + "/part.txt", FileAccess.WRITE)
	file.store_string("%f,%f,%f" % [to.x, to.y, to.z])
	file.close()
	DirAccess.rename_absolute(OS.get_environment("WALK_OUT") + "/part.txt", OS.get_environment("WALK_OUT") + "/goto.txt")
	return await until(func() -> bool: return me.global_position.distance_to(to) < 2.5, 6.0)


func _spot(x: float, z: float) -> Vector3:
	return base + Vector3(x, current_scene.sites[site].height(x, z) + 0.3, z)


func part_places() -> void:
	site = OS.get_environment("WALK_SITE")
	base = fleet.Galaxy.SITES[site].at
	var places: Node3D = current_scene.sites[site].get_node("Places")
	await _go(_spot(0, 12))
	await wait(2.0)
	for route: Array in ROUTES.get(site, []):
		note(await _go(_spot(route[2].x, route[2].y)), "%s: at the start" % route[0])
		note(await _walk(route[3].map(func(p: Vector2) -> Vector3: return base + Vector3(p.x, 0, p.y))), "%s: walked" % route[0])
	for door in places.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.is_in_group("passage")):
		var out_spot: Vector3 = places.to_global(door.to)
		# The way to this door starts where its partner lets people out.
		var near: Node3D = null
		for other in get_nodes_in_group("passage"):
			if other != door and places.is_ancestor_of(other) and places.to_global(other.to).distance_to(door.global_position) < 14.0:
				near = other
		if near == null:
			note(false, "%s has a partner" % door.name)
			continue
		await _go(places.to_global(near.to))
		await wait(0.4)
		note(door.can_reach(me.global_position) or await _walk_near(door), "%s: walked to it" % door.name)
		door.request_interact.rpc_id(1)
		note(await until(func() -> bool: return me.global_position.distance_to(out_spot) < 2.5, 4.0), "%s: went through" % door.name)
		await wait(1.0)
		note(absf(me.global_position.y - out_spot.y) < 1.5, "%s: stands on the other side" % door.name)
		await shot("%s_%s" % [site, door.name])
	for person in places.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.is_in_group("town_npc")):
		await _go(person.global_position + person.global_basis.z * -1.9 + Vector3(0, 0.3, 0))
		await wait(0.5)
		var way: Vector3 = person.global_position - me.global_position
		look(atan2(-way.x, -way.z))
		note(person.can_reach(me.global_position), "%s: close enough to talk" % person.name)
		person.request_interact.rpc_id(1)
		await wait(0.6)
		await shot("%s_talk_%s" % [site, person.name])
		Input.action_press("ui_cancel")
		await wait(0.1)
		Input.action_release("ui_cancel")
		for panel in root.find_children("*", "Control", true, false):
			if panel.has_method("close_dialogue"):
				panel.close_dialogue()
	note(me.global_position.y > -70.0, "never fell out of the world")


func _walk_near(node: Node3D) -> bool:
	var close := func() -> bool:
		var way := node.global_position - me.global_position
		look(atan2(-way.x, -way.z))
		Input.action_press("move_forward")
		return node.can_reach(me.global_position)
	var there := await until(close, 10.0)
	Input.action_release("move_forward")
	return there
