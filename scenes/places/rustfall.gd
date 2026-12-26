extends "res://scenes/places/place.gd"

## Rustfall: Sandgate, a walled Freehold market town; the Meridian Dawn, flagship of the first survey
## fleet, broken open on the sand; three smaller wrecks and the fleet's vault; the bones of something
## very large; and the Cistern, the reason there is a town here at all.

const LAMP := Color(1.0, 0.7, 0.38)
const CYAN := Color(0.3, 0.85, 1.0)
const RED := Color(1.0, 0.25, 0.12)
const TOWN := Vector2(0, -29)
const DAWN := Vector3(0, 5.6, -101)
const HOLD := Vector3(30, -46, -112)
const WELL := Vector3(-20, -46, -20)
const VAULT := Vector2(-92, -40)
const BONES := Vector2(-112, 28)
const FIN := Vector2(-22, 88)
const LOOKOUT := Vector2(63, 88)
const TWELFTH := Vector3(-40, -46, 74)
const LAIR := Vector3(92, -46, 96)

var adobe: Material
var clay: Material
var steel: Material
var dark: Material
var hull: Material
var plated: ShaderMaterial
var plate: Material
var bone: Material
var lamp_paint: Material
var under: Cavern
var lair: Cavern


func _build() -> void:
	adobe = weathered(Color(0.66, 0.42, 0.27), Color(0.74, 0.54, 0.38), 0.0, 0.95, 0.1)
	clay = weathered(Color(0.5, 0.27, 0.17), Color(0.6, 0.38, 0.25), 0.0, 0.95, 0.14)
	steel = paint(Color(0.24, 0.22, 0.21), 0.0, 0.5, 0.5)
	dark = paint(Color(0.09, 0.08, 0.08), 0.0, 0.4, 0.6)
	hull = weathered(Color(0.62, 0.58, 0.53), Color(0.42, 0.19, 0.1), 0.35, 0.65, 0.09)
	plated = ShaderMaterial.new()
	plated.shader = load("res://scenes/places/shaders/plating.gdshader")
	plated.set_shader_parameter("grain", site._grain(false))
	plate = weathered(Color(0.22, 0.21, 0.21), Color(0.3, 0.16, 0.1), 0.4, 0.6, 0.15)
	bone = weathered(Color(0.86, 0.8, 0.69), Color(0.66, 0.54, 0.42), 0.0, 0.9, 0.2)
	lamp_paint = paint(LAMP, 4.0)
	under = _dig()
	lair = _dig_lair()
	_town()
	_cantina()
	_salvage()
	_dawn()
	_lower_hold()
	_wrecks()
	_vault()
	_bones()
	_ridge_and_beacon()
	_cistern()
	_twelfth()
	_lookout()
	_conductor()
	_life()


# --- Sandgate ----------------------------------------------------------------------------------

func _town() -> void:
	zone("Town", Vector3(TOWN.x, 0, TOWN.y), 240.0)
	var sand := Color(0.5, 0.3, 0.19, 0.85)
	track([Vector2(0, 15), Vector2(0, -8), Vector2(0, -28), Vector2(0, -60), Vector2(0, -80)], 8.0, sand)
	track([Vector2(-48, 12), Vector2(0, 11), Vector2(48, 12)], 6.0, sand)
	track([Vector2(34, -29), Vector2(12, -28), Vector2(-12, -28), Vector2(-36, -30), Vector2(-70, -26)], 6.0, sand)
	clear(TOWN.x, TOWN.y, 41)
	clear_way([Vector2(0, -60), Vector2(0, -88)], 14.0)
	clear_way([Vector2(-34, -29), Vector2(-88, -22)], 14.0)
	clear_way([Vector2(34, -29), Vector2(70, -40)], 12.0)
	# The wall, with a gate towards the pads, the wreck, the vault and the ridge.
	for i in 40:
		var way := TAU * i / 40.0
		var gate := absf(sin(way * 2.0)) < 0.2
		if gate or i == 7 or i == 26:
			continue
		var spot := TOWN + Vector2(cos(way), sin(way)) * 36.0
		var tall := 3.0 + 0.7 * sin(i * 2.3)
		block(on(spot.x, spot.y, tall * 0.5 - 0.6), Vector3(5.9, tall + 1.2, 1.1), clay, -rad_to_deg(way) + 90.0)
		if i % 3 == 0:
			tube(on(spot.x, spot.y, -0.5), 1.0, tall + 1.6, clay, 0.82, true, 12)
	for spec in [[0.0, 7.0, 0.0], [0.0, -65.0, 0.0], [-36.0, -29.0, 90.0], [36.0, -29.0, 90.0]]:
		var turn := Basis(Vector3.UP, deg_to_rad(spec[2]))
		var foot := on(spec[0], spec[1])
		for side in [-1.0, 1.0]:
			tube(foot + turn * Vector3(side * 5.2, -0.5, 0), 1.5, 7.0, adobe, 0.72, true, 16)
			ball(foot + turn * Vector3(side * 5.2, 6.6, 0), 1.0, adobe)
			block(foot + turn * Vector3(side * 5.2, 5.0, 1.18), Vector3(0.35, 0.5, 0.35), lamp_paint, spec[2], false)
			light(foot + turn * Vector3(side * 4.2, 4.6, 1.4), LAMP, 1.6, 8.0)
		block(foot + Vector3(0, 6.0, 0), Vector3(9.4, 0.9, 1.1), adobe, spec[2])
	sign_text("SANDGATE", on(0, 7.6, 6.0), 0, 0.85, LAMP)
	sign_text("MIND THE WIND", on(0, 6.4, 6.0), 180, 0.55, LAMP)
	# The square and its well.
	var paving := weathered(Color(0.45, 0.3, 0.21), Color(0.56, 0.4, 0.29), 0.0, 0.95, 0.3)
	tube(Vector3(0, -0.4, -28), 11.0, 0.47, paving, 1.0, true, 40)
	ring(Vector3(0, 0.07, -28), 10.9, 0.3, clay)
	tube(Vector3(0, 0.05, -28), 2.1, 0.95, clay, 0.95, true, 20)
	ring(Vector3(0, 1.0, -28), 2.1, 0.45, adobe)
	tube(Vector3(0, 0.98, -28), 1.7, 0.04, paint(Color(0.01, 0.015, 0.02)), 1.0, false)
	light(Vector3(0, 1.5, -28), CYAN, 1.6, 6.0)
	for x in [-1.9, 1.9]:
		bar(Vector3(x, 0.9, -28), Vector3(x * 0.7, 4.0, -28), 0.2, steel)
	bar(Vector3(-1.6, 3.9, -28), Vector3(1.6, 3.9, -28), 0.2, steel)
	ring(Vector3(0, 3.6, -28), 0.4, 0.09, dark, Vector3(90, 0, 0))
	bar(Vector3(0.38, 3.6, -28), Vector3(0.38, 1.0, -28), 0.05, dark)
	passage("OldWell", Vector3(0, 1.4, -28), "Climb down the old well", under.on(1.5, 5.5, 0.2), 0.0, Vector3(3.6, 2.2, 3.6))
	# Cloth strung over the square, and lanterns over the street.
	for spec in [[Vector3(-10, 5.6, -19), Vector3(-9, 5.0, -37), Color(0.7, 0.2, 0.12)], [Vector3(10, 5.0, -19), Vector3(11, 5.8, -37), Color(0.13, 0.42, 0.47)]]:
		_sail(spec[0], spec[1], spec[2])
	for z in [-1.0, -10.0, -44.0, -54.0]:
		cable(Vector3(-6.5, 5.0, z), Vector3(6.5, 5.0, z - 1.0), 0.8)
		for x in [-1.0, 1.0]:
			bar(on(x * 6.5, z), Vector3(x * 6.5, 5.1, z), 0.16, steel)
		for i in 5:
			var t := (i + 1) / 6.0
			ball(Vector3(lerpf(-6.5, 6.5, t), 4.8 - 3.2 * t * (1.0 - t), z - t), 0.17, paint([LAMP, Color(1.0, 0.4, 0.2), CYAN][i % 3], 3.5))
		light(Vector3(0, 3.8, z), LAMP, 1.8, 11.0)
	# Homes, packed close against the wind.
	for spec in [[-15.0, -6.0, Vector3(8, 3.8, 6.5), 12.0, true], [-24.5, -12.5, Vector3(7, 4.6, 6), 48.0, false], [14.5, -5.5, Vector3(7, 4.4, 6), -14.0, false], [23.5, -13.0, Vector3(8, 3.6, 6.5), -52.0, true],
			[-13.0, -48.0, Vector3(8, 4.0, 6.5), 60.0, true], [-22.0, -46.5, Vector3(6, 5.4, 6), 20.0, false], [-10.0, -57.5, Vector3(6, 3.6, 5), 90.0, false], [12.0, -47.0, Vector3(7, 5.0, 6.5), -80.0, false],
			[22.0, -46.0, Vector3(7, 3.8, 6), -30.0, true], [10.5, -57.0, Vector3(6, 4.4, 5), -90.0, false]]:
		house(spec[0], spec[1], spec[2], spec[3], adobe if int(spec[0]) % 2 else clay, spec[4])
	# Stalls look into the square.
	var red := Color(0.62, 0.16, 0.1)
	var teal := Color(0.1, 0.4, 0.43)
	var cream := Color(0.8, 0.7, 0.55)
	stall(-8.6, -18.6, 135, red, cream, [["Pickup_Jar", 0.5, 0.3], ["Prop_HealthPack_Tube", 1.4, 0.1], ["Pickup_Jar", 0.45, 0.27], ["Prop_Mug", 1.4, 0.0], ["Prop_Barrel2_Closed", 0.5, 0.0]])
	stall(8.6, -18.6, 225, teal, cream, [["Pickup_Thunder", 0.45, 0.2], ["Prop_Clamp", 0.8, 0.0], ["Prop_Fan_Small", 0.35, 0.0], ["Prop_Screen", 0.7, 0.0]])
	stall(8.4, -37.6, -45, Color(0.72, 0.45, 0.12), cream, [["Rock_2", 0.13, 0.05], ["Rock_4", 0.14, 0.05], ["kenney/rock_crystals", 0.45, 0.0], ["Rock_1", 0.12, 0.04]])
	stall(-8.4, -37.6, 45, Color(0.4, 0.2, 0.42), cream, [["Prop_Ammo_Small", 0.9, 0.0], ["Prop_Grenade", 1.6, 0.0], ["Prop_Ammo_Closed", 0.8, 0.0], ["Prop_Mine", 0.45, 0.0]])
	for spot in [["Prop_Barrel1", -5.4, -14.0, 0.0], ["Prop_Barrel1", -6.0, -13.3, 40.0], ["Prop_Crate", 6.2, -12.4, 30.0], ["Prop_Crate_Tarp", 11.6, -14.0, 12.0], ["Prop_Crate_Large", -9.8, -42.5, 100.0], ["Prop_Barrel2_Closed", 5.8, -41.5, 0.0],
			["Prop_Crate_Tarp", 7.0, 3.2, 20.0], ["Prop_Crate_Large", -9.0, 2.8, 5.0], ["Prop_Barrel1", 9.0, 2.6, 0.0]]:
		stand(spot[0], spot[1], spot[2], spot[3], 1.0, Color(1.0, 0.86, 0.72))
	# Water tower by the pump.
	var tower := on(27, -21)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			bar(tower + Vector3(x * 2.1, 0, z * 2.1), tower + Vector3(x * 1.5, 7.0, z * 1.5), 0.26, steel)
			solid(tower + Vector3(x * 2.0, 1.2, z * 2.0), Vector3(0.5, 2.6, 0.5))
	tube(tower + Vector3(0, 7.0, 0), 2.7, 3.4, plate, 1.0, false)
	tube(tower + Vector3(0, 10.4, 0), 2.8, 1.1, plate, 0.1, false)
	for y in [7.5, 9.9]:
		ring(tower + Vector3(0, y, 0), 2.76, 0.12, steel)
	block(tower + Vector3(-1.93, 8.8, 1.93), Vector3(3.3, 0.7, 0.1), steel, -45, false)
	sign_text("SWEET WATER", tower + Vector3(-2.0, 8.8, 2.0), -45, 0.42, CYAN)
	stand("Rover_2", 47, -2, 70, 1.0, Color(1.0, 0.76, 0.55))
	motes(Vector3(0, 2.5, -28), Vector3(90, 5, 90), 160, Color(0.95, 0.65, 0.42, 0.3), 0.07, 0.05, 0.9, 0.9, 9.0)
	hum("spaceEngineLow_004", Vector3(0, 3, -28), -24.0, 60.0, 1.3)
	anchor("giver", Vector3(5.2, 0.08, -24.0), -40)
	anchor("board", Vector3(6.4, 0, -7.0), 90)
	person("Brannic Holt", "M_Swat", on(3.4, 5.0), 180, "Gate warden", {"lines": [
		"Welcome to Sandgate. No tolls, no flags, no fighting inside the wall. Outside the wall is your own business.",
		"North gate for the big wreck. West gate for the vault, but do not go to the vault. Something heavy still walks its rounds there.",
		"We close the gates when the red wind comes. You will hear it. It sounds like a crowd."]}, "Idle_Neutral")
	person("Nadia Roan", "F_Adventurer", Vector3(-3.4, 0.08, -26.6), 60, "Water seller", {"lines": [
		"First cup is free. It always is. My mother said a town that sells the first cup is only a shop.",
		"The well is older than the fleet. The fleet landed here because of the well. Nobody can tell me who dug it.",
		"You can climb down, if you mind the rungs. Leave the lights as you find them. They were on when we got here."]}, "Idle")
	person("Teo Lindqvist", "M_Casual_2", on(-10.2, -17.4), -45, "Trader", {"lines": [
		"Everything on this table fell out of the sky. Some of it I saw fall.",
		"Copper goes to Meridian, cobalt goes to whoever asks quietly."]}, "Idle")


