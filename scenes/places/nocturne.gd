extends "res://scenes/places/place.gd"

## Nocturne City, on the side of its world that never sees the sun. Halflight Street runs north from the pads to the
## foot of the lift into space, with Cable Row across it. Noon Park in the east has a lamp for a sun, the Drowned
## Blocks in the west are under water, and the Stacks in the south are made of cargo boxes. There is a way over the
## roofs, a club, a railway with one train that stopped at 3:12, and a room where the sun can be seen.

const PINK := Color(1.0, 0.2, 0.55)
const CYAN := Color(0.2, 0.85, 1.0)
const AMBER := Color(1.0, 0.62, 0.2)
const VIOLET := Color(0.62, 0.32, 1.0)
const GREEN := Color(0.3, 1.0, 0.55)
const LIFT := Vector3(0, 0, -106)
const STOP := Vector3(0, 230, -106)
const CLUB := Vector3(-30, -46, -31)
const LINE := Vector3(60, -46, -64)
const DAWN := Vector3(112, -46, 40)

var shell: Material
var steel: Material
var dark: Material
var road: Material
var walkway: Material
var glass: Material
var skins: Array[Material] = []
static var _looks := {}


func _build() -> void:
	shell = weathered(Color(0.13, 0.135, 0.17), Color(0.08, 0.075, 0.09), 0.3, 0.5, 0.1)
	steel = paint(Color(0.12, 0.125, 0.15), 0.0, 0.6, 0.4)
	dark = paint(Color(0.03, 0.032, 0.045), 0.0, 0.4, 0.4)
	road = weathered(Color(0.12, 0.12, 0.15), Color(0.2, 0.19, 0.235), 0.0, 0.3, 0.09)
	walkway = weathered(Color(0.12, 0.12, 0.14), Color(0.075, 0.075, 0.09), 0.0, 0.3, 0.16)
	glass = _glass(Color(0.35, 0.6, 0.8, 0.16))
	skins = [_facade(Color(0.075, 0.08, 0.11), Color(1.0, 0.7, 0.4), Color(0.45, 0.8, 1.0), 0.4),
		_facade(Color(0.1, 0.07, 0.1), Color(1.0, 0.45, 0.6), Color(0.75, 0.5, 1.0), 0.34),
		_facade(Color(0.055, 0.085, 0.1), Color(0.6, 1.0, 0.85), Color(0.35, 0.75, 1.0), 0.44),
		_facade(Color(0.05, 0.05, 0.06), Color(1.0, 0.6, 0.3), Color(1.0, 0.8, 0.6), 0.09)]
	clear(0, -45, 78.0)
	clear(80, -35, 44.0)
	clear(-85, -40, 42.0)
	clear(86, 26, 27.0)
	clear(0, 78, 32.0)
	_skyline()
	_streets()
	_back_walls()
	_halflight()
	_cable_row()
	_lift()
	_roofs()
	_noon_park()
	_drowned()
	_stacks()
	_yard()
	_club()
	_line_zero()
	_dawn_room()
	_sky()
	_life()


# --- what a city is made of ------------------------------------------------------------------------

static func _facade(wall: Color, warm: Color, cool: Color, share: float) -> ShaderMaterial:
	var key := "facade %s %.2f" % [wall.to_html(), share]
	if not _looks.has(key):
		var made := ShaderMaterial.new()
		made.shader = load("res://scenes/places/shaders/facade.gdshader")
		made.set_shader_parameter("wall", wall)
		made.set_shader_parameter("warm", warm)
		made.set_shader_parameter("cool", cool)
		made.set_shader_parameter("share", share)
		_looks[key] = made
	return _looks[key]


static func _holo(tint: Color, power := 1.0, swim := 0.0, reach := 10.0) -> ShaderMaterial:
	var key := "holo %s %.2f %.2f" % [tint.to_html(), power, swim]
	if not _looks.has(key):
		var made := ShaderMaterial.new()
		made.shader = load("res://scenes/places/shaders/hologram.gdshader")
		made.set_shader_parameter("tint", tint)
		made.set_shader_parameter("power", power)
		made.set_shader_parameter("swim", swim)
		made.set_shader_parameter("reach", reach)
		_looks[key] = made
	return _looks[key]


static func _glass(color: Color) -> StandardMaterial3D:
	var key := "glass " + color.to_html()
	if not _looks.has(key):
		var made := StandardMaterial3D.new()
		made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		made.albedo_color = color
		made.roughness = 0.05
		made.metallic_specular = 0.8
		_looks[key] = made
	return _looks[key]


## A tower standing on the ground. trim is the colour of the tubes down its corners, or black for none.
func tower(x: float, z: float, wide: float, deep: float, tall: float, skin: int, trim := Color.BLACK, blocks := true) -> void:
	block(Vector3(x, tall * 0.5 - 1.0, z), Vector3(wide, tall + 2.0, deep), skins[skin], 0, blocks)
	block(Vector3(x, 2.1, z), Vector3(wide + 0.3, 4.4, deep + 0.3), shell, 0, false)
	block(Vector3(x, 4.45, z), Vector3(wide + 0.7, 0.3, deep + 0.7), steel, 0, false)
	block(Vector3(x, tall - 0.24, z), Vector3(wide + 0.5, 0.5, deep + 0.5), steel, 0, false)
	if trim != Color.BLACK:
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				block(Vector3(x + sx * (wide * 0.5 + 0.08), tall * 0.5 + 2.4, z + sz * (deep * 0.5 + 0.08)), Vector3(0.16, tall - 5.4, 0.16), paint(trim, 2.6), 0, false)


## A low wall round a roof. gaps: side letter -> [middle along that side, width].
func parapet(x: float, z: float, wide: float, deep: float, y: float, gaps := {}) -> void:
	for side: String in ["N", "S", "E", "W"]:
		var across := side in ["N", "S"]
		var length := wide if across else deep
		var out: Vector3 = OUT[side] * ((deep if across else wide) * 0.5 - 0.15)
		var pieces := [[-length * 0.5, length * 0.5]]
		if gaps.has(side):
			var from: float = gaps[side][0] - gaps[side][1] * 0.5
			var to: float = gaps[side][0] + gaps[side][1] * 0.5
			pieces = [[-length * 0.5, from], [to, length * 0.5]]
		for piece: Array in pieces:
			var long: float = piece[1] - piece[0]
			var mid: float = (piece[0] + piece[1]) * 0.5
			var at := Vector3(x, y + 0.6, z) + out + (Vector3(mid, 0, 0) if across else Vector3(0, 0, mid))
			block(at, Vector3(long, 1.2, 0.3) if across else Vector3(0.3, 1.2, long), shell)
			block(at + Vector3(0, 0.64, 0), Vector3(long, 0.1, 0.42) if across else Vector3(0.42, 0.1, long), steel, 0, false)


## A sign of glass tubes on a dark plate that hangs flat against a wall.
func neon(text: String, at: Vector3, yaw: float, tall: float, color: Color, wide := 0.0) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	var lines := text.count("\n") + 1
	var longest := 0
	for line in text.split("\n"):
		longest = maxi(longest, line.length())
	var size := Vector2(wide if wide > 0.0 else longest * tall * 0.62 + tall * 0.7, lines * tall * 1.42 + tall * 0.35)
	block(at - turn * Vector3(0, 0, 0.12), Vector3(size.x, size.y, 0.16), dark, yaw, false)
	for side in [-1.0, 1.0]:
		block(at + turn * Vector3(0, side * size.y * 0.5, 0), Vector3(size.x, 0.07, 0.1), paint(color, 3.6), yaw, false)
		block(at + turn * Vector3(side * size.x * 0.5, 0, 0), Vector3(0.07, size.y, 0.1), paint(color, 3.6), yaw, false)
	sign_text(text, at + turn * Vector3(0, 0, 0.06), yaw, tall, color.lerp(Color.WHITE, 0.35))


## A sign that sticks out over the pavement with one letter under the other. Both sides can be read.
func blade(word: String, at: Vector3, out: Vector3, tall: float, color: Color) -> void:
	var text := "\n".join(word.split(""))
	var high := word.length() * tall * 1.42 + tall * 0.4
	var middle := at + out * (tall * 0.75 + 0.35)
	var yaw := rad_to_deg(atan2(out.x, out.z)) + 90.0
	block(middle, Vector3(tall * 1.35, high, 0.24), dark, yaw, false)
	block(middle + out * tall * 0.7, Vector3(0.08, high, 0.3), paint(color, 3.4), yaw, false)
	for y in [-0.42, 0.42]:
		bar(at + Vector3(0, high * y, 0), at + Vector3(0, high * y, 0) + out * 0.6, 0.1, steel)
	for turn in [0.0, 180.0]:
		var face := Basis(Vector3.UP, deg_to_rad(yaw + turn)) * Vector3(0, 0, 0.14)
		sign_text(text, middle + face, yaw + turn, tall, color.lerp(Color.WHITE, 0.3))


## A shop front in the foot of a tower: a lit window under an awning. yaw is the way it looks.
func shop(at: Vector3, yaw: float, wide: float, title: String, color: Color, goods: Array) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	block(at + turn * Vector3(0, 1.75, 0.02), Vector3(wide, 2.3, 0.1), paint(color.lerp(Color(1.0, 0.85, 0.7), 0.55) * 0.55, 0.75), yaw, false)
	for i in 4:
		block(at + turn * Vector3((i / 3.0 - 0.5) * wide, 1.75, 0.1), Vector3(0.12, 2.4, 0.14), steel, yaw, false)
	block(at + turn * Vector3(0, 0.45, 0.2), Vector3(wide + 0.2, 0.5, 0.5), steel, yaw, false)
	block(at + turn * Vector3(0, 3.1, 0.75), Vector3(wide + 0.6, 0.1, 1.7), paint(color.darkened(0.72), 0.0, 0.0, 0.5), yaw, false, Vector3(12, 0, 0))
	block(at + turn * Vector3(0, 2.92, 1.58), Vector3(wide + 0.6, 0.07, 0.07), paint(color, 3.6), yaw, false)
	for i in goods.size():
		art(str(goods[i][0]), pose(at + turn * Vector3((i + 0.5 - goods.size() * 0.5) * wide / goods.size(), 0.7 + float(goods[i][2]), 0.25), yaw + i * 60.0, float(goods[i][1])))
	neon(title, at + turn * Vector3(0, 3.95, 0.25), yaw, 0.62, color)
	light(at + turn * Vector3(0, 2.3, 1.7), color.lerp(Color.WHITE, 0.25), 2.2, 8.0)


## Cars that follow each other from one point to another for ever. kind: "car", "van" or "pod".
func lane(from: Vector3, to: Vector3, count: int, speed: float, kind := "car", seed_value := 1) -> void:
	job(func(data: Dictionary) -> void:
		var long := from.distance_to(to)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = _car(kind)
		many.instance_count = count
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		for i in count:
			many.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.6, 0.6), 0)))
			many.set_instance_custom_data(i, Color((i + rng.randf_range(-0.3, 0.3)) / count, rng.randf(), 0, 0))
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		var look := ShaderMaterial.new()
		look.shader = load("res://scenes/places/shaders/traffic.gdshader")
		look.set_shader_parameter("lane", long)
		look.set_shader_parameter("speed", speed)
		node.material_override = look
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-4, -4, -long * 0.5), Vector3(8, 8, long))
		var way := (to - from).normalized()
		node.transform = Transform3D(Basis.looking_at(way, Vector3.RIGHT if absf(way.y) > 0.9 else Vector3.UP), (from + to) * 0.5)
		data.node.add_child(node))


static func _car(kind: String) -> ArrayMesh:
	if _looks.has("car " + kind):
		return _looks["car " + kind]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := Color(0.09, 0.1, 0.14, 0.0)
	var parts: Array = { # middle, size, colour; an alpha of one glows
		"car": [[Vector3(0, 0, 0), Vector3(1.9, 0.6, 4.4), body], [Vector3(0, 0.5, 0.4), Vector3(1.5, 0.5, 2.2), Color(0.02, 0.03, 0.05, 0.0)],
			[Vector3(0, 0, -2.25), Vector3(1.6, 0.16, 0.1), Color(0.8, 0.92, 1.0, 1.0)], [Vector3(0, 0.1, 2.25), Vector3(1.7, 0.14, 0.1), Color(1.0, 0.08, 0.12, 1.0)],
			[Vector3(0, -0.36, 0), Vector3(1.1, 0.06, 2.6), Color(0.1, 0.4, 0.8, 1.0)]],
		"van": [[Vector3(0, 0.4, 0), Vector3(2.6, 2.1, 7.0), Color(0.16, 0.11, 0.09, 0.0)], [Vector3(0, 0, -3.55), Vector3(2.2, 0.2, 0.1), Color(1.0, 0.85, 0.6, 1.0)],
			[Vector3(0, 0, 3.55), Vector3(2.3, 0.2, 0.1), Color(1.0, 0.1, 0.05, 1.0)], [Vector3(1.32, 0.6, 0), Vector3(0.05, 0.9, 5.0), Color(1.0, 0.3, 0.1, 1.0)],
			[Vector3(-1.32, 0.6, 0), Vector3(0.05, 0.9, 5.0), Color(0.15, 0.6, 1.0, 1.0)]],
		"pod": [[Vector3.ZERO, Vector3(2.4, 2.4, 5.0), Color(0.3, 0.31, 0.36, 0.0)], [Vector3.ZERO, Vector3(2.5, 0.3, 4.2), Color(1.0, 0.7, 0.35, 1.0)],
			[Vector3.ZERO, Vector3(0.3, 2.5, 4.2), Color(1.0, 0.7, 0.35, 1.0)]],
	}[kind]
	for part: Array in parts:
		var box := BoxMesh.new()
		box.size = part[1]
		var arrays := box.get_mesh_arrays()
		tool.set_color(part[2])
		for i: int in arrays[Mesh.ARRAY_INDEX]:
			tool.set_normal(arrays[Mesh.ARRAY_NORMAL][i])
			tool.add_vertex(arrays[Mesh.ARRAY_VERTEX][i] + part[0])
	_looks["car " + kind] = tool.commit()
	return _looks["car " + kind]


