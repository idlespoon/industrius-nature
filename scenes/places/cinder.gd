extends "res://scenes/places/place.gd"

## Cinder: Anvil Camp, a Compact mining camp; the Ring, pylons round a dead relay; the Deep Nine mine
## under the headframe; and a survey ship that never made it home.

const Climbing = preload("res://scenes/player/climbing.gd")
const AMBER := Color(1.0, 0.62, 0.22)
const WARM := Color(1.0, 0.82, 0.6)
const COOL := Color(0.75, 0.88, 1.0)
const HULL := Color(0.86, 0.84, 0.8)
const MINE := Vector3(-10, -46, -30)
const RING := Vector2(0, -96)
const LIFT := Vector2(-42, -40)
const WRECK := Vector2(98, -112)
const STATION := Vector3(60, -46, 24)
const STAR := Vector2(4, 86)
const FIRST := Vector2(-74, 62)
const DRIVER := Vector2(38, -66)
const FIRST_FACE := 135.0

var steel: Material
var dark: Material
var amber: Material
var yellow: Material
var rust: Material
var deep: Cavern


func _build() -> void:
	steel = paint(Color(0.24, 0.25, 0.27), 0.0, 0.5, 0.5)
	dark = paint(Color(0.09, 0.095, 0.105), 0.0, 0.4, 0.6)
	amber = paint(AMBER, 4.0)
	yellow = paint(Color(0.78, 0.47, 0.09), 0.0, 0.1, 0.65)
	rust = paint(Color(0.36, 0.2, 0.13), 0.0, 0.2, 0.85)
	deep = _dig()
	_camp()
	_operations()
	_stores()
	_refinery()
	_headframe()
	_mine()
	_ring_of_pylons()
	_wreck()
	_home_world()
	_array()
	_station_three()
	_split_star()
	_first_lander()
	_open_ground()
	_driver()
	_life()


func _camp() -> void:
	zone("Camp", Vector3(0, 0, -20), 230.0)
	var grey := Color(0.23, 0.225, 0.22, 0.85)
	track([Vector2(0, 14), Vector2(0, -20), Vector2(0, -56), Vector2(1, -80)], 7.0, grey)
	track([Vector2(-48, 11), Vector2(0, 9), Vector2(48, 11)], 6.0, grey)
	track([Vector2(0, -44), Vector2(-20, -43), Vector2(-36, -41)], 5.0, grey)
	track([Vector2(0, -44), Vector2(18, -44), Vector2(34, -40)], 5.0, grey)
	clear(0, -22, 44)
	clear_way([Vector2(0, -56), Vector2(0, -84)], 12.0)
	for z in [4.0, -10.0, -24.0, -38.0, -52.0]:
		lamp(-5.4, z, WARM)
		lamp(5.4, z - 7.0, WARM)
	board("ANVIL CAMP", -7.5, 8.3, 14.0, AMBER, 6.0)
	board("THE RING  1", 5.8, -56.0, 0.0, AMBER, 3.6)
	# Homes: pressure domes joined by a tube, with a greenhouse at the end.
	prop("Base_Large", Vector3(-15, 0, -31), 90, 1.25, HULL)
	prop("Base_Large", Vector3(15, 0, -30), -90, 1.25, HULL)
	prop("GeodesicDome", Vector3(28, 0, -29), 20, 1.2, HULL)
	prop("House_Cylinder", Vector3(-26.5, 0, -30), 0, 1.15, HULL)
	for spot in [[Vector3(21.8, 1.7, -29.5), 90.0], [Vector3(-21.6, 1.7, -30.5), 90.0]]:
		tube(spot[0] - Vector3(0, 1.7, 0), 0.5, 1.2, steel, 1.0, false)
		job(func(data: Dictionary) -> void:
			_shape(data, "tube1.00_24", paint(HULL.darkened(0.25), 0.0, 0.1), pose(spot[0], 0, 1.0, Vector3(0, 0, 90)) * Transform3D(Basis.from_scale(Vector3(1.25, 5.0, 1.25)), Vector3.ZERO))
			for x in [-1.6, 0.0, 1.6]:
				_shape(data, "ring0.090", steel, pose(spot[0] + Vector3(x, 0, 0), 0, 1.32, Vector3(0, 0, 90))))
		solid(spot[0], Vector3(5, 2.6, 2.6))
	for at in [Vector3(-15, 3.4, -25), Vector3(15, 3.4, -24), Vector3(28, 3.0, -23)]:
		light(at, WARM, 1.6, 9.0)
	light(Vector3(28, 2.6, -29), Color(0.95, 0.45, 1.0), 3.0, 9.0)
	art("Roof_Antenna", pose(Vector3(-26.5, 0.55, -30), 0, 1.15), HULL)
	# Power: rows of panels on the west side.
	for x in 4:
		for z in 4:
			stand("SolarPanel_Ground", -50.0 + x * 4.6, -21.0 + z * 6.2, 180, 2.0, Color(0.95, 0.95, 1.0))
	for z in 4:
		cable(Vector3(-51, 0.4, -20.0 + z * 6.2), Vector3(-35, 0.4, -20.0 + z * 6.2), 0.25)
	board("MIND THE CABLES", -33.6, -1.5, 90, AMBER, 3.6)
	# Mast, with the only voice the camp has.
	_mast(Vector2(46, 1))
	# Yard clutter where people left it.
	for spot in [["Prop_Crate_Large", 9.5, 4.5, 12.0], ["Prop_Crate", 12.6, 4.1, 40.0], ["Prop_Crate_Tarp", 9.0, 2.2, 5.0], ["Prop_Crate_Tarp_Large", 34.5, -8.0, 90.0],
			["Prop_Crate_Tarp", 34.0, -11.4, 80.0], ["Prop_Barrel1", 11.2, 2.4, 0.0], ["Prop_Barrel1", 11.9, 1.8, 70.0], ["Prop_Barrel2_Closed", -11.4, -1.8, 0.0],
			["Prop_Crate_Large", -9.0, -46.8, 4.0], ["Prop_Crate", -11.7, -47.2, 30.0], ["Prop_Barrel1", 8.2, -36.5, 0.0], ["Prop_Barrel1", 8.8, -37.2, 50.0], ["Prop_SatelliteDish", 9.4, -21.0, -30.0]]:
		stand(spot[0], spot[1], spot[2], spot[3])
	prop("Prop_Crate", Vector3(9.6, 1.5, 4.5), 25, 0.8)
	stand("Rover_1", -31.0, 4.0, 65, 1.0, Color(1.0, 0.78, 0.5))
	motes(Vector3(0, 3, -20), Vector3(90, 6, 70), 130, Color(0.8, 0.78, 0.74, 0.35), 0.05, 0.02, 0.12, 0.8, 12.0)
	hum("spaceEngineLow_002", Vector3(24, 2, -10), -16.0, 30.0, 0.7)
	anchor("giver", Vector3(-7.5, 0, -9.0), -90)
	anchor("board", Vector3(7.6, 0, -1.6), 90)
	person("Sable Okoro", "F_Worker", Vector3(-9.6, 0, -13.2), -110, "Camp cook", {"lines": [
		"Fresh off a ship? You still have colour in you. Canteen is behind me, and the air in there is free.",
		"Everything we dig goes to somebody else's sky. But the soup stays here, and the soup is good.",
		"If you go out to the Ring, take your time. People come back quiet from it, and then they eat a lot."]}, "Idle")
	person("Joss Wray", "M_Casual_Hoodie", Vector3(7.4, 0, -24.0), 100, "Off shift", {"lines": [
		"Twelve hours down, twelve hours up. I spend mine looking at the stars, since nobody charges for those.",
		"There is a fixed light over the north-east rim that is not a star. It blinks. I told the office. The office said to sleep more."]}, "Idle_Neutral")


func _mast(at: Vector2) -> void:
	var foot := on(at.x, at.y)
	var top := foot + Vector3(0, 17, 0)
	for i in 3:
		var way := Vector3(cos(TAU * i / 3.0), 0, sin(TAU * i / 3.0))
		bar(foot + way * 1.9, top + way * 0.25, 0.16, steel)
		solid_round(foot + way * 1.9, 0.25, 2.5)
		for j in 6:
			var other := Vector3(cos(TAU * (i + 1) / 3.0), 0, sin(TAU * (i + 1) / 3.0))
			var a := j / 6.0
			var b := (j + 1) / 6.0
			bar(foot + Vector3(0, 17 * a, 0) + way * lerpf(1.9, 0.25, a), foot + Vector3(0, 17 * b, 0) + other * lerpf(1.9, 0.25, b), 0.07, steel)
	ball(top + Vector3(0, 0.4, 0), 0.22, paint(Color(1.0, 0.15, 0.08), 6.0))
	light(top + Vector3(0, 0.4, 0), Color(1.0, 0.2, 0.1), 2.0, 10.0)
	art("kenney/satelliteDish_detailed", pose(foot + Vector3(0, 10.5, 1.0), 180, 2.4), HULL)