func _sail(from: Vector3, to: Vector3, color: Color) -> void:
	job(func(data: Dictionary) -> void:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var cell := func(i: int, j: int) -> Vector3:
			var u := i / 8.0
			var v := j / 6.0
			return from.lerp(to, u) + Vector3((v - 0.5) * 6.5 * (1.0 - 0.45 * sin(u * PI)), -1.1 * sin(u * PI) * (0.4 + sin(v * PI)), 0)
		for i in 8:
			for j in 6:
				for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					tool.set_smooth_group(0)
					tool.add_vertex(cell.call(i + k.x, j + k.y))
		tool.generate_normals()
		var node := MeshInstance3D.new()
		node.mesh = tool.commit()
		var cloth := StandardMaterial3D.new()
		cloth.albedo_color = color
		cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
		cloth.roughness = 1.0
		cloth.backlight_enabled = true
		cloth.backlight = color * 0.8
		node.material_override = cloth
		data.node.add_child(node))
	for end in [from, to]:
		for side in [-3.25, 3.25]:
			bar(Vector3(end.x + side, 0, end.z), end + Vector3(side, 0.1, 0), 0.14, steel)


func _cantina() -> void:
	var from := Vector3(-28, 0.14, -35)
	var plain := ["WallBand_Straight", "TopSimple_Straight"]
	var pipes := ["WallPipe_Straight", "TopCables_Straight"]
	var window := ["WallAstra_Straight_Flat_Window", "TopSimple_Straight"]
	var shell := ["WallBand_Straight", "TopPlates_Straight"]
	hall(from, Vector2i(4, 3), ["Platform_Metal2", "Platform_Simple2"], "Platform_DarkPlates", {
		"N": [pipes, plain, plain, pipes], "S": [plain, window, window, plain], "W": [pipes, plain, pipes], "E": [plain, "door", plain]}, {
		"N": [shell, shell, shell, shell], "S": [shell, ["WallAstra_Straight_Flat_Window", "TopSimple_Straight"], ["WallAstra_Straight_Flat_Window", "TopSimple_Straight"], shell], "W": [shell, shell, shell], "E": [shell, "door", shell]},
		Color(1.1, 0.9, 0.76), Color(1.0, 0.72, 0.52), Color(0.3, 0.17, 0.11), CYAN)
	sign_text("THE DRY DOCK", Vector3(-10.85, 4.75, -29), 90, 0.7, CYAN)
	zone("Cantina", from + Vector3(8, 2, 6), 60.0)
	# The bar is a wing off some ship.
	block(from + Vector3(4.0, 0.55, 3.4), Vector3(6.4, 1.1, 0.9), hull)
	block(from + Vector3(4.0, 1.14, 3.4), Vector3(6.8, 0.1, 1.2), dark, 0, false)
	surface(from + Vector3(4.0, 1.19, 3.4), 6.8, 1.2)
	block(from + Vector3(4.0, 0.2, 3.9), Vector3(6.2, 0.06, 0.06), paint(CYAN, 4.0), 0, false)
	for x in [1.6, 4.0, 6.4]:
		prop("Prop_Shelves_WideTall", from + Vector3(x, 0, 0.62))
		for i in 5:
			art(["Prop_HealthPack_Tube", "Pickup_Jar", "Prop_Barrel2_Closed"][i % 3], pose(from + Vector3(x - 0.75 + i * 0.36, [1.05, 1.22, 0.95][i % 3] + (0.72 if i % 2 else 0.0), 0.6), i * 30.0, [1.3, 0.35, 0.55][i % 3]))
		art("Prop_Mug", pose(from + Vector3(x, 1.2, 3.3), x * 90.0))
	for spot in [Vector3(4.0, 0, 8.6), Vector3(9.4, 0, 9.2), Vector3(11.0, 0, 3.0)]:
		tube(from + spot, 0.12, 0.9, steel, 1.0, false, 8)
		tube(from + spot + Vector3(0, 0.88, 0), 0.95, 0.09, dark, 1.0, false)
		solid_round(from + spot, 0.9, 0.98)
		for i in 3:
			var way: float = TAU * i / 3.0 + spot.x
			prop("Prop_Chair", from + spot + Vector3(cos(way), 0, sin(way)) * 1.5, 90.0 - rad_to_deg(way) + 180.0)
		art("Prop_Mug", pose(from + spot + Vector3(0.3, 0.97, 0.2), spot.x * 50.0))
		art("Prop_Mug", pose(from + spot + Vector3(-0.4, 0.97, -0.1), spot.z * 50.0))
		light(from + spot + Vector3(0, 2.6, 0), LAMP, 1.6, 6.0)
		bar(from + spot + Vector3(0, 3.0, 0), from + spot + Vector3(0, 5.0, 0), 0.04, dark)
		tube(from + spot + Vector3(0, 2.75, 0), 0.42, 0.28, lamp_paint, 0.3, false, 12)
	light(from + Vector3(4.0, 2.6, 2.2), CYAN, 1.8, 7.0)
	art("Spaceship_BarbaraTheBee", pose(from + Vector3(12.0, 3.9, 9.4), 40, 0.3, Vector3(12, 0, 0)), Color(0.8, 0.5, 0.4))
	anchor("terminal_1", from + Vector3(14.6, 0, 1.6), 150)
	person("Perrin Osei", "M_Adventurer", from + Vector3(4.0, 0, 2.0), 180, "Barkeep", {"lines": [
		"What will it be? We have the brown one and the other brown one.",
		"The bar? Wing of the Tern. Twelve ships came. Eleven fell. The twelfth turned round, and no one here will drink to her.",
		"Scavengers say the Dawn still has a warm deck, right down at the bottom. Forty years on. Warm. Think about that while I pour."]}, "Idle_Neutral")
	person("Lio Marsh", "F_Casual", from + Vector3(11.7, 0, 10.5), -140, "Regular", {"lines": [
		"I walked out west past the salt once. There are ribs out there you could park a hauler in.",
		"Whatever it was, it died facing the well."]}, "Idle")


func _salvage() -> void:
	var from := Vector3(14, 0.14, -36)
	var pipes := ["WallPipe_Straight", "TopCables_Straight"]
	var band := ["WallBand_Straight", "TopSimple_Straight"]
	var shell := ["WallBand_Straight", "TopPlates_Straight"]
	zone("SalvageHall", from + Vector3(6, 2, 4), 230.0) # the building itself, seen from afar; what stands inside comes later
	hall(from, Vector2i(3, 2), ["Platform_Metal2", "Platform_DarkPlates"], "Platform_DarkPlates", {
		"N": [pipes, band, pipes], "S": [band, band, pipes], "W": ["door", band], "E": [pipes, band]}, {
		"N": [shell, shell, shell], "S": [shell, pipes, shell], "W": ["door", shell], "E": [shell, shell]},
		Color(1.05, 0.95, 0.86), Color(1.0, 0.72, 0.52), Color(0.3, 0.17, 0.11), LAMP)
	sign_text("SALVAGE", Vector3(12.85, 4.75, -34), -90, 0.7, LAMP)
	zone("Salvage", from + Vector3(6, 2, 4), 55.0)
	for spot in [["Prop_Desk_Large", 6.4, 3.4, 0.0], ["Prop_Shelves_WideTall", 4.0, 0.7, 0.0], ["Prop_Shelves_WideTall", 6.2, 0.7, 0.0], ["Prop_Shelves_WideTall", 8.4, 0.7, 0.0], ["Prop_GunRack", 11.0, 1.4, -30.0], ["Prop_Crate", 10.8, 6.8, 12.0], ["Prop_Locker", 6.0, 7.5, 180.0], ["Prop_Locker", 7.1, 7.5, 180.0]]:
		prop(spot[0], from + Vector3(spot[1], 0, spot[2]), spot[3])
	for x in [3.6, 4.4, 5.8, 6.6, 8.0, 8.8]:
		art(["Prop_Clamp", "Prop_Ammo_Closed", "Prop_Screen", "Prop_Mine"][int(x * 5) % 4], pose(from + Vector3(x, 0.95 + fmod(x * 2.0, 1.4), 0.7), x * 70.0, 0.75))
	art("Pickup_Sphere", pose(from + Vector3(6.4, 1.5, 3.4), 30, 0.7))
	light(from + Vector3(6.4, 3.8, 4), LAMP, 2.4, 10.0)
	art("Prop_Light_Wide", pose(from + Vector3(6.4, 4.95, 4)))
	anchor("vendor", from + Vector3(6.4, 0, 1.75), 180)


# --- The Meridian Dawn -------------------------------------------------------------------------