## Light for a room below the ground.
func dim(middle: Vector3, size: Vector3, color: Color, energy: float) -> void:
	job(func(data: Dictionary) -> void:
		var probe := ReflectionProbe.new()
		probe.position = middle
		probe.size = size
		probe.interior = true
		probe.box_projection = true
		probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		probe.ambient_color = color
		probe.ambient_color_energy = energy
		data.node.add_child(probe))


## A box to stand in: floor, ceiling and four walls. open leaves one wall out.
func box_room(from: Vector3, size: Vector3, wall: Material, ground: Material, open := "") -> void:
	var mid := from + size * 0.5
	block(Vector3(mid.x, from.y - 0.25, mid.z), Vector3(size.x + 1, 0.5, size.z + 1), ground)
	block(Vector3(mid.x, from.y + size.y + 0.25, mid.z), Vector3(size.x + 1, 0.5, size.z + 1), wall)
	for side: String in ["N", "S", "E", "W"]:
		if side == open:
			continue
		var across := side in ["N", "S"]
		block(mid + OUT[side] * ((size.z if across else size.x) * 0.5 + 0.25), Vector3(size.x + 1, size.y, 0.5) if across else Vector3(0.5, size.y, size.z + 1), wall)


# --- towers -------------------------------------------------------------------------------------

func _skyline() -> void:
	zone("Skyline", Vector3(0, 60, 0), 900.0)
	# x, z, width, depth, height, skin, tubes down the corners
	for one: Array in [
		[18, -21.5, 18, 21, 22, 0, PINK], [38, -21.5, 16, 21, 38, 2, Color.BLACK], [-19, -21.5, 20, 21, 17, 1, VIOLET], [-39, -21.5, 14, 21, 44, 0, AMBER],
		[17, -54, 16, 16, 30, 1, Color.BLACK], [17, -72, 16, 14, 52, 2, CYAN], [37.5, -54, 17, 16, 29, 0, Color.BLACK],
		[-17, -54, 16, 16, 34, 2, Color.BLACK], [-17, -72, 16, 14, 24, 0, PINK], [-37.5, -62.5, 17, 33, 66, 0, VIOLET],
		[70, -21.5, 22, 21, 28, 1, Color.BLACK], [92, -21.5, 16, 21, 46, 0, CYAN], [68, -62, 18, 32, 40, 0, Color.BLACK], [93, -62, 22, 32, 24, 1, PINK],
	]:
		tower(one[0], one[1], one[2], one[3], one[4], one[5], one[6])
	# The city goes on where nobody can walk.
	var rng := RandomNumberGenerator.new()
	rng.seed = 312
	for i in 130:
		var way := TAU * i / 130.0 + rng.randf_range(-0.02, 0.02)
		var out := rng.randf_range(176.0, 330.0)
		var at := Vector2.from_angle(way) * out
		if absf(at.x) < 158.0 and absf(at.y) < 158.0:
			continue
		var tall := rng.randf_range(50.0, 105.0) * (1.6 if i % 11 == 0 else 1.0)
		var wide := rng.randf_range(16.0, 34.0)
		block(Vector3(at.x, tall * 0.5, at.y), Vector3(wide, tall, rng.randf_range(16.0, 34.0)), skins[rng.randi() % 3], 0, false)
		if i % 4 == 0:
			var color: Color = [PINK, CYAN, VIOLET, AMBER][rng.randi() % 4]
			block(Vector3(at.x, tall + 0.6, at.y), Vector3(wide + 1.0, 0.6, wide + 1.0), paint(color, 2.4), 0, false)
		if i % 3 == 0:
			tube(Vector3(at.x, tall, at.y), 0.4, rng.randf_range(10.0, 26.0), steel, 0.3, false, 6)
			ball(Vector3(at.x, tall + 12.0, at.y), 0.7, paint(Color(1.0, 0.1, 0.1), 5.0))
	# Roofs nobody can reach.
	for one: Array in [[38, -21.5, 38], [-39, -21.5, 44], [17, -72, 52], [-37.5, -62.5, 66], [92, -21.5, 46], [68, -62, 40]]:
		art(["Roof_Radar", "Roof_Antenna"][int(one[2]) % 2], pose(Vector3(one[0], one[2], one[1]), one[2] * 20.0, 2.2))
		tube(Vector3(one[0] + 3.0, one[2], one[1] + 3.0), 0.12, 11.0, steel, 0.4, false, 6)
		ball(Vector3(one[0] + 3.0, one[2] + 11.0, one[1] + 3.0), 0.3, paint(Color(1.0, 0.1, 0.1), 6.0))
	# Cars over the streets and between the towers.
	if ResourceLoader.exists(path_of("city/AC_Stacked")): # and what stands on the lower ones that can be seen from the street
		for one: Array in [[18, -26, 22], [22, -16, 22], [-19, -16, 17], [-15, -26, 17], [-14, -70, 24], [70, -16, 28], [88, -55, 24]]:
			art("city/" + ["AC_Stacked", "AC"][int(one[2]) % 2], pose(Vector3(one[0], one[2] + 1.0, one[1]), one[1] * 45.0, 2.4), Color(0.3, 0.31, 0.37))
			art("city/Antenna_1", pose(Vector3(one[0] + 3.0, one[2], one[1] + 1.0), one[0] * 20.0, 3.0))
	lane(Vector3(2.4, 15, 210), Vector3(2.4, 15, -190), 17, 24.0, "car", 1)
	lane(Vector3(-2.4, 18.5, -190), Vector3(-2.4, 18.5, 210), 15, 21.0, "car", 2)
	lane(Vector3(-230, 24, -37), Vector3(230, 24, -37), 19, 26.0, "car", 3)
	lane(Vector3(230, 20.5, -41), Vector3(-230, 20.5, -41), 14, 18.0, "van", 4)
	lane(Vector3(52, 40, 230), Vector3(52, 40, -230), 16, 30.0, "car", 5)
	lane(Vector3(-52, 50, -230), Vector3(-52, 50, 230), 13, 27.0, "van", 6)
	lane(Vector3(-240, 78, 130), Vector3(240, 70, -170), 12, 34.0, "van", 7)
	lane(Vector3(230, 58, 110), Vector3(-240, 62, 90), 18, 32.0, "car", 8)
	lane(Vector3(240, 92, -140), Vector3(-240, 88, -120), 18, 38.0, "car", 9)


# --- streets ------------------------------------------------------------------------------------

func _pave(x: float, z: float, wide: float, deep: float, material: Material, lift := 0.03) -> void:
	block(Vector3(x, lift - 0.1, z), Vector3(wide, 0.2, deep), material, 0, false)


func _streets() -> void:
	zone("Streets", Vector3(0, 0, -30), 260.0)
	var worn := weathered(Color(0.1, 0.105, 0.125), Color(0.17, 0.17, 0.2), 0.0, 0.5, 0.09) # side streets, rough enough to show the light of their lamps
	_pave(0, -42, 14, 72, road, 0.03) # Halflight Street
	_pave(0, -39, 216, 10, road, 0.035) # Cable Row
	for x in [-52.0, 52.0]:
		_pave(x, -44, 9, 76, worn, 0.025)
	_pave(0, -86, 110, 12, worn, 0.03)
	_pave(0, -1, 150, 17, walkway, 0.05)
	_pave(0, -106, 34, 30, walkway, 0.05)
	for x in [-8.4, 8.4]:
		_pave(x, -20, 3.2, 26, walkway, 0.06)
		_pave(x, -62.5, 3.2, 35, walkway, 0.06)
	for z in [-33.0, -45.0]:
		for x in [-29.5, 29.5]:
			_pave(x, z, 38, 2.6, walkway, 0.06)
	# Lines of light set into the kerbs, and along the middle.
	for x in [-6.9, 6.9]:
		_pave(x, -20.5, 0.12, 25, paint(CYAN, 1.8), 0.075)
		_pave(x, -62.5, 0.12, 35, paint(PINK, 1.8), 0.075)
	for i in 13:
		var z := -10.0 - i * 5.4
		if z < -33.0 and z > -45.0:
			continue
		_pave(0, z, 0.16, 2.2, paint(Color(0.9, 0.9, 1.0), 0.7), 0.045)
	for i in 9: # crossings
		for z in [-31.2, -46.8]:
			_pave(-5.6 + i * 1.4, z, 0.7, 2.6, paint(Color(0.55, 0.57, 0.62), 0.12), 0.05)
	var rng := RandomNumberGenerator.new()
	rng.seed = 40
	for i in 34: # rain that has not drained away
		var at := Vector3(rng.randf_range(-6, 6), 0.055, rng.randf_range(-80, 6)) if i % 2 else Vector3(rng.randf_range(-50, 50), 0.06, rng.randf_range(-43, -35))
		water(at, rng.randf_range(0.5, 2.0), Color(0.05, 0.06, 0.1), 0.12)
	for i in 5:
		lamp(-9.4, -12.0 - i * 16.0, CYAN.lerp(Color.WHITE, 0.5), 5.0)
		lamp(9.4, -19.0 - i * 15.0, Color(1.0, 0.75, 0.75), 5.0)
	for x in [-88.0, -66.0, 62.0, 78.0, 96.0]:
		lamp(x, -33.2, AMBER, 5.0)
	for x in [-34.0, -12.0, 12.0, 34.0, 56.0]:
		lamp(x, 5.5, Color(0.75, 0.88, 1.0), 5.0)
	for i in 4: # the side streets and the back street
		lamp(-57.2, -16.0 - i * 19.0, AMBER.lerp(Color.WHITE, 0.3), 5.0, 4.0, 17.0)
		lamp(57.2, -16.0 - i * 19.0, Color(0.7, 0.85, 1.0), 5.0, 4.0, 17.0)
		lamp(-40.0 + i * 26.0, -92.8, PINK.lerp(Color.WHITE, 0.55), 5.0, 4.0, 17.0)
	# The strings of lanterns over Cable Row light the street under them.
	for i in 6:
		light(Vector3([-46, -30, -14, 14, 30, 46][i], 4.0, -38.6), [AMBER, PINK, Color(1.0, 0.72, 0.4)][i % 3].lerp(Color.WHITE, 0.25), 2.4, 14.0)
	# Steam from under the street.
	for spot in [Vector3(3.5, 0.6, -25), Vector3(-4.0, 0.6, -58), Vector3(24, 0.6, -40), Vector3(-30, 0.6, -38)]:
		tube(spot - Vector3(0, 0.6, 0), 0.6, 0.07, steel, 1.0, false, 12)
		motes(spot + Vector3(0, 0.6, 0), Vector3(0.7, 0.8, 0.7), 26, Color(0.6, 0.55, 0.7, 0.08), 2.2, 0.8, 0.3, 0.0, 4.0)


## An air conditioner on a wall. at is on the wall, yaw is the way it looks.
func cooler(at: Vector3, yaw: float, size := 1.25) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	if ResourceLoader.exists(path_of("city/AC_Stacked")):
		art("city/AC_Stacked", pose(at + turn * Vector3(0, 0, 0.24 * size), yaw, size), Color(0.3, 0.31, 0.37))
	else:
		block(at + turn * Vector3(0, 0, 0.35), Vector3(1.1, 0.8, 0.7), shell, yaw, false)
		block(at + turn * Vector3(0, 0, 0.71), Vector3(0.9, 0.6, 0.05), dark, yaw, false)


