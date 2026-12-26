extends RefCounted

## Industria Valley, where Engineers begin: Odile's proving floor, and Pump Two west of it.

const Ground = preload("res://scenes/origins/ground.gd")
const AMBER := Color(1.0, 0.7, 0.25)
const PUMP := Vector2(-84, 60)


static func deck(place: Node3D) -> Material:
	return place.weathered(Color(0.32, 0.34, 0.36), Color(0.22, 0.2, 0.18), 0.5, 0.55, 0.3)


static func build(g: RefCounted) -> void:
	_floor(g)
	_pump(g)


static func _floor(g: RefCounted) -> void:
	var place: Node3D = g.place
	var steel: Material = place.weathered(Color(0.55, 0.4, 0.12), Color(0.34, 0.2, 0.1), 0.4, 0.6, 0.3)
	var dark: Material = place.paint(Color(0.1, 0.105, 0.115), 0.0, 0.6, 0.45)
	# A gantry crane over the back, with something half built hanging from it.
	for side in [-1.0, 1.0]:
		for z in [4.0, 9.4]:
			g.box(side * 8.4, z, 2.7, Vector3(0.42, 6.0, 0.42), steel)
		place.bar(g.spot(side * 8.4, 3.4, 5.7), g.spot(side * 8.4, 10.0, 5.7), 0.4, steel)
		place.bar(g.spot(side * 8.4, 4.0, 1.0), g.spot(side * 8.4, 9.4, 4.8), 0.14, dark)
		place.bar(g.spot(side * 8.4, 9.4, 1.0), g.spot(side * 8.4, 4.0, 4.8), 0.14, dark)
	place.bar(g.spot(-8.6, 8.6, 6.05), g.spot(8.6, 8.6, 6.05), 0.5, steel)
	g.box(2.4, 8.6, 5.6, Vector3(1.1, 0.5, 0.9), dark, 0.0, false)
	for x in [2.1, 2.7]:
		place.bar(g.spot(x, 8.6, 5.4), g.spot(x, 8.6, 4.3), 0.04, dark)
	place.art("kenney/turret_double", place.pose(g.spot(2.4, 8.6, 3.0), g.facing(30), 1.6), Color(0.85, 0.8, 0.7))
	place.sign_text("THE PROVING FLOOR", g.spot(0, 8.3, 6.05), g.facing(), 0.36, Color(1.0, 0.85, 0.5), true, 6.0)
	# Benches, drawers, coils of cable, and a wall of tools.
	g.prop("Prop_Desk_L", 7.6, -2.6, 115.0)
	g.prop("Prop_Computer", 7.2, 0.6, -90.0)
	g.prop("Prop_Shelves_WideTall", -8.9, -0.8, 90.0)
	g.prop("Prop_Shelves_WideTall", -8.9, 1.6, 90.0)
	g.prop("Prop_Crate_Large", -7.4, -4.2, 38.0)
	g.prop("Prop_Barrel_Large", 9.0, 1.9)
	for i in 5:
		place.ring(g.spot(-8.2, 3.4, 0.1 + i * 0.11), 0.42 - 0.02 * (i % 2), 0.12, place.paint([Color(0.7, 0.25, 0.1), Color(0.08, 0.08, 0.09)][i % 2], 0.0, 0.0, 0.7))
	# What the first try of everything looks like.
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	for i in 9:
		var at := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.2, 1.1)
		g.box(5.6 + at.x, 10.4 + at.y * 0.5, 0.15 + rng.randf() * 0.5, Vector3(rng.randf_range(0.3, 0.9), rng.randf_range(0.1, 0.5), rng.randf_range(0.2, 0.6)), steel if i % 3 == 0 else dark, rng.randf() * 180.0, false, Vector3(rng.randf() * 40.0, 0, rng.randf() * 40.0))
	place.light(g.spot(0, 6.0, 4.6), Color(1.0, 0.85, 0.6), 2.0, 13.0, false, true)
	place.motes(g.spot(7.4, -2.6, 1.1), Vector3(0.4, 0.4, 0.4), 16, Color(1.0, 0.8, 0.4, 1.0), 0.035, -0.6, 0.6, 5.0, 0.7)


