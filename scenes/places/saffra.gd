extends "res://scenes/places/place.gd"

## Saffra: a dry steppe 4 km across that nobody crosses on foot. Halfway is the stop at the pads. Five tracks lead
## from it to Windbreak and its mills, the Saltglass Works, the standing stones of Longshadow, Ferry's End where the
## old rail ferry ran out of rail, the Red Antenna, and Far Gate. Six keys to one story lie at the ends of the roads.

const AMBER := Color(1.0, 0.68, 0.3)
const TEAL := Color(0.3, 0.95, 0.85)
const RED := Color(1.0, 0.16, 0.08)
const DUST := Color(0.85, 0.72, 0.45, 0.35)

var mud: Material
var pale: Material
var steel: Material
var dark: Material
var stone: Material
var rust: Material
var old: Material
var _spots := {} # id -> Vector2


func _build() -> void:
	mud = weathered(Color(0.62, 0.47, 0.28), Color(0.72, 0.58, 0.38), 0.0, 0.95, 0.12)
	pale = weathered(Color(0.8, 0.77, 0.68), Color(0.6, 0.48, 0.32), 0.1, 0.8, 0.12)
	steel = paint(Color(0.24, 0.24, 0.25), 0.0, 0.5, 0.5)
	dark = paint(Color(0.08, 0.08, 0.09), 0.0, 0.4, 0.6)
	stone = weathered(Color(0.3, 0.27, 0.25), Color(0.46, 0.38, 0.28), 0.0, 0.95, 0.2)
	rust = weathered(Color(0.5, 0.24, 0.13), Color(0.32, 0.17, 0.11), 0.4, 0.7, 0.12)
	old = weathered(Color(0.13, 0.17, 0.19), Color(0.24, 0.26, 0.25), 0.5, 0.45, 0.2)
	for place: Dictionary in preload("res://game/wide_worlds.gd").WORLDS.saffra.places:
		_spots[place.id] = place.at
	_halfway()
	_windbreak()
	_saltglass()
	_longshadow()
	_ferrys_end()
	_red_antenna()
	_far_gate()
	_roadside()


func _at(id: String, x: float, z: float, up := 0.0) -> Vector3:
	return on(_spots[id].x + x, _spots[id].y + z, up)


