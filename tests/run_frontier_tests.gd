extends SceneTree

## The uncharted systems: the same on every start, never out of reach, and never a trap for an empty tank.
## Usage: godot --headless --path . -s tests/run_frontier_tests.gd

const Galaxy = preload("res://game/galaxy.gd")
const FLOOR := 45.0 ## A docked ship is filled up to this for nothing (net/fleet.gd DOCKED_FUEL_FLOOR).
var failed := 0
var checks := 0


func ok(good: bool, text: String) -> void:
	checks += 1
	if not good:
		failed += 1
		print("FAIL ", text)


func _initialize() -> void:
	var wild := []
	var names := {}
	var kinds := {}
	for id: String in Galaxy.SITES:
		if Galaxy.is_wild(id):
			wild.append(id)
			var spec: Dictionary = Galaxy.SITES[id]
			names[spec.name] = true
			kinds[spec.wild] = int(kinds.get(spec.wild, 0)) + 1
			ok(Galaxy.site_at(spec.at) != id, "%s lies nowhere yet" % id)
	print("%d systems, %d worlds, %d names, kinds %s" % [Galaxy.SYSTEM_ORDER.size(), wild.size(), names.size(), kinds])
	ok(kinds.size() == Galaxy.Frontier.KINDS.size(), "every kind of world exists")
	ok(names.size() == wild.size(), "every world has a name of its own")
	# The same numbers give the same worlds.
	var sites := {}
	var systems := {}
	var order := []
	for id: String in Galaxy.SYSTEMS:
		if not id.begins_with("far_"): # without the worlds that chart() put there
			systems[id] = (Galaxy.SYSTEMS[id] as Dictionary).duplicate(true)
			for body: String in systems[id].bodies.keys():
				if Galaxy.is_wild(body):
					systems[id].bodies.erase(body)
					continue
				var spec: Dictionary = systems[id].bodies[body] # as it was written, before galaxy.gd stretched space
				spec.at = (spec.at as Vector3) / Galaxy.WIDE
				if not str(spec.kind) in ["belt", "station"]:
					spec.radius = float(spec.radius) / Galaxy.GROWN
	Galaxy.Frontier.chart(sites, systems, order)
	for id: String in sites:
		ok(var_to_str(sites[id]) == var_to_str(Galaxy.SITES[id]), "%s is the same when made again" % id)
	print("chart hash %d" % var_to_str(sites).hash()) # compare between computers
	var total := 0
	for id: String in Galaxy.SYSTEMS:
		var land := 0
		var bodies: Array = (Galaxy.SYSTEMS[id].bodies as Dictionary).values()
		for body: Dictionary in bodies:
			if not str(body.get("site", "")).is_empty() and str(body.kind) != "station":
				land += 1
			for other: Dictionary in bodies:
				if body != other:
					ok((body.at as Vector3).distance_to(other.at) > float(body.radius) + float(other.radius) + 100.0, "%s: %s and %s keep apart" % [id, body.name, other.name])
		total += land
		ok(land >= 3 and land <= 8, "%s has %d planets to land on, 3 to 8 wanted" % [id, land])
	var each := float(total) / Galaxy.SYSTEMS.size()
	print("%.2f planets to land on in a system" % each)
	ok(absf(each - 5.0) < 0.35, "about five planets in a system, not %.2f" % each)
	# From anywhere to anywhere on what a parked ship gets for free.
	var reached := {Galaxy.HOME_SYSTEM: true}
	var open := [Galaxy.HOME_SYSTEM]
	while not open.is_empty():
		var here: String = open.pop_back()
		for other: String in Galaxy.SYSTEMS:
			if not reached.has(other) and Galaxy.jump_cost(here, other) <= FLOOR:
				reached[other] = true
				open.append(other)
	var least := 0.0
	for id: String in Galaxy.SYSTEMS:
		ok(reached.has(id), "%s can be left with %d fuel" % [id, int(FLOOR)])
		var near := INF
		for other: String in Galaxy.SYSTEMS:
			if other != id:
				near = minf(near, Galaxy.jump_cost(id, other))
		least = maxf(least, near)
		ok((Galaxy.SYSTEMS[id].bodies as Dictionary).values().any(func(body: Dictionary) -> bool: return not str(body.get("site", "")).is_empty()), "%s has somewhere to land" % id)
	print("the loneliest star needs %d fuel to leave" % int(least))
	print("%s run_frontier_tests checks=%d failed=%d" % ["OK" if failed == 0 else "FAIL", checks, failed])
	quit(0 if failed == 0 else 1)
