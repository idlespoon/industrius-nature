extends SceneTree

## Furniture, crates and buildings of the home valley do not stand in each other or in a wall. Looks at the triangles
## of the models as a player sees them, after the colony has been dressed.
## Usage: ALL_ART=1 godot --headless --path . -s tests/run_valley_clip_tests.gd -- outpost 1/2 (or facility or meridian, and the other parts beside it)

const LOOK := ["Outpost/Yard", "Outpost/Interiors", "Outpost/BuildingField", "Outpost/Skyline", "Facility"]
const SOFT := ["Shell", "Grass", "Decal", "Light", "Fluid", "Shade", "Platform", "Cable", "Top", "Scrap", "Cone", "Bedroll", "Prop_Pipe", "Prop_Rail"] ## Rails stand on the base of the machine they go round.
const WALLS := ["Forecourt", "Entrance", "Wall", "Column", "Workshop", "Store", "Shelter", "Gate", "YardFence"]
const LEAST := 0.04 ## Things may touch this much, in metres.


var done := "nothing"

func _initialize() -> void:
	await process_frame
	var scene: String = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "outpost"
	create_timer(60.0).timeout.connect(func() -> void: print("FAIL took too long, got to ", done); quit(1))
	var things := []
	var world: Node3D
	if scene == "meridian":
		world = _station(things)
	else:
		world = load("res://scenes/world/%s.tscn" % scene).instantiate()
		world.set_script(null)
		root.add_child(world)
	if scene == "outpost":
		load("res://scenes/world/colony.gd").dress(world)
	await process_frame
	for path in LOOK:
		var group := world.get_node_or_null(path)
		if group != null:
			_gather(group, things)
	for name in WALLS.slice(4) if scene == "outpost" else []:
		for node in world.get_node("Outpost").get_children():
			if str(node.name).begins_with(name):
				things.append(_thing(node))
	var found := {}
	var words := OS.get_cmdline_user_args()
	var part := int(words[1].get_slice("/", 0)) - 1 if words.size() > 1 else 0
	var parts := int(words[1].get_slice("/", 1)) if words.size() > 1 else 1
	for i in range(part, things.size(), parts):
		done = "%d of %d, at %s (%d corners)" % [i, things.size(), things[i].name, things[i].faces.size()]
		printerr("AT ", done) # at once, for when the engine does not come back
		await _probe(things[i], things, found)
	var failed := found.size()
	var least := 20 if scene == "meridian" else 60
	for line: String in found:
		printerr("FAIL ", line)
	printerr("%s run_valley_clip_tests things=%d failed=%d" % ["OK" if failed == 0 and things.size() > least else "FAIL", things.size(), failed])
	quit(0 if failed == 0 and things.size() > least else 1)


func _gather(group: Node, things: Array) -> void:
	for node in group.get_children():
		if not node is Node3D or not (node as Node3D).is_visible_in_tree() or SOFT.any(func(part: String) -> bool: return str(node.name).begins_with(part) or str(node.name).contains("Cable")):
			continue
		if node.get_child_count() > 0 and (node.name == "ResearchFacility" or node.name == "Doors" or node.scene_file_path.is_empty() and node.get_child_count() > 6 and not node is StaticBody3D): # a room, not a thing
			_gather(node, things)
		else:
			var made := _thing(node)
			if not made.faces.is_empty():
				things.append(made)