## The canteen and office, on the left when walking in from the pads.
func _operations() -> void:
	var from := Vector3(-27, 0.14, -20)
	var plain := ["WallAstra_Straight_Flat", "TopPlates_Straight"]
	var rib := ["WallAstra_Straight", "TopAstra_Straight"]
	var window := ["WallAstra_Straight_Flat_Window", "TopAstra_Straight"]
	var pipes := ["WallPipe_Straight", "TopCables_Straight"]
	var shell := ["WallBand_Straight", "TopPlates_Straight"]
	var shell_window := ["WallAstra_Straight_Flat_Window", "TopSimple_Straight"]
	hall(from, Vector2i(4, 3), ["Platform_Simple2", "Platform_Metal2"], "Platform_DarkPlates", {
		"N": [pipes, plain, rib, pipes], "S": [plain, window, window, plain], "W": [rib, plain, rib], "E": [plain, "door", plain]}, {
		"N": [shell, shell, shell, shell], "S": [shell, shell_window, shell_window, shell], "W": [shell, shell, shell], "E": [shell, "door", shell]},
		Color.WHITE, Color(1.0, 0.86, 0.7), Color(0.15, 0.145, 0.14), AMBER)
	sign_text("CANTEEN", Vector3(-9.86, 4.75, -14), 90, 0.75, AMBER)
	art("Prop_Fan_Big", pose(from + Vector3(4, 5.6, 4)))
	art("Prop_Fan_Small", pose(from + Vector3(11, 5.6, 8)))
	prop("Column_Pipes", from + Vector3(14, 5.5, 2))
	zone("Canteen", from + Vector3(8, 2, 6), 60.0)
	for spot in [Vector3(4.2, 0, 8.2), Vector3(9.2, 0, 8.2)]:
		prop("Prop_Desk_Large", from + spot, 90)
		for side in [-1.0, 1.0]:
			for z in [-1.2, 0.0, 1.2]:
				if absf(side * 3.0 + z * 2.0) < 4.5:
					prop("Prop_Chair", from + spot + Vector3(side * 1.55, 0, z), side * 90.0)
		art("Prop_Mug", pose(from + spot + Vector3(0.4, 1.0, 0.8), 40))
		art("Prop_Mug", pose(from + spot + Vector3(-0.5, 1.0, -0.9), 190))
	prop("Prop_Desk_L", from + Vector3(3.0, 0, 2.6), 180)
	prop("Prop_Desk_Medium", from + Vector3(6.2, 0, 2.4), 180)
	for x in [2.0, 4.2, 6.4]:
		prop("Prop_Shelves_WideTall", from + Vector3(x, 0, 0.62), 0)
		art("Prop_Barrel2_Closed", pose(from + Vector3(x - 0.4, 0.95, 0.6), 0, 0.7))
		art("Prop_HealthPack_Tube", pose(from + Vector3(x + 0.3, 1.1, 0.6), 0, 1.2))
	prop("Prop_Locker", from + Vector3(15.4, 0, 9.4), -90)
	prop("Prop_Locker", from + Vector3(15.4, 0, 10.5), -90)
	prop("Prop_Computer", from + Vector3(14.4, 0, 1.4), -20)
	art("Prop_HologramMap1", pose(from + Vector3(11.4, 1.0, 2.4), 0, 0.7))
	prop("Prop_Desk_Medium", from + Vector3(11.4, 0, 2.4), 0)
	for x in [3.0, 8.0, 13.0]:
		art("Prop_Light_Wide", pose(from + Vector3(x, 4.95, 6.5), 90))
		light(from + Vector3(x, 4.1, 6.5), WARM, 1.9, 8.5)
	light(from + Vector3(4, 2.4, 1.6), Color(1.0, 0.55, 0.25), 1.2, 5.0)
	motes(from + Vector3(3.2, 1.9, 2.4), Vector3(0.6, 0.4, 0.4), 14, Color(0.9, 0.9, 0.9, 0.12), 0.5, 0.5, 0.2, 0.7, 3.0)
	anchor("terminal_1", from + Vector3(13.0, 0, 4.4), 0)
	person("Marek Dunn", "M_Suit", from + Vector3(9.6, 0, 1.2), 180, "Site clerk", {"lines": [
		"Name, ship, cargo. No? Then sit. Everybody sits here sooner or later.",
		"On paper we are a camp. We have been a camp for thirty-one years. A town would have to be paid for.",
		"The old nine shaft is open again. Take the lift by the headframe, and take a light, and please do not take my rope."]}, "Idle_Neutral")


func _stores() -> void:
	var from := Vector3(13, 0.14, -15)
	var pipes := ["WallPipe_Straight", "TopCables_Straight"]
	var band := ["WallBand_Straight", "TopSimple_Straight"]
	var shell := ["WallBand_Straight", "TopPlates_Straight"]
	var shell_pipes := ["WallPipe_Straight", "TopCables_Straight"]
	zone("StoresHall", from + Vector3(8, 2, 4), 230.0) # the building itself, seen from afar; what stands inside comes later
	hall(from, Vector2i(4, 2), ["Platform_Metal2", "Platform_DarkPlates"], "Platform_DarkPlates", {
		"N": [band, pipes, pipes, band], "S": [band, band, band, band], "W": ["door", band], "E": [band, "door"]}, {
		"N": [shell, shell_pipes, shell_pipes, shell], "S": [shell, shell, shell_pipes, shell], "W": ["door", shell], "E": [shell, "door"]},
		Color(1.1, 1.05, 1.0), Color(1.0, 0.86, 0.7), Color(0.15, 0.145, 0.14), AMBER)
	sign_text("STORES AND REPAIR", Vector3(21, 5.55, -5.92), 0, 0.72, AMBER)
	zone("Stores", from + Vector3(8, 2, 4), 55.0)
	for spot in [["Prop_Shelves_WideTall", 5.4, 0.7, 0.0], ["Prop_Shelves_WideTall", 7.6, 0.7, 0.0], ["Prop_Shelves_WideTall", 9.8, 0.7, 0.0], ["Prop_Crate_Tarp", 13.8, 1.6, 10.0], ["Prop_Crate", 12.0, 1.3, 85.0],
			["Prop_Desk_Large", 6.4, 5.2, 0.0], ["Prop_GunRack", 11.4, 7.1, 180.0], ["Prop_Locker", 2.4, 7.5, 180.0], ["Prop_Locker", 3.5, 7.5, 180.0], ["Prop_Barrel1", 13.0, 7.2, 0.0], ["Prop_Barrel1", 12.4, 6.6, 0.0]]:
		prop(spot[0], from + Vector3(spot[1], 0, spot[2]), spot[3])
	for x in [5.1, 6.0, 7.3, 8.1, 9.5, 10.2]:
		art(["Prop_Ammo_Closed", "Prop_Mine", "Prop_Ammo_Small", "Prop_Barrel2_Closed"][int(x * 7) % 4], pose(from + Vector3(x, 0.95 + fmod(x * 3.0, 2.0), 0.7), x * 40.0, 0.75))
	art("Prop_Syringe", pose(from + Vector3(6.0, 1.05, 5.0), 0, 0.5, Vector3(90, 0, 0)))
	art("Pickup_Thunder", pose(from + Vector3(7.4, 1.35, 5.2), 20, 0.5))
	art("Prop_Screen", pose(from + Vector3(5.2, 1.02, 5.4), 160))
	for x in [4.0, 12.0]:
		art("Prop_Light_Wide", pose(from + Vector3(x, 4.95, 4)))
		light(from + Vector3(x, 4.1, 4), COOL, 1.8, 8.5)
	anchor("vendor", from + Vector3(6.6, 0, 3.2), 180)


## Ore goes in at one end and glows out of the other.
func _refinery() -> void:
	zone("Refinery", Vector3(42, 4, -36), 240.0)
	var pale := paint(Color(0.55, 0.54, 0.52), 0.0, 0.25, 0.6)
	block(Vector3(42, 0.1, -36), Vector3(22, 0.5, 26), paint(Color(0.2, 0.2, 0.21), 0.0, 0.1, 0.9))
	ramp(Vector3(31, 0.35, -40), -90, 5.0, 2.2, 0.42, steel)
	ramp(Vector3(42, 0.35, -23), 0, 5.0, 2.2, 0.42, steel)
	for spot in [[Vector3(47, 0.3, -44), 3.0, 11.0], [Vector3(47, 0.3, -36.6), 3.0, 11.0], [Vector3(47.6, 0.3, -29), 2.4, 8.0]]:
		tube(spot[0], spot[1], spot[2], pale)
		if spot[0].z > -40.0:
			tube(spot[0] + Vector3(0, spot[2], 0), spot[1], 1.2, pale, 0.35, false)
		for y in [1.2, spot[2] * 0.5, spot[2] - 0.4]:
			ring(spot[0] + Vector3(0, y, 0), spot[1] * 1.03, spot[1] * 0.06, yellow)
	# The furthest tank has a flat lid and a ladder: the best view over the camp.
	tube(Vector3(47, 11.3, -44), 2.9, 0.02, steel, 1.0, false)
	bar(Vector3(47, 11.3, -44), Vector3(47, 11.8, -44), 0.35, yellow)
	Climbing.add_ladder(self, "TankLadder", Vector3(43.86, 0.35, -44), -PI * 0.5, 10.95)
	# Smelter: a squat furnace with a burning mouth and two stacks.
	block(Vector3(38.5, 2.6, -34), Vector3(6.5, 4.6, 6.5), rust)
	block(Vector3(38.5, 5.2, -34), Vector3(5.0, 0.9, 5.0), dark)
	block(Vector3(38.5, 1.7, -30.7), Vector3(3.4, 2.0, 0.4), dark)
	block(Vector3(38.5, 1.7, -30.48), Vector3(2.8, 1.4, 0.06), paint(Color(1.0, 0.36, 0.06), 5.0), 0, false)
	light(Vector3(38.5, 1.9, -28.8), Color(1.0, 0.42, 0.12), 4.0, 12.0)
	block(Vector3(38.5, 0.45, -28.2), Vector3(1.2, 0.3, 4.6), dark)
	block(Vector3(38.5, 0.62, -28.2), Vector3(0.8, 0.06, 4.4), paint(Color(1.0, 0.45, 0.08), 6.0), 0, false)
	for x in [37.0, 40.0]:
		tube(Vector3(x, 5.6, -35), 0.7, 11.0, rust, 0.8)
		ring(Vector3(x, 16.4, -35), 0.66, 0.1, amber)
		motes(Vector3(x, 19.0, -35), Vector3(0.8, 2.5, 0.8), 64, Color(0.5, 0.48, 0.46, 0.15), 4.0, 1.8, 0.5, 0.0, 6.0)
	for y in [2.0, 3.1]:
		bar(Vector3(41.7, y, -35), Vector3(44.4, y, -36.0), 0.45, steel)
		bar(Vector3(41.7, y, -33), Vector3(45.4, y, -29.6), 0.45, steel)
	bar(Vector3(47, 11.8, -44), Vector3(47, 11.8, -36.6), 0.35, yellow)
	bar(Vector3(47, 11.8, -36.6), Vector3(47.6, 8.6, -29), 0.35, yellow)
	# Belt that brings rock from the headframe side.
	var high := Vector3(38.5, 6.4, -37.0)
	var low := Vector3(33.0, 1.2, -46.5)
	bar(low, high, 1.3, dark, true)
	bar(low + Vector3(0, 0.7, 0), high + Vector3(0, 0.7, 0), 0.9, paint(Color(0.16, 0.15, 0.14)))
	for t in [0.15, 0.5, 0.85]:
		var at := low.lerp(high, t)
		block(Vector3(at.x, at.y * 0.5, at.z), Vector3(0.3, at.y, 0.3), yellow)
	for i in 9:
		art(["Rock_1", "Rock_2", "Rock_3"][i % 3], pose(low.lerp(high, i / 9.0) + Vector3(0, 0.95, 0), i * 70.0, 0.16), Color(0.5, 0.48, 0.47))
	for spot in [[31.5, -48.0, 0.8], [34.4, -49.6, 1.0], [30.0, -51.0, 0.7]]:
		art("Rock_Large_1", pose(on(spot[0], spot[1]) - Vector3(0, 0.6, 0), spot[0] * 40.0, spot[2] * 0.7), Color(0.42, 0.4, 0.4))
		solid_round(on(spot[0], spot[1]) - Vector3(0, 1, 0), 2.6 * spot[2] * 0.7, 2.6)
	for spot in [["Prop_Crate_Large", 34.5, -26.0, 0.0], ["Prop_Crate_Large", 35.6, -28.0, 3.0], ["Prop_Barrel1", 51.0, -25.0, 0.0], ["Prop_Barrel1", 51.8, -25.6, 0.0], ["Prop_Computer", 42.6, -28.5, 200.0]]:
		prop(spot[0], Vector3(spot[1], 0.35, spot[2]), spot[3])
	for z in [-24.5, -47.5]:
		light(Vector3(33, 5, z), WARM, 2.0, 12.0)
		tube(Vector3(33, 0.3, z), 0.08, 5.0, steel, 1.0, false, 8)
	hum("spaceEngineLow_000", Vector3(38.5, 3, -32), -6.0, 40.0, 0.6)
	sign_text("HOT", Vector3(38.5, 3.3, -30.62), 0, 0.7, Color(1.0, 0.4, 0.15))
	clear(42, -36, 18)
	person("Pell Aster", "M_Worker", Vector3(35.6, 0.35, -30.0), 60, "Furnace hand", {"lines": [
		"Keep behind the yellow. The floor is hot, the pipes are hot, and I am in a mood.",
		"Iron from the hills, copper when a hauler brings it. Pour it, plate it, ship it. Somewhere there is a station made of my Tuesdays."]}, "Interact")