func _dawn() -> void:
	zone("Dawn", DAWN, 330.0)
	var frame := Transform3D(Basis(Vector3.UP, deg_to_rad(7.0)), DAWN)
	var ribs := paint(Color(0.3, 0.17, 0.12), 0.0, 0.4, 0.7)
	# Stations run from the bow at -x to the engines at +x. The deck is 0.
	var body := [[-44.0, 1.6, 2.0, 1.4], [-40.0, 4.2, 5.0, 2.2], [-34.0, 6.6, 7.6, 2.8], [-28.0, 8.0, 9.0, 3.2], [-22.0, 8.6, 9.6, 3.4], [-16.0, 9.0, 10.0, 3.5], [-10.0, 9.0, 10.0, 3.5]]
	var tail := [[10.0, 9.0, 10.0, 3.5], [16.0, 9.0, 10.0, 3.5], [22.0, 9.0, 10.0, 3.5], [28.0, 8.6, 9.6, 3.4], [34.0, 8.0, 9.0, 3.2], [40.0, 7.4, 8.4, 3.0]]
	skin(frame, body, -20, 200, 18, plated, 0.06, 11, func(x: float, angle: float) -> bool: return not (x > -22.0 and angle > 62.0 and angle < 100.0) and not (absf(x + 31.0) < 2.0 and angle > 100.0 and angle < 135.0))
	skin(frame, tail, -20, 200, 18, plated, 0.1, 23, func(x: float, angle: float) -> bool: return not (x < 20.0 and angle < 120.0 and angle > 70.0))
	# The keel below, half in the sand.
	skin(frame, body, 200, 340, 8, plate, 0.0, 3)
	skin(frame, tail, 200, 340, 8, plate, 0.0, 4)
	# Where the back broke, only ribs are left.
	for x in [-40.0, -34.0, -28.0, -22.0, -16.0, -10.0, -5.0, 0.0, 5.0, 10.0, 16.0, 22.0, 28.0, 34.0, 40.0]:
		var bare: bool = absf(x) < 9.0
		var tall: float = 9.0 if absf(x) < 23.0 else remap(absf(x), 23.0, 40.0, 8.6, 7.4 if x > 0 else 4.2)
		var at := frame * Transform3D(Basis.IDENTITY, Vector3(x, 3.4 if absf(x) < 30.0 else (3.0 if x > 0.0 else 2.4), 0))
		arc(at, tall - 0.25, tall + 0.72, -20, 78 if x == 0.0 else (110 if x == 5.0 else 200), 0.55 if bare else 0.4, ribs, 0.7 if bare else 1.0, 14)
		if x == 0.0:
			arc(at, tall - 0.25, tall + 0.72, 200, 128, 0.55, ribs, 0.6, 8)
	# The deck.
	block(frame * Vector3(-25, -0.3, 0), Vector3(31, 0.6, 15.0), plate, 7)
	block(frame * Vector3(-3.5, -0.3, 0), Vector3(12.2, 0.6, 14.4), plate, 7)
	block(frame * Vector3(23.0, -0.3, 0), Vector3(35.0, 0.6, 15.6), plate, 7)
	block(frame * Vector3(4.2, -0.3, -4.2), Vector3(5.2, 0.6, 5.0), plate, 7)
	for x in range(-38, 40, 6):
		if absf(x - 4.0) > 4.0:
			block(frame * Vector3(x, 0.01, 0), Vector3(0.14, 0.03, 13.4), dark, 7, false)
	# Scavengers' way up, from the town side.
	var foot := on(1.0, -76.0)
	ramp(frame * Vector3(-3.0, 0.0, 7.2), 7, 5.0, 18.5, DAWN.y - foot.y + 0.4, weathered(Color(0.35, 0.22, 0.14), Color(0.25, 0.15, 0.1)))
	for i in 9:
		var t := i / 9.0
		bar(frame * Vector3(-5.5, -t * (DAWN.y - foot.y + 0.4) + 0.05, 7.4 + t * 18.0), frame * Vector3(-0.5, -t * (DAWN.y - foot.y + 0.4) + 0.05, 7.4 + t * 18.0), 0.1, dark)
	for side in [-5.6, -0.4]:
		bar(frame * Vector3(side, 1.1, 7.2), frame * Vector3(side, -5.0, 24.5), 0.07, steel)
		for i in 4:
			bar(frame * Vector3(side, -i * 1.9 - 0.2, 7.2 + i * 5.4), frame * Vector3(side, 1.1 - i * 1.9, 7.2 + i * 5.4), 0.08, steel)
	# Walls between the rooms, each with a way through.
	for x in [-13.0, -29.0, 13.0, 29.0]:
		for side in [-1.0, 1.0]:
			block(frame * Vector3(x, 2.6, side * 5.2), Vector3(0.35, 5.6, 7.4), plate, 7)
			block(frame * Vector3(x, 1.7, side * 1.6), Vector3(0.6, 3.6, 0.3), steel, 7, false)
		block(frame * Vector3(x, 4.4, 0), Vector3(0.35, 2.0, 3.4), plate, 7)
		block(frame * Vector3(x, 3.45, 0), Vector3(0.62, 0.12, 3.0), paint(CYAN if x < 0.0 else RED, 2.5), 7, false)
	# Bridge, in the bow: the captain's chair still looks at the ground it hit.
	for z in [-2.6, 0.0, 2.6]:
		prop("Prop_Desk_Medium", frame * Vector3(-36.0 + absf(z) * 0.5, 0, z), 97 + z * 6.0)
		art("Prop_Screen", pose(frame * Vector3(-36.0 + absf(z) * 0.5, 0.92, z), 97 + z * 6.0, 1.1))
	prop("Prop_Chair", frame * Vector3(-32.6, 0.25, 0), 97)
	tube(frame * Vector3(-32.6, 0, 0), 1.3, 0.25, steel, 0.9, true)
	art("Prop_HologramMap2", pose(frame * Vector3(-33.8, 0.9, -4.3), 20, 0.7))
	light(frame * Vector3(-35.0, 2.6, 0), CYAN, 2.6, 10.0)
	anchor("landmark_1", frame * Vector3(-31.0, 0.05, 2.6), 97)
	# Crew deck: pods along the walls. Most opened. One did not.
	for i in 4:
		for side in [-1.0, 1.0]:
			var pod := frame * Vector3(-26.6 + i * 3.4, 0, side * 6.0)
			art("Prop_Pod", pose(pod, 7 + (0 if side < 0 else 180)), Color(0.9, 0.75, 0.65))
			solid_round(pod, 0.9, 4.0)
	light(frame * Vector3(-21.5, 3.4, 0), Color(0.6, 0.85, 1.0), 2.0, 11.0)
	prop("Prop_Crate_Large", frame * Vector3(-15.6, 0, 3.0), 60)
	# Broken middle: sand, sky and cables.
	for spec in [[-7.0, 5.0, -4.0], [-3.0, 7.0, 2.0], [2.6, 6.4, -3.0], [7.0, 5.4, 3.4]]:
		cable(frame * Vector3(spec[0], spec[1] + 5.0, spec[2]), frame * Vector3(spec[0] + 2.0, spec[1] - 2.4, spec[2] + 1.0), 0.6, 0.08)
	light(frame * Vector3(2.0, -2.6, 2.5), Color(1.0, 0.6, 0.35), 1.5, 8.0)
	for spot in [[-9.0, -5.0, 20.0], [8.4, 4.8, 70.0]]:
		prop("Prop_Crate", frame * Vector3(spot[0], 0, spot[1]), spot[2], 1.0, Color(1.0, 0.8, 0.65))
	# Hold: somebody has been living here.
	prop("Prop_Crate_Large", frame * Vector3(17.5, 0, -5.2), 7)
	prop("Prop_Crate_Large", frame * Vector3(17.5, 1.5, -5.2), 12)
	prop("Prop_Crate_Tarp_Large", frame * Vector3(22.0, 0, -5.4), 7)
	prop("Prop_Barrel1", frame * Vector3(26.6, 0, 5.4))
	prop("Prop_Barrel1", frame * Vector3(25.7, 0, 5.9))
	_sail(frame * Vector3(17.6, 4.2, 2.6), frame * Vector3(17.6, 3.6, 6.8), Color(0.62, 0.3, 0.14))
	block(frame * Vector3(18.0, 0.2, 5.2), Vector3(2.1, 0.25, 0.95), clay, 7, false)
	light(frame * Vector3(20.5, 1.2, 4.2), Color(1.0, 0.5, 0.2), 2.2, 9.0)
	for i in 3:
		bar(frame * Vector3(20.5 + cos(i * 2.1) * 0.5, 0.05, 4.2 + sin(i * 2.1) * 0.5), frame * Vector3(20.5, 0.45, 4.2), 0.12, dark)
	ball(frame * Vector3(20.5, 0.16, 4.2), 0.24, paint(Color(1.0, 0.4, 0.1), 5.0))
	motes(frame * Vector3(20.5, 1.1, 4.2), Vector3(0.4, 1.0, 0.4), 16, Color(1.0, 0.5, 0.15, 0.9), 0.05, 0.8, 0.3, 4.0, 1.6)
	# Engines: a cold reactor, and the way down.
	tube(frame * Vector3(34.6, 0, 0), 2.0, 1.0, steel, 0.9)
	tube(frame * Vector3(34.6, 1.0, 0), 1.2, 4.2, paint(Color(0.9, 0.25, 0.1), 0.9), 1.0, true)
	for y in [1.6, 2.8, 4.0]:
		ring(frame * Vector3(34.6, y, 0), 1.6, 0.3, steel)
	tube(frame * Vector3(34.6, 5.2, 0), 2.0, 2.4, steel, 0.6, false)
	light(frame * Vector3(33.0, 2.6, 0), RED, 2.6, 11.0)
	hum("spaceEngineLow_001", frame * Vector3(34.6, 2, 0), -8.0, 28.0, 0.5)
	block(frame * Vector3(32.0, 0.06, 5.2), Vector3(1.8, 0.12, 1.8), steel, 7, false)
	block(frame * Vector3(32.0, 0.1, 5.2), Vector3(1.3, 0.12, 1.3), paint(Color(0.01, 0.01, 0.012)), 7, false)
	for z in [4.4, 6.0]:
		block(frame * Vector3(32.0, 0.14, z), Vector3(1.8, 0.05, 0.08), lamp_paint, 7, false)
	passage("DawnHatch", frame * Vector3(32.0, 0.7, 5.2), "Climb down to the lower hold", HOLD + Vector3(2.4, 0.15, 5.6), -90.0, Vector3(1.8, 1.4, 1.8))
	for z in [-4.6, 0.0, 4.6]:
		var nozzle := frame * Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(40.0, 3.4 + (2.6 if z == 0.0 else -0.4), z))
		job(func(data: Dictionary) -> void:
			for spec in [[2.6, 5.0, hull, 0.0], [2.2, 5.05, dark, 0.02]]:
				var cone := MeshInstance3D.new()
				cone.mesh = CylinderMesh.new()
				cone.mesh.bottom_radius = spec[0] * 0.7
				cone.mesh.top_radius = spec[0]
				cone.mesh.height = spec[1]
				cone.material_override = spec[2]
				cone.transform = nozzle * Transform3D(Basis.IDENTITY, Vector3(0, 2.2 + spec[3], 0))
				data.node.add_child(cone))
	skin(frame, [[40.0, 7.4, 8.4, 3.0], [40.6, 0.3, 0.3, 3.0]], 0, 360, 18, plate, 0.0, 5)
	# Fin, bridge tower and the name.
	block(frame * Vector3(30, 15.0, 0), Vector3(11, 7.0, 0.7), hull, 7, false, Vector3(0, 0, -24))
	block(frame * Vector3(-14, 13.4, -1.0), Vector3(9, 2.4, 6.0), hull, 7, false)
	block(frame * Vector3(-16.6, 13.8, -1.0), Vector3(4.0, 0.7, 6.1), paint(Color(0.05, 0.1, 0.12), 0.0, 0.6, 0.15), 7, false)
	sign_text("MERIDIAN DAWN", frame * Vector3(-24.5, 4.8, 10.55), 7, 1.7, Color(0.16, 0.13, 0.12), false)
	# What came off on the way down.
	for i in 14:
		var way := i * 2.4
		var spot := Vector2(DAWN.x, DAWN.z) + Vector2(cos(way) * (22.0 + i * 2.6), sin(way) * (13.0 + i * 0.7))
		if absf(spot.x) < 6.0 and spot.y > -92.0:
			continue
		art("Prop_WallBand_BrokenPlate", pose(on(spot.x, spot.y, 0.15), i * 77.0, 1.0 + (i % 3) * 0.5, Vector3(14, 0, 9)), Color(1.0, 0.75, 0.6))
	clear(-24, -100, 24)
	clear(4, -100, 24)
	clear(26, -104, 24)
	person("Dex Marlo", "M_Punk", on(4.6, -76.5), 20, "Scavenger", {"lines": [
		"Ramp is mine, but you can use it. Everything you carry out, you carry out. Everything you break, you explain.",
		"The front half still has lights. Nobody wired them. The back half has a hatch, and a ladder, and I do not go down the ladder.",
		"See the three small ones lying about? The Vane, the Ironside, the Solace. They fell in a line, like they were still in formation."]}, "Idle_Neutral")
	camp("DawnRaiders", on(52, -72, 0.4), ["raider", "raider_gunner", "raider", "raptor"], 5, 8.0)


