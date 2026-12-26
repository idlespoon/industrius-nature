extends "res://scenes/places/place.gd"

## Frosthollow: Hearthline, a station that lives inside a ring of heat; the Singing Field round a relay
## the ice has closed over; the Split, and the Glass Caverns below it, where something is frozen under
## the floor. Also a listening array, an ice lake, and a drill nobody will admit to owning.

const EMBER := Color(1.0, 0.5, 0.18)
const WARM := Color(1.0, 0.78, 0.5)
const CYAN := Color(0.35, 0.9, 1.0)
const GREEN := Color(0.4, 1.0, 0.7)
const TOWN := Vector2(0, -28)
const FIELD := Vector2(84, -72)
const SPLIT := Vector2(-84, -38)
const GLASS := Vector3(-20, -46, -20)
const LAKE := Vector3(97, -4.6, 24)
const ARRAY := Vector2(24, -112)
const DRILL := Vector2(-74, 66)
const SPRINGS := Vector2(64, 80)
const BORE := Vector3(-74, -46, 72)
const GOLD := Color(1.0, 0.74, 0.34)

var white: Material
var steel: Material
var dark: Material
var ice: Material
var snow: Material
static var _drift: ArrayMesh
var ember: Material
var glass: Material
var orange: Material
var under: Cavern
var bore: Cavern


func _build() -> void:
	white = weathered(Color(0.8, 0.84, 0.87), Color(0.66, 0.72, 0.77), 0.15, 0.5, 0.12)
	steel = paint(Color(0.24, 0.27, 0.31), 0.0, 0.5, 0.45)
	dark = paint(Color(0.07, 0.08, 0.1), 0.0, 0.4, 0.6)
	ice = weathered(Color(0.5, 0.74, 0.86), Color(0.78, 0.92, 0.98), 0.1, 0.08, 0.16)
	snow = paint(Color(0.9, 0.95, 1.0), 0.0, 0.0, 0.95)
	ember = paint(EMBER, 4.5)
	orange = paint(Color(0.85, 0.36, 0.1), 0.0, 0.1, 0.55)
	var clear_glass := StandardMaterial3D.new()
	clear_glass.albedo_color = Color(0.7, 0.92, 1.0, 0.16)
	clear_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear_glass.roughness = 0.05
	clear_glass.metallic_specular = 0.9
	clear_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass = clear_glass
	under = _dig()
	bore = _dig_bore()
	_town()
	_common_house()
	_laboratory()
	_greenhouse()
	_singing_field()
	_split()
	_caverns()
	_array()
	_lake()
	_drill()
	_under_the_drill()
	_aurora()
	_springs()
	_life()


## A drift or a cap of snow that does not block: a crest that the wind has pushed to one side, and a thin edge.
func drift(at: Vector3, size: Vector3, yaw := 0.0) -> void:
	job(func(data: Dictionary) -> void:
		_batch(data, "drift", _drift_mesh(snow), pose(at, yaw) * Transform3D(Basis.from_scale(size), Vector3.ZERO)))


static func _drift_mesh(material: Material) -> ArrayMesh:
	if _drift != null:
		return _drift
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := func(ring: int, step: int) -> Vector3:
		var r := ring / 9.0
		var a := TAU * (step % 32) / 32.0
		if ring == 10: # down into the ground, for places that slope
			r = 1.03
		var wide := 0.94 + 0.09 * sin(a * 2.0 + 1.0) + 0.05 * sin(a * 5.0)
		var tall := pow(maxf(1.0 - r * r, 0.0), 1.45) * (1.0 + 0.16 * r * sin(a * 3.0 + 0.6)) - 0.05 * r if ring < 10 else -0.8
		return Vector3(cos(a) * r * wide + 0.3 * (1.0 - r), tall, sin(a) * r * wide + 0.12 * (1.0 - r))
	for ring in 10:
		for step in 32:
			var p: Array = [at.call(ring, step), at.call(ring, step + 1), at.call(ring + 1, step + 1), at.call(ring + 1, step)]
			for k in ([0, 3, 2] if ring == 0 else [0, 3, 2, 0, 2, 1]):
				tool.set_smooth_group(0 if ring < 9 else 1)
				tool.add_vertex(p[k])
	tool.generate_normals()
	_drift = tool.commit()
	_drift.surface_set_material(0, material)
	return _drift


## A leaning slab of ice.
func slab(at: Vector3, size: Vector3, yaw: float, tilt: Vector3, blocks := true) -> void:
	if blocks:
		solid(at, size * Vector3(0.8, 1, 0.8), yaw, tilt)
	job(func(data: Dictionary) -> void:
		_shape(data, "tube0.55_5", ice, pose(at, yaw, 1.0, tilt) * Transform3D(Basis.from_scale(Vector3(size.x * 0.55, size.y, size.z * 0.55)), Vector3.ZERO)))


# --- Hearthline --------------------------------------------------------------------------------

func _town() -> void:
	zone("Town", Vector3(TOWN.x, 0, TOWN.y), 240.0)
	var wet := Color(0.2, 0.26, 0.31, 0.88)
	track([Vector2(0, 15), Vector2(0, 2), Vector2(0, -16)], 8.0, wet)
	track([Vector2(-48, 12), Vector2(0, 11), Vector2(48, 12)], 6.0, wet)
	track([Vector2(10, -28), Vector2(38, -30), Vector2(56, -40), Vector2(66, -52)], 6.0, wet)
	track([Vector2(-10, -28), Vector2(-40, -30), Vector2(-62, -34), Vector2(-78, -38)], 6.0, wet)
	track([Vector2(9, -42), Vector2(14, -60), Vector2(18, -84)], 5.0, wet)
	clear(TOWN.x, TOWN.y, 41)
	clear_way([Vector2(38, -30), Vector2(66, -52)], 13.0)
	clear_way([Vector2(-38, -30), Vector2(-80, -38)], 13.0)
	clear_way([Vector2(12, -56), Vector2(22, -100)], 11.0)
	# The line itself: heaters on posts all the way round. Inside it the ground is bare and wet.
	var round := []
	for i in 25:
		var way := TAU * i / 24.0
		round.append(TOWN + Vector2(cos(way), sin(way)) * 37.0)
	track(round, 4.5, Color(0.24, 0.24, 0.25, 0.8))
	var last := Vector3.INF
	for i in 25:
		var way := TAU * i / 24.0 + TAU / 48.0
		var spot := TOWN + Vector2(cos(way), sin(way)) * 37.0
		var foot := on(spot.x, spot.y)
		if last != Vector3.INF:
			cable(last + Vector3(0, 2.3, 0), foot + Vector3(0, 2.3, 0), 0.35, 0.05)
		last = foot
		if i == 24:
			break
		if absf(spot.x) < 5.5 and spot.y > 0.0:
			continue # the way in
		tube(foot - Vector3(0, 0.3, 0), 0.28, 0.9, steel, 0.8, true, 10)
		tube(foot, 0.09, 2.5, steel, 1.0, false, 8)
		tube(foot + Vector3(0, 1.5, 0), 0.24, 0.85, ember, 1.0, false, 10)
		tube(foot + Vector3(0, 2.35, 0), 0.42, 0.14, steel, 0.5, false, 10)
		if i % 2 == 0:
			light(foot + Vector3(0, 1.9, 0), EMBER, 1.5, 8.0)
		var out := TOWN + Vector2(cos(way + 0.12), sin(way + 0.12)) * 41.0
		if absf(out.x) > 11.0 or out.y < 0.0:
			drift(on(out.x, out.y, -0.2), Vector3(3.6, 0.9, 1.6), 90.0 - rad_to_deg(way))
	board("HEARTHLINE", -9.0, 5.5, 14.0, EMBER, 5.6)
	board("SINGING FIELD", 34.5, -24.0, -90.0, CYAN, 4.4)
	board("THE SPLIT", -34.5, -24.5, 90.0, CYAN, 4.0)
	_hearth()
	# Homes on legs, joined by covered ways.
	for spec in [["House_Long", -14.0, -8.0, 25.0], ["House_Single", -24.0, -12.0, 60.0], ["Base_Large", 15.0, -9.0, 200.0], ["House_Long", 27.0, -17.0, -80.0], ["House_Single", -28.0, -45.0, 120.0], ["Base_Large", -15.0, -52.0, 30.0], ["House_Cylinder", 26.0, -48.0, 0.0]]:
		var foot := on(spec[1], spec[2])
		var deep: Vector3 = {"House_Long": Vector3(4.0, 4.3, 7.8), "House_Single": Vector3(3.8, 4.0, 3.8), "Base_Large": Vector3(8.4, 5.0, 8.4), "House_Cylinder": Vector3(5.0, 4.3, 5.0)}[spec[0]]
		art(spec[0], pose(foot + Vector3(0, 0.1, 0), spec[3], 1.15), Color(0.96, 0.98, 1.0))
		solid(foot + Vector3(0, deep.y * 0.55, 0) + Basis(Vector3.UP, deg_to_rad(spec[3])) * Vector3(0, 0, -2.3 if spec[0] == "House_Long" else 0.0), deep * 1.1, spec[3])
		drift(foot + Vector3(0, deep.y * 1.1, 0) + Basis(Vector3.UP, deg_to_rad(spec[3])) * Vector3(0, 0, -2.3 if spec[0] == "House_Long" else 0.0), Vector3(deep.x * 0.36, 0.34, deep.z * 0.4), spec[3])
		light(foot + Basis(Vector3.UP, deg_to_rad(spec[3])) * Vector3(0, 2.4, deep.z * 0.5 + 1.6), WARM, 1.8, 8.0)
	# Hot pipes from the hearth to every house, with lagging that has seen better days.
	for spec in [[-14.0, -12.0], [15.0, -13.0], [-21.0, -45.0], [23.0, -45.0]]:
		var from := Vector3(0, 0.45, -28) + (Vector3(spec[0], 0.45, spec[1]) - Vector3(0, 0.45, -28)).normalized() * 6.4
		bar(from, Vector3(spec[0], 0.45, spec[1]), 0.42, white)
		for i in 5:
			var at := from.lerp(Vector3(spec[0], 0.45, spec[1]), (i + 0.5) / 5.0)
			block(at - Vector3(0, 0.2, 0), Vector3(0.7, 0.5, 0.7), steel, 45, false)
			block(at + Vector3(0, 0.02, 0), Vector3(0.62, 0.54, 0.62), orange if i % 2 else steel, rad_to_deg(atan2(spec[0], spec[1] + 28.0)), false)
	for spot in [["Prop_Crate_Large", 8.5, 4.0, 10.0], ["Prop_Crate", 11.6, 4.4, 30.0], ["Prop_Barrel1", -9.0, 4.5, 0.0], ["Prop_Barrel1", -9.8, 5.0, 40.0], ["Prop_Crate_Tarp_Large", -31.8, -36.0, 80.0], ["Prop_Crate_Tarp", 31.0, -36.5, 20.0],
			["Prop_Crate", 8.0, -50.5, 70.0], ["Prop_Barrel2_Closed", 6.6, -50.2, 0.0]]:
		stand(spot[0], spot[1], spot[2], spot[3])
	stand("Rover_1", 36, 2, 120, 1.0, Color(1.0, 0.72, 0.5))
	stand("Rover_Round", 46, 4, 200, 0.9)
	# Snow in the air everywhere, except that it turns to drizzle by the fire.
	motes(Vector3(0, 6, -28), Vector3(110, 13, 100), 420, Color(0.95, 0.98, 1.0, 0.85), 0.07, -1.1, 0.5, 1.2, 9.0)
	anchor("giver", Vector3(-6.4, 0.02, -17.6), 45)
	anchor("board", Vector3(6.4, 0, -10.0), 60)
	person("Halvard Lund", "M_Worker", Vector3(4.4, 0.25, -20.6), 150, "Hearth keeper", {"lines": [
		"Stand here a minute. Everybody does. Nobody admits it.",
		"Two kilometres of hole, and the planet pushes heat up it for nothing. Twenty-four posts on the line. If four go out, we pack.",
		"In nineteen years I have let it go out once. Eleven minutes. I still hear about it."]}, "Interact")
	person("Tove Arnesen", "F_SciFi", on(33.0, -27.0), -90, "Tuner", {"lines": [
		"The field is that way. Wear something over your ears if you have opinions about music.",
		"Each crystal has one note. Strike all five while the first still rings and the ice in the middle answers. It has never let me finish."]}, "Idle_Neutral")