## The tower over the shaft, and the lift down.
func _headframe() -> void:
	zone("Headframe", Vector3(LIFT.x, 6, LIFT.y), 260.0)
	var foot := on(LIFT.x, LIFT.y)
	var base := foot.y + 0.35
	block(Vector3(LIFT.x, base - 1.4, LIFT.y), Vector3(15, 2.8, 13), paint(Color(0.2, 0.2, 0.21), 0.0, 0.1, 0.9))
	ramp(Vector3(LIFT.x + 7.5, base, LIFT.y), 90, 5.0, 3.0, 0.55, steel)
	var top := Vector3(LIFT.x, base + 17.0, LIFT.y)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var leg := Vector3(LIFT.x + x * 3.2, base, LIFT.y + z * 3.2)
			bar(leg, top + Vector3(x * 1.4, 0, z * 1.4), 0.42, yellow)
			solid(leg + Vector3(-x * 0.15, 1.5, -z * 0.15), Vector3(0.6, 3.2, 0.6))
	for i in 5:
		var a := i / 5.0
		var b := (i + 1) / 5.0
		var ra := lerpf(3.2, 1.4, a)
		var rb := lerpf(3.2, 1.4, b)
		for turn in 4:
			var spin := Basis(Vector3.UP, turn * PI * 0.5)
			if i == 0 and turn == 1:
				continue # the side people walk in
			bar(Vector3(LIFT.x, base + 17 * a, LIFT.y) + spin * Vector3(ra, 0, -ra), Vector3(LIFT.x, base + 17 * b, LIFT.y) + spin * Vector3(rb, 0, rb), 0.14, yellow)
			bar(Vector3(LIFT.x, base + 17 * b, LIFT.y) + spin * Vector3(rb, 0, -rb), Vector3(LIFT.x, base + 17 * b, LIFT.y) + spin * Vector3(rb, 0, rb), 0.2, yellow)
	block(top + Vector3(0, 0.15, 0), Vector3(4.6, 0.3, 4.6), steel)
	# Winding wheels, turning slowly.
	job(func(data: Dictionary) -> void:
		for z in [-0.8, 0.8]:
			var hub := Node3D.new()
			hub.position = top + Vector3(0, 2.4, z)
			data.node.add_child(hub)
			var wheel := MeshInstance3D.new()
			wheel.mesh = TorusMesh.new()
			wheel.mesh.outer_radius = 2.1
			wheel.mesh.inner_radius = 1.85
			wheel.rotation_degrees.x = 90
			wheel.material_override = dark
			hub.add_child(wheel)
			for i in 6:
				var spoke := MeshInstance3D.new()
				spoke.mesh = BoxMesh.new()
				spoke.mesh.size = Vector3(0.1, 3.8, 0.1)
				spoke.rotation.z = PI * i / 6.0
				spoke.material_override = yellow
				hub.add_child(spoke)
			hub.create_tween().set_loops().tween_property(hub, "rotation:z", TAU, 14.0).as_relative())
	for z in [-0.8, 0.8]:
		for x in [-1.0, 1.0]:
			bar(top + Vector3(x * 1.2, 0.3, z), top + Vector3(0, 2.4, z), 0.16, steel)
		bar(top + Vector3(-2.0, 2.4, z), Vector3(LIFT.x - 2.0, base + 3.4, LIFT.y + z), 0.05, dark)
	# Lift cage: dark shaft behind a lit gate.
	block(Vector3(LIFT.x - 1.4, base + 1.7, LIFT.y), Vector3(2.6, 3.4, 3.8), dark)
	block(Vector3(LIFT.x - 1.4, base + 3.5, LIFT.y), Vector3(3.0, 0.24, 4.2), yellow)
	block(Vector3(LIFT.x - 0.04, base + 1.45, LIFT.y), Vector3(0.08, 2.7, 2.5), paint(Color(0.02, 0.02, 0.025)), 0, false)
	for i in 6:
		block(Vector3(LIFT.x + 0.04, base + 1.45, LIFT.y - 1.1 + i * 0.44), Vector3(0.05, 2.7, 0.05), yellow, 0, false)
	block(Vector3(LIFT.x + 0.06, base + 2.95, LIFT.y), Vector3(0.1, 0.12, 2.6), amber, 0, false)
	light(Vector3(LIFT.x + 1.4, base + 2.9, LIFT.y), AMBER, 2.4, 9.0)
	light(top + Vector3(0, 4.9, 0), Color(1.0, 0.2, 0.1), 2.0, 12.0)
	ball(top + Vector3(0, 4.9, 0), 0.2, paint(Color(1.0, 0.15, 0.08), 6.0))
	bar(top + Vector3(0, 0.3, 0), top + Vector3(0, 4.8, 0), 0.08, steel)
	sign_text("DEEP NINE", Vector3(LIFT.x + 3.35, base + 4.0, LIFT.y), 90, 0.6, AMBER)
	passage("DeepNineLift", Vector3(LIFT.x + 0.3, base + 1.3, LIFT.y), "Ride the lift down to Deep Nine", deep.on(0.5, 1.5, 0.15), 180.0, Vector3(0.9, 2.6, 2.8))
	for spot in [["Prop_Crate_Large", -47.0, -36.0, 90.0], ["Prop_Barrel1", -38.0, -35.2, 0.0], ["Prop_Barrel1", -38.9, -35.0, 0.0], ["Prop_Crate", -47.2, -44.4, 12.0]]:
		prop(spot[0], Vector3(spot[1], base, spot[2]), spot[3])
	hum("engineCircular_001", top, -8.0, 45.0, 0.6)
	clear(LIFT.x, LIFT.y, 13)
	person("Ivo Tarn", "M_Spacesuit", Vector3(LIFT.x + 4.4, base, LIFT.y + 2.6), 60, "Lift keeper", {"lines": [
		"Going down? The cage stops where the light stops. After that you walk.",
		"They sank nine shafts here. Eight found iron. Nine found a hole that was already there.",
		"The old crew kept a camp on the west side. If you find a gap behind their bunks, you did not hear it from me."]}, "Idle_Neutral")


func _dig() -> Cavern:
	var cave := Cavern.new(MINE, 90)
	cave.domes = [[Vector2(0, 0), 9.0, 7.5], [Vector2(31, -10), 14.0, 11.0], [Vector2(27, 21), 9.5, 6.5], [Vector2(-26, -7), 9.0, 6.0], [Vector2(-37, 17), 8.5, 8.5]]
	cave.tunnels = [[Vector2(0, 0), Vector2(31, -10), 2.9, 4.4], [Vector2(31, -10), Vector2(27, 21), 2.7, 4.0], [Vector2(0, 0), Vector2(-26, -7), 2.8, 4.2],
		[Vector2(-26, -7), Vector2(-34, 3), 1.7, 3.0], [Vector2(-34, 3), Vector2(-37, 17), 1.6, 3.0], [Vector2(0, 0), Vector2(2, 14), 2.6, 4.0]]
	cave.pools = [[Vector2(28, 22), 6.0, 1.3]]
	return cave