static func _pump(g: RefCounted) -> void:
	var place: Node3D = g.place
	place.zone("PumpTwo", Vector3(PUMP.x, 0, PUMP.y), 190.0)
	place.clear(PUMP.x, PUMP.y, 14.0)
	place.clear_way([Vector2(-70, 60), Vector2(-80, 60)], 6.0)
	place.track([Vector2(-70, 58), Vector2(-76, 60), Vector2(-81, 61)], 3.0, Color(0.36, 0.3, 0.22, 0.7))
	var case: Material = place.weathered(Color(0.2, 0.34, 0.36), Color(0.36, 0.24, 0.16), 0.45, 0.55, 0.35)
	var dark: Material = place.paint(Color(0.1, 0.105, 0.115), 0.0, 0.6, 0.45)
	var foot: Vector3 = place.on(PUMP.x - 2.6, PUMP.y)
	place.tube(foot - Vector3(0, 0.8, 0), 2.7, 1.0, place.weathered(Color(0.4, 0.41, 0.42), Color(0.27, 0.27, 0.26), 0.0, 0.9, 0.3), 1.0, true, 28)
	place.tube(foot + Vector3(-0.7, 0.2, 0), 1.05, 2.4, case, 1.0, true, 24)
	place.tube(foot + Vector3(-0.7, 2.6, 0), 1.1, 0.5, dark, 0.55, true, 24)
	for y in [0.5, 1.4, 2.3]:
		place.ring(foot + Vector3(-0.7, y, 0), 1.08, 0.12, dark)
	place.bar(foot + Vector3(-0.7, 1.0, -0.9), foot + Vector3(-0.7, 1.0, -9.0), 0.5, case, true)
	place.bar(foot + Vector3(-0.7, 1.0, 0.9), foot + Vector3(-0.7, 1.0, 7.0), 0.5, case, true)
	for z in [-8.6, -4.6, 4.2, 6.8]:
		var under: Vector3 = place.on(PUMP.x - 3.3, PUMP.y + z)
		place.block(Vector3(under.x, (under.y + foot.y + 0.8) * 0.5, under.z), Vector3(0.3, maxf(0.4, foot.y + 0.8 - under.y), 0.3), dark)
	# The meter, towards the yard.
	place.block(foot + Vector3(1.0, 0.95, 0), Vector3(0.5, 1.5, 1.1), dark)
	place.block(foot + Vector3(1.27, 1.25, 0), Vector3(0.03, 0.5, 0.8), place.paint(AMBER, 2.2), 0.0, false)
	place.sign_text("2", foot + Vector3(0.42, 2.05, 0), 90.0, 0.9, Color(0.95, 0.95, 0.9), false)
	place.light(foot + Vector3(2.2, 2.4, 0), AMBER, 2.2, 9.0)
	place.anchor("bld_pump", Vector3(foot.x + 2.95, place.on(foot.x + 2.95, foot.z).y, foot.z), 90.0)
	g.moving(foot + Vector3(-0.7, 3.3, 0), 0.0, ["bld_first", 8], {"path": "Lit", "property": "visible", "to": true, "seconds": 0.1, "sound": "engineCircular_002"}, func(node: Node3D) -> void:
		var lit := Node3D.new()
		lit.name = "Lit"
		lit.visible = false
		node.add_child(lit)
		var wheel := Node3D.new()
		lit.add_child(wheel)
		for i in 3:
			Ground.mesh(wheel, Ground.box_mesh(Vector3(2.0, 0.08, 0.24)), place.paint(AMBER, 1.6), Vector3.ZERO).rotation.y = TAU * i / 6.0
		wheel.create_tween().set_loops().tween_property(wheel, "rotation:y", TAU, 1.1).from(0.0))