## The well of heat that the station is named for.
func _hearth() -> void:
	zone("Hearth", Vector3(0, 6, -28), 300.0)
	var middle := Vector3(0, 0, -28)
	tube(middle - Vector3(0, 0.5, 0), 6.0, 0.72, steel, 1.0, true, 24)
	tube(middle + Vector3(0, 0.2, 0), 4.6, 0.5, dark, 0.94, true, 24)
	ring(middle + Vector3(0, 0.26, 0), 5.9, 0.12, ember)
	tube(middle + Vector3(0, 0.7, 0), 2.0, 9.0, paint(Color(1.0, 0.42, 0.1), 2.6), 0.8, true, 20)
	for i in 8:
		var way := TAU * i / 8.0
		var out := Vector3(cos(way), 0, sin(way))
		bar(middle + out * 3.6 + Vector3(0, 0.6, 0), middle + out * 2.2 + Vector3(0, 11.0, 0), 0.3, steel)
		bar(middle + out * 3.6 + Vector3(0, 0.6, 0), middle + out * 5.2 + Vector3(0, 0.3, 0), 0.4, orange)
	solid_round(middle, 3.6, 5.0)
	for y in [2.2, 4.6, 7.0, 9.4]:
		ring(middle + Vector3(0, y, 0), 3.5 - y * 0.11, 0.26, steel)
	tube(middle + Vector3(0, 9.6, 0), 2.7, 2.2, white, 0.7, false)
	tube(middle + Vector3(0, 11.8, 0), 1.1, 3.0, steel, 0.8, false)
	light(middle + Vector3(0, 3.2, 5.0), EMBER, 3.6, 17.0)
	light(middle + Vector3(0, 3.2, -5.0), EMBER, 3.0, 15.0)
	light(middle + Vector3(0, 9.0, 0), EMBER, 3.0, 24.0)
	motes(middle + Vector3(0, 17.0, 0), Vector3(2, 3, 2), 70, Color(0.8, 0.88, 0.92, 0.16), 5.0, 2.4, 0.5, 0.0, 6.0)
	motes(middle + Vector3(0, 3, 0), Vector3(9, 5, 9), 50, Color(1.0, 0.6, 0.25, 0.9), 0.05, 0.9, 0.5, 3.5, 3.5)
	hum("spaceEngineLow_000", middle + Vector3(0, 2, 0), -6.0, 40.0, 0.55)
	# Benches, worn smooth.
	for i in 6:
		var way := TAU * (i + 0.5) / 6.0
		if i in [1, 4]:
			continue
		var at := middle + Vector3(cos(way), 0, sin(way)) * 8.4
		block(at + Vector3(0, 0.42, 0), Vector3(2.8, 0.14, 0.7), paint(Color(0.32, 0.2, 0.13)), 90.0 - rad_to_deg(way))
		block(at + Vector3(0, 0.2, 0), Vector3(2.2, 0.4, 0.4), steel, 90.0 - rad_to_deg(way), false)


func _common_house() -> void:
	var from := Vector3(-29, 0.14, -36)
	var plain := ["WallAstra_Straight_Flat", "TopPlastic_Straight"]
	var rib := ["WallAstra_Straight", "TopAstra_Straight"]
	var window := ["WallAstra_Straight_Flat_Window", "TopAstra_Straight"]
	var shell := ["WallAstra_Straight_Flat", "TopPlastic_Straight"]
	hall(from, Vector2i(4, 3), ["Platform_Simple2", "Platform_Simple"], "Platform_Simple2", {
		"N": [plain, rib, rib, plain], "S": [plain, window, window, plain], "W": [rib, plain, rib], "E": [plain, "door", plain]}, {
		"N": [shell, shell, shell, shell], "S": [shell, window, window, shell], "W": [shell, shell, shell], "E": [shell, "door", shell]},
		Color.WHITE, Color(0.95, 0.98, 1.0), Color(0.2, 0.23, 0.27), EMBER)
	sign_text("COMMON HOUSE", Vector3(-11.85, 4.75, -30), 90, 0.62, WARM)
	drift(from + Vector3(8, 5.75, 6), Vector3(8.0, 0.6, 6.0))
	zone("Common", from + Vector3(8, 2, 6), 60.0)
	var wood := paint(Color(0.42, 0.26, 0.16), 0.0, 0.0, 0.75)
	# One long table, because there is only one meal.
	block(from + Vector3(7.6, 0.9, 6.0), Vector3(8.0, 0.12, 1.5), wood)
	for x in [4.2, 11.0]:
		block(from + Vector3(x, 0.45, 6.0), Vector3(0.2, 0.9, 1.2), steel)
	for i in 5:
		for side in [-1.0, 1.0]:
			prop("Prop_Chair", from + Vector3(4.4 + i * 1.6, 0, 6.0 + side * 1.55), 0 if side > 0 else 180)
		art("Prop_Mug", pose(from + Vector3(4.6 + i * 1.6, 0.97, 6.4), i * 70.0))
	# The stove wall.
	block(from + Vector3(1.0, 1.3, 6.0), Vector3(1.2, 2.6, 3.0), weathered(Color(0.35, 0.33, 0.34), Color(0.26, 0.24, 0.25)))
	block(from + Vector3(1.64, 0.9, 6.0), Vector3(0.08, 0.8, 1.7), ember, 0, false)
	tube(from + Vector3(0.9, 2.6, 6.0), 0.3, 2.4, steel, 1.0, false)
	light(from + Vector3(2.6, 1.3, 6.0), EMBER, 3.0, 9.0)
	for x in [2.35, 4.4]:
		prop("Prop_Shelves_WideTall", from + Vector3(x, 0, 0.62))
		for i in 5:
			art(["Pickup_Jar", "Prop_Barrel2_Closed"][i % 2], pose(from + Vector3(x - 0.75 + i * 0.37, [1.15, 0.95][i % 2] + (0.72 if i > 2 else 0.0), 0.6), i * 50.0, [0.32, 0.5][i % 2]))
	prop("Prop_Desk_L", from + Vector3(4.2, 0, 2.2), 180)
	# Bunks behind the door.
	for x in [9.4, 12.6]:
		for y in [0.45, 1.75]:
			block(from + Vector3(x, y, 1.1), Vector3(2.4, 0.14, 1.1), steel, 0, y < 1.0)
			block(from + Vector3(x, y + 0.14, 1.1), Vector3(2.2, 0.16, 1.0), paint([Color(0.6, 0.25, 0.15), Color(0.18, 0.35, 0.45)][int(x) % 2]), 0, false)
		for side in [-1.15, 1.15]:
			bar(from + Vector3(x + side, 0, 1.6), from + Vector3(x + side, 2.5, 1.6), 0.08, steel)
	art("Plant_3", pose(from + Vector3(14.9, 0, 10.8), 30, 0.7))
	art("Prop_HologramHexagonPlanet", pose(from + Vector3(7.6, 2.6, 6.0), 0, 0.5))
	for x in [4.5, 11.0]:
		art("Prop_Light_Wide", pose(from + Vector3(x, 4.95, 6)))
		light(from + Vector3(x, 3.9, 6), WARM, 2.0, 9.0)
	for i in 9:
		ball(from + Vector3(0.9 + i * 1.8, 4.2 - 0.25 * (i % 2), 11.4), 0.08, paint([WARM, CYAN, EMBER][i % 3], 4.0))
	anchor("terminal_1", from + Vector3(14.4, 0, 7.6), 180)
	person("Bea Quist", "F_Casual", from + Vector3(6.4, 0, 2.4), 180, "Cook", {"lines": [
		"Boots off. Off! The floor is the only warm thing in this valley that is not trying to kill somebody.",
		"There is soup. There is always soup. On birthdays there is cake, and the cake is made of soup things.",
		"We had a hut on the south ridge once, before the line was lit. If you find it, there may be a candle still in the drawer."]}, "Idle_Neutral")


