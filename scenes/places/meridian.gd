extends "res://scenes/places/place.gd"

## Meridian Station: ribs and towers over the hangar deck, the Freeholders' Row along its back wall,
## The Loose Berth, a bar in the cabin of a freighter that never undocked, and what is kept under it.

const CYAN := Color(0.3, 0.9, 1.0)
const AMBER := Color(1.0, 0.68, 0.28)
const VIOLET := Color(0.72, 0.42, 1.0)
const ROSE := Color(1.0, 0.35, 0.5)
const BERTH := Vector3(-38, -46, -20)
const STASH := Vector3(30, -46, -16)
const GARDEN := Vector3(112, -46, 96)

var hull: Material
var pale: Material
var steel: Material
var dark: Material


func _build() -> void:
	hull = weathered(Color(0.32, 0.35, 0.42), Color(0.2, 0.21, 0.25), 0.5, 0.55, 0.12)
	pale = weathered(Color(0.6, 0.62, 0.66), Color(0.42, 0.38, 0.36), 0.4, 0.5, 0.1)
	steel = paint(Color(0.2, 0.21, 0.25), 0.0, 0.5, 0.45)
	dark = paint(Color(0.05, 0.055, 0.07), 0.0, 0.4, 0.5)
	_station()
	_row()
	_dock()
	_berth()
	_stash()
	_view()
	_hall()
	_garden()
	_life()


# --- the station around the deck ---------------------------------------------------------------

func _station() -> void:
	zone("Station", Vector3(0, 10, 10), 400.0)
	# Ribs over the deck, between the pads.
	for x in [-62.0, -30.0, 30.0, 62.0]:
		var frame := Transform3D(Basis.IDENTITY, Vector3(x, 1.0, 22.0))
		arc(frame, 21.0, 27.5, 0, 180, 1.3, hull, 1.0, 18)
		arc(frame, 19.9, 26.4, 8, 172, 0.16, paint(CYAN if absf(x) < 40.0 else AMBER, 3.0), 1.0, 18)
		for z in [-5.6, 49.6]:
			block(Vector3(x, 1.0, z), Vector3(3.0, 9.0, 2.2), steel, 0, true)
			block(Vector3(x, 5.7, z), Vector3(3.5, 0.5, 2.7), pale, 0, false)
	bar(Vector3(-62, 22.0, 22), Vector3(62, 22.0, 22), 1.0, hull)
	for x in [-46.0, -15.0, 15.0, 46.0]:
		block(Vector3(x, 21.2, 22), Vector3(8.0, 0.5, 1.2), dark, 0, false)
		block(Vector3(x, 20.9, 22), Vector3(7.4, 0.12, 0.8), paint(Color(0.85, 0.93, 1.0), 3.5), 0, false)
		light(Vector3(x, 18.0, 22), Color(0.8, 0.9, 1.0), 4.0, 26.0)
	# Towers behind the concourse, thousands of windows and nobody in half of them.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for spec in [[0.0, -58.0, 9.0, 74.0], [-30.0, -50.0, 6.5, 46.0], [31.0, -54.0, 7.0, 56.0], [-62.0, -40.0, 5.0, 32.0], [64.0, -42.0, 5.5, 36.0], [-92.0, -8.0, 7.0, 42.0], [94.0, 0.0, 6.0, 30.0]]:
		var foot := Vector3(spec[0], -30, spec[1])
		var r: float = spec[2]
		var tall: float = spec[3]
		tube(foot, r, tall * 0.62 + 30.0, hull, 0.92, false, 12)
		tube(foot + Vector3(0, tall * 0.62 + 30.0, 0), r * 0.7, tall * 0.28, pale, 0.85, false, 12)
		tube(foot + Vector3(0, tall * 0.9 + 30.0, 0), r * 0.16, tall * 0.3, steel, 0.2, false, 8)
		ball(foot + Vector3(0, tall * 1.2 + 30.0, 0), 0.5, paint(ROSE, 5.0))
		for level in int(tall / 7.0):
			var y := 2.0 + level * 4.6
			if y > tall * 0.58:
				break
			ring(foot + Vector3(0, 30.0 + y + 2.2, 0), r * 1.02, 0.25, steel)
			for i in 16:
				if rng.randf() < 0.45:
					continue
				var way := TAU * i / 16.0
				block(Vector3(spec[0] + cos(way) * r * 0.97, y, spec[1] + sin(way) * r * 0.97), Vector3(r * 0.24, 1.0, 0.3), paint([Color(1.0, 0.82, 0.5), Color(0.65, 0.88, 1.0), AMBER][rng.randi() % 3], 2.0), 90.0 - rad_to_deg(way), false)
	# The great wheel turns once in four minutes.
	job(func(data: Dictionary) -> void:
		var wheel := Node3D.new()
		wheel.position = Vector3(0, 30, -58)
		wheel.rotation_degrees = Vector3(9, 0, 5)
		var hub := Node3D.new()
		wheel.add_child(hub)
		for spec in [[38.0, 34.6, hull], [38.5, 37.9, paint(CYAN, 2.2)]]:
			var hoop := MeshInstance3D.new()
			hoop.mesh = TorusMesh.new()
			hoop.mesh.outer_radius = spec[0]
			hoop.mesh.inner_radius = spec[1]
			hoop.mesh.rings = 72
			hoop.mesh.ring_segments = 10
			hoop.material_override = spec[2]
			hub.add_child(hoop)
		for i in 6:
			var way := TAU * i / 6.0
			var spoke := MeshInstance3D.new()
			spoke.mesh = BoxMesh.new()
			spoke.mesh.size = Vector3(28.0, 1.0, 1.4)
			spoke.material_override = steel
			spoke.position = Vector3(cos(way), 0, sin(way)) * 21.5
			spoke.rotation.y = -way
			hub.add_child(spoke)
			var pod := MeshInstance3D.new()
			pod.mesh = BoxMesh.new()
			pod.mesh.size = Vector3(5.5, 5.0, 11.0)
			pod.material_override = pale
			pod.position = Vector3(cos(way), 0, sin(way)) * 36.4
			pod.rotation.y = -way
			hub.add_child(pod)
		data.node.add_child(wheel)
		hub.create_tween().set_loops().tween_property(hub, "rotation:y", TAU, 240.0).from(0.0))
	# Traffic that has somewhere to be.
	var lanes := [["Zenith", Vector3(-160, 34, 90), Vector3(170, 26, 70), 34.0, 1.2], ["Bob", Vector3(180, 12, 110), Vector3(-170, 18, 120), 60.0, 2.2], ["Striker", Vector3(150, 48, -20), Vector3(-160, 40, 20), 19.0, 0.9], ["Dispatcher", Vector3(-190, 8, 150), Vector3(190, 30, 160), 80.0, 2.6]]
	for lane: Array in lanes:
		actor(lane[0], Transform3D(Basis.IDENTITY, lane[1]), func(node: Node3D) -> void:
			var along: Vector3 = lane[2] - lane[1]
			node.basis = Basis.looking_at(-along.normalized()).scaled(Vector3.ONE * lane[4])
			var tween := node.create_tween().set_loops()
			tween.tween_property(node, "position", lane[2], lane[3]).from(lane[1]))


