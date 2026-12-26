extends SceneTree

## Uncharted worlds never change once players can build on them, and every one has level ground to build on and
## something under it. When PRINTS differ, do not write new ones here: read VERSIONS in game/frontier.gd first.
## Run: godot --headless --path . -s tests/run_world_print_tests.gd

const PRINTS := {
	"halcyon_w0": [63035210, 31672308, 52447080], # toxic, 1544 things
	"halcyon_w1": [54667171, 42155418, 7824315], # fungal, 1261 things
	"halcyon_w2": [41776389, 2613258, 3013307], # scorched, 1710 things
	"kestrel_w1": [52046455, 45322700, 37099814], # dunes, 1667 things
	"kestrel_w2": [42775851, 20980631, 32400826], # husk, 1216 things
	"vesper_w2": [17484210, 18127715, 64813611], # glacial, 1206 things
	"vesper_w3": [2270149, 14432743, 30132000], # shard, 1866 things
	"lumen_w1": [18582526, 18487705, 54772493], # verdant, 1366 things
}

var Galaxy: GDScript
var Riches: GDScript
var checks := 0
var failed := 0


func ok(good: bool, text: String) -> void:
	checks += 1
	if not good:
		failed += 1
		print("FAIL ", text)


func _initialize() -> void:
	await process_frame
	Galaxy = load("res://game/galaxy.gd")
	Riches = load("res://game/riches.gd")
	var samples := {} # kind -> the first world of it
	var few := 99
	for id: String in Galaxy.SITES:
		if not Galaxy.is_wild(id):
			continue
		var kind: String = Galaxy.SITES[id].wild
		if not samples.has(kind):
			samples[kind] = id
		var land: Node3D = load("res://scenes/space/planet_site.gd").new()
		land.setup(id)
		var level := 0
		for plot: Vector3 in Galaxy.Frontier.plots(id):
			var low := INF
			var high := -INF
			for i in 24:
				var way := Vector2(plot.x, plot.y) + Vector2.from_angle(i * 2.4) * plot.z * sqrt(i / 23.0) * 0.99
				var y: float = land.ground_at(way.x, way.y)
				low = minf(low, y)
				high = maxf(high, y)
			if high - low < 0.02 and low > float(land.biome.get("sea", -INF)) + 1.0:
				level += 1
		few = mini(few, level)
		ok(level == 7, "%s has %d level places of 7" % [id, level])
		for corner in [Vector2.ZERO, Vector2(-63, 14), Vector2(-60, 28), Vector2(50, 30), Vector2(0, 53), Vector2(0, 66), Vector2(30, -20)]:
			ok(absf(land.ground_at(corner.x, corner.y)) < 0.05, "%s is level round the pads, at %s" % [id, corner])
		land.free()
		var rich := 0
		for spot: Dictionary in Riches.spots(id):
			var found: Dictionary = Riches.richness(id, Vector3(spot.at.x, 5, spot.at.y))
			if float(found[spot.kind]) >= 0.5:
				rich += 1
		ok(rich >= 7, "%s has %d rich places" % [id, rich])
		ok(not str(Riches.ore_of(id)).is_empty(), "%s has a main ore" % id)
	print("every world has at least %d level places" % few)
	for id: String in Galaxy.SITES:
		if not Galaxy.is_wild(id) and str(Galaxy.SITES[id].kind) != "station":
			ok(Riches.spots(id).size() > 5 and not str(Riches.ore_of(id)).is_empty(), "%s has riches too" % id)
	for id: String in samples.values():
		await _print_of(id)
	print("%s run_world_print_tests checks=%d failed=%d" % ["OK" if failed == 0 else "FAIL", checks, failed])
	quit(0 if failed == 0 else 1)


func _print_of(id: String) -> void:
	Galaxy.put(id, Galaxy.Frontier.SPOTS[0])
	var site: Node3D = load("res://scenes/space/planet_site.gd").new()
	site.setup(id)
	root.add_child(site)
	await site.finished
	var lines := PackedStringArray()
	for z in range(-560, 561, 40):
		for x in range(-560, 561, 40):
			lines.append("%.2f" % site.ground_at(x, z))
	var ground := number(lines)
	lines.clear()
	for plot: Vector3 in Galaxy.Frontier.plots(id):
		lines.append("%.1f %.1f %.1f" % [plot.x, plot.y, plot.z])
	for spot: Dictionary in Riches.spots(id):
		lines.append("%s %.1f %.1f %.1f %.2f" % [spot.kind, spot.at.x, spot.at.y, spot.reach, spot.power])
	var riches := number(lines)
	lines.clear()
	var plots: Array = Galaxy.Frontier.plots(id)
	var blocked := 0
	for node: Node in site.find_children("*", "Node3D", true, false):
		if not (node is CollisionShape3D or node.is_in_group("resource_node") or node.is_in_group("storage_container")):
			continue
		if node is CollisionShape3D and node.shape is ConcavePolygonShape3D:
			continue # the ground
		var at: Vector3 = node.global_position - site.global_position
		lines.append("%.1f %.1f %.1f" % [at.x, at.y, at.z])
		if at.y > -20.0 and plots.any(func(plot: Vector3) -> bool: return Vector2(plot.x, plot.y).distance_to(Vector2(at.x, at.z)) < plot.z - 1.0):
			blocked += 1
	ok(blocked == 0, "%s: nothing stands on the level ground, not %d things" % [id, blocked])
	lines.sort()
	var made := [ground, riches, number(lines)]
	print("\t\"%s\": %s, # %s, %d things" % [id, made, Galaxy.SITES[id].wild, lines.size()])
	ok(PRINTS.get(id, []) == made, "%s is made as it was in version 1" % id)
	Galaxy.put(id, Vector3.INF)
	site.queue_free()
	await process_frame


func number(lines: PackedStringArray) -> int:
	return Galaxy.Frontier.number_of("\n".join(lines))