func _laboratory() -> void:
	var from := Vector3(13, 0.14, -37)
	var padded := ["WallPadded_Straight", "TopPadded_Flat_Straight"]
	var rib := ["WallAstra_Straight", "TopAstra_Straight"]
	var window := ["WallAstra_Straight_Flat_Window", "TopAstra_Straight"]
	var shell := ["WallAstra_Straight_Flat", "TopPlastic_Straight"]
	zone("LaboratoryHall", from + Vector3(6, 2, 6), 230.0) # the building itself, seen from afar; what stands inside comes later
	hall(from, Vector2i(3, 3), ["Platform_CenterPlate", "Platform_Simple"], "Platform_Simple2", {
		"N": [rib, padded, rib], "S": [padded, window, padded], "W": [padded, "door", padded], "E": [rib, padded, rib]}, {
		"N": [shell, shell, shell], "S": [shell, window, shell], "W": [shell, "door", shell], "E": [shell, shell, shell]},
		Color.WHITE, Color(0.95, 0.98, 1.0), Color(0.2, 0.23, 0.27), CYAN)
	sign_text("ICE LABORATORY", Vector3(11.85, 4.75, -31), -90, 0.6, CYAN)
	drift(from + Vector3(6, 5.75, 6), Vector3(6.2, 0.6, 6.0))
	zone("Laboratory", from + Vector3(6, 2, 6), 60.0)
	# Cores drilled out of the shelf, standing in a rack, oldest last.
	for i in 6:
		var at := from + Vector3(2.0 + i * 1.6, 0, 11.0)
		tube(at, 0.42, 0.3, steel, 0.9, true, 12)
		tube(at + Vector3(0, 0.3, 0), 0.26, 2.7, paint(Color(0.55, 0.85, 1.0).lerp(Color(0.35, 0.25, 0.9), i / 5.0), 0.5 + i * 0.12, 0.0, 0.1), 1.0, true, 12)
		tube(at + Vector3(0, 3.0, 0), 0.42, 0.2, steel, 0.9, false, 12)
	light(from + Vector3(6, 2.0, 9.8), CYAN, 2.0, 7.0)
	prop("Prop_Desk_Large", from + Vector3(6.0, 0, 5.6), 90)
	art("Prop_HologramMap2", pose(from + Vector3(6.0, 1.05, 5.6), 90, 0.75))
	for z in [2.2, 5.2]:
		prop("Prop_Desk_Medium", from + Vector3(11.0, 0, z), -90)
		art("Prop_Screen", pose(from + Vector3(11.1, 0.93, z), -90))
	prop("Prop_Shelves_WideTall", from + Vector3(3.65, 0, 0.62))
	prop("Prop_Shelves_WideTall", from + Vector3(5.7, 0, 0.62))
	for i in 6:
		art("Prop_HealthPack_Tube", pose(from + Vector3(3.0 + i * 0.65 + (0.1 if i > 2 else 0.0), 1.05 + (i % 2) * 0.7, 0.6), 0, 1.3), CYAN)
	crystals(from + Vector3(9.6, 0.0, 1.4), 4, 1.2, CYAN, 1.2, 12)
	for spot in [Vector3(3, 0, 6), Vector3(9, 0, 6)]:
		art("Prop_Light_Wide", pose(from + spot + Vector3(0, 4.95, 0), 90))
		light(from + spot + Vector3(0, 3.9, 0), Color(0.85, 0.95, 1.0), 2.0, 9.0)
	anchor("vendor", from + Vector3(8.6, 0, 6.6), 90)
	anchor("terminal_2", from + Vector3(8.8, 0, 9.0), 180)


## A glass tunnel full of things that should not grow here.
func _greenhouse() -> void:
	zone("Greenhouse", Vector3(0, 2, -57), 130.0)
	var frame := Transform3D(Basis.IDENTITY, Vector3(0, 0.1, -57))
	block(Vector3(0, -0.1, -57), Vector3(19, 0.4, 9.0), steel)
	skin(frame, [[-9.0, 4.2, 4.3, 0.2], [-6.0, 4.2, 4.3, 0.2], [-3.0, 4.2, 4.3, 0.2], [0.0, 4.2, 4.3, 0.2], [3.0, 4.2, 4.3, 0.2], [6.0, 4.2, 4.3, 0.2], [9.0, 4.2, 4.3, 0.2]], 0, 180, 9, glass)
	for i in 7:
		arc(frame * Transform3D(Basis.IDENTITY, Vector3(-9.0 + i * 3.0, 0.2, 0)), 4.25, 4.35, 0, 180, 0.16, white, 1.0, 12)
	for side in [-1.0, 1.0]:
		block(Vector3(0, 0.5, -57 + side * 2.9), Vector3(17, 0.9, 1.7), white)
		block(Vector3(0, 0.98, -57 + side * 2.9), Vector3(16.6, 0.1, 1.4), paint(Color(0.16, 0.1, 0.07)), 0, false)
		for i in 9:
			art(["Plant_3", "Bush_3", "Plant_1", "Grass_2", "Plant_2"][(i + int(side + 1.0)) % 5], pose(Vector3(-7.6 + i * 1.9, 1.0, -57 + side * 2.9), i * 65.0, 0.42 + 0.1 * (i % 3)))
		for x in [-6.0, 0.0, 6.0]:
			block(Vector3(x, 2.9, -57 + side * 2.4), Vector3(3.2, 0.08, 0.14), paint(Color(1.0, 0.35, 0.8), 4.0), 0, false)
	for x in [-6.0, 0.0, 6.0]:
		light(Vector3(x, 2.4, -57), Color(1.0, 0.45, 0.85), 2.0, 8.0)
	motes(Vector3(0, 1.8, -57), Vector3(16, 2, 6), 24, Color(1.0, 0.8, 0.95, 0.3), 0.06, 0.05, 0.1, 1.0, 8.0)
	sign_text("CLOSE THE DOOR. THERE IS NO DOOR.", Vector3(9.3, 3.3, -57), 90, 0.24, WARM)


# --- the Singing Field -------------------------------------------------------------------------