## What gathers on the walls of the side streets and the back street: pipes, air conditioners, a dim window or two.
func _back_walls() -> void:
	zone("BackWalls", Vector3(0, 4, -50), 190.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1207
	# one end of the wall at the ground, its length, and the way it looks
	for wall: Array in [[Vector3(46.15, 0, -12.5), 18.0, 90.0], [Vector3(58.85, 0, -30.5), 18.0, -90.0], [Vector3(46.15, 0, -47.0), 14.0, 90.0], [Vector3(58.85, 0, -77.0), 25.0, -90.0],
			[Vector3(-46.15, 0, -30.5), 18.0, -90.0], [Vector3(-46.15, 0, -78.0), 31.0, -90.0],
			[Vector3(24.0, 0, -79.15), 14.0, 180.0], [Vector3(-10.0, 0, -79.15), 14.0, 180.0], [Vector3(-30.0, 0, -79.15), 15.0, 180.0]]:
		var turn := Basis(Vector3.UP, deg_to_rad(wall[2]))
		var along := turn * Vector3(1, 0, 0)
		var out := turn * Vector3(0, 0, 1)
		var from: Vector3 = wall[0]
		var long: float = wall[1]
		var high := rng.randf_range(2.9, 3.4)
		bar(from + Vector3(0, high, 0) + out * 0.16, from + along * long + Vector3(0, high, 0) + out * 0.16, 0.2, steel)
		bar(from + Vector3(0, high - 0.34, 0) + out * 0.1, from + along * long + Vector3(0, high - 0.34, 0) + out * 0.1, 0.1, dark)
		var at := rng.randf_range(1.5, 3.0)
		while at < long - 1.2:
			var foot := from + along * at
			match rng.randi() % 4:
				0:
					bar(foot + out * 0.16, foot + out * 0.16 + Vector3(0, high, 0), 0.16, steel)
					bar(foot + along * 0.35 + out * 0.12, foot + along * 0.35 + out * 0.12 + Vector3(0, high, 0), 0.1, dark)
				1, 2:
					cooler(foot + Vector3(0, rng.randf_range(1.9, 2.1), 0), wall[2], 1.1)
				3: # a window low down, with somebody still up behind it
					var tint: Color = [AMBER, CYAN, PINK][rng.randi() % 3]
					block(foot + Vector3(0, 1.7, 0) + out * 0.04, Vector3(1.7, 1.1, 0.12), steel, wall[2], false)
					block(foot + Vector3(0, 1.7, 0) + out * 0.11, Vector3(1.5, 0.9, 0.03), paint(tint.lerp(Color(1.0, 0.85, 0.7), 0.5) * 0.6, 0.9), wall[2], false)
					for bar_at in [-0.5, 0.0, 0.5]:
						bar(foot + along * bar_at + Vector3(0, 1.25, 0) + out * 0.16, foot + along * bar_at + Vector3(0, 2.15, 0) + out * 0.16, 0.04, dark)
			at += rng.randf_range(2.6, 4.2)


func _halflight() -> void:
	zone("Halflight", Vector3(0, 5, -40), 190.0)
	# The way in from the pads.
	for x in [-9.5, 9.5]:
		block(Vector3(x, 5.0, -7.5), Vector3(1.6, 10.0, 1.6), shell)
		block(Vector3(x, 5.0, -6.66), Vector3(0.14, 9.4, 0.1), paint(PINK, 3.2), 0, false)
	block(Vector3(0, 10.6, -7.5), Vector3(22.0, 2.6, 1.3), dark, 0, false)
	block(Vector3(0, 12.0, -7.5), Vector3(22.6, 0.14, 1.5), paint(CYAN, 3.4), 0, false)
	block(Vector3(0, 9.2, -7.5), Vector3(22.6, 0.14, 1.5), paint(PINK, 3.4), 0, false)
	sign_text("HALFLIGHT STREET", Vector3(0, 10.6, -6.8), 0, 1.7, PINK.lerp(Color.WHITE, 0.4))
	sign_text("COME BACK BEFORE YOU FORGET", Vector3(0, 10.6, -8.2), 180, 0.9, CYAN)
	light(Vector3(0, 7.5, -5.0), PINK, 3.0, 15.0)
	# East side, from the south.
	shop(Vector3(8.8, 0, -16), -90, 6.0, "NOODLES 24H", AMBER, [["Prop_Mug", 1.3, 0.0], ["Pickup_Jar", 0.4, 0.24], ["Prop_Mug", 1.3, 0.0], ["Pickup_Jar", 0.45, 0.27]])
	shop(Vector3(8.8, 0, -26), -90, 6.0, "SECOND EYES", CYAN, [["Prop_Screen", 0.6, 0.0], ["Prop_HealthPack_Tube", 1.2, 0.17], ["Prop_Syringe", 1.4, 0.23]])
	shop(Vector3(8.8, 0, -54), -90, 7.0, "RAINCOATS", GREEN, [["Prop_Locker", 0.3, 0.0], ["Prop_Crate", 0.17, 0.0], ["Prop_Locker", 0.3, 0.0]])
	shop(Vector3(8.8, 0, -72), -90, 7.0, "KEPT PROMISES", VIOLET, [["Prop_KeyCard", 2.0, 0.1], ["Prop_Mug", 1.2, 0.0], ["Prop_KeyCard", 2.0, 0.1]])
	# West side.
	shop(Vector3(-8.8, 0, -54), 90, 7.0, "TOOLS & TEETH", AMBER, [["Prop_Clamp", 0.8, 0.0], ["Prop_Ammo_Small", 0.9, 0.0], ["Prop_Clamp", 0.8, 0.0], ["Prop_Fan_Small", 0.3, 0.0]])
	shop(Vector3(-8.8, 0, -72), 90, 7.0, "PAPER FLOWERS", PINK, [["Plant_1", 0.3, 0.0], ["Bush_3", 0.24, 0.0], ["Plant_2", 0.3, 0.0], ["Plant_3", 0.3, 0.0]])
	blade("HOTEL", Vector3(9.0, 13.5, -12.5), Vector3(-1, 0, 0), 1.5, PINK)
	blade("DREAMS", Vector3(9.0, 13.0, -30.0), Vector3(-1, 0, 0), 1.0, CYAN)
	blade("REPAIRS", Vector3(-9.0, 13.0, -48.5), Vector3(1, 0, 0), 1.1, AMBER)
	blade("OPEN", Vector3(9.0, 11.5, -60.0), Vector3(-1, 0, 0), 1.3, GREEN)
	blade("RAIN", Vector3(-9.0, 12.5, -66.5), Vector3(1, 0, 0), 1.4, VIOLET)
	blade("MEMORY", Vector3(9.0, 17.0, -78.0), Vector3(-1, 0, 0), 1.7, PINK)
	neon("WE BUY MEMORIES\nGOOD ONES TOO", Vector3(8.75, 24.0, -72), -90, 1.5, PINK)
	neon("NOTHING IS LOST.\nIT IS IN STOCK.", Vector3(-8.75, 20.0, -54), 90, 1.4, CYAN)
	neon("LAST LIGHT HOTEL", Vector3(8.75, 18.6, -21.5), -90, 1.6, AMBER)
	# Cables, pipes and boxes that every wall in this city collects.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 11:
		var z := -13.0 - i * 6.3
		if z < -33.0 and z > -45.0:
			continue
		cable(Vector3(-9, rng.randf_range(7.5, 13), z), Vector3(9, rng.randf_range(7.5, 13), z + rng.randf_range(-3, 3)), rng.randf_range(0.6, 1.8), 0.06)
		if i % 2 == 0:
			var y := rng.randf_range(5.4, 6.6)
			cable(Vector3(-9, y + 2.0, z), Vector3(9, y + 2.0, z), 0.8, 0.04)
			for k in 7:
				var t := (k + 1) / 8.0
				ball(Vector3(-9 + 18 * t, y + 2.0 - 0.8 * 4.0 * t * (1.0 - t) - 0.25, z), 0.2, paint([PINK, AMBER, CYAN][(k + i) % 3], 3.4))
	for i in 26:
		var side := -1.0 if i % 2 else 1.0
		var z := rng.randf_range(-78, -12)
		if z < -31.0 and z > -47.0:
			continue
		var at := Vector3(side * 8.7, rng.randf_range(5.6, 17), z)
		cooler(Vector3(side * 9.0, at.y, at.z), -90.0 * side)
	for z in [-31.4, -46.4, -61.4]:
		for side in [-1.0, 1.0]:
			bar(Vector3(side * 8.8, 0, z), Vector3(side * 8.8, 22 if z < -40.0 else 16, z), 0.24, steel)
	stand("Prop_Barrel2_Open", 7.9, -20.8, 30, 1.0, Color.WHITE, -0.065)
	stand("Prop_Crate", -7.9, -61.0, 12, 0.8, Color.WHITE, -0.065)
	stand("Prop_Barrel1", -8.0, -47.2, 0, 1.0, Color.WHITE, -0.065)
	# Machines that sell things to people who cannot sleep.
	for spot: Array in [[8.0, -31.0, -90.0, CYAN], [-8.0, -49.6, 90.0, PINK], [8.0, -48.0, -90.0, AMBER], [-7.9, -30.0, 90.0, GREEN]]:
		var turn := Basis(Vector3.UP, deg_to_rad(spot[2]))
		var at := Vector3(spot[0], 0, spot[1])
		block(at + Vector3(0, 1.05, 0), Vector3(1.1, 2.1, 0.8), steel, spot[2])
		block(at + turn * Vector3(-0.12, 1.25, 0.41), Vector3(0.7, 1.4, 0.03), paint(spot[3], 1.6), spot[2], false)
		for k in 9:
			block(at + turn * Vector3(-0.34 + (k % 3) * 0.22, 0.85 + (k / 3) * 0.4, 0.44), Vector3(0.12, 0.24, 0.05), dark, spot[2], false)
		light(at + turn * Vector3(0, 1.4, 1.0), spot[3], 1.2, 4.0)
	person("Tamsin Oyelaran", "F_Casual", Vector3(7.0, 0, -13.4), 90, "Night cook", {"lines": [
		"Sit. Eat. It is always midnight, so it is always supper.",
		"People ask when we close. I tell them: at dawn. Forty years I have been telling that joke.",
		"The street clocks all stopped at 3:12. Same minute, the whole city. My mother was stirring this same pot."]}, "Idle_Neutral")
	person("Idris Vell", "M_Suit", Vector3(6.6, 0, -69.0), 90, "Memory broker", {"lines": [
		"I buy the first time you saw the sea, the smell of a house, the name of a dog. I pay well. You will not miss it. That is rather the point.",
		"Somebody once sold me an entire summer. He comes by every week to ask if I have anything warm.",
		"There is one memory I will not sell. I do not know what it is. I only know the note says: DO NOT SELL."]}, "Idle_Neutral")
	person("Nine", "M_Casual_Hoodie", Vector3(-7.2, 0, -50.4), 270, "Fixer", {"lines": [
		"You want up? The lift by the paper flowers still works. Nobody watches the roofs. There is nothing up there but the whale.",
		"Do not go west past the fifth street. The water came up one night, and the repossessors came after it.",
		"The trains? They do not run. Except the one, and that one does not run either. It waits."]}, "Idle")
	anchor("giver", Vector3(-5.0, 0, -13.0), 180)
	anchor("board", Vector3(5.6, 0, -9.8), 180)
	anchor("vendor", Vector3(-7.0, 0, -57.6), 270)
	board("NOCTURNE CITY  -  ALL ARRIVALS", 21.0, 5.0, 0, CYAN, 9.0)
	board("STACKS", -27.0, 46.0, 0, AMBER, 4.0)


func _cable_row() -> void:
	zone("CableRow", Vector3(10, 4, -39), 170.0)
	# A night market along the south side, under strings of lamps.
	var cloths := [[PINK, Color(0.9, 0.8, 0.7)], [Color(0.2, 0.5, 0.7), Color(0.85, 0.85, 0.8)], [AMBER, Color(0.4, 0.15, 0.12)], [VIOLET, Color(0.8, 0.75, 0.9)], [Color(0.2, 0.6, 0.4), Color(0.9, 0.9, 0.75)]]
	var goods := [["Prop_Mug", 1.3, 0.0], ["Pickup_Jar", 0.45, 0.27], ["Prop_Ammo_Small", 0.9, 0.0], ["Prop_Clamp", 0.7, 0.0], ["Plant_1", 0.25, 0.0], ["Prop_HealthPack_Tube", 1.3, 0.18], ["Prop_Fan_Small", 0.3, 0.0], ["Prop_Syringe", 1.4, 0.05]]
	for i in 5:
		var x := 14.5 + i * 6.4
		stall(x, -34.6, 180, (cloths[i][0] as Color).darkened(0.25), cloths[i][1], [goods[i], goods[(i + 3) % 8], goods[(i + 5) % 8], goods[(i + 1) % 8]])
	for i in 12:
		var x := 12.0 + i * 3.0
		cable(Vector3(x, 5.0, -33.0), Vector3(x + 3.0, 5.0, -37.4 if i % 2 else -33.0), 0.4, 0.04)
		ball(Vector3(x + 1.5, 4.5, -34.6), 0.17, paint([AMBER, PINK, CYAN][i % 3], 4.0))
	neon("NIGHT MARKET", Vector3(38, 7.4, -32.3), 180, 1.3, AMBER)
	neon("EVERY HOUR IS LATE", Vector3(37.5, 14.0, -45.7), 0, 1.4, VIOLET)
	neon("SLEEP IS A SUBSCRIPTION", Vector3(-39, 16.0, -32.2), 180, 0.95, CYAN)
	blade("NOODLES", Vector3(45.6, 11.0, -45.9), Vector3(0, 0, 1), 1.0, AMBER)
	blade("BATHS", Vector3(29.6, 11.0, -32.1), Vector3(0, 0, -1), 1.2, CYAN)
	person("Little Moth", "F_Punk", Vector3(20.9, 0, -33.0), 0, "Keeps other people's light", {"lines": [
		"This one is a sunrise. This one is a kitchen, about four in the afternoon. This one is just Tuesday.",
		"Up on the roofs there is an old man with a radio. He listens to the day side. He says somebody over there is humming."]}, "Idle")
	# A court behind the market that is only on the way to somewhere if you live here.
	light(Vector3(27, 3.2, -52), AMBER, 1.4, 8.0)
	light(Vector3(35, 3.6, -72), PINK, 2.4, 12.0)
	_pave(36, -71, 21, 17, walkway, 0.05)
	for i in 7:
		var at := Vector3(27.5 + i * 2.8, 5.2 + sin(i * 1.7) * 0.8, -70.0 + cos(i * 2.1) * 4.0)
		cable(at + Vector3(0, 2.2, 0), at, 0.0, 0.03)
		tube(at - Vector3(0, 0.7, 0), 0.34, 0.7, paint(Color(1.0, 0.4, 0.2), 1.9), 1.0, false, 12)
	block(Vector3(36.0, 0.55, -76.5), Vector3(9.0, 1.1, 0.9), shell)
	block(Vector3(36.0, 1.14, -76.4), Vector3(9.4, 0.09, 1.3), dark, 0, false)
	block(Vector3(36.0, 1.6, -78.7), Vector3(10.0, 3.2, 0.3), steel)
	block(Vector3(36.0, 3.3, -77.0), Vector3(10.4, 0.12, 3.8), paint(Color(0.3, 0.07, 0.08), 0.0, 0.0, 0.5), 0, false, Vector3(8, 0, 0))
	for i in 5:
		tube(Vector3(32.4 + i * 1.8, 0, -75.2), 0.24, 0.66, steel, 1.0, true, 10)
		art("Prop_Mug", pose(Vector3(32.4 + i * 1.8, 1.19, -76.3), i * 50.0))
	neon("THE LAST TABLE", Vector3(36, 4.3, -75.6), 0, 0.8, PINK)
	person("Grandmother Wei", "F_Worker", Vector3(35.0, 0, -77.7), 180, "The Last Table", {"lines": [
		"You found the back way in. Good. People who find the back way in are allowed to stay until they are warm.",
		"The first winter here lasted eleven years, because nobody had agreed yet on what a winter was.",
		"My husband drove the 3:12. If you see his train, tell him the soup is on."]}, "Idle_Neutral")
	cache("CourtLocker", Vector3(45.0, 0, -77.4), 200, "Open the kitchen locker", [["ration_pack", 6], ["repair_kit", 1], ["copper_wire", 8]])
	anchor("noc_court", Vector3(30.5, 0, -68), 0)


# --- the lift into space ---------------------------------------------------------------------------

func _lift() -> void:
	zone("Lift", LIFT + Vector3(0, 80, 0), 900.0)
	tube(LIFT, 9.0, 3.0, shell, 0.86, true, 12)
	tube(LIFT + Vector3(0, 3, 0), 6.4, 9.0, skins[0], 0.8, true, 12)
	tube(LIFT + Vector3(0, 12, 0), 5.2, 22.0, shell, 0.42, false, 12)
	for y in [3.05, 12.0, 20.0, 28.0]:
		ring(LIFT + Vector3(0, y, 0), 7.9 - y * 0.16, 0.16, paint(AMBER, 3.6))
	for i in 6:
		var way := TAU * i / 6.0
		var out := Vector3(cos(way), 0, sin(way))
		bar(LIFT + out * 14.5 + Vector3(0, -0.5, 0), LIFT + out * 4.0 + Vector3(0, 27, 0), 1.3, shell)
		solid_round(LIFT + out * 14.0, 1.0, 4.0)
		ball(LIFT + out * 14.4 + Vector3(0, 1.6, 0), 0.4, paint(AMBER, 4.0))
	# The cable, and what goes up and down it.
	tube(LIFT + Vector3(0, 30, 0), 0.75, 760.0, paint(Color(0.4, 0.42, 0.5), 0.25, 0.7, 0.3), 0.8, false, 10)
	for i in 16:
		ring(LIFT + Vector3(0, 60.0 + i * 45.0, 0), 1.5, 0.35, paint(AMBER, 5.0))
	lane(LIFT + Vector3(2.7, 30, 0), LIFT + Vector3(2.7, 700, 0), 5, 26.0, "pod", 21)
	lane(LIFT + Vector3(-2.7, 700, 0), LIFT + Vector3(-2.7, 30, 0), 5, 22.0, "pod", 22)
	neon("THE LONG LIFT", LIFT + Vector3(0, 7.4, 6.6), 0, 1.3, AMBER)
	block(LIFT + Vector3(0, 1.5, 8.6), Vector3(3.4, 3.2, 0.5), dark, 0, false)
	block(LIFT + Vector3(0, 3.2, 8.7), Vector3(3.8, 0.16, 0.6), paint(AMBER, 4.0), 0, false)
	light(LIFT + Vector3(0, 4.0, 12.0), AMBER, 3.4, 15.0)
	passage("LongLift", LIFT + Vector3(0, 1.4, 9.0), "Ride up to the Halfway Stop", STOP + Vector3(0, 0.15, 7.4), 180.0, Vector3(3.2, 2.8, 0.8))
	person("Orsolya Kade", "F_Suit", LIFT + Vector3(5.4, 0, 14.6), 200, "Lift warden", {"lines": [
		"Nineteen hours to the top. Four minutes to the Halfway Stop. Most people find that four minutes is enough.",
		"The cable hums when a car comes down heavy. When it hums and no car comes, we write it in the book.",
		"There was a city on the day side as well. Same plan, same streets. We were meant to be the spare."]}, "Idle")
	anchor("noc_lift", LIFT + Vector3(-5.0, 0, 15.0), 180)
	# Halfway: a ring of floor round the cable, with the whole city under it.
	zone("Halfway", STOP, 125.0)
	for i in 12:
		var way := TAU * (i + 0.5) / 12.0
		var out := Vector3(cos(way), 0, sin(way))
		var yaw := 90.0 - rad_to_deg(way)
		block(STOP + out * 7.4 - Vector3(0, 0.15, 0), Vector3(5.8, 0.3, 6.2), glass if i % 2 else shell, yaw)
		block(STOP + out * 10.4 + Vector3(0, 2.0, 0), Vector3(5.7, 4.0, 0.2), glass, yaw)
		block(STOP + out * 10.4 + Vector3(0, 1.05, 0), Vector3(5.7, 0.1, 0.3), steel, yaw, false)
		block(STOP + out * 10.4 + Vector3(0, -0.2, 0), Vector3(5.8, 0.5, 0.5), steel, yaw, false)
		block(STOP + out * 4.5 + Vector3(0, 2.0, 0), Vector3(2.6, 4.6, 0.3), shell, yaw)
		block(STOP + out * 4.68 + Vector3(0, 3.4, 0), Vector3(2.0, 0.12, 0.1), paint(AMBER, 3.0), yaw, false)
		var edge := Vector3(cos(way + TAU / 24.0), 0, sin(way + TAU / 24.0)) * 10.7
		bar(STOP + edge, STOP + edge + Vector3(0, 4.2, 0), 0.22, steel)
	tube(STOP + Vector3(0, 4.2, 0), 11.2, 0.5, shell, 0.86, true, 24)
	for i in 4:
		var way := TAU * (i + 0.5) / 4.0
		light(STOP + Vector3(cos(way) * 7.4, 3.4, sin(way) * 7.4), Color(1.0, 0.8, 0.55), 1.5, 9.0)
	dim(STOP + Vector3(0, 2, 0), Vector3(23, 6, 23), Color(0.5, 0.5, 0.7), 0.5)
	passage("LongLiftDown", STOP + Vector3(0, 1.4, 5.0), "Ride down to the city", LIFT + Vector3(0, 0.15, 12.6), 180.0, Vector3(2.4, 2.8, 0.9))
	for spot in [Vector3(-8.6, 0, 1.6), Vector3(8.6, 0, -1.6), Vector3(-2.0, 0, -8.7)]:
		block(STOP + spot + Vector3(0, 0.25, 0), Vector3(1.0, 0.5, 1.0) if absf(spot.x) < 5.0 else Vector3(0.8, 0.5, 2.6), steel)
	person("Bastian Roe", "M_Adventurer", STOP + Vector3(7.6, 0, 3.4), 60, "Got off halfway", {"lines": [
		"I bought a ticket to the top. The doors opened here, and I thought: well, look at that. That was six years ago.",
		"From here you can see where the streets were meant to go on. All the way to the edge of the light.",
		"Count the cars. One of them has no lamps, and it only ever goes up."]}, "Idle_Neutral")
	cache("LostLuggage", STOP + Vector3(-7.4, 0, -3.8), 60, "Look through the lost luggage", [["circuit_board", 4], ["ration_pack", 3], ["copper_coil", 2]])
	anchor("noc_halfway", STOP + Vector3(-7.6, 0, 4.0), 120)


# --- over the roofs ------------------------------------------------------------------------------

func _roofs() -> void:
	zone("Roofs", Vector3(10, 31, -54), 150.0)
	var a := Vector3(-17, 34, -54)
	var b := Vector3(17, 30, -54)
	var c := Vector3(37.5, 29, -54)
	parapet(a.x, a.z, 16, 16, a.y, {"E": [0.0, 3.0]})
	parapet(b.x, b.z, 16, 16, b.y, {"W": [0.0, 3.0], "E": [0.0, 2.6]})
	parapet(c.x, c.z, 17, 16, c.y, {"W": [0.0, 2.6]})
	for one: Array in [[Vector3(-9.0, 34.0, -54), 3.0, 18.0, 4.0], [Vector3(25.0, 30.0, -54), 2.6, 4.0, 1.0]]:
		var top: Vector3 = one[0]
		var run: float = one[2]
		var rise: float = one[3]
		ramp(top, 90, one[1], run, rise, shell)
		var tilt := rad_to_deg(atan2(rise, run))
		var long := sqrt(run * run + rise * rise)
		for side in [-1.0, 1.0]:
			var mid := top + Vector3(run * 0.5, -rise * 0.5, side * (one[1] * 0.5 - 0.08))
			solid(mid + Vector3(0, 0.7, 0), Vector3(0.12, 1.4, long), 90, Vector3(tilt, 0, 0))
			block(mid + Vector3(0, 1.1, 0), Vector3(0.1, 0.1, long), steel, 90, false, Vector3(tilt, 0, 0))
			block(mid + Vector3(0, 0.08, 0), Vector3(0.08, 0.08, long), paint(CYAN, 3.0), 90, false, Vector3(tilt, 0, 0))
			for i in int(run / 2.0) + 1:
				var t := i * 2.0 / run
				var foot := top + Vector3(run * t, -rise * t, side * (one[1] * 0.5 - 0.08))
				bar(foot, foot + Vector3(0, 1.1, 0), 0.07, steel)
	# The lift at the street, and where it comes out.
	_pave(-17, -63.5, 16, 3, walkway, 0.05)
	block(Vector3(-11.4, 1.5, -62.3), Vector3(2.4, 3.0, 0.5), dark, 0, false)
	block(Vector3(-11.4, 3.1, -62.4), Vector3(2.6, 0.12, 0.7), paint(VIOLET, 4.0), 0, false)
	neon("ROOF", Vector3(-11.4, 3.9, -62.3), 180, 0.55, VIOLET)
	light(Vector3(-11.4, 2.6, -63.6), VIOLET, 1.6, 6.0)
	passage("RoofLift", Vector3(-11.4, 1.4, -62.6), "Take the service lift to the roof", a + Vector3(-3.0, 0.15, 3.4), 270.0, Vector3(2.2, 2.6, 0.7))
	block(a + Vector3(-6.2, 1.6, 3.4), Vector3(2.6, 3.2, 3.0), shell)
	block(a + Vector3(-4.86, 1.4, 3.4), Vector3(0.1, 2.6, 1.9), dark, 0, false)
	block(a + Vector3(-4.84, 2.8, 3.4), Vector3(0.14, 0.1, 2.1), paint(VIOLET, 4.0), 0, false)
	passage("RoofLiftDown", a + Vector3(-4.7, 1.4, 3.4), "Take the lift down to the street", Vector3(-6.6, 0.15, -63.6), 90.0, Vector3(0.7, 2.6, 2.0))
	# First roof: pigeon lofts turned into a garden.
	for i in 4:
		block(a + Vector3(-4.5 + i * 3.0, 0.3, -5.6), Vector3(2.4, 0.6, 1.4), paint(Color(0.22, 0.14, 0.1)))
		for k in 3:
			stand_at(["Bush_1", "Plant_2", "Bush_3", "Plant_1"][(i + k) % 4], a + Vector3(-5.2 + i * 3.0 + k * 0.7, 0.58, -5.6), i * 40.0 + k * 90.0, 0.28)
		block(a + Vector3(-4.5 + i * 3.0, 2.1, -5.6), Vector3(2.4, 0.08, 0.2), paint(Color(0.85, 0.45, 1.0), 4.0), 0, false)
	light(a + Vector3(0, 1.7, -4.8), Color(0.85, 0.5, 1.0), 2.2, 10.0)
	block(a + Vector3(3.6, 0.3, 6.6), Vector3(3.0, 0.6, 0.8), steel)
	art("Roof_VentL", pose(a + Vector3(5.2, 0, 1.0 + 3.4), 90, 0.9))
	# Second roof: water tanks and the back of a sign.
	for i in 2:
		var tank := b + Vector3(-3.6 + i * 7.2, 0, -4.8)
		for k in 4:
			var leg := Vector3(cos(TAU * k / 4.0 + 0.78), 0, sin(TAU * k / 4.0 + 0.78)) * 1.3
			bar(tank + leg, tank + leg + Vector3(0, 1.8, 0), 0.16, steel)
		tube(tank + Vector3(0, 1.8, 0), 1.7, 2.8, weathered(Color(0.3, 0.2, 0.15), Color(0.15, 0.1, 0.09), 0.1, 0.8, 0.2), 1.0, false, 14)
		tube(tank + Vector3(0, 4.6, 0), 1.9, 0.9, steel, 0.05, false, 14)
		solid_round(tank, 1.6, 5.0)
	block(b + Vector3(0, 5.0, 7.4), Vector3(13.0, 4.4, 0.3), dark, 0, false)
	sign_text("SLEEP", b + Vector3(0, 5.0, 7.6), 0, 3.4, CYAN)
	for x in [-5.0, 0.0, 5.0]:
		bar(b + Vector3(x, 0, 6.4), b + Vector3(x, 6.8, 7.2), 0.16, steel)
	light(b + Vector3(0, 4.5, 5.6), CYAN, 1.8, 11.0)
	# Third roof: the old man with the radio.
	art("Roof_Radar", pose(c + Vector3(5.4, 0, -4.8), 200, 1.4))
	solid_round(c + Vector3(5.4, 0, -4.8), 1.2, 3.0)
	block(c + Vector3(4.6, 1.25, 4.2), Vector3(4.4, 2.5, 3.4), weathered(Color(0.35, 0.18, 0.12), Color(0.2, 0.12, 0.1), 0.2, 0.7, 0.2))
	block(c + Vector3(4.4, 2.62, 4.1), Vector3(5.2, 0.14, 4.4), steel, 0, false, Vector3(0, 0, 5))
	block(c + Vector3(2.36, 1.3, 4.6), Vector3(0.06, 0.8, 1.2), paint(Color(1.0, 0.7, 0.35), 2.0), 0, false)
	prop("Prop_Desk_Small", c + Vector3(0.6, 0, 6.4), 180)
	art("Prop_Computer", pose(c + Vector3(-1.6, 0, 6.4), 180, 0.8))
	art("Prop_SatelliteDish", pose(c + Vector3(-5.8, 0, 5.4), 140, 0.6))
	light(c + Vector3(0.8, 2.2, 4.8), AMBER, 1.8, 7.0)
	for i in 6:
		cable(c + Vector3(-6 + i * 2.2, 3.0, -7.0), c + Vector3(-4.6 + i * 2.2, 3.4, 6.8), 0.7, 0.03)
	person("Osk", "M_Worker", c + Vector3(0.4, 0, 4.9), 20, "Listens to the day side", {"lines": [
		"Shh. There. Did you get it? No. Nobody gets it the first time.",
		"The day city stopped answering at 3:12. All but one channel. It is a woman, humming. Same tune, forty years. She has never once coughed.",
		"The whale is not an advertisement. It was, once. The company is gone. The whale kept going round. I think that is allowed."]}, "Idle")
	cache("RadioShack", c + Vector3(-6.2, 0, -5.6), 45, "Open the box of spare valves", [["circuit_board", 6], ["copper_coil", 4], ["copper_wire", 10], ["repair_kit", 1]])
	anchor("noc_roof", c + Vector3(-2.6, 0, 0.4), 90)
	passage("RoofLadder", c + Vector3(-2.0, 1.0, -7.3), "Climb down the fire ladder", Vector3(35.5, 0.15, -64.6), 0.0, Vector3(1.6, 1.8, 0.8))
	for side in [-0.4, 0.4]:
		bar(c + Vector3(-2.0 + side, 2.4, -8.15), Vector3(35.5 + side, 0, -62.3), 0.08, steel)
	for i in 48:
		block(Vector3(35.5, 0.4 + i * 0.62, -62.25), Vector3(0.8, 0.05, 0.05), steel, 0, false)
	passage("FireLadder", Vector3(35.5, 1.3, -62.4), "Climb the fire ladder", c + Vector3(-2.0, 0.15, -5.2), 180.0, Vector3(1.6, 2.2, 0.8))


## Like art, at any height, for small things that nobody walks into.
func stand_at(piece: String, at: Vector3, yaw: float, scale: float) -> void:
	art(piece, pose(at, yaw, scale))


# --- Noon Park -----------------------------------------------------------------------------------

func _noon_park() -> void:
	zone("NoonPark", Vector3(86, 4, 26), 200.0)
	var c := Vector3(86, 0, 26)
	var day := Color(1.0, 0.86, 0.62)
	tube(c - Vector3(0, 0.3, 0), 24.0, 0.36, walkway, 1.0, false, 48)
	tube(c - Vector3(0, 0.3, 0), 21.5, 0.4, weathered(Color(0.13, 0.3, 0.08), Color(0.2, 0.36, 0.1), 0.0, 0.95, 0.3), 1.0, false, 48)
	tube(c - Vector3(0, 0.3, 0), 5.6, 0.44, walkway, 1.0, false, 32)
	# A lamp the size of a house, on an arm that leans over the grass.
	var sun := c + Vector3(0, 21.0, 0)
	for side in [-1.0, 1.0]:
		var last := c + Vector3(27.0, -1.0, side * 7.0)
		for i in 7:
			var t := (i + 1) / 7.0
			var next := c + Vector3(27.0 + 4.0 * sin(t * PI * 0.6) - 31.0 * t * t, 24.0 * sin(t * PI * 0.5), side * 7.0 * (1.0 - t))
			bar(last, next, 1.2 - t * 0.5, shell)
			last = next
		solid_round(c + Vector3(27.0, 0, side * 7.0), 1.1, 5.0)
	tube(sun + Vector3(0, 0.4, 0), 6.2, 2.0, shell, 0.4, false, 24)
	tube(sun, 5.8, 0.4, paint(day, 9.0), 1.0, false, 32)
	ring(sun + Vector3(0, 0.3, 0), 6.5, 0.4, steel)
	light(sun - Vector3(0, 2.5, 0), day, 16.0, 40.0, true)
	light(c + Vector3(0, 6.0, 0), day, 1.2, 26.0)
	tube(c, 1.9, 0.9, shell, 1.1, true, 20)
	water(c + Vector3(0, 0.92, 0), 1.9, Color(0.2, 0.45, 0.5), 0.2)
	motes(c + Vector3(0, 5.0, 0), Vector3(30, 9, 30), 70, Color(1.0, 0.9, 0.6, 0.7), 0.05, 0.05, 0.3, 1.6, 9.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 9:
		var way := TAU * i / 9.0 + 0.2
		var at := c + Vector3(cos(way), 0, sin(way)) * (16.0 + (i % 3) * 1.6)
		if absf(at.z - c.z) < 4.5 and at.x < c.x: # the way in
			continue
		art(["Tree_Blob_1", "Tree_Blob_2", "Tree_Blob_3"][i % 3], pose(at, i * 77.0, rng.randf_range(1.1, 1.7)))
		solid_round(at, 0.45, 4.0)
	for i in 60:
		var way := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(6.5, 21.0)
		art(["Grass_1", "Grass_2", "Grass_3", "Plant_1", "Bush_2"][i % 5], pose(c + Vector3(way.x, 0.06, way.y), rng.randf() * 360.0, rng.randf_range(0.3, 0.6)), Color.WHITE, 0.0, false)
	for i in 5:
		var way := TAU * i / 5.0 + 0.9
		var at := c + Vector3(cos(way), 0, sin(way)) * 8.4
		var yaw := 90.0 - rad_to_deg(way)
		block(at + Vector3(0, 0.45, 0), Vector3(2.6, 0.1, 0.7), paint(Color(0.35, 0.2, 0.12)), yaw)
		block(at + Vector3(0, 0.22, 0), Vector3(2.2, 0.4, 0.4), steel, yaw, false)
	for i in 4: # people who lie on the grass
		var at: Vector3 = c + [Vector3(9.5, 0.07, -8.5), Vector3(11.0, 0.07, -6.5), Vector3(-7.0, 0.07, 11.5), Vector3(2.0, 0.07, 14.0)][i]
		block(at + Vector3(0, 0.02, 0), Vector3(1.1, 0.03, 2.1), paint([PINK, CYAN, AMBER, GREEN][i].darkened(0.3)), i * 50.0, false)
	neon("NOON PARK\nOPEN ALL DAY", Vector3(61.6, 3.6, 19.0), -90, 0.8, AMBER)
	for z in [16.6, 21.4]:
		block(Vector3(61.8, 1.8, z), Vector3(0.2, 3.8, 0.2), steel)
	person("Piet Lindqvist", "M_Casual_2", c + Vector3(-4.2, 0.1, 4.6), 200, "Keeps the sun", {"lines": [
		"She burns for sixteen hours and rests for none. I change the filament from a balloon. I have only fallen once.",
		"Look at the trees. They lean toward her. They think she is real. I have never had the heart.",
		"Children here draw the sun with an arm on it."]}, "Idle_Neutral")
	person("Amara", "F_Casual", c + Vector3(5.6, 0.1, -6.0), 130, "On her day off", {"lines": [
		"Ten minutes a day, the doctor said. I have been here since yesterday. If there is a yesterday.",
		"I was born on Industria. I sold that one, though. The first morning. I needed the rent."]}, "Idle")
	anchor("noc_park", c + Vector3(-9.0, 0.1, -3.0), 90)
	cache("GardenersBox", c + Vector3(3.2, 0.1, 18.6), 180, "Open the gardener's box", [["ration_pack", 4], ["wood_plank", 10], ["repair_kit", 1]])


# --- the Drowned Blocks ----------------------------------------------------------------------------

func _drowned() -> void:
	zone("Drowned", Vector3(-88, 6, -42), 210.0)
	water(Vector3(-88, 0.16, -42), 36.0, Color(0.035, 0.1, 0.14), 0.22)
	# Towers that lean on each other. skins[3] has nearly no lights left.
	var leaning := [[-74, -18, 14, 16, 30, 0.0, 5.0], [-101, -20, 16, 15, 38, 4.0, -7.0], [-76, -68, 15, 16, 34, -6.0, 3.0], [-104, -64, 17, 17, 26, 5.0, 8.0]]
	for one: Array in leaning:
		block(Vector3(one[0], one[4] * 0.5 - 3.0, one[1]), Vector3(one[2], one[4], one[3]), skins[3], 0, true, Vector3(one[5], 0, one[6]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	var others: Array[Vector3] = [Vector3(-81.1, 0.1, -32.2), Vector3(-86.0, 0.1, -46.4), Vector3(-91.5, 0.1, -45.0)] # the post, the fire and the crate
	for i in 60: # what floated out of them
		var way := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(9.0, 32.0)
		var at := Vector3(-88 + way.x, 0.1, -42 + way.y)
		var lies := pose(at, rng.randf() * 360.0, rng.randf_range(0.7, 1.0), Vector3(rng.randf_range(-24, 24), 0, rng.randf_range(-70, 70)))
		if others.any(func(one: Vector3) -> bool: return one.distance_to(at) < 2.6) or absf(at.z + 39.0) < 7.0 or leaning.any(func(one: Array) -> bool: return absf(at.x - one[0]) < one[2] * 0.5 + 3.5 and absf(at.z - one[1]) < one[3] * 0.5 + 3.5):
			continue
		others.append(at)
		art(["Prop_Crate", "Prop_Barrel1", "Prop_Chair", "Prop_Locker", "Prop_Barrel2_Open"][i % 5], lies)
	for i in 7:
		var at := Vector3(-66.0 - i * 7.4, 0, -46.5 if i % 2 else -31.5)
		bar(at - Vector3(0, 0.5, 0), at + Vector3(rng.randf_range(-1.4, 1.4), 5.0, rng.randf_range(-1, 1)), 0.14, steel)
		if i % 3 == 0:
			light(at + Vector3(0, 4.0, 0), CYAN, 1.3, 9.0)
	# A shop sign that has gone on working under the water.
	block(Vector3(-93, 0.1, -52), Vector3(5.0, 0.1, 1.6), dark, 24, false)
	sign_text("OPEN", Vector3(-93, 1.2, -52), 24, 1.6, PINK)
	light(Vector3(-93, 0.9, -51), PINK, 2.4, 10.0)
	light(Vector3(-84, 2.4, -27), VIOLET, 2.0, 12.0)
	motes(Vector3(-88, 1.4, -42), Vector3(56, 1.2, 50), 70, Color(0.4, 0.5, 0.65, 0.05), 8.0, 0.1, 0.3, 0.0, 10.0)
	# A raft of doors that the repossessors use as a post.
	for i in 5:
		block(Vector3(-90.0 + i * 2.2, 0.12, -40.0 + (i % 2) * 0.5), Vector3(2.0, 0.24, 5.4), weathered(Color(0.25, 0.2, 0.16), Color(0.15, 0.12, 0.1), 0.1, 0.8, 0.2), i * 3.0 - 6.0)
	tube(Vector3(-86.0, 0.2, -46.4), 0.45, 0.9, steel, 1.0, true, 12)
	light(Vector3(-86.0, 1.7, -46.0), Color(1.0, 0.45, 0.15), 2.6, 10.0)
	motes(Vector3(-86.0, 1.5, -46.4), Vector3(0.4, 0.5, 0.4), 18, Color(1.0, 0.5, 0.15, 1.0), 0.1, 1.2, 0.4, 5.0, 1.4)
	prop("Prop_Crate_Large", Vector3(-91.5, 0.1, -45.0), 20)
	board("FLOODED  -  PROPERTY OF THE LENDER", -60.0, -32.2, 60, PINK, 8.0)
	camp("Repossessors", Vector3(-86, 0.4, -41), ["appraiser:chief", "debt_collector", "debt_collector", "syndicate_trooper"], 7, 7.0, 300.0)
	cache("LendersCase", Vector3(-104.0, 0.1, -42.0), 90, "Open the lender's case", [["steel_component", 5], ["circuit_board", 5], ["copper_coil", 3], ["ammo_rifle", 40]])
	for at in [Vector3(-80, 0, -56), Vector3(-98, 0, -33), Vector3(-70, 0, -30)]:
		resource("scrap_pile", at, at.x * 9.0)
	anchor("noc_drowned", Vector3(-60, 0, -38), 90)


# --- the Stacks -----------------------------------------------------------------------------------

## Homes made of cargo boxes. Boards run from one level to the next, up to a crow's nest over the pads.
func _stacks() -> void:
	zone("Stacks", Vector3(0, 5, 82), 190.0)
	var paints := [Color(0.36, 0.13, 0.1), Color(0.1, 0.24, 0.32), Color(0.34, 0.26, 0.1), Color(0.14, 0.26, 0.17), Color(0.24, 0.14, 0.28)]
	# x, z, floor, turned, colour
	var boxes := [[-18, 74, 0, 0, 0], [-10, 74, 0, 0, 1], [10, 74, 0, 0, 2], [18, 74, 0, 0, 3], [-18, 86, 0, 0, 4], [-10, 86, 0, 0, 2], [10, 86, 0, 0, 0], [18, 86, 0, 0, 1],
		[-10, 74, 1, 0, 3], [-18, 86, 1, 0, 1], [-10, 86, 1, 0, 0], [10, 86, 1, 0, 4], [18, 74, 1, 0, 1], [-18, 86, 2, 0, 2], [10, 86, 2, 0, 3], [18, 86, 1, 0, 2], [18, 86, 2, 0, 0], [18, 86, 3, 0, 4]]
	for one: Array in boxes:
		var at := Vector3(one[0], 1.4 + one[2] * 2.8, one[1])
		block(at, Vector3(7.6, 2.8, 4.6), weathered(paints[one[4]], (paints[one[4]] as Color).darkened(0.45), 0.3, 0.6, 0.25))
		var front := -1.0 if int(one[1]) == 74 else 1.0
		for side in [-1.0, 1.0]:
			block(at + Vector3(side * 2.1, 0.3, front * 2.33), Vector3(1.5, 0.9, 0.06), paint([Color(1.0, 0.65, 0.3), Color(0.5, 0.8, 1.0), Color(1.0, 0.4, 0.55)][(int(one[4]) + int(one[2])) % 3], 1.5), 0, false)
		block(at + Vector3(0, -0.35, front * 2.33), Vector3(1.1, 2.0, 0.08), dark, 0, false)
		for i in 6:
			block(at + Vector3(-3.3 + i * 1.32, 0, -front * 2.33), Vector3(0.12, 2.6, 0.08), steel, 0, false)
	# The way up: ground, first, second, third, fourth.
	ramp(Vector3(-18, 2.8, 76.3), 0, 2.0, 5.6, 2.8, steel) # up from the lane between the rows
	block(Vector3(-18, 0.8, 77.4), Vector3(1.9, 1.6, 2.2), steel) # nobody ends up under it
	block(Vector3(-18, 0.3, 79.4), Vector3(1.9, 0.7, 1.8), steel)
	block(Vector3(-14, 5.55, 80.2), Vector3(2.0, 0.1, 0.1), steel, 0, false)
	ramp(Vector3(-13.9, 5.6, 73.4), 270, 2.6, 5.2, 2.8, steel)
	block(Vector3(-10, 5.5, 80.0), Vector3(1.8, 0.2, 8.2), steel) # across the lane
	ramp(Vector3(-14.4, 8.4, 86), 90, 2.0, 5.6, 2.8, steel)
	block(Vector3(-9.0, 5.5, 86), Vector3(1.0, 0.2, 2.0), steel, 0, false)
	block(Vector3(-4, 8.3, 88.0), Vector3(20.6, 0.2, 1.8), steel) # the long board
	ramp(Vector3(14.4, 11.2, 86), 270, 2.0, 5.0, 2.8, steel)
	for x in [-14.0, 6.0]:
		bar(Vector3(x, 8.3, 88.9), Vector3(x, 0, 89.4), 0.16, steel)
	bar(Vector3(-4, 8.3, 88.9), Vector3(-4, 0, 89.4), 0.16, steel)
	# The nest on the top.
	var nest := Vector3(18, 11.2, 86)
	for side in [-1.0, 1.0]:
		block(nest + Vector3(0, 0.5, side * 2.2), Vector3(7.4, 1.0, 0.1), steel)
	block(nest + Vector3(3.7, 0.5, 0), Vector3(0.1, 1.0, 4.4), steel)
	bar(nest + Vector3(3.2, 0, -1.8), nest + Vector3(3.2, 7.0, -1.8), 0.14, steel)
	block(nest + Vector3(2.2, 6.2, -1.8), Vector3(2.0, 1.1, 0.05), paint(PINK, 0.8), 0, false)
	ball(nest + Vector3(3.2, 7.1, -1.8), 0.22, paint(AMBER, 5.0))
	light(nest + Vector3(1, 2.4, 0), AMBER, 1.8, 8.0)
	prop("Prop_Chair", nest + Vector3(1.4, 0, -0.6), 200)
	cache("CrowsNest", nest + Vector3(2.7, 0, 1.4), -90, "Open the crow's tin", [["ammo_rifle", 40], ["circuit_board", 3], ["ration_pack", 3], ["steel_component", 3]])
	anchor("noc_nest", nest + Vector3(-1.6, 0, 0.6), 0)
	# The lane between the rows: washing, lamps and a stove.
	for i in 6:
		var x := -20.0 + i * 8.0
		cable(Vector3(x, 5.0, 76.4), Vector3(x + 1.0, 5.0, 83.6), 0.5, 0.03)
		for k in 4:
			block(Vector3(x + 0.2 * k, 4.2 - 0.1 * (k % 2), 77.6 + k * 1.5), Vector3(0.05, 0.9, 0.8), paint([PINK, Color(0.8, 0.8, 0.75), CYAN, AMBER][(i + k) % 4].darkened(0.35), 0.0, 0.0, 1.0), 0, false)
	for x in [-14.0, 0.0, 14.0]:
		light(Vector3(x, 3.4, 80), [AMBER, PINK, CYAN][int(x + 14) / 14], 2.0, 10.0)
	tube(Vector3(0, 0, 80), 0.5, 0.8, steel, 0.9, true, 12)
	motes(Vector3(0, 1.1, 80), Vector3(0.4, 0.4, 0.4), 16, Color(1.0, 0.5, 0.15, 1.0), 0.09, 1.0, 0.4, 5.0, 1.3)
	light(Vector3(0, 1.6, 80), Color(1.0, 0.5, 0.2), 2.0, 8.0)
	person("Dov", "M_Punk", Vector3(1.9, 0, 80.6), 80, "Lives on the third floor", {"lines": [
		"Boxes come down the lift full and go up empty. Except for these. These got off.",
		"My kid has a nest on the top. Go up by the boards. If the flag is out, knock."]}, "Idle")
	person("Sunniva", "F_Adventurer", Vector3(-4.6, 0, 77.6), 200, "Mends coats", {"lines": [
		"Everybody wants pockets. Nobody says what for.",
		"I had a coat that remembered the rain on Pelagos. I sold it by mistake. If you see somebody who smells of salt, stop them."]}, "Idle_Neutral")
	anchor("noc_stacks", Vector3(4.6, 0, 78.2), 90)


# --- the yard where cars go to be forgotten -----------------------------------------------------------

func _yard() -> void:
	zone("Yard", Vector3(76, 3, 82), 150.0)
	var c := Vector3(76, 0, 80)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for i in 9:
		var way := TAU * i / 9.0 + 0.35
		var at := c + Vector3(cos(way), 0, sin(way)) * 15.0
		if at.x < c.x - 11.0:
			continue # the way in
		at.y = on(at.x, at.z).y
		for level in 1 + i % 3:
			var piece: String = ["Rover_1", "Rover_Round", "Rover_2"][(i + level) % 3]
			art(piece, pose(at + Vector3(0, level * 1.9, 0), rng.randf() * 360.0, 0.8, Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-10, 10))), Color(0.32, 0.27, 0.26))
		solid(at + Vector3(0, 2.0, 0), Vector3(4.2, 5.0, 4.6), i * 40.0)
	# A crane that still turns its lamp.
	var foot := on(c.x + 6, c.z + 19)
	bar(foot, foot + Vector3(0, 19, 0), 1.0, steel)
	bar(foot + Vector3(0, 18.5, 0), foot + Vector3(-11, 20.5, -15), 0.7, steel)
	bar(foot + Vector3(-11, 20.5, -15), foot + Vector3(-11, 9.0, -15), 0.08, steel)
	solid_round(foot, 0.8, 8.0)
	light(foot + Vector3(-11, 8.4, -15), Color(1.0, 0.85, 0.7), 5.0, 18.0)
	ball(foot + Vector3(-11, 9.0, -15), 0.35, paint(Color(1.0, 0.85, 0.7), 5.0))
	clear_way([Vector2(50, 58), Vector2(62, 78), Vector2(72, 80)], 7.0)
	camp("YardDogs", on(76, 80, 0.4), ["yard_breaker:chief", "scrap_hound", "scrap_hound", "scrap_hound"], 6, 7.0, 300.0)
	cache("BreakersBox", on(83.5, 79.0), -90, "Open the breaker's box", [["scrap_metal", 14], ["steel_component", 4], ["machine_frame", 1]])
	resource("scrap_pile", on(70, 90), 20)
	resource("scrap_pile", on(73, 69), 140)
	board("BREAKER'S YARD", 56, 70, -60, AMBER, 5.0)


# --- The Afterimage ------------------------------------------------------------------------------

func _club() -> void:
	zone("ClubFront", Vector3(-19, 4, -10), 130.0)
	var door := Vector3(-19, 0, -10.8)
	block(door + Vector3(0, 1.6, 0), Vector3(3.4, 3.4, 0.5), dark, 0, false)
	for side in [-1.0, 1.0]:
		for i in 4:
			block(door + Vector3(side * (2.1 + i * 0.55), 2.2 + i * 0.35, 0.05), Vector3(0.12, 4.0 + i * 0.7, 0.14), paint([PINK, VIOLET, CYAN, VIOLET][i], 4.0), 0, false)
	neon("THE AFTERIMAGE", door + Vector3(0, 7.2, 0.3), 0, 1.5, VIOLET)
	light(door + Vector3(0, 3.0, 2.6), VIOLET, 3.0, 10.0)
	passage("AfterimageDoor", door + Vector3(0, 1.4, 0.4), "Go in to The Afterimage", CLUB + Vector3(10, 0.15, 17.0), 0.0, Vector3(3.2, 2.8, 0.8))
	person("Bruno", "M_Swat", door + Vector3(3.8, 0, 2.0), 180, "Doorman", {"lines": [
		"No weapons on the floor. I say it to everyone. Nobody has ever listened, and nobody has ever needed one.",
		"If you see yourself dancing, do not go over. That is not for you."]}, "Idle_Neutral")

	zone("Club", CLUB + Vector3(10, 2, 10), 40.0)
	var size := Vector3(20, 6, 20)
	box_room(CLUB, size, shell, dark)
	dim(CLUB + size * 0.5, size + Vector3(1, 1, 1), Color(0.42, 0.25, 0.6), 0.55)
	block(CLUB + Vector3(10, 1.5, 19.95), Vector3(3.0, 3.0, 0.2), dark, 0, false)
	block(CLUB + Vector3(10, 3.1, 19.9), Vector3(3.4, 0.12, 0.3), paint(AMBER, 3.6), 0, false)
	passage("AfterimageOut", CLUB + Vector3(10, 1.4, 19.6), "Back to the rain", Vector3(-19, 0.15, -7.4), 180.0, Vector3(3.0, 2.8, 0.8))
	# A floor of lights that go on and off in turn.
	for x in 6:
		for z in 6:
			var color: Color = [PINK, CYAN, VIOLET, AMBER][(x * 2 + z * 3) % 4]
			var at := CLUB + Vector3(5.5 + x * 1.8, 0.04, 4.6 + z * 1.8)
			block(at, Vector3(1.7, 0.08, 1.7), _pulse(color, (x + z) % 4), 0, false)
	for i in 4:
		light(CLUB + Vector3(6.5 + (i % 2) * 7.0, 2.6, 6.0 + (i / 2) * 6.0), [PINK, CYAN, VIOLET, PINK][i], 2.0, 8.0)
	for side in [0.35, 19.65]:
		for i in 6:
			block(CLUB + Vector3(side, 3.0, 2.0 + i * 3.2), Vector3(0.12, 5.4, 0.12), paint([VIOLET, PINK][i % 2], 3.0), 0, false)
	# The desk, and the one behind it.
	block(CLUB + Vector3(10, 0.3, 1.9), Vector3(9.0, 0.6, 3.2), steel)
	block(CLUB + Vector3(10, 1.1, 2.7), Vector3(3.6, 1.0, 0.9), dark)
	block(CLUB + Vector3(10, 1.1, 3.18), Vector3(3.4, 0.7, 0.04), paint(PINK, 2.4), 0, false)
	for side in [-1.0, 1.0]:
		block(CLUB + Vector3(10 + side * 3.4, 1.9, 1.6), Vector3(1.6, 2.6, 1.2), dark)
		for y in [1.4, 2.5]:
			tube(CLUB + Vector3(10 + side * 3.4, y, 2.2), 0.5, 0.05, steel, 1.0, false, 16)
			ring(CLUB + Vector3(10 + side * 3.4, y, 2.24), 0.5, 0.05, paint(CYAN, 2.0), Vector3(90, 0, 0))
	job(func(data: Dictionary) -> void: _ghosts(data.node))
	# Bar.
	block(CLUB + Vector3(17.6, 0.55, 12.0), Vector3(0.8, 1.1, 8.0), shell)
	block(CLUB + Vector3(17.5, 1.14, 12.0), Vector3(1.2, 0.09, 8.3), dark, 0, false)
	block(CLUB + Vector3(17.15, 0.3, 12.0), Vector3(0.06, 0.06, 8.0), paint(AMBER, 4.0), 0, false)
	for i in 5:
		tube(CLUB + Vector3(16.1, 0, 8.8 + i * 1.6), 0.25, 0.74, steel, 1.0, true, 12)
		art("Prop_Mug", pose(CLUB + Vector3(17.4, 1.19, 8.8 + i * 1.6), i * 44.0))
	for level in 2:
		block(CLUB + Vector3(19.6, 1.6 + level * 0.8, 12.0), Vector3(0.5, 0.06, 7.0), paint(VIOLET, 1.2), 0, false)
		for i in 9:
			art(["Pickup_Jar", "Prop_HealthPack_Tube"][(i + level) % 2], pose(CLUB + Vector3(19.55, 1.63 + level * 0.8 + (0.17 if (i + level) % 2 == 0 else 0.17), 8.8 + i * 0.8), i * 35.0, 0.3 if (i + level) % 2 == 0 else 1.2))
	light(CLUB + Vector3(18, 3.0, 12), AMBER, 1.6, 7.0)
	person("Cass Halloran", "F_Punk", CLUB + Vector3(18.6, 0, 11.2), 90, "Bar", {"lines": [
		"First drink is on the house. Second one is on whoever you were last year.",
		"The dancers? Oh, love, those are only recordings. Every night anybody ever had in here. We play them all at once.",
		"There is a door behind the west booth. It goes to the old line. Staff only. So, you know. Mind the step."]}, "Idle_Neutral")
	person("DJ Perihelion", "F_SciFi", CLUB + Vector3(10, 0.6, 1.4), 180, "Plays the long set", {"lines": [
		"The set is forty years long. I inherited it.",
		"It ends when the sun comes up. That is written in the contract. My lawyer says it is a very good contract."]}, "Interact")
	for z in [9.0, 13.4]:
		block(CLUB + Vector3(1.2, 0.3, z), Vector3(1.4, 0.6, 3.2), paint(Color(0.3, 0.07, 0.2)))
		block(CLUB + Vector3(0.6, 0.95, z), Vector3(0.35, 0.9, 3.2), paint(Color(0.4, 0.1, 0.26)), 0, false)
		tube(CLUB + Vector3(2.9, 0, z), 0.6, 0.76, dark, 1.0, true, 16)
		ball(CLUB + Vector3(2.9, 0.86, z), 0.1, paint(PINK, 5.0))
	hum("spaceEngineSmall_002", CLUB + Vector3(10, 2, 3), -10.0, 26.0, 0.4)
	block(CLUB + Vector3(0.1, 1.3, 17.6), Vector3(0.14, 2.6, 1.7), steel, 0, false)
	sign_text("STAFF", CLUB + Vector3(0.24, 2.9, 17.5), 90, 0.2, AMBER)
	passage("StaffDoor", CLUB + Vector3(0.4, 1.3, 17.6), "Slip through the staff door", LINE + Vector3(3.4, 0.15, 4.0), 270.0, Vector3(0.7, 2.6, 1.8))
	anchor("noc_club", CLUB + Vector3(4.4, 0, 16.4), 200)


## A tile that lights up on its own beat.
static func _pulse(color: Color, part: int) -> ShaderMaterial:
	var key := "pulse %s %d" % [color.to_html(), part]
	if not _looks.has(key):
		var made := ShaderMaterial.new()
		var code := Shader.new()
		code.code = "shader_type spatial;\nuniform vec3 tint : source_color;\nuniform float part;\nvoid fragment() {\n\tfloat beat = fract(TIME * 1.0 + part * 0.25);\n\tALBEDO = tint * 0.1;\n\tROUGHNESS = 0.15;\n\tEMISSION = tint * (0.12 + 1.7 * exp(-beat * 4.0));\n}\n"
		made.shader = code
		made.set_shader_parameter("tint", color)
		made.set_shader_parameter("part", part)
		_looks[key] = made
	return _looks[key]


## People made of light who dance where they danced once.
func _ghosts(to: Node3D) -> void:
	var looks := ["F_Casual", "M_Punk", "F_Suit", "M_Suit", "F_Punk", "M_Casual_Hoodie", "F_Adventurer"]
	for i in 7:
		var way := TAU * i / 7.0
		var foot := CLUB + Vector3(10.0 + cos(way) * (2.4 + (i % 3)), 0.08, 9.2 + sin(way) * (2.2 + (i % 2) * 1.4))
		var body := Art.place(to, WORLDS + "people/" + looks[i] + ".gltf", pose(foot, i * 51.0))
		if body == null:
			continue
		for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = _holo([CYAN, PINK, VIOLET][i % 3], 1.6)
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var player: AnimationPlayer = body.find_children("*", "AnimationPlayer", true, false).front()
		if player != null:
			var name: String = ["Wave", "Punch_Left", "Run", "Interact", "Punch_Right", "Kick_Left", "Wave"][i]
			for full in player.get_animation_list():
				if str(full).get_file().trim_prefix("CharacterArmature|") == name:
					player.get_animation(full).loop_mode = Animation.LOOP_PINGPONG
					player.play(full, -1, 0.7)
		sway(body, 9.0 + i * 1.3 if i % 2 else -11.0, 0.12, 1.0)


# --- Line Zero -----------------------------------------------------------------------------------

func _line_zero() -> void:
	# Stairs on Cable Row, boarded up, and not very well.
	zone("LineFront", Vector3(56, 2, -47), 90.0)
	var gate := Vector3(58.5, 0, -49.5)
	for side in [-1.0, 1.0]:
		block(gate + Vector3(side * 2.2, 1.5, 0), Vector3(0.4, 3.0, 5.0), shell)
	block(gate + Vector3(0, 1.5, -2.4), Vector3(4.0, 3.0, 0.4), dark)
	block(gate + Vector3(0, 3.1, 0), Vector3(5.2, 0.3, 5.4), steel)
	neon("LINE ZERO", gate + Vector3(0, 3.8, 2.6), 0, 0.8, CYAN)
	for i in 4:
		block(gate + Vector3(0, 0.6 + i * 0.6, -1.4), Vector3(4.0, 0.26, 0.08), paint(Color(0.3, 0.2, 0.13)), 0, false, Vector3(0, 0, [6, -4, 8, -7][i]))
	light(gate + Vector3(0, 2.4, 1.0), CYAN, 1.4, 6.0)
	passage("LineStairs", gate + Vector3(0, 1.4, -1.0), "Squeeze between the boards", LINE + Vector3(33.0, 0.15, 3.4), 90.0, Vector3(3.6, 2.8, 0.7))

	zone("Line", LINE + Vector3(18, 2, 7), 60.0)
	var size := Vector3(36, 6.4, 13)
	var tile := weathered(Color(0.32, 0.36, 0.36), Color(0.14, 0.15, 0.15), 0.0, 0.35, 0.2)
	box_room(LINE, size, tile, walkway)
	dim(LINE + size * 0.5, size + Vector3(1, 1, 1), Color(0.4, 0.55, 0.6), 0.42)
	for i in 7: # ribs of the vault
		var x := 3.0 + i * 5.0
		arc(Transform3D(Basis.IDENTITY, LINE + Vector3(x, 1.2, 6.5)), 5.0, 6.3, 0, 180, 0.4, shell, 1.0, 14)
		if i % 2:
			block(LINE + Vector3(x, 5.6, 4.0), Vector3(3.0, 0.1, 0.3), paint(Color(0.7, 0.95, 1.0), 2.6 if i != 3 else 0.2), 0, false)
			light(LINE + Vector3(x, 4.8, 4.0), Color(0.65, 0.9, 1.0), 1.7 if i != 3 else 0.3, 10.0)
	block(LINE + Vector3(18, 0.02, 7.2), Vector3(36, 0.05, 0.3), paint(AMBER, 0.6), 0, false)
	for i in 5:
		tube(LINE + Vector3(5.0 + i * 6.5, 0, 2.2), 0.3, 6.4, tile, 1.0, true, 10)
	sign_text("CABLE ROW", LINE + Vector3(15.5, 3.4, 0.08), 0, 0.7, Color(0.6, 0.95, 1.0))
	block(LINE + Vector3(15.5, 3.4, 0.02), Vector3(4.5, 1.2, 0.08), dark, 0, false)
	# The clock.
	bar(LINE + Vector3(11.5, 6.4, 5.4), LINE + Vector3(11.5, 4.9, 5.4), 0.08, steel)
	for turn in [90.0, -90.0]:
		neon("3:12", LINE + Vector3(11.5, 4.4, 5.4) + Basis(Vector3.UP, deg_to_rad(turn)) * Vector3(0, 0, 0.12), turn, 0.7, AMBER)
	# The train.
	var car := LINE + Vector3(17.0, 0, 10.0)
	var skin := weathered(Color(0.5, 0.52, 0.55), Color(0.3, 0.24, 0.2), 0.5, 0.4, 0.15)
	block(car + Vector3(0, 0.06, 0), Vector3(24, 0.12, 3.6), dark)
	block(car + Vector3(0, 3.3, 0), Vector3(24, 0.4, 3.8), skin)
	block(car + Vector3(0, 1.6, 1.8), Vector3(24, 3.2, 0.2), skin)
	for x in [-12.0, 12.0]:
		block(car + Vector3(x, 1.6, 0), Vector3(0.3, 3.2, 3.6), skin)
	for piece: Array in [[-9.4, 5.2], [-0.0, 9.6], [9.4, 5.2]]: # between them are the open doors
		block(car + Vector3(piece[0], 0.6, -1.8), Vector3(piece[1], 1.2, 0.2), skin)
		block(car + Vector3(piece[0], 2.7, -1.8), Vector3(piece[1], 0.9, 0.2), skin, 0, false)
		solid(car + Vector3(piece[0], 2.0, -1.8), Vector3(piece[1], 2.4, 0.2))
		block(car + Vector3(piece[0], 1.7, -1.8), Vector3(piece[1], 1.1, 0.05), glass, 0, false)
	block(car + Vector3(0, 1.2, -1.93), Vector3(24, 0.14, 0.04), paint(CYAN, 1.5), 0, false)
	for x in [-9.0, -4.0, 1.0, 6.0]:
		block(car + Vector3(x, 0.45, 1.35), Vector3(3.4, 0.14, 0.7), paint(Color(0.1, 0.24, 0.3)))
		block(car + Vector3(x, 0.95, 1.66), Vector3(3.4, 0.7, 0.1), paint(Color(0.1, 0.24, 0.3)), 0, false)
	for x in [-8.0, 0.0, 8.0]:
		block(car + Vector3(x, 3.06, 0), Vector3(4.0, 0.06, 0.4), paint(Color(1.0, 0.85, 0.6), 2.4), 0, false)
		light(car + Vector3(x, 2.7, 0), Color(1.0, 0.8, 0.55), 1.4, 6.0)
	sign_text("NEXT STOP  -  NOON", car + Vector3(-11.8, 2.6, 0), 90, 0.3, AMBER)
	job(func(data: Dictionary) -> void: # the passengers who are still on it
		for i in 3:
			var body := Art.place(data.node, WORLDS + "people/" + ["M_Worker", "F_Suit", "F_Casual"][i] + ".gltf", pose(car + Vector3([10.6, -5.6, 3.6][i], 0.12, [0.0, 0.5, 0.4][i]), [90, 180, 170][i]))
			if body == null:
				continue
			for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
				mesh.material_override = _holo(Color(0.55, 0.85, 1.0), 0.8)
			var player: AnimationPlayer = body.find_children("*", "AnimationPlayer", true, false).front()
			if player != null:
				for full in player.get_animation_list():
					if str(full).ends_with("Idle_Neutral"):
						player.get_animation(full).loop_mode = Animation.LOOP_LINEAR
						player.play(full, -1, 0.35))
	cache("DriversTin", car + Vector3(11.0, 0.12, 0.9), -90, "Open the driver's lunch tin", [["ration_pack", 2], ["circuit_board", 5], ["copper_coil", 4], ["steel_component", 5]])
	motes(LINE + Vector3(18, 2.5, 6), Vector3(32, 4, 10), 50, Color(0.7, 0.85, 0.9, 0.5), 0.04, 0.03, 0.15, 1.0, 9.0)
	for i in 6:
		prop(["Prop_Crate", "Prop_Barrel1", "Prop_Locker"][i % 3], LINE + Vector3([1.3, 1.2, 25.0, 26.6, 34.6, 34.8][i], 0, [11.6, 9.6, 1.0, 0.9, 11.4, 9.8][i]), i * 33.0)
	block(LINE + Vector3(0.05, 1.4, 4.0), Vector3(0.12, 2.8, 1.9), steel, 0, false)
	passage("StaffDoorBack", LINE + Vector3(0.4, 1.4, 4.0), "Back to the music", CLUB + Vector3(2.6, 0.15, 17.6), 270.0, Vector3(0.7, 2.8, 1.8))
	block(LINE + Vector3(35.95, 1.4, 3.4), Vector3(0.12, 2.8, 3.0), dark, 0, false)
	passage("LineStairsUp", LINE + Vector3(35.6, 1.4, 3.4), "Climb the stairs to Cable Row", gate + Vector3(0, 0.15, 3.6), 180.0, Vector3(0.7, 2.8, 2.8))
	# On along the tunnel, past the front of the train.
	block(LINE + Vector3(35.95, 1.7, 7.2), Vector3(0.12, 3.4, 3.0), paint(Color(0.004, 0.005, 0.008)), 0, false)
	ring(LINE + Vector3(35.9, 1.6, 7.2), 1.8, 0.2, paint(Color(1.0, 0.45, 0.2), 0.8), Vector3(90, 0, 0), 90)
	light(LINE + Vector3(35.0, 1.5, 7.2), Color(1.0, 0.5, 0.25), 0.9, 4.0)
	passage("TunnelOn", LINE + Vector3(35.6, 1.4, 7.2), "Walk on toward the light", DAWN + Vector3(6.0, 0.15, 10.0), 0.0, Vector3(0.7, 2.8, 2.6))
	anchor("noc_line", LINE + Vector3(27.5, 0, 5.4), 270)


# --- the room with a sunrise ---------------------------------------------------------------------------

## Where the line comes out, at the edge of the light. The sun has stood in this window for as long as there has
## been a window.
func _dawn_room() -> void:
	zone("Dawn", DAWN + Vector3(6, 2, 5), 60.0)
	var size := Vector3(12, 4.6, 12)
	box_room(DAWN, size, shell, walkway, "N")
	dim(DAWN + size * 0.5, size + Vector3(1, 1, 1), Color(1.0, 0.6, 0.4), 0.5)
	solid(DAWN + Vector3(6, 2.3, -0.2), Vector3(13, 4.6, 0.3))
	block(DAWN + Vector3(6, 0.45, -0.2), Vector3(12, 0.9, 0.3), shell, 0, false)
	block(DAWN + Vector3(6, 4.3, -0.2), Vector3(12, 0.7, 0.3), shell, 0, false)
	for i in 4:
		block(DAWN + Vector3(i * 4.0, 2.3, -0.2), Vector3(0.2, 4.6, 0.3), steel, 0, false)
	block(DAWN + Vector3(6, 2.4, -0.2), Vector3(12, 3.2, 0.04), glass, 0, false)
	job(func(data: Dictionary) -> void:
		var view := MeshInstance3D.new()
		view.mesh = QuadMesh.new()
		view.mesh.size = Vector2(150, 60)
		view.position = DAWN + Vector3(6, 6, -46)
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var look := ShaderMaterial.new()
		look.shader = load("res://scenes/places/shaders/dawn.gdshader")
		view.material_override = look
		data.node.add_child(view)
		var sun := SpotLight3D.new()
		sun.position = DAWN + Vector3(10, 3.4, -9)
		sun.look_at_from_position(sun.position, DAWN + Vector3(5, 0.6, 8))
		sun.light_color = Color(1.0, 0.62, 0.34)
		sun.light_energy = 14.0
		sun.spot_range = 30.0
		sun.spot_angle = 48.0
		sun.shadow_enabled = true
		data.node.add_child(sun))
	for i in 3:
		var at := DAWN + Vector3(2.6 + i * 3.4, 0, 4.4)
		block(at + Vector3(0, 0.45, 0), Vector3(2.4, 0.12, 0.7), paint(Color(0.35, 0.2, 0.12)))
		block(at + Vector3(0, 0.95, 0.36), Vector3(2.4, 0.5, 0.08), paint(Color(0.35, 0.2, 0.12)), 0, false)
	person("The Passenger", "F_Worker", DAWN + Vector3(9.6, 0, 2.0), 0, "Got off at the last stop", {"lines": [
		"You walked. Everybody who gets here walked. Sit down, it does not go anywhere.",
		"Over there is the day city. You can see its towers when the dust is low. Every window is open and nobody has ever closed one.",
		"At 3:12 they turned something on, to make the world go round again. It moved. About so much. Then it stopped, and so did they.",
		"I hum so that they know which way is home. Somebody might be listening."]}, "Idle_Neutral")
	cache("LeftOnTheSeat", DAWN + Vector3(1.0, 0, 8.4), 90, "Open the case left by the seats", [["steel_component", 8], ["circuit_board", 8], ["copper_coil", 6], ["repair_kit", 2]])
	block(DAWN + Vector3(6, 1.5, 11.95), Vector3(2.8, 3.0, 0.12), paint(Color(0.004, 0.005, 0.008)), 0, false)
	passage("TunnelBack", DAWN + Vector3(6, 1.4, 11.6), "Walk back along the line", LINE + Vector3(33.4, 0.15, 7.0), 90.0, Vector3(2.6, 2.8, 0.7))
	anchor("noc_dawn", DAWN + Vector3(3.4, 0, 7.4), 0)


# --- the sky over the city --------------------------------------------------------------------------

func _sky() -> void:
	zone("Sky", Vector3(0, 40, 0), 900.0)
	sky_globe(Vector3(330, 270, -560), 120.0, [Color(0.22, 0.08, 0.2), Color(0.5, 0.18, 0.32), Color(0.12, 0.05, 0.16), Color(1.0, 0.45, 0.7), Color(1.0, 0.5, 0.45)], Vector3(-0.8, 0.15, 0.55).normalized(), 0.0, 1.0, Vector3(0, 0, 18))
	# The whale. It sold holidays once.
	job(func(data: Dictionary) -> void:
		var round := Node3D.new()
		round.position = Vector3(0, 46, -44)
		data.node.add_child(round)
		var whale := MeshInstance3D.new()
		whale.mesh = _whale()
		whale.material_override = _holo(Color(0.25, 0.75, 1.0), 1.15, 2.6, 26.0)
		whale.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		whale.position = Vector3(34, 0, 0)
		whale.rotation_degrees = Vector3(0, 0, -10)
		whale.extra_cull_margin = 10.0
		round.add_child(whale)
		# Everybody sees it in the same place.
		var turn := fmod(preload("res://game/clock.gd").now(), 150.0) / 150.0 if not OS.has_environment("LIFE_PASS") else float(OS.get_environment("LIFE_PASS"))
		round.rotation.y = TAU * turn
		sway(round, 150.0, 5.0, 24.0))


## A body along Z with its nose at -13 and flukes at +13.
static func _whale() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	var rings := 26
	var sides := 18
	var spot := func(i: int, k: int) -> Vector3:
		var t := float(i) / rings
		var fat := pow(sin(PI * pow(t, 0.55)), 0.8) * 3.5 * (1.0 - 0.35 * t) + 0.12
		var way := TAU * k / sides
		var y := sin(way) * fat * (0.82 if sin(way) > 0.0 else 1.0)
		return Vector3(cos(way) * fat, y + 0.8 * t, -13.0 + 24.0 * t)
	for i in rings:
		for k in sides:
			var a: Vector3 = spot.call(i, k)
			var b: Vector3 = spot.call(i, k + 1)
			var c: Vector3 = spot.call(i + 1, k)
			var d: Vector3 = spot.call(i + 1, k + 1)
			for p in [a, b, c, b, d, c]:
				tool.add_vertex(p)
	for side in [-1.0, 1.0]:
		# Flippers, flukes and the fin on the back, each a few thin plates.
		var root := Vector3(side * 2.6, -1.4, -6.0)
		for tri: Array in [[root, root + Vector3(0, 0, 2.6), root + Vector3(side * 6.4, -2.2, 4.6)],
			[Vector3(0, 0.8, 9.6), Vector3(0, 0.8, 12.0), Vector3(side * 5.4, 1.0, 13.6)], [Vector3(0, 0.8, 9.6), Vector3(side * 5.4, 1.0, 13.6), Vector3(side * 3.4, 0.9, 10.6)]]:
			for p in tri:
				tool.add_vertex(p)
	for p in [Vector3(0, 2.6, 2.6), Vector3(0, 2.0, 5.4), Vector3(0, 3.9, 5.2)]:
		tool.add_vertex(p)
	tool.generate_normals()
	return tool.commit()


func _life() -> void:
	walker("F_Casual", [[-4.6, -9.6, 4], [-4.6, -30.0], [-7.4, -47.6, 6, "Interact", 90], [-4.6, -52.0], [-4.6, -76.0, 6], [-4.4, -47.0]])
	walker("M_Suit", [[4.8, -80.0, 5], [4.8, -47.0], [6.6, -26.0, 9, "Interact", -90], [4.8, -12.0, 4], [4.8, -46.0]], 1.15)
	walker("F_SciFi", [[12.0, -38.0, 5], [20.9, -37.3, 8, "Interact", 180], [33.7, -37.3, 8, "Interact", 180], [46.0, -39.0, 4], [27.0, -41.0, 6]])
	walker("M_Punk", [[-12.0, -41.0, 5], [-46.0, -41.0, 7], [-46.0, -36.6], [-12.0, -36.6, 6]])
	walker("F_Worker", [[-30.0, 3.0, 8], [0.0, 2.0, 5], [34.0, 3.0, 8], [0.0, 4.0]])
	walker("M_Casual_2", [[62.0, 24.0, 4], [76.0, 25.0, 10], [79.5, 33.0, 12, "Idle_Neutral", 200], [70.0, 27.0]], 0.8)
	walker("F_Formal", [[-8.0, 80.0, 6], [8.0, 80.4, 7], [22.0, 80.0, 5]])
	walker("M_Worker", [[0.0, -90.0, 7], [14.0, -88.0, 6], [16.5, -98.0, 8, "Interact", 200], [-14.0, -88.0, 5]])
	walker("M_Casual_Hoodie", [[26.8, -48.5], [26.8, -66.0], [33.0, -70.0, 10, "Idle_Neutral", 0], [42.0, -70.0, 8, "Idle_Neutral", 20], [27.4, -66.4]])
	critters("bot", 0, -4, 3, 14.0, Color(0.2, 0.22, 0.28), PINK, 0.9, 0.9, 0.0, 3.0, 2.0)
	critters("bot", 25, -39, 2, 12.0, Color(0.2, 0.22, 0.28), CYAN, 0.9, 0.9, 0.0, 3.0, 2.0)
	critters("puff", 86, 26, 6, 13.0, Color(0.95, 0.9, 0.8), Color(0.9, 0.6, 0.4), 0.7, 0.8, 4.0)
	animals("ShibaInu", 86, 26, 1, 10.0, 0.18, 0.9)
	flight("Dispatcher", Vector3(-420, 120, 170), Vector3(420, 105, -90), 95.0, 34.0, 10.0, 3.0)
	sky = {"sound": "rain", "every": 480.0, "lasts": 150.0, "offset": 40.0, "wind": Vector3(1.2, -15.0, 0.8), "color": Color(0.7, 0.75, 1.0, 0.32), "grains": 2600, "grain": Vector2(0.010, 0.38), "thick": 1.6, "always": 0.45,
		"haze": Color(0.2, 0.12, 0.28),
		"fixed": {"dir": Vector3(0.35, 0.8, -0.48).normalized(), "disc": 0.0, "sun": 0.8, "sun_color": Color(0.8, 0.66, 1.0), "ambient_color": Color(0.62, 0.56, 0.9), "ambient": 2.1}}