## The deck and hall of the station with everything that stands there. What place.gd puts there is drawn in batches.
func _station(things: Array) -> Node3D:
	var site: Node3D = load("res://scenes/space/station_site.gd").new()
	site.setup("meridian")
	root.add_child(site)
	site.show_art()
	var places: Node3D = site.get_node("Places")
	places.set_process(false)
	for node: Node in site.get_node("Art").get_children():
		var model := node.scene_file_path.get_file().get_basename()
		if model.is_empty() and node is MeshInstance3D and node.mesh != null:
			model = node.mesh.resource_path.get_file().get_basename()
		if not model.is_empty():
			node.name = model + "_1"
		if node is Node3D and not SOFT.any(func(part: String) -> bool: return str(node.name).begins_with(part)):
			var made := _thing(node)
			made.wall = made.wall or str(node.name).begins_with("Door_")
			if not made.faces.is_empty():
				things.append(made)
	for label: String in places._zones:
		for job: Callable in places._zones[label].jobs:
			job.call()
		places._zones[label].jobs.clear()
		var models := {}
		for key: String in places._zones[label].batches:
			var batch: Dictionary = places._zones[label].batches[key]
			var words := key.split(" ")
			for i in batch.at.size():
				var mark := "%s#%d" % [" ".join(words.slice(0, 3)) if words.size() == 4 else key, i]
				if not models.has(mark):
					models[mark] = {"name": words[0].get_file(), "faces": PackedVector3Array(), "wall": true} # among themselves the clip test looks at them
				models[mark].faces.append_array(places.global_transform * (batch.at[i] as Transform3D) * (batch.mesh as Mesh).get_faces())
		for mark: String in models:
			var one: Dictionary = models[mark]
			if one.faces.is_empty() or SOFT.any(func(part: String) -> bool: return str(one.name).begins_with(part)):
				continue
			one.box = AABB(one.faces[0], Vector3.ZERO)
			for corner: Vector3 in one.faces:
				one.box = (one.box as AABB).expand(corner)
			things.append(one)
	var movable := things.filter(func(one: Dictionary) -> bool: return not one.wall)
	var near := things.filter(func(one: Dictionary) -> bool: return one.wall and movable.any(func(other: Dictionary) -> bool: return (one.box as AABB).intersects(other.box)))
	printerr("%d pieces in all, %d of the deck to look at: %s" % [things.size(), movable.size(), movable.map(func(one: Dictionary) -> String: return one.name)])
	things.assign(movable + near)
	return site


func _thing(node: Node3D) -> Dictionary:
	var faces := PackedVector3Array()
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
		if mesh.is_visible_in_tree() and mesh.mesh != null:
			faces.append_array(mesh.global_transform * mesh.mesh.get_faces())
	var box := AABB(faces[0] if not faces.is_empty() else Vector3.ZERO, Vector3.ZERO)
	for corner in faces:
		box = box.expand(corner)
	return {"name": str(node.name), "faces": faces, "box": box, "wall": str(node.name).ends_with("Door") or str(node.name).ends_with("Fittings") or WALLS.any(func(part: String) -> bool: return str(node.name).begins_with(part))}


## Makes one thing solid and sends rays along the edges of everything near it. The ends are shortened by LEAST, so
## that touching does not count.
func _probe(solid: Dictionary, things: Array, found: Dictionary) -> void:
	var near := things.filter(func(other: Dictionary) -> bool:
		return not is_same(other, solid) and not (other.wall and solid.wall) and (solid.box as AABB).grow(-minf(LEAST, (solid.box as AABB).get_shortest_axis_size() * 0.4)).intersects(other.box))
	if near.is_empty():
		return
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = ConcavePolygonShape3D.new()
	shape.shape.backface_collision = true
	shape.shape.set_faces(solid.faces)
	body.collision_layer = 1 << 30
	body.add_child(shape)
	root.add_child(body)
	await physics_frame
	await physics_frame
	var space := root.get_world_3d().direct_space_state
	for other: Dictionary in near:
		var lines: PackedVector3Array = other.faces
		var both := (solid.box as AABB).intersection(other.box).grow(0.01)
		var hits := 0
		var seen := {}
		for i in range(0, lines.size(), 3):
			if hits > 20:
				break
			if not both.intersects(AABB(lines[i], Vector3.ZERO).expand(lines[i + 1]).expand(lines[i + 2]).grow(0.001)):
				continue
			for k in 3:
				var from := lines[i + k]
				var to := lines[i + (k + 1) % 3]
				var middle := ((from + to) * 0.5).snappedf(0.001)
				if from.distance_to(to) <= LEAST * 2.0 or seen.has(middle):
					continue
				seen[middle] = true
				var short := (to - from).normalized() * LEAST
				var ask := PhysicsRayQueryParameters3D.create(from + short, to - short, 1 << 30)
				if not space.intersect_ray(ask).is_empty():
					hits += 1
		if hits > 0:
			var pair := [solid, other] if str(solid.name) < str(other.name) else [other, solid]
			found["%s %s and %s %s stand in each other" % [pair[0].name, pair[0].box.get_center().snappedf(0.1), pair[1].name, pair[1].box.get_center().snappedf(0.1)]] = true
	body.free()