func _mine() -> void:
	zone("Mine", MINE, 95.0)
	var cave := deep
	cavern(cave, {"rock": Color(0.5, 0.46, 0.43), "dark": Color(0.24, 0.22, 0.22), "dust": Color(0.4, 0.37, 0.34), "vein_color": Color(1.0, 0.45, 0.12), "vein": 0.8}, Color(0.6, 0.62, 0.7), 0.55)
	# Lift at the bottom.
	var lift := cave.on(2, 9.6)
	block(lift + Vector3(0, 1.7, 1.2), Vector3(3.8, 3.8, 2.4), dark)
	block(lift + Vector3(0, 3.4, 0.6), Vector3(4.2, 0.24, 3.6), yellow)
	for i in 6:
		block(lift + Vector3(-1.1 + i * 0.44, 1.45, -0.04), Vector3(0.05, 2.7, 0.05), yellow, 0, false)
	block(lift + Vector3(0, 2.95, -0.06), Vector3(2.6, 0.12, 0.1), amber, 0, false)
	light(lift + Vector3(0, 2.8, -1.4), AMBER, 2.4, 10.0)
	passage("DeepNineLiftUp", lift + Vector3(0, 1.3, -0.3), "Ride the lift up to Anvil Camp", Vector3(LIFT.x + 4.6, on(LIFT.x, LIFT.y).y + 0.5, LIFT.y), -90.0, Vector3(2.8, 2.6, 0.9))
	# Props that hold the roof, and lamps on them.
	for spot in [[8, -2.6, 72.0], [14, -4.5, 72.0], [20, -6.4, 72.0], [-9, -2.4, 105.0], [-15, -4.0, 105.0], [30, 6.0, 7.0], [29, 12.0, 7.0]]:
		_arch(cave, spot[0], spot[1], spot[2])
	# Rails to the big gallery.
	for side in [-0.5, 0.5]:
		var last := cave.on(3, -1 + side, 0.1)
		for i in range(1, 13):
			var next := cave.on(3 + i * 2.0, -1 + side - i * 0.66, 0.1)
			bar(last, next, 0.08, steel)
			last = next
	for i in 24:
		var at := cave.on(3.5 + i, -1.15 - i * 0.33, 0.04)
		block(at, Vector3(0.22, 0.08, 1.7), paint(Color(0.17, 0.12, 0.08)), 18, false)
	_cart(cave.on(15.0, -4.95, 0.1), 18)
	_cart(cave.on(25.0, -8.25, 0.1), 18)
	# The gallery: what they came for.
	for spot in [[38, -17], [41, -8], [34, -21], [25, -18], [40, -2], [33, 0.5], [22, -14]]:
		resource("iron_deposit", cave.on(spot[0], spot[1], -0.05), spot[0] * 31.0)
	resource("copper_deposit", cave.on(28, -21, -0.05), 40)
	resource("copper_deposit", cave.on(43, -12, -0.05), 200)
	for spot in [[36, -4, 1.0], [27, -4.5, 0.8]]:
		var at := cave.on(spot[0], spot[1])
		tube(at, 0.05, 2.4, steel, 1.0, false, 8)
		block(at + Vector3(0, 2.4, 0), Vector3(0.7, 0.35, 0.2), paint(COOL, 5.0), 40, false)
		light(at + Vector3(0, 2.5, 0), COOL, 3.2, 17.0, spot[0] == 36)
	prop("Prop_Crate_Large", cave.on(30.5, -14.5), 25)
	prop("Prop_Barrel1", cave.on(32.8, -15.0), 0)
	prop("Prop_Computer", cave.on(34.0, -12.5), 210)
	# Flooded sump.
	water(MINE + Vector3(28, -0.45, 22), 5.8, Color(0.03, 0.09, 0.1, 0.82))
	crystals(cave.on(33.5, 24), 5, 1.8, Color(0.3, 0.85, 1.0), 1.1, 4)
	crystals(cave.on(24, 27.0), 4, 1.3, Color(0.3, 0.85, 1.0), 1.1, 9)
	# The old camp, left in a hurry.
	for spot in [["Prop_Desk_Medium", -27, -11.5, 170.0], ["Prop_Locker", -23.4, -12.6, 170.0], ["Prop_Crate_Tarp", -30.6, -10.0, 30.0], ["Prop_Shelves_ThinShort", -21.0, -10.8, 150.0]]:
		prop(spot[0], cave.on(spot[1], spot[2]), spot[3])
	for x in [-29.5, -26.0]:
		block(cave.on(x, -2.2, 0.35), Vector3(0.95, 0.25, 2.1), steel, 14)
		block(cave.on(x, -2.2, 0.54), Vector3(0.85, 0.14, 2.0), paint(Color(0.3, 0.16, 0.1)), 14, false)
	art("Prop_Mug", pose(cave.on(-26.4, -11.4, 0.92), 30))
	light(cave.on(-26.0, -8.5, 2.2), Color(1.0, 0.6, 0.28), 1.5, 9.0)
	block(cave.on(-26.0, -8.5, 0.18), Vector3(0.28, 0.36, 0.28), amber, 20, false)
	sign_text("DAY 40. IT SINGS THROUGH THE WEST WALL.", cave.on(-31.5, -1.5, 1.9), 122, 0.17, Color(0.85, 0.8, 0.72), false)
	cache("OldCampLocker", cave.on(-29.0, -13.2), 170, "Search the old locker", [["iron_plate", 6], ["fastener", 12], ["ration_pack", 2]])
	# Behind the bunks: a hollow lined with crystal that was here before anybody dug.
	for i in 9:
		var way := TAU * i / 9.0 + 0.3
		if absf(angle_difference(way, -PI * 0.5 + 0.2)) < 0.5:
			continue
		var at := Vector2(-37, 17) + Vector2.from_angle(way) * 6.4
		crystals(cave.on(at.x, at.y), 5, 1.6 + (i % 3) * 0.9, Color(1.0, 0.55, 0.2) if i % 3 else Color(0.75, 0.4, 1.0), 1.3, 30 + i, i % 2 == 0)
	ring(cave.on(-37, 17, 2.4), 1.5, 0.1, paint(Color(1.0, 0.75, 0.4), 4.0), Vector3(74, 0, 0))
	motes(cave.on(-37, 17, 2.6), Vector3(9, 5, 9), 60, Color(1.0, 0.7, 0.35, 0.8), 0.07, 0.2, 0.3, 2.5, 6.0)
	hum("forceField_001", cave.on(-37, 17, 1.0), -10.0, 26.0, 0.5)
	cache("SingersHoard", cave.on(-39.5, 19.5), 30, "Open the singers' box", [["circuit_board", 3], ["steel_component", 4], ["copper_coil", 1], ["ammo_ball", 20]])
	anchor("secret_1", cave.on(-36, 15.5), 180)
	hum("spaceEngineLow_003", cave.on(6, 0, 2.0), -18.0, 60.0, 0.4)
	motes(MINE + Vector3(10, 3, 0), Vector3(70, 5, 40), 90, Color(0.8, 0.75, 0.7, 0.3), 0.05, 0.02, 0.1, 0.8, 10.0)
	camp("DeepGallery", cave.on(33, -8, 0.3), ["skitter", "skitter", "trilobite"], 3, 5.0)


func _arch(cave: Cavern, x: float, z: float, yaw: float) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	var at := cave.on(x, z)
	for side in [-1.0, 1.0]:
		block(at + turn * Vector3(side * 1.9, 1.4, 0), Vector3(0.24, 3.6, 0.24), rust, yaw)
	block(at + turn * Vector3(0, 3.15, 0), Vector3(4.3, 0.28, 0.3), rust, yaw)
	block(at + turn * Vector3(0.6, 2.93, 0), Vector3(0.5, 0.12, 0.16), paint(WARM, 4.0), yaw, false)
	light(at + turn * Vector3(0.6, 2.6, 0), WARM, 1.5, 8.0)


func _cart(at: Vector3, yaw: float) -> void:
	block(at + Vector3(0, 0.75, 0), Vector3(1.7, 0.75, 1.1), rust, yaw)
	block(at + Vector3(0, 0.3, 0), Vector3(1.5, 0.16, 0.8), dark, yaw, false)
	for i in 4:
		art("Rock_%d" % (i % 3 + 1), pose(at + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(-0.5 + i * 0.33, 1.05, 0.1 - (i % 2) * 0.25), i * 80.0, 0.14), Color(0.5, 0.4, 0.36))


## A dead relay with a circle of pylons that still ring when the ground shifts.
func _ring_of_pylons() -> void:
	zone("Ring", Vector3(RING.x, 8, RING.y), 330.0)
	var stone := paint(Color(0.15, 0.155, 0.17), 0.0, 0.35, 0.45)
	var pale := paint(Color(0.42, 0.42, 0.45), 0.0, 0.3, 0.5)
	var top := terrace(RING.x, RING.y, 19.0, stone, 0.25)
	var middle := Vector3(RING.x, top, RING.y)
	ring(middle + Vector3(0, 0.02, 0), 18.9, 0.35, pale)
	for r in [6.6, 11.5]:
		ring(middle, r, 0.12, amber)
	clear(RING.x, RING.y, 24)
	# Way up from the camp side, long enough for any lift the ground gives.
	var gate := on(RING.x, RING.y + 19.0 + 9.0)
	ramp(Vector3(RING.x, top, RING.y + 18.6), 0, 7.0, 9.4, top - gate.y + 0.1, stone)
	for i in 12:
		var way := TAU * i / 12.0 + PI / 12.0
		var out := Vector3(cos(way), 0, sin(way))
		if i in [2, 3]:
			continue # the way in
		var tall := 9.0 + 3.0 * sin(i * 2.4)
		var fallen: bool = i == 7
		var foot := middle + out * 15.6
		var yaw := -rad_to_deg(way) - 90.0
		if fallen:
			block(foot + Vector3(0, 0.7, 0) - out * 0.6, Vector3(1.5, 1.2, 8.0), stone, yaw + 14)
			continue
		block(foot + Vector3(0, 0.5, 0), Vector3(2.6, 1.0, 2.2), pale, yaw)
		block(foot + Vector3(0, tall * 0.5, 0), Vector3(1.5, tall, 1.0), stone, yaw, true, Vector3(-3.0, 0, 0))
		var inner := foot - out * 0.62
		block(inner + Vector3(0, tall * 0.52, 0) + out * 0.05, Vector3(0.16, tall * 0.72, 0.12), amber if i % 4 else paint(Color(0.55, 0.9, 1.0), 4.0), yaw, false, Vector3(-3.0, 0, 0))
		if i % 2 == 0:
			light(foot - out * 1.8 + Vector3(0, 2.4, 0), AMBER, 1.8, 9.0)
	# The relay in the middle: a broken spire in a tilted hoop that still floats.
	tube(middle, 3.4, 0.7, pale, 0.86, true, 8)
	for i in 3:
		var way := TAU * i / 3.0
		var out := Vector3(cos(way), 0, sin(way))
		bar(middle + out * 2.2 + Vector3(0, 0.6, 0), middle + out * 0.6 + Vector3(0, 15.0 - i * 2.4, 0), 0.62, stone)
	solid_round(middle, 2.2, 6.0)
	tube(middle + Vector3(0, 0.6, 0), 0.4, 11.5, paint(Color(1.0, 0.7, 0.35), 1.8), 0.25, false, 8)
	light(middle + Vector3(0, 6, 0), AMBER, 3.0, 20.0)
	job(func(data: Dictionary) -> void:
		for spec in [[7.6, 0.34, 11.5, 14.0, 46.0], [5.2, 0.2, 13.2, -22.0, -31.0]]:
			var hoop := Node3D.new()
			hoop.position = middle + Vector3(0, spec[2], 0)
			hoop.rotation_degrees.z = spec[3]
			data.node.add_child(hoop)
			for i in 11:
				if i in [3, 8]:
					continue # broken out
				for j in 3:
					var piece := MeshInstance3D.new()
					piece.mesh = BoxMesh.new()
					var way := TAU * (i + j / 3.0) / 11.0
					piece.mesh.size = Vector3(spec[1] * 2.0, spec[1] * 3.0, TAU * spec[0] / 33.0 * (0.95 if j < 2 else 0.6))
					piece.position = Vector3(cos(way), 0, sin(way)) * spec[0]
					piece.rotation.y = -way
					piece.material_override = pale if j != 1 else amber
					hoop.add_child(piece)
			sway(hoop, spec[4], 0.5, 9.0))
	motes(middle + Vector3(0, 7, 0), Vector3(30, 13, 30), 120, Color(1.0, 0.75, 0.42, 0.8), 0.09, 0.25, 0.25, 2.5, 9.0)
	hum("forceField_002", middle + Vector3(0, 3, 0), -4.0, 60.0, 0.45)
	for spec in [["cin_amber", -45.0], ["cin_cyan", 45.0], ["cin_violet", 135.0], ["cin_white", 225.0]]:
		var way := deg_to_rad(spec[1])
		anchor(spec[0], middle + Vector3(sin(way), 0, cos(way)) * 8.8, spec[1])
	anchor("cin_shard", middle + Vector3(0, 0, 5.0), 180)
	anchor("cin_log", middle + Vector3(-5.5, 0, 14.4), 200)
	anchor("landmark_1", middle + Vector3(3.4, 0, 13.0), 0)
	person("Tomas Vey", "F_Adventurer", middle + Vector3(5.6, 0, 14.8), 30, "Wayfinder", {"lines": [
		"Listen. No, with your feet. There. Every forty minutes, the whole Ring hums a third below the last time.",
		"Forty years ago it carried voices from every world we know. One night it stopped, all of it, between one word and the next.",
		"The miners think it is scrap. I think it is waiting."]}, "Idle_Neutral")
	camp("RingWatch", on(-34, -104, 0.4), ["watcher", "watcher", "stinger"], 2, 6.0)


