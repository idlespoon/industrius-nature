extends RefCounted

## Cinder, where Vanguards begin: the Watch's yard in front of an old blast door, and Air Shaft Two west of the pads.

const Ground = preload("res://scenes/origins/ground.gd")
const PINS := 19
const SHAFT := Vector2(-78, 47)
## Where one stands to hold it.
const HOLD := Vector2(-67, 47)


static func deck(place: Node3D) -> Material:
	return place.weathered(Color(0.2, 0.2, 0.215), Color(0.34, 0.27, 0.21), 0.35, 0.65, 0.35)


static func build(g: RefCounted) -> void:
	_bulkhead(g)
	_roll_call(g)
	_corner(g)
	_shaft(g)


## The blast door of the first mine, carried up here when the mine was closed. The yard is named after it.
static func _bulkhead(g: RefCounted) -> void:
	var place: Node3D = g.place
	var iron: Material = place.weathered(Color(0.24, 0.215, 0.2), Color(0.42, 0.24, 0.14), 0.45, 0.6, 0.5)
	var dark: Material = place.paint(Color(0.075, 0.08, 0.09), 0.0, 0.5, 0.5)
	var yellow: Material = place.paint(Color(0.85, 0.52, 0.08), 0.0, 0.1, 0.6)
	var lit: Material = place.paint(g.color, 4.0)
	# Two leaves that meet in the middle, in a frame as thick as a person is tall.
	for side in [-1.0, 1.0]:
		g.box(side * 1.72, 10.3, 2.35, Vector3(3.3, 4.7, 0.5), iron)
		g.box(side * 1.72, 9.98, 1.0, Vector3(2.7, 0.28, 0.2), dark, 0.0, false)
		g.box(side * 1.72, 9.98, 3.6, Vector3(2.7, 0.28, 0.2), dark, 0.0, false)
		g.box(side * 3.85, 10.3, 2.75, Vector3(1.0, 5.6, 1.5), dark)
		g.box(side * 3.85, 9.5, 2.75, Vector3(0.14, 4.6, 0.08), lit, 0.0, false)
		for i in 3:
			g.box(side * (3.05 - i * 0.02), 10.0, 1.1 + i * 1.2, Vector3(0.34, 0.5, 0.34), dark, 0.0, false)
		# Struts that hold it up from behind, and wings of plate that stop stray shots.
		place.bar(g.spot(side * 3.6, 10.9, 4.4), g.spot(side * 3.9, 13.2, -1.2), 0.32, dark, true)
		for i in 2:
			var out: float = side * (5.6 + i * 2.1)
			g.box(out, 9.35 - i * 1.35, 1.15 - i * 0.12, Vector3(2.2, 2.5 - i * 0.3, 0.22), iron, side * -(22.0 + i * 16.0))
			g.box(out, 9.2 - i * 1.35, 2.3 - i * 0.28, Vector3(2.2, 0.12, 0.3), yellow, side * -(22.0 + i * 16.0), false)
	g.box(0, 10.3, 5.75, Vector3(8.7, 0.95, 1.5), dark)
	for i in 8:
		g.box(-3.5 + i, 9.52, 5.4, Vector3(0.42, 0.12, 0.06), yellow if i % 2 == 0 else dark, 0.0, false, Vector3(0, 0, 0))
	place.sign_text("THE BULKHEAD", g.spot(0, 9.52, 5.82), g.facing(), 0.62, Color(1.0, 0.72, 0.38), true, 7.6)
	# The wheel that opened it. Somebody has scratched a line through every tenth year.
	place.ring(g.spot(0, 9.96, 2.35), 0.78, 0.12, yellow, Vector3(90, 0, 0), g.facing())
	place.tube(g.spot(0, 9.97, 2.2), 0.2, 0.3, dark, 1.0, false, 14)
	for i in 3:
		var way := Vector2.from_angle(TAU * i / 6.0) * 0.72
		place.bar(g.spot(way.x, 9.96, 2.35 + way.y), g.spot(-way.x, 9.96, 2.35 - way.y), 0.09, yellow)
	place.light(g.spot(0, 8.6, 5.0), Color(1.0, 0.78, 0.55), 2.2, 10.0)