func _lower_hold() -> void:
	zone("Hold", HOLD + Vector3(12, 2, 6), 70.0)
	var band := ["WallBand_Straight", "TopCables_Straight"]
	var broken := ["WallBand_Straight_Broken", "TopCables_Straight"]
	var pipes := ["WallPipe_Straight", "TopCables_Straight"]
	var wide := ["WallWideBand_Straight", "TopPlates_Straight"]
	room(HOLD, Vector2i(6, 3), ["Platform_DarkPlates", "Platform_Metal"], "Platform_DarkPlates", {
		"N": [pipes, broken, band, pipes, wide, wide], "S": [band, pipes, broken, band, wide, wide], "W": [pipes, band, pipes], "E": [wide, "door", wide]},
		Color(1.0, 0.82, 0.7), Color(0.7, 0.4, 0.32), 0.35)
	# The ladder.
	for z in [5.2, 6.8]:
		bar(HOLD + Vector3(0.7, 0, z), HOLD + Vector3(0.7, 5, z), 0.1, steel)
	for i in 11:
		bar(HOLD + Vector3(0.7, 0.3 + i * 0.44, 5.2), HOLD + Vector3(0.7, 0.3 + i * 0.44, 6.8), 0.07, steel)
	light(HOLD + Vector3(1.6, 4.0, 6), LAMP, 1.8, 7.0)
	passage("HoldLadder", HOLD + Vector3(0.75, 1.4, 6), "Climb up to the engine room", Transform3D(Basis(Vector3.UP, deg_to_rad(7.0)), DAWN) * Vector3(29.8, 0.15, 5.0), 90.0, Vector3(0.8, 2.6, 2.0))
	for spot in [["Prop_Crate_Large", 5.0, 1.4, 4.0], ["Prop_Crate", 7.8, 1.5, 20.0], ["Prop_Crate_Large", 6.0, 10.6, -3.0], ["Prop_Crate_Large", 10.4, 10.5, 8.0], ["Prop_Barrel1", 13.0, 1.2, 0.0], ["Prop_Barrel1", 13.8, 1.0, 0.0], ["Prop_Crate_Tarp", 9.0, 6.6, 33.0], ["Prop_Locker", 15.2, 11.5, 180.0]]:
		prop(spot[0], HOLD + Vector3(spot[1], 0, spot[2]), spot[3], 1.0, Color(1.0, 0.84, 0.72))
	light(HOLD + Vector3(9, 3.6, 4), RED, 1.6, 9.0)
	light(HOLD + Vector3(19, 3.6, 6), CYAN, 2.6, 11.0)
	block(HOLD + Vector3(9, 4.7, 4), Vector3(0.5, 0.14, 0.5), paint(RED, 4.0), 0, false)
	# The warm deck: one room that never went off, and what it was kept for.
	var warm := HOLD + Vector3(24.4, 0, 2)
	room(warm, Vector2i(2, 2), ["Platform_Simple", "Platform_CenterPlate"], "Platform_Simple2", {
		"N": [wide, wide], "S": [wide, wide], "W": [null, null], "E": [["WallWindow_Straight", "TopWindow_Straight"], ["WallWindow_Straight", "TopWindow_Straight"]]},
		Color.WHITE, Color(0.55, 0.85, 1.0), 0.7)
	for z in [0.0, 8.0]:
		solid(warm + Vector3(-0.2, 2.5, z), Vector3(0.4, 5, 4.4) if z == 0.0 else Vector3(0.4, 5, 4.4))
	block(warm + Vector3(9.6, 2.5, 4), Vector3(0.4, 8, 14), weathered(Color(0.3, 0.17, 0.12), Color(0.2, 0.11, 0.08)), 0, false)
	art("Prop_Teleporter", pose(warm + Vector3(4.6, 0, 4), 0, 0.9))
	solid_round(warm + Vector3(4.6, 0, 4), 1.6, 0.3)
	ball(warm + Vector3(4.6, 2.3, 4), 0.55, paint(Color(0.75, 0.95, 1.0), 3.0))
	job(func(data: Dictionary) -> void:
		for spec in [[1.0, 11.0, 30.0], [1.35, -17.0, -50.0]]:
			var hoop := MeshInstance3D.new()
			hoop.mesh = TorusMesh.new()
			hoop.mesh.outer_radius = spec[0]
			hoop.mesh.inner_radius = spec[0] - 0.07
			hoop.material_override = steel
			hoop.position = warm + Vector3(4.6, 2.3, 4)
			hoop.rotation_degrees.z = spec[2]
			data.node.add_child(hoop)
			sway(hoop, spec[1]))
	light(warm + Vector3(4.6, 2.6, 4), CYAN, 3.4, 10.0, true)
	hum("forceField_000", warm + Vector3(4.6, 2, 4), -8.0, 22.0, 0.55)
	motes(warm + Vector3(4, 2.4, 4), Vector3(7, 4, 7), 40, Color(0.6, 0.95, 1.0, 0.8), 0.05, 0.2, 0.2, 2.5, 6.0)
	sign_text("IF THE VOICES STOP, KEEP THIS WARM.", warm + Vector3(4.0, 3.5, 0.32), 0, 0.27, Color(0.75, 0.95, 1.0))
	anchor("terminal_2", warm + Vector3(1.6, 0, 1.6), 90)
	cache("CaptainsChest", warm + Vector3(6.6, 0, 6.6), -135, "Open the captain's chest", [["steel_component", 6], ["circuit_board", 4], ["copper_coil", 3], ["repair_kit", 2], ["ammo_rifle", 30]])
	motes(HOLD + Vector3(10, 2.5, 6), Vector3(20, 4, 11), 50, Color(0.9, 0.7, 0.55, 0.35), 0.05, 0.02, 0.1, 0.8, 9.0)


# --- three wrecks and the vault ----------------------------------------------------------------

func _wrecks() -> void:
	var burnt := Color(0.62, 0.42, 0.32)
	for spec in [["Vane", "Omen", Vector2(74, -46), 2.0, 40.0, Vector3(13, 0, 9), 1.2, "rus_vane", Vector2(-9.5, 7.0)],
			["Ironside", "Imperial", Vector2(70, -92), 1.9, 115.0, Vector3(6, 0, -13), 1.0, "rus_iron", Vector2(-11.0, 8.0)],
			["Solace", "Executioner", Vector2(-66, -92), 2.1, -60.0, Vector3(-10, 0, 11), 1.8, "rus_solace", Vector2(9.5, 9.0)]]:
		var middle: Vector2 = spec[2]
		zone(spec[0], Vector3(middle.x, 2, middle.y), 210.0)
		var at := on(middle.x, middle.y, spec[6])
		art(spec[1], pose(at, spec[4], spec[3], spec[5]), burnt)
		solid(at + Vector3(0, 0.8, 0), Vector3(5.0, 5.4, 13.0) * (Vector3(1, 1, 1) if spec[0] != "Ironside" else Vector3(1.7, 1.0, 2.2)), spec[4], spec[5])
		var stone := weathered(Color(0.55, 0.3, 0.18), Color(0.62, 0.38, 0.23))
		for i in 7:
			var way := TAU * i / 7.0 + 0.4
			var mound := middle + Vector2(cos(way), sin(way)) * 6.0
			job(func(data: Dictionary) -> void: _shape(data, "ball", stone, Transform3D(Basis.from_scale(Vector3(3.4, 1.1, 3.0)), on(mound.x, mound.y, -0.25))))
		var spot: Vector2 = middle + spec[8]
		var foot := on(spot.x, spot.y)
		anchor(spec[7], foot, 0)
		light(foot + Vector3(1.4, 2.6, 1.0), RED, 2.0, 9.0)
		tube(on(spot.x + 2.4, spot.y + 1.8), 0.08, 2.8, steel, 1.0, false, 8)
		ball(on(spot.x + 2.4, spot.y + 1.8, 2.9), 0.15, paint(RED, 6.0))
		motes(at + Vector3(0, 5.0, 0), Vector3(3, 4, 3), 22, Color(0.2, 0.16, 0.14, 0.3), 2.4, 1.0, 0.4, 0.0, 6.0)
		clear(middle.x, middle.y, 16)
	anchor("secret_1", on(88, -52), 90)
	resource("scrap_pile", on(60, -40), 30)
	resource("scrap_pile", on(82, -84), 80)
	resource("scrap_pile", on(-54, -86), 10)


