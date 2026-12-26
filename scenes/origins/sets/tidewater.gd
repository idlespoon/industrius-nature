extends RefCounted

## Tidewater, where Medics begin: the Ward, a floor of white boards under a roof of sailcloth, and the three beds of
## people who could not be carried to it.

const Ground = preload("res://scenes/origins/ground.gd")
const MINT := Color(0.4, 1.0, 0.75)
const BEDS := [[Vector2(-7, 62), "M_Worker"], [Vector2(40, 14), "M_Adventurer"], [Vector2(-57, 22), "M_Casual_Hoodie"]]


static func deck(place: Node3D) -> Material:
	return place.weathered(Color(0.72, 0.75, 0.74), Color(0.5, 0.56, 0.56), 0.0, 0.7, 0.35)


static func build(g: RefCounted) -> void:
	_ward(g)
	_patients(g)


static func _ward(g: RefCounted) -> void:
	var place: Node3D = g.place
	var post: Material = place.weathered(Color(0.8, 0.82, 0.8), Color(0.45, 0.4, 0.34), 0.0, 0.6, 0.3)
	var cloth: Material = place.weathered(Color(0.93, 0.94, 0.9), Color(0.8, 0.86, 0.84), 0.0, 0.95, 0.12)
	var band: Material = place.paint(Color(0.1, 0.55, 0.45), 0.0, 0.0, 0.8)
	# A roof over the back half, in three sails that hang between masts.
	for i in 4:
		var x := -8.4 + i * 5.6
		for z in [1.8, 10.2]:
			place.tube(g.spot(x, z, -0.6), 0.12, 5.4 if z < 5.0 else 4.2, post, 0.8, true, 10)
	for i in 3:
		var x := -5.6 + i * 5.6
		for k in 6:
			var t := k / 5.0
			var sag := 0.55 * sin(PI * t)
			var up := lerpf(4.7, 3.5, t) - sag
			var tilt := rad_to_deg(atan2(1.2 + 0.55 * PI * cos(PI * t) * 1.0, 8.4))
			g.box(x, lerpf(2.4, 9.6, t), up, Vector3(5.5, 0.05, 1.62), cloth if k != 0 else band, 0.0, false, Vector3(-tilt, 0, 0))
	place.solid(g.spot(0, 6.0, 4.4), Vector3(16.8, 0.2, 8.4), g.facing())
	# The cross that everybody can see from the water.
	place.tube(g.spot(0, 11.8, -0.6), 0.16, 8.2, post, 0.7, true, 12)
	for size in [Vector3(2.0, 0.62, 0.2), Vector3(0.62, 2.0, 0.2)]:
		g.box(0, 11.8, 7.4, size, place.paint(MINT, 3.0), 0.0, false)
	place.light(g.spot(0, 11.0, 6.6), MINT, 1.6, 14.0, false, true)
	place.sign_text("THE WARD", g.spot(0, 1.55, 4.55), g.facing(), 0.5, Color(0.75, 1.0, 0.9), true, 5.0)
	# Beds along both sides, with a curtain between.
	for side in [-1.0, 1.0]:
		for k in 2:
			_bed(place, g.spot(side * 8.0, 4.4 + k * 2.9), g.facing(-side * 90.0), Color(0.55, 0.75, 0.8) if k == 0 else Color(0.85, 0.8, 0.65))
		g.box(side * 8.0, 5.85, 1.0, Vector3(2.0, 1.9, 0.04), cloth, 0.0, false)
	g.prop("Prop_Shelves_WideTall", 8.6, -1.0, -90.0)
	g.prop("Prop_HealthPack_Tube", 8.6, -1.4, 0.0, 1.0, Color.WHITE, 1.21)
	g.prop("Prop_Syringe", 8.6, -0.7, 40.0, 1.0, Color.WHITE, 1.21)
	g.prop("Prop_Locker", -8.8, -1.0, 90.0)
	place.light(g.spot(0, 6.0, 3.3), Color(1.0, 0.95, 0.85), 1.6, 11.0)
	# Where the charts hang.
	var foot: Vector3 = g.spot(-6.4, -5.4)
	var face := Basis(Vector3.UP, deg_to_rad(g.facing(35)))
	place.block(foot + Vector3(0, 1.35, 0), Vector3(1.8, 1.1, 0.08), post, g.facing(35))
	for x in [-0.8, 0.8]:
		place.block(foot + face * Vector3(x, 0.45, 0), Vector3(0.08, 0.9, 0.08), post, g.facing(35))
	for i in 3:
		place.block(foot + face * Vector3(-0.55 + i * 0.55, 1.35, 0.06), Vector3(0.42, 0.6, 0.02), place.paint(Color(0.96, 0.95, 0.88), 0.25, 0.0, 0.9), g.facing(35), false)
	place.anchor("med_chart", foot + face * Vector3(0, 0, 0.5), g.facing(35))


static func _bed(place: Node3D, foot: Vector3, yaw: float, blanket: Color) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	var white: Material = place.paint(Color(0.9, 0.91, 0.88), 0.0, 0.0, 0.9)
	place.block(foot + Vector3(0, 0.35, 0), Vector3(0.95, 0.18, 2.1), place.paint(Color(0.5, 0.53, 0.55), 0.0, 0.6, 0.4), yaw)
	place.block(foot + Vector3(0, 0.5, 0), Vector3(0.9, 0.16, 2.0), white, yaw, false)
	place.block(foot + turn * Vector3(0, 0.6, 0.25), Vector3(0.98, 0.1, 1.4), place.paint(blanket, 0.0, 0.0, 0.95), yaw, false)
	place.block(foot + turn * Vector3(0, 0.63, -0.75), Vector3(0.6, 0.12, 0.36), white, yaw, false)
	for x in [-0.4, 0.4]:
		for z in [-0.95, 0.95]:
			place.block(foot + turn * Vector3(x, 0.14, z), Vector3(0.06, 0.3, 0.06), white, yaw, false)


## Each lies on a stretcher under a lamp that turns green once this player has treated them.
static func _patients(g: RefCounted) -> void:
	var place: Node3D = g.place
	for i in BEDS.size():
		var spot: Vector2 = BEDS[i][0]
		place.zone("Patient%d" % i, Vector3(spot.x, 0, spot.y), 120.0)
		var foot: Vector3 = place.on(spot.x, spot.y)
		_bed(place, foot, 40.0 * i, [Color(0.8, 0.35, 0.25), Color(0.25, 0.4, 0.65), Color(0.85, 0.7, 0.3)][i])
		var turn := Basis(Vector3.UP, deg_to_rad(40.0 * i))
		place.actor("res://assets/scifi_runtime/worlds/people/%s.gltf" % BEDS[i][1], Transform3D(turn * Basis(Vector3.RIGHT, -PI * 0.5), foot + turn * Vector3(0, 0.74, 0.95)), func(body: Node3D) -> void: place.animate(body, ["Idle_Neutral", "Idle"]))
		var pole := foot + turn * Vector3(-0.8, 0, -0.9)
		place.tube(pole, 0.03, 1.9, place.paint(Color(0.7, 0.72, 0.74), 0.0, 0.7, 0.35), 1.0, false, 8)
		place.ball(pole + Vector3(0, 1.75, 0), 0.12, place.paint(Color(1.0, 0.45, 0.2), 2.0))
		g.lantern(pole + Vector3(0, 2.1, 0), "med_first", 5, i, 3, MINT, 0.14)