## Nineteen lamps for nineteen people. One is lit. The second lights for whoever becomes the second.
static func _roll_call(g: RefCounted) -> void:
	var place: Node3D = g.place
	var dark: Material = place.paint(Color(0.075, 0.08, 0.09), 0.0, 0.5, 0.5)
	var out: Material = place.paint(Color(0.2, 0.17, 0.14), 0.0, 0.3, 0.4)
	var x := -7.0
	var ahead := -4.3
	var turn := 52.0
	var face := Basis(Vector3.UP, deg_to_rad(g.facing(turn)))
	var middle: Vector3 = g.spot(x, ahead, 0.0)
	place.block(middle + Vector3(0, 1.35, 0), Vector3(3.2, 1.5, 0.16), dark, g.facing(turn))
	for side in [-1.0, 1.0]:
		place.block(middle + face * Vector3(side * 1.35, 0.4, 0), Vector3(0.14, 1.0, 0.14), dark, g.facing(turn))
	place.sign_text("THE WATCH", middle + face * Vector3(0, 1.88, 0.1), g.facing(turn), 0.2, Color(1.0, 0.75, 0.45))
	for i in range(2, PINS):
		var at := Vector3(-1.2 + (i % 7) * 0.4, 1.6 - (i / 7) * 0.32, 0.1)
		place.ball(middle + face * at, 0.065, out)
	place.ball(middle + face * Vector3(-1.2, 1.6, 0.1), 0.075, place.paint(Color(1.0, 0.62, 0.25), 6.0))
	g.moving(middle + face * Vector3(-0.8, 1.6, 0.1), g.facing(turn), ["van_watch", 99], {"path": "Lamp", "property": "visible", "to": true, "seconds": 0.1, "sound": "forceField_001"}, func(node: Node3D) -> void:
		var ball := SphereMesh.new()
		ball.radius = 0.075
		ball.height = 0.15
		Ground.mesh(node, ball, out, Vector3.ZERO)
		var lamp := Node3D.new()
		lamp.name = "Lamp"
		lamp.visible = false
		node.add_child(lamp)
		var lit := Ground.mesh(lamp, ball, place.paint(Color(1.0, 0.62, 0.25), 6.0), Vector3.ZERO)
		lit.scale = Vector3.ONE * 1.1)


## Where Hedda keeps what is left of the Watch: a bench, a stove, one bunk that is slept in.
static func _corner(g: RefCounted) -> void:
	var place: Node3D = g.place
	g.prop("Prop_GunRack", -8.6, 1.2, 96.0)
	g.prop("Prop_Locker", -9.0, -1.0, 86.0)
	g.prop("Prop_Crate_Tarp", 7.6, -4.6, 24.0)
	g.prop("Prop_Crate", 8.6, -2.6, 60.0)
	g.prop("Prop_Barrel1", 8.9, -1.1, 0.0)
	g.prop("Prop_Ammo_Closed", 8.6, -2.6, 20.0, 1.0, Color.WHITE, 1.5)
	place.light(g.spot(-6.4, -2.6, 2.6), Color(1.0, 0.75, 0.5), 1.8, 8.0, false, true)
	for x in [-9.6, 9.6]:
		var foot: Vector3 = g.spot(x, 3.6)
		var steel: Material = place.paint(Color(0.13, 0.14, 0.16), 0.0, 0.5, 0.5)
		place.tube(foot, 0.1, 5.4, steel, 0.7, true, 10)
		var head: Vector3 = g.spot(x * 0.93, 3.6, 5.3)
		place.block(head, Vector3(0.9, 0.5, 0.3), steel, g.facing(-90.0 * signf(x)), false, Vector3(28, 0, 0))
		place.light(head - Vector3(0, 0.3, 0), Color(1.0, 0.9, 0.78), 2.4, 13.0, false, true)