func _vault() -> void:
	zone("Vault", Vector3(VAULT.x, 6, VAULT.y), 230.0)
	var concrete := weathered(Color(0.42, 0.35, 0.3), Color(0.32, 0.22, 0.17), 0.0, 0.95, 0.12)
	var y := maxf(on(VAULT.x - 7, VAULT.y + 1).y, on(VAULT.x + 7, VAULT.y + 1).y) + 0.35
	var middle := Vector3(VAULT.x, y, VAULT.y)
	block(middle + Vector3(0, -3.0, -0.5), Vector3(18, 6.0, 17), concrete)
	var down := on(VAULT.x, VAULT.y + 18.0)
	ramp(middle + Vector3(0, 0, 8.0), 0, 8.0, 11.0, maxf(y - down.y, 0.6) + 0.3, concrete)
	# The face, with a round door that has rolled aside.
	for side in [-1.0, 1.0]:
		block(middle + Vector3(side * 6.0, 4.2, -5.0), Vector3(7.6, 9.6, 7.0), concrete)
		block(middle + Vector3(side * 8.6, 3.4, 0.4), Vector3(1.3, 6.8, 6.0), concrete, 0, true, Vector3(0, 0, side * 4.0))
		block(middle + Vector3(side * 3.0, 2.9, -1.35), Vector3(0.18, 4.0, 0.2), paint(CYAN, 3.5), 0, false)
	block(middle + Vector3(0, 7.2, -5.0), Vector3(20, 4.6, 7.6), concrete)
	block(middle + Vector3(0, 2.5, -8.6), Vector3(6, 7, 0.6), concrete)
	ring(middle + Vector3(0, 2.4, -1.4), 3.0, 0.5, steel, Vector3(90, 0, 0))
	for i in 12:
		var way := TAU * i / 12.0
		ball(middle + Vector3(cos(way) * 2.75, 2.4 + sin(way) * 2.75, -1.1), 0.13, paint(RED if i % 4 else CYAN, 3.0))
	sign_text("FLEET VAULT", middle + Vector3(0, 7.2, -1.12), 0, 1.0, Color(1.0, 0.75, 0.5))
	light(middle + Vector3(0, 4.2, 1.6), CYAN, 2.4, 12.0)
	light(middle + Vector3(0, 3.0, -5.5), RED, 2.8, 8.0)
	hum("spaceEngineLow_002", middle + Vector3(0, 2, -4), -6.0, 40.0, 0.5)
	anchor("rus_lock", middle + Vector3(0, 0, 0.6), 180)
	anchor("rus_shard", middle + Vector3(0, 0, -5.6), 180)
	anchor("vault", middle + Vector3(4.4, 0, 1.6), 180)
	clear(VAULT.x, VAULT.y, 18)
	clear(-80, -18, 14)
	# Its keeper has walked the same circle for forty years.
	track([Vector2(-68, -20), Vector2(-78, -10), Vector2(-90, -16), Vector2(-86, -27), Vector2(-74, -28), Vector2(-68, -20)], 4.0, Color(0.32, 0.18, 0.12, 0.8))
	for spot in [[-66, -34, 0.0], [-98, -14, 60.0]]:
		stand("Prop_Crate_Large", spot[0], spot[1], spot[2], 1.3, Color(1.0, 0.8, 0.68))
	camp("VaultKeeper", on(-79, -19, 0.4), ["mech_siege:boss:calm"], 6, 4.0, 420.0)


# --- further out -------------------------------------------------------------------------------

## Whatever it was, it died facing the well.
func _bones() -> void:
	zone("Bones", Vector3(BONES.x, 0, BONES.y), 230.0)
	var turn := Basis(Vector3.UP, deg_to_rad(62.0))
	var last := Vector3.INF
	for i in 12:
		var far := -20.0 + i * 4.0
		var flat := Vector3(BONES.x, 0, BONES.y) + turn * Vector3(far, 0, 0)
		var size := 6.4 * sin(PI * (i + 1.6) / 14.0) + 1.0
		var ground := on(flat.x, flat.z)
		var spine := ground
		spine.y = lerpf(on(BONES.x - 20.0 * turn.x.x, BONES.y - 20.0 * turn.x.z).y, on(BONES.x + 24.0 * turn.x.x, BONES.y + 24.0 * turn.x.z).y, i / 11.0) + size * 0.9 - 0.4
		var tall := maxf(spine.y - ground.y, 2.5)
		ball(spine, 0.75, bone)
		block(spine + Vector3(0, 0.9, 0), Vector3(0.35, 1.7, 0.5), bone, 62, false, Vector3(0, 0, -20))
		if last != Vector3.INF:
			bar(last, spine, 0.7, bone)
		last = spine
		if i == 4 or i == 9:
			continue # long since fallen
		for side in [-1.0, 1.0]:
			var frame := Transform3D(turn * Basis.from_scale(Vector3(1, 1, side)), ground - Vector3(0, 0.6, 0))
			arc(frame, tall + 0.6, size, 88, 6, 0.55, bone, 0.45, 9)
			solid(frame * Vector3(0, 1.0, size * 0.99), Vector3(0.7, 3.2, 0.9), 62)
	# The skull, open enough to walk through.
	var brow := Vector3(BONES.x, 0, BONES.y) + turn * Vector3(33.0, 0, 0)
	var skull := Transform3D(turn, on(brow.x, brow.z, 0.8))
	skin(skull, [[-6.0, 1.8, 1.8, 2.0], [-4.0, 3.4, 3.6, 1.6], [-1.0, 4.2, 4.2, 1.2], [2.0, 3.9, 3.9, 0.9], [5.0, 2.7, 3.0, 0.7], [8.5, 1.6, 2.2, 0.5], [11.0, 0.7, 1.3, 0.3]], -4, 184, 14, bone, 0.0, 2,
		func(x: float, angle: float) -> bool: return not (x > 0.0 and x < 4.0 and (absf(angle - 38.0) < 15.0 or absf(angle - 142.0) < 15.0)) and not (x > -3.0 and x < 0.0 and angle < 24.0))
	for side in [-1.0, 1.0]:
		arc(skull * Transform3D(Basis.from_euler(Vector3(0, PI * 0.5 * side, 0)), Vector3(7.0, 0.4, side * 2.6)), 3.2, 5.0, -10, 70, 0.45, bone, 0.15, 8)
	light(skull * Vector3(-0.5, 2.0, 0), LAMP, 1.8, 8.0)
	# Somebody camps in the ribs.
	var tent := on(-116, 24)
	for side in [-1.0, 1.0]:
		block(tent + Basis(Vector3.UP, 0.6) * Vector3(side * 1.1, 1.1, 0), Vector3(0.06, 3.0, 4.0), paint(Color(0.55, 0.2, 0.12)), rad_to_deg(0.6), true, Vector3(0, 0, side * 42.0))
	light(tent + Vector3(0, 0.8, 0), LAMP, 1.4, 5.0)
	cache("CardPlayersBox", on(-119.5, 28.5), 120, "Open the box under the cards", [["ration_pack", 4], ["copper_wire", 14], ["ammo_ball", 30], ["fastener", 10]])
	anchor("secret_2", on(-111, 20), 60)
	anchor("landmark_2", on(-92, 18), 90)
	person("Wick", "F_Punk", on(-108.5, 25.5), -100, "Bone reader", {"lines": [
		"Sit in the ribs when the wind is up and you can hear it breathe. I know it is the wind. I said what I said.",
		"No other bones like it, not on this world, not on the others. It did not come from here. It came to here.",
		"Follow the nose. It points at Sandgate, straight at the well, to the metre. I paced it."]}, "Idle")
	clear(BONES.x, BONES.y, 26)
	clear(brow.x, brow.z, 13)
	motes(Vector3(BONES.x, -3, BONES.y), Vector3(50, 5, 50), 70, Color(0.95, 0.8, 0.65, 0.35), 0.06, 0.05, 0.9, 0.9, 8.0)


func _ridge_and_beacon() -> void:
	zone("Ridge", Vector3(104, 10, -30), 300.0)
	turbine(100, -34, 15.0, 7.0, -110, 5.0)
	turbine(110, -18, 17.0, 7.5, -110, 6.2)
	turbine(97, -10, 13.0, 6.5, -110, 4.6)
	turbine(108, -60, 16.0, 7.0, -110, 5.6)
	for spot in [[100, -34], [110, -18], [97, -10], [108, -60]]:
		clear(spot[0], spot[1], 5)
	# The twelfth ship left one thing behind before it turned round.
	zone("Beacon", Vector3(54, 8, 106), 200.0)
	var foot := on(54, 106)
	tube(foot - Vector3(0, 1.4, 0), 3.0, 1.8, clay, 0.85, true, 8)
	for i in 3:
		var way := TAU * i / 3.0
		bar(foot + Vector3(cos(way) * 1.8, 0.3, sin(way) * 1.8), foot + Vector3(0, 7.0, 0), 0.2, hull)
	solid_round(foot, 1.2, 4.0)
	ball(foot + Vector3(0, 7.2, 0), 0.4, paint(CYAN, 5.0))
	light(foot + Vector3(0, 6.4, 0), CYAN, 3.0, 16.0)
	for i in 11:
		var way := TAU * i / 11.0
		var spot := Vector2(54, 106) + Vector2(cos(way), sin(way)) * 6.5
		art("Rock_4", pose(on(spot.x, spot.y, -0.2), i * 50.0, 0.4))
		light(on(spot.x, spot.y, 0.6), LAMP, 0.5, 2.5)
	sign_text("ELEVEN", foot + Vector3(0, 1.0, 3.1), 0, 0.4, CYAN)
	cache("TwelfthShipsBox", on(57.5, 103.0), 60, "Open the weathered box", [["hunting_rifle", 1], ["ammo_rifle", 24], ["steel_component", 3]])
	anchor("secret_3", on(50.8, 108.5), 200)
	clear(54, 106, 10)
	camp("DunePack", on(84, 70, 0.4), ["raptor", "raptor", "raptor:elite"], 6, 8.0)


# --- The Cistern -------------------------------------------------------------------------------

func _dig() -> Cavern:
	var cave := Cavern.new(WELL, 512)
	cave.rough = 0.5
	cave.domes = [[Vector2(0, 0), 19.0, 14.0], [Vector2(-31, -9), 9.0, 7.0], [Vector2(10, 34), 11.0, 9.0], [Vector2(32, -14), 7.0, 5.5]]
	cave.tunnels = [[Vector2(0, 0), Vector2(-31, -9), 2.4, 4.0], [Vector2(0, 0), Vector2(6, 22), 2.6, 4.4], [Vector2(6, 22), Vector2(10, 34), 2.6, 4.4], [Vector2(0, 0), Vector2(32, -14), 1.8, 3.2]]
	cave.pools = [[Vector2(0, -4), 13.0, 2.6]]
	return cave