## Things to gather around a place, always at the same spots.
func _ore(middle: Vector2, kinds: Array, count: int, from: float, to: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(middle.x * 7.0 + middle.y * 13.0)
	for i in count:
		var spot := middle + Vector2.from_angle(TAU * (i + rng.randf() * 0.6) / count) * rng.randf_range(from, to)
		if site.track_distance(spot.x, spot.y) < 9.0:
			continue
		resource(kinds[i % kinds.size()], on(spot.x, spot.y), rng.randf() * 360.0)
		clear(spot.x, spot.y, 4.0)


## A camp with a fire. The ground under it stays, whoever is near.
func _raiders(label: String, at: Vector2, members: Array[String], level: int, respawn := 180.0) -> void:
	site.keep_ground(Vector3(at.x, 0, at.y), 40.0)
	clear(at.x, at.y, 14.0)
	camp(label, on(at.x, at.y, 0.4), members, level, 8.0, respawn)
	light(on(at.x, at.y, 1.2), AMBER, 2.0, 11.0)
	for i in 5:
		var way := Vector2.from_angle(TAU * i / 5.0) * 0.9
		ball(on(at.x + way.x, at.y + way.y), 0.32, stone)
	tube(on(at.x, at.y), 0.5, 0.12, paint(AMBER, 4.0), 0.6, false, 10)
	stand("Prop_Crate", at.x + 6.0, at.y + 2.0, 20)
	stand("Prop_Barrel1", at.x + 6.4, at.y - 0.4)


# --- the stop at the pads ------------------------------------------------------------------------

func _halfway() -> void:
	zone("Halfway", Vector3(0, 0, -30), 420.0)
	clear(0, -30, 26)
	tube(on(0, -28, -0.5), 9.0, 0.58, mud, 1.0, true, 40)
	house(-14, -34, Vector3(8, 4.0, 6.5), 30, mud, true)
	house(14, -36, Vector3(9, 4.4, 7), -25, mud)
	house(0, -45, Vector3(12, 5.2, 7), 0, mud)
	stall(-9.5, -22, 90, Color(0.75, 0.42, 0.12), Color(0.88, 0.8, 0.62), [["Prop_Mug", 1.0, 0.0], ["Prop_Mug", 1.0, 0.0], ["Prop_Mug", 1.0, 0.0]])
	sign_text("HALFWAY", on(0, -41.3, 4.6), 0, 0.9, AMBER)
	for spot in [[-6.0, -18.0], [6.0, -18.0], [-7.0, -38.0], [8.0, -39.0]]:
		lamp(spot[0], spot[1], AMBER)
	turbine(-24, -46, 14.0, 6.0, 40, 5.0)
	stand("SolarPanel_Ground", 23, -44, 200)
	stand("Prop_Crate_Large", 7.5, -30, 12)
	stand("Prop_Barrel1", 8.8, -27.6)
	# How far everything is, on the way to the vehicles.
	board("WINDBREAK 850 m   FAR GATE 1.6 km", 16, 62, 180, AMBER, 9.0)
	board("SALTGLASS 980 m   LONGSHADOW 1.3 km", 0, 66, 180, AMBER, 9.0)
	board("FERRY'S END 1.4 km   RED ANTENNA 1.4 km", -16, 62, 180, AMBER, 9.0)
	person("Odalys Brandt", "F_Worker", on(-7.2, -21.5), 90, "Keeps Halfway", {"lines": [
		"Halfway. Halfway to what, you ask? To everything. That is the trouble with Saffra.",
		"Do not walk it. People walk it, and then I have to drive out and fetch them. Take a rover, or something with wings.",
		"Follow the tracks and you will find people at the end of them. Mostly. Nobody has answered from Far Gate for a while."],
		"topics": {"What is out there?": "Mills at Windbreak, glass at Saltglass, stones at Longshadow. A train without a rail at Ferry's End. The Antenna, which belongs to raiders now. And the Gate.",
			"Who built the tracks?": "The haulers did, driving round the hills for sixty years. But the first ones say the wheel marks were already here when they landed."}}, "Idle_Neutral")
	person("Pim Adair", "M_Worker", on(10.9, -29.8), -110, "Mechanic", {"lines": [
		"A bike gets you there first. A hauler gets you there with something to sell. Pick one.",
		"You can call your own vehicle at every terminal. There is one at Windbreak, at Saltglass, at Ferry's End and by the Antenna.",
		"If it smokes, stop. If it burns, get out. If it stops smoking after it burned, call me."]}, "Idle")
	anchor("giver", on(-3.6, -20.0), 180)
	anchor("board", on(6.0, -33.5), 215)
	anchor("vendor", on(3.8, -24.0), 200)
	_ore(Vector2(0, 0), ["iron_deposit", "copper_deposit", "rock"], 12, 82.0, 125.0)


# --- Windbreak -------------------------------------------------------------------------------------

func _windbreak() -> void:
	var c: Vector2 = _spots.windbreak
	zone("Windbreak", on(c.x, c.y), 900.0)
	for i in 7:
		var way := TAU * i / 7.0 + 0.25
		var far := 34.0 + 5.0 * (i % 2)
		turbine(c.x + cos(way) * far, c.y + sin(way) * far, 24.0 + (i % 3) * 5.0, 11.0, 35, 5.5 + (i % 3))
	zone("WindbreakYard", on(c.x, c.y), 300.0)
	house(c.x - 12, c.y - 8, Vector3(9, 4.4, 7), 50, mud, true)
	house(c.x + 12, c.y - 10, Vector3(8, 4.0, 6.5), -40, mud)
	prop("GeodesicDome", _at("windbreak", 0, -20), 0)
	board("WINDBREAK", c.x, c.y + 20, 0, TEAL)
	for x in [-6.0, 6.0]:
		lamp(c.x + x, c.y + 4, TEAL)
	person("Ruta Selm", "F_Casual", _at("windbreak", -3.0, 0.0), 0, "Runs the mills", {"lines": [
		"Seven mills. Six for us and one for the wind, my mother said. That one has never been connected to anything.",
		"It turns when there is no wind at all. Go and look on a still evening. I do not go any more.",
		"When the seventh mill turns by itself, the stones at Longshadow are warm. I drove there to check. Twice."],
		"topics": {"Is it safe here?": "Raptors come down from the ridge north of here. They like the warmth of the generators, and they like us."}}, "Idle")
	cache("MillStore", _at("windbreak", 17, 5), 220, "Open the mill store", [["circuit_board", 4], ["repair_kit", 2], ["ration_pack", 4]])
	anchor("saf_windbreak", _at("windbreak", 0, 8), 0)
	_raiders("RidgePack", c + Vector2(130, -120), ["raptor", "raptor", "raptor"], 4)
	_ore(c, ["copper_deposit", "rock", "iron_deposit"], 9, 58.0, 95.0)


# --- Saltglass Works ---------------------------------------------------------------------------------

func _saltglass() -> void:
	var c: Vector2 = _spots.saltglass
	zone("Saltglass", on(c.x, c.y), 700.0)
	for spec in [[-18.0, -16.0, 16.0], [-9.0, -22.0, 21.0], [1.0, -24.0, 13.0]]:
		var foot := _at("saltglass", spec[0], spec[1], -0.5)
		tube(foot, 3.4, spec[2], rust, 0.62, true, 20)
		ring(foot + Vector3(0, spec[2], 0), 2.2, 0.35, dark)
		light(foot + Vector3(0, spec[2] + 1.0, 0), AMBER, 3.0, 12.0)
		motes(foot + Vector3(0, spec[2] + 3.0, 0), Vector3(1.5, 2, 1.5), 16, Color(0.8, 0.78, 0.72, 0.25), 2.6, 1.6, 0.5, 0.0, 6.0)
	crystals(_at("saltglass", 26, 20), 16, 7.0, Color(0.5, 0.9, 0.86), 0.7, 5)
	crystals(_at("saltglass", 36, -4), 10, 4.5, Color(0.95, 0.75, 0.5), 0.6, 8)
	crystals(_at("saltglass", -34, 20), 11, 5.5, Color(0.6, 0.95, 0.8), 0.7, 9)
	zone("SaltglassYard", on(c.x, c.y), 300.0)
	prop("kenney/hangar_largeA", _at("saltglass", 14, -20), 0, 5.0)
	solid(_at("saltglass", 14, -20, 2.0), Vector3(9, 5, 9))
	house(c.x - 20, c.y + 4, Vector3(8, 4.2, 7), 90, mud)
	board("SALTGLASS WORKS", c.x, c.y + 24, 0, TEAL, 7.0)
	for x in [-7.0, 7.0]:
		lamp(c.x + x, c.y - 4, AMBER)
	person("Bram Okoro", "M_Worker", _at("saltglass", -4.0, 0.0), 10, "Glass master", {"lines": [
		"The pan was a sea once. The sea left, the salt stayed, and something very hot went over it. We only cut what it left behind.",
		"Every window in Halcyon has a little Saffra in it. You are welcome.",
		"There is a line in the deep glass, straight as a rule, that points from Longshadow to the Gate. Glass does not do that."],
		"topics": {"Who takes your glass?": "Haulers, when they get here. The ones from the Antenna take it on the way, so bring somebody who shoots."}}, "Idle_Neutral")
	cache("GlassStore", _at("saltglass", 20, -4), 200, "Open the glass store", [["circuit_board", 6], ["steel_component", 4], ["repair_kit", 1]])
	anchor("saf_saltglass", _at("saltglass", 0, 8), 0)
	_raiders("GlassThieves", c + Vector2(-140, 70), ["raider_gunner", "raider_gunner", "watcher"], 5)
	_ore(c, ["iron_deposit", "copper_deposit", "copper_deposit"], 9, 64.0, 100.0)


# --- Longshadow --------------------------------------------------------------------------------------

func _longshadow() -> void:
	var c: Vector2 = _spots.longshadow
	zone("Longshadow", on(c.x, c.y), 1100.0)
	for i in 9:
		var way := TAU * i / 9.0
		var tall := 15.0 + 9.0 * absf(sin(i * 1.7))
		var spot := c + Vector2.from_angle(way) * 25.0
		var lean := Vector3(3.0 * sin(i * 2.1), 0, 3.0 * cos(i * 1.3))
		block(on(spot.x, spot.y, tall * 0.5 - 1.5), Vector3(4.2, tall + 3.0, 1.8), stone, 90.0 - rad_to_deg(way), true, lean)
		block(on(spot.x, spot.y, tall * 0.55) - Vector3(cos(way), 0, sin(way)) * 0.95, Vector3(0.16, tall * 0.5, 0.1), paint(TEAL, 2.2), 90.0 - rad_to_deg(way), false, lean)
	block(_at("longshadow", 0, 0, 15.0), Vector3(3.2, 33.0, 3.2), old, 45)
	tube(_at("longshadow", 0, 0, -0.4), 7.0, 0.75, stone, 0.95, true, 32)
	light(_at("longshadow", 0, 5, 3.0), TEAL, 2.4, 16.0)
	motes(_at("longshadow", 0, 0, 5.0), Vector3(22, 5, 22), 60, Color(0.4, 1.0, 0.9, 0.7), 0.09, 0.2, 0.4, 2.5, 9.0)
	hum("wind", _at("longshadow", 0, 0, 6.0), -6.0, 60.0, 0.6)
	zone("LongshadowTent", on(c.x, c.y), 200.0)
	stand("Prop_Crate_Tarp", c.x + 12, c.y + 12, 30)
	stand("Prop_Barrel1", c.x + 13.5, c.y + 10)
	person("Sefa Lindqvist", "F_Adventurer", _at("longshadow", 9.0, 9.5), 135, "Measures shadows", {"lines": [
		"Nine stones, and at noon the middle one has no shadow at all. On a round world that happens nowhere twice a year, and here it happens every day.",
		"Put your hand on it. Warm? Then somebody has opened something, somewhere. It was cold for all of last year.",
		"The shadow of the tall one falls on the road to the Gate, exactly, once each evening. It is not a grave. It is a signpost."]}, "Idle")
	cache("StoneHollow", _at("longshadow", -15, -13), 40, "Reach into the hollow stone", [["lunite_ore", 6], ["circuit_board", 2]], "Prop_Chest")
	anchor("saf_longshadow", _at("longshadow", 0, 11), 0)
	_ore(c, ["rock", "iron_deposit"], 8, 52.0, 90.0)


# --- Ferry's End --------------------------------------------------------------------------------------

func _ferrys_end() -> void:
	var c: Vector2 = _spots.ferrys_end
	zone("Ferry", on(c.x, c.y), 700.0)
	# Forty metres of rail on trestles, and a train that never came back down.
	var deck := 3.2
	block(_at("ferrys_end", 0, -18, deck), Vector3(64, 0.6, 4.6), rust)
	for i in 9:
		for z in [-1.7, 1.7]:
			bar(_at("ferrys_end", -30.0 + i * 7.5, -18 + z * 1.4, -0.5), _at("ferrys_end", -30.0 + i * 7.5, -18 + z, deck), 0.35, steel)
		solid(_at("ferrys_end", -30.0 + i * 7.5, -18, 1.4), Vector3(0.7, 3.2, 4.6))
	ramp(_at("ferrys_end", -32, -18, deck + 0.3), -90, 4.0, 13.0, deck + 0.6, rust)
	for i in 3:
		var x := -14.0 + i * 13.0
		block(_at("ferrys_end", x, -18, deck + 2.5), Vector3(11.6, 3.8, 3.4), pale if i != 1 else rust)
		block(_at("ferrys_end", x, -18, deck + 4.5), Vector3(11.0, 0.3, 2.6), dark, 0, false)
		for side in [-1.0, 1.0]:
			block(_at("ferrys_end", x, -18 + side * 1.72, deck + 3.0), Vector3(9.4, 0.9, 0.08), paint(AMBER, 1.3), 0, false)
	block(_at("ferrys_end", 20.5, -18, deck + 1.9), Vector3(4.0, 2.6, 3.0), pale, 0, true)
	light(_at("ferrys_end", 25, -18, deck + 2.5), Color(1.0, 0.92, 0.75), 3.0, 18.0)
	zone("FerryYard", on(c.x, c.y), 300.0)
	house(c.x - 16, c.y + 6, Vector3(9, 4.4, 7), 60, mud)
	house(c.x + 18, c.y + 4, Vector3(8, 4.0, 7), -70, mud, true)
	board("FERRY'S END", c.x, c.y + 22, 0, AMBER, 6.0)
	for x in [-7.0, 7.0]:
		lamp(c.x + x, c.y - 6, AMBER)
	person("Cato Ferry", "M_Casual_2", _at("ferrys_end", 3.0, 0.0), 0, "The last conductor", {"lines": [
		"My grandfather laid the rail from this end, and another crew laid it from the Gate. They were to meet in the middle.",
		"They did meet, on paper. The other crew sent messages for eleven years. Good progress, weather fine. When we got there, nobody had ever laid a rail.",
		"So who sent them? The train is ready, in case somebody asks."],
		"topics": {"Do you have work?": "Freight, always. Use the terminal. It is a long way to anywhere, and it pays by the metre."}}, "Idle_Neutral")
	person("Juno Pell", "F_Punk", _at("ferrys_end", -8.0, 2.0), 40, "Lives in the second car", {"lines": [
		"The radio in the last car still gets a message now and then. Good progress. Weather fine.",
		"It comes from the Antenna. I mean, it comes through it. The raiders do not know. I would not tell them."]}, "Idle")
	cache("LostLuggage", _at("ferrys_end", -26, -18, deck + 0.3), 90, "Search the lost luggage", [["ration_pack", 6], ["repair_kit", 2], ["steel_component", 3]])
	anchor("saf_ferry", _at("ferrys_end", 0, 8), 0)
	_ore(c, ["scrap_pile", "iron_deposit", "copper_deposit"], 9, 58.0, 95.0)


# --- The Red Antenna ----------------------------------------------------------------------------------

func _red_antenna() -> void:
	var c: Vector2 = _spots.red_antenna
	zone("Antenna", on(c.x, c.y), 2400.0)
	var tall := 96.0
	var red := paint(Color(0.62, 0.1, 0.05), 0.0, 0.3, 0.6)
	for i in 3:
		var a := TAU * i / 3.0
		var b := TAU * (i + 1) / 3.0
		bar(_at("red_antenna", cos(a) * 7.0, sin(a) * 7.0, -1.0), _at("red_antenna", cos(a) * 0.8, sin(a) * 0.8, tall), 0.55, red)
		solid_round(_at("red_antenna", cos(a) * 6.7, sin(a) * 6.7, -1.0), 0.6, 6.0)
		for k in 12:
			var low := k / 12.0
			var high := (k + 1) / 12.0
			var r := lerpf(7.0, 0.8, low)
			var s := lerpf(7.0, 0.8, high)
			bar(_at("red_antenna", cos(a) * r, sin(a) * r, tall * low), _at("red_antenna", cos(b) * s, sin(b) * s, tall * high), 0.2, red)
			bar(_at("red_antenna", cos(a) * s, sin(a) * s, tall * high), _at("red_antenna", cos(b) * s, sin(b) * s, tall * high), 0.2, red)
	for y in [32.0, 64.0, 97.0]:
		ball(_at("red_antenna", 0, 0, y), 0.9, paint(RED, 8.0))
		light(_at("red_antenna", 0, 0, y), RED, 5.0, 30.0)
	art("kenney/satelliteDish_large", pose(_at("red_antenna", 14, -12), 200, 7.0))
	solid(_at("red_antenna", 14, -12, 2.0), Vector3(5, 5, 5))
	zone("AntennaYard", on(c.x, c.y), 260.0)
	stand("House_Single", c.x - 14, c.y - 10, 60)
	for i in 4: # on the open side. The house and the dish stand on the other.
		var way := TAU * i / 7.0 + 0.2
		stand("Prop_Crate_Large" if i % 2 else "Prop_Barrel1", c.x + cos(way) * 19.0, c.y + sin(way) * 19.0, i * 37.0)
	hum("engine", _at("red_antenna", 0, 0, 2.0), -14.0, 40.0, 0.5)
	cache("AntennaSafe", _at("red_antenna", -8, -14), 60, "Open the raiders' safe", [["circuit_board", 8], ["lunite_ore", 4], ["repair_kit", 3]])
	anchor("saf_antenna", _at("red_antenna", 0, 10), 0)
	site.keep_ground(Vector3(c.x, 0, c.y), 60.0)
	camp("AntennaCrew", _at("red_antenna", 3, -3, 0.4), ["raider_gunner", "raider_gunner", "enforcer", "watcher"], 6, 9.0, 240.0)
	_ore(c, ["scrap_pile", "copper_deposit"], 8, 50.0, 85.0)


# --- Far Gate -------------------------------------------------------------------------------------------

func _far_gate() -> void:
	var c: Vector2 = _spots.far_gate
	zone("Gate", on(c.x, c.y), 1800.0)
	var foot := _at("far_gate", 0, -16)
	# A ring of old metal that stands on its edge, wide enough to fly a jet through.
	arc(Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), foot + Vector3(0, 2.0, 0)), 42.0, 30.0, 0, 180, 3.6, old, 0.8, 22)
	for side in [-1.0, 1.0]:
		block(foot + Vector3(side * 30.0, 3.0, 0), Vector3(8, 10, 8), old, 20.0 * side)
		block(foot + Vector3(side * 30.0, 5.0, 4.1), Vector3(0.4, 5.0, 0.3), paint(TEAL, 3.0), 20.0 * side, false)
		light(foot + Vector3(side * 26.0, 5.0, 5.0), TEAL, 3.0, 20.0)
	motes(foot + Vector3(0, 14, 0), Vector3(24, 14, 2), 90, Color(0.4, 1.0, 0.92, 0.8), 0.14, 0.5, 0.6, 3.0, 8.0)
	hum("wind", foot + Vector3(0, 6, 0), -4.0, 90.0, 0.45)
	zone("GateCamp", on(c.x, c.y), 260.0)
	# The camp of the other crew. The table is laid.
	house(c.x + 18, c.y + 12, Vector3(8, 4.0, 6.5), -120, mud)
	prop("Prop_Desk_Medium", _at("far_gate", 9, 12), 20)
	art("Prop_Mug", pose(_at("far_gate", 9, 12, 1.0), 40))
	stand("Prop_Crate_Tarp", c.x + 12, c.y + 17, 70)
	board("GOOD PROGRESS. WEATHER FINE.", c.x - 14, c.y + 22, 0, TEAL, 8.0)
	cache("OtherCrew", _at("far_gate", 5, 16), 200, "Open the other crew's strongbox", [["lunite_ore", 8], ["circuit_board", 6], ["steel_component", 6], ["repair_kit", 2]])
	anchor("saf_gate", _at("far_gate", 0, 4), 0)
	site.keep_ground(Vector3(c.x, 0, c.y), 70.0)
	camp("GateKeeper", _at("far_gate", 0, -14, 0.5), ["trilobite:boss"], 7, 4.0, 600.0)
	_ore(c, ["rock", "copper_deposit", "iron_deposit"], 9, 56.0, 95.0)


