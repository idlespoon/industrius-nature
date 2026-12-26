extends "res://scenes/places/place.gd"

## Glowmire: Lanternroot, a village hung in the branches of five old trees; the Last Relay, the only one
## that still answers; the Sleeper, a hill that breathes; and the mire between them. Dangerous after dark,
## and it is always after dark.

const LANTERN := Color(1.0, 0.76, 0.32)
const VIOLET := Color(0.78, 0.35, 1.0)
const TEAL := Color(0.2, 1.0, 0.8)
const PINK := Color(1.0, 0.4, 0.75)
const TREE := Vector2(0, -32)
const RELAY := Vector2(-86, -82)
const SLEEPER := Vector2(-86, 50)
const HIGH := Vector2(74, 12)
const CHOIR := Vector2(4, 78)
const CELLAR := Vector3(20, -46, -30)
const DREAM := Vector3(-70, -46, 40)
const DECK := 6.0

var bark: Material
var wood: Material
var moss: Material
var stone: Material
var steel: Material
var dark: Material
var hide: Material
var cellar: Cavern
var dream: Cavern


func _build() -> void:
	bark = weathered(Color(0.24, 0.16, 0.23), Color(0.17, 0.2, 0.24), 0.0, 0.95, 0.3)
	wood = weathered(Color(0.42, 0.27, 0.18), Color(0.3, 0.2, 0.16), 0.0, 0.9, 0.4)
	moss = weathered(Color(0.13, 0.3, 0.27), Color(0.2, 0.17, 0.33), 0.0, 1.0, 0.25)
	stone = weathered(Color(0.22, 0.2, 0.28), Color(0.16, 0.26, 0.26), 0.1, 0.8, 0.2)
	steel = paint(Color(0.2, 0.2, 0.25), 0.0, 0.5, 0.5)
	dark = paint(Color(0.06, 0.05, 0.08), 0.0, 0.3, 0.7)
	hide = weathered(Color(0.36, 0.3, 0.5), Color(0.18, 0.5, 0.46), 0.0, 0.8, 0.22)
	cellar = _dig_cellar()
	dream = _dig_dream()
	_village()
	_rootcellar()
	_hut()
	_relay()
	_mire()
	_sleeper()
	_dream_room()
	_far_places()
	_sky()
	_high_stone()
	_choir()
	_ways_down()
	_camp_glow()
	_life()


# --- growing things ----------------------------------------------------------------------------