func _cistern() -> void:
	zone("Cistern", WELL, 90.0)
	var cave := under
	cavern(cave, {"rock": Color(0.56, 0.36, 0.25), "dark": Color(0.25, 0.14, 0.11), "dust": Color(0.6, 0.4, 0.27), "vein_color": CYAN, "vein": 0.5}, Color(0.62, 0.7, 0.75), 1.1)
	water(WELL + Vector3(0, -0.75, -4), 12.6, Color(0.03, 0.36, 0.42, 0.72), 0.25)
	light(WELL + Vector3(0, 1.4, -5), CYAN, 5.0, 20.0)
	# The well mouth, a long way up, and the rungs.
	var land := cave.on(1.5, 7.2)
	for x in [-0.45, 0.45]:
		bar(land + Vector3(x, 0, 0), land + Vector3(x, 12.0, 0), 0.09, steel)
	for i in 26:
		bar(land + Vector3(-0.45, 0.3 + i * 0.45, 0), land + Vector3(0.45, 0.3 + i * 0.45, 0), 0.06, steel)
	passage("WellRungs", land + Vector3(0, 1.4, 0.1), "Climb up to Sandgate", Vector3(3.6, 0.3, -31.6), 180.0, Vector3(1.4, 2.6, 0.8))
	job(func(data: Dictionary) -> void:
		var beam := SpotLight3D.new()
		beam.position = WELL + Vector3(1, 12.5, 2)
		beam.rotation_degrees = Vector3(-90, 0, 0)
		beam.light_color = Color(1.0, 0.78, 0.55)
		beam.light_energy = 8.0
		beam.spot_range = 18.0
		beam.spot_angle = 22.0
		beam.shadow_enabled = true
		data.node.add_child(beam))
	motes(WELL + Vector3(1, 6, 2), Vector3(4, 11, 4), 60, Color(1.0, 0.85, 0.65, 0.5), 0.05, -0.1, 0.15, 1.5, 8.0)
	# Pillars that nobody living has cut.
	var stone := weathered(Color(0.3, 0.24, 0.22), Color(0.42, 0.3, 0.24), 0.0, 0.85, 0.2)
	for i in 8:
		var way := TAU * i / 8.0 + 0.2
		var at := Vector2(cos(way), sin(way)) * 14.6 + Vector2(0, -1)
		if at.distance_to(Vector2(1.5, 7.2)) < 4.0 or absf(angle_difference(way, PI * 0.42)) < 0.3:
			continue
		var foot := cave.on(at.x, at.y, -0.4)
		tube(foot, 1.0, 9.5, stone, 0.85, true, 6)
		tube(foot, 1.5, 0.9, stone, 0.9, true, 6)
		for y in [2.2, 3.0]:
			ring(foot + Vector3(0, y, 0), 1.0, 0.1, paint(CYAN, 3.0))
		if i % 2 == 0:
			light(foot + Vector3(-cos(way), 2.6, -sin(way)) * Vector3(1.6, 1, 1.6), CYAN, 1.6, 7.0)
	# An island of steps in the water, for looking at.
	for i in 3:
		tube(WELL + Vector3(0, -3.4 + i * 0.35, -5), 4.6 - i * 1.2, 2.9, stone, 1.0, true, 6)
	ring(WELL + Vector3(0, 2.6, -5), 1.8, 0.12, paint(Color(0.7, 0.95, 1.0), 3.5), Vector3(90, 0, 0))
	hum("forceField_003", WELL + Vector3(0, 1, -5), -10.0, 34.0, 0.4)
	motes(WELL + Vector3(0, 1.4, -4), Vector3(22, 3, 20), 70, Color(0.45, 0.9, 1.0, 0.7), 0.06, 0.15, 0.2, 2.2, 7.0)
	# West: the first settlers' store. South: a wall of names. East: a crack with something in it.
	for spot in [["Prop_Barrel1", -33.0, -13.5, 0.0], ["Prop_Barrel1", -32.0, -14.0, 0.0], ["Prop_Crate_Tarp", -36.0, -9.5, 20.0], ["Prop_Shelves_WideShort", -28.0, -14.0, 10.0]]:
		prop(spot[0], cave.on(spot[1], spot[2]), spot[3])
	light(cave.on(-31, -9, 3.0), LAMP, 2.0, 10.0)
	resource("copper_deposit", cave.on(-36.5, -4.5), 30)
	resource("copper_deposit", cave.on(-29.0, -3.0), 130)
	resource("copper_deposit", cave.on(-25.8, -13.0), 230)
	var mural := cave.on(10, 39.8)
	block(mural + Vector3(0, 2.4, 0.6), Vector3(9.0, 5.4, 0.7), stone)
	for i in 5:
		ring(mural + Vector3(-3.2 + i * 1.6, 3.4 + 0.5 * sin(i * 1.9), 0.2), 0.55, 0.07, paint(CYAN if i != 1 else Color(0.25, 0.2, 0.2), 3.0), Vector3(90, 0, 0))
		if i:
			bar(mural + Vector3(-3.2 + i * 1.6, 3.4 + 0.5 * sin(i * 1.9), 0.2), mural + Vector3(-4.8 + i * 1.6, 3.4 + 0.5 * sin((i - 1) * 1.9), 0.2), 0.05, paint(CYAN, 2.0))
	sign_text("FIVE LAMPS. ONE HAS GONE OUT.", mural + Vector3(0, 1.5, 0.2), 180, 0.3, Color(0.7, 0.95, 1.0))
	light(mural + Vector3(0, 3.0, -2.6), CYAN, 2.4, 9.0)
	anchor("landmark_3", cave.on(10, 35.5), 180)
	crystals(cave.on(35, -17), 6, 2.2, RED, 1.4, 5)
	crystals(cave.on(36, -11.5), 5, 1.5, Color(1.0, 0.45, 0.2), 1.3, 7)
	cache("DrownedPack", cave.on(33.0, -13.5), -70, "Open the soaked pack", [["copper_coil", 2], ["circuit_board", 3], ["ration_pack", 2], ["iron_plate", 8]])
	camp("CisternBrood", cave.on(9, 32, 0.3), ["skitter", "skitter", "skitter:elite"], 5, 5.0)


# --- The twelfth ship --------------------------------------------------------------------------