# --- along the back wall -----------------------------------------------------------------------

## A pot that never goes cold, bowls, the menu, and stools to sit on while asking what is in them.
func _noodles(at: Vector3) -> void:
	var steel_pot := paint(Color(0.55, 0.57, 0.6), 0.0, 0.8, 0.35)
	var broth := paint(Color(0.85, 0.5, 0.18), 0.35)
	var bowl := paint(Color(0.86, 0.84, 0.78), 0.0, 0.0, 0.5)
	tube(at + Vector3(0.0, 1.07, 0.6), 0.27, 0.3, steel_pot, 1.0, false, 20)
	tube(at + Vector3(0.0, 1.34, 0.6), 0.245, 0.035, broth, 1.0, false, 20)
	motes(at + Vector3(0.0, 1.6, 0.6), Vector3(0.3, 0.2, 0.3), 12, Color(0.95, 0.95, 0.95, 0.12), 0.35, 0.45, 0.12, 0.6, 2.2)
	for x in [-0.75, 0.62, 0.92]:
		tube(at + Vector3(x, 1.07, 0.92), 0.07, 0.09, bowl, 1.7, false, 14)
		tube(at + Vector3(x, 1.145, 0.92), 0.105, 0.012, broth, 1.0, false, 14)
	for x in [-1.25, 1.25]:
		tube(at + Vector3(x, 0, 1.75), 0.045, 0.6, steel_pot, 1.0, false, 8)
		tube(at + Vector3(x, 0.6, 1.75), 0.2, 0.07, paint(Color(0.16, 0.5, 0.55), 0.0, 0.0, 0.6), 1.0, false, 16)
		tube(at + Vector3(x, 0, 1.75), 0.18, 0.03, steel_pot, 1.0, false, 16)
	sign_text("NOODLES", at + Vector3(0, 0.55, 1.12), 0, 0.42, AMBER)


func _row() -> void:
	zone("Row", Vector3(34, 2, 0), 110.0)
	sign_text("FREEHOLDERS' ROW", Vector3(36, 6.1, -3.2), 0, 0.95, CYAN)
	block(Vector3(36, 6.1, -3.5), Vector3(15.0, 1.7, 0.3), dark, 0, false)
	stall(22.0, 0.4, 0, Color(0.16, 0.5, 0.55), Color(0.85, 0.82, 0.72), [["Prop_Mug", 1.4, 0.0], ["Pickup_Jar", 0.45, 0.27], ["Prop_Mug", 1.4, 0.0], ["Pickup_Jar", 0.4, 0.24]])
	_noodles(Vector3(22.0, 0, 0.4))
	stall(28.6, 0.4, 0, Color(0.62, 0.22, 0.28), Color(0.9, 0.75, 0.45), [["Prop_Ammo_Small", 0.9, 0.0], ["Prop_Grenade", 1.6, 0.0], ["Prop_Mine", 0.45, 0.0], ["Prop_Ammo_Closed", 0.8, 0.0]])
	stall(35.2, 0.4, 0, Color(0.42, 0.28, 0.6), Color(0.8, 0.78, 0.85), [["Plant_1", 0.25, 0.0], ["Pickup_Jar", 0.5, 0.3], ["Plant_2", 0.25, 0.0], ["Bush_3", 0.2, 0.0]])
	stall(48.6, 0.4, 0, Color(0.75, 0.48, 0.16), Color(0.25, 0.25, 0.3), [["Prop_HealthPack_Tube", 1.4, 0.1], ["Prop_Screen", 0.7, 0.0], ["Prop_Fan_Small", 0.35, 0.0], ["Prop_Clamp", 0.8, 0.0]])
	for i in 9:
		var x := 18.0 + i * 4.4
		cable(Vector3(x, 5.2, -3.2), Vector3(x + 4.4, 5.2, -3.2 + (2.6 if i % 2 else 0.0)), 0.7, 0.04)
		ball(Vector3(x + 2.2, 4.4, -2.4), 0.16, paint([AMBER, CYAN, ROSE][i % 3], 4.0))
	light(Vector3(25, 3.6, 1.0), AMBER, 2.4, 9.0)
	light(Vector3(34, 3.6, 1.0), VIOLET, 2.4, 9.0)
	light(Vector3(49, 3.6, 1.0), CYAN, 2.4, 9.0)
	# A stack of crates nobody has claimed for six years, and the vent behind it.
	prop("Prop_Crate_Large", Vector3(40.6, 0, -1.0), 0, 1.2)
	prop("Prop_Crate_Tarp_Large", Vector3(40.4, 0, 1.6), 90, 1.1)
	prop("Prop_Crate", Vector3(43.0, 0, 2.3), 12)
	block(Vector3(43.3, 1.1, -3.35), Vector3(1.7, 2.0, 0.24), dark, 0, true)
	for i in 5:
		block(Vector3(43.3, 0.4 + i * 0.36, -3.2), Vector3(1.6, 0.07, 0.16), pale, 0, false, Vector3(30, 0, 0))
	block(Vector3(42.35, 1.1, -3.1), Vector3(0.08, 2.0, 0.5), pale, 0, false)
	light(Vector3(43.3, 0.6, -2.6), ROSE, 0.9, 3.0)
	passage("LooseVent", Vector3(43.3, 1.1, -3.1), "Slip behind the loose vent", STASH + Vector3(2.0, 0.15, 9.4), 0.0, Vector3(1.6, 2.0, 0.6))
	person("Yara Finch", "F_Casual", Vector3(22.0, 0, -1.2), 180, "Noodles", {"lines": [
		"Noodles. Hot. Do not ask what they are made of; ask what they were made of last week, and be grateful.",
		"The station has two rules. Pay your berth, and do not ask Sable Vance how she knows your name.",
		"Six years those crates have been there. I dust them. You would be surprised who thanks me."]}, "Idle_Neutral")
	person("Jin Okoro", "M_Punk", Vector3(35.2, 0, -1.2), 180, "Raises singing plants", {"lines": [
		"Seeds from Glowmire. Keep them in the dark or they will start singing. Not loudly. Just enough.",
		"That one is not for sale. That one is my business partner."]}, "Idle")