## A great tree: buttress roots, a trunk with a slow bend and a crown of glowing caps.
func great_tree(x: float, z: float, radius: float, tall: float, seed_value: int, glow: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var foot := on(x, z, -0.6)
	tube(foot, radius * 1.25, tall * 0.18, bark, 0.8, true, 12)
	tube(foot + Vector3(0, tall * 0.17, 0), radius, tall * 0.5, bark, 0.72, true, 12)
	tube(foot + Vector3(0, tall * 0.66, 0), radius * 0.72, tall * 0.3, bark, 0.45, false, 12)
	for i in 7:
		var way := TAU * i / 7.0 + rng.randf_range(-0.2, 0.2)
		var turn := Basis(Vector3.UP, -way + PI * 0.5)
		var reach := radius * rng.randf_range(1.5, 2.1)
		arc(Transform3D(turn, foot + Vector3(cos(way), 0, sin(way)) * radius * 0.7), radius * 1.5, reach, 96, -6, radius * 0.42, bark, 0.35, 7, true)
	for i in 9:
		var way := TAU * i / 9.0 + rng.randf_range(-0.3, 0.3)
		var height := tall * rng.randf_range(0.62, 0.95)
		var reach := radius * rng.randf_range(2.4, 4.0)
		var from := foot + Vector3(0, height, 0)
		var to := from + Vector3(cos(way) * reach, reach * rng.randf_range(0.2, 0.55), sin(way) * reach)
		bar(from, from.lerp(to, 0.55) + Vector3(0, reach * 0.12, 0), radius * 0.26, bark)
		bar(from.lerp(to, 0.55) + Vector3(0, reach * 0.12, 0), to, radius * 0.17, bark)
		_cap(to, radius * rng.randf_range(0.9, 1.5), glow if i % 3 else moss_glow(), i % 3 == 0)
		for j in 3:
			var hang := to + Vector3(rng.randf_range(-1.6, 1.6), -0.2, rng.randf_range(-1.6, 1.6))
			var drop := rng.randf_range(1.5, 4.5)
			bar(hang, hang - Vector3(0, drop, 0), 0.04, moss)
			ball(hang - Vector3(0, drop, 0), 0.11, paint(glow, 3.0))
	_cap(foot + Vector3(0, tall * 0.97, 0), radius * 2.4, glow, true)


func moss_glow() -> Color:
	return TEAL


## A mushroom cap, dark above and lit below.
func _cap(at: Vector3, radius: float, glow: Color, lit := false) -> void:
	job(func(data: Dictionary) -> void:
		_shape(data, "ball", moss, Transform3D(Basis.from_scale(Vector3(radius, radius * 0.42, radius)), at))
		_shape(data, "ball", paint(glow.darkened(0.35), 0.9), Transform3D(Basis.from_scale(Vector3(radius * 0.93, radius * 0.16, radius * 0.93)), at - Vector3(0, radius * 0.06, 0))))
	if lit:
		light(at - Vector3(0, radius * 0.5 + 0.6, 0), glow, 2.0, radius * 3.0 + 4.0)


func mushroom(x: float, z: float, tall: float, glow: Color, lit := true) -> void:
	var foot := on(x, z, -0.3)
	tube(foot, tall * 0.11, tall, paint(Color(0.62, 0.56, 0.7)), 0.7, true, 10)
	_cap(foot + Vector3(0, tall, 0), tall * 0.48, glow, lit)
	ring(foot + Vector3(0, tall * 0.72, 0), tall * 0.13, tall * 0.035, paint(glow, 1.8))


func lantern(at: Vector3, drop := 0.8, color := LANTERN, lit := true) -> void:
	bar(at, at - Vector3(0, drop, 0), 0.03, dark)
	tube(at - Vector3(0, drop + 0.42, 0), 0.17, 0.42, paint(color, 3.2), 0.8, false, 8)
	tube(at - Vector3(0, drop + 0.02, 0), 0.22, 0.08, dark, 0.5, false, 8)
	if lit:
		light(at - Vector3(0, drop + 0.4, 0), color, 1.8, 8.0)


## A round deck round a trunk, with a rail that is open towards the angles in gaps (degrees, 0 = +X, 90 = +Z).
func deck(x: float, z: float, radius: float, y: float, gaps: Array) -> void:
	tube(Vector3(x, y - 0.35, z), radius, 0.35, wood, 1.0, true, 24)
	ring(Vector3(x, y - 0.16, z), radius, 0.2, bark)
	for i in 8:
		var way := TAU * i / 8.0
		bar(Vector3(x + cos(way) * radius * 0.85, y - 0.3, z + sin(way) * radius * 0.85), Vector3(x + cos(way) * radius * 0.3, y - 2.8, z + sin(way) * radius * 0.3), 0.22, bark)
	var count := int(radius * 3.0)
	var last := Vector3.INF
	for i in count + 1:
		var way := TAU * i / count
		var open := gaps.any(func(gap: float) -> bool: return absf(angle_difference(way, deg_to_rad(gap))) < 1.75 / radius)
		if open:
			last = Vector3.INF
			continue
		var at := Vector3(x + cos(way) * (radius - 0.2), y, z + sin(way) * (radius - 0.2))
		bar(at, at + Vector3(0, 1.05, 0), 0.1, wood)
		if last != Vector3.INF:
			bar(last + Vector3(0, 1.02, 0), at + Vector3(0, 1.02, 0), 0.09, wood)
			bar(last + Vector3(0, 0.5, 0), at + Vector3(0, 0.5, 0), 0.05, wood)
			solid((last + at) * 0.5 + Vector3(0, 0.55, 0), Vector3((at - last).length() + 0.05, 1.1, 0.12), rad_to_deg(-atan2(at.z - last.z, at.x - last.x)))
		last = at


## A plank bridge between two points at floor height.
func bridge(from: Vector3, to: Vector3) -> void:
	var along := to - from
	var yaw := rad_to_deg(atan2(along.x, along.z))
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	solid((from + to) * 0.5 - Vector3(0, 0.15, 0), Vector3(2.4, 0.3, along.length()), yaw)
	var count := int(along.length() / 0.45)
	for i in count:
		block(from.lerp(to, (i + 0.5) / count) - Vector3(0, 0.08, 0), Vector3(2.3, 0.1, 0.36), wood, yaw, false)
	for side in [-1.2, 1.2]:
		var off := turn * Vector3(side, 0, 0)
		cable(from + off + Vector3(0, 1.1, 0), to + off + Vector3(0, 1.1, 0), 0.22, 0.07, Color(0.3, 0.22, 0.16))
		bar(from + off - Vector3(0, 0.2, 0), to + off - Vector3(0, 0.2, 0), 0.14, bark)
		solid((from + to) * 0.5 + off + Vector3(0, 0.5, 0), Vector3(0.1, 1.2, along.length()), yaw)
		for i in range(1, 5):
			var at := from.lerp(to, i / 5.0) + off
			bar(at - Vector3(0, 0.1, 0), at + Vector3(0, 0.92, 0), 0.05, wood)


# --- Lanternroot -------------------------------------------------------------------------------

func _village() -> void:
	zone("Village", Vector3(TREE.x, 6, TREE.y), 250.0)
	var path := Color(0.27, 0.19, 0.2, 0.85)
	track([Vector2(0, 15), Vector2(0, 2), Vector2(0, -8)], 7.0, path)
	track([Vector2(-48, 12), Vector2(0, 11), Vector2(48, 12)], 6.0, path)
	track([Vector2(0, -6), Vector2(-12, -14), Vector2(-26, -32), Vector2(-44, -44), Vector2(-62, -62), Vector2(-78, -74)], 5.0, path)
	track([Vector2(0, -6), Vector2(-20, 0), Vector2(-52, 6), Vector2(-68, 28), Vector2(-74, 40)], 5.0, path)
	track([Vector2(0, -6), Vector2(14, -14), Vector2(26, -34), Vector2(24, -60), Vector2(18, -74)], 5.0, path)
	clear(TREE.x, TREE.y, 38)
	clear_way([Vector2(-26, -34), Vector2(-78, -74)], 11.0)
	clear_way([Vector2(-20, 0), Vector2(-54, 6), Vector2(-72, 36)], 11.0)
	clear_way([Vector2(26, -36), Vector2(18, -78)], 10.0)
	board("LANTERNROOT", -7.0, 6.0, 14.0, LANTERN, 5.4)
	great_tree(TREE.x, TREE.y, 3.6, 34.0, 3, VIOLET)
	deck(TREE.x, TREE.y, 9.0, DECK, [90.0, 270.0, 45.0, 135.0, 225.0, 315.0])
	# The long ramp up.
	ramp(Vector3(TREE.x, DECK, TREE.y + 8.7), 0, 3.0, 15.0, DECK, wood)
	for side in [-1.55, 1.55]:
		bar(Vector3(side, DECK + 1.0, TREE.y + 8.7), Vector3(side, 1.0, TREE.y + 23.7), 0.09, wood)
		for i in 6:
			var t := i / 5.0
			bar(Vector3(side, DECK * (1.0 - t) - 0.1, TREE.y + 8.7 + 15.0 * t), Vector3(side, DECK * (1.0 - t) + 1.0, TREE.y + 8.7 + 15.0 * t), 0.09, wood)
		for z in [TREE.y + 12.0, TREE.y + 16.5]:
			var h: float = DECK * (1.0 - (z - TREE.y - 8.7) / 15.0)
			tube(Vector3(side, -0.3, z), 0.16, h, bark, 0.9, true, 8)
		lantern(Vector3(side, 3.0, TREE.y + 24.0), 0.3)
		tube(Vector3(side, -0.3, TREE.y + 24.0), 0.09, 3.3, bark, 1.0, true, 8)
	# Four lesser trees, each with a deck, a home and a bridge to the middle.
	var corner := 0
	for spec in [[18.0, -14.0, 225.0, "MAPS AND SEEDS"], [-18.0, -14.0, 315.0, "HUNTERS"], [-18.0, -50.0, 45.0, "QUIET PLEASE"], [18.0, -50.0, 135.0, "BEDS"]]:
		var at := Vector2(spec[0], spec[1])
		great_tree(at.x, at.y, 1.9, 23.0 + corner * 1.5, 11 + corner, [TEAL, PINK, VIOLET, TEAL][corner])
		deck(at.x, at.y, 6.4, DECK, [spec[2]])
		var out := (at - TREE).normalized()
		var from := TREE + out * 8.8
		var to := at - out * 6.2
		bridge(Vector3(from.x, DECK, from.y), Vector3(to.x, DECK, to.y))
		var home := at + out * 4.0
		var yaw := rad_to_deg(atan2(-out.x, -out.y)) + 80.0 # the door looks along the deck; the trunk is right in front
		var turn := Basis(Vector3.UP, deg_to_rad(yaw))
		var floor_at := Vector3(home.x, DECK, home.y)
		tube(floor_at + Vector3(0, 0, 0), 2.1, 2.7, wood, 1.06, true, 10)
		tube(floor_at + Vector3(0, 2.7, 0), 2.9, 2.0, moss, 0.08, false, 10)
		block(floor_at + turn * Vector3(0.9, 1.1, 1.75), Vector3(1.0, 2.1, 0.6), dark, yaw, false)
		block(floor_at + turn * Vector3(-0.8, 1.5, 1.8), Vector3(0.8, 0.7, 0.45), paint(LANTERN, 1.8), yaw, false)
		sign_text(spec[3], floor_at + turn * Vector3(0, 2.55, 2.27), yaw, 0.26, LANTERN)
		var side_way := Vector2(-out.y, out.x)
		for side in [-1.0, 1.0]:
			var post: Vector2 = at + side_way * side * 5.6 - out * 1.0
			tube(Vector3(post.x, DECK, post.y), 0.07, 2.6, bark, 1.0, false, 8)
			lantern(Vector3(post.x, DECK + 2.6, post.y), 0.2, LANTERN if side > 0 else TEAL)
		corner += 1
	for i in 12:
		var way := TAU * i / 12.0 + 0.13
		lantern(Vector3(TREE.x + cos(way) * 7.4, DECK + 4.4 + 0.5 * sin(i * 3.0), TREE.y + sin(way) * 7.4), 0.6 + 0.5 * (i % 3), [LANTERN, LANTERN, TEAL, PINK][i % 4], i % 3 == 0)
		bar(Vector3(TREE.x + cos(way) * 3.0, DECK + 7.4, TREE.y + sin(way) * 3.0), Vector3(TREE.x + cos(way) * 7.4, DECK + 4.4 + 0.5 * sin(i * 3.0), TREE.y + sin(way) * 7.4), 0.08, bark)
	# Trading on the middle deck, under the lanterns.
	for spot in [["Prop_Crate_Tarp", -7.4, -29.1, 20.0], ["Prop_Barrel1", 8.0, -32.8, 0.0], ["Prop_Barrel1", 8.1, -31.9, 0.0], ["Prop_Crate", 6.6, -30.6, 15.0]]:
		prop(spot[0], Vector3(spot[1], DECK, spot[2]), spot[3], 0.8)
	block(Vector3(-6.2, DECK + 0.5, -32.0), Vector3(0.9, 1.0, 3.6), wood)
	surface(Vector3(-6.2, DECK + 1.0, -32.0), 0.9, 3.6)
	for i in 4:
		art(["Plant_1", "Pickup_Jar", "Plant_2", "Prop_HealthPack_Tube"][i], pose(Vector3(-6.2, DECK + [1.0, 1.25, 1.0, 1.1][i], -33.3 + i * 0.9), i * 40.0, [0.25, 0.4, 0.25, 1.4][i]))
	# Under the decks: ground nobody sleeps on.
	for spec in [[-8.0, -20.0, 2.6, TEAL], [9.0, -21.0, 3.4, PINK], [-11.0, -44.0, 3.0, VIOLET], [10.5, -45.0, 2.2, TEAL], [-26.0, -28.0, 4.6, PINK], [27.0, -27.0, 5.0, TEAL], [7.0, -56.0, 4.0, VIOLET], [-30.0, -47.0, 6.4, TEAL], [31.0, -45.0, 7.0, VIOLET], [-24.0, -4.0, 5.0, TEAL], [27.0, -4.0, 4.4, PINK]]:
		mushroom(spec[0], spec[1], spec[2], spec[3])
	for i in 26:
		var way := i * 2.4
		var spot := TREE + Vector2(cos(way), sin(way)) * (11.0 + i * 0.9)
		if absf(spot.x) < 4.0 and spot.y > -24.0:
			continue
		art(["Plant_3", "Grass_2", "Bush_3", "Plant_1", "Plant_2"][i % 5], pose(on(spot.x, spot.y), i * 55.0, 0.6 + (i % 4) * 0.22))
	motes(Vector3(TREE.x, 6, TREE.y), Vector3(70, 13, 70), 240, Color(0.75, 1.0, 0.55, 0.95), 0.09, 0.15, 0.6, 3.0, 9.0)
	hum("forceField_004", Vector3(TREE.x, 8, TREE.y), -20.0, 50.0, 0.3)
	anchor("giver", Vector3(4.8, DECK + 0.02, -26.6), 150)
	anchor("board", Vector3(5.4, 0, -3.6), 50)
	anchor("vendor", Vector3(-4.6, DECK + 0.02, -31.0), -90)
	person("Oona Fairweather", "F_Adventurer", on(-3.6, -4.4), 170, "Lantern lighter", {"lines": [
		"Up the ramp, love, before the light goes. It went forty years ago. Up the ramp anyway.",
		"Nothing down here is wicked. It is only hungry, and it cannot see lanterns. No one knows why. We hang a lot of lanterns.",
		"Two hundred and eleven of them. I do the round every night, and I talk to each one, and I am perfectly well, thank you."]}, "Idle")
	person("Rook", "M_Punk", Vector3(-15.6, DECK + 0.02, -17.6), 130, "Hunter", {"lines": [
		"East is the brood. South is the old stones, and what lives in them. North is the mire. West is the Sleeper, and we do not hunt west.",
		"If a hill has a pulse, walk round it. That is not a proverb. That is directions."]}, "Idle_Neutral")
	person("Casimir Bold", "M_Casual_2", Vector3(16.0, DECK + 0.02, -17.4), -150, "Draws maps that disagree", {"lines": [
		"I have mapped this valley eleven times. Eleven maps. They do not agree.",
		"The trees move, I think. Not far. Only when nobody is being paid to watch."]}, "Idle")


func _dig_cellar() -> Cavern:
	var cave := Cavern.new(CELLAR, 901)
	cave.rough = 0.3
	cave.domes = [[Vector2(0, 0), 9.5, 6.5], [Vector2(-15, -8), 6.5, 4.8], [Vector2(13, 9), 6.0, 4.6]]
	cave.tunnels = [[Vector2(0, 0), Vector2(-15, -8), 2.4, 3.6], [Vector2(0, 0), Vector2(13, 9), 2.0, 3.4], [Vector2(0, 0), Vector2(0, 12), 2.0, 3.6]]
	return cave


## The room below the great tree: a bar, a fire, and beds for people who cannot climb any more.
func _rootcellar() -> void:
	zone("Village", Vector3.ZERO, 0.0)
	var door := on(TREE.x + 4.5, TREE.y)
	block(door + Vector3(-0.1, 1.4, 0), Vector3(1.0, 3.0, 2.4), dark)
	block(door + Vector3(0.3, 3.0, 0), Vector3(1.4, 0.4, 3.4), bark)
	for z in [-1.4, 1.4]:
		block(door + Vector3(0.3, 1.5, z), Vector3(1.2, 3.2, 0.4), bark)
	block(door + Vector3(0.46, 1.35, 0), Vector3(0.1, 2.5, 2.2), paint(LANTERN, 0.5), 0, false)
	lantern(door + Vector3(1.3, 2.9, 2.0), 0.2)
	sign_text("THE ROOTCELLAR", door + Vector3(1.05, 3.1, 0), 90, 0.34, LANTERN)
	passage("RootcellarDoor", door + Vector3(0.6, 1.4, 0), "Go down to the Rootcellar", cellar.on(0, 8.6, 0.15), 0.0, Vector3(1.0, 2.6, 2.4))
	zone("Rootcellar", CELLAR, 60.0)
	var cave := cellar
	cavern(cave, {"rock": Color(0.4, 0.27, 0.22), "dark": Color(0.18, 0.11, 0.14), "dust": Color(0.36, 0.25, 0.2), "vein_color": TEAL, "vein": 0.35}, Color(0.75, 0.55, 0.5), 0.8)
	var out := cave.on(0, 12.4)
	block(out + Vector3(0, 1.5, 0.7), Vector3(3.0, 3.4, 0.6), dark)
	block(out + Vector3(0, 1.35, 0.38), Vector3(2.0, 2.5, 0.1), paint(LANTERN, 0.5), 0, false)
	passage("RootcellarStairs", out + Vector3(0, 1.4, 0), "Go up to Lanternroot", on(TREE.x + 7.0, TREE.y, 0.3), -90.0, Vector3(2.4, 2.6, 1.0))
	# Roots come through the roof and down the walls.
	for i in 11:
		var way := TAU * i / 11.0 + 0.2
		if absf(angle_difference(way, PI * 0.5)) < 0.4 or absf(angle_difference(way, atan2(-8, -15))) < 0.4 or absf(angle_difference(way, atan2(9, 13))) < 0.4:
			continue
		arc(Transform3D(Basis(Vector3.UP, -way + PI * 0.5), CELLAR + Vector3(cos(way), 0, sin(way)) * 1.6), 5.8 + (i % 3) * 0.3, 7.2, 92, -4, 0.55, bark, 0.5, 8)
	tube(CELLAR + Vector3(0, 4.6, 0), 0.7, 2.6, bark, 2.6, false, 10)
	for i in 6:
		lantern(CELLAR + Vector3(cos(i * 1.05) * 3.4, 5.0, sin(i * 1.05) * 3.4), 1.0 + (i % 3) * 0.4, LANTERN, i % 2 == 0)
	# A bar grown rather than built.
	for i in 7:
		var way := deg_to_rad(200.0 + i * 16.0)
		var at := cave.on(cos(way) * 5.6, sin(way) * 5.6)
		block(at + Vector3(0, 0.5, 0), Vector3(1.7, 1.1, 0.8), bark, 90.0 - rad_to_deg(way))
		block(at + Vector3(0, 1.1, 0), Vector3(1.8, 0.1, 1.1), wood, 90.0 - rad_to_deg(way), false)
		if i % 2 == 0:
			art("Prop_Mug", pose(at + Vector3(0, 1.16, 0), i * 50.0))
	for spot in [[4.0, -1.6], [2.6, 4.0], [-4.0, 3.0]]:
		var at := cave.on(spot[0], spot[1])
		tube(at, 0.55, 0.85, bark, 0.9, true, 9)
		tube(at + Vector3(0, 0.85, 0), 0.95, 0.09, wood, 1.0, false, 12)
		art("Prop_Mug", pose(at + Vector3(0.3, 0.95, 0.1), spot[0] * 50.0))
		for i in 3:
			var way: float = TAU * i / 3.0 + spot[0]
			tube(at + Vector3(cos(way), 0, sin(way)) * 1.6, 0.3, 0.5, moss, 1.15, true, 8)
	light(cave.on(0, -3.4, 2.6), LANTERN, 2.4, 9.0)
	hum("spaceEngineSmall_002", CELLAR + Vector3(0, 2, 0), -26.0, 20.0, 0.4)
	# West: beds in the wall. East: the seed store.
	for i in 3:
		var at := cave.on(-17.6 + i * 2.6, -11.4 + (i % 2) * 0.4)
		block(at + Vector3(0, 0.35, 0), Vector3(1.2, 0.5, 2.1), wood)
		block(at + Vector3(0, 0.65, 0), Vector3(1.1, 0.14, 2.0), paint([Color(0.45, 0.2, 0.4), Color(0.15, 0.4, 0.38), Color(0.55, 0.35, 0.15)][i]), 0, false)
	lantern(cave.on(-15, -7, 3.6), 0.5, PINK)
	for i in 4:
		prop("Prop_Shelves_ThinShort", cave.on(11.0 + i * 1.6, 13.0 - absf(i - 1.5) * 0.5), 180)
		art(["Plant_1", "Plant_2", "Plant_3", "Bush_3"][i], pose(cave.on(11.0 + i * 1.6, 13.0 - absf(i - 1.5) * 0.5, 1.2), i * 80.0, 0.3))
	lantern(cave.on(13, 9, 3.6), 0.5, TEAL)
	anchor("terminal_1", cave.on(15.6, 7.6), 60)
	person("Dov Harrow", "M_Casual_Hoodie", cave.on(-1.2, -7.0), 180, "Cellar keeper", {"lines": [
		"Mind your head, mind the roots, mind the stew. The stew is mostly root. The roots are mostly tree. Everyone is very close here.",
		"The tree lets us stay. I asked it. I took the not falling on me as a yes.",
		"Tamsin used to sit where you are standing. Then she moved nearer the relay. Said it was lonely. The relay, not her."]}, "Idle")
	person("Mira Sallow", "F_Casual", cave.on(3.4, 5.4), 200, "Seed keeper", {"lines": [
		"There is a door in the Sleeper. Between the roots on its quiet side. I went in once, when I was small.",
		"I dreamed a whole other life in there. I was happy in it. I have never told anyone which one I chose."]}, "Idle_Neutral")


# --- the way to the relay ----------------------------------------------------------------------

func _hut() -> void:
	zone("Hut", Vector3(-58, 2, -46), 130.0)
	var at := on(-58, -46)
	var y := at.y + 1.6
	for x in [-2.6, 2.6]:
		for z in [-2.4, 2.4]:
			tube(on(-58 + x, -46 + z, -0.5), 0.2, y - on(-58 + x, -46 + z).y + 0.5, bark, 0.9, true, 8)
	var middle := Vector3(-58, y, -46)
	block(middle - Vector3(0, 0.12, 0), Vector3(6.4, 0.24, 6.4), wood)
	for spec in [[Vector3(-2.6, 1.5, 0), Vector3(0.18, 3.0, 5.2)], [Vector3(0, 1.5, -2.6), Vector3(5.2, 3.0, 0.18)], [Vector3(0, 1.5, 2.6), Vector3(5.2, 3.0, 0.18)], [Vector3(2.6, 1.5, -1.75), Vector3(0.18, 3.0, 1.7)], [Vector3(2.6, 1.5, 1.75), Vector3(0.18, 3.0, 1.7)]]:
		block(middle + spec[0], spec[1], wood)
	for side in [-1.0, 1.0]:
		block(middle + Vector3(0, 3.6, side * 1.55), Vector3(6.6, 0.16, 3.7), moss, 0, false, Vector3(side * 26.0, 0, 0))
	ramp(middle + Vector3(3.2, 0, 0), 90, 1.9, 4.6, y - on(-50.4, -46).y + 0.1, wood)
	prop("Prop_Desk_Small", middle + Vector3(-1.4, 0, -1.8), 0)
	art("Prop_Mug", pose(middle + Vector3(-1.9, 0.93, -1.7), 60))
	block(middle + Vector3(-1.5, 0.35, 1.6), Vector3(1.9, 0.5, 0.9), bark)
	block(middle + Vector3(-1.5, 0.64, 1.6), Vector3(1.8, 0.12, 0.85), paint(Color(0.5, 0.3, 0.55)), 0, false)
	lantern(middle + Vector3(0, 3.2, 0), 0.5)
	lantern(middle + Vector3(3.4, 2.9, 1.2), 0.2, VIOLET)
	anchor("glo_letter", middle + Vector3(-0.9, 0, -0.6), 0)
	clear(-57, -46, 8)
	mushroom(-63.5, -51.0, 5.4, PINK)
	mushroom(-52.5, -52.0, 3.6, TEAL)


## Forty years alone, and it still says good evening.
func _relay() -> void:
	zone("Relay", Vector3(RELAY.x, 10, RELAY.y), 340.0)
	var shell := paint(Color(0.13, 0.13, 0.17), 0.0, 0.4, 0.4)
	var pale := paint(Color(0.5, 0.48, 0.56), 0.0, 0.3, 0.45)
	var top := terrace(RELAY.x, RELAY.y, 15.0, stone, 0.25)
	var middle := Vector3(RELAY.x, top, RELAY.y)
	var glow := paint(VIOLET, 3.5)
	for r in [4.4, 9.0, 14.6]:
		ring(middle + Vector3(0, 0.02, 0), r, 0.13, glow)
	var gate := on(RELAY.x + 17.6, RELAY.y + 14.2)
	var outward := Vector2(0.78, 0.63).normalized()
	ramp(middle + Vector3(outward.x, 0, outward.y) * 14.6, rad_to_deg(atan2(outward.x, outward.y)), 6.0, 19.0, maxf(top - on(RELAY.x + outward.x * 33.6, RELAY.y + outward.y * 33.6).y, 0.4) + 0.2, stone)
	# The tower: three legs, a heart that floats between them and rings that never stopped turning.
	for i in 3:
		var way := TAU * i / 3.0 + 0.5
		var out := Vector3(cos(way), 0, sin(way))
		bar(middle + out * 6.4 + Vector3(0, -0.3, 0), middle + out * 3.0 + Vector3(0, 13.0, 0), 1.1, shell)
		bar(middle + out * 3.0 + Vector3(0, 13.0, 0), middle + out * 1.0 + Vector3(0, 26.0, 0), 0.8, shell)
		bar(middle + out * 5.7 + Vector3(0, 0.6, 0), middle + out * 2.5 + Vector3(0, 12.6, 0), 0.18, glow)
		solid(middle + out * 5.9 + Vector3(0, 1.8, 0), Vector3(1.6, 4.0, 1.6), rad_to_deg(-way))
		arc(Transform3D(Basis(Vector3.UP, -way + PI * 0.5), middle + out * 5.0), 7.0, 6.0, 100, -4, 0.5, bark, 0.3, 8)
	tube(middle + Vector3(0, 25.6, 0), 0.8, 7.0, pale, 0.1, false, 8)
	ball(middle + Vector3(0, 7.2, 0), 1.7, paint(Color(0.85, 0.6, 1.0), 2.2))
	job(func(data: Dictionary) -> void:
		for spec in [[3.1, 0.16, 8.0, 12.0, 7.2], [4.4, 0.2, -13.0, -28.0, 7.2], [7.0, 0.36, 26.0, 8.0, 17.0], [5.2, 0.22, -19.0, -14.0, 20.5]]:
			var hoop := MeshInstance3D.new()
			hoop.mesh = TorusMesh.new()
			hoop.mesh.outer_radius = spec[0]
			hoop.mesh.inner_radius = spec[0] - spec[1]
			hoop.material_override = pale if spec[0] != 5.2 else glow
			hoop.position = middle + Vector3(0, spec[4], 0)
			hoop.rotation_degrees.z = spec[3]
			data.node.add_child(hoop)
			sway(hoop, spec[2], 0.35, 7.0)
		var voice := OmniLight3D.new()
		voice.position = middle + Vector3(0, 6.0, 0)
		voice.light_color = VIOLET
		voice.omni_range = 26.0
		data.node.add_child(voice)
		var talk := voice.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		for power in [5.0, 2.6, 4.2, 2.0, 5.6, 3.0]:
			talk.tween_property(voice, "light_energy", power, 0.9))
	hum("forceField_000", middle + Vector3(0, 5, 0), -3.0, 60.0, 0.42)
	motes(middle + Vector3(0, 9, 0), Vector3(26, 18, 26), 170, Color(0.85, 0.6, 1.0, 0.9), 0.1, 0.5, 0.4, 2.8, 8.0)
	for i in 9:
		var way := TAU * i / 9.0 + 0.9
		if absf(angle_difference(way, atan2(outward.y, outward.x))) < 0.42:
			continue
		var spot := RELAY + Vector2(cos(way), sin(way)) * 12.4
		tube(Vector3(spot.x, top, spot.y), 0.5, 2.0 + (i % 3) * 0.8, shell, 0.8, true, 6)
		ball(Vector3(spot.x, top + 2.4 + (i % 3) * 0.8, spot.y), 0.26, paint([VIOLET, TEAL, PINK][i % 3], 4.0))
	sign_text("GOOD EVENING. YOU ARE THE 1ST VISITOR TODAY.", middle + Vector3(0, 3.0, 0) + Vector3(outward.x, 0, outward.y) * 4.6, rad_to_deg(atan2(outward.x, outward.y)), 0.34, Color(0.9, 0.75, 1.0))
	anchor("glo_relay", middle + Vector3(outward.x, 0, outward.y) * 7.6, rad_to_deg(atan2(-outward.x, -outward.y)) + 180.0)
	anchor("glo_shard", middle - Vector3(outward.x, 0, outward.y) * 8.6, rad_to_deg(atan2(outward.x, outward.y)))
	anchor("landmark_1", on(RELAY.x + 24.5, RELAY.y + 26.0), 0)
	clear(RELAY.x, RELAY.y, 21)
	clear(gate.x, gate.z, 6)
	camp("Adepts", on(-60, -100, 0.4), ["void_adept", "void_adept", "void_adept:elite"], 13, 8.0)


func _mire() -> void:
	zone("Mire", Vector3(20, -5, -98), 220.0)
	var level := -6.1
	tube(Vector3(20, level - 0.05, -98), 27.0, 0.05, paint(Color(0.1, 0.5, 0.45, 0.72), 0.35, 0.1, 0.05), 1.0, false, 40)
	light(Vector3(8, level + 1.0, -96), TEAL, 2.6, 16.0)
	light(Vector3(32, level + 1.0, -100), TEAL, 2.6, 16.0)
	# A boardwalk nobody has mended.
	var last := on(18, -78, 0.25)
	for spot in [Vector2(17, -86), Vector2(20, -94), Vector2(26, -100), Vector2(24, -108)]:
		var next := Vector3(spot.x, maxf(level + 0.55, on(spot.x, spot.y).y + 0.25), spot.y)
		var along := next - last
		var yaw := rad_to_deg(atan2(along.x, along.z))
		block((last + next) * 0.5 - Vector3(0, 0.1, 0), Vector3(2.2, 0.2, along.length() + 0.7), wood, yaw, true, Vector3(-rad_to_deg(atan2(along.y, Vector2(along.x, along.z).length())), 0, 0))
		for side in [-1.0, 1.0]:
			tube(next + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(side, -3.4, 0), 0.13, 4.2, bark, 0.9, false, 7)
		last = next
	block(last + Vector3(0, -0.1, -1.6), Vector3(5.0, 0.2, 5.0), wood)
	tube(last + Vector3(2.0, 0, -3.2), 0.08, 2.8, bark, 1.0, false, 8)
	lantern(last + Vector3(2.0, 2.8, -3.2), 0.2, TEAL)
	cache("MireLantern", last + Vector3(-1.2, 0, -2.6), 150, "Open the drowned chest", [["copper_coil", 3], ["circuit_board", 4], ["steel_component", 3], ["ration_pack", 2]])
	clear(20, -98, 27)
	for spec in [[2.0, -90.0, 6.0, TEAL], [36.0, -88.0, 7.5, VIOLET], [40.0, -104.0, 5.0, PINK], [6.0, -110.0, 8.0, TEAL], [12.0, -101.0, 3.2, PINK], [32.0, -108.0, 3.6, TEAL]]:
		mushroom(spec[0], spec[1], spec[2], spec[3])
	motes(Vector3(20, level + 2.0, -98), Vector3(46, 4, 40), 130, Color(0.5, 1.0, 0.8, 0.9), 0.1, 0.2, 0.7, 2.6, 7.0)
	motes(Vector3(20, level + 0.7, -98), Vector3(50, 1.2, 44), 30, Color(0.45, 0.8, 0.75, 0.1), 7.0, 0.1, 0.4, 0.0, 12.0)
	camp("MireWatch", on(44, -84, 0.4), ["drifter_moth", "drifter_moth", "gnasher"], 11, 7.0)


# --- the Sleeper -------------------------------------------------------------------------------

## A hill with a pulse. Trees have grown on it for longer than there have been people to count them.
func _sleeper() -> void:
	zone("Sleeper", Vector3(SLEEPER.x, 4, SLEEPER.y), 270.0)
	var ground := on(SLEEPER.x, SLEEPER.y)
	var turn := Basis(Vector3.UP, deg_to_rad(35.0))
	var frame := Transform3D(turn, ground - Vector3(0, 1.2, 0))
	skin(frame, [[-15.0, 1.2, 1.6, 0.0], [-12.0, 3.4, 4.2, 0.0], [-8.0, 6.0, 6.8, 0.0], [-3.0, 8.0, 8.6, 0.0], [2.0, 8.2, 8.4, 0.0], [6.5, 6.6, 7.0, 0.0], [10.0, 4.6, 5.2, 0.0], [12.5, 3.4, 4.0, 0.0]], -12, 192, 22, hide, 0.0, 6, Callable(), true, 0.035)
	# The head rests on folded arms.
	var head := frame * Transform3D(Basis(Vector3.UP, deg_to_rad(-28.0)), Vector3(16.0, 0.6, 1.5))
	skin(head, [[-4.6, 3.0, 3.2, 0.4], [-2.0, 3.9, 4.0, 0.4], [1.0, 3.6, 3.6, 0.2], [4.0, 2.5, 2.7, 0.0], [6.6, 1.5, 1.9, -0.2], [7.8, 0.5, 0.9, -0.3]], -14, 194, 18, hide, 0.0, 9, Callable(), true, 0.02)
	for side in [-1.0, 1.0]:
		# A shut eye: one line of light.
		arc(head * Transform3D(Basis.from_euler(Vector3(0, 0, 0)) * Basis(Vector3.UP, side * PI * 0.5 - side * 0.35), Vector3(1.6, 1.7, side * 3.35)) * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), -0.55, 1.15, 20, 160, 0.14, paint(TEAL, 3.5), 1.0, 8)
		arc(head * Transform3D(Basis(Vector3.UP, PI * 0.5 + side * 0.5), Vector3(-2.6, 2.6, side * 2.2)), 5.0, 6.5, 170, 60, 0.7, paint(Color(0.55, 0.5, 0.6)), 0.12, 9)
		skin(frame * Transform3D(Basis(Vector3.UP, deg_to_rad(side * -18.0)), Vector3(11.0, 0.2, side * 6.4)), [[-5.0, 1.0, 1.2, 0.2], [-2.5, 2.2, 2.3, 0.2], [1.0, 2.0, 2.0, 0.1], [5.0, 1.5, 1.7, 0.0], [7.6, 1.2, 1.9, 0.0], [8.8, 0.3, 0.8, 0.0]], -20, 200, 12, hide, 0.0, 12)
		for i in 5:
			var way := deg_to_rad(58.0 - i * 3.0)
			var x := -9.0 + i * 4.2
			var size: float = [6.0, 7.8, 8.4, 7.6, 5.6][i]
			ball(frame * Vector3(x, sin(way) * size * 0.98, side * cos(way) * size * 1.08), 0.34, paint(TEAL if i % 2 else VIOLET, 3.0))
	# Tail, curled round.
	var last := frame * Vector3(-14.0, 0.8, 0)
	for i in range(1, 9):
		var next := frame * Vector3(-14.0 - 6.5 * sin(i * 0.33), 0.8 - i * 0.03, 9.0 * (1.0 - cos(i * 0.33)))
		next.y = maxf(next.y, on(next.x, next.z).y + 0.3)
		bar(last, next, 2.0 - i * 0.2, hide)
		solid((last + next) * 0.5, Vector3(1.8 - i * 0.17, 1.8 - i * 0.17, (next - last).length()), rad_to_deg(atan2(next.x - last.x, next.z - last.z)))
		last = next
	for spec in [[-6.0, 0.6, "Tree_Light_1", 1.4], [-1.0, -2.6, "Tree_Light_2", 1.7], [1.5, 2.0, "Tree_Swirl_2", 1.0], [6.0, -0.6, "Tree_Light_1", 1.1], [-3.4, 3.4, "Bush_3", 1.2], [4.0, -3.6, "Plant_1", 1.2]]:
		var wide := 8.2 - absf(spec[0]) * 0.28
		art(spec[2], pose(frame * Vector3(spec[0], sqrt(maxf(0.0, 1.0 - pow(spec[1] / wide, 2.0))) * wide * 0.96, spec[1]), spec[0] * 60.0, spec[3]))
	# Bright trees stand in a ring and lean in.
	for i in 13:
		var way := TAU * i / 13.0 + 0.15
		var spot := SLEEPER + Vector2(cos(way), sin(way)) * (24.0 + (i % 3) * 2.0)
		if spot.distance_to(Vector2(-70, 34)) < 6.0:
			continue
		var at := on(spot.x, spot.y)
		art(["Tree_Light_1", "Tree_Light_2"][i % 2], pose(at, 90.0 - rad_to_deg(way), 2.2 + (i % 3) * 0.4), Color.WHITE)
		solid_round(at, 0.6, 4.0)
		light(at + Vector3(0, 6.0, 0), LANTERN, 2.0, 13.0)
	for spec in [[Vector3(24, 5, 8), TEAL], [Vector3(2, 6, 14), VIOLET], [Vector3(2, 6, -14), LANTERN], [Vector3(-16, 6, 4), TEAL], [Vector3(22, 6, -8), LANTERN]]:
		light(frame * spec[0], spec[1], 5.0, 18.0)
	motes(ground + Vector3(0, 6, 0), Vector3(48, 12, 48), 220, Color(1.0, 0.9, 0.5, 0.9), 0.1, 0.3, 0.5, 3.0, 9.0)
	hum("spaceEngineLow_001", ground + Vector3(0, 3, 0), -2.0, 46.0, 0.22)
	# The door in its quiet side.
	var side_at := frame * Vector3(-1.0, 0, 9.4)
	var mouth := on(side_at.x, side_at.z)
	for i in 3:
		arc(Transform3D(turn, mouth + turn * Vector3(-1.9 + i * 1.9, 0, -1.4 + 0.2 * i)) * Transform3D(Basis(Vector3.UP, 0.3 * (i - 1)), Vector3.ZERO), 3.6, 2.6, 110, -10, 0.5, bark, 0.5, 8)
	block(mouth + turn * Vector3(0, 1.3, -0.5), Vector3(2.6, 2.9, 0.8), dark, 35)
	block(mouth + turn * Vector3(0, 1.3, -0.08), Vector3(1.9, 2.3, 0.06), paint(VIOLET, 0.8), 35, false)
	light(mouth + turn * Vector3(0, 1.6, 1.2), VIOLET, 2.2, 8.0)
	passage("SleepersDoor", mouth + turn * Vector3(0, 1.3, 0.1), "Step inside the Sleeper's dream", dream.on(0, 9.0, 0.15), 0.0, Vector3(2.2, 2.6, 0.9), 35)
	anchor("glo_heart", on(-70, 36), -35)
	anchor("landmark_2", on(-68, 40), -50)
	clear(SLEEPER.x, SLEEPER.y, 30)


