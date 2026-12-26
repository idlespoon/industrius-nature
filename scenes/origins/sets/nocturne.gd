extends RefCounted

## Nocturne, where Ghosts begin: a dead corner between high walls where every lamp has been put out on purpose, and
## the Lender's strongbox further along the wall.

const Ground = preload("res://scenes/origins/ground.gd")
const VIOLET := Color(0.7, 0.45, 1.0)
const BOX := Vector2(-74, 66)


static func deck(place: Node3D) -> Material:
	return place.weathered(Color(0.17, 0.17, 0.215), Color(0.1, 0.1, 0.13), 0.1, 0.62, 0.3)


static func build(g: RefCounted) -> void:
	_walls(g)
	_corner(g)
	_strongbox(g)


## Tall blind walls round the back, cut with slits. Rain runs down them and one pipe glows.
static func _walls(g: RefCounted) -> void:
	var place: Node3D = g.place
	var wall: Material = place.weathered(Color(0.22, 0.215, 0.27), Color(0.12, 0.11, 0.145), 0.2, 0.55, 0.18)
	var steel: Material = place.paint(Color(0.1, 0.105, 0.13), 0.0, 0.6, 0.4)
	var lit: Material = place.paint(VIOLET, 3.0)
	for i in 7:
		var angle := deg_to_rad(-78.0 + i * 26.0)
		var out := Vector2(sin(angle), cos(angle)) * 10.6
		var tall := 4.6 + 1.7 * absf(sin(i * 2.1 + 0.4))
		var turn := -rad_to_deg(angle)
		g.box(out.x, out.y, tall * 0.5 - 0.3, Vector3(4.6, tall, 0.5), wall, turn)
		g.box(out.x * 0.975, out.y * 0.975, tall - 0.55, Vector3(4.6, 0.12, 0.12), steel, turn, false)
		for k in 3:
			g.box(out.x * 0.97, out.y * 0.97, 1.0 + k * 1.1, Vector3(3.9, 0.05, 0.06), steel, turn, false)
		if i in [1, 5]: # not on the middle wall, which carries the sign
			g.box(out.x * 0.965, out.y * 0.965, tall * 0.5, Vector3(0.09, tall * 0.8, 0.07), lit, turn, false)
	# An eye painted on the middle wall, with a line through it.
	var middle: Vector3 = g.spot(0, 10.2, 3.2)
	place.ring(middle, 0.95, 0.07, lit, Vector3(90, 0, 0), g.facing())
	place.ring(middle, 0.4, 0.07, lit, Vector3(90, 0, 0), g.facing())
	place.bar(g.spot(-1.3, 10.16, 2.2), g.spot(1.3, 10.16, 4.2), 0.1, lit)
	place.sign_text("THE BLIND SPOT", g.spot(0, 10.12, 1.6), g.facing(), 0.42, Color(0.8, 0.62, 1.0))
	place.light(g.spot(0, 7.6, 3.4), VIOLET, 2.4, 10.0)


## Cover to shoot from, and the few things Vesper owns.
static func _corner(g: RefCounted) -> void:
	var place: Node3D = g.place
	var steel: Material = place.paint(Color(0.1, 0.105, 0.13), 0.0, 0.6, 0.4)
	for x in [-3.2, 0.0, 3.2]:
		g.box(x, -2.4, 0.5, Vector3(1.9, 1.0, 0.32), steel)
		g.box(x, -2.42, 1.02, Vector3(1.9, 0.05, 0.36), place.paint(VIOLET, 1.8), 0.0, false)
	g.prop("Prop_GunRack", 8.0, -2.4, -100.0)
	g.prop("Prop_Crate_Large", -8.0, -1.6, 78.0)
	g.prop("Prop_Crate", -7.6, -4.2, 30.0)
	g.prop("Prop_Locker", 8.8, -0.3, -88.0)
	place.light(g.spot(6.2, -3.4, 2.4), Color(1.0, 0.68, 0.4), 1.5, 7.0)
	# The lamp that would light the way in, with its head smashed.
	var foot: Vector3 = g.spot(-4.2, -9.8, -0.3)
	place.tube(foot, 0.08, 4.3, steel, 0.8, true, 8)
	place.tube(foot + Vector3(0, 4.2, 0), 0.32, 0.12, steel, 0.6, false, 12)


static func _strongbox(g: RefCounted) -> void:
	var place: Node3D = g.place
	place.zone("Strongbox", Vector3(BOX.x, 0, BOX.y), 160.0)
	place.clear(BOX.x, BOX.y, 8.0)
	place.clear(-62, 74, 11.0)
	place.clear_way([Vector2(-50, 68), Vector2(-70, 68)], 7.0)
	var wall: Material = place.weathered(Color(0.13, 0.12, 0.14), Color(0.07, 0.06, 0.07), 0.2, 0.45, 0.18)
	var steel: Material = place.paint(Color(0.16, 0.165, 0.19), 0.0, 0.7, 0.32)
	var red: Material = place.paint(Color(1.0, 0.12, 0.2), 5.0)
	var foot: Vector3 = place.on(BOX.x, BOX.y)
	var turn := -70.0 # looks towards the yard
	var face := Basis(Vector3.UP, deg_to_rad(turn + 180.0))
	place.block(foot + face * Vector3(0, 1.9, -1.3), Vector3(6.4, 4.4, 1.6), wall, turn)
	place.block(foot + face * Vector3(0, 4.2, -1.1), Vector3(6.8, 0.3, 2.2), steel, turn)
	place.block(foot + face * Vector3(0, 1.25, -0.42), Vector3(1.5, 1.7, 0.4), steel, turn)
	place.block(foot + face * Vector3(0, 1.25, -0.2), Vector3(1.2, 1.4, 0.08), place.paint(Color(0.06, 0.06, 0.075), 0.0, 0.7, 0.3), turn, false)
	place.ring(foot + face * Vector3(0, 1.25, -0.14), 0.3, 0.06, steel, Vector3(90, 0, 0), turn)
	# The eye.
	place.ball(foot + face * Vector3(0, 3.1, -0.35), 0.3, steel)
	place.ball(foot + face * Vector3(0, 3.08, -0.12), 0.13, red)
	place.light(foot + face * Vector3(0, 2.9, 0.7), Color(1.0, 0.15, 0.2), 2.6, 9.0)
	place.sign_text("PROPERTY OF THE LENDER", foot + face * Vector3(0, 3.75, -0.45), turn + 180.0, 0.26, Color(1.0, 0.35, 0.45))
	place.anchor("gho_wall", foot + face * Vector3(0, 0, 0.55), turn + 180.0)
	for bit in [["Prop_Crate_Large", 5.4, 4.2, 40.0], ["Prop_Crate_Large", -4.6, 6.4, 80.0], ["Prop_Crate_Tarp", 2.0, 10.2, 10.0], ["Prop_Barrel1", 4.2, 5.4, 0.0]]:
		var at: Vector3 = foot + face * Vector3(bit[1], 0, bit[2])
		place.stand(bit[0], at.x, at.z, bit[3])