## A survey ship nose-down in the far crater wall.
func _wreck() -> void:
	zone("Wreck", Vector3(WRECK.x, 2, WRECK.y), 160.0)
	var at := on(WRECK.x, WRECK.y)
	art("Spaceship_FinnTheFrog", pose(at + Vector3(0, 1.4, 0), 215, 1.15, Vector3(17, 0, -14)), Color(0.5, 0.47, 0.42))
	solid(at + Vector3(0, 1.2, 0), Vector3(7.5, 3.4, 4.0), 215, Vector3(17, 0, -14))
	for spot in [[-7, 3, 30.0], [-11, 6, 80.0], [6, 5, 140.0], [-4, 8, 200.0]]:
		art("Prop_WallBand_BrokenPlate", pose(on(WRECK.x + spot[0], WRECK.y + spot[1], 0.1), spot[2], 0.7, Vector3(8, 0, 12)), Color(0.8, 0.7, 0.6))
	stand("Prop_Crate_Tarp", WRECK.x - 6, WRECK.y + 1.0, 60)
	stand("Prop_Barrel1", WRECK.x + 5.5, WRECK.y + 2.6, 0)
	var beacon := on(WRECK.x - 3.5, WRECK.y + 4.5)
	tube(beacon, 0.12, 1.6, steel, 1.0, false, 8)
	ball(beacon + Vector3(0, 1.7, 0), 0.16, paint(Color(0.3, 1.0, 0.6), 7.0))
	job(func(data: Dictionary) -> void:
		var blink := OmniLight3D.new()
		blink.position = beacon + Vector3(0, 1.9, 0)
		blink.light_color = Color(0.3, 1.0, 0.6)
		blink.omni_range = 16.0
		data.node.add_child(blink)
		var beat := blink.create_tween().set_loops()
		beat.tween_property(blink, "light_energy", 5.0, 0.15)
		beat.tween_property(blink, "light_energy", 0.0, 0.7)
		beat.tween_interval(1.6))
	cache("SurveyLocker", on(WRECK.x - 1.0, WRECK.y + 5.6), 200, "Open the pilot's locker", [["hunting_rifle", 1], ["ammo_rifle", 20], ["repair_kit", 1], ["copper_wire", 10]])
	anchor("secret_2", on(WRECK.x + 3.0, WRECK.y + 6.5), 0)
	clear(WRECK.x, WRECK.y, 12)


## The world everyone here came from, hanging over the Ring. It is lit from the side the sun is on.
func _home_world() -> void:
	zone("HomeWorld", Vector3.ZERO, 420.0)
	job(func(data: Dictionary) -> void:
		var globe := MeshInstance3D.new()
		globe.mesh = SphereMesh.new()
		globe.mesh.radius = 125.0
		globe.mesh.height = 250.0
		globe.mesh.radial_segments = 96
		globe.mesh.rings = 48
		globe.position = Vector3(-380, 330, -640)
		globe.rotation_degrees = Vector3(12, 40, 23)
		globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var look := ShaderMaterial.new()
		look.shader = load("res://scenes/space/shaders/planet.gdshader")
		for spec in [["low", Color(0.16, 0.35, 0.55)], ["mid", Color(0.26, 0.42, 0.2)], ["high", Color(0.85, 0.9, 0.95)], ["air", Color(0.45, 0.7, 1.0)], ["star_color", Color(1.0, 0.95, 0.86)]]:
			look.set_shader_parameter(spec[0], spec[1])
		look.set_shader_parameter("star_dir", Vector3(0.75, 0.3, 0.6))
		look.set_shader_parameter("clouds", 0.55)
		look.set_shader_parameter("wet", 1.0)
		globe.material_override = look
		data.node.add_child(globe))


## Three dishes that stopped listening to the sky a long time ago. The last one has fallen.
func _array() -> void:
	zone("Array", Vector3(80, 8, 0), 300.0)
	var shell := weathered(Color(0.74, 0.73, 0.7), Color(0.38, 0.33, 0.29), 0.2, 0.7, 0.1)
	_dish(Vector2(78, -36), 132.0, 38.0, 9.5, shell)
	_dish(Vector2(82, -2), 118.0, 46.0, 9.5, shell)
	track([Vector2(48, 11), Vector2(62, 8), Vector2(70, -8), Vector2(68, -36)], 5.0, Color(0.23, 0.225, 0.22, 0.85))
	clear_way([Vector2(50, 10), Vector2(62, 8), Vector2(70, -8), Vector2(68, -36)], 7.0)
	for spot in [Vector2(56, 5.5), Vector2(64, 11), Vector2(64.5, -20), Vector2(63.5, -36)]:
		lamp(spot.x, spot.y, COOL)
	board("LISTENING ARRAY", 58.0, 17.5, -90.0, AMBER, 5.4)
	# The hut, with the desk outside because the air is the same on both sides now.
	# Beside the road, not on it: its walls are solid.
	var hut := on(59.2, -1.4)
	clear(59.2, -1.4, 5.5)
	prop("House_Cylinder", hut, 90, 1.2, HULL)
	light(hut + Vector3(3.6, 2.6, -1.0), WARM, 2.0, 9.0)
	cable(hut + Vector3(0, 4.0, 0), on(82, -2, 6.5), 1.6)
	cable(on(82, -2, 6.5), on(78, -36, 6.5), 3.0)
	for spot in [["Prop_Desk_Medium", 69.5, 4.6, 200.0], ["Prop_Computer", 67.2, 5.4, 160.0], ["Prop_Crate_Tarp", 71.8, 6.0, 30.0], ["Prop_Barrel1", 60.4, 4.6, 0.0]]:
		stand(spot[0], spot[1], spot[2], spot[3])
	anchor("terminal_2", on(69.6, 2.6), 0)
	anchor("landmark_2", on(73.5, -10.0), 90)
	person("Wen Ashby", "F_SciFi", on(68.2, -3.2), -60, "Listens", {"lines": [
		"Three dishes. Two work. All three were pointed at the same patch of sky for eleven years, and it never said a word.",
		"I read the old logs. They were not logging the sky. The numbers only make sense if you turn the page upside down.",
		"Station three? It fell. They wrote 'storm damage'. On a moon with no weather."]}, "Idle_Neutral")
	hum("computerNoise_002", hut + Vector3(3, 1.5, 0), -14.0, 14.0, 0.7)
	_fallen_dish(shell)


## A radio dish on its mount. turn is the way it faces, up its height above the horizon, both in degrees.
func _dish(at: Vector2, turn: float, up: float, radius: float, shell: Material) -> void:
	var foot := on(at.x, at.y)
	_dish_mount(foot)
	clear(at.x, at.y, 8.0)
	job(func(data: Dictionary) -> void:
		var head := Node3D.new()
		head.position = foot + Vector3(0, 9.4, 0)
		head.rotation_degrees.y = turn
		data.node.add_child(head)
		var tip := Node3D.new()
		tip.rotation_degrees.x = up
		head.add_child(tip)
		_bowl(tip, radius, shell)
		var sweep := head.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		sweep.tween_property(head, "rotation_degrees:y", turn + 26.0, 38.0)
		sweep.tween_interval(6.0)
		sweep.tween_property(head, "rotation_degrees:y", turn - 26.0, 38.0)
		sweep.tween_interval(6.0))
	hum("engineCircular_001", foot + Vector3(0, 7, 0), -14.0, 30.0, 0.4)


func _dish_mount(foot: Vector3) -> void:
	tube(foot - Vector3(0, 1.5, 0), 3.4, 2.2, paint(Color(0.3, 0.3, 0.31), 0.0, 0.1, 0.9), 0.94, true, 8)
	tube(foot + Vector3(0, 0.7, 0), 2.1, 6.6, steel, 0.66, true, 12)
	ring(foot + Vector3(0, 4.2, 0), 1.85, 0.12, amber)
	tube(foot + Vector3(0, 7.3, 0), 1.9, 0.7, yellow, 1.0, false, 16)
	tube(foot + Vector3(0, 8.0, 0), 1.0, 1.4, dark, 0.8, false, 12)


## The bowl looks along -Z of its parent: front skin, ribs behind, and the arms that hold the receiver.
func _bowl(parent: Node3D, radius: float, shell: Material) -> void:
	var deep_by := radius * 0.34
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 36
	var at := func(r: float, i: int) -> Vector3:
		var way := TAU * i / around
		return Vector3(cos(way) * r, sin(way) * r, -deep_by * pow(r / radius, 2.0))
	for ring_index in 5:
		var a := radius * ring_index / 5.0
		var b := radius * (ring_index + 1) / 5.0
		for i in around:
			for p: Vector3 in [at.call(a, i), at.call(b, i), at.call(b, i + 1), at.call(a, i), at.call(b, i + 1), at.call(a, i + 1)]:
				tool.set_normal(Vector3(-p.x, -p.y, -radius * radius / (2.0 * deep_by)).normalized())
				tool.add_vertex(p)
	_piece(parent, tool.commit(), shell, Transform3D.IDENTITY)
	var hoop := TorusMesh.new()
	hoop.outer_radius = radius + 0.14
	hoop.inner_radius = radius - 0.1
	_piece(parent, hoop, steel, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -deep_by)))
	for i in 12:
		var way := TAU * i / 12.0
		var out := Vector3(cos(way), sin(way), 0)
		_rod(parent, out * 0.8 + Vector3(0, 0, 1.3), out * radius * 0.97 + Vector3(0, 0, -deep_by + 0.2), 0.16, steel)
		if i % 3 == 0:
			_rod(parent, out * radius * 0.8 + Vector3(0, 0, -deep_by * 0.64), Vector3(0, 0, -radius * 0.92), 0.13, dark)
	var hub := CylinderMesh.new()
	hub.top_radius = 1.0
	hub.bottom_radius = 1.5
	hub.height = 1.5
	_piece(parent, hub, yellow, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.8)))
	var horn := CylinderMesh.new()
	horn.top_radius = 0.35
	horn.bottom_radius = 0.6
	horn.height = 1.1
	_piece(parent, horn, steel, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -radius * 0.92)))
	var eye := SphereMesh.new()
	eye.radius = 0.3
	eye.height = 0.6
	_piece(parent, eye, paint(Color(1.0, 0.3, 0.12), 6.0), Transform3D(Basis.IDENTITY, Vector3(0, 0, -radius * 0.92 - 0.6)))