func _dig_dream() -> Cavern:
	var cave := Cavern.new(DREAM, 1234)
	cave.rough = 0.25
	cave.domes = [[Vector2(0, 0), 13.0, 12.0], [Vector2(-22, -12), 7.0, 6.5]]
	cave.tunnels = [[Vector2(0, 0), Vector2(0, 12), 2.2, 4.0], [Vector2(0, 0), Vector2(-22, -12), 1.7, 3.2]]
	return cave


## Inside: a round room under a sky that belongs to some other world.
func _dream_room() -> void:
	zone("Dream", DREAM, 60.0)
	var cave := dream
	cavern(cave, {"rock": Color(0.2, 0.14, 0.36), "dark": Color(0.05, 0.03, 0.14), "dust": Color(0.24, 0.2, 0.42), "vein_color": VIOLET, "vein": 1.6, "rough": 0.5}, Color(0.6, 0.45, 0.9), 0.9)
	var out := cave.on(0, 12.6)
	block(out + Vector3(0, 1.5, 0.6), Vector3(3.0, 3.4, 0.6), dark)
	block(out + Vector3(0, 1.35, 0.28), Vector3(1.9, 2.4, 0.1), paint(LANTERN, 0.8), 0, false)
	var door := on(SLEEPER.x, SLEEPER.y)
	var turn := Basis(Vector3.UP, deg_to_rad(35.0))
	var home := door + turn * Vector3(-1.0, 0, 12.6)
	passage("WakeUp", out + Vector3(0, 1.4, 0), "Wake up", on(home.x, home.z, 0.3), 215.0, Vector3(2.4, 2.6, 0.9))
	# Little worlds hang over a still pool.
	water(DREAM + Vector3(0, 0.25, -1.0), 7.6, Color(0.12, 0.08, 0.3, 0.8), 0.25)
	for i in 9:
		var way := i * 2.4
		var at := DREAM + Vector3(cos(way) * (2.0 + i * 0.75), 3.4 + (i % 4) * 1.5, -1.0 + sin(way) * (2.0 + i * 0.75))
		actor("Planet_%d" % [1, 5, 7, 8, 9, 10, 2, 3, 6][i], pose(at, i * 40.0, 0.24 + 0.06 * (i % 3)), func(node: Node3D) -> void: sway(node, 14.0 + i * 3.0, 0.5, 5.0 + i))
		bar(Vector3(at.x, cave.roof(at.x - DREAM.x, at.z - DREAM.z) + 0.4, at.z), at + Vector3(0, 0.6, 0), 0.02, paint(Color(0.8, 0.7, 1.0), 1.5))
	light(DREAM + Vector3(0, 5.0, -1.0), Color(0.7, 0.5, 1.0), 3.6, 18.0)
	light(DREAM + Vector3(0, 0.9, -1.0), TEAL, 2.0, 10.0)
	motes(DREAM + Vector3(0, 5, 0), Vector3(22, 9, 22), 160, Color(0.9, 0.85, 1.0, 0.95), 0.05, 0.05, 0.1, 3.5, 10.0)
	hum("forceField_002", DREAM + Vector3(0, 3, 0), -8.0, 30.0, 0.35)
	# A table laid for two, in the middle of the water.
	tube(DREAM + Vector3(0, -0.6, -1.0), 2.6, 1.0, stone, 0.95, true, 9)
	tube(DREAM + Vector3(0, 0.4, -1.0), 0.14, 0.8, bark, 1.0, false, 8)
	tube(DREAM + Vector3(0, 1.18, -1.0), 0.9, 0.08, wood, 1.0, false, 12)
	for x in [-1.5, 1.5]:
		prop("Prop_Chair", DREAM + Vector3(x, 0.4, -1.0), 90 if x > 0 else -90)
		art("Prop_Mug", pose(DREAM + Vector3(x * 0.35, 1.26, -1.0), x * 60.0))
	lantern(DREAM + Vector3(0, 3.4, -1.0), 0.9)
	bar(DREAM + Vector3(0, 11.0, -1.0), DREAM + Vector3(0, 3.4, -1.0), 0.03, dark)
	sign_text("YOU WERE HAPPY HERE.", cave.on(0, -10.2, 3.2), 0, 0.42, Color(0.85, 0.75, 1.0))
	anchor("landmark_3", cave.on(-1.5, 7.4), 0)
	anchor("vault", cave.on(-23.4, -13.4), -30)
	crystals(cave.on(-26.4, -10.4), 6, 2.2, VIOLET, 1.4, 5)
	crystals(cave.on(-20.0, -16.4), 5, 1.7, TEAL, 1.4, 6)
	light(cave.on(-22, -12, 2.6), PINK, 2.0, 9.0)
	cache("DreamBox", cave.on(-24.8, -14.8), 40, "Open the box you left here", [["hunting_rifle", 1], ["ammo_rifle", 30], ["steel_component", 6], ["circuit_board", 5], ["repair_kit", 2], ["copper_coil", 3]])


