extends RefCounted

## Rustfall, where Drifters begin: Bo Tarrant's yard, made of the nine ships he did not quite land, and the wrecks
## south-west of it that he sends people to.

const Ground = preload("res://scenes/origins/ground.gd")


static func deck(place: Node3D) -> Material:
	return place.weathered(Color(0.4, 0.29, 0.21), Color(0.3, 0.17, 0.11), 0.25, 0.75, 0.4)


static func build(g: RefCounted) -> void:
	_wings(g)
	_workbench(g)
	_wrecks(g)


## Wings, fins and hull plates of nine ships stand round the yard, each with its number painted on.
const SHAPES := [
	# A swept wing on its root, a tail fin, a square hull plate with a torn corner, a wing tip.
	[Vector2(-1.6, 0), Vector2(1.6, 0), Vector2(1.5, 0.9), Vector2(0.5, 3.1), Vector2(-0.35, 3.3), Vector2(-1.0, 1.7), Vector2(-1.55, 1.2)],
	[Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(1.25, 0.7), Vector2(1.2, 2.9), Vector2(0.35, 3.0), Vector2(-0.6, 1.5), Vector2(-1.45, 0.9)],
	[Vector2(-1.7, 0), Vector2(1.7, 0), Vector2(1.7, 1.7), Vector2(1.15, 1.95), Vector2(1.25, 2.4), Vector2(0.55, 2.75), Vector2(-1.55, 2.75), Vector2(-1.7, 2.6)],
	[Vector2(-1.7, 0), Vector2(1.55, 0), Vector2(1.7, 1.1), Vector2(1.4, 2.1), Vector2(0.4, 2.45), Vector2(-1.2, 2.2), Vector2(-1.6, 1.4)],
]