func _piece(parent: Node3D, mesh: Mesh, material: Material, at: Transform3D) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.transform = at
	parent.add_child(node)


func _rod(parent: Node3D, from: Vector3, to: Vector3, thick: float, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(thick, thick, from.distance_to(to))
	var way := (to - from).normalized()
	_piece(parent, mesh, material, Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT), (from + to) * 0.5))


## Station three. Its bowl lies on its edge beside the mount, and something under it still has power.
func _fallen_dish(shell: Material) -> void:
	var foot := on(76, 32)
	_dish_mount(foot)
	clear(78, 34, 15.0)
	var rest := on(84, 39, 3.6)
	job(func(data: Dictionary) -> void:
		var tip := Node3D.new()
		tip.position = rest
		tip.rotation_degrees = Vector3(24, 100, 9)
		data.node.add_child(tip)
		_bowl(tip, 9.5, shell))
	solid(rest, Vector3(15.0, 8.0, 1.6), 100, Vector3(24, 0, 9))
	for spot in [[73, 40, 20.0], [70.5, 37, 75.0], [80, 25.5, 130.0], [88, 30, 210.0]]:
		art("Prop_WallBand_BrokenPlate", pose(on(spot[0], spot[1], 0.1), spot[2], 0.7, Vector3(8, 0, 12)), Color(0.8, 0.76, 0.7))
	# The hatch is on the side away from the hut.
	var hatch := on(76, 36.9)
	block(hatch + Vector3(0, 0.1, 0), Vector3(2.4, 0.5, 2.4), steel)
	block(hatch + Vector3(0, 0.38, 0), Vector3(1.6, 0.06, 1.6), dark, 0, false)
	block(hatch + Vector3(0, 1.1, -1.0), Vector3(1.6, 1.6, 0.12), yellow, 0, true, Vector3(-14, 0, 0))
	light(hatch + Vector3(0, 0.9, 0.2), Color(0.45, 1.0, 0.65), 1.6, 5.0)
	passage("StationThreeHatch", hatch + Vector3(0, 0.9, 0), "Climb down the open hatch", STATION + Vector3(2.0, 0.15, 2.4), -90.0, Vector3(1.8, 1.4, 1.8))
	block(foot + Vector3(-2.17, 2.4, 0), Vector3(0.08, 0.4, 4.7), dark, 0, false)
	sign_text("STATION 3   CLOSED: STORM DAMAGE", foot + Vector3(-2.25, 2.4, 0), -90, 0.24, Color(0.9, 0.85, 0.75), false)


## What station three was really listening to.
func _station_three() -> void:
	zone("StationThree", STATION + Vector3(8, 2, 6), 40.0)
	var green := Color(0.35, 1.0, 0.6)
	var screen := paint(green, 2.2)
	var pipe := ["WallPipe_Straight", "TopCables_Straight"]
	var band := ["WallBand_Straight", "TopCables_Straight"]
	var plain := ["WallAstra_Straight_Flat", "TopSimple_Straight"]
	room(STATION, Vector2i(4, 3), ["Platform_DarkPlates", "Platform_Metal"], "Platform_DarkPlates", {
		"N": [pipe, band, band, pipe], "S": [plain, pipe, pipe, plain], "W": [band, plain, pipe], "E": [plain, plain, plain]},
		Color(0.72, 0.76, 0.76), Color(0.3, 0.42, 0.38), 0.45)
	var middle := STATION + Vector3(8, 2.5, 6)
	for spec in [[Vector3(0, 0, -6.9), Vector3(18, 8, 0.2)], [Vector3(0, 0, 7.3), Vector3(18, 8, 0.2)], [Vector3(-8.9, 0, 0), Vector3(0.2, 8, 14.6)], [Vector3(8.9, 0, 0), Vector3(0.2, 8, 14.6)], [Vector3(0, 3.6, 0), Vector3(18, 0.2, 14.6)]]:
		block(middle + spec[0], spec[1], dark, 0, false)
	# Ladder up.
	for side in [-0.35, 0.35]:
		bar(STATION + Vector3(2.0 + side, 0, 0.55), STATION + Vector3(2.0 + side, 4.9, 0.55), 0.08, _pale())
	for i in 11:
		bar(STATION + Vector3(1.65, 0.35 + i * 0.42, 0.55), STATION + Vector3(2.35, 0.35 + i * 0.42, 0.55), 0.06, _pale())
	passage("StationThreeLadder", STATION + Vector3(2.0, 1.4, 0.7), "Climb back to the array", on(76, 40.2, 0.4), 180.0, Vector3(1.2, 2.6, 0.7))
	# The long trace on the east wall. It has the same shape every time.
	var wall := STATION + Vector3(15.72, 2.5, 6)
	block(wall, Vector3(0.12, 2.5, 9.0), dark, 0, false)
	job(func(data: Dictionary) -> void:
		var bars: Array[MeshInstance3D] = []
		for i in 44:
			var node := MeshInstance3D.new()
			node.mesh = BoxMesh.new()
			node.mesh.size = Vector3(0.04, 1.0, 0.1)
			node.material_override = screen
			node.position = wall + Vector3(-0.1, 0, -4.2 + i * 0.195)
			data.node.add_child(node)
			bars.append(node)
		var beat := func(t: float) -> void:
			for i in bars.size():
				var near := exp(-pow((i - t) * 0.16, 2.0))
				bars[i].scale.y = 0.05 + near * (1.1 + 0.8 * sin(i * 1.7)) + 0.25 * absf(sin(i * 0.9)) * exp(-pow((i - t + 14.0) * 0.2, 2.0))
		var run: Tween = data.node.create_tween().set_loops()
		run.tween_method(beat, -14.0, 62.0, 5.5)
		run.tween_interval(1.2))
	sign_text("SOURCE BEARING  180 DOWN     DEPTH  RISING", wall + Vector3(-0.1, 1.6, 0), -90, 0.36, green)
	sign_text("IT KNOWS THE COUNT", wall + Vector3(-0.1, -1.55, 0), -90, 0.3, Color(1.0, 0.45, 0.3))
	light(wall + Vector3(-2.2, 0, 0), green, 3.2, 9.0)
	light(STATION + Vector3(4, 3.8, 6), COOL, 2.4, 10.0)
	light(STATION + Vector3(8, 3.8, 9.6), WARM, 1.8, 7.0)
	# The pit in the floor: the dish above was only ever the other end of this.
	var pit := STATION + Vector3(8.6, 0, 5.6)
	tube(pit, 1.75, 0.55, steel, 0.92, true, 20)
	tube(pit + Vector3(0, 0.55, 0), 1.35, 0.02, paint(Color(0.01, 0.012, 0.02), 0.0, 0.2, 0.1), 1.0, false, 24)
	ring(pit + Vector3(0, 0.58, 0), 1.45, 0.06, amber)
	ring(pit + Vector3(0, 0.6, 0), 0.8, 0.05, amber)
	bar(pit + Vector3(0, 0.6, 0), pit + Vector3(0, 4.95, 0), 0.12, dark)
	for i in 3:
		var way := TAU * i / 3.0 + 0.4
		cable(pit + Vector3(cos(way) * 1.5, 0.6, sin(way) * 1.5), pit + Vector3(cos(way) * 0.2, 4.6, sin(way) * 0.2), 0.3)
	light(pit + Vector3(0, 1.3, 0), AMBER, 2.4, 6.0)
	motes(pit + Vector3(0, 2.4, 0), Vector3(1.8, 3.4, 1.8), 40, Color(1.0, 0.7, 0.35, 0.8), 0.05, 0.35, 0.1, 2.5, 6.0)
	hum("forceField_002", pit + Vector3(0, 1, 0), -8.0, 18.0, 0.35)
	for spec in [["Prop_Desk_L", 13.4, 10.6, 180.0], ["Prop_Desk_Medium", 13.2, 1.6, 0.0], ["Prop_Computer", 11.2, 1.0, 0.0], ["Prop_Computer", 5.6, 0.9, 0.0], ["Prop_Shelves_WideTall", 4.6, 11.3, 180.0], ["Prop_Shelves_WideTall", 6.8, 11.3, 180.0], ["Prop_Locker", 0.7, 9.2, 90.0], ["Prop_Locker", 0.7, 10.3, 90.0], ["Prop_Crate_Tarp", 1.4, 6.4, 90.0]]:
		prop(spec[0], STATION + Vector3(spec[1], 0, spec[2]), spec[3])
	prop("Prop_Chair", STATION + Vector3(11.8, 0, 9.2), 60)
	art("Prop_Mug", pose(STATION + Vector3(13.4, 0.92, 1.6), 40))
	anchor("vault", STATION + Vector3(4.6, 0, 8.4), 45)
	anchor("secret_3", STATION + Vector3(12.4, 0, 6.2), 90)
	cache("StationThreeLocker", STATION + Vector3(10.0, 0, 11.0), 180, "Open the last shift's locker", [["circuit_board", 4], ["copper_coil", 3], ["steel_component", 4], ["repair_kit", 2], ["ammo_ball", 30]])


func _pale() -> Material:
	return paint(HULL, 0.0, 0.2, 0.6)