# --- further out -------------------------------------------------------------------------------

func _far_places() -> void:
	# A circle of cushions where someone read aloud.
	zone("Reading", Vector3(100, 6, -64), 130.0)
	mushroom(102, -67, 5.6, PINK)
	for i in 6:
		var way := TAU * i / 6.0
		tube(on(99 + cos(way) * 2.4, -62 + sin(way) * 2.4), 0.45, 0.35, moss, 1.1, true, 9)
	lantern(on(99, -62, 2.4), 0.2)
	tube(on(99.3, -62), 0.07, 2.5, bark, 1.0, true, 7)
	anchor("secret_1", on(97.5, -60.4), 140)
	clear(100, -64, 8)
	# Two stones by a pool, close together.
	zone("Pool", Vector3(-112, -6, 4), 140.0)
	tube(Vector3(-117, -8.3, 1), 12.0, 0.05, paint(Color(0.12, 0.45, 0.5, 0.75), 0.4, 0.1, 0.05), 1.0, false, 32)
	light(Vector3(-117, -7.0, 1), TEAL, 2.6, 14.0)
	for z in [5.4, 6.8]:
		tube(on(-106.4, z, -0.4), 0.5, 1.2, stone, 0.85, true, 6)
	anchor("secret_3", on(-104.0, 6.2), 90)
	mushroom(-107, 1.0, 4.4, VIOLET)
	clear(-112, 4, 13)
	# Broad leaves to sit out the rain.
	zone("Leaves", Vector3(66, 8, 96), 140.0)
	for i in 3:
		mushroom(66 + cos(i * 2.1) * 3.0, 99 + sin(i * 2.1) * 2.4, 4.6 + i, TEAL if i % 2 else VIOLET, i == 0)
	block(on(65.5, 96.4, 0.45), Vector3(3.0, 0.14, 0.8), wood, 10)
	block(on(65.5, 96.4, 0.2), Vector3(2.4, 0.4, 0.5), bark, 10, false)
	anchor("secret_2", on(63.0, 94.4), 200)
	cache("RainBox", on(68.6, 95.0), -120, "Open the tin under the bench", [["ration_pack", 4], ["fastener", 16], ["copper_wire", 14], ["repair_kit", 1]])
	clear(66, 97, 8)
	# The old stones, and their warden.
	zone("Stones", Vector3(38, 6, 98), 230.0)
	var tall := 7.0
	for i in 9:
		var way := TAU * i / 9.0
		var spot := Vector2(36, 98) + Vector2(cos(way), sin(way)) * 12.5
		var foot := on(spot.x, spot.y)
		if i == 6:
			block(foot + Vector3(0, 0.6, 0), Vector3(1.6, 1.4, tall), stone, -rad_to_deg(way) + 20)
			continue
		block(foot + Vector3(0, tall * 0.42, 0), Vector3(1.7, tall, 1.2), stone, -rad_to_deg(way) + 90, true, Vector3(2.0 * sin(i * 2.0), 0, 3.0 * cos(i * 1.7)))
		block(foot + Vector3(-cos(way), 0, -sin(way)) * 0.66 + Vector3(0, tall * 0.45, 0), Vector3(0.14, 3.0, 0.1), paint(PINK, 2.8), -rad_to_deg(way) + 90, false)
		if i % 2 == 0:
			light(foot + Vector3(-cos(way), 0, -sin(way)) * 2.0 + Vector3(0, 2.5, 0), PINK, 2.0, 10.0)
	clear(36, 98, 16)
	camp("StoneWarden", on(36, 98, 0.5), ["trilobite:boss"], 14, 4.0, 600.0)
	camp("Brood", on(82, -36, 0.4), ["brood_giant", "gnasher", "gnasher", "drifter_moth"], 11, 9.0)
	clear(82, -36, 11)
	# A Compact survey pod that the jungle has been unpacking for years.
	zone("Pod", Vector3(106, 0, 20), 130.0)
	var pod := on(107, 20)
	art("House_Single", pose(pod - Vector3(0, 0.9, 0), 210, 1.1, Vector3(14, 0, -10)), Color(0.62, 0.66, 0.6))
	solid(pod + Vector3(0, 1.2, 0), Vector3(3.8, 3.6, 3.8), 210)
	for i in 5:
		arc(Transform3D(Basis(Vector3.UP, i * 1.3), pod), 3.6, 3.4, 100, -10, 0.3, bark, 0.3, 8)
	light(pod + Vector3(-2.6, 1.6, 0), TEAL, 1.8, 8.0)
	cache("OvergrownPod", on(103.0, 21.5), 90, "Cut open the overgrown locker", [["circuit_board", 4], ["steel_component", 4], ["ammo_ball", 40]])
	clear(106, 20, 8)


