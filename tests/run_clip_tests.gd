extends SceneTree

## Things on a shelf or a desk stand on it, furniture keeps clear of other furniture, walls and people, and signs fit
## the space they have. Looks at the triangles of the models, so it finds what one would see.
## Usage: ALL_ART=1 godot --headless --path . -s tests/run_clip_tests.gd [-- site ...]

const Galaxy = preload("res://game/galaxy.gd")
var Place: GDScript
const FURNITURE := ["Prop_Shelves", "Prop_Desk", "Prop_Chair", "Prop_Computer", "Prop_Locker", "Prop_GunRack", "Prop_Crate", "Prop_Barrel", "Prop_Chest"]
const SOFT := ["puff", "Prop_Hologram", "Grass", "Bush", "Plant_", "Platform", "Prop_Light", "tube1.00_40"] ## Steam, light, floors that everything stands on, and water().

var failed := 0
var checks := 0
var faces := {} # mesh -> PackedVector3Array


func ok(good: bool, text: String) -> void:
	checks += 1
	if not good:
		failed += 1
		print("FAIL ", text)


func _initialize() -> void:
	await process_frame
	Place = load("res://scenes/places/place.gd")
	var wanted := OS.get_cmdline_user_args()
	ok(OS.has_environment("ALL_ART"), "ALL_ART is set, or there is nothing to look at")
	_tops()
	for id: String in Galaxy.SITES:
		if wanted.has(id) and Galaxy.is_wild(id) or ResourceLoader.exists("res://scenes/places/%s.tscn" % id) and (wanted.is_empty() or wanted.has(id)):
			await _check(id)
	ok(checks > (60 if wanted.is_empty() else 12), "there was something to look at")
	print("%s run_clip_tests checks=%d failed=%d" % ["OK" if failed == 0 else "FAIL", checks, failed])
	quit(0 if failed == 0 else 1)


## The heights in Place.TOPS are those of the models.
func _tops() -> void:
	for piece: String in Place.TOPS:
		var model: Node3D = load(Place.path_of(piece)).instantiate()
		root.add_child(model)
		var area := {}
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var all := mesh.mesh.get_faces()
			for i in range(0, all.size(), 3):
				var a := mesh.global_transform * all[i]
				var up := (mesh.global_transform * all[i + 2] - a).cross(mesh.global_transform * all[i + 1] - a)
				if up.normalized().y > 0.95:
					area[snappedf(a.y, 0.01)] = area.get(snappedf(a.y, 0.01), 0.0) + up.length() * 0.5
		for top: float in Place.TOPS[piece]:
			var found := 0.0
			for high: float in area:
				if absf(high - top) < 0.016:
					found += area[high]
			ok(found > 0.4, "%s has a board at %.2f (%.2f square metres found)" % [piece, top, found])
		model.free()


func _faces(mesh: Mesh) -> PackedVector3Array:
	if not faces.has(mesh):
		faces[mesh] = mesh.get_faces()
	return faces[mesh]


## Triangles of everything but skip that reach into box, as [corner, corner, corner, name].
func _near(things: Array, box: AABB, skip: int) -> Array:
	var out := []
	for one: Dictionary in things:
		if one.id == skip or not (one.box as AABB).intersects(box):
			continue
		for part: Array in one.parts:
			var at: Transform3D = part[1]
			if not (at * (part[0] as Mesh).get_aabb()).intersects(box):
				continue
			var all := _faces(part[0])
			for i in range(0, all.size(), 3):
				var a := at * all[i]
				var b := at * all[i + 1]
				var c := at * all[i + 2]
				if box.intersects(AABB(a, Vector3.ZERO).expand(b).expand(c).grow(0.0001)):
					out.append([a, b, c, one.name])
	return out


func _hits(near: Array, from: Vector3, to: Vector3) -> Dictionary:
	var out := {}
	for t: Array in near:
		var spot: Variant = Geometry3D.segment_intersects_triangle(from, to, t[0], t[1], t[2])
		if spot != null:
			out[t[3]] = spot
	return out