func _singing_field() -> void:
	zone("Field", Vector3(FIELD.x, 6, FIELD.y), 330.0)
	var spots := [Vector2(74, -56), Vector2(98, -48), Vector2(108, -76), Vector2(82, -96), Vector2(60, -80)]
	var loop := []
	for i in spots.size():
		var here: Vector2 = spots[i]
		loop.append(here)
		var out: Vector2 = (here - FIELD).normalized()
		# Tall ones stand behind each singer, so it can be seen from the last.
		for j in 5:
			var way: float = out.angle() + (j - 2) * 0.62
			if i == 0: # three paths meet here: from town, to the second crystal and back from the last
				way = deg_to_rad([72.0, 92.0, 112.0, 189.0, 204.0][j])
			var spot := here + Vector2.from_angle(way) * (4.6 + (j % 2) * 1.2)
			crystals(on(spot.x, spot.y), 5, [5.0, 3.6, 7.6, 3.4, 4.8][j], [CYAN, Color(0.55, 0.75, 1.0)][j % 2], 0.75, i * 9 + j, j == 2)
		ring(on(here.x, here.y, 0.06), 2.1, 0.08, paint(CYAN, 2.5))
		anchor("fro_cry_%d" % (i + 1), on(here.x, here.y), rad_to_deg(-out.angle()) + 90.0)
		clear(here.x, here.y, 9)
		hum("forceField_%03d" % (i % 5), on(here.x, here.y, 1.0), -12.0, 24.0, 0.5 + i * 0.12)
	loop.append(spots[0])
	track(loop, 5.0, Color(0.36, 0.56, 0.66, 0.75))
	for i in 5:
		clear_way([loop[i], loop[i + 1]], 7.0)
	# The relay the ice closed over. Its ring came down and froze where it fell.
	var middle := on(FIELD.x, FIELD.y)
	var top := terrace(FIELD.x, FIELD.y, 8.0, ice, 0.15)
	middle.y = top
	var way_in := on(FIELD.x, FIELD.y + 15.0)
	ramp(Vector3(FIELD.x, top, FIELD.y + 7.7), 0, 5.0, 8.0, maxf(top - way_in.y, 0.4) + 0.3, ice)
	for spec in [[-3.6, -3.4, 20.0, Vector3(-14, 0, 9), 10.0], [3.8, -3.2, 80.0, Vector3(-10, 0, -12), 12.5], [-4.6, 1.8, 140.0, Vector3(8, 0, 14), 7.5], [4.8, 1.6, 200.0, Vector3(6, 0, -10), 8.5], [0.4, -5.2, 260.0, Vector3(-12, 0, 0), 15.0]]:
		slab(middle + Vector3(spec[0], spec[4] * 0.42, spec[1]), Vector3(3.0, spec[4], 3.0), spec[2], spec[3])
	var stone := paint(Color(0.12, 0.13, 0.16), 0.0, 0.35, 0.45)
	arc(Transform3D(Basis.from_euler(Vector3(0, 0.5, 0.25)), middle + Vector3(-1, 3.0, -2.0)), 9.0, 9.0, 15, 190, 1.0, stone, 1.0, 14)
	arc(Transform3D(Basis.from_euler(Vector3(0, 0.5, 0.25)), middle + Vector3(-1, 3.0, -2.0)), 8.45, 8.45, 20, 150, 0.14, paint(CYAN, 3.0), 1.0, 14)
	light(middle + Vector3(0, 2.6, 0), CYAN, 4.0, 16.0)
	motes(middle + Vector3(0, 5, 0), Vector3(44, 11, 44), 160, Color(0.6, 1.0, 0.95, 0.8), 0.08, 0.2, 0.3, 2.4, 9.0)
	anchor("fro_shard", middle + Vector3(0, 0, 0.4), 180)
	anchor("landmark_1", on(FIELD.x + 0.5, FIELD.y + 17.5), 0)
	anchor("fro_log", on(64, -44), 60)
	clear(FIELD.x, FIELD.y, 17)
	clear(64, -44, 7)
	# A listener's hut by the way in.
	stand("House_Open", 58, -44.5, 70, 1.0)
	light(on(59.5, -44, 2.2), WARM, 1.6, 6.0)
	camp("FieldPack", on(47, -70, 0.4), ["gnasher", "gnasher", "gnasher:elite", "drifter_moth"], 8, 8.0)


# --- the Split and the Glass Caverns -----------------------------------------------------------

func _split() -> void:
	zone("Split", Vector3(SPLIT.x, 5, SPLIT.y), 240.0)
	var mouth := on(-78, SPLIT.y)
	# Two walls of ice lean on each other. The dark between them goes down.
	for spec in [[-83.0, -44.0, 10.0, Vector3(10, 0, -10), 13.0, 5.4], [-83.5, -32.0, 60.0, Vector3(-12, 0, -8), 14.0, 5.6], [-88.0, -47.0, 130.0, Vector3(6, 0, -14), 17.0, 6.0], [-89.0, -29.0, 190.0, Vector3(-8, 0, -12), 16.0, 6.0],
			[-78.0, -47.5, 240.0, Vector3(16, 0, 4), 7.5, 3.6], [-77.5, -28.6, 280.0, Vector3(-16, 0, 4), 8.0, 3.8], [-90.0, -38.0, 20.0, Vector3(0, 0, -10), 19.0, 7.0]]:
		slab(on(spec[0], spec[1], spec[4] * 0.34), Vector3(spec[5], spec[4], spec[5]), spec[2], spec[3])
	var gate := on(-83.4, SPLIT.y)
	block(gate + Vector3(-1.2, 2.4, 0), Vector3(1.6, 7.0, 7.4), paint(Color(0.01, 0.025, 0.04), 0.0, 0.0, 1.0))
	block(gate + Vector3(-0.2, 5.4, 0), Vector3(3.4, 1.8, 9.0), ice, 4)
	light(gate + Vector3(2.4, 2.4, 0), CYAN, 3.6, 13.0)
	light(gate + Vector3(1.0, 5.0, 0), GREEN, 1.6, 9.0)
	for i in 9:
		var x := -4.0 + i * 1.0
		tube(gate + Vector3(0.9, 4.6 - 0.9 - 0.5 * sin(i * 2.6), x * 0.9), 0.02, 0.9 + 0.5 * sin(i * 2.6), ice, 8.0, false, 6)
	passage("TheSplit", gate + Vector3(0.2, 1.4, 0), "Climb down into the Split", under.on(1.2, 11.4, 0.2), 0.0, Vector3(1.4, 3.0, 5.0))
	motes(gate + Vector3(2.5, 2.0, 0), Vector3(4, 3, 7), 40, Color(0.7, 0.95, 1.0, 0.35), 0.8, 0.3, 0.3, 0.6, 5.0)
	hum("spaceEngineLow_003", gate, -10.0, 34.0, 0.6)
	for z in [-3.4, 3.4]:
		lamp(-73.5, SPLIT.y + z, WARM, 3.0)
	clear(-85, SPLIT.y, 17)
	anchor("landmark_2", on(-74.5, -34.0), 90)
	person("Ketil Brandt", "M_Casual_Hoodie", on(-71.5, -42.0), -80, "Guide, retired", {"lines": [
		"It opened in one night. The same night the voices went, forty years back. I was nine. The whole shelf rang like a plate.",
		"Down there the walls are so clear you forget they are walls. Go slowly. Touch things before you trust them.",
		"And do not stand on the lake too long. I am not saying it moves. I am saying I stopped going."]}, "Idle")
	# Somebody waited out a storm here, a long time ago.
	zone("Shelter", Vector3(-108, 6, -60), 120.0)
	var hut := on(-108, -61)
	prop("House_OpenBack", hut - Vector3(0, 1.0, 0), 60, 1.0, Color(0.8, 0.86, 0.9))
	drift(hut + Vector3(-1.5, 0.2, 0.5), Vector3(4.6, 2.2, 3.8), 20)
	light(hut + Vector3(1.8, 1.4, 1.2), WARM, 1.2, 6.0)
	anchor("secret_1", on(-104.0, -58.6), -60)
	cache("StormLocker", on(-105.4, -64.6), 30, "Open the storm locker", [["ration_pack", 5], ["repair_kit", 1], ["copper_wire", 10], ["fastener", 12]])
	clear(-107, -61, 8)


func _dig() -> Cavern:
	var cave := Cavern.new(GLASS, 77)
	cave.rough = 0.35
	cave.domes = [[Vector2(0, 8), 8.0, 7.0], [Vector2(2, -20), 20.0, 15.0], [Vector2(36, -8), 11.0, 9.0], [Vector2(-32, -26), 9.0, 8.0], [Vector2(-22, 14), 6.5, 5.0]]
	cave.tunnels = [[Vector2(0, 8), Vector2(2, -20), 2.8, 5.0], [Vector2(2, -20), Vector2(36, -8), 2.6, 4.6], [Vector2(2, -20), Vector2(-32, -26), 2.4, 4.4], [Vector2(-32, -26), Vector2(-30, -4), 1.6, 3.0], [Vector2(-30, -4), Vector2(-22, 14), 1.6, 3.0]]
	cave.pools = [[Vector2(2, -21), 15.0, 7.0]]
	return cave