# --- the sky, the high stone and the choir -------------------------------------------------------

func _sky() -> void:
	zone("Sky", Vector3.ZERO, 420.0)
	var sun := Vector3(-0.75, 0.35, 0.5)
	var at := Vector3(430, 420, -760)
	sky_globe(at, 150.0, [Color(0.34, 0.2, 0.5), Color(0.72, 0.46, 0.7), Color(0.95, 0.78, 0.8), Color(0.85, 0.55, 1.0), Color(1.0, 0.92, 1.0)], sun, 0.12, 1.0, Vector3(-9, 0, 24))
	sky_globe(Vector3(120, 390, -820), 34.0, [Color(0.2, 0.42, 0.44), Color(0.35, 0.62, 0.58), Color(0.8, 0.95, 0.9), Color(0.5, 1.0, 0.9), Color(1.0, 0.95, 1.0)], sun, 0.3)
	job(func(data: Dictionary) -> void:
		for spec in [[205.0, 262.0, 0.5], [270.0, 300.0, 0.28]]:
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in 96:
				var a := TAU * i / 96.0
				var b := TAU * (i + 1) / 96.0
				var p := [Vector3(cos(a), 0, sin(a)) * spec[0], Vector3(cos(a), 0, sin(a)) * spec[1], Vector3(cos(b), 0, sin(b)) * spec[1], Vector3(cos(b), 0, sin(b)) * spec[0]]
				for k: int in [0, 1, 2, 0, 2, 3]:
					tool.add_vertex(p[k])
			var look := StandardMaterial3D.new()
			look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			look.cull_mode = BaseMaterial3D.CULL_DISABLED
			look.albedo_color = Color(0.85, 0.66, 0.95, spec[2])
			look.disable_fog = true
			var band := MeshInstance3D.new()
			band.mesh = tool.commit()
			band.material_override = look
			band.position = at
			band.rotation_degrees = Vector3(-9, 0, 24)
			band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			data.node.add_child(band))


