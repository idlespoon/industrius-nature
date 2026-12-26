extends SceneTree

## Checks the hand-made places on every landing site, without a server: people and usable things stand
## on solid ground with room to walk, doors lead somewhere safe, and pads and lanes are free.
## Run: godot --headless --path . --script res://tests/run_places_tests.gd [-- site ...]

const Galaxy = preload("res://game/galaxy.gd")
var checks := 0
var failed := 0


func ok(good: bool, text: String) -> void:
	checks += 1
	if not good:
		failed += 1
		print("FAIL ", text)


func _initialize() -> void:
	await process_frame
	var wanted := OS.get_cmdline_user_args()
	var total := 0
	for id: String in Galaxy.SITES:
		if Galaxy.is_wild(id) and not wanted.has(id):
			continue # there are over a hundred: name the ones to check
		if not (Galaxy.is_wild(id) or ResourceLoader.exists("res://scenes/places/%s.tscn" % id)) or (not wanted.is_empty() and not wanted.has(id)):
			continue
		total += 1
		await _check(id)
	ok(total > 0, "there are places to check")
	print("%s run_places_tests checks=%d failed=%d places=%d" % ["OK" if failed == 0 else "FAIL", checks, failed, total])
	quit(0 if failed == 0 else 1)


func _check(id: String) -> void:
	if Galaxy.is_wild(id):
		Galaxy.put(id, Galaxy.Frontier.SPOTS[0])
	var began := Time.get_ticks_msec()
	var site: Node3D = load("res://scenes/space/%s_site.gd" % ("planet" if str(Galaxy.SITES[id].kind) in ["planet", "wild"] else "station")).new()
	if Galaxy.SITES[id].get("wide", false):
		site = load("res://scenes/space/wide_site.gd").new()
	site.setup(id)
	root.add_child(site)
	if Galaxy.is_wild(id):
		await site.finished
	if Galaxy.is_wild(id):
		print("%s %s, %s: built in %d ms" % [id, Galaxy.SITES[id].name, Galaxy.SITES[id].wild, Time.get_ticks_msec() - began])
	if site.has_method("keep_ground"): # the ground by the roads is only there while somebody is near
		for node in site.get_node("Places").find_children("*", "Node3D", true, false):
			if node.is_in_group("interactable") or node.is_in_group("resource_node") or node.is_in_group("quest_anchor"):
				site.keep_ground(node.global_position - site.global_position, 5.0)
		site._lay_fixed()
	for _i in 3:
		await physics_frame
	var places := site.get_node("Places")
	var names := {}
	for mark in places.find_children("*", "Marker3D", true, false):
		if mark.is_in_group("quest_anchor"):
			var label := str(mark.get_meta("anchor"))
			ok(not names.has(label), "%s has one anchor called %s" % [id, label])
			names[label] = true
			_stands(site, mark.global_position, "%s anchor %s" % [id, label], 0.4)
	ok(Galaxy.is_wild(id) or not names.is_empty(), "%s has anchors" % id)
	var ids := {}
	for node in places.find_children("*", "Node3D", true, false):
		if node.is_in_group("interactable"):
			var key := str(node.get("entity_id")) if node.get("entity_id") != null else str(node.name)
			ok(not ids.has(key), "%s: %s is unique" % [id, key])
			ids[key] = true
		if node.is_in_group("passage"):
			_stands(site, places.to_global(node.to), "%s way out of %s" % [id, node.name], 0.35, 1.2)
			var back := false
			for other in places.find_children("*", "Node3D", true, false):
				if other.is_in_group("passage") and other != node and other.global_position.distance_to(places.to_global(node.to)) < 14.0:
					back = true
			ok(back, "%s: there is a way back near where %s leads" % [id, node.name])
		elif node.is_in_group("town_npc"):
			_stands(site, node.global_position, "%s person %s" % [id, node.name], 0.0)
		elif node.is_in_group("storage_container") or node.is_in_group("resource_node"):
			_reachable(site, node, id)
	for pad in Galaxy.PADS_PER_SITE:
		var at: Vector3 = site.global_position + site.pad_spot(pad)
		for corner in [Vector3.ZERO, Vector3(6, 0, 11), Vector3(-6, 0, 11), Vector3(6, 0, -11), Vector3(-6, 0, -11)]:
			ok(_free(site, at + corner + Vector3(0, 2.0, 0), 1.0, 1.9), "%s pad %d is clear at %s" % [id, pad, corner])
	if Galaxy.is_wild(id):
		Galaxy.put(id, Vector3.INF)
	site.queue_free()
	await process_frame


func _ray(site: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	return site.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


func _free(site: Node3D, middle: Vector3, radius: float, tall: float) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = maxf(tall, radius * 2.0)
	query.shape = shape
	query.transform.origin = middle
	query.collision_mask = 1
	return site.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Ground within reach under the point, and room for someone there.
func _stands(site: Node3D, at: Vector3, what: String, radius: float, drop := 0.6) -> void:
	var hit := _ray(site, at + Vector3(0.013, 0.9, 0.017), at - Vector3(0, drop, 0))
	ok(not hit.is_empty(), "%s stands on something" % what)
	if hit.is_empty():
		return
	if radius > 0.0:
		ok(_free(site, hit.position + Vector3(0, 1.1, 0), radius, 1.6), "%s has room" % what)
	elif absf(hit.position.y - at.y) > 0.35:
		ok(false, "%s has their feet on the ground (off by %.2f)" % [what, at.y - hit.position.y])


## Someone can stand within 2.4 m of it and see it.
func _reachable(site: Node3D, node: Node3D, id: String) -> void:
	for i in 16:
		var way := Vector3(cos(TAU * i / 16.0), 0, sin(TAU * i / 16.0)) * 1.9
		var hit := _ray(site, node.global_position + way + Vector3(0, 1.6, 0), node.global_position + way - Vector3(0, 1.4, 0))
		if not hit.is_empty() and _free(site, hit.position + Vector3(0, 1.1, 0), 0.35, 1.7):
			ok(true, "")
			return
	ok(false, "%s: %s can be reached" % [id, node.name])