func _caverns() -> void:
	zone("Glass", GLASS + Vector3(0, 2, -8), 95.0)
	var cave := under
	cavern(cave, {"rock": Color(0.36, 0.62, 0.78), "dark": Color(0.08, 0.2, 0.36), "dust": Color(0.72, 0.88, 0.95), "vein_color": CYAN, "vein": 1.1, "rough": 0.16}, Color(0.4, 0.68, 0.85), 0.9)
	# The way back up.
	var land := cave.on(1.2, 14.4)
	block(land + Vector3(0, 1.8, 1.2), Vector3(4.6, 4.4, 1.2), paint(Color(0.55, 0.85, 0.95), 0.6), 0, true)
	for i in 8:
		block(land + Vector3(0, 0.2 + i * 0.45, 0.55 + 0.02 * i), Vector3(1.8, 0.12, 0.3), steel, 0, false)
	light(land + Vector3(0, 3.0, -1.4), Color(0.8, 1.0, 0.95), 2.6, 10.0)
	passage("SplitUp", land + Vector3(0, 1.4, 0.3), "Climb back to the surface", on(-77.0, SPLIT.y, 0.3), -90.0, Vector3(2.4, 2.8, 1.2))
	# The lake. The ice is as clear as a window, and it is a window onto something.
	var level := GLASS + Vector3(2, -0.75, -21)
	var clear_ice := StandardMaterial3D.new()
	clear_ice.albedo_color = Color(0.45, 0.8, 0.95, 0.3)
	clear_ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear_ice.roughness = 0.03
	clear_ice.metallic_specular = 1.0
	tube(level - Vector3(0, 0.3, 0), 14.5, 0.3, clear_ice, 1.0, true, 40)
	var hide := weathered(Color(0.1, 0.13, 0.2), Color(0.16, 0.22, 0.3), 0.2, 0.35, 0.4)
	var frame := Transform3D(Basis.from_euler(Vector3(0, 0.5, 0)), level + Vector3(0, -3.6, 0))
	skin(frame, [[-9.0, 0.2, 0.3, -0.6], [-6.5, 0.7, 1.0, -0.4], [-3.5, 1.3, 1.9, -0.1], [0.0, 1.7, 2.6, 0.0], [3.5, 1.6, 2.4, 0.1], [6.0, 1.2, 1.7, 0.1], [7.8, 0.5, 0.9, 0.0]], 0, 360, 16, hide, 0.0, 8, Callable(), false)
	for side in [-1.0, 1.0]:
		for i in 3:
			arc(frame * Transform3D(Basis.from_euler(Vector3(0, side * 0.5 * (i - 1), 0)), Vector3(3.0 - i * 3.0, 0.3, side * 1.8)) * Transform3D(Basis.from_scale(Vector3(1, 1, side)), Vector3.ZERO), 1.4, 5.0, 60, -20, 0.5, hide, 0.2, 8)
		for i in 5:
			ball(frame * Vector3(4.4 - i * 2.3, 0.9 - absf(i - 1.5) * 0.2, side * 1.6), 0.14, paint(GREEN, 4.0))
	job(func(data: Dictionary) -> void:
		var heart := OmniLight3D.new()
		heart.position = level + Vector3(0, -1.6, 0)
		heart.light_color = GREEN
		heart.omni_range = 13.0
		data.node.add_child(heart)
		var beat := heart.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		beat.tween_property(heart, "light_energy", 4.5, 2.6)
		beat.tween_property(heart, "light_energy", 0.6, 3.4)
		beat.tween_interval(1.2))
	hum("spaceEngineLow_004", level, -6.0, 40.0, 0.35)
	anchor("landmark_3", cave.on(1.5, -4.6), 0)
	# Icicles as thick as trees, and crystals round the shore.
	for i in 11:
		var way := TAU * i / 11.0 + 0.25
		var spot := Vector2(2, -20) + Vector2(cos(way), sin(way)) * 16.8
		if spot.distance_to(Vector2(0, -3)) < 4.0 or spot.distance_to(Vector2(18.5, -14)) < 4.5 or spot.distance_to(Vector2(-14.5, -23)) < 4.5:
			continue
		crystals(cave.on(spot.x, spot.y), 6, 2.0 + (i % 4) * 1.0, [CYAN, Color(0.6, 0.8, 1.0), Color(0.5, 0.6, 1.0)][i % 3], 1.0, i + 60, i % 2 == 0)
	for i in 16:
		var way := i * 2.4
		var spot := Vector2(2, -20) + Vector2(cos(way), sin(way)) * (4.0 + i * 0.8)
		var tall := 1.6 + fmod(i * 1.7, 3.6)
		tube(Vector3(GLASS.x + spot.x, cave.roof(spot.x, spot.y) - tall + 0.7, GLASS.z + spot.y), 0.03, tall, ice, 12.0 + (i % 3) * 5.0, false, 7)
	light(GLASS + Vector3(2, 8, -20), Color(0.6, 0.9, 1.0), 3.0, 24.0)
	# East: a gallery where the ice grows in plates. Good digging.
	for spec in [[42.0, -13.0, 30.0], [43.5, -6.0, 90.0], [37.0, 0.5, 140.0], [30.0, -14.5, 200.0]]:
		slab(cave.on(spec[0], spec[1], 1.6), Vector3(2.2, 5.0, 2.2), spec[2], Vector3(12, 0, 8))
	for spot in [[40.0, -10.0], [33.0, -2.0], [38.5, -3.0], [34.5, -14.5]]:
		resource("iron_deposit", cave.on(spot[0], spot[1], -0.05), spot[0] * 37.0)
	light(cave.on(36, -8, 3.4), Color(0.5, 0.7, 1.0), 3.0, 14.0)
	camp("GlassNest", cave.on(35, -7, 0.3), ["gnasher", "drifter_moth", "drifter_moth"], 8, 5.0)
	# West: the engineer's last camp, then a squeeze, then the quietest room on the planet.
	for spot in [["Prop_Crate_Tarp", -35.0, -31.0, 20.0], ["Prop_Barrel1", -30.0, -32.5, 0.0], ["Prop_Desk_Small", -36.5, -25.0, 80.0]]:
		prop(spot[0], cave.on(spot[1], spot[2]), spot[3])
	art("Prop_Screen", pose(cave.on(-36.5, -25.0, 0.95), 80))
	light(cave.on(-33, -28, 2.4), WARM, 2.2, 9.0)
	sign_text("IT ASKED WHAT COLD FEELS LIKE. COME AND SEE, I SAID.", cave.on(-32, -33.0, 2.2), 0, 0.2, Color(0.9, 0.97, 1.0), false)
	resource("iron_deposit", cave.on(-27.5, -31.0, -0.05), 40)
	for i in 8:
		var way := TAU * i / 8.0
		if absf(angle_difference(way, (Vector2(-30, -4) - Vector2(-22, 14)).angle())) < 0.55:
			continue
		var spot := Vector2(-22, 14) + Vector2(cos(way), sin(way)) * 4.7
		crystals(cave.on(spot.x, spot.y), 5, 1.4 + (i % 3) * 0.7, Color(0.75, 0.55, 1.0) if i % 2 else GREEN, 1.4, 90 + i, i % 2 == 0)
	ring(cave.on(-22, 14, 2.0), 1.0, 0.08, paint(GREEN, 3.0), Vector3(90, 0, 0))
	motes(cave.on(-22, 14, 1.8), Vector3(8, 3, 8), 50, Color(0.7, 1.0, 0.9, 0.9), 0.06, 0.15, 0.2, 2.5, 6.0)
	hum("forceField_001", cave.on(-22, 14, 1.0), -10.0, 18.0, 0.7)
	cache("QuietBox", cave.on(-20.4, 15.8), 215, "Open the box in the quiet room", [["circuit_board", 5], ["steel_component", 5], ["copper_coil", 3], ["repair_kit", 2]])
	anchor("vault", cave.on(-23.4, 12.4), -30)
	motes(GLASS + Vector3(2, 5, -14), Vector3(60, 9, 50), 130, Color(0.75, 0.95, 1.0, 0.7), 0.05, -0.12, 0.12, 1.6, 10.0)


# --- further out -------------------------------------------------------------------------------

## Twelve dishes in a frozen hollow, still pointed at a voice that stopped.
func _array() -> void:
	zone("Array", Vector3(ARRAY.x, -6, ARRAY.y), 250.0)
	for spec in [[6.0, -106.0], [16.0, -104.0], [35.0, -99.0], [44.0, -108.0], [17.0, -121.0], [42.0, -121.0]]:
		var foot := on(spec[0], spec[1])
		tube(foot - Vector3(0, 0.8, 0), 1.3, 1.4, steel, 0.8, true, 12)
		art("kenney/satelliteDish_large", pose(foot + Vector3(0, 0.4, 0), 25, 4.2), Color(0.86, 0.92, 0.96))
		solid_round(foot, 1.2, 4.0)
		drift(foot + Vector3(1.0, 0, 0.8), Vector3(2.6, 0.8, 2.2))
		clear(spec[0], spec[1], 6)
	var hub := on(28, -112)
	tube(hub - Vector3(0, 0.5, 0), 2.6, 0.9, steel, 0.95, true, 16)
	tube(hub, 0.5, 12.0, white, 0.6)
	for y in [4.0, 7.0, 10.0]:
		ring(hub + Vector3(0, y, 0), 1.2 - y * 0.06, 0.12, paint(CYAN, 2.5))
	ball(hub + Vector3(0, 12.4, 0), 0.3, paint(GREEN, 6.0))
	light(hub + Vector3(0, 3.4, 1.6), CYAN, 2.6, 13.0)
	prop("Prop_Computer", hub + Vector3(0.4, 0.4, 1.6), 180)
	for spec in [[16.0, -104.0], [35.0, -99.0], [17.0, -121.0], [42.0, -121.0]]:
		cable(hub + Vector3(0, 3.5, 0), on(spec[0], spec[1], 2.0), 1.6, 0.06)
	hum("computerNoise_002", hub + Vector3(0, 1, 0), -14.0, 18.0, 0.6)
	anchor("secret_3", on(31.6, -113.5), -60)
	cache("ArrayLocker", on(24.4, -115.4), 40, "Open the technician's locker", [["circuit_board", 4], ["copper_wire", 16], ["copper_coil", 2]])
	clear(28, -112, 8)