## The beacon says eleven. The twelfth did not go far: it came down here, and the dune closed over it.
func _twelfth() -> void:
	zone("TwelfthFin", Vector3(FIN.x, 2, FIN.y), 170.0)
	var ground := on(FIN.x, FIN.y)
	clear(FIN.x, FIN.y, 11.0)
	# All that shows is the end of a tail and a hatch the wind keeps clean.
	for spec in [[Vector3(0, 0.2, 4.6), 5.2, 0.0], [Vector3(-3.4, -0.4, 4.0), 3.0, 38.0], [Vector3(3.4, -0.4, 4.0), 3.0, -38.0]]:
		var root_at: Vector3 = ground + spec[0]
		block(root_at + Vector3(0, spec[1] * 0.42, 0.4), Vector3(0.35, spec[1], 2.6), hull, 0, true, Vector3(18, 0, spec[2]))
		block(root_at + Vector3(0, spec[1] * 0.42, -1.0), Vector3(0.4, spec[1] * 0.9, 0.2), plate, 0, false, Vector3(18, 0, spec[2]))
	skin(Transform3D(Basis(Vector3.UP, PI * 0.5), ground + Vector3(0, -1.9, 7.0)), [[0.0, 0.8, 1.2, 0.0], [2.5, 2.0, 2.8, 0.0], [6.0, 2.9, 3.9, -0.1], [8.2, 3.1, 4.2, -0.5]], 0, 180, 14, hull, 0.0, 12)
	var hatch := ground + Vector3(0, 0, -2.4)
	block(hatch + Vector3(0, 1.1, 0.7), Vector3(2.6, 2.6, 1.2), plate)
	block(hatch + Vector3(0, 1.1, 0.06), Vector3(1.6, 2.0, 0.1), steel, 0, false)
	ring(hatch + Vector3(0, 1.2, -0.02), 0.34, 0.09, lamp_paint, Vector3(90, 0, 0))
	light(hatch + Vector3(0, 1.8, -1.0), LAMP, 1.0, 5.0)
	sign_text("12", ground + Vector3(-0.25, 3.0, 4.4), -90, 1.0, Color(0.95, 0.9, 0.82), false)
	passage("TwelfthHatch", hatch + Vector3(0, 1.1, -0.1), "Turn the wheel on the buried hatch", TWELFTH + Vector3(2.0, 0.15, 2.6), -90.0, Vector3(1.8, 2.2, 0.8))

	zone("Twelfth", TWELFTH + Vector3(8, 2, 6), 48.0)
	var white := Color(1.0, 0.97, 0.92)
	var padded := ["WallPadded_Straight", "TopPadded_Flat_Straight"]
	var flat := ["WallAstra_Straight_Flat", "TopPlastic_Straight"]
	var glazed := ["WallWindow_Straight", "TopWindow_Straight"]
	var warm := Color(1.0, 0.86, 0.68)
	# The mess: laid for nine, never sat down to.
	room(TWELFTH, Vector2i(4, 3), ["Platform_Simple", "Platform_CenterPlate"], "Platform_Simple2", {
		"N": [padded, flat, padded, padded], "S": [padded, flat, flat, padded], "W": [padded, "door", padded], "E": [flat, "door", flat]}, white, warm, 0.75)
	var garden := TWELFTH + Vector3(16.4, 0, 0)
	room(garden, Vector2i(3, 3), ["Platform_Metal2"], "Platform_Simple2", {
		"N": [padded, flat, padded], "S": [padded, flat, padded], "W": [null, null, null], "E": [glazed, glazed, glazed]}, white, Color(0.8, 0.55, 1.0), 0.7)
	var bridge := TWELFTH + Vector3(-8.4, 0, 2)
	room(bridge, Vector2i(2, 2), ["Platform_DarkPlates"], "Platform_DarkPlates", {
		"N": [flat, flat], "S": [flat, flat], "W": [glazed, glazed], "E": [null, null]}, white, Color(0.5, 0.75, 1.0), 0.6)
	for x in [-0.2, 16.2]:
		block(TWELFTH + Vector3(x, 0.01, 6), Vector3(0.6, 0.04, 4), steel, 0, false)
	# Sand against every window, and a dark skin behind the wall pieces.
	var sand := weathered(Color(0.62, 0.34, 0.2), Color(0.5, 0.25, 0.14), 0.0, 1.0, 0.2)
	block(garden + Vector3(12.7, 2.2, 6), Vector3(0.6, 7, 14), sand, 0, false)
	block(bridge + Vector3(-0.7, 2.2, 4), Vector3(0.6, 7, 10), sand, 0, false)
	for spec in [[TWELFTH + Vector3(10.3, 2.5, -0.95), Vector3(40, 8, 0.2)], [TWELFTH + Vector3(10.3, 2.5, 12.95), Vector3(40, 8, 0.2)], [TWELFTH + Vector3(10.3, 6.2, 6), Vector3(40, 0.2, 15)]]:
		block(spec[0], spec[1], dark, 0, false)
	# Way out.
	block(TWELFTH + Vector3(2.0, 1.3, 0.42), Vector3(1.6, 2.4, 0.12), steel, 0, false)
	ring(TWELFTH + Vector3(2.0, 1.4, 0.5), 0.34, 0.09, lamp_paint, Vector3(90, 0, 0))
	passage("TwelfthOut", TWELFTH + Vector3(2.0, 1.3, 0.6), "Climb out into the sun", hatch + Vector3(0, 0.4, -2.2), 0.0, Vector3(1.8, 2.4, 0.8))
	# Table for nine.
	for x in [6.4, 10.4]:
		prop("Prop_Desk_Large", TWELFTH + Vector3(x, 0, 6), 0, 1.0, white)
	var cloth := paint(Color(0.55, 0.16, 0.12))
	block(TWELFTH + Vector3(8.4, 1.02, 6), Vector3(7.7, 0.02, 0.6), cloth, 0, false)
	var china := paint(Color(0.92, 0.92, 0.88), 0.0, 0.1, 0.25)
	for i in 9:
		var side := -1.0 if i < 4 else 1.0
		var x := 5.4 + i * 2.0 if i < 4 else 5.0 + (i - 4) * 1.7
		var seat := TWELFTH + Vector3(x, 0, 6 + side * 1.75)
		prop("Prop_Chair", seat, 0.0 if side < 0 else 180.0, 1.0, white)
		tube(TWELFTH + Vector3(x, 1.01, 6 + side * 0.66), 0.19, 0.025, china, 1.25, false, 20)
		art("Prop_Mug", pose(TWELFTH + Vector3(x + 0.34, 1.01, 6 + side * 0.55), i * 47.0))
	for x in [6.4, 8.4, 10.4]:
		ball(TWELFTH + Vector3(x, 3.1, 6), 0.2, paint(LAMP, 4.0))
		bar(TWELFTH + Vector3(x, 3.2, 6), TWELFTH + Vector3(x, 4.95, 6), 0.03, dark)
	light(TWELFTH + Vector3(7.4, 3.15, 6), LAMP, 4.0, 12.0, true)
	light(TWELFTH + Vector3(2.4, 3.6, 9), warm, 1.6, 8.0)
	sign_text("WE HEARD ELEVEN SHIPS STOP TALKING.", TWELFTH + Vector3(8.0, 3.0, 0.34), 0, 0.26, Color(1.0, 0.9, 0.7))
	sign_text("SO WE DID TOO.", TWELFTH + Vector3(8.0, 2.55, 0.34), 0, 0.26, Color(1.0, 0.9, 0.7))
	for spec in [["Prop_Shelves_WideTall", 14.4, 11.4, 180.0], ["Prop_Shelves_WideTall", 12.2, 11.4, 180.0], ["Prop_Locker", 0.7, 10.6, 90.0], ["Prop_Locker", 0.7, 9.4, 90.0], ["Prop_Barrel2_Closed", 15.2, 1.2, 0.0]]:
		prop(spec[0], TWELFTH + Vector3(spec[1], 0, spec[2]), spec[3], 1.0, white)
	# The garden did not stop when they did.
	var soil := weathered(Color(0.2, 0.12, 0.08), Color(0.3, 0.19, 0.12), 0.0, 1.0, 0.4)
	for z in [2.0, 10.0]:
		block(garden + Vector3(6, 0.3, z), Vector3(10.4, 0.6, 2.8), soil)
		var grow := paint(Color(0.85, 0.5, 1.0), 4.0)
		block(garden + Vector3(6, 4.7, z), Vector3(9.0, 0.1, 0.35), grow, 0, false)
		light(garden + Vector3(3.4, 3.9, z), Color(0.85, 0.55, 1.0), 3.0, 8.0)
		light(garden + Vector3(8.8, 3.9, z), Color(0.85, 0.55, 1.0), 3.0, 8.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 34:
		var z := 2.0 if i % 2 else 10.0
		var plant: String = ["Grass_1", "Bush_1", "Plant_1", "Grass_2", "Plant_2", "Bush_2", "Plant_3", "Grass_3"][i % 8]
		art(plant, pose(garden + Vector3(1.2 + (i / 2) * 0.58, 0.58, z + rng.randf_range(-1.0, 1.0)), rng.randf() * 360.0, rng.randf_range(0.35, 0.75)))
	art("Tree_Blob_2", pose(garden + Vector3(8.6, 0.5, 10.2), 40, 0.42))
	art("Tree_Light_1", pose(garden + Vector3(4.2, 0.5, 1.6), 120, 0.42))
	motes(garden + Vector3(6, 2.4, 6), Vector3(11, 4, 11), 60, Color(0.95, 0.85, 1.0, 0.7), 0.045, 0.06, 0.2, 1.6, 9.0)
	# The bridge, looking out at the inside of a dune.
	prop("Prop_Desk_Large", bridge + Vector3(1.6, 0, 4), 90, 1.0, white)
	for z in [2.6, 5.4]:
		prop("Prop_Chair", bridge + Vector3(3.2, 0, z), -90)
	art("Prop_HologramMap1", pose(bridge + Vector3(1.6, 1.0, 4), 90, 0.8), Color.WHITE, 1.5)
	prop("Prop_Computer", bridge + Vector3(5.0, 0, 0.9), 0, 1.0, white)
	light(bridge + Vector3(3, 2.8, 4), CYAN, 2.6, 9.0)
	sign_text("DAYS DOWN   14 611", bridge + Vector3(4.0, 3.2, 7.62), 180, 0.34, CYAN)
	hum("spaceEngineLow_003", TWELFTH + Vector3(8, 2, 6), -14.0, 40.0, 0.6)
	anchor("rus_twelfth", bridge + Vector3(5.2, 0, 5.6), 90)
	cache("TwelfthLedger", garden + Vector3(10.8, 0, 6.0), -90, "Open the seed locker", [["ration_pack", 6], ["circuit_board", 5], ["steel_component", 6], ["repair_kit", 2], ["copper_coil", 4]])
	person("Isolde Marr", "F_Casual", TWELFTH + Vector3(13.6, 0, 3.0), 60, "The tenth", {"lines": [
		"Oh. You turned the wheel. Nobody has turned the wheel. Please wipe your boots.",
		"My grandmother laid that table the night they came down. Then the radio went quiet, one ship at a time, and nobody was hungry. We dust it. We do not sit.",
		"They lit the beacon for the other eleven and told the town that we had turned back. It was easier than being asked what we heard.",
		"What did they hear? Counting. It was a voice counting ships. It got to eleven."]}, "Idle_Neutral")


# --- life ----------------------------------------------------------------------------------------

func _life() -> void:
	walker("F_Casual", [[-7.0, -21.0, 6, "Interact", 45], [7.0, -21.0, 5, "Interact", -45], [7.0, -35.0, 7, "Interact", -135], [-7.0, -35.0, 5, "Interact", 135]])
	walker("M_Worker", [[-2.0, 10.0, 8], [-2.0, -14.0], [3.0, -28.0, 4], [2.0, -58.0, 9, "Idle_Neutral", 0], [3.0, -26.5], [2.0, -14.0]], 1.1)
	walker("M_Adventurer", [[-11.0, -15.0, 9, "Interact", -45], [-29.5, -21.3], [-29.5, -36.8], [-28.0, -40.0, 8], [-10.5, -36.8], [-9.0, -33.0, 5], [-11.0, -18.3], [-11.5, -16.8]])
	walker("F_Punk", [[14.0, 10.0, 5], [40.0, 12.0, 12, "Idle_Neutral", 180], [13.5, 3.0], [9.0, 1.5], [6.0, 2.0, 7, "Wave"], [10.0, 1.5], [14.5, 3.0], [15.0, 5.5]], 1.15)
	walker("M_Casual_Hoodie", [[30.0, -28.0, 9], [27.3, -26.3], [10.8, -26.3, 5], [-11.2, -21.3], [-29.7, -21.3], [-30.0, -30.0, 10], [-29.7, -21.3], [16.8, -21.8], [28.3, -26.8]], 0.85)
	var shell := Color(0.5, 0.26, 0.15)
	critters("shell", 26, 0, 5, 14.0, shell, Color(0.2, 0.42, 0.42), 0.7, 0.8, 5.5)
	critters("shell", -48, 30, 6, 16.0, shell, Color(0.62, 0.5, 0.3), 1.0, 0.7, 5.0)
	critters("shell", -60, -60, 5, 16.0, shell, Color(0.2, 0.42, 0.42), 1.3, 0.6, 4.5)
	critters("shell", 60, 70, 6, 20.0, shell, Color(0.62, 0.5, 0.3), 1.0, 0.7, 5.0)
	flock(Vector3(-40, 46, -70), 9, 42.0, 1.5, Color(0.16, 0.08, 0.06), "kite", 8.0, 4.0)
	flock(Vector3(60, 38, 30), 6, 34.0, 1.3, Color(0.2, 0.1, 0.07), "kite", 7.0, 4.0)
	flight("Dispatcher", Vector3(-420, 90, -160), Vector3(420, 105, 90), 230.0, 27.0, 60.0, 3.0)
	flight("Spitfire", Vector3(330, 65, 260), Vector3(-330, 80, -240), 150.0, 11.0, 10.0, 2.0)
	sky = {"sound": "wind", "every": 600.0, "lasts": 170.0, "wind": Vector3(17, 0.4, 6), "color": Color(0.9, 0.58, 0.34, 0.5), "grains": 1500, "grain": Vector2(0.03, 0.8), "thick": 11.0}


# --- the south-east: the worm and the woman who counts it ------------------------------------------

func _lookout() -> void:
	zone("Lookout", Vector3(LOOKOUT.x, 8, LOOKOUT.y), 240.0)
	clear(LOOKOUT.x, LOOKOUT.y, 12.0)
	clear_way([Vector2(46, 16), Vector2(46, 62), Vector2(LOOKOUT.x - 4, LOOKOUT.y - 12)], 6.0)
	track([Vector2(46, 14), Vector2(46, 44), Vector2(47, 62), Vector2(LOOKOUT.x - 4, LOOKOUT.y - 12)], 4.0, Color(0.5, 0.26, 0.15, 0.7))
	var out := Vector2(98 - LOOKOUT.x, 105 - LOOKOUT.y).normalized()
	var yaw := rad_to_deg(atan2(out.x, out.y))
	var wood := weathered(Color(0.45, 0.3, 0.2), Color(0.3, 0.22, 0.17), 0.0, 0.9, 0.35)
	var middle := on(LOOKOUT.x, LOOKOUT.y)
	for i in 9:
		middle.y = maxf(middle.y, on(LOOKOUT.x + cos(i) * 4.0, LOOKOUT.y + sin(i) * 4.0).y)
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	# A boarded floor on posts at the edge of the ridge, an awning, and a rail towards the dunes.
	block(middle + Vector3(0, 0.1, 0), Vector3(7.6, 0.24, 6.4), wood, yaw)
	for x in [-3.6, 3.6]:
		for z in [-3.0, 3.0]:
			var post := middle + turn * Vector3(x, 0, z)
			tube(on(post.x, post.z, -0.8), 0.14, middle.y - on(post.x, post.z).y + 4.0, wood, 0.9, true, 8)
	for i in 7:
		var a := middle + turn * Vector3(-3.6, 3.15 - 0.35 * sin(i / 6.0 * PI), -3.0 + i)
		var b := middle + turn * Vector3(3.6, 3.15 - 0.35 * sin(i / 6.0 * PI), -3.0 + i)
		if i < 6:
			block((a + b) * 0.5 + turn * Vector3(0, -0.02, 0.5), Vector3(7.4, 0.05, 1.04), paint(Color(0.7, 0.16, 0.12) if i % 2 else Color(0.86, 0.78, 0.62)), yaw, false)
	for tall in [0.55, 1.05]:
		bar(middle + turn * Vector3(-3.6, tall + 0.2, 3.0), middle + turn * Vector3(3.6, tall + 0.2, 3.0), 0.1, wood)
	solid(middle + turn * Vector3(0, 0.8, 3.0), Vector3(7.2, 1.2, 0.14), yaw)
	for i in 2: # steps up from the path
		block(middle + turn * Vector3(0, -0.12 - i * 0.2, -3.5 - i * 0.55), Vector3(2.6, 0.24, 0.6), wood, yaw)
	tube(middle + turn * Vector3(1.6, 0.2, 2.3), 0.07, 1.25, steel_of(), 0.8, true, 8)
	bar(middle + turn * Vector3(1.6, 1.4, 1.9), middle + turn * Vector3(1.6, 1.75, 2.9), 0.2, paint(Color(0.8, 0.7, 0.4), 0.0, 0.8, 0.3))
	prop("Prop_Crate", middle + turn * Vector3(-2.7, 0.22, -1.8), yaw + 12.0, 0.8)
	prop("Prop_Chair", middle + turn * Vector3(-1.2, 0.22, 1.2), yaw + 180.0)
	sign_text("TIMES SEEN  4,118", middle + turn * Vector3(0, 2.7, -3.12), yaw + 180.0, 0.36, Color(1.0, 0.75, 0.35))
	board("WORM RIDGE  -  STAY OFF THE LOW SAND", 52.0, 60.0, 205, Color(1.0, 0.6, 0.25), 7.4)
	light(middle + Vector3(0, 2.6, 0), Color(1.0, 0.7, 0.4), 2.0, 8.0)
	# Old skins, and the two places where the sand never settles.
	for spec in [[118.0, 86.0, 7.0], [78.0, 124.0, 7.0]]:
		var hole := on(spec[0], spec[1])
		for i in 13:
			var way := TAU * i / 13.0
			var edge := on(spec[0] + cos(way) * float(spec[2]), spec[1] + sin(way) * float(spec[2]), -0.5)
			art("Rock_%d" % (i % 3 + 1), pose(edge, i * 70.0, 0.9 + (i % 4) * 0.35), Color(0.75, 0.45, 0.32))
		tube(hole - Vector3(0, 0.6, 0), float(spec[2]), 0.75, weathered(Color(0.5, 0.24, 0.13), Color(0.36, 0.16, 0.1), 0.0, 1.0, 0.2), 0.72, false, 26)
	for i in 5:
		arc(Transform3D(Basis(Vector3.UP, 0.6), on(96.0 + i * 1.7, 118.0 + i * 1.1, -0.4)), 3.2 - i * 0.3, 3.4 - i * 0.3, 12.0, 168.0, 0.34, weathered(Color(0.8, 0.7, 0.55), Color(0.5, 0.36, 0.26), 0.0, 0.9, 0.3))
	great_worm(on(118, 86, -5.0), on(78, 124, -5.0), 30.0, 3.7, 200.0, 15.0, 30.0)
	anchor("rus_worm", middle + turn * Vector3(0, 0.25, 0.4), yaw)
	cache("CountersBox", middle + turn * Vector3(2.8, 0.22, -1.6), yaw - 90.0, "Open the counter's box", [["ration_pack", 2], ["scrap_metal", 8], ["ammo_rifle", 30], ["repair_kit", 1]])
	person("Hesper Vale", "F_Adventurer", middle + turn * Vector3(0.4, 0.22, 1.9), yaw + 180.0, "Counts the worm", {"lines": [
		"Every three minutes and a bit. In from the east hole, out by the west one. Forty years and never once late.",
		"The raiders say it eats ships. It does not. It sleeps in them. Eleven of them, anyway.",
		"It started the night of the Quiet. Before that it came up when it liked. Now it keeps time. I would very much like to know whose."]}, "Idle_Neutral")


func steel_of() -> Material:
	return paint(Color(0.2, 0.2, 0.22), 0.0, 0.6, 0.45)


# --- under the worm's hole: what beats the time ----------------------------------------------------

func _dig_lair() -> Cavern:
	var cave := Cavern.new(LAIR, 77)
	cave.rough = 0.45
	cave.domes = [[Vector2(0, 0), 20.0, 17.0], [Vector2(0, 27), 7.5, 7.0], [Vector2(0, -29), 11.0, 10.0]]
	cave.tunnels = [[Vector2(0, 10), Vector2(0, 27), 3.0, 4.6], [Vector2(0, -12), Vector2(0, -29), 2.8, 4.6], [Vector2(-30, -6), Vector2(30, -6), 5.4, 11.0]]
	return cave


func _conductor() -> void:
	# A rope over the edge of the east hole, for people who cannot leave a question alone.
	zone("WormHole", Vector3(112, 0, 87), 110.0)
	var edge := on(106.0, 88.0)
	clear(105, 88.5, 6.0)
	for side in [-0.8, 0.8]:
		tube(on(105.4, 88.0 + side, -0.5), 0.12, 2.6, steel, 0.9, true, 6)
	bar(on(105.4, 87.2, 2.0), on(105.4, 88.8, 2.0), 0.12, steel)
	bar(on(105.4, 88.0, 2.0), on(112.0, 87.6, 1.2), 0.09, bone)
	light(on(105.0, 88.0, 2.6), LAMP, 1.6, 7.0)
	ball(on(105.4, 87.2, 2.3), 0.2, lamp_paint)
	passage("WormHoleRope", edge + Vector3(0.6, 1.2, 0), "Climb down the rope into the worm's hole", lair.on(0, 28.0, 0.2), 0.0, Vector3(1.8, 2.4, 2.6))

	zone("Lair", LAIR, 90.0)
	cavern(lair, {"rock": Color(0.5, 0.29, 0.2), "dark": Color(0.2, 0.1, 0.08), "dust": Color(0.62, 0.38, 0.24), "vein_color": Color(1.0, 0.5, 0.2), "vein": 0.4}, Color(0.8, 0.6, 0.5), 0.9)
	var brass := weathered(Color(0.72, 0.5, 0.22), Color(0.36, 0.3, 0.2), 0.75, 0.4, 0.14)
	var glass := paint(Color(0.45, 0.16, 0.08), 0.35, 0.2, 0.08)
	# The way in, and a camp somebody kept for a long time.
	var land := lair.on(0, 31.0)
	bar(land + Vector3(0, 0, 0), land + Vector3(0, 7.0, 0), 0.07, bone)
	passage("LairRope", land + Vector3(0, 1.3, 0), "Climb back up the rope", on(102.8, 88.4, 0.3), 90.0, Vector3(1.6, 2.6, 1.4))
	light(lair.on(0, 28, 3.0), LAMP, 2.4, 11.0)
	prop("Prop_Crate", lair.on(-4.0, 29.0), 25)
	prop("Prop_Barrel1", lair.on(-4.6, 26.6), 0)
	art("Prop_Chair", pose(lair.on(3.6, 28.0), 230))
	for i in 24: # five strokes and a line: every pass, for as long as the chalk lasted
		var x := -2.0 + (i % 12) * 0.34
		bar(lair.on(4.9, 24.4, 0) + Vector3(0, 1.5 + (i / 12) * 0.6, x), lair.on(4.9, 24.4, 0) + Vector3(0, 1.95 + (i / 12) * 0.6, x + (0.0 if i % 6 < 5 else -1.6)), 0.035, bone)
	# The gallery it has worn through the rock. The walls are melted smooth where it passes.
	for x in [-19.5, 19.5]:
		ring(LAIR + Vector3(x, 4.6, -6), 5.3, 0.9, glass, Vector3(90, 90, 0))
		ring(LAIR + Vector3(x * 1.12, 4.6, -6), 4.8, 0.5, glass, Vector3(90, 90, 0))
		light(LAIR + Vector3(x * 0.86, 5.0, -6), Color(1.0, 0.42, 0.18), 3.6, 15.0)
	for i in 14:
		var way := TAU * i / 14.0
		var spot := Vector2(cos(way), sin(way)) * 16.5
		if absf(spot.x) < 4.5 or absf(spot.y + 6.0) < 6.5:
			continue
		crystals(lair.on(spot.x, spot.y), 4, 1.6 + (i % 3) * 0.9, Color(1.0, 0.5, 0.2), 1.0, i + 400, i % 2 == 0)
	for i in 5: # what it has shed
		arc(Transform3D(Basis(Vector3.UP, 0.5), lair.on(9.0 + i * 1.3, 7.5 + i * 0.7, -0.3)), 2.9 - i * 0.3, 3.0 - i * 0.3, 10, 170, 0.3, bone)
	light(LAIR + Vector3(0, 9.0, 5), Color(1.0, 0.66, 0.42), 4.5, 24.0)
	motes(LAIR + Vector3(0, 5, 0), Vector3(30, 9, 30), 120, Color(1.0, 0.7, 0.45, 0.6), 0.06, -0.12, 0.25, 1.2, 9.0)
	sign_text("COUNT TO TEN BEFORE YOU CROSS", lair.on(0, 9.4, 4.0), 0, 0.26, Color(1.0, 0.75, 0.45))
	bar(lair.on(-2.6, 9.3, 3.72), lair.on(2.6, 9.3, 3.72), 0.05, bone)
	# It comes through here fourteen seconds before it breaks the surface.
	great_worm(LAIR + Vector3(-34, 3.2, -6), LAIR + Vector3(34, 3.2, -6), 1.6, 3.3, 200.0, 11.0, 44.0)
	# The Conductor.
	var heart := lair.on(0, -31.0)
	tube(heart - Vector3(0, 0.6, 0), 4.6, 0.9, plate, 0.96, true, 10)
	tube(heart + Vector3(0, 0.3, 0), 3.6, 0.3, brass, 0.96, true, 10)
	for side in [-1.0, 1.0]:
		bar(heart + Vector3(side * 2.4, 0.4, 0), heart + Vector3(side * 0.5, 7.2, 0), 0.42, brass)
		solid(heart + Vector3(side * 2.0, 1.8, 0), Vector3(0.9, 3.0, 0.7))
	bar(heart + Vector3(-1.0, 7.2, 0), heart + Vector3(1.0, 7.2, 0), 0.6, brass)
	job(func(data: Dictionary) -> void:
		var arm := Node3D.new()
		arm.position = heart + Vector3(0, 7.0, 0)
		data.node.add_child(arm)
		var rod := MeshInstance3D.new()
		rod.mesh = CylinderMesh.new()
		rod.mesh.top_radius = 0.07
		rod.mesh.bottom_radius = 0.07
		rod.mesh.height = 5.0
		rod.position.y = -2.5
		rod.material_override = brass
		arm.add_child(rod)
		var weight := MeshInstance3D.new()
		weight.mesh = SphereMesh.new()
		weight.mesh.radius = 0.7
		weight.mesh.height = 1.4
		weight.position.y = -5.0
		weight.material_override = paint(CYAN, 2.4)
		arm.add_child(weight)
		var glow := OmniLight3D.new()
		glow.light_color = CYAN
		glow.light_energy = 3.0
		glow.omni_range = 11.0
		glow.position.y = -5.0
		arm.add_child(glow)
		arm.rotation.z = -0.42
		var beat := arm.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		beat.tween_property(arm, "rotation:z", 0.42, 2.0)
		beat.tween_property(arm, "rotation:z", -0.42, 2.0))
	for i in 5: # five lamps, one dark, the same as on the wall under the well
		var way := PI + PI * (i + 0.5) / 5.0
		var post := lair.on(cos(way) * 7.0, -31.0 + sin(way) * 5.4, -0.2)
		tube(post, 0.22, 2.6, plate, 0.8, true, 8)
		ball(post + Vector3(0, 2.9, 0), 0.34, paint(CYAN, 3.5) if i != 1 else paint(Color(0.1, 0.1, 0.12), 0.0, 0.2, 0.3))
	light(heart + Vector3(0, 3.6, 4.5), LAMP, 2.2, 12.0)
	hum("forceField_002", heart + Vector3(0, 3, 0), -9.0, 30.0, 0.35)
	sign_text("EVERY 200 SECONDS UNTIL RELIEVED", heart + Vector3(0, 0.85, 3.7), 0, 0.26, Color(0.7, 0.95, 1.0))
	anchor("rus_conductor", lair.on(0, -25.4), 0)
	cache("CountersPack", lair.on(-5.4, -25.5), 40, "Open the pack left against the wall", [["circuit_board", 5], ["copper_coil", 4], ["repair_kit", 2], ["ammo_rifle", 40]])
	person("Old Vale", "M_Adventurer", lair.on(4.4, -26.4), -140, "Stopped counting", {"lines": [
		"You heard it go over? Good. If you had not, it would have been because you were under it.",
		"My sister sits up on the ridge and counts. I came down to ask who it was counting for. This is who. It has not answered.",
		"Somebody built this to call the worm the way you call a dog. Same hour, same hole. Then on the night of the Quiet somebody turned it on, and nobody has come to turn it off.",
		"I could stop it. One bolt. Then nobody knows where the thing comes up. So I keep the bolt tight. Tell Hesper I am eating."]}, "Idle_Neutral")