## A piece of ground that never came down: flat on top, a hanging root of rock below.
func _island(middle: Vector3, radius: float, seed_value: int, solid_top: bool, bob := 0.0) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.11
	noise.fractal_octaves = 3
	var points: Array[Vector3] = []
	var around := 28
	var rows := 14
	for j in rows + 1:
		for i in around + 1:
			var way := TAU * (i % around) / around
			var fall := PI * j / rows
			var out := Vector3(sin(fall) * cos(way), cos(fall), sin(fall) * sin(way))
			var lump := noise.get_noise_3dv(out * radius * 1.5 + middle)
			var p := out * radius * (1.0 + lump * 0.4)
			p.y = lump * 0.35 if out.y > 0.0 else p.y * (0.8 + 0.35 * absf(out.y)) + lump * 0.8
			points.append(p)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for j in rows:
		for i in around:
			var a := j * (around + 1) + i
			for corner: int in [a, a + 1, a + around + 1, a + 1, a + around + 2, a + around + 1]:
				tool.add_vertex(points[corner])
	tool.generate_normals()
	var mesh := tool.commit()
	if solid_top:
		var shape := CollisionShape3D.new()
		shape.shape = mesh.create_trimesh_shape()
		(shape.shape as ConcavePolygonShape3D).backface_collision = true
		shape.position = middle
		_solids.add_child(shape)
	var look := rock({"rock": Color(0.46, 0.38, 0.66), "dark": Color(0.2, 0.15, 0.34), "dust": Color(0.13, 0.36, 0.33), "vein_color": VIOLET, "vein": 1.3, "rough": 0.8})
	job(func(data: Dictionary) -> void:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = look
		node.position = middle
		data.node.add_child(node)
		if bob > 0.0:
			var tree := Art.place(node, path_of("Tree_Floating_%d" % (seed_value % 3 + 1)), pose(Vector3(0, 0.1, 0), seed_value * 50.0, radius * 0.13))
			tree.name = "Tree"
			sway(node, 0.0, bob, 7.0 + seed_value % 5))
	light(middle - Vector3(0, radius * 1.7, 0), VIOLET, 7.0, radius * 4.5)