func _lake() -> void:
	zone("Lake", LAKE, 200.0)
	tube(LAKE - Vector3(0, 1.0, 0), 19.0, 1.0, paint(Color(0.42, 0.68, 0.8), 0.05, 0.1, 0.06), 1.0, true, 40)
	var hole := LAKE + Vector3(-1.5, 0, 3.0)
	tube(hole, 0.75, 0.03, paint(Color(0.01, 0.05, 0.09), 0.0, 0.0, 0.05), 1.0, false)
	ring(hole + Vector3(0, 0.03, 0), 0.8, 0.12, snow)
	prop("House_Open", LAKE + Vector3(-4.6, -0.2, -1.0), 40, 0.9)
	light(LAKE + Vector3(-3.0, 1.8, 1.0), WARM, 2.2, 9.0)
	bar(hole + Vector3(-0.9, 0, 0), hole + Vector3(0, 1.0, 0), 0.05, dark)
	bar(hole + Vector3(0, 1.0, 0), hole, 0.02, snow)
	prop("Prop_Crate", LAKE + Vector3(-1.0, 0, -2.6), 30, 0.7)
	person("Sunniva Dahl", "F_Adventurer", hole + Vector3(0.6, 0.02, 1.7), 0, "Fisher", {"lines": [
		"Sh. They can hear you through the ice. They can hear you through your boots.",
		"I have never caught one. I have been offered things, though. Pull up a line some mornings and there is a pebble tied on. Neatly.",
		"A supply drop came down on the east shore in the spring. Wrong valley, wrong year. Finders keepers, the captain said."]}, "Idle")
	clear(LAKE.x, LAKE.z, 20)
	# The drop: a pod under a frozen parachute.
	var pod := on(111, 41)
	tube(pod - Vector3(0, 0.4, 0), 1.4, 3.0, orange, 0.75, true, 10)
	for i in 5:
		var way := i * 0.9
		drift(pod + Vector3(cos(way) * 3.0 + 2.0, 0.1, sin(way) * 2.4 + 2.0), Vector3(2.2, 0.35, 1.6), i * 40.0)
	block(pod + Vector3(3.4, 0.35, 2.6), Vector3(5.0, 0.06, 4.2), paint(Color(0.85, 0.35, 0.12)), 30, false, Vector3(9, 0, 6))
	ball(pod + Vector3(0, 3.0, 0), 0.18, paint(EMBER, 6.0))
	light(pod + Vector3(-1.5, 2.4, 0), EMBER, 2.0, 9.0)
	cache("LostSupplies", on(108.6, 38.8), -140, "Open the lost supply drop", [["ration_pack", 4], ["steel_component", 4], ["ammo_rifle", 30], ["repair_kit", 1]])
	clear(111, 41, 8)
	# The hut from before the line was lit.
	zone("OldHut", Vector3(-58, 8, 98), 140.0)
	var hut := on(-60, 98)
	block(hut - Vector3(0, 0.8, 0), Vector3(6.4, 2.0, 5.4), steel)
	for spec in [[Vector3(-3, 1.7, 0), Vector3(0.2, 3.2, 5)], [Vector3(3, 1.7, 0), Vector3(0.2, 3.2, 5)], [Vector3(0, 1.7, 2.5), Vector3(6, 3.2, 0.2)], [Vector3(-2.1, 1.7, -2.5), Vector3(1.9, 3.2, 0.2)], [Vector3(2.1, 1.7, -2.5), Vector3(1.9, 3.2, 0.2)]]:
		block(hut + spec[0], spec[1], paint(Color(0.36, 0.25, 0.19), 0.0, 0.0, 0.9))
	block(hut + Vector3(0, 3.5, 0), Vector3(7.0, 0.3, 6.0), paint(Color(0.3, 0.2, 0.15)), 0, true, Vector3(5, 0, 0))
	drift(hut + Vector3(0, 3.65, 0), Vector3(3.6, 0.4, 3.0))
	ramp(hut + Vector3(0, 0.2, -2.7), 180, 2.2, 3.4, 1.4, steel)
	prop("Prop_Desk_Small", hut + Vector3(0.6, 0.2, 1.6), 0)
	tube(hut + Vector3(0.6, 1.12, 1.6), 0.16, 0.12, snow, 0.9, false, 12)
	for i in 5:
		tube(hut + Vector3(0.6 + cos(i * 1.26) * 0.09, 1.24, 1.6 + sin(i * 1.26) * 0.09), 0.012, 0.1, orange, 1.0, false, 6)
		ball(hut + Vector3(0.6 + cos(i * 1.26) * 0.09, 1.36, 1.6 + sin(i * 1.26) * 0.09), 0.02, paint(WARM, 6.0))
	light(hut + Vector3(0.6, 1.9, 1.2), WARM, 1.6, 6.0)
	anchor("secret_2", hut + Vector3(-1.4, 0.2, 0.4), 0)
	clear(-60, 98, 9)


## No name on it, no flag on it, and four guards who say it is a weather station.
func _drill() -> void:
	zone("Drill", Vector3(DRILL.x, 6, DRILL.y), 230.0)
	var middle := on(DRILL.x, DRILL.y)
	var top := terrace(DRILL.x, DRILL.y, 6.0, steel, 0.2)
	middle.y = top
	for i in 4:
		var way := TAU * (i + 0.5) / 4.0
		var out := Vector3(cos(way), 0, sin(way))
		bar(middle + out * 4.6, middle + out * 0.9 + Vector3(0, 13.0, 0), 0.34, dark)
		solid(middle + out * 4.4 + Vector3(0, 1.4, 0), Vector3(0.7, 3.0, 0.7), 45)
		for y in 3:
			var next := Vector3(cos(way + PI * 0.5), 0, sin(way + PI * 0.5))
			var wide := lerpf(4.6, 0.9, (y + 1) * 0.25)
			bar(middle + out * wide + Vector3(0, 13.0 * (y + 1) * 0.25, 0), middle + next * wide + Vector3(0, 13.0 * (y + 1) * 0.25, 0), 0.18, dark)
	tube(middle, 0.7, 9.0, steel, 0.6, true, 10)
	tube(middle, 1.5, 0.7, dark, 0.8, true, 12)
	ring(middle + Vector3(0, 0.75, 0), 1.3, 0.12, paint(Color(1.0, 0.15, 0.1), 4.0))
	light(middle + Vector3(0, 2.0, 2.4), Color(1.0, 0.2, 0.15), 3.0, 12.0)
	light(middle + Vector3(0, 12.5, 0), Color(1.0, 0.2, 0.15), 2.6, 16.0)
	ball(middle + Vector3(0, 13.3, 0), 0.25, paint(Color(1.0, 0.12, 0.08), 6.0))
	hum("engineCircular_002", middle + Vector3(0, 2, 0), -6.0, 45.0, 0.5)
	for spot in [["Prop_Crate_Large", -80.0, 74.0, 20.0], ["Prop_Crate_Large", -66.0, 73.0, 80.0], ["Prop_Crate", -66.5, 60.0, 10.0], ["Prop_Barrel1", -81.0, 61.0, 0.0], ["Prop_Barrel1", -82.0, 61.6, 0.0]]:
		stand(spot[0], spot[1], spot[2], spot[3], 1.0, Color(0.7, 0.72, 0.8))
	stand("House_Single", -84, 68, 100, 1.0, Color(0.42, 0.44, 0.5))
	cache("DrillManifest", on(-80.4, 71.4), 120, "Open the unmarked crate", [["steel_component", 6], ["circuit_board", 3], ["ammo_ball", 40], ["copper_coil", 2]])
	clear(DRILL.x - 2, DRILL.y, 15)
	camp("DrillGuards", on(-69, 65, 0.4), ["enforcer", "syndicate_trooper", "syndicate_trooper"], 9, 8.0)


# --- under the drill ---------------------------------------------------------------------------

func _dig_bore() -> Cavern:
	var cave := Cavern.new(BORE, 1931)
	cave.rough = 0.3
	cave.domes = [[Vector2(0, -26), 6.5, 6.0], [Vector2(0, 4), 19.0, 18.0], [Vector2(-25, 12), 6.5, 5.5]]
	cave.tunnels = [[Vector2(0, -26), Vector2(0, -10), 2.6, 4.6], [Vector2(-12, 8), Vector2(-25, 12), 1.7, 3.2]]
	return cave