# --- along the tracks ----------------------------------------------------------------------------------

func _roadside() -> void:
	_raiders("LongDip", Vector2(-330, -190), ["watcher", "raptor", "watcher"], 3)
	_raiders("RoadToll", Vector2(150, 860), ["raider_gunner", "raider_gunner", "raider_gunner"], 5)
	_raiders("EastPack", Vector2(1190, 160), ["raptor", "raptor", "gnasher"], 5)
	_raiders("SouthLoop", Vector2(-560, 1130), ["gnasher", "gnasher", "raptor"], 5)
	_raiders("GateRoad", Vector2(640, -1080), ["watcher", "watcher", "enforcer"], 6)
	# Something to see and to steer by between the places.
	for spec in [["RoadA", Vector2(300, -330)], ["RoadB", Vector2(-450, -220)], ["RoadC", Vector2(90, 560)], ["RoadD", Vector2(700, 230)], ["RoadE", Vector2(-930, 900)], ["RoadF", Vector2(-1280, -90)], ["RoadG", Vector2(960, 1050)], ["RoadH", Vector2(1190, -120)]]:
		var at: Vector2 = spec[1]
		zone(spec[0], on(at.x, at.y), 500.0)
		tube(on(at.x, at.y, -1.0), 0.35, 13.0, steel, 0.5, true, 10)
		block(on(at.x, at.y, 12.0), Vector3(1.6, 0.8, 1.6), dark, 0, false)
		ball(on(at.x, at.y, 12.9), 0.45, paint(AMBER, 6.0))
		light(on(at.x, at.y, 12.6), AMBER, 3.0, 22.0)
		_ore(at, ["iron_deposit", "copper_deposit", "rock"], 4, 24.0, 55.0)
	# A hauler that did not get through.
	zone("Lost", on(-700, -90), 300.0)
	stand("Rover_1", -700, -90, 70, 1.0, Color(0.5, 0.36, 0.28), 0.3)
	stand("Prop_Crate", -696, -87, 15)
	clear(-700, -90, 10)
	cache("LostHauler", on(-703.5, -92.5), 100, "Search the lost hauler", [["steel_component", 5], ["repair_kit", 2], ["ration_pack", 3]])
	anchor("saf_hauler", on(-700, -83), 0)
