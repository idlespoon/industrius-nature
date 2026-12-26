extends RefCounted

## Frosthollow, where Luminars begin: a circle of forty stones swept clean of snow, and the duelling ice north of it
## with its bell.

const Ground = preload("res://scenes/origins/ground.gd")
const BLUE := Color(0.35, 0.65, 1.0)
const FIELD := Vector2(-48, -33)
const BELL := Vector2(-59.6, -33)


static func deck(place: Node3D) -> Material:
	return place.weathered(Color(0.42, 0.46, 0.52), Color(0.3, 0.34, 0.4), 0.05, 0.7, 0.25)


static func build(g: RefCounted) -> void:
	_circle(g)
	_ice(g)


## Forty stones, one for each of them. Most are dark; the ones nearest the way in still hold light.
static func _circle(g: RefCounted) -> void:
	var place: Node3D = g.place
	var stone: Material = place.weathered(Color(0.33, 0.37, 0.43), Color(0.6, 0.68, 0.75), 0.05, 0.75, 0.3)
	var pale: Material = place.paint(Color(0.82, 0.88, 0.95), 0.0, 0.0, 0.9)
	var lit: Material = place.paint(BLUE, 3.5)
	var count := 40
	for i in count:
		var angle := TAU * (i + 0.5) / count
		if absf(wrapf(angle - PI, -PI, PI)) < 0.34:
			continue
		var out := Vector2(sin(angle), cos(angle)) * 10.5
		var back := cos(angle)
		var tall := 1.3 + maxf(0.0, back) * 2.3 + 0.25 * sin(i * 2.7)
		var turn := -rad_to_deg(angle)
		g.box(out.x, out.y, tall * 0.5 - 0.2, Vector3(0.86, tall, 0.42), stone, turn, true, Vector3(2.0 * sin(i * 1.7), 0, 3.0 * sin(i * 2.9)))
		g.box(out.x, out.y, tall - 0.17, Vector3(0.9, 0.1, 0.46), pale, turn, false, Vector3(2.0 * sin(i * 1.7), 0, 3.0 * sin(i * 2.9)))
		if i in [16, 23, 5, 34, 19, 20]:
			g.box(out.x * 0.975, out.y * 0.975, tall * 0.5, Vector3(0.07, tall * 0.55, 0.06), lit, turn, false)
	# Rings cut into the floor.
	for radius in [2.6, 5.2, 8.0]:
		place.ring(g.spot(0, 0, 0.012), radius, 0.05, place.paint(Color(0.2, 0.27, 0.36), 0.0, 0.2, 0.5))
	# The gate of two leaning stones at the back.
	for side in [-1.0, 1.0]:
		g.box(side * 1.9, 11.6, 2.6, Vector3(1.0, 6.0, 0.8), stone, 0.0, true, Vector3(0, 0, side * 9.0))
	g.box(0, 11.6, 5.6, Vector3(4.6, 0.7, 0.9), stone)
	g.box(0, 11.6, 6.0, Vector3(4.7, 0.14, 1.0), pale, 0.0, false)
	place.sign_text("BE STILL", g.spot(0, 11.1, 5.6), g.facing(), 0.42, Color(0.6, 0.82, 1.0))
	place.light(g.spot(0, 9.4, 3.0), BLUE, 2.2, 10.0)
	# Ivo's things: a broom, a kettle on a small fire, one stool.
	place.bar(g.spot(-6.9, -3.0, 0.05), g.spot(-8.1, -2.6, 1.75), 0.05, place.paint(Color(0.4, 0.28, 0.17)))
	place.tube(g.spot(-6.9, -3.0, 0.0), 0.2, 0.3, place.paint(Color(0.55, 0.42, 0.22), 0.0, 0.0, 0.95), 0.4, false, 10)
	place.tube(g.spot(-7.4, -5.0), 0.42, 0.22, stone, 0.9, true, 12)
	place.motes(g.spot(-7.4, -5.0, 0.4), Vector3(0.35, 0.4, 0.35), 14, Color(1.0, 0.55, 0.2, 1.0), 0.07, 0.8, 0.3, 4.0, 1.2)
	place.light(g.spot(-7.4, -5.0, 0.8), Color(1.0, 0.6, 0.3), 1.8, 6.0)
	place.tube(g.spot(-6.0, -6.4), 0.26, 0.45, stone, 0.9, true, 12)


## A frozen pond worn smooth, with leaning blades round it and a bell cast from a ship's hull.
static func _ice(g: RefCounted) -> void:
	var place: Node3D = g.place
	place.zone("DuellingIce", Vector3(FIELD.x, 0, FIELD.y), 190.0)
	place.clear(FIELD.x, FIELD.y, 13.0)
	place.clear(BELL.x, BELL.y, 6.0)
	place.clear_way([Vector2(-50, -13), Vector2(-49, -23)], 6.0)
	place.track([Vector2(-50.5, -13), Vector2(-49, -18), Vector2(-48, -23)], 3.6, Color(0.36, 0.56, 0.66, 0.75))
	var ice: Material = place.weathered(Color(0.42, 0.66, 0.8), Color(0.7, 0.88, 0.96), 0.15, 0.06, 0.12)
	var steel: Material = place.paint(Color(0.3, 0.34, 0.4), 0.0, 0.7, 0.35)
	var bronze: Material = place.weathered(Color(0.42, 0.3, 0.16), Color(0.24, 0.36, 0.32), 0.7, 0.4, 0.5)
	var top: float = place.terrace(FIELD.x, FIELD.y, 10.5, ice, 0.12)
	var rng := RandomNumberGenerator.new()
	rng.seed = 40
	for i in 13:
		var angle := TAU * i / 13.0 + 0.2
		if sin(angle) > 0.75 or cos(angle) < -0.85:
			continue # the way in from the circle, and the bell
		var foot := Vector3(FIELD.x + cos(angle) * 11.6, 0, FIELD.y + sin(angle) * 11.6)
		foot = place.on(foot.x, foot.z)
		var lean := Vector3(rng.randf_range(-0.25, 0.25), 1.0, rng.randf_range(-0.25, 0.25)).normalized()
		place.bar(foot - lean * 0.3, foot + lean * 1.25, 0.07, steel)
		place.bar(foot + lean * 1.25, foot + lean * 1.6, 0.11, place.paint(Color(0.16, 0.13, 0.12)))
		place.bar(foot + lean * 1.25 + Vector3(-0.2, 0, 0), foot + lean * 1.25 + Vector3(0.2, 0, 0), 0.07, steel)
	var foot: Vector3 = place.on(BELL.x - 2.0, BELL.y)
	foot.y = maxf(foot.y, top - 0.4)
	for side in [-1.0, 1.0]:
		place.block(foot + Vector3(0, 1.7, side * 1.5), Vector3(0.4, 4.2, 0.4), steel, 0.0, true, Vector3(side * -6.0, 0, 0))
	place.block(foot + Vector3(0, 3.7, 0), Vector3(0.45, 0.4, 3.6), steel)
	place.tube(foot + Vector3(0, 1.45, 0), 0.85, 1.5, bronze, 0.55, true, 28)
	place.ring(foot + Vector3(0, 1.5, 0), 0.92, 0.1, bronze)
	place.tube(foot + Vector3(0, 2.95, 0), 0.2, 0.6, steel, 1.0, false, 10)
	place.light(foot + Vector3(1.4, 2.4, 0), BLUE, 2.0, 9.0)
	place.anchor("lum_field", Vector3(FIELD.x, top, FIELD.y))
	place.anchor("lum_bell", place.on(BELL.x - 0.7, BELL.y), 90.0)