## The drill was never after ore. It stopped when it broke through the roof of this.
func _under_the_drill() -> void:
	# The crew lift, in a cabin on the side that faces the town.
	var site_zone := on(DRILL.x, DRILL.y - 8.6)
	zone("BoreLift", site_zone, 90.0)
	var grey := paint(Color(0.3, 0.32, 0.37), 0.0, 0.3, 0.55)
	block(site_zone + Vector3(0, 1.4, 0.3), Vector3(3.2, 3.4, 1.8), grey)
	block(site_zone + Vector3(0, 3.2, 0.1), Vector3(3.6, 0.22, 2.4), dark, 0, false)
	block(site_zone + Vector3(0, 1.3, -0.64), Vector3(1.9, 2.5, 0.08), dark, 0, false)
	for i in 5:
		block(site_zone + Vector3(-0.76 + i * 0.38, 1.3, -0.7), Vector3(0.05, 2.4, 0.05), orange, 0, false)
	var alarm := paint(Color(1.0, 0.15, 0.1), 4.0)
	block(site_zone + Vector3(0, 2.75, -0.7), Vector3(1.9, 0.1, 0.1), alarm, 0, false)
	light(site_zone + Vector3(0, 2.4, -1.8), Color(1.0, 0.25, 0.18), 2.0, 7.0)
	sign_text("CREW ONLY   NO SAMPLES TO THE SURFACE", site_zone + Vector3(0, 3.0, -0.72), 180, 0.17, Color(1.0, 0.85, 0.8), false, 3.0)
	var cave := bore
	passage("BoreLift", site_zone + Vector3(0, 1.2, -0.7), "Ride the crew lift down", cave.on(0, -26.5, 0.15), 180.0, Vector3(2.2, 2.5, 0.8))

	zone("Bore", BORE + Vector3(0, 4, 0), 75.0)
	cavern(cave, {"rock": Color(0.3, 0.5, 0.68), "dark": Color(0.05, 0.13, 0.26), "dust": Color(0.66, 0.82, 0.92), "vein_color": GOLD, "vein": 0.9, "rough": 0.18}, Color(0.36, 0.56, 0.75), 0.75)
	var land := cave.on(0, -30.2)
	block(land + Vector3(0, 1.7, -0.6), Vector3(3.6, 3.9, 1.6), grey)
	block(land + Vector3(0, 1.3, 0.22), Vector3(1.9, 2.5, 0.08), dark, 0, false)
	for i in 5:
		block(land + Vector3(-0.76 + i * 0.38, 1.3, 0.28), Vector3(0.05, 2.4, 0.05), orange, 0, false)
	block(land + Vector3(0, 2.75, 0.28), Vector3(1.9, 0.1, 0.1), alarm, 0, false)
	light(land + Vector3(0, 2.4, 1.6), Color(1.0, 0.3, 0.2), 1.8, 7.0)
	passage("BoreLiftUp", land + Vector3(0, 1.2, 0.35), "Ride the crew lift up", on(DRILL.x, DRILL.y - 11.4, 0.3), 0.0, Vector3(2.2, 2.5, 0.8))
	# Their working lights lead in.
	for spot in [[-1.9, -21.0], [1.8, -16.0], [-2.0, -11.5]]:
		var foot := cave.on(spot[0], spot[1])
		tube(foot, 0.05, 1.9, steel, 1.0, false, 8)
		block(foot + Vector3(0, 1.9, 0), Vector3(0.5, 0.26, 0.16), paint(WARM, 5.0), 20, false)
		light(foot + Vector3(0, 2.0, 0), WARM, 1.6, 8.0)
	for spec in [["Prop_Crate_Large", 4.2, -26.0, 90.0], ["Prop_Crate_Tarp", -4.0, -27.5, 20.0], ["Prop_Barrel1", -4.4, -25.4, 0.0], ["Prop_Computer", 6.8, -7.6, 30.0], ["Prop_Desk_Medium", 9.2, -6.6, 38.0], ["Prop_Crate", -8.6, -7.2, 40.0]]:
		prop(spec[0], cave.on(spec[1], spec[2]), spec[3], 1.0, Color(0.72, 0.74, 0.82))

	# The wheel. Older than the relays, and still going round.
	var metal := weathered(Color(0.1, 0.1, 0.12), Color(0.2, 0.17, 0.13), 0.7, 0.35, 0.25)
	var gold := paint(GOLD, 3.4)
	var hub := cave.on(0, 9.0, 6.4)
	job(func(data: Dictionary) -> void:
		for spec in [[9.4, 0.62, 95.0, 0.0], [7.0, 0.36, -61.0, 1.0], [4.6, 0.26, 37.0, -1.0]]:
			var wheel := Node3D.new()
			wheel.position = hub + Vector3(0, 0, spec[3] * 0.9)
			data.node.add_child(wheel)
			var pieces := 24
			for i in pieces:
				var way := TAU * i / pieces
				var part := MeshInstance3D.new()
				part.mesh = BoxMesh.new()
				part.mesh.size = Vector3(TAU * spec[0] / pieces * (1.03 if i % 4 else 0.72), spec[1] * 1.5, spec[1] * 2.2)
				part.position = Vector3(cos(way), sin(way), 0) * spec[0]
				part.rotation.z = way + PI * 0.5
				part.material_override = metal
				wheel.add_child(part)
				if i % 4 == 0:
					var mark := MeshInstance3D.new()
					mark.mesh = BoxMesh.new()
					mark.mesh.size = Vector3(spec[1] * 0.5, spec[1] * 1.7, spec[1] * 2.3)
					mark.position = part.position
					mark.rotation = part.rotation
					mark.material_override = gold
					wheel.add_child(mark)
			wheel.create_tween().set_loops().tween_property(wheel, "rotation:z", signf(spec[2]) * TAU, absf(spec[2])).as_relative()
		var heart := MeshInstance3D.new()
		heart.mesh = SphereMesh.new()
		heart.mesh.radius = 1.3
		heart.mesh.height = 2.6
		heart.position = hub
		heart.material_override = paint(Color(1.0, 0.86, 0.6), 3.2)
		data.node.add_child(heart)
		var beat := heart.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		beat.tween_property(heart, "scale", Vector3.ONE * 1.16, 1.6)
		beat.tween_property(heart, "scale", Vector3.ONE, 2.6))
	light(hub + Vector3(0, 0, -2.4), GOLD, 7.0, 24.0, true)
	light(hub + Vector3(0, -3.0, 3.0), CYAN, 3.0, 14.0)
	hum("forceField_002", hub, -4.0, 45.0, 0.3)
	motes(hub, Vector3(18, 12, 10), 110, Color(1.0, 0.85, 0.55, 0.9), 0.07, 0.12, 0.35, 2.5, 8.0)
	# It stands in a trough, with the ice still holding its feet.
	for side in [-1.0, 1.0]:
		var foot := cave.on(side * 9.6, 9.0)
		block(foot + Vector3(0, 2.6, 0), Vector3(2.4, 6.0, 3.6), metal, 0, true, Vector3(0, 0, side * 7.0))
		block(foot + Vector3(-side * 1.1, 2.9, -1.85), Vector3(0.18, 4.4, 0.1), gold, 0, false, Vector3(0, 0, side * 7.0))
		for i in 4:
			var spot := Vector2(side * (7.6 + i * 1.7), 5.6 + (i % 2) * 7.0)
			crystals(cave.on(spot.x, spot.y), 5, 1.8 + (i % 3) * 0.8, Color(0.6, 0.9, 1.0), 0.5, 200 + i + int(side) * 9, false)
	solid(cave.on(0, 9.0, 0.6), Vector3(15.0, 3.0, 2.6))
	block(cave.on(0, 9.0, -0.1), Vector3(17.0, 0.9, 3.4), metal, 0, false)
	block(cave.on(0, 7.25, 0.36), Vector3(16.0, 0.08, 0.1), gold, 0, false)
	# The bit that came through the roof, and stopped.
	var tip := cave.on(-9.5, -2.0, 7.4)
	tube(tip + Vector3(0, 1.6, 0), 0.75, 9.0, steel, 1.0, false, 14)
	tube(tip, 0.15, 1.6, orange, 5.0, false, 10)
	for i in 5:
		block(cave.on(-9.5 + cos(i * 1.3) * 2.2, -2.0 + sin(i * 1.3) * 2.0, 0.15), Vector3(0.9, 0.6, 0.7), ice, i * 50.0, false, Vector3(i * 17.0, 0, 20))
	light(tip + Vector3(0, -1.0, -1.0), Color(1.0, 0.3, 0.2), 1.6, 8.0)
	# Someone has been counting its turns on the ice.
	sign_text("ONE TURN FOR EVERY SHIP", cave.on(7.6, -9.6, 3.0), 150, 0.24, Color(0.85, 0.95, 1.0), false)
	anchor("fro_bore", cave.on(0, 3.6), 0)
	# A pocket the crew has not found: whoever built the wheel sat here to watch it.
	var seat := cave.on(-27.0, 13.0)
	block(seat + Vector3(0, 0.35, 0), Vector3(1.5, 0.9, 3.4), metal, -18)
	block(seat + Vector3(-0.85, 1.6, 0), Vector3(0.3, 2.9, 3.4), metal, -18)
	for i in 4:
		block(seat + Vector3(-0.66, 0.9 + i * 0.5, 0), Vector3(0.05, 0.06, 2.4 - i * 0.4), gold, -18, false)
	light(cave.on(-25.0, 11.5, 2.4), GOLD, 2.2, 9.0)
	cache("WatchersBox", cave.on(-23.4, 15.8), 200, "Open the watcher's box", [["circuit_board", 6], ["copper_coil", 5], ["steel_component", 6], ["repair_kit", 2]])
	camp("BoreCrew", cave.on(8.0, -4.0, 0.3), ["syndicate_trooper", "syndicate_trooper", "enforcer"], 9, 4.0)