## A star that fell and broke in two. The way between the halves is wide enough to walk.
func _split_star() -> void:
	zone("SplitStar", Vector3(STAR.x, 4, STAR.y), 320.0)
	var stone := rock({"rock": Color(0.2, 0.17, 0.17), "dark": Color(0.07, 0.06, 0.07), "dust": Color(0.27, 0.24, 0.23), "vein_color": Color(1.0, 0.42, 0.1), "vein": 1.6, "rough": 0.7})
	var ground := on(STAR.x, STAR.y)
	_half_star(ground + Vector3(-2.3, 2.6, 0), 8.6, -1.0, stone)
	_half_star(ground + Vector3(2.3, 2.2, 0.8), 8.0, 1.0, stone)
	clear(STAR.x, STAR.y, 19.0)
	clear_way([Vector2(STAR.x, STAR.y - 26), Vector2(STAR.x, STAR.y + 18)], 6.0)
	# The inside is lined with what the miners are really paid for.
	for i in 12:
		var side := -1.0 if i % 2 else 1.0
		var along := -5.4 + i * 0.98
		var spot := on(STAR.x + side * 2.35, STAR.y + along)
		crystals(spot, 4, 1.0 + (i * 7 % 4) * 0.45, Color(1.0, 0.5, 0.15) if i % 3 else Color(1.0, 0.8, 0.45), 1.6, 60 + i, i % 4 == 0)
	light(ground + Vector3(0, 3.0, -1.0), AMBER, 5.0, 15.0)
	light(ground + Vector3(0, 6.5, 2.0), Color(1.0, 0.45, 0.15), 4.0, 14.0)
	motes(ground + Vector3(0, 4, 0), Vector3(4, 8, 13), 80, Color(1.0, 0.65, 0.3, 0.9), 0.08, 0.4, 0.2, 2.5, 7.0)
	hum("forceField_000", ground + Vector3(0, 2, 0), -8.0, 30.0, 0.5)
	# The assayers light their claim from the side people arrive on.
	for side in [-1.0, 1.0]:
		var mast := on(STAR.x + side * 11.5, STAR.y - 17.0)
		tube(mast, 0.1, 5.0, steel, 0.8, true, 8)
		block(mast + Vector3(0, 5.0, 0.1), Vector3(1.5, 0.7, 0.3), paint(WARM, 5.0), side * -18.0, false, Vector3(20, 0, 0))
		light(mast + Vector3(-side * 1.5, 4.8, 3.0), WARM, 9.0, 24.0)
	# Pieces thrown out when it landed, thinner the further they flew.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 26:
		var way := rng.randf() * TAU
		var out := rng.randf_range(12.0, 34.0)
		var spot := Vector2(STAR.x, STAR.y) + Vector2.from_angle(way) * out
		if absf(spot.x - STAR.x) < 4.5 or spot.y < 53.0 or spot.distance_to(Vector2(28, 116)) < 6.0:
			continue
		if i % 3 == 0:
			crystals(on(spot.x, spot.y), 3, rng.randf_range(0.7, 1.9), Color(1.0, 0.5, 0.15), 1.4, 90 + i, i % 6 == 0)
		else:
			var size := rng.randf_range(0.5, 1.7) * (1.4 - out / 40.0)
			art("Rock_%d" % (i % 3 + 1), pose(on(spot.x, spot.y, -0.1), rng.randf() * 360.0, size), Color(0.24, 0.2, 0.2))
	resource("iron_deposit", on(STAR.x - 11.5, STAR.y - 6.0, -0.05), 30)
	resource("iron_deposit", on(STAR.x + 12.0, STAR.y - 4.0, -0.05), 160)
	resource("copper_deposit", on(STAR.x + 11.0, STAR.y + 7.0, -0.05), 80)
	track([Vector2(-6, 47), Vector2(-4, 58), Vector2(STAR.x, STAR.y - 16)], 4.0, Color(0.23, 0.225, 0.22, 0.8))
	for spot in [Vector2(-8.4, 52), Vector2(STAR.x + 3.6, STAR.y - 21)]:
		lamp(spot.x, spot.y, AMBER, 3.0)
	board("THE SPLIT STAR", -13.0, 54.5, 180.0, AMBER, 5.0)
	stand("Prop_Crate_Tarp", STAR.x - 7.4, STAR.y - 12.8, 20)
	stand("Prop_Barrel1", STAR.x - 9.0, STAR.y - 13.0, 0)
	person("Petra Lind", "F_Worker", on(STAR.x - 4.6, STAR.y - 13.4), 150, "Assayer", {"lines": [
		"Walk through, everybody does. It is warm in the middle. Nobody has a good reason for that.",
		"It came down the same night the relays stopped. The Compact calls that a coincidence. The Compact calls a lot of things that.",
		"Look at the two faces when you are in there. They do not match. There was a third piece."]}, "Idle_Neutral")


## Half of a lumpy ball, cut flat on the side that faces the gap.
func _half_star(middle: Vector3, radius: float, side: float, material: Material) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 11 if side > 0.0 else 12
	noise.frequency = 0.085
	noise.fractal_octaves = 4
	var points: Array[Vector3] = []
	var around := 34
	var rows := 20
	for j in rows + 1:
		for i in around + 1:
			var way := TAU * (i % around) / around
			var fall := PI * j / rows
			var out := Vector3(sin(fall) * cos(way), cos(fall), sin(fall) * sin(way))
			var lump := noise.get_noise_3dv(out * radius * 1.4) * radius * 0.42
			var p := Vector3(out.x * 0.95, out.y, out.z * 1.08) * (radius + lump)
			if p.x * side < 0.0:
				p.x = side * (noise.get_noise_2d(p.z * 2.2, p.y * 2.2) * 0.9)
			points.append(p)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rows:
		for i in around:
			var a := j * (around + 1) + i
			var b := a + around + 1
			for corner: int in [a, a + 1, b, a + 1, b + 1, b]:
				tool.set_smooth_group(-1)
				tool.add_vertex(points[corner])
	tool.generate_normals()
	var mesh := tool.commit()
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	(shape.shape as ConcavePolygonShape3D).backface_collision = true
	shape.position = middle
	_solids.add_child(shape)
	job(func(data: Dictionary) -> void: _piece(data.node, mesh, material, Transform3D(Basis.IDENTITY, middle)))


## The first ship that ever landed here, still standing where it came down.
func _first_lander() -> void:
	zone("FirstLander", Vector3(FIRST.x, 8, FIRST.y), 300.0)
	var pale := weathered(Color(0.8, 0.78, 0.73), Color(0.45, 0.38, 0.32), 0.1, 0.75, 0.14)
	var orange := weathered(Color(0.72, 0.3, 0.1), Color(0.3, 0.17, 0.11), 0.1, 0.8, 0.14)
	var ground := on(FIRST.x, FIRST.y)
	clear(FIRST.x, FIRST.y, 13.0)
	var hull := ground + Vector3(0, 3.6, 0)
	tube(hull - Vector3(0, 1.7, 0), 1.9, 1.7, dark, 0.5, false, 20)
	tube(hull, 2.6, 3.0, orange, 1.0, true, 24)
	tube(hull + Vector3(0, 3.0, 0), 2.5, 6.0, pale, 0.94, false, 24)
	ring(hull + Vector3(0, 3.0, 0), 2.7, 0.08, steel)
	ring(hull + Vector3(0, 6.2, 0), 2.52, 0.06, orange)
	tube(hull + Vector3(0, 9.0, 0), 2.35, 3.4, orange, 0.36, false, 24)
	tube(hull + Vector3(0, 12.4, 0), 0.85, 1.4, pale, 0.0, false, 20)
	bar(hull + Vector3(0, 13.6, 0), hull + Vector3(0, 16.0, 0), 0.07, steel)
	for i in 4:
		var way := TAU * i / 4.0 + PI * 0.25
		var out := Vector3(cos(way), 0, sin(way))
		var pad := on(FIRST.x + out.x * 6.4, FIRST.y + out.z * 6.4)
		bar(hull + out * 2.4 + Vector3(0, 2.4, 0), pad + Vector3(0, 0.3, 0), 0.34, steel)
		bar(hull + out * 2.4 + Vector3(0, 0.2, 0), pad + Vector3(0, 0.3, 0) - out * 1.6 + Vector3(0, 1.15, 0), 0.2, steel)
		tube(pad - Vector3(0, 0.2, 0), 1.0, 0.45, orange, 0.8, true, 14)
	# Hatch and ladder, on the side that looks at the camp.
	var front := Basis(Vector3.UP, deg_to_rad(FIRST_FACE)) * Vector3(0, 0, 1)
	var across := Basis(Vector3.UP, deg_to_rad(FIRST_FACE)) * Vector3(1, 0, 0)
	block(hull + front * 2.42 + Vector3(0, 4.3, 0), Vector3(1.4, 2.1, 0.24), dark, FIRST_FACE, false)
	ball(hull + front * 2.45 + Vector3(0, 7.3, 0), 0.42, paint(Color(1.0, 0.8, 0.5), 2.0))
	for side in [-0.4, 0.4]:
		bar(hull + front * 2.75 + across * side + Vector3(0, 3.2, 0), on(FIRST.x + front.x * 3.6, FIRST.y + front.z * 3.6) + across * side, 0.08, steel)
	for i in 9:
		var low := on(FIRST.x + front.x * 3.6, FIRST.y + front.z * 3.6)
		var step := low.lerp(hull + front * 2.75 + Vector3(0, 3.2, 0), (i + 0.6) / 9.6)
		bar(step - across * 0.4, step + across * 0.4, 0.06, steel)
	var beside := Basis(Vector3.UP, deg_to_rad(FIRST_FACE + 45.0)) * Vector3(0, 0, 1) # on a plate, clear of the ladder
	block(hull + beside * 2.62 + Vector3(0, 1.5, 0), Vector3(2.9, 0.8, 0.1), dark, FIRST_FACE + 45.0, false)
	sign_text("FIRST FOOT", hull + beside * 2.69 + Vector3(0, 1.5, 0), FIRST_FACE + 45.0, 0.48, Color(0.95, 0.92, 0.85), false)
	light(hull + front * 5.0 + Vector3(0, 1.5, 0), WARM, 2.6, 12.0)
	light(hull + Vector3(0, 16.2, 0), Color(1.0, 0.2, 0.1), 1.6, 9.0)
	ball(hull + Vector3(0, 16.1, 0), 0.15, paint(Color(1.0, 0.15, 0.08), 6.0))
	# A flag that has never moved, the fence round the first footprint, and what they unpacked.
	var flag := on(FIRST.x + front.x * 9.0 + across.x * 3.4, FIRST.y + front.z * 9.0 + across.z * 3.4)
	bar(flag, flag + Vector3(0, 3.4, 0), 0.06, _pale())
	block(flag + Vector3(0, 2.9, 0) + across * 0.85, Vector3(1.6, 0.95, 0.03), orange, FIRST_FACE, false)
	var print_at := on(FIRST.x + front.x * 8.6 - across.x * 1.4, FIRST.y + front.z * 8.6 - across.z * 1.4)
	for i in 8:
		var way := TAU * i / 8.0
		var post := on(print_at.x + cos(way) * 1.5, print_at.z + sin(way) * 1.5)
		var next := on(print_at.x + cos(way + TAU / 8.0) * 1.5, print_at.z + sin(way + TAU / 8.0) * 1.5)
		tube(post, 0.05, 0.75, steel, 1.0, false, 8)
		cable(post + Vector3(0, 0.7, 0), next + Vector3(0, 0.7, 0), 0.12, 0.04, AMBER)
	block(print_at + Vector3(0, 0.02, 0), Vector3(0.32, 0.03, 0.75), dark, FIRST_FACE + 8, false)
	stand("Rover_1", FIRST.x + 9.5, FIRST.y - 7.5, 130, 0.9, Color(0.75, 0.62, 0.5))
	for spec in [["Prop_Crate_Large", -7.0, 7.4, 30.0], ["Prop_Crate", -8.6, 4.6, 70.0], ["Prop_Barrel1", 7.0, 6.4, 0.0], ["Prop_SatelliteDish", -9.5, -3.0, 60.0]]:
		stand(spec[0], FIRST.x + spec[1], FIRST.y + spec[2], spec[3])
	cache("FirstFootBox", on(FIRST.x - 5.6, FIRST.y + 9.4), 200, "Open the box marked 'whoever comes next'", [["ration_pack", 3], ["repair_kit", 1], ["copper_wire", 12], ["fastener", 10]])
	track([Vector2(-48, 11), Vector2(-54, 26), Vector2(FIRST.x + front.x * 14.0, FIRST.y + front.z * 14.0)], 4.0, Color(0.23, 0.225, 0.22, 0.75))