static func _wings(g: RefCounted) -> void:
	var place: Node3D = g.place
	var paints := [Color(0.62, 0.58, 0.53), Color(0.5, 0.3, 0.17), Color(0.27, 0.36, 0.38), Color(0.6, 0.47, 0.24), Color(0.45, 0.17, 0.12)]
	var marks := [Color(0.62, 0.2, 0.12), Color(0.85, 0.8, 0.7), Color(0.8, 0.5, 0.16), Color(0.16, 0.2, 0.22), Color(0.88, 0.82, 0.7)]
	var steel: Material = place.paint(Color(0.2, 0.18, 0.17), 0.0, 0.5, 0.5)
	var seam: Material = place.paint(Color(0.1, 0.085, 0.08), 0.0, 0.3, 0.7)
	for i in 9:
		var angle := deg_to_rad(-128.0 + i * 32.0)
		var out := Vector2(sin(angle), cos(angle)) * 10.4
		var turn := -rad_to_deg(angle)
		var scale := 0.95 + 0.22 * absf(sin(i * 1.9)) + (0.45 if i == 4 else 0.0)
		var base: Color = paints[i % 5]
		var skin: Material = place.weathered(base, base.lerp(Color(0.3, 0.17, 0.1), 0.6), 0.4, 0.55, 0.9)
		var stripe: Material = place.weathered(marks[i % 5], (marks[i % 5] as Color).lerp(base, 0.6), 0.2, 0.7, 1.1)
		var tilt := Vector3(-6.0 - 5.0 * sin(i * 2.3), 0, 5.0 * sin(i * 3.1))
		var mirror := -1.0 if i % 2 == 1 else 1.0
		var outline := PackedVector2Array()
		var tall := 0.0
		for p: Vector2 in SHAPES[i % 4]:
			outline.append(Vector2(p.x * mirror, p.y) * scale)
			tall = maxf(tall, p.y * scale)
		var foot := -0.3
		g.plate(out.x, out.y, foot, outline, 0.16, skin, turn, tilt)
		# What stops people and shots: a slab a little narrower than the drawn piece.
		place.solid(g.spot(out.x, out.y, foot + tall * 0.42), Vector3(2.9 * scale, tall * 0.84, 0.24), g.facing(turn), tilt)
		var frame: Transform3D = place.pose(g.spot(out.x, out.y, foot), g.facing(turn), 1.0, tilt)
		# Which side of the plate looks into the yard.
		var middle: Vector3 = g.spot(0, 0, foot)
		var face := signf((middle - frame.origin).dot(frame.basis.z))
		for k in 2: # a stripe of the old owner's colours, cut to the outline
			var low := tall * (0.44 if k == 0 else 0.56)
			var band := Geometry2D.intersect_polygons(outline, PackedVector2Array([Vector2(-3, low), Vector2(3, low + 0.5 * mirror), Vector2(3, low + 0.5 * mirror + (0.24 if k == 0 else 0.07) * scale), Vector2(-3, low + (0.24 if k == 0 else 0.07) * scale)]))
			for piece: PackedVector2Array in band:
				g.plate(out.x, out.y, foot, piece, 0.176, stripe, turn, tilt)
		for y in [0.3, 0.68]: # seams between the panels
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(outline, PackedVector2Array([Vector2(-3, tall * y), Vector2(3, tall * y), Vector2(3, tall * y + 0.03), Vector2(-3, tall * y + 0.03)])):
				g.plate(out.x, out.y, foot, piece, 0.172, seam, turn, tilt)
		for x in [-0.62, 0.55]:
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(outline, PackedVector2Array([Vector2(x * scale, 0), Vector2(x * scale + 0.03, 0), Vector2(x * scale + 0.03, tall), Vector2(x * scale, tall)])):
				g.plate(out.x, out.y, foot, piece, 0.171, seam, turn, tilt)
		for x in [-1.05, -0.05, 1.0]: # the stumps of its spars, at the foot
			place.bar(frame * Vector3(x * scale, 0.15, face * 0.02), frame * Vector3(x * scale, 0.75, face * 0.13), 0.13, steel)
		place.bar(frame * Vector3(0, tall * 0.62, -face * 0.1), g.spot(out.x * 1.26, out.y * 1.26, -0.8), 0.12, steel)
		place.sign_text(str(i + 1), frame * Vector3(0.47 * scale, tall * 0.24, face * 0.14), g.facing(turn), 0.62, Color(0.95, 0.9, 0.8), false)
	# The nose of the ninth one, which he sleeps in, over the back of the yard.
	place.art("kenney/craft_cargoB", place.pose(g.spot(0.0, 14.6, -0.9), g.facing(205), 2.6, Vector3(14, 0, 9)), Color(0.8, 0.72, 0.62))
	place.solid(g.spot(0.0, 14.6, 1.2), Vector3(6.4, 4.0, 5.4), g.facing(25))
	g.box(0, 9.86, 4.35, Vector3(7.2, 1.0, 0.1), place.weathered(Color(0.3, 0.2, 0.14), Color(0.2, 0.13, 0.09), 0.1, 0.8, 0.8), 0.0, false)
	place.sign_text("LOST AND FOUND", g.spot(0, 9.7, 4.35), g.facing(), 0.72, Color(1.0, 0.8, 0.45), true, 7.0)
	place.bar(g.spot(-3.8, 9.9, 3.9), g.spot(3.8, 9.9, 3.9), 0.12, steel)
	for x in [-3.8, 3.8]:
		place.bar(g.spot(x, 9.9, -0.2), g.spot(x, 9.9, 4.9), 0.16, steel, true)
	for i in 14:
		var t := i / 13.0
		var at: Vector3 = g.spot(lerpf(-9.0, 9.0, t), 6.2 - 6.0 * absf(t - 0.5), 4.3 - 1.1 * sin(PI * t))
		place.ball(at, 0.08, place.paint([Color(1.0, 0.7, 0.35), Color(0.9, 0.35, 0.2), Color(0.4, 0.85, 0.9)][i % 3], 4.0))
	place.cable(g.spot(-9.0, 3.2, 4.4), g.spot(9.0, 3.2, 4.4), 1.0, 0.03)
	place.light(g.spot(0, 3.0, 3.6), Color(1.0, 0.75, 0.45), 2.0, 12.0, false, true)


