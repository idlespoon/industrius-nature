extends SceneTree

## Buildings must not vanish while somebody can still see them. Art belongs to zones (scenes/places/place.gd), and a
## zone is hidden beyond its reach, so a piece put into the zone of the building next door goes when that one does.
## Also looks for crates and other things that stand inside a market stall, or between somebody who trades or talks
## and the person in front of them.
## Usage: ALL_ART=1 godot --headless --path . -s tests/run_sight_tests.gd [-- site ...]

const Galaxy = preload("res://game/galaxy.gd")
const TIMES_ITS_SIZE := 9.0 ## A thing this many times its own size away is small enough to go.
const ALWAYS := 25.0 ## Nothing goes nearer than this, however small.
const FAR := 100.0 ## Far enough for anything.
const SHELL := 110.0 ## From here at least, a building one can walk into is seen.
const BACKDROP := ["Berth"] ## Stars outside a window, only ever seen from the room in the same zone.
const AT_WORK := ["Prop_Chair", "Prop_Computer", "Insurgent"] ## A cook's stools, a console, and a ship whose mechanic stands under its wing.
const BUILT_IN := ["Wall", "Top", "Platform", "Door", "Column", "box", "tube", "ball", "ring", "puff", "Prop_Light", "Prop_Mug"] ## Parts of buildings and of the stalls themselves.

var failed := 0
var checks := 0


func ok(good: bool, text: String) -> void:
	checks += 1
	if not good:
		failed += 1
		print("FAIL ", text)


func _initialize() -> void:
	await process_frame
	var wanted := OS.get_cmdline_user_args()
	ok(OS.has_environment("ALL_ART"), "ALL_ART is set, or there is nothing to look at")
	for id: String in Galaxy.SITES:
		if ResourceLoader.exists("res://scenes/places/%s.tscn" % id) and (wanted.is_empty() or wanted.has(id)):
			await _check(id)
	ok(checks > 500, "there was something to look at")
	print("%s run_sight_tests checks=%d failed=%d" % ["OK" if failed == 0 else "FAIL", checks, failed])
	quit(0 if failed == 0 else 1)


func _check(id: String) -> void:
	var site: Node3D = load("res://scenes/space/%s_site.gd" % ("planet" if str(Galaxy.SITES[id].kind) == "planet" else "station")).new()
	site.setup(id)
	root.add_child(site)
	var places: Node3D = site.get_node("Places")
	places.set_process(false)
	var pieces := 0
	var things := [] # [name, box] of everything that could be in the way
	var worst := {} # zone and kind -> the piece that goes first
	for label: String in places._zones:
		var zone: Dictionary = places._zones[label]
		for job: Callable in zone.jobs:
			job.call()
		for key: String in zone.batches:
			var box: AABB = zone.batches[key].mesh.get_aabb()
			for at: Transform3D in zone.batches[key].at:
				pieces += 1
				var there := at * box
				var middle := there.get_center()
				things.append([key.get_slice(" ", 0), there])
				if middle.y < -20.0 or (BACKDROP.has(label) and middle.distance_to(zone.at) > zone.reach):
					continue # rooms below the ground are never seen from outside
				var seen: float = zone.reach - middle.distance_to(zone.at)
				var inside: bool = places.shells.any(func(shell: Dictionary) -> bool: return shell.zone != label and (shell.box as AABB).has_point(middle))
				var needed := ALWAYS if inside else clampf(there.size.length() * TIMES_ITS_SIZE, ALWAYS, FAR)
				if seen < needed:
					var short := "%s / %s" % [label, key.get_slice(" ", 0)]
					if not worst.has(short) or seen < worst[short][0]:
						worst[short] = [seen, needed, middle, (worst[short][3] if worst.has(short) else 0) + 1]
					else:
						worst[short][3] += 1
		zone.jobs.clear()
	checks += pieces
	for short: String in worst:
		var bad: Array = worst[short]
		ok(false, "%s %s at %s is gone %.0f m away, wanted %.0f (%d like it)" % [id, short, bad[2].snapped(Vector3.ONE * 0.1), bad[0], bad[1], bad[3]])
	for shell: Dictionary in places.shells:
		var outer: Dictionary = places._zones[shell.zone]
		var middle: Vector3 = shell.box.get_center()
		if middle.y < -20.0:
			continue
		var corner := 0.0
		for i in 8:
			corner = maxf(corner, (shell.box as AABB).get_endpoint(i).distance_to(outer.at))
		ok(outer.reach - corner >= SHELL, "%s building at %s (%s) is seen from %.0f m" % [id, middle, shell.zone, outer.reach - corner])
		# What stands inside must never be left in the open.
		for label: String in places._zones:
			var inner: Dictionary = places._zones[label]
			if label != shell.zone and (shell.box as AABB).grow(0.5).has_point(inner.at):
				ok(inner.at.distance_to(outer.at) + inner.reach <= outer.reach, "%s: what is in %s goes before the walls round it (%s)" % [id, label, shell.zone])
	if site.has_method("show_art"):
		site.show_art()
	for mesh: MeshInstance3D in site.find_children("*", "MeshInstance3D", true, false):
		if not places.is_ancestor_of(mesh) and mesh.mesh != null:
			things.append([_owner_of(mesh), site.global_transform.affine_inverse() * mesh.global_transform * mesh.mesh.get_aabb()])
	_in_the_way(id, places, things)
	print("%s: %d pieces, %d buildings" % [id, pieces, places.shells.size()])
	site.queue_free()
	await process_frame


## The name of the model that a mesh belongs to.
func _owner_of(mesh: Node) -> String:
	var node := mesh
	while node != null:
		if not node.scene_file_path.is_empty():
			return node.scene_file_path.get_file().get_basename()
		node = node.get_parent()
	return str(mesh.name)


func _in_the_way(id: String, places: Node3D, things: Array) -> void:
	things = things.filter(func(one: Array) -> bool: return (one[1] as AABB).get_longest_axis_size() > 0.9 and (one[1] as AABB).get_longest_axis_size() < 12.0 and not BUILT_IN.any(func(part: String) -> bool: return str(one[0]).begins_with(part)))
	for stall: Dictionary in places.stalls:
		var turn := Basis(Vector3.UP, deg_to_rad(float(stall.yaw)))
		var bad := []
		for x in [-1.2, -0.4, 0.4, 1.2]:
			for z in [-1.0, -0.3, 0.5, 1.3, 2.0]:
				for y in [0.6, 1.4]:
					for one: Array in things:
						if (one[1] as AABB).has_point(stall.at + turn * Vector3(x, y, z)) and not bad.has(one[0]):
							bad.append(one[0])
		ok(bad.is_empty(), "%s stall at %s has %s in it" % [id, stall.at.snapped(Vector3.ONE * 0.1), bad])
	for person in places.find_children("*", "Node3D", true, false).filter(func(node: Node) -> bool: return node.is_in_group("town_npc")):
		var bad := []
		for i in 8:
			var spot: Vector3 = person.position - person.basis.z * (0.5 + i * 0.2) + Vector3(0, 1.3, 0)
			for one: Array in things:
				if (one[1] as AABB).has_point(spot) and not bad.has(one[0]):
					bad.append(one[0])
		bad = bad.filter(func(what: String) -> bool: return not AT_WORK.any(func(tool: String) -> bool: return what.begins_with(tool)))
		ok(bad.is_empty(), "%s: %s has %s in front of them" % [id, person.name, bad])