## An air shaft of the deep mine: a steel collar with its grate bent upward from below. The lid drops once the
## player has sent it down.
static func _shaft(g: RefCounted) -> void:
	var place: Node3D = g.place
	place.zone("AirShaft", Vector3(SHAFT.x, 0, SHAFT.y), 190.0)
	place.clear(SHAFT.x, SHAFT.y, 7.0)
	place.clear(HOLD.x, HOLD.y, 13.0)
	place.clear_way([Vector2(-44, 48), Vector2(-56, 48)], 7.0)
	place.track([Vector2(-43, 46), Vector2(-54, 46), HOLD], 4.0, Color(0.23, 0.225, 0.22, 0.75))
	var iron: Material = place.weathered(Color(0.3, 0.27, 0.24), Color(0.44, 0.25, 0.14), 0.45, 0.6, 0.5)
	var dark: Material = place.paint(Color(0.075, 0.08, 0.09), 0.0, 0.5, 0.5)
	var hole: Material = place.paint(Color(0.004, 0.004, 0.005), 0.0, 0.0, 1.0)
	var yellow: Material = place.paint(Color(0.85, 0.52, 0.08), 0.0, 0.1, 0.6)
	var red: Material = place.paint(Color(1.0, 0.16, 0.06), 5.0)
	var foot: Vector3 = place.on(SHAFT.x, SHAFT.y)
	place.solid_round(foot - Vector3(0, 1.0, 0), 2.75, 1.95)
	for i in 16:
		var angle := TAU * i / 16.0
		var out := Vector3(cos(angle), 0, sin(angle))
		place.block(foot + out * 2.5 + Vector3(0, 0.2, 0), Vector3(1.08, 1.5, 0.5), iron, rad_to_deg(-angle) + 90.0, false)
		place.block(foot + out * 2.5 + Vector3(0, 0.98, 0), Vector3(1.1, 0.1, 0.62), yellow if i % 2 == 0 else dark, rad_to_deg(-angle) + 90.0, false)
	place.tube(foot + Vector3(0, 0.28, 0), 2.32, 0.04, hole, 1.0, false, 32)
	# What is left of the grate: bars burst upward and outward.
	for i in 11:
		var angle := TAU * i / 11.0 + 0.2
		var out := Vector3(cos(angle), 0, sin(angle))
		var bend := 0.5 + 0.5 * absf(sin(i * 2.7))
		var knee := foot + out * (1.75 - bend * 0.25) + Vector3(0, 1.0 + bend * 0.35, 0)
		place.bar(foot + out * 2.3 + Vector3(0, 0.75, 0), knee, 0.1, dark)
		place.bar(knee, knee + out.rotated(Vector3.UP, 0.4 * sin(i * 1.9)) * (0.35 + bend * 0.5) + Vector3(0, 0.55 + bend * 0.7, 0), 0.08, dark)
	# Hinge and arm of the lid, behind the shaft as seen from the camp.
	var hinge := foot + Vector3(-2.75, 1.05, 0)
	place.block(hinge + Vector3(-0.35, -0.5, 0), Vector3(0.8, 1.8, 2.6), dark)
	g.moving(hinge, 0.0, ["van_watch", 8], {"path": "Lid", "property": "rotation_degrees", "to": Vector3(0, 0, 0), "seconds": 0.7, "sound": "explosionCrunch_000"}, func(node: Node3D) -> void:
		var lid := Node3D.new()
		lid.name = "Lid"
		lid.rotation_degrees = Vector3(0, 0, 104)
		node.add_child(lid)
		Ground.mesh(lid, Ground.round_mesh(2.72, 0.28), iron, Vector3(2.75, 0.14, 0))
		Ground.mesh(lid, Ground.round_mesh(2.2, 0.12, 1.9), dark, Vector3(2.75, 0.33, 0))
		for turn in [0.0, 60.0, 120.0]:
			Ground.mesh(lid, Ground.box_mesh(Vector3(4.9, 0.14, 0.26)), yellow, Vector3(2.75, 0.4, 0), Vector3(0, turn, 0)))
	# A warning light, the lid's control and what the last crew threw in the way.
	var post: Vector3 = place.on(SHAFT.x + 2.6, SHAFT.y - 4.3)
	place.tube(post, 0.09, 3.4, dark, 0.8, true, 10)
	place.ball(post + Vector3(0, 3.5, 0), 0.2, red)
	place.light(post + Vector3(0, 3.4, 0), Color(1.0, 0.2, 0.08), 3.2, 14.0)
	place.light(foot + Vector3(0, 0.9, 0), Color(0.5, 1.0, 0.4), 1.2, 5.0)
	place.anchor("van_shaft", place.on(HOLD.x, HOLD.y))
	place.anchor("van_lid", place.on(SHAFT.x + 3.6, SHAFT.y + 4.2), -120.0)
	place.board("AIR SHAFT 2", -57.5, 53.5, 100.0, Color(1.0, 0.62, 0.22), 3.8)
	for bit in [["Prop_Crate_Large", -60.6, 42.0, 82.0], ["Prop_Crate_Tarp", -60.2, 38.4, 70.0], ["Prop_Barrel1", -61.0, 53.6, 0.0], ["Prop_Barrel1", -60.4, 54.4, 40.0]]:
		place.stand(bit[0], bit[1], bit[2], bit[3])
	place.motes(foot + Vector3(0, 1.6, 0), Vector3(3.2, 3.0, 3.2), 26, Color(0.6, 0.62, 0.55, 0.3), 0.16, 0.5, 0.2, 0.6, 5.0)
	place.hum("spaceEngineLow_002", foot + Vector3(0, 1, 0), -12.0, 24.0, 0.5)