static func _workbench(g: RefCounted) -> void:
	var place: Node3D = g.place
	g.prop("Prop_Desk_L", 7.4, -3.6, 118.0)
	g.prop("Prop_Shelves_WideTall", 9.1, -0.6, -92.0)
	g.prop("Prop_Crate_Tarp", -7.8, -3.0, 40.0)
	g.prop("Prop_Barrel1", -8.8, -1.2)
	g.prop("Prop_Barrel1", -8.2, -0.5, 30.0)
	g.prop("Prop_Chair", 5.6, -3.4, -60.0)
	# The radio: a set as big as a cupboard, with an aerial made of a fork and half a fence.
	var foot: Vector3 = g.spot(5.4, -6.9)
	var case: Material = place.weathered(Color(0.2, 0.3, 0.27), Color(0.36, 0.25, 0.16), 0.3, 0.6, 0.6)
	var dark: Material = place.paint(Color(0.06, 0.06, 0.065), 0.0, 0.4, 0.5)
	place.block(foot + Vector3(0, 0.7, 0), Vector3(1.3, 1.4, 0.7), case, g.facing(-30))
	var face := Basis(Vector3.UP, deg_to_rad(g.facing(150)))
	place.block(foot + face * Vector3(0, 0.95, 0.36), Vector3(1.0, 0.46, 0.05), dark, g.facing(150), false)
	for i in 3:
		place.tube(foot + face * Vector3(-0.32 + i * 0.32, 0.42, 0.38), 0.08, 0.1, dark, 1.0, false, 12)
	place.bar(foot + Vector3(0, 1.4, 0), foot + Vector3(0.1, 5.2, 0), 0.06, dark)
	for i in 4:
		place.bar(foot + face * Vector3(-0.7, 3.4 + i * 0.45, 0), foot + face * Vector3(0.7, 3.4 + i * 0.45, 0), 0.04, dark)
	place.anchor("sur_radio", foot + face * Vector3(0, 0, 0.75), g.facing(150))
	g.moving(foot + face * Vector3(0, 0.95, 0.4), g.facing(150), ["sur_first", 8], {"path": "Lit", "property": "visible", "to": true, "seconds": 0.1, "sound": "computerNoise_002"}, func(node: Node3D) -> void:
		var lit := Node3D.new()
		lit.name = "Lit"
		lit.visible = false
		node.add_child(lit)
		Ground.mesh(lit, Ground.box_mesh(Vector3(0.9, 0.36, 0.02)), place.paint(Color(1.0, 0.66, 0.28), 3.0), Vector3.ZERO)
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.7, 0.35)
		lamp.light_energy = 1.4
		lamp.omni_range = 4.0
		lit.add_child(lamp))


static func _wrecks(g: RefCounted) -> void:
	var place: Node3D = g.place
	place.zone("Heaps", Vector3(-61, 0, 76), 190.0)
	place.clear(-60, 78, 12.0)
	place.clear_way([Vector2(-45, 56), Vector2(-58, 58), Vector2(-60, 70)], 6.0)
	place.track([Vector2(-44, 53), Vector2(-53, 58), Vector2(-59, 70)], 3.6, Color(0.5, 0.26, 0.15, 0.7))
	for spot in [[-58, 56], [-74, 80], [-56, 92]]:
		place.clear(spot[0], spot[1], 7.0)
	place.stand("Prop_Crate_Tarp", -71.4, 83.4, 30)
	place.stand("Prop_Crate", -76.8, 77.0, 70)
	place.stand("Prop_Barrel1", -55.4, 54.0, 10)
	# The nest: burrows in the sand with rims of what they have dragged home.
	var earth: Material = place.weathered(Color(0.42, 0.22, 0.13), Color(0.54, 0.32, 0.2), 0.0, 0.95, 0.3)
	var hole: Material = place.paint(Color(0.01, 0.006, 0.004), 0.0, 0.0, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 44
	for hill in [[-65.5, 71, 1.5], [-54.5, 82.5, 1.2], [-66, 84, 1.0]]:
		var foot: Vector3 = place.on(hill[0], hill[1])
		place.tube(foot - Vector3(0, 0.6, 0), hill[2] * 1.9, 1.25, earth, 0.5, true, 18)
		place.tube(foot + Vector3(0, 0.62, 0), hill[2] * 0.8, 0.05, hole, 1.0, false, 18)
		for i in 7:
			var way: Vector2 = Vector2.from_angle(rng.randf() * TAU) * (hill[2] * 1.9 + rng.randf_range(0.3, 1.1))
			place.prop(["Prop_Mug", "Pickup_Jar", "Prop_Clamp"][i % 3], place.on(hill[0] + way.x, hill[1] + way.y), rng.randf() * 360.0, 1.0)