func _high_stone() -> void:
	zone("HighStone", Vector3(HIGH.x, 8, HIGH.y), 260.0)
	var ground := on(HIGH.x, HIGH.y)
	clear(HIGH.x, HIGH.y, 15.0)
	clear_way([Vector2(50, 12), Vector2(HIGH.x - 12, HIGH.y - 4)], 6.0)
	track([Vector2(48, 12), Vector2(56, 11), Vector2(HIGH.x - 10.5, HIGH.y - 3)], 4.0, Color(0.2, 0.14, 0.24, 0.8))
	var top := ground + Vector3(0, 13.0, 0)
	_island(top, 6.4, 3, true)
	for spec in [[Vector3(17, 14.5, -12), 4.6, 4, 0.5], [Vector3(-9, 17.0, 17), 3.6, 5, 0.4], [Vector3(24, 9.5, 11), 5.4, 6, 0.6], [Vector3(6, 21.5, -24), 3.0, 7, 0.35], [Vector3(33, 19.0, -4), 4.0, 8, 0.45], [Vector3(-3, 24.5, 4), 2.2, 9, 0.3]]:
		_island(ground + spec[0], spec[1], spec[2], false, spec[3])
	# The root that grew up to it, once round and a little more.
	var last := Vector3.ZERO
	var steps := 34
	for i in steps + 1:
		var t := float(i) / steps
		var way := PI * 1.08 + t * TAU * 1.12
		var out := 10.6 - smoothstep(0.86, 1.0, t) * 5.6
		var spot := Vector3(HIGH.x + cos(way) * out, 0, HIGH.y + sin(way) * out)
		spot.y = lerpf(on(spot.x, spot.z).y + 0.05, top.y + 0.12, smoothstep(0.0, 1.0, t) * 0.35 + t * 0.65)
		if i > 0:
			var along := spot - last
			var yaw := rad_to_deg(atan2(along.x, along.z))
			var lean := -rad_to_deg(atan2(along.y, Vector2(along.x, along.z).length()))
			block((last + spot) * 0.5 - Vector3(0, 0.16, 0), Vector3(2.6, 0.32, along.length() + 0.9), wood, yaw, true, Vector3(lean, 0, 0))
			bar(last - Vector3(0, 0.55, 0), spot - Vector3(0, 0.55, 0), 0.75, bark)
			if i % 5 == 0:
				var side := Vector3(cos(way), 0, sin(way)) * 1.15
				tube(spot + side, 0.05, 0.9, wood, 1.0, false, 6)
				ball(spot + side + Vector3(0, 1.0, 0), 0.15, paint(LANTERN, 4.0))
				light(spot + side + Vector3(0, 1.1, 0), LANTERN, 1.1, 5.0)
			if i % 7 == 0 and spot.y - on(spot.x, spot.z).y > 1.5:
				bar(on(spot.x, spot.z, -0.4), spot - Vector3(0, 0.6, 0), 0.5, bark)
		last = spot
	# What is up there: two seats, one tree, and the best view of the rings.
	art("Tree_Light_1", pose(top + Vector3(-3.0, 0.1, -2.6), 30, 0.8))
	solid_round(top + Vector3(-3.0, 0, -2.6), 0.4, 3.0)
	for spot in [Vector3(1.4, 0.35, -3.4), Vector3(3.2, 0.35, -2.2)]:
		block(top + spot, Vector3(1.1, 0.5, 0.7), stone, -30)
	for i in 7:
		art(["Bush_1", "Grass_2", "Plant_2"][i % 3], pose(top + Vector3(cos(i * 0.9 + 2.0) * 4.6, 0.05, sin(i * 0.9 + 2.0) * 4.6), i * 60.0, 0.4))
	light(top + Vector3(0, 2.6, -1.0), LANTERN, 2.0, 9.0)
	motes(top + Vector3(4, 2, 0), Vector3(34, 18, 34), 110, Color(0.85, 0.6, 1.0, 0.85), 0.08, 0.25, 0.3, 2.4, 9.0)
	hum("forceField_001", top - Vector3(0, 5, 0), -10.0, 30.0, 0.35)
	anchor("glo_high", top + Vector3(0.4, 0.3, -1.2), 0)
	anchor("terminal_2", top + Vector3(2.8, 0.3, 1.6), -90)
	cache("SkywatchersBox", top + Vector3(-1.4, 0.3, 3.0), 160, "Open the skywatcher's box", [["circuit_board", 4], ["copper_coil", 3], ["repair_kit", 2], ["ammo_rifle", 30]])
	person("Fenn Aldous", "M_Adventurer", top + Vector3(2.4, 0.3, -0.4), 200, "Skywatcher", {"lines": [
		"You walked the root! It only grew in after the Quiet. As if somebody wanted to be visited.",
		"These stones used to be a hill. One night it let go of the ground. No noise at all. My dog slept through it.",
		"Look at the rings and count the gaps. There are nine now. When my mother taught me, there were eight."]}, "Idle_Neutral")