func _check(id: String) -> void:
	if Galaxy.is_wild(id):
		Galaxy.put(id, Galaxy.Frontier.SPOTS[0])
	var site: Node3D = load("res://scenes/space/%s_site.gd" % ("wide" if Galaxy.SITES[id].get("wide", false) else "planet" if str(Galaxy.SITES[id].kind) in ["planet", "wild"] else "station")).new()
	site.setup(id)
	root.add_child(site)
	if Galaxy.is_wild(id):
		await site.finished
	var places: Node3D = site.get_node("Places")
	places.set_process(false)
	var things := [] # {id, name, box, parts, home}
	for label: String in places._zones:
		var zone: Dictionary = places._zones[label]
		for job: Callable in zone.jobs:
			job.call()
		zone.jobs.clear()
		# The parts of one model were put into their batches together, so the n-th of each belong to one thing.
		var models := {}
		for key: String in zone.batches:
			var batch: Dictionary = zone.batches[key]
			var words := key.split(" ")
			var whole: String = " ".join(words.slice(0, 3)) if words.size() == 4 else key
			for i in batch.at.size():
				var mark := "%s#%d" % [whole, i]
				if not models.has(mark):
					models[mark] = {"id": things.size(), "name": words[0].get_file(), "box": batch.at[i] * batch.mesh.get_aabb(), "parts": [], "zone": label}
					things.append(models[mark])
				models[mark].box = (models[mark].box as AABB).merge(batch.at[i] * batch.mesh.get_aabb())
				models[mark].parts.append([batch.mesh, batch.at[i]])
	var hard := things.filter(func(one: Dictionary) -> bool: return not SOFT.any(func(part: String) -> bool: return str(one.name).begins_with(part)))
	var loose := 0
	var furniture := 0
	for one: Dictionary in hard:
		if Place.LOOSE.has(one.name) and (one.box as AABB).get_longest_axis_size() < 0.9:
			loose += 1
			_stands(id, one, hard, site)
		elif FURNITURE.any(func(part: String) -> bool: return str(one.name).begins_with(part)):
			furniture += 1
			_fits(id, one, hard)
	var people := places.find_children("*", "Node3D", true, false).filter(func(node: Node) -> bool: return node.is_in_group("town_npc") or (node.is_in_group("quest_anchor") and (str(node.name).contains("vendor") or str(node.name).contains("giver"))))
	for person: Node3D in people:
		_free(id, str(person.name), places.global_transform.affine_inverse() * person.global_position, hard)
	var signs := places.find_children("*", "Label3D", true, false).filter(func(node: Node) -> bool: return not node.get_parent().is_in_group("town_npc"))
	for label: Label3D in signs:
		if not label.text.is_empty() and label.billboard == BaseMaterial3D.BILLBOARD_DISABLED:
			_reads(id, label, places.global_transform.affine_inverse() * label.global_transform, hard)
	print("%s: %d loose things, %d pieces of furniture, %d people, %d signs" % [id, loose, furniture, people.size(), signs.size()])
	site.queue_free()
	await process_frame


## Something is right under it, a thing or the open ground, and nothing goes through it.
func _stands(id: String, one: Dictionary, hard: Array, site: Node3D) -> void:
	var box: AABB = one.box
	var near := _near(hard, box.grow(0.12), one.id)
	var middle := box.get_center()
	var held := false
	var through := {}
	for x in [-0.3, 0.0, 0.3]:
		for z in [-0.3, 0.0, 0.3]:
			var spot := Vector3(middle.x + x * box.size.x, 0, middle.z + z * box.size.z)
			var foot := Vector3(spot.x, box.position.y, spot.z)
			held = held or not _hits(near, foot + Vector3(0, 0.03, 0), foot - Vector3(0, 0.05, 0)).is_empty()
			held = held or site.has_method("height") and absf(foot.y - float(site.height(foot.x, foot.z))) < 0.04
			through.merge(_hits(near, foot + Vector3(0, 0.031, 0), foot + Vector3(0, box.size.y, 0)))
	ok(through.is_empty(), "%s: %s at %s has %s through it" % [id, one.name, middle.snapped(Vector3.ONE * 0.01), through.keys()])
	if through.is_empty():
		ok(held or str(one.name).begins_with("Prop_Barrel") and box.size.y > 0.7, "%s: %s at %s hangs in the air" % [id, one.name, middle.snapped(Vector3.ONE * 0.01)])