## Fields of stones and small lights that make the open ground worth crossing.
func _open_ground() -> void:
	zone("OpenGround", Vector3(0, 0, 0), 260.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2207
	for heap in [Vector2(98, 34), Vector2(48, 70), Vector2(-38, 72), Vector2(-96, 22), Vector2(-88, -88), Vector2(38, -112), Vector2(-28, 104), Vector2(104, -46), Vector2(-104, -20)]:
		for i in 11:
			var spot: Vector2 = heap + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.5, 12.0)
			var size := rng.randf_range(0.35, 1.5) * (1.7 if i == 0 else 1.0)
			art("Rock_%d" % (i % 3 + 1), pose(on(spot.x, spot.y, -0.12 * size), rng.randf() * 360.0, size), Color(0.42, 0.4, 0.4).darkened(rng.randf() * 0.35))
		if rng.randf() < 0.6:
			var spot: Vector2 = heap + Vector2.from_angle(rng.randf() * TAU) * 4.0
			crystals(on(spot.x, spot.y), 5, rng.randf_range(1.2, 2.4), [Color(1.0, 0.55, 0.2), Color(0.35, 0.85, 1.0)][rng.randi() % 2], 1.1, rng.randi())


# --- life ----------------------------------------------------------------------------------------

func _life() -> void:
	walker("M_Spacesuit", [[0.0, 8.0, 6], [0.0, -20.0, 5], [2.0, -54.0, 10, "Idle_Neutral", 0], [-2.0, -20.0]])
	walker("F_Worker", [[-7.0, -15.0, 8, "Idle_Neutral", 90], [-9.3, -36.3], [-20.0, -42.0, 9, "Interact", 0], [-4.0, -42.0, 4], [6.8, -22.8], [8.0, -22.0, 7]], 1.1)
	walker("M_Worker", [[34.0, -36.0, 9, "Interact", -90], [18.0, -44.0, 5], [5.7, -56.7], [4.0, -60.0, 10, "Interact", 0]])
	walker("M_Swat", [[20.0, 9.0, 6], [-19.3, 10.0], [-30.0, 10.0, 8, "Idle_Neutral", 90], [-6.0, 2.0, 6], [16.2, 9.0]])
	var hull := Color(0.62, 0.62, 0.6)
	critters("bot", -10, -6, 2, 12.0, hull, Color(1.0, 0.6, 0.2), 1.0, 0.9, 0.0, 3.0)
	critters("bot", 14, -34, 2, 12.0, hull, Color(0.4, 0.9, 1.0), 1.0, 0.9, 0.0, 3.0)
	critters("bot", 60, -20, 3, 16.0, hull, Color(1.0, 0.6, 0.2), 1.2, 0.8, 0.0, 3.0)
	flight("Dispatcher", Vector3(420, 110, -140), Vector3(-420, 80, 120), 240.0, 28.0, 20.0, 3.0)
	flight("Zenith", Vector3(-300, 70, 330), Vector3(280, 95, -330), 170.0, 13.0, 90.0, 2.0)
	sky = {"sound": "suit"}


# --- the mass driver -------------------------------------------------------------------------------

## Sixty metres of coils that throw refined ore at the home world, a pod at a time. The pods go by the clock.
func _driver() -> void:
	zone("Driver", Vector3(DRIVER.x + 14, 8, DRIVER.y - 10), 280.0)
	var flat := Vector3(36, 0, -26).normalized()
	var foot := on(DRIVER.x, DRIVER.y, 2.2)
	var rise := 0.36
	var along := Vector3(flat.x, rise, flat.z).normalized()
	var length := 62.0
	var end := foot + along * length
	var side := flat.cross(Vector3.UP)
	var yaw := rad_to_deg(atan2(flat.x, flat.z))
	var lean := rad_to_deg(atan(rise))
	clear(DRIVER.x, DRIVER.y, 13.0)
	clear_way([DRIVER, Vector2(end.x, end.z)], 8.0)
	track([Vector2(34, -48), Vector2(DRIVER.x - 6.0, DRIVER.y + 5.0)], 5.0, Color(0.23, 0.225, 0.22, 0.85))
	# Two rails under a row of coils that light up towards the end.
	for out in [-0.9, 0.9]:
		bar(foot + side * out, end + side * out, 0.34, steel)
		bar(foot + side * out * 1.5 + Vector3.UP * -0.7, end + side * out * 1.5 + Vector3.UP * -0.7, 0.2, yellow)
	var coils := 16
	for i in coils:
		var at := foot + along * (2.5 + i * (length - 3.5) / (coils - 1)) + Vector3(0, 0.75, 0)
		ring(at, 2.1, 0.42, dark, Vector3(90.0 - lean, 0, 0), yaw)
		ring(at + along * 0.3, 2.12, 0.12, paint(Color(1.0, 0.5, 0.15).lerp(Color(0.5, 0.85, 1.0), float(i) / coils), 0.9 + i * 0.05), Vector3(90.0 - lean, 0, 0), yaw)
		if i % 3 == 0:
			light(at, Color(1.0, 0.6, 0.3).lerp(Color(0.5, 0.85, 1.0), float(i) / coils), 2.2, 9.0)
	for i in range(1, 7):
		var at := foot + along * (i * 10.0)
		for out in [-1.0, 1.0]:
			var ground := on(at.x + side.x * out * (2.0 + at.y * 0.16), at.z + side.z * out * (2.0 + at.y * 0.16), -0.4)
			bar(ground, at + side * out * 1.1 - Vector3(0, 0.7, 0), 0.42, yellow)
			solid_round(ground, 0.45, 3.0)
			if at.y > 9.0:
				bar(ground.lerp(at, 0.5), at + along * 5.0 - Vector3(0, 0.8, 0), 0.2, yellow)
		bar(at - side * 1.6 - Vector3(0, 0.8, 0), at + side * 1.6 - Vector3(0, 0.8, 0), 0.4, steel)
	ball(end + Vector3(0, 3.4, 0), 0.3, paint(Color(1.0, 0.2, 0.15), 6.0))
	light(end + Vector3(0, 3.4, 0), Color(1.0, 0.3, 0.2), 4.0, 14.0)
	# The breech, the pods that wait their turn, and the hut of the only man who may press the button.
	var back := foot - flat * 2.6
	block(back + Vector3(0, -0.4, 0), Vector3(5.6, 4.6, 4.4), dark, yaw)
	block(back + Vector3(0, 2.05, 0), Vector3(5.8, 0.34, 4.6), yellow, yaw, false)
	block(back + Vector3(0, 1.0, 0) - flat * 2.24, Vector3(3.4, 0.2, 0.1), paint(AMBER, 3.0), yaw, false)
	sign_text("DRIVER 1   STAND CLEAR", back + Vector3(0, 1.55, 0) - flat * 2.3, yaw + 180.0, 0.42, AMBER)
	for i in 5:
		var at := on(DRIVER.x - 5.0 - side.x * 5.4 - flat.x * (1.0 + i * 2.7), DRIVER.y - side.z * 5.4 - flat.z * (1.0 + i * 2.7))
		prop("Prop_Barrel_Large" if ResourceLoader.exists(path_of("Prop_Barrel_Large")) else "Prop_Barrel1", at, i * 30.0, 1.5)
	var hut := on(DRIVER.x + side.x * 8.0 - flat.x * 2.0, DRIVER.y + side.z * 8.0 - flat.z * 2.0)
	prop("House_Single", hut, yaw - 90.0, 1.0)
	var desk := hut - side * 3.6 - flat * 1.4
	prop("Prop_Computer", Vector3(desk.x, on(desk.x, desk.z).y, desk.z), yaw + 90.0, 1.1)
	lamp(DRIVER.x - flat.x * 9.0, DRIVER.y - flat.z * 9.0, WARM)
	board("MASS DRIVER  -  ORE TO INDUSTRIA", 33.0, -51.0, 35, AMBER, 7.0)
	hum("spaceEngineLow_002", foot, -14.0, 40.0, 0.5)
	anchor("cin_driver", on(DRIVER.x - flat.x * 7.6 + side.x * 3.0, DRIVER.y - flat.z * 7.6 + side.z * 3.0, 0.05), yaw)
	cache("LoadersChest", hut + flat * 4.2, yaw, "Open the loaders' chest", [["iron_plate", 8], ["copper_coil", 3], ["steel_component", 4], ["repair_kit", 1]])
	var spot := on(desk.x - side.x * 1.15, desk.z - side.z * 1.15)
	person("Bashir Quill", "M_Worker", spot, yaw + 90.0, "Driver hand", {"lines": [
		"One every fifty seconds. Two tonnes, and Industria catches it eleven hours later. I have never missed. They would have said.",
		"You feel it in your teeth first. There is no air out here to carry the noise. That is the ground, telling you about it.",
		"One pod came back. Same dent, same number, forty years of dust on it. It is inside. I do not open it."]}, "Idle_Neutral")
	flight("Prop_Barrel1", foot + along * 1.0 + Vector3(0, 0.3, 0), foot + along * 900.0, 50.0, 6.5, 0.0, 2.0, 0.0, Color(0.6, 0.85, 1.0), "launch", true)