## Seven bell flowers, each with a note of its own. In the middle they add up to a word nobody can quite catch.
func _choir() -> void:
	zone("Choir", Vector3(CHOIR.x, 4, CHOIR.y), 240.0)
	clear(CHOIR.x, CHOIR.y, 15.0)
	clear_way([Vector2(0, 47), Vector2(CHOIR.x, CHOIR.y)], 6.0)
	track([Vector2(0, 47), Vector2(3, 58), Vector2(CHOIR.x, CHOIR.y - 6)], 4.0, Color(0.2, 0.14, 0.24, 0.8))
	var stalk := weathered(Color(0.14, 0.32, 0.36), Color(0.3, 0.18, 0.42), 0.0, 0.7, 0.4)
	for i in 7:
		var way := TAU * i / 7.0 + 0.23
		var foot := on(CHOIR.x + cos(way) * 9.5, CHOIR.y + sin(way) * 9.5, -0.3)
		var inward := Vector3(-cos(way), 0, -sin(way))
		var tall := 6.2 + 2.4 * absf(sin(i * 2.1))
		var color: Color = [VIOLET, TEAL, PINK, LANTERN][i % 4]
		var last := foot
		for j in 9:
			var t := (j + 1) / 9.0
			var next := foot + Vector3(0, sin(t * PI * 0.72) * tall, 0) + inward * pow(t, 2.2) * 4.6
			bar(last, next, lerpf(0.62, 0.2, t), stalk)
			last = next
		solid_round(foot, 0.45, 3.0)
		var petal := paint(Color(color, 1.0).darkened(0.35), 0.9, 0.0, 0.35)
		job(func(data: Dictionary) -> void:
			var bell := Node3D.new()
			bell.position = last
			data.node.add_child(bell)
			for spec in [[0.3, 1.05, 1.5, -0.75, petal], [1.05, 1.55, 0.35, -1.65, petal]]:
				var cup := MeshInstance3D.new()
				var form := CylinderMesh.new()
				form.top_radius = spec[0]
				form.bottom_radius = spec[1]
				form.height = spec[2]
				form.cap_bottom = false
				form.cap_top = spec[0] < 0.5
				form.radial_segments = 14
				cup.mesh = form
				var skin_paint: StandardMaterial3D = (spec[4] as StandardMaterial3D).duplicate()
				skin_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
				cup.material_override = skin_paint
				cup.position.y = spec[3]
				bell.add_child(cup)
			var tongue := MeshInstance3D.new()
			tongue.mesh = SphereMesh.new()
			tongue.mesh.radius = 0.34
			tongue.mesh.height = 0.68
			tongue.material_override = paint(color, 5.0)
			tongue.position.y = -1.7
			bell.add_child(tongue)
			var swing := bell.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			swing.tween_property(bell, "rotation", Vector3(inward.z, 0, -inward.x) * 0.2, 2.4 + i * 0.23)
			swing.tween_property(bell, "rotation", Vector3(-inward.z, 0, inward.x) * 0.2, 2.4 + i * 0.23))
		light(last + Vector3(0, -2.3, 0), color, 2.6, 9.0)
		hum("forceField_%03d" % (i % 5), last, -15.0, 20.0, [0.5, 0.56, 0.63, 0.75, 0.84, 1.0, 1.12][i])
	var middle := on(CHOIR.x, CHOIR.y)
	for r in [1.4, 2.6]:
		ring(middle + Vector3(0, 0.08, 0), r, 0.06, paint(TEAL, 2.4))
	block(middle + Vector3(0, 0.15, 0), Vector3(1.4, 0.3, 1.4), stone, 20)
	motes(middle + Vector3(0, 3, 0), Vector3(17, 6, 17), 90, Color(0.7, 1.0, 0.9, 0.85), 0.07, 0.3, 0.25, 2.4, 7.0)
	anchor("glo_choir", middle + Vector3(0, 0.05, -2.0), 180)


# --- life ----------------------------------------------------------------------------------------

func _life() -> void:
	walker("F_Adventurer", [[0.0, 12.0, 6], [-1.0, -5.0, 9, "Idle_Neutral", 0], [4.0, -2.0, 6, "Interact", 50]])
	walker("M_Casual_Hoodie", [[-8.0, 2.0, 5], [-30.0, 3.0, 4], [-52.0, 7.0, 12, "Idle_Neutral", 140]], 0.9)
	walker("F_Worker", [[13.0, -13.0, 5, "Interact", 45], [26.0, -33.0, 8, "Interact", -90], [24.0, -58.0, 9], [19.5, -44.2]])
	walker("M_Worker", [[30.0, 12.0, 6], [48.0, 13.0, 9, "Idle_Neutral", -90], [8.0, 9.0, 5]])
	var foot := Color(0.3, 0.2, 0.42)
	for spec in [[-14, 4, 5, 13.0, TEAL, 0.8], [26, -8, 5, 14.0, LANTERN, 0.9], [-50, -30, 6, 16.0, PINK, 1.2], [50, 40, 6, 18.0, VIOLET, 1.1], [-40, 40, 6, 16.0, TEAL, 1.4], [20, 70, 5, 16.0, PINK, 1.0]]:
		critters("snail", spec[0], spec[1], spec[2], spec[3], foot, spec[4], spec[5], 0.35, 0.9, 2.2, 3.0)
	flock(Vector3(10, 40, -10), 7, 46.0, 2.6, Color(0.5, 0.95, 0.9), "ray", 7.0, 2.6, 1.3)
	flock(Vector3(-60, 34, 30), 5, 36.0, 2.0, Color(0.95, 0.5, 0.9), "ray", 6.0, 3.0, 1.3)
	flight("Pancake", Vector3(-420, 100, 130), Vector3(420, 85, -120), 280.0, 30.0, 70.0, 3.0, 180.0, Color(0.9, 0.6, 1.0))
	sky = {"sound": "night", "every": 420.0, "lasts": 170.0, "offset": 90.0, "wind": Vector3(1.4, 1.0, 0.8), "color": Color(0.6, 1.0, 0.85, 0.9), "grains": 1300, "grain": Vector2(0.07, 0.07), "glow": 1.2, "thick": 2.2, "always": 0.05}


## Every way down from the trees is lit and named, because the only one was behind a trunk from most of the decks.
func _ways_down() -> void:
	# A second ramp, at the back, towards the relay and the boardwalk.
	var back := TREE.y - 8.7
	ramp(Vector3(TREE.x, DECK, back), 180, 3.0, 15.0, DECK, wood)
	for side in [-1.55, 1.55]:
		bar(Vector3(side, DECK + 1.0, back), Vector3(side, 1.0, back - 15.0), 0.09, wood)
		for i in 6:
			var t := i / 5.0
			bar(Vector3(side, DECK * (1.0 - t) - 0.1, back - 15.0 * t), Vector3(side, DECK * (1.0 - t) + 1.0, back - 15.0 * t), 0.09, wood)
		for run in [3.3, 7.8]:
			tube(Vector3(side, -0.3, back - run), 0.16, DECK * (1.0 - run / 15.0), bark, 0.9, true, 8)
		tube(Vector3(side, -0.3, back - 15.3), 0.09, 3.3, bark, 1.0, true, 8)
		lantern(Vector3(side, 3.0, back - 15.3), 0.3)
	for spec in [[TREE.y + 8.6, 180.0, "DOWN TO THE PADS"], [TREE.y - 8.6, 0.0, "DOWN TO THE RELAY"]]:
		var z: float = spec[0]
		for side in [-1.75, 1.75]:
			tube(Vector3(side, DECK, z), 0.11, 3.3, bark, 1.0, true, 8)
			lantern(Vector3(side, DECK + 3.3, z), 0.25)
		bar(Vector3(-1.9, DECK + 3.2, z), Vector3(1.9, DECK + 3.2, z), 0.16, wood)
		sign_text(spec[2], Vector3(0, DECK + 2.8, z - signf(z - TREE.y) * 0.15), spec[1], 0.25, LANTERN)
		light(Vector3(0, DECK + 2.4, z), LANTERN, 2.4, 9.0)
	# From each of the lesser decks, lights along the bridge lead to the middle, and a board says so.
	for at: Vector2 in [Vector2(18, -14), Vector2(-18, -14), Vector2(-18, -50), Vector2(18, -50)]:
		var out := (at - TREE).normalized()
		var side_way := Vector2(-out.y, out.x)
		var gate: Vector2 = at - out * 5.7
		var yaw := rad_to_deg(atan2(out.x, out.y))
		for side in [-1.55, 1.55]:
			var post: Vector2 = gate + side_way * side
			tube(Vector3(post.x, DECK, post.y), 0.09, 2.7, bark, 1.0, true, 8)
			lantern(Vector3(post.x, DECK + 2.7, post.y), 0.2)
		var one: Vector2 = gate - side_way * 1.6
		var two: Vector2 = gate + side_way * 1.6
		bar(Vector3(one.x, DECK + 2.65, one.y), Vector3(two.x, DECK + 2.65, two.y), 0.12, wood)
		sign_text("WAY DOWN", Vector3(gate.x + out.x * 0.12, DECK + 2.35, gate.y + out.y * 0.12), yaw, 0.3, LANTERN)


## Where something dangerous lives the plants shine brighter, so that it can be seen at night.
func _camp_glow() -> void:
	for spec in [[44.0, -84.0, 9.0], [-60.0, -100.0, 9.5], [82.0, -36.0, 10.5], [36.0, 98.0, 9.0]]:
		zone("Glow%d" % int(spec[0]), Vector3(spec[0], 2, spec[1]), 110.0)
		for i in 5:
			var way: float = TAU * i / 5.0 + float(spec[0])
			var spot := Vector2(spec[0] + cos(way) * spec[2], spec[1] + sin(way) * spec[2])
			for j in 3:
				var bulb := on(spot.x + cos(j * 2.1) * 0.7, spot.y + sin(j * 2.1) * 0.7)
				tube(bulb - Vector3(0, 0.1, 0), 0.05, 0.5 + j * 0.3, moss, 0.7, false, 6)
				ball(bulb + Vector3(0, 0.55 + j * 0.3, 0), 0.2, paint(TEAL.lightened(0.3), 3.0))
			light(on(spot.x, spot.y, 2.2), TEAL.lightened(0.45), 2.6, 11.0)