func _dock() -> void:
	zone("Dock", Vector3(-40, 3, 4), 130.0)
	sign_text("BERTHS 1 - 4", Vector3(-54, 5.9, -3.2), 0, 0.8, AMBER)
	# A freighter in pieces, and the crew who have run out of excuses.
	art("Insurgent", pose(Vector3(-55.5, 2.3, 4.6), 78, 1.0, Vector3(0, 0, 6)), Color(0.75, 0.7, 0.66))
	solid(Vector3(-55.5, 1.9, 4.6), Vector3(8.0, 3.2, 6.0), 78)
	for spot in [[-59.6, 2.0], [-51.6, 7.2]]:
		tube(Vector3(spot[0], 0, spot[1]), 0.22, 1.5, steel, 0.8, true, 8)
	for i in 3:
		prop(["Prop_Barrel_Large", "Prop_Crate3", "Prop_Barrel_Small"][i], Vector3(-49.4 + i * 1.5, 0, -1.6), i * 40.0)
	light(Vector3(-54, 4.0, 8.0), AMBER, 2.6, 11.0)
	motes(Vector3(-54, 2.2, 7.2), Vector3(1.4, 0.8, 1.0), 26, Color(1.0, 0.8, 0.4, 1.0), 0.05, -1.4, 0.5, 6.0, 0.9)
	person("Ambrose Tull", "M_Worker", Vector3(-47.0, 0, 3.4), 110, "Dock chief", {"lines": [
		"She came in with one engine and left it on the floor. I am told she is nearly finished. I have been told that since spring.",
		"Every pilot asks what is out past the last beacon. More beacons, I tell them. Broken ones.",
		"Forty years ago this board listed two hundred arrivals a day. Then one night it listed none. I kept the printout."]}, "Idle")
	# The mouth of the Loose Berth: an airlock that was never meant to stay shut this long.
	var door := Vector3(-28, 0, -3.3)
	ring(door + Vector3(0, 1.9, 0.1), 2.5, 0.55, pale, Vector3(90, 0, 0))
	ring(door + Vector3(0, 1.9, 0.3), 2.1, 0.1, paint(ROSE, 5.0), Vector3(90, 0, 0))
	block(door + Vector3(0, 1.5, -0.15), Vector3(2.8, 3.0, 0.3), dark, 0, false)
	for side in [-1.0, 1.0]:
		block(door + Vector3(side * 0.72, 1.45, 0.06), Vector3(1.36, 2.8, 0.12), pale, 0, false)
		block(door + Vector3(side * 0.72, 1.9, 0.14), Vector3(0.7, 0.5, 0.05), paint(ROSE, 1.2), 0, false)
	sign_text("THE LOOSE BERTH", door + Vector3(0, 5.2, 0.2), 0, 0.85, ROSE)
	block(door + Vector3(0, 5.2, -0.1), Vector3(9.0, 1.3, 0.2), dark, 0, false)
	light(door + Vector3(0, 3.0, 2.2), ROSE, 2.4, 9.0)
	passage("LooseBerthDoor", door + Vector3(0, 1.4, 0.3), "Enter The Loose Berth", BERTH + Vector3(10, 0.15, 12.6), 0.0)
	hum("spaceEngineSmall_002", door + Vector3(0, 2, 0), -16.0, 14.0, 0.5)
	anchor("giver", Vector3(-22.0, 0, 0.6), 180)
	anchor("board", Vector3(-17.0, 0, -1.2), 180)
	anchor("vendor", Vector3(17.6, 0, 1.4), 180)


# --- The Loose Berth ---------------------------------------------------------------------------

