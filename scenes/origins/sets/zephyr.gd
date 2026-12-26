extends RefCounted

## Zephyr, where Pathfinders begin: a wooden stage at the edge of the village with flags of everywhere its people
## have been, and Pell's long glass, which looks at one star only.

const Ground = preload("res://scenes/origins/ground.gd")
const GOLD := Color(1.0, 0.82, 0.3)


static func deck(place: Node3D) -> Material:
	return place.weathered(Color(0.44, 0.3, 0.19), Color(0.3, 0.2, 0.13), 0.0, 0.85, 0.5)


static func build(g: RefCounted) -> void:
	var place: Node3D = g.place
	var timber: Material = place.weathered(Color(0.36, 0.23, 0.14), Color(0.22, 0.14, 0.09), 0.0, 0.85, 0.3)
	var brass: Material = place.paint(Color(0.72, 0.5, 0.22), 0.0, 0.85, 0.32)
	var cloth := [Color(0.86, 0.32, 0.16), Color(0.95, 0.88, 0.74), Color(0.16, 0.46, 0.55), Color(0.95, 0.66, 0.2)]
	# Masts with signal flags, and lines between them.
	var tips: Array[Vector3] = []
	for i in 6:
		var angle := deg_to_rad(-112.0 + i * 44.8)
		var out := Vector2(sin(angle), cos(angle)) * 10.2
		var tall := 5.6 + (1.8 if i in [2, 3] else 0.0)
		place.tube(g.spot(out.x, out.y, -0.8), 0.13, tall + 0.8, timber, 0.6, true, 10)
		place.ball(g.spot(out.x, out.y, tall + 0.1), 0.14, brass)
		tips.append(g.spot(out.x, out.y, tall))
	for i in 5:
		place.cable(tips[i], tips[i + 1], 0.7, 0.03, Color(0.5, 0.4, 0.28))
		for k in 7:
			var t := (k + 1) / 8.0
			var at := tips[i].lerp(tips[i + 1], t) - Vector3(0, 0.7 * 4.0 * t * (1.0 - t) + 0.3, 0)
			var along := tips[i + 1] - tips[i]
			place.block(at, Vector3(0.5, 0.5, 0.03), place.paint(cloth[(i + k) % 4], 0.0, 0.0, 0.9), rad_to_deg(atan2(-along.z, along.x)), false)
	# The way out at the back: a springboard over nothing in particular.
	g.box(0, 12.6, -0.06, Vector3(1.5, 0.12, 4.6), timber)
	g.box(0, 10.6, 4.6, Vector3(5.6, 0.85, 0.14), timber, 0.0, false)
	for x in [-2.7, 2.7]:
		place.bar(g.spot(x, 10.6, -0.3), g.spot(x, 10.6, 5.0), 0.15, timber, true)
	place.sign_text("THE JUMPING-OFF", g.spot(0, 10.5, 4.62), g.facing(), 0.52, Color(1.0, 0.85, 0.5), true, 5.2)
	# Low walls to vault, and boxes to leap from.
	for bit in [[-8.6, -1.2, 1.0, 80.0], [8.6, -1.2, 1.0, 100.0]]:
		g.box(bit[0], bit[1], bit[2] * 0.5, Vector3(2.4, bit[2], 0.4), timber, bit[3])
	g.box(-8.0, -4.6, 0.6, Vector3(1.5, 1.2, 1.5), timber, 30.0)
	g.box(-8.0, -4.6, 1.22, Vector3(1.6, 0.06, 1.6), place.paint(GOLD, 1.5), 30.0, false)
	g.prop("Prop_Chair", 7.6, -4.4, -120.0)
	g.prop("Prop_Crate_Tarp", 8.6, 1.4, 70.0)
	# The long glass on its stand.
	var foot: Vector3 = g.spot(6.2, -6.6)
	place.tube(foot, 0.34, 0.14, brass, 0.8, false, 20)
	for i in 3:
		var way := Vector3(cos(TAU * i / 3.0), 0, sin(TAU * i / 3.0))
		place.bar(foot + way * 0.55, foot + Vector3(0, 1.35, 0), 0.06, timber)
	place.solid_round(foot, 0.4, 1.5)
	var up := (Vector3(0.45, 0.62, -0.64)).normalized()
	place.bar(foot + Vector3(0, 1.4, 0) - up * 0.75, foot + Vector3(0, 1.4, 0) + up * 0.7, 0.15, brass)
	place.bar(foot + Vector3(0, 1.4, 0) + up * 0.7, foot + Vector3(0, 1.4, 0) + up * 1.6, 0.21, brass)
	var back := Vector3(-up.x, 0, -up.z).normalized()
	place.anchor("sco_glass", foot + back * 0.9, rad_to_deg(atan2(back.x, back.z)) + 180.0)
	place.light(g.spot(0, 2.0, 4.0), Color(1.0, 0.82, 0.55), 1.8, 12.0, false, true)