# --- life ----------------------------------------------------------------------------------------

func _life() -> void:
	walker("F_Worker", [[0.0, 10.0, 6], [0.0, -15.0, 5, "Interact", 0], [4.0, -16.0, 9], [-3.0, -12.0]])
	walker("M_Casual_Hoodie", [[-11.0, -27.0, 7], [-11.2, -22.3], [-30.7, -22.3], [-36.7, -26.8], [-40.0, -29.0, 6], [-62.0, -35.0, 12, "Idle_Neutral", 90], [-34.2, -25.3], [-30.2, -22.3], [-11.2, -22.3]], 1.1)
	walker("F_SciFi", [[9.0, -42.0, 6], [13.0, -54.0, 8, "Interact", 0], [13.2, -66.0], [16.0, -78.0, 11, "Idle_Neutral", 0], [11.2, -50.5]])
	walker("M_Spacesuit", [[30.0, 11.0, 7], [-30.0, 12.0, 7], [-10.3, 7.0], [-4.0, 4.0, 5]], 1.1)
	var down := Color(0.9, 0.93, 0.98)
	critters("puff", 20, 2, 5, 13.0, down, Color(0.62, 0.7, 0.85), 0.8, 1.3, 6.0)
	animals("Husky", 0, -5, 2, 7.0, 0.24, 1.1)
	critters("puff", 48, -16, 6, 15.0, down, Color(0.5, 0.62, 0.8), 1.0, 1.3, 6.0)
	critters("puff", -46, 26, 6, 16.0, down, Color(0.62, 0.7, 0.85), 1.0, 1.3, 6.0)
	critters("puff", -30, -70, 6, 18.0, down, Color(0.5, 0.62, 0.8), 1.2, 1.2, 6.0)
	flock(Vector3(40, 34, -50), 12, 40.0, 1.1, Color(0.95, 0.97, 1.0), "gull", 10.0, 9.0)
	flock(Vector3(-60, 30, 20), 8, 32.0, 1.0, Color(0.95, 0.97, 1.0), "gull", 9.0, 9.0)
	flight("Dispatcher", Vector3(-420, 95, 160), Vector3(420, 120, -60), 210.0, 26.0, 40.0, 3.0)
	flight("Pancake", Vector3(300, 85, 330), Vector3(-260, 70, -330), 330.0, 22.0, 130.0, 3.0)
	sky = {"sound": "wind", "every": 540.0, "lasts": 180.0, "offset": 260.0, "wind": Vector3(-11, -3.0, 5), "color": Color(1.0, 1.0, 1.0, 0.85), "grains": 5000, "grain": Vector2(0.1, 0.1), "thick": 16.0, "haze": Color(0.78, 0.86, 0.92), "always": 0.08}


# --- the south: lights in the sky and warm water --------------------------------------------------

func _aurora() -> void:
	zone("Sky", Vector3.ZERO, 420.0)
	for spec in [[Vector3(-60, 105, -430), 760.0, 150.0, 0.0, 0.0, 0.85], [Vector3(-380, 95, -120), 560.0, 125.0, 78.0, 4.0, 0.6], [Vector3(120, 130, 440), 640.0, 140.0, 184.0, 8.0, 0.6]]:
		job(func(data: Dictionary) -> void:
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in 80:
				for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
					var x := (i + corner.x) / 80.0
					tool.set_uv(Vector2(x, corner.y))
					tool.set_normal(Vector3.BACK)
					tool.add_vertex(Vector3((x - 0.5) * float(spec[1]), corner.y * float(spec[2]), 60.0 * sin(x * PI)))
			var node := MeshInstance3D.new()
			node.mesh = tool.commit()
			var look := ShaderMaterial.new()
			look.shader = load("res://scenes/places/shaders/aurora.gdshader")
			look.set_shader_parameter("shift", spec[4])
			look.set_shader_parameter("power", spec[5])
			by_night.append([look, "shader_parameter/power", float(spec[5]) * 0.12, float(spec[5]) * 1.15])
			node.material_override = look
			node.position = spec[0]
			node.rotation_degrees.y = spec[3]
			node.extra_cull_margin = 60.0
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			data.node.add_child(node))


## Warm pools on steps of pale stone, three vents that go up by the clock, and somebody who has no plans to leave.
func _springs() -> void:
	zone("Springs", Vector3(SPRINGS.x, 4, SPRINGS.y), 230.0)
	clear(SPRINGS.x, SPRINGS.y, 21.0)
	track([Vector2(48, 13), Vector2(50, 46), Vector2(54, 58), Vector2(SPRINGS.x, SPRINGS.y - 8)], 4.0, Color(0.36, 0.56, 0.66, 0.75))
	clear_way([Vector2(50, 46), Vector2(SPRINGS.x, SPRINGS.y - 8)], 6.0)
	var shelf := weathered(Color(0.86, 0.82, 0.72), Color(0.86, 0.55, 0.3), 0.0, 0.75, 0.3)
	var pools := [[0.0, 0.0, 5.0], [8.4, 3.6, 3.6], [-7.6, 4.8, 3.3], [3.0, 9.6, 3.0], [-3.4, -8.0, 2.5]]
	for i in pools.size():
		var x: float = SPRINGS.x + pools[i][0]
		var z: float = SPRINGS.y + pools[i][1]
		var wide: float = pools[i][2]
		var top := terrace(x, z, wide + 0.9, shelf, 0.12)
		var base := on(x, z, -2.2)
		tube(base, (wide + 0.9) * 1.55, top - base.y - 0.06, shelf, 0.65, true, 24)
		ring(Vector3(x, top + 0.02, z), wide + 0.25, 0.3, shelf)
		water(Vector3(x, top + 0.14, z), wide, Color(0.1, 0.62, 0.66).lerp(Color(0.2, 0.75, 0.5), i * 0.2), 0.5)
		light(Vector3(x, top + 1.2, z), Color(0.5, 1.0, 0.95), 1.6, wide * 2.4)
		motes(Vector3(x, top + 1.6, z), Vector3(wide * 1.6, 2.2, wide * 1.6), 26, Color(0.95, 0.98, 1.0, 0.16), 1.5, 0.5, 0.25, 0.0, 5.0)
	for spec in [[-11.0, -4.6, 41.0, 7.0, 0.0, 17.0], [12.6, -4.0, 67.0, 9.0, 20.0, 13.0], [9.0, 12.4, 97.0, 12.0, 50.0, 21.0]]:
		var foot := on(SPRINGS.x + spec[0], SPRINGS.y + spec[1])
		tube(foot - Vector3(0, 0.5, 0), 1.7, 1.3, shelf, 0.42, true, 14)
		tube(foot + Vector3(0, 0.78, 0), 0.5, 0.05, paint(Color(0.1, 0.5, 0.55), 0.8), 1.0, false, 14)
		geyser(foot + Vector3(0, 0.8, 0), spec[2], spec[3], spec[4], spec[5])
		motes(foot + Vector3(0, 1.8, 0), Vector3(0.8, 1.6, 0.8), 10, Color(0.95, 0.98, 1.0, 0.2), 1.1, 0.9, 0.2, 0.0, 3.0)
	for spec in [[-6.0, -3.8, 30.0], [6.2, -4.4, -20.0]]:
		var foot := on(SPRINGS.x + spec[0], SPRINGS.y + spec[1])
		block(foot + Vector3(0, 0.22, 0), Vector3(1.9, 0.44, 0.6), steel, spec[2])
	for i in 9:
		var way := i * 0.7 + 0.35
		stand(["Rock_1", "Rock_3", "Rock_2"][i % 3], SPRINGS.x + cos(way) * 16.0, SPRINGS.y + sin(way) * 16.0, i * 50.0, 0.7 + (i % 3) * 0.3)
	board("WARM WATER  -  MIND THE VENTS", 49.5, 58.0, 150, CYAN, 6.4)
	lamp(SPRINGS.x - 5.6, SPRINGS.y - 11.0, WARM)
	hum("forceField_002", Vector3(SPRINGS.x, 1, SPRINGS.y), -24.0, 26.0, 0.4)
	anchor("fro_springs", on(SPRINGS.x - 1.0, SPRINGS.y - 11.6, 0.05), 0)
	cache("BathersLocker", on(SPRINGS.x + 13.4, SPRINGS.y + 6.6), -110, "Open the bathers' locker", [["ration_pack", 3], ["bandage", 4], ["copper_wire", 6], ["ammo_pistol", 24]])
	person("Eskil Moe", "M_Casual_2", on(SPRINGS.x + 4.6, SPRINGS.y - 6.6), 20, "On holiday", {"lines": [
		"I came for a weekend. That was nineteen years ago. The water is very good.",
		"The small vent goes every forty seconds. The big one takes its time. If your ears pop, you are standing in the wrong place.",
		"It is not the core that warms it. I asked the drill crew. There is something down there running a temperature."]}, "Idle_Neutral")