func _berth() -> void:
	zone("Berth", BERTH + Vector3(10, 2, 8), 38.0)
	var view := ["WallWindow_Straight"]
	var rib := ["WallAstra_Straight", "TopCables_Straight"]
	var band := ["WallWideBand_Straight", "TopPlates_Straight"]
	var pipe := ["WallPipe_Straight", "TopCables_Straight"]
	room(BERTH, Vector2i(5, 4), ["Platform_DarkPlates", "Platform_Metal2"], "Platform_DarkPlates", {
		"N": [view, view, view, view, view], "S": [pipe, band, "door", band, pipe], "W": [rib, band, rib, pipe], "E": [rib, band, pipe, rib]},
		Color(0.85, 0.8, 0.95), Color(0.55, 0.42, 0.65), 0.6)
	var middle := BERTH + Vector3(10, 0, 7.4)
	# Airlock behind the door.
	block(BERTH + Vector3(10, 2.0, 16.9), Vector3(4.2, 4.4, 0.4), dark)
	block(BERTH + Vector3(10, 1.4, 16.66), Vector3(2.4, 2.7, 0.08), paint(ROSE, 0.7), 0, false)
	passage("BackToDeck", BERTH + Vector3(10, 1.4, 16.4), "Back to the hangar deck", Vector3(-28, 0.15, -0.8), 180.0, Vector3(3.0, 2.8, 0.8))
	# A round bar with a planet turning over it.
	for i in 14:
		var way := TAU * i / 14.0
		if i in [10, 11]:
			continue # the way in, on the window side
		var at := middle + Vector3(cos(way), 0, sin(way)) * 2.7
		var yaw := 90.0 - rad_to_deg(way)
		block(at + Vector3(0, 0.55, 0), Vector3(1.32, 1.1, 0.6), hull, yaw)
		block(at + Vector3(0, 1.14, 0), Vector3(1.45, 0.09, 0.95), dark, yaw, false)
		block(at + Vector3(cos(way), 0, sin(way)) * 0.32 + Vector3(0, 0.25, 0), Vector3(1.3, 0.06, 0.06), paint(ROSE, 4.0), yaw, false)
		if i % 3 == 0:
			art("Prop_Mug", pose(at + Vector3(0, 1.19, 0), i * 70.0))
		if i % 2 == 1:
			var seat := middle + Vector3(cos(way), 0, sin(way)) * 3.85
			tube(seat, 0.08, 0.72, steel, 1.0, false, 8)
			tube(seat + Vector3(0, 0.72, 0), 0.27, 0.1, paint(Color(0.5, 0.12, 0.2)), 1.0, false, 12)
	tube(middle, 0.55, 2.2, steel, 1.0, true, 12)
	for level in 3:
		tube(middle + Vector3(0, 0.75 + level * 0.55, 0), 0.95, 0.05, paint(VIOLET, 1.4), 1.0, false, 16)
		surface(middle + Vector3(0, 0.8 + level * 0.55, 0), 1.9, 1.9)
		for i in 9:
			var way := TAU * i / 9.0 + level * 0.3
			art(["Prop_HealthPack_Tube", "Pickup_Jar", "Prop_Syringe"][(i + level) % 3], pose(middle + Vector3(cos(way) * 0.78, 0.8 + level * 0.55 + (0.17 if (i + level) % 3 == 1 else 0.06), sin(way) * 0.78), i * 40.0, [1.2, 0.3, 0.7][(i + level) % 3]))
	actor("Planet_8", pose(middle + Vector3(0, 3.3, 0), 0, 0.34), func(node: Node3D) -> void: sway(node, 16.0, 0.06, 4.0))
	light(middle + Vector3(0, 3.0, 0), VIOLET, 2.4, 9.0)
	light(BERTH + Vector3(4, 2.8, 3.0), CYAN, 1.7, 8.0)
	light(BERTH + Vector3(16, 2.8, 3.0), ROSE, 1.7, 8.0)
	light(BERTH + Vector3(10, 3.2, 14.0), AMBER, 1.6, 7.0)
	# Window tables.
	for x in [2.6, 7.0, 13.2, 17.4]:
		var at := BERTH + Vector3(x, 0, 2.3)
		tube(at, 0.1, 0.8, steel, 1.0, false, 8)
		tube(at + Vector3(0, 0.8, 0), 0.7, 0.07, dark, 1.0, false, 16)
		solid_round(at, 0.6, 0.9)
		ball(at + Vector3(0, 1.0, 0), 0.09, paint(AMBER, 5.0))
		art("Prop_Mug", pose(at + Vector3(0.3, 0.87, 0.1), x * 60.0))
		for side in [-1.0, 1.0]:
			prop("Prop_Chair", at + Vector3(side * 1.25, 0, 0), side * 90.0)
	# Two booths and the wall of ships that did not come back.
	for z in [6.4, 10.4]:
		block(BERTH + Vector3(1.0, 0.3, z), Vector3(1.3, 0.6, 3.0), paint(Color(0.3, 0.1, 0.2)))
		block(BERTH + Vector3(0.55, 0.95, z), Vector3(0.35, 0.9, 3.0), paint(Color(0.38, 0.12, 0.24)), 0, false)
		block(BERTH + Vector3(2.6, 0.78, z), Vector3(1.0, 0.08, 2.0), dark)
		tube(BERTH + Vector3(2.6, 0, z), 0.1, 0.78, steel, 1.0, false, 8)
		art("Prop_Mug", pose(BERTH + Vector3(2.5, 0.83, z + 0.4), z * 33.0))
	for i in 6:
		art(["Striker", "Omen", "Zenith", "Spitfire", "Imperial", "Challenger"][i], pose(BERTH + Vector3(18.9, 1.7 + (i % 2) * 1.2, 5.2 + i * 1.3), 0, 0.12, Vector3(0, 0, 80)))
	light(BERTH + Vector3(16.8, 3.4, 8.4), AMBER, 2.6, 7.0)
	sign_text("STILL OUT", BERTH + Vector3(19.55, 4.0, 8.4), -90, 0.4, AMBER)
	_shell(BERTH, Vector3(20, 5, 16), "N")
	# Outside the glass: a deep night of its own.
	var night := StandardMaterial3D.new()
	night.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	night.disable_fog = true
	night.albedo_color = Color(0.012, 0.012, 0.035)
	block(BERTH + Vector3(10, 0, -190), Vector3(900, 500, 1), night, 0, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 150:
		ball(BERTH + Vector3(rng.randf_range(-190, 210), rng.randf_range(-50, 100), -185), rng.randf_range(0.14, 0.42), paint([Color.WHITE, Color(0.7, 0.85, 1.0), Color(1.0, 0.85, 0.7)][i % 3], 3.0))
	light(BERTH + Vector3(-4, 24, -92), Color(1.0, 0.85, 0.7), 14.0, 90.0)
	actor("Planet_7", pose(BERTH + Vector3(34, 12, -120), 0, 20.0, Vector3(0, 0, 18)), func(node: Node3D) -> void: sway(node, 1.2, 0.0, 9.0))
	actor("Planet_9", pose(BERTH + Vector3(-52, 30, -130), 0, 5.0), func(node: Node3D) -> void: sway(node, 2.0, 0.0, 9.0))
	actor("Pancake", Transform3D(Basis.IDENTITY, BERTH + Vector3(-70, 6, -45)), func(node: Node3D) -> void:
		node.basis = Basis(Vector3.UP, PI * 0.5).scaled(Vector3.ONE * 1.4)
		var tween := node.create_tween().set_loops()
		tween.tween_property(node, "position:x", BERTH.x + 90.0, 26.0).from(BERTH.x - 70.0)
		tween.tween_interval(6.0))
	anchor("terminal_1", BERTH + Vector3(17.6, 0, 13.6), 200)
	anchor("landmark_1", BERTH + Vector3(10, 0, 3.0), 0)
	person("Marguerite Oyelaran", "F_SciFi", middle + Vector3(0.2, 0, 1.6), 0, "Bar: tea and spirits", {"lines": [
		"This was a freighter once. Docked for one night, forty years ago. The captain said wait for the all clear. So.",
		"House rule. If your ship is on the wall, your drink is free. Do not hope for a free drink.",
		"There is a hatch behind the pipes. I do not know about it, and it sticks, so push."]}, "Idle")
	person("Captain Ines Corvo", "F_Adventurer", BERTH + Vector3(14.6, 0, 3.7), 30, "Between ships", {"lines": [
		"I flew a relay line. Every hour, the beacon says your name back to you. It is very comforting. You stop noticing it.",
		"Then one night it does not. And you sit there, in all that dark, waiting to be called something."]}, "Idle_Neutral")
	person("Bexley", "M_Casual_Hoodie", BERTH + Vector3(4.6, 0, 11.8), 120, "Regular", {"lines": [
		"Sector gossip, cheap. Rustfall has a warm wreck. Frosthollow has a field that hums in five parts. Glowmire has a hill you should not wake.",
		"And Cinder has a hole. Everyone forgets the hole. The hole does not mind."]}, "Idle")
	# The hatch nobody knows about.
	var hatch := BERTH + Vector3(1.2, 0, 15.2)
	block(hatch + Vector3(0, 0.05, 0), Vector3(1.7, 0.1, 1.4), pale, 0, false)
	block(hatch + Vector3(0, 0.11, 0), Vector3(1.4, 0.04, 1.1), dark, 0, false)
	bar(hatch + Vector3(-0.3, 0.16, 0.3), hatch + Vector3(0.3, 0.16, 0.3), 0.06, steel)
	passage("StickyHatch", hatch + Vector3(0, 0.5, 0), "Push the sticky hatch", STASH + Vector3(13.6, 0.15, 2.8), 180.0, Vector3(1.6, 1.0, 1.4))


# --- what is kept under it ---------------------------------------------------------------------

func _stash() -> void:
	zone("Stash", STASH + Vector3(8, 2, 6), 36.0)
	var pipe := ["WallPipe_Straight", "TopCables_Straight"]
	var worn := ["WallBand_Straight_Broken", "TopSimple_Straight"]
	var band := ["WallBand_Straight", "TopSimple_Straight"]
	room(STASH, Vector2i(4, 3), ["Platform_Metal", "Platform_DarkPlates"], "Platform_DarkPlates", {
		"N": [pipe, band, worn, pipe], "S": [worn, pipe, band, pipe], "W": [pipe, worn, pipe], "E": [band, pipe, worn]},
		Color(0.8, 0.82, 0.78), Color(0.45, 0.4, 0.32), 0.5)
	_shell(STASH, Vector3(16, 5, 12), "")
	block(STASH + Vector3(2.0, 1.2, 11.7), Vector3(1.8, 2.2, 0.2), dark, 0, false)
	block(STASH + Vector3(2.0, 1.2, 11.56), Vector3(1.4, 1.8, 0.06), paint(ROSE, 0.6), 0, false)
	passage("VentOut", STASH + Vector3(2.0, 1.2, 11.5), "Crawl back to Freeholders' Row", Vector3(45.4, 0.15, -0.6), 180.0, Vector3(1.8, 2.2, 0.7))
	for side in [-0.35, 0.35]:
		bar(STASH + Vector3(13.6 + side, 0, 0.55), STASH + Vector3(13.6 + side, 4.9, 0.55), 0.08, pale)
	for i in 11:
		bar(STASH + Vector3(13.25, 0.35 + i * 0.42, 0.55), STASH + Vector3(13.95, 0.35 + i * 0.42, 0.55), 0.06, pale)
	passage("LadderToBerth", STASH + Vector3(13.6, 1.4, 0.7), "Climb to The Loose Berth", BERTH + Vector3(3.6, 0.15, 14.6), -90.0, Vector3(1.2, 2.6, 0.7))
	light(STASH + Vector3(4, 3.6, 7), AMBER, 4.5, 12.0)
	light(STASH + Vector3(9, 3.6, 5.5), Color(1.0, 0.85, 0.65), 3.0, 11.0)
	light(STASH + Vector3(13, 3.6, 3), CYAN, 2.6, 7.0)
	for spec in [["Prop_Crate_Large", 6.6, 1.7, 0.0], ["Prop_Crate_Tarp_Large", 9.4, 1.8, 90.0], ["Prop_Crate", 6.6, 4.2, 20.0], ["Prop_Crate_Tarp", 1.6, 1.8, 0.0], ["Prop_GunRack", 0.9, 5.4, 90.0], ["Prop_Barrel2_Closed", 4.0, 1.4, 0.0], ["Prop_Shelves_WideTall", 6.8, 11.3, 180.0], ["Prop_Shelves_WideTall", 8.8, 11.3, 180.0], ["Prop_Ammo", 1.4, 7.6, 70.0]]:
		prop(spec[0], STASH + Vector3(spec[1], 0, spec[2]), spec[3])
	# Someone is asleep in a pod that is not on any manifest.
	var pod := STASH + Vector3(14.2, 0, 7.6)
	tube(pod, 1.05, 0.5, steel, 0.9, true, 16)
	tube(pod + Vector3(0, 0.5, 0), 0.85, 2.3, paint(Color(0.3, 0.95, 0.85, 0.25), 0.5, 0.1, 0.05), 1.0, true, 20)
	tube(pod + Vector3(0, 2.8, 0), 1.05, 0.4, steel, 0.8, false, 16)
	actor("Alien_Oculichrysalis", pose(pod + Vector3(0, 0.75, 0), -90, 0.55), func(node: Node3D) -> void: sway(node, 5.0, 0.08, 3.4))
	light(pod + Vector3(-1.2, 1.7, 0), Color(0.3, 1.0, 0.85), 2.0, 6.0)
	block(pod + Vector3(-1.09, 2.95, 0), Vector3(0.06, 0.6, 1.7), dark, 0, false)
	sign_text("DO NOT WAKE.\nPAID IN FULL.", pod + Vector3(-1.13, 2.95, 0), -90, 0.2, Color(0.6, 1.0, 0.9))
	hum("forceField_001", pod + Vector3(0, 1.5, 0), -10.0, 12.0, 0.5)
	# A desk, a lamp and forty years of other people's letters.
	prop("Prop_Desk_L", STASH + Vector3(10.6, 0, 10.4), 180)
	ball(STASH + Vector3(10.2, 1.3, 10.3), 0.12, paint(AMBER, 5.0))
	for i in 8:
		block(STASH + Vector3(12.4 + (i % 4) * 0.5, 0.12 + (i / 4) * 0.22, 11.0), Vector3(0.42, 0.2, 0.55), paint([Color(0.82, 0.76, 0.62), Color(0.7, 0.62, 0.5), Color(0.6, 0.66, 0.7)][i % 3]), i * 7.0, false)
	anchor("terminal_2", STASH + Vector3(8.0, 0, 7.6), 160)
	anchor("vault", STASH + Vector3(4.2, 0, 4.4), 45)
	cache("UnclaimedCrate", STASH + Vector3(3.0, 0, 2.4), 200, "Open the unclaimed crate", [["ammo_rifle", 40], ["circuit_board", 5], ["steel_component", 6], ["repair_kit", 2], ["copper_coil", 4]])
	person("Nobody", "M_Casual_2", STASH + Vector3(10.6, 0, 8.4), 20, "Is not here", {"lines": [
		"You are not here. I am not here. Isn't this nice.",
		"Letters. From before the Quiet, all sent, none delivered. I am getting through them. Eleven thousand to go.",
		"The one in the pod? Paid for the passage in full, one way. Never said which way."]}, "Idle")


## A dark skin round a room, so that no sky shows between its wall pieces. open: the side with windows.
func _shell(from: Vector3, size: Vector3, open: String) -> void:
	var mid := from + size * 0.5
	for spec in [["N", Vector3(0, 0, -size.z * 0.5 - 0.9), Vector3(size.x + 2, 8, 0.2)], ["S", Vector3(0, 0, size.z * 0.5 + 1.3), Vector3(size.x + 2, 8, 0.2)], ["W", Vector3(-size.x * 0.5 - 0.9, 0, 0), Vector3(0.2, 8, size.z + 2.6)], ["E", Vector3(size.x * 0.5 + 0.9, 0, 0), Vector3(0.2, 8, size.z + 2.6)], ["up", Vector3(0, 3.6, 0), Vector3(size.x + 2, 0.2, size.z + 2.6)]]:
		if spec[0] != open:
			block(mid + spec[1], spec[2], dark, 0, false)


# --- what you see from the rail, and the hall ---------------------------------------------------

func _view() -> void:
	zone("View", Vector3(0, 0, 20), 420.0)
	# Rustfall, close enough to read the dunes. The station has been falling round it for ninety years.
	job(func(data: Dictionary) -> void:
		var globe := MeshInstance3D.new()
		globe.mesh = SphereMesh.new()
		globe.mesh.radius = 700.0
		globe.mesh.height = 1400.0
		globe.mesh.radial_segments = 128
		globe.mesh.rings = 64
		globe.position = Vector3(-460, -190, 1150)
		globe.rotation_degrees = Vector3(20, 60, -14)
		globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var look := ShaderMaterial.new()
		look.shader = load("res://scenes/space/shaders/planet.gdshader")
		for spec in [["low", Color(0.55, 0.24, 0.12)], ["mid", Color(0.82, 0.56, 0.34)], ["high", Color(0.36, 0.15, 0.1)], ["air", Color(1.0, 0.62, 0.38)], ["star_color", Color(1.0, 0.82, 0.64)]]:
			look.set_shader_parameter(spec[0], spec[1])
		look.set_shader_parameter("star_dir", Vector3(0.85, 0.5, -0.25))
		look.set_shader_parameter("clouds", 0.42)
		look.set_shader_parameter("seed", 4.0)
		globe.material_override = look
		data.node.add_child(globe))
	# Haulers too big for the pads wait on their own arms beyond the rail.
	for spec in [["Dispatcher", Vector3(44, 7, 92), -152.0, 4.6, Color(0.62, 0.58, 0.54)], ["Insurgent", Vector3(-16, 5, 108), 158.0, 4.2, Color(0.5, 0.55, 0.62)]]:
		art(spec[0], pose(spec[1], spec[2], spec[3]), spec[4])
		var arm: Vector3 = spec[1]
		for side in [-1.4, 1.4]:
			bar(Vector3(arm.x + side, -1.6, 48.6), arm + Vector3(side, 1.0, -6.0), 0.5, steel)
		for i in 6:
			ball(Vector3(arm.x, -1.0, 49.0).lerp(arm + Vector3(0, 1.6, -6.0), (i + 0.5) / 6.0), 0.22, paint(AMBER, 4.0))
		light(arm + Vector3(0, 9.0, -10.0), Color(0.85, 0.92, 1.0), 8.0, 32.0)
		light(arm + Vector3(0, -4.0, 10.0), AMBER, 6.0, 26.0)
	sign_text("LONG HAUL  5 - 6", Vector3(5, 2.3, 47.2), 180, 0.7, AMBER)
	# Cargo stacked along both ends of the deck, out of the way of the pads.
	for side in [-1.0, 1.0]:
		for i in 7:
			var z := 11.0 + i * 4.9
			var x: float = side * 60.6
			prop("Prop_Crate_Large" if i % 3 or i % 2 else "Prop_Crate_Tarp_Large", Vector3(x, 0, z), 90)
			if i % 2:
				prop("Prop_Crate_Large", Vector3(x, 1.5, z), 90.0 + i * 2.0)
		for z in [13.5, 28.0, 38.5]:
			tube(Vector3(side * 58.2, 0, z), 0.1, 3.4, steel, 0.8, true, 8)
			ball(Vector3(side * 58.2, 3.5, z), 0.2, paint(AMBER, 4.0))
			light(Vector3(side * 57.6, 3.3, z), AMBER, 1.8, 9.0)
	# A rail to lean on, and a telescope that takes one coin and shows one minute.
	for x in [-3.0, 3.0]:
		tube(Vector3(x, 0, 44.6), 0.14, 1.25, steel, 0.8, true, 10)
		bar(Vector3(x, 1.35, 44.2), Vector3(x - 0.15, 1.6, 45.2), 0.24, pale)
	prop("Prop_Chair", Vector3(-1.0, 0, 43.4), 180)
	prop("Prop_Chair", Vector3(0.6, 0, 43.4), 180)
	person("Odile Renn", "F_Casual", Vector3(5.6, 0, 43.2), 20, "Watches the ground", {"lines": [
		"That bright scratch by the terminator? That is the Meridian Dawn. You can see her from up here, if you know which scratch.",
		"They named the station after her. Or her after the station. My father worked on one and is buried in the other.",
		"Count the wrecks some time. There are eleven. The fleet was twelve. Nobody up here likes it when you say that."]}, "Idle_Neutral")


func _hall() -> void:
	zone("Hall", Vector3(0, 2, -12), 95.0)
	# The arrivals board. It was built for two hundred lines.
	block(Vector3(0, 4.05, -11.4), Vector3(9.6, 1.5, 0.22), dark, 0, false)
	block(Vector3(0, 3.27, -11.4), Vector3(9.6, 0.06, 0.26), paint(AMBER, 3.0), 0, false)
	for x in [-4.2, 4.2]:
		bar(Vector3(x, 4.7, -11.4), Vector3(x, 5.0, -11.4), 0.12, steel)
	sign_text("ARRIVALS", Vector3(-3.4, 4.45, -11.27), 0, 0.34, AMBER)
	sign_text("TODAY   YOU", Vector3(-2.9, 3.95, -11.27), 0, 0.3, Color(0.75, 0.95, 1.0))
	sign_text("DUE FORTY YEARS AGO   212", Vector3(2.2, 3.95, -11.27), 0, 0.3, Color(1.0, 0.5, 0.35))
	sign_text("NO NOTICE HAS BEEN GIVEN OF ANY DELAY", Vector3(0, 3.5, -11.27), 0, 0.2, Color(0.8, 0.85, 0.9))
	# Seats and planters, so that waiting looks like something people still do.
	var soil := paint(Color(0.13, 0.08, 0.05), 0.0, 0.0, 1.0)
	for side in [-1.0, 1.0]:
		var bed := Vector3(side * 7.5, 0, -5.7) # under the front windows, clear of the crates of the station itself
		block(bed + Vector3(0, 0.35, 0), Vector3(4.6, 0.7, 1.8), pale)
		block(bed + Vector3(0, 0.71, 0), Vector3(4.3, 0.04, 1.5), soil, 0, false)
		for i in 5:
			art(["Bush_1", "Plant_1", "Grass_1", "Bush_3", "Plant_3"][i], pose(bed + Vector3(-1.7 + i * 0.85, 0.7, -0.25 + (i % 2) * 0.5), i * 70.0, 0.45))
		art("Tree_Light_2", pose(bed + Vector3(0.2, 0.6, 0), side * 40.0, 0.4))
		light(bed + Vector3(0, 2.6, -0.6), Color(0.7, 1.0, 0.85), 1.6, 6.0)
		for i in 3:
			prop("Prop_Chair", Vector3(side * 7.4, 0, -10.4 + i * 1.3), side * 90.0)
	for spec in [["Prop_Crate_Tarp", 12.6, -12.6, 20.0], ["Prop_Barrel2_Closed", 13.0, -14.2, 0.0], ["Prop_Locker", -13.4, -12.0, 90.0], ["Prop_Locker", -13.4, -13.1, 90.0]]:
		prop(spec[0], Vector3(spec[1], 0, spec[2]), spec[3])
	person("Pell", "M_Suit", Vector3(-5.6, 0, -12.6), -150, "Arrivals clerk", {"lines": [
		"Welcome to Meridian. You are arrival number three this week. Would you like that in writing? I have a great deal of paper.",
		"Two hundred and twelve ships were due the night of the Quiet. I have not taken them off the board. It would be a decision, and I am only a clerk.",
		"Fuel on the right, shipyard on the left, market behind me. Regret is downstairs, in the bar."]}, "Idle")


# --- life ----------------------------------------------------------------------------------------

func _life() -> void:
	walker("F_Formal", [[0.0, 6.0, 5], [22.0, 2.6, 8, "Interact", 0], [28.6, 2.6, 6, "Interact", 0], [35.2, 2.6, 7, "Interact", 0], [0.0, 3.0]])
	walker("M_Worker", [[-40.0, 5.0, 5], [-54.0, 20.0, 8, "Interact", 90], [-54.0, 40.0, 6, "Interact", 90], [-10.0, 40.0, 9, "Idle_Neutral", 180]], 1.1)
	walker("M_Suit", [[8.0, 41.0, 12, "Idle_Neutral", 180], [50.0, 42.0, 9, "Idle_Neutral", 180], [54.0, 14.0, 4], [30.0, 6.0, 6]])
	walker("F_SciFi", [[-4.0, -7.0, 8], [4.0, -11.0, 5], [6.0, -16.0, 7, "Interact", -90], [1.3, -17.3], [-3.3, -17.3], [-7.0, -15.0, 6], [-6.3, -10.8]])
	walker("M_Punk", [[-50.0, 3.0, 5], [-47.3, 4.7], [-20.0, 6.0, 7], [-30.0, 44.0, 11, "Idle_Neutral", 180]])
	var hull := Color(0.75, 0.77, 0.8)
	critters("bot", 0, 5, 3, 16.0, hull, Color(0.4, 0.9, 1.0), 0.9, 0.9, 0.0, 3.0)
	critters("bot", 10, 42, 2, 16.0, hull, Color(1.0, 0.6, 0.2), 0.9, 0.9, 0.0, 3.0)
	critters("bot", 0, -12, 1, 8.0, hull, Color(0.5, 1.0, 0.6), 0.8, 0.7, 0.0, 3.0)
	sky = {"sound": "station"}


# --- the garden under the station ------------------------------------------------------------------

## A glass bubble on a long stem, with the only cherry tree for eleven light years in it. Somebody has planted one
## seedling for every ship on the arrivals board.
func _garden() -> void:
	# On the deck: a hatch that ought to be sealed, and what has grown out of it.
	zone("GardenHatch", Vector3(55, 1, 45), 60.0)
	var leaf := paint(Color(0.2, 0.42, 0.14), 0.0, 0.0, 0.9)
	var hatch := Vector3(55.0, 0, 44.6)
	tube(hatch, 1.25, 0.5, pale, 0.94, true, 16)
	tube(hatch + Vector3(0, 0.5, 0), 0.95, 0.06, dark, 1.0, false, 16)
	ring(hatch + Vector3(0, 0.58, 0), 0.55, 0.06, paint(AMBER, 1.5))
	var rng := RandomNumberGenerator.new()
	rng.seed = 212
	for i in 9:
		var way := Vector2.from_angle(TAU * i / 9.0 + rng.randf() * 0.4)
		var last := hatch + Vector3(way.x * 0.9, 0.52, way.y * 0.9)
		for j in 5:
			var next := hatch + Vector3(way.x * (1.3 + j * 0.42), 0.34 if j == 0 else 0.05, way.y * (1.3 + j * 0.42)) + Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
			bar(last, next, 0.05, leaf)
			for k in 2:
				block(next + Vector3(rng.randf_range(-0.14, 0.14), 0.07, rng.randf_range(-0.14, 0.14)), Vector3(0.16, 0.02, 0.1), leaf, rng.randf() * 360.0, false, Vector3(20, 0, 20))
			last = next
	light(hatch + Vector3(0, 1.3, 0), Color(0.75, 1.0, 0.6), 1.2, 4.5)
	motes(hatch + Vector3(0, 1.2, 0), Vector3(1.6, 1.4, 1.6), 10, Color(1.0, 0.7, 0.82, 0.9), 0.07, 0.1, 0.25, 0.0, 6.0)
	passage("GardenHatch", hatch + Vector3(0, 0.7, 0), "Climb down the overgrown hatch", GARDEN + Vector3(0, 0.55, 12.6), 0.0, Vector3(2.4, 1.6, 2.4))

	var c := GARDEN
	zone("Garden", c + Vector3(0, 4, 0), 60.0)
	var grass := weathered(Color(0.2, 0.36, 0.12), Color(0.3, 0.42, 0.15), 0.0, 1.0, 0.35)
	var soil := weathered(Color(0.16, 0.1, 0.06), Color(0.24, 0.16, 0.1), 0.0, 1.0, 0.3)
	var stone := weathered(Color(0.5, 0.5, 0.5), Color(0.36, 0.4, 0.34), 0.0, 0.9, 0.3)
	var bark := weathered(Color(0.27, 0.17, 0.14), Color(0.17, 0.11, 0.1), 0.0, 0.95, 0.4)
	# The bowl it all stands in, its stem, and the ribs that carry the glass.
	tube(c - Vector3(0, 1.0, 0), 16.0, 1.0, grass, 1.0, true, 48)
	tube(c - Vector3(0, 6.0, 0), 9.0, 5.0, hull, 1.8, false, 32)
	tube(c - Vector3(0, 24.0, 0), 1.4, 19.0, steel, 1.6, false, 16)
	ring(c + Vector3(0, 0.25, 0), 16.0, 1.1, pale)
	ring(c + Vector3(0, 0.95, 0), 15.8, 0.14, paint(Color(1.0, 0.9, 0.65), 2.5))
	for i in 24:
		var way := TAU * (i + 0.5) / 24.0
		solid(c + Vector3(cos(way) * 15.7, 4.0, sin(way) * 15.7), Vector3(0.6, 9.0, 4.4), -rad_to_deg(way))
	for i in 6:
		arc(Transform3D(Basis(Vector3.UP, PI * i / 6.0), c), 13.5, 16.0, 0, 180, 0.28, pale, 1.0, 20)
	for spec in [[7.2, 13.5], [11.4, 8.6]]:
		ring(c + Vector3(0, spec[0], 0), spec[1], 0.2, pale)
	light(c + Vector3(0, 10.5, 6.0), Color(1.0, 0.93, 0.78), 5.0, 22.0)
	light(c + Vector3(-6, 9.0, -6.0), Color(1.0, 0.9, 0.75), 3.5, 18.0)
	light(c + Vector3(7, 9.0, -5.0), Color(1.0, 0.93, 0.8), 3.5, 18.0)
	# The tree.
	var foot := c + Vector3(-1.5, 0, -3.0)
	tube(foot - Vector3(0, 0.2, 0), 5.2, 0.5, grass, 0.7, true, 28)
	foot.y += 0.3
	var limbs := [[Vector3(0, 0, 0), Vector3(0.5, 2.6, 0.2), 0.95], [Vector3(0.5, 2.5, 0.2), Vector3(-0.1, 4.6, -0.2), 0.7], [Vector3(0.4, 2.3, 0.2), Vector3(3.6, 4.7, 1.2), 0.5], [Vector3(0.2, 3.1, 0), Vector3(-3.4, 5.3, 0.8), 0.5], [Vector3(0.1, 3.8, 0), Vector3(0.6, 6.0, -3.3), 0.42], [Vector3(0, 4.3, -0.1), Vector3(-0.8, 6.9, 1.8), 0.4], [Vector3(3.4, 4.6, 1.1), Vector3(5.4, 5.6, 0.2), 0.26], [Vector3(-3.2, 5.2, 0.8), Vector3(-5.0, 5.9, -0.8), 0.26]]
	for spec in limbs:
		bar(foot + spec[0], foot + spec[1], spec[2], bark)
	solid_round(foot, 0.75, 4.0)
	for i in 6:
		var way := TAU * i / 6.0 + 0.3
		bar(foot + Vector3(0, 0.5, 0), foot + Vector3(cos(way) * 1.7, -0.05, sin(way) * 1.7), 0.36, bark)
	var pinks := [paint(Color(0.86, 0.4, 0.55), 0.05, 0.0, 1.0), paint(Color(0.76, 0.28, 0.44), 0.04, 0.0, 1.0), paint(Color(0.92, 0.56, 0.67), 0.06, 0.0, 1.0)]
	for spec in limbs.slice(1):
		for i in 60:
			var off := Vector3(rng.randfn(0, 0.95), rng.randfn(0.3, 0.42), rng.randfn(0, 0.95))
			puff(foot + spec[1] + off.limit_length(1.7) * 1.2, rng.randf_range(0.16, 0.46), pinks[rng.randi() % 3])
	motes(foot + Vector3(0, 4.2, 0), Vector3(12, 3, 9), 90, Color(1.0, 0.72, 0.82, 1.0), 0.11, -0.7, 0.35, 0.0, 9.0)
	for i in 70: # petals on the grass
		var way := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 7.0
		block(Vector3(foot.x + way.x, c.y + (0.32 if way.length() < 3.6 else 0.02), foot.z + way.y), Vector3(0.13, 0.015, 0.09), pinks[i % 3], rng.randf() * 360.0, false)
	# A pond that takes the water of the whole station, and the pipe that brings it.
	var pond := c + Vector3(8.4, 0, 2.6)
	tube(pond - Vector3(0, 0.6, 0), 3.7, 0.68, stone, 1.0, false, 32)
	water(pond + Vector3(0, 0.1, 0), 3.3, Color(0.12, 0.38, 0.42, 0.8), 0.1)
	for i in 15:
		var way := TAU * i / 15.0
		art("Rock_%d" % (i % 4 + 1), pose(pond + Vector3(cos(way) * 3.55, -0.1, sin(way) * 3.55), i * 77.0, 0.13 + (i % 3) * 0.06), Color(0.6, 0.72, 0.8))
	bar(pond + Vector3(6.4, 3.0, 1.0), pond + Vector3(2.6, 2.6, 0.4), 0.5, steel)
	motes(pond + Vector3(2.4, 1.4, 0.4), Vector3(0.3, 2.2, 0.3), 90, Color(0.8, 0.95, 1.0, 0.7), 0.16, -2.2, 0.0, 0.0, 0.9)
	motes(pond + Vector3(2.4, 0.3, 0.4), Vector3(1.0, 0.3, 1.0), 24, Color(0.9, 1.0, 1.0, 0.5), 0.3, 0.4, 0.2, 0.0, 1.4)
	for i in 6: # lily pads
		var way := TAU * i / 6.0 + 0.5
		tube(pond + Vector3(cos(way) * (1.2 + i % 3 * 0.6), 0.11, sin(way) * (1.2 + i % 3 * 0.6)), 0.3 + i % 2 * 0.1, 0.02, leaf, 1.0, false, 14)
		if i % 2:
			ball(pond + Vector3(cos(way) * 1.8, 0.2, sin(way) * 1.8), 0.1, pinks[2])
	# Two hundred and twelve seedlings, in the order the ships were due.
	var count := 0
	for bed in 4:
		var middle := c + Vector3(-11.6 + bed * 2.9, 0, 6.6 + bed * 0.9)
		block(middle + Vector3(0, 0.2, 0), Vector3(1.9, 0.4, 6.0), paint(Color(0.38, 0.26, 0.17), 0.0, 0.0, 0.9), 0)
		block(middle + Vector3(0, 0.41, 0), Vector3(1.7, 0.03, 5.8), soil, 0, false)
		for i in 53:
			var at := middle + Vector3(-0.66 + (i % 4) * 0.44, 0.42, -2.7 + (i / 4) * 0.42)
			count += 1
			if count % 5 == 0:
				art("Plant_%d" % (count % 3 + 1), pose(at, count * 40.0, 0.12 + (count % 4) * 0.02), Color(0.55, 0.85, 0.4))
			else:
				for turn in [0.0, 90.0]:
					block(at + Vector3(0, 0.07, 0), Vector3(0.2, 0.02, 0.06), leaf, turn + count * 31.0, false, Vector3(0, 0, 18))
				bar(at, at + Vector3(0, 0.08, 0), 0.02, leaf)
			block(at + Vector3(0, 0.07, 0.15), Vector3(0.09, 0.13, 0.012), paint(Color(0.9, 0.88, 0.78), 0.1), 0, false)
	sign_text("212  -  PLEASE DO NOT WATER THE LATE ONES TWICE", c + Vector3(-7.2, 1.1, 11.6), 0, 0.17, Color(0.95, 0.9, 0.7))
	bar(c + Vector3(-9.6, 1.0, 11.62), c + Vector3(-4.8, 1.0, 11.62), 0.05, bark)
	for x in [-9.4, -5.0]:
		tube(c + Vector3(x, 0, 11.62), 0.05, 1.0, bark, 1.0, false, 6)
	# A path of flat stones from the ladder to the tree and the water.
	for spec in [[0.0, 11.2], [0.3, 9.8], [0.9, 8.4], [1.2, 7.0], [1.0, 5.6], [0.6, 4.2], [2.6, 5.4], [3.9, 4.6]]:
		tube(c + Vector3(spec[0], -0.02, spec[1]), 0.62, 0.05, stone, 0.95, false, 9)
	for i in 34:
		var way := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(11.0, 14.6)
		if way.y > 4.0 and way.x < 5.0:
			continue
		art(["Grass_1", "Grass_2", "Bush_1", "Plant_2", "Grass_3", "Bush_3"][i % 6], pose(c + Vector3(way.x, 0, way.y), i * 50.0, rng.randf_range(0.35, 0.8)), Color(0.6, 0.95, 0.5))
	# The way back up, a bench, and the gardener.
	var ladder := c + Vector3(0, 0, 14.4)
	block(ladder + Vector3(0, 2.6, 0.5), Vector3(2.2, 5.2, 0.3), pale, 0, false)
	for side in [-0.4, 0.4]:
		bar(ladder + Vector3(side, 0, 0.2), ladder + Vector3(side, 5.4, 0.2), 0.08, steel)
	for i in 12:
		bar(ladder + Vector3(-0.4, 0.4 + i * 0.42, 0.2), ladder + Vector3(0.4, 0.4 + i * 0.42, 0.2), 0.06, steel)
	passage("GardenLadder", ladder + Vector3(0, 1.4, 0), "Climb back to the deck", Vector3(52.2, 0.15, 44.0), 90.0, Vector3(1.8, 2.6, 0.9))
	block(c + Vector3(3.4, 0.5, -5.4), Vector3(2.4, 0.12, 0.7), bark, 30.0)
	for side in [-0.9, 0.9]:
		block(c + Vector3(3.4, 0.22, -5.4) + Basis(Vector3.UP, deg_to_rad(30.0)) * Vector3(side, 0, 0), Vector3(0.14, 0.45, 0.6), bark, 30.0, false)
	anchor("mer_garden", c + Vector3(1.0, 0.02, 1.6), 0)
	cache("SeedLocker", c + Vector3(-11.4, 0, -5.2), 65, "Open the seed locker", [["ration_pack", 3], ["repair_kit", 1], ["circuit_board", 3], ["copper_coil", 3]])
	person("Wren Achterberg", "F_Worker", c + Vector3(-3.6, 0, 4.4), 200, "Gardener", {"lines": [
		"You climbed down the hatch. Good. Nobody who takes the lift ever finds this. There is no lift.",
		"One seedling for each ship that was due. Two hundred and twelve. When one comes in, I will plant it out properly. So far I have had no planting to do.",
		"The tree came as a stone in somebody's pocket. She was going to Rustfall. She asked me to look after it for an afternoon.",
		"It flowers all year. It should not. It began the night of the Quiet, and I have never had the heart to look up why."]}, "Idle_Neutral")