## No edge of it, drawn a little smaller, goes through anything big.
func _fits(id: String, one: Dictionary, hard: Array) -> void:
	var box: AABB = one.box
	var middle := box.get_center()
	var near := _near(hard.filter(func(other: Dictionary) -> bool: return not Place.LOOSE.has(other.name) or (other.box as AABB).get_longest_axis_size() > 0.7), box.grow(-0.03), one.id)
	var through := {}
	if not near.is_empty():
		for part: Array in one.parts:
			var all := _faces(part[0])
			for i in range(0, all.size(), 3):
				for k in 3:
					var a: Vector3 = middle + ((part[1] as Transform3D) * all[i + k] - middle) * 0.96
					var b: Vector3 = middle + ((part[1] as Transform3D) * all[i + (k + 1) % 3] - middle) * 0.96
					var line := AABB(a, Vector3.ZERO).expand(b).grow(0.001)
					for t: Array in near:
						if not through.has(t[3]) and line.intersects(AABB(t[0], Vector3.ZERO).expand(t[1]).expand(t[2]).grow(0.001)) and Geometry3D.segment_intersects_triangle(a, b, t[0], t[1], t[2]) != null:
							through[t[3]] = a.snapped(Vector3.ONE * 0.01)
	ok(through.is_empty(), "%s: %s at %s goes through %s" % [id, one.name, one.parts[0][1].origin.snapped(Vector3.ONE * 0.01), through])


## Nothing within an arm of somebody.
func _free(id: String, who: String, foot: Vector3, hard: Array) -> void:
	var near := _near(hard, AABB(foot + Vector3(-0.65, 0.15, -0.65), Vector3(1.3, 1.5, 1.3)), -1)
	var through := {}
	for i in 12:
		var way := Vector3(sin(TAU * i / 12.0), 0, cos(TAU * i / 12.0)) * 0.36
		for high in [0.2, 0.5, 0.8, 1.1, 1.4]:
			var found := _hits(near, foot + Vector3(0, high, 0), foot + Vector3(0, high, 0) + way * 1.7)
			for what: String in found:
				if FURNITURE.any(func(part: String) -> bool: return what.begins_with(part)) or (found[what] as Vector3).distance_to(foot + Vector3(0, high, 0)) < 0.36:
					through[what] = found[what]
	ok(through.is_empty(), "%s: %s at %s has %s against them" % [id, who, foot.snapped(Vector3.ONE * 0.01), through])


## Nothing covers either end, and what carries the middle also carries the ends.
func _reads(id: String, label: Label3D, at: Transform3D, hard: Array) -> void:
	var half: float = Place._font().get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x * label.pixel_size * 0.5
	var tall := label.font_size * label.pixel_size * 0.3
	var near := _near(hard, (at * AABB(Vector3(-half, -tall, -1.0), Vector3(half * 2.0, tall * 2.0, 1.7))), -1)
	var hidden := {}
	var over := false
	var carried := not _hits(near, at * Vector3(0, 0, 0.05), at * Vector3(0, 0, -0.9)).is_empty()
	for x in [-1.0, -0.9, -0.5, 0.0, 0.5, 0.9, 1.0]:
		for y in [-tall, 0.0, tall]:
			hidden.merge(_hits(near, at * Vector3(x * half, y, 0.0), at * Vector3(x * half, y, 0.7)))
		if carried and _hits(near, at * Vector3(x * half, 0, 0.05), at * Vector3(x * half, 0, -0.9)).is_empty():
			over = true
	ok(hidden.is_empty(), "%s: the sign %s at %s, %.1f m, is covered by %s" % [id, label.text, at.origin.snapped(Vector3.ONE * 0.01), half * 2.0, hidden])
	ok(not over, "%s: the sign %s (%.1f m) is wider than what it is on" % [id, label.text, half * 2.0])
