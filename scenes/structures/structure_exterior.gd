extends Node3D

## The outside of a structure. The origin is the middle of its floor and the door is on the +Z side.
## The server builds only the solid parts and the door; clients add the art.

const Art = preload("res://game/art.gd")
const Catalog = preload("res://game/structure_catalog.gd")
const Console = preload("res://scenes/space/ship_console.gd")
const KitRoom = preload("res://scenes/space/kit_room.gd")
const DEPTH := 16.0 # how far the foundation reaches down a slope
## The porch and stairs that lead up to a high door: metres.
const PORCH := 2.4
## Where a tall foundation steps outwards, and by how much each time.
const TERRACES := [-2.2, -5.2, -8.6]
const TERRACE := 0.4
const STAIRS_WIDE := 4.4
const STAIRS_LONG := 16.0
const STAIRS_FALL := 0.62 # down for every metre forward
const STAIRS_SINK := 1.5 # the flight runs on into the ground, so no edge is left to trip over
const STEEL := Color(0.13, 0.15, 0.18)
const CONCRETE := Color(0.33, 0.33, 0.32)
const GLOW := {"home": Color(1.0, 0.76, 0.42), "shop": Color(0.3, 0.9, 1.0), "workshop": Color(1.0, 0.5, 0.2), "hall": Color(0.7, 0.5, 1.0), "work": Color(0.5, 0.9, 1.0), "town": Color(0.4, 1.0, 0.85)}
## Wall and top of the kinds of buildings that are put together from the kit, by turns. The others: see _side().
const LOOKS := {
	"workshop": [["WallPipe_Straight", "TopCables_Straight"], ["WallBand_Straight", "TopPlates_Straight"]],
}
const GOODS := ["Prop_Crate", "Prop_HealthPack", "Prop_Ammo_Closed", "Gun_Rifle", "Prop_Barrel1", "Prop_HealthPack_Tube", "Gun_Pistol", "Prop_Ammo"] # in a shop window

const BUSH := "res://assets/scifi_runtime/nature/Bush_Common.gltf"
const WOOD := Color(0.42, 0.28, 0.17)

var index := 0
var type := "cabin"
var finish := -1
var steps := 0.0 # length of the stairs, 0 without any
var soil := 0.0 # the ground at the door, measured from the floor
var _art: Node3D
var _sign: Label3D


func setup(structure_index: int, structure_type: String, slot: int, ground: float, stairs := 0.0) -> void:
	index = structure_index
	steps = stairs
	soil = ground
	type = structure_type
	name = "Out_%d" % index
	var half := Catalog.half(type)
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var cells: Vector2i = Catalog.spec(type).outer
	var tall := Catalog.HEIGHT * int(Catalog.spec(type).storeys) + 0.6
	_solid(body, Vector3(0, tall * 0.5, 0), Vector3(cells.x * 4.0 + 1.2, tall, cells.y * 4.0 + 1.2))
	# The plinth reaches down into a slope.
	_solid(body, Vector3(0, -DEPTH * 0.5, 0), Vector3(half.x * 2.0, DEPTH, half.y * 2.0))
	for i in TERRACES.size():
		var out := TERRACE * (i + 1)
		_solid(body, Vector3(0, (TERRACES[i] - DEPTH) * 0.5, 0), Vector3((half.x + out) * 2.0, DEPTH + TERRACES[i], (half.y + out) * 2.0))
	if steps > 0.0:
		_add_stairs(body)
	for x: float in _ramps(type) if steps <= 0.0 and ramp(ground).y > 0.0 else []:
		var way := CollisionShape3D.new()
		way.shape = BoxShape3D.new()
		way.shape.size = _ramp_box(ramp(ground))
		way.transform = _ramp_pose(type, ramp(ground)).translated(Vector3(x, 0, 0))
		body.add_child(way)
	# Low enough to use from the ground in front, wherever that is.
	add_child(Console.make("Door", slot, "structure_door", "Enter", Vector3(2.8, 3.4, 1.0), Vector3(0, clampf(ground, -1.6, 0.0) + 1.5, half.y - 0.4)))
	get_node("Door").max_range = 4.0


func _solid(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = at
	body.add_child(shape)


func dress(paint: int, title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _art == null:
		_art = make_art(self, type)
		show_stairs(self, type, steps)
		if steps <= 0.0 and ramp(soil).y > 0.0:
			_show_ramp(ramp(soil))
		_sign = Label3D.new()
		_sign.font_size = 64
		_sign.outline_size = 12
		_sign.modulate = GLOW[str(Catalog.spec(type).kind)].lightened(0.55)
		_sign.position = Vector3(0, 4.42, Catalog.spec(type).outer.y * 2.0 + (1.09 if type == "hall" else 0.87))
		_sign.visibility_range_end = 70.0
		if type == "manor":
			_sign.position = Vector3(0, 4.3, Catalog.half(type).y + 0.39)
		if type == "shop":
			_sign.position = Vector3(0, 4.24, Catalog.spec(type).outer.y * 2.0 + 2.0)
		add_child(_sign)
		var walked := ramp(soil).y if steps <= 0.0 else PORCH + steps
		load("res://scenes/structures/worn_ground.gd").lay(self, Vector3(0, -steps * STAIRS_FALL, Catalog.half(type).y + walked + 1.2), Vector2(4.6, 7.0))
	_sign.text = title
	_sign.pixel_size = minf(0.011 if type == "hall" else 0.0085, (5.0 if type == "hall" else 3.2) / maxf(1.0, title.length() * 34.0))
	if finish != paint:
		finish = paint
		load("res://game/furniture_models.gd").paint(_art, finish)


## Every model a building uses, for reading them before the first one is needed.
static func models() -> Array:
	var out := []
	for look: Array in LOOKS.values():
		for pair: Array in look:
			for piece: String in pair:
				if not out.has(Art.KIT + piece + ".gltf"):
					out.append(Art.KIT + piece + ".gltf")
	for thing: String in GOODS + ["Prop_SatelliteDish"]:
		out.append(Art.ESSENTIALS + thing + ".gltf")
	for thing: String in ["SolarPanel_Roof", "Roof_Antenna", "Roof_Radar", "Roof_VentL"]:
		out.append(Art.NATURE + thing + ".gltf")
	out.append(BUSH)
	for thing: String in ["survival/workbench", "factory/machine-window", "factory/machine"]: # in the rooms of a workshop
		out.append("res://art/props/%s.glb" % thing)
	return out


## Puts together the plain parts of the types that were not built yet, away from the world, for a few thousandths of a
## second each time. False when all are done.
static func prepare() -> bool:
	if _making.is_empty():
		var all_of := Catalog.ORDER.duplicate()
		for type_of: String in Catalog.ORDER: # what is in the rooms follows after the outsides
			if str(Catalog.spec(type_of).kind) == "home":
				all_of.append_array(["deck_" + type_of, "room_" + type_of])
			all_of.append("way_out_" + type_of)
		for what: String in all_of:
			if not _joined.has(what):
				var nowhere := Node3D.new()
				var art: Node3D
				if Catalog.ORDER.has(what):
					art = _make_parts(nowhere, what)
				else:
					art = load("res://scenes/structures/home_room.gd").parts(nowhere, what)
				_making = {"what": what, "nowhere": nowhere, "root": art, "parts": _plain(art), "done": [{}, {}, {}], "part": 0, "at": 0}
				return true
		return false
	var ends := Time.get_ticks_usec() + 7000
	while _making.part < _making.parts.size() and Time.get_ticks_usec() < ends:
		var some: Array = _making.parts[_making.part]
		if _making.at < some.size():
			_add(_making.done[_making.part], _making.root, some[_making.at])
			_making.at += 1
		else:
			_making.part += 1
			_making.at = 0
	if _making.part >= _making.parts.size():
		if not _joined.has(_making.what): # the player may have built one meanwhile
			_joined[_making.what] = _making.done.map(_whole)
		_making.nowhere.free()
		_making = {}
	return true


static var _making := {}


## The look alone, also used by the preview in build mode.
static func make_art(parent: Node3D, what: String) -> Node3D:
	if str(Catalog.spec(what).kind) == "work":
		return load("res://scenes/structures/works_exterior.gd").make_art(parent, what)
	if str(Catalog.spec(what).kind) == "town":
		return load("res://scenes/structures/town_exterior.gd").make_art(parent, what)
	_known = _joined.has(what)
	var root := _make_parts(parent, what)
	_known = false
	_join(root, what)
	return root


## A building before its plain parts are put together.
static func _make_parts(parent: Node3D, what: String) -> Node3D:
	_what = what
	_windows = 0
	var root := Node3D.new()
	root.name = "Art"
	parent.add_child(root)
	var spec := Catalog.spec(what)
	var cells: Vector2i = spec.outer
	var kind := str(spec.kind)
	var half := Catalog.half(what)
	var glow: Color = GLOW[kind]
	var foot := Node3D.new()
	foot.name = "Foundation"
	root.add_child(foot)
	_plinth(foot, half)
	_block(root, Vector3(0, 0.06, half.y - 0.35), Vector3(4.4, 0.12, 1.3), STEEL.lightened(0.12))
	_storey(root, cells, 0.0, LOOKS.get(kind, []), true, glow, kind, what != "manor")
	var top := Catalog.HEIGHT
	if int(spec.storeys) > 1:
		var upper := Vector2i(cells.x - 2, maxi(2, cells.y - 1)) if cells.x > 3 else Vector2i(cells.x, cells.y - 1)
		var holder := Node3D.new()
		holder.position = Vector3(0, top + 0.6, (upper.y - cells.y) * 2.0)
		root.add_child(holder)
		_storey(holder, upper, 0.0, LOOKS.get(kind, []), false, glow, kind)
	_trimmings(root, kind, cells, top + 0.6, half, glow, int(spec.storeys))
	return root


static var _joined := {} # type -> [mesh of the solid parts, mesh of the glass, mesh of the foundation]


## Makes one mesh of all the plain parts, one surface for each material, so that a whole street stays cheap to draw.
static func _join(root: Node3D, key: String) -> void:
	var parts := _plain(root)
	if not _joined.has(key):
		_joined[key] = parts.map(func(some: Array) -> ArrayMesh:
			var tools := {}
			for mesh: MeshInstance3D in some:
				_add(tools, root, mesh)
			return _whole(tools))
	for mesh: MeshInstance3D in parts[0] + parts[1] + parts[2]:
		mesh.free()
	var foot := root.get_node_or_null("Foundation")
	for i in 3:
		if (_joined[key][i] as ArrayMesh).get_surface_count() == 0:
			continue
		var one := MeshInstance3D.new()
		one.name = ["Plain", "Glass", "Base"][i]
		one.mesh = _joined[key][i]
		if i == 1:
			one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i == 2: # stays the first part, on its own: build mode hides it in its small pictures
			foot.add_child(one)
		else:
			root.add_child(one)


## The plain parts of a building: the solid ones, the glass, which throws no shadow, and the foundation.
static func _plain(root: Node3D) -> Array:
	var out := [[], [], []]
	var foot := root.get_node_or_null("Foundation")
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if (mesh.mesh is PrimitiveMesh or mesh.has_meta("plain")) and not mesh.has_meta("keep") and mesh.get_child_count() == 0:
			out[2 if foot != null and mesh.get_parent() == foot else 0 if mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON else 1].append(mesh)
	return out


## Adds a part to the surface of its material. tools: material -> SurfaceTool.
static func _add(tools: Dictionary, root: Node3D, mesh: MeshInstance3D) -> void:
	var material := mesh.get_active_material(0)
	if not tools.has(material):
		tools[material] = SurfaceTool.new()
		tools[material].begin(Mesh.PRIMITIVE_TRIANGLES)
	var pose := mesh.transform
	var above := mesh.get_parent()
	while above != root:
		pose = (above as Node3D).transform * pose
		above = above.get_parent()
	tools[material].append_from(mesh.mesh, 0, pose)


static func _whole(tools: Dictionary) -> ArrayMesh:
	var whole := ArrayMesh.new()
	for material: Material in tools:
		tools[material].set_material(material)
		tools[material].commit(whole)
	return whole


## Drop and length of the ramp to a door that is higher than a step, or nothing. It runs on into the ground.
static func ramp(ground: float) -> Vector2:
	return Vector2(0.9 - ground, 1.8 - ground * 2.0) if ground < -0.25 else Vector2.ZERO


## Where ramps stand, along the front: at the door, and at the gate of a workshop.
static func _ramps(what: String) -> Array:
	return [0.0, -4.0] if what == "workshop" else [0.0]


static func _ramp_box(size: Vector2) -> Vector3:
	return Vector3(3.6, 0.3, size.length())


static func _ramp_pose(what: String, size: Vector2) -> Transform3D:
	var tilt := Basis(Vector3.RIGHT, atan(size.x / size.y))
	return Transform3D(tilt, Vector3(0, -size.x * 0.5, Catalog.half(what).y + size.y * 0.5) - tilt.y * 0.15)


func _show_ramp(size: Vector2) -> void:
	var box := _ramp_box(size)
	for x: float in _ramps(type):
		var pose := _ramp_pose(type, size).translated(Vector3(x, 0, 0))
		_block(_art, Vector3.ZERO, box, CONCRETE.lightened(0.06)).transform = pose
		for side: float in [-1.0, 1.0]:
			_block(_art, Vector3.ZERO, Vector3(0.12, 0.42, box.z), STEEL.lightened(0.1)).transform = pose.translated_local(Vector3(side * box.x * 0.5, 0.0, 0))


## A concrete foundation with a cap, ribs and joints, so that a deep one is not one bare wall.
static func _plinth(root: Node3D, half: Vector2) -> void:
	_block(root, Vector3(0, -DEPTH * 0.5, 0), Vector3(half.x * 2.0, DEPTH - 0.02, half.y * 2.0), CONCRETE)
	_block(root, Vector3(0, -0.15, 0), Vector3(half.x * 2.0 + 0.14, 0.28, half.y * 2.0 + 0.14), CONCRETE.lightened(0.12))
	# A tall one steps outwards on its way down, each step with a cap and darker than the one above.
	for i in TERRACES.size():
		var out := TERRACE * (i + 1)
		var top: float = TERRACES[i]
		_block(root, Vector3(0, (top - DEPTH) * 0.5, 0), Vector3((half.x + out) * 2.0, DEPTH + top - 0.02, (half.y + out) * 2.0), CONCRETE.darkened(0.1 + i * 0.1))
		_block(root, Vector3(0, top - 0.06, 0), Vector3((half.x + out) * 2.0 + 0.16, 0.2, (half.y + out) * 2.0 + 0.16), CONCRETE.lightened(0.1))
	# Pillars as far apart as the posts of the walls above, some with a lamp, and a few vents for the cellar.
	for turned in [false, true]:
		var many := maxi(1, roundi(((half.y if turned else half.x) - 1.1) * 0.5))
		for tier in 3:
			var top: float = -0.29 if tier == 0 else TERRACES[tier - 1] - 0.16
			var low: float = TERRACES[tier]
			var long := (half.y if turned else half.x) + TERRACE * tier
			var out := (half.x if turned else half.y) + TERRACE * tier
			for i in many + 1:
				var x := lerpf(-long + 0.32, long - 0.32, float(i) / many)
				for side: float in [-1.0, 1.0]:
					var at := Vector3(x, (top + low) * 0.5, side * (out + 0.05))
					_block(root, _turn(at, turned), _turn(Vector3(0.6, top - low, 0.36), turned), CONCRETE.darkened(0.04 + tier * 0.1))
					if tier < 2 and i % 2 == 1 and (turned or side < 0.0):
						var lamp := Vector3(x, top - 0.5, side * (out + 0.27))
						_block(root, _turn(lamp, turned), _turn(Vector3(0.26, 0.4, 0.1), turned), STEEL)
						_beam(root, _turn(lamp + Vector3(0, -0.02, side * 0.03), turned), _turn(Vector3(0.18, 0.28, 0.1), turned), Color(1.0, 0.8, 0.52))
					if tier > 0 or i % 2 == 1 or i == many:
						continue
					for slat in 3:
						var spot := Vector3(x + (long - 0.32) / many, -1.5 + slat * 0.22, side * (out + 0.02))
						_block(root, _turn(spot, turned), _turn(Vector3(1.3, 0.22, 0.05 + 0.05 * (slat % 2)), turned), STEEL.lightened(0.12 if slat % 2 else 0.0))


static func _turn(what: Vector3, turned: bool) -> Vector3:
	return Vector3(what.z, what.y, what.x) if turned else what


## Walls and curtains of the three homes, so that they are not one house in three sizes.
const TONES := {
	"cabin": {"wall": Color(0.45, 0.29, 0.17), "cloth": Color(0.2, 0.36, 0.34), "door": Color(0.3, 0.17, 0.1)},
	"house": {"wall": Color(0.4, 0.49, 0.4), "cloth": Color(0.74, 0.66, 0.48), "door": Color(0.5, 0.24, 0.12)},
	"manor": {"wall": Color(0.74, 0.69, 0.59), "cloth": Color(0.42, 0.13, 0.13), "door": Color(0.2, 0.25, 0.3)},
}
const HALL := Color(0.58, 0.6, 0.65)
const LEVELS := [1.0, 0.7, 1.0, 0.0, 0.85] # how bright the windows are at night, by turns

static var _what := "house" # the type that is being put together
static var _windows := 0


## A wall of one cell, 4 metres wide, with a window in it. at is the middle of its foot.
static func _window_wall(root: Node3D, at: Vector3, color: Color, size: Vector2, middle: float, light: Color, cloth := Color.TRANSPARENT) -> void:
	var frame := STEEL.lightened(0.1)
	var low := middle - size.y * 0.5
	var high := middle + size.y * 0.5
	var edge := (4.0 - size.x) * 0.5
	_block(root, at + Vector3(0, low * 0.5, 0.15), Vector3(4.0, low, 0.5), color)
	_block(root, at + Vector3(0, (high + 4.9) * 0.5, 0.15), Vector3(4.0, 4.9 - high, 0.5), color)
	for side: float in [-1.0, 1.0]:
		_block(root, at + Vector3(side * (2.0 - edge * 0.5), middle, 0.15), Vector3(edge, size.y, 0.5), color)
		if cloth.a > 0.0:
			_drape(root, at + Vector3(side * (size.x * 0.5 - 0.27), middle, 0.12), Vector2(0.56, size.y - 0.04), cloth, 0.5)
	_windows += 1
	var power: float = LEVELS[_windows % LEVELS.size()]
	_back(root, at + Vector3(0, middle, 0.0), Vector3(size.x, size.y, 0.04), light, 0.75 * power)
	_pane(root, at + Vector3(0, middle, 0.22), Vector3(size.x, size.y, 0.03))
	for x: float in ([-0.5, 0.0, 0.5] if size.x > 2.0 else [-0.5, 0.5]):
		_block(root, at + Vector3(x * size.x, middle, 0.36), Vector3(0.09, size.y + 0.1, 0.14), frame)
	for y: float in [low, low + size.y * 0.7, high]:
		_block(root, at + Vector3(0, y, 0.36), Vector3(size.x + 0.09, 0.09, 0.14), frame)
	_block(root, at + Vector3(0, low - 0.04, 0.48), Vector3(size.x + 0.3, 0.08, 0.34), frame)


## Lines between the planks of a timber wall.
static func _planks(root: Node3D, at: Vector3, window: bool) -> void:
	for i in 10:
		var y := 0.45 + i * 0.45
		if window and y > 1.05 and y < 3.25:
			for side: float in [-1.0, 1.0]:
				_block(root, at + Vector3(side * 1.78, y, 0.41), Vector3(0.44, 0.035, 0.02), WOOD.darkened(0.55))
		else:
			_block(root, at + Vector3(0, y, 0.41), Vector3(4.0, 0.035, 0.02), WOOD.darkened(0.55))


## The part of the front beside the door that shows what the building is. False where the plain wall stays.
static func _bay(root: Node3D, kind: String, number: int, at: Vector3, glow: Color) -> bool:
	var frame := STEEL.lightened(0.1)
	match kind:
		"home":
			_window_wall(root, at, TONES[_what].wall, Vector2(3.0, 2.1), 2.15, Color(1.0, 0.7, 0.4), TONES[_what].cloth)
			if _what == "cabin":
				_planks(root, at, true)
			return true
		"hall":
			_window_wall(root, at, HALL, Vector2(1.7, 2.9), 2.4, Color(0.86, 0.78, 1.0))
			return true
		"shop":
			_block(root, at + Vector3(0, 0.4, 0.3), Vector3(4.0, 0.8, 0.9), frame)
			_block(root, at + Vector3(0, 4.15, 0.2), Vector3(4.0, 1.5, 0.6), STEEL)
			_back(root, at + Vector3(0, 2.1, -0.1), Vector3(3.8, 2.6, 0.04), Color(0.6, 0.68, 0.7), 0.45)
			_block(root, at + Vector3(0, 2.02, 0.12), Vector3(3.7, 0.05, 0.34), Color(0.7, 0.72, 0.75))
			for i in 8:
				var goods := Node3D.new()
				root.add_child(goods)
				_model(goods, Art.ESSENTIALS + str(GOODS[(i + number * 3) % 8]) + ".gltf", 0.62 if i < 4 else 0.5, at + Vector3(-1.35 + (i % 4) * 0.9, 0.81 if i < 4 else 2.06, 0.2))
				_dull(goods)
			_pane(root, at + Vector3(0, 2.1, 0.62), Vector3(3.8, 2.6, 0.03))
			for x: float in [-1.92, 0.0, 1.92]:
				_block(root, at + Vector3(x, 2.1, 0.6), Vector3(0.12, 2.7, 0.2), STEEL)
			_beam(root, at + Vector3(0, 0.84, 0.7), Vector3(3.8, 0.04, 0.04), glow)
			_spot(root, at + Vector3(0, 2.9, 1.5), Color(1.0, 0.95, 0.86), 6.0, 4.2) # from the front onto the goods
			return true
		"workshop":
			if number > 0:
				return false
			for i in 16: # a roller door, ribbed, as wide and as high as the wall allows
				_block(root, at + Vector3(0, 0.14 + i * 0.25, 0.18 + (i % 2) * 0.05), Vector3(3.6, 0.25, 0.2), Color(0.5, 0.47, 0.43) if i % 2 else Color(0.43, 0.4, 0.37))
			_block(root, at + Vector3(0, 4.5, 0.35), Vector3(4.0, 0.8, 0.8), STEEL.lightened(0.08))
			_block(root, at + Vector3(0, 0.35, 0.36), Vector3(0.7, 0.08, 0.1), STEEL)
			for side: float in [-1.0, 1.0]:
				for i in 12:
					_block(root, at + Vector3(side * 1.9, 0.18 + i * 0.345, 0.3), Vector3(0.24, 0.345, 0.44), Color(0.9, 0.62, 0.1) if i % 2 else Color(0.08, 0.08, 0.09))
			for i in 10: # the sill that things are driven over
				_block(root, at + Vector3(-1.8 + i * 0.4, 0.05, 0.98), Vector3(0.4, 0.06, 0.16), Color(0.9, 0.62, 0.1) if i % 2 else Color(0.08, 0.08, 0.09))
			_beam(root, at + Vector3(0, 4.06, 0.78), Vector3(2.8, 0.07, 0.1), glow)
			return true
	return false


## Metal shows only what it mirrors, which is nothing at night: goods in a window get plain surfaces for the lamps.
static func _dull(goods: Node3D) -> void:
	for mesh: MeshInstance3D in goods.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count() if mesh.mesh != null else 0:
			var base := mesh.get_active_material(i) as BaseMaterial3D
			if base == null or base.emission_enabled:
				continue
			if not _dulled.has(base):
				var made := base.duplicate() as BaseMaterial3D
				made.metallic = 0.0
				made.metallic_texture = null
				made.albedo_color = base.albedo_color.lightened(0.15)
				_dulled[base] = made
			mesh.set_surface_override_material(i, _dulled[base])


static var _dulled := {}


## A side or the back of a building that is not made from the kit. holder stands in the middle of that wall with
## its Z axis pointing outwards.
static func _side(holder: Node3D, kind: String, many: int, glow: Color, back := false) -> void:
	var wide := many * 4.0
	for i in many:
		var at := Vector3((i + 0.5) * 4.0 - wide * 0.5, 0, 0)
		match kind:
			"home":
				if i % 2 == 0:
					_bay(holder, kind, i, at, glow)
				else:
					_block(holder, at + Vector3(0, 2.45, 0.15), Vector3(4.0, 4.9, 0.5), TONES[_what].wall)
					if _what == "cabin":
						_planks(holder, at, false)
			"hall":
				if i % 3 != 1:
					_bay(holder, kind, i, at, glow)
				else: # a closed bay with a sunken field, or it is one endless row of windows
					_block(holder, at + Vector3(0, 2.45, 0.1), Vector3(4.0, 4.9, 0.4), HALL.darkened(0.22))
					for y: float in [0.75, 4.25]:
						_block(holder, at + Vector3(0, y, 0.33), Vector3(4.0, 0.9, 0.1), HALL)
					for x: float in [-1.6, 1.6]:
						_block(holder, at + Vector3(x, 2.45, 0.33), Vector3(0.8, 4.0, 0.1), HALL)
			_:
				_block(holder, at + Vector3(0, 2.45, 0.1), Vector3(4.0, 4.9, 0.4), STEEL.lightened(0.2))
				_block(holder, at + Vector3(0, 1.55, 0.3), Vector3(3.6, 1.9, 0.08), STEEL.lightened(0.34))
				_back(holder, at + Vector3(0, 3.5, 0.29), Vector3(3.4, 0.8, 0.04), Color(0.55, 0.75, 0.85), 0.45)
				_pane(holder, at + Vector3(0, 3.5, 0.36), Vector3(3.4, 0.8, 0.03))
				for y: float in [3.06, 3.94]:
					_block(holder, at + Vector3(0, y, 0.36), Vector3(3.6, 0.1, 0.16), STEEL)
				for x: float in [-1.75, 0.0, 1.75]:
					_block(holder, at + Vector3(x, 3.5, 0.36), Vector3(0.1, 0.9, 0.16), STEEL)
	_wall_trim(holder, kind, many)
	# A rain pipe at one end, and at the back a meter box beside it.
	_block(holder, Vector3(wide * 0.5 - 0.42, 2.45, 0.5), Vector3(0.12, 4.9, 0.12), STEEL.lightened(0.3))
	if not back:
		return
	_behind(holder, kind)
	_block(holder, Vector3(wide * 0.5 - 0.85, 0.95 if kind != "home" else 0.6, 0.52), Vector3(0.5, 0.7, 0.2), Color(0.5, 0.52, 0.54))
	_block(holder, Vector3(wide * 0.5 - 0.85, 1.05 if kind != "home" else 0.7, 0.63), Vector3(0.3, 0.2, 0.02), Color(0.1, 0.12, 0.14))


## What people keep behind their building, and a lamp. holder stands in the middle of the back wall.
static func _behind(holder: Node3D, kind: String) -> void:
	_block(holder, Vector3(0, 3.75, 0.55), Vector3(0.5, 0.1, 0.36), STEEL)
	_beam(holder, Vector3(0, 3.67, 0.57), Vector3(0.36, 0.07, 0.24), Color(1.0, 0.8, 0.52))
	_spot(holder, Vector3(0, 3.2, 1.5), Color(1.0, 0.8, 0.52), 1.3, 7.5)
	match _what:
		"cabin": # firewood between two posts, under a little roof
			for x: float in [-1.3, 1.3]:
				_block(holder, Vector3(x, 0.75, 0.68), Vector3(0.1, 1.5, 0.5), WOOD.darkened(0.3))
			_block(holder, Vector3(0, 1.56, 0.72), Vector3(3.0, 0.07, 0.72), WOOD.darkened(0.4)).rotation_degrees.x = 10.0
			for row in 6:
				for i in 11 - row % 2:
					var log_of := _block(holder, Vector3((i - 5) * 0.23 + (row % 2) * 0.115, 0.12 + row * 0.2, 0.68 + 0.03 * ((i * 5 + row * 3) % 3)), Vector3.ONE, [WOOD, WOOD.lightened(0.15), WOOD.darkened(0.2)][(i * 7 + row * 5) % 3])
					log_of.mesh = CylinderMesh.new()
					log_of.mesh.top_radius = 0.108
					log_of.mesh.bottom_radius = 0.108
					log_of.mesh.height = 0.44
					log_of.mesh.radial_segments = 8
					log_of.mesh.rings = 0
					log_of.rotation_degrees.x = 90.0
		"house", "manor": # a bench with pots, and a lattice above it
			for i in 7:
				_block(holder, Vector3(-1.2 + i * 0.4, 1.9, 0.46), Vector3(0.05, 2.4, 0.04), WOOD.lightened(0.1))
			for i in 6:
				_block(holder, Vector3(0, 0.9 + i * 0.4, 0.48), Vector3(2.5, 0.05, 0.04), WOOD.lightened(0.1))
			_block(holder, Vector3(0, 0.3, 0.75), Vector3(2.6, 0.6, 0.55), Color(0.42, 0.33, 0.26))
			for x: float in [-0.7, 0.7]:
				_bush(holder, Vector3(x, 0.5, 0.75))
		_:
			if kind == "workshop":
				return
			# Machines for the air on brackets, with a duct that runs up the wall.
			for x: float in ([-1.0, 1.0] if kind == "shop" else [-6.0, 6.0]):
				_block(holder, Vector3(x, 1.5, 0.75), Vector3(1.4, 1.0, 0.6), Color(0.6, 0.62, 0.63))
				for i in 6:
					_block(holder, Vector3(x, 1.15 + i * 0.14, 1.06), Vector3(1.1, 0.05, 0.03), Color(0.12, 0.13, 0.14))
				for side: float in [-0.5, 0.5]:
					_block(holder, Vector3(x + side, 0.95, 0.7), Vector3(0.08, 0.1, 0.6), STEEL.lightened(0.2))
				_block(holder, Vector3(x, 3.4, 0.62), Vector3(0.4, 2.8, 0.34), Color(0.5, 0.52, 0.54))
				for y: float in [2.6, 4.2]:
					_block(holder, Vector3(x, y, 0.62), Vector3(0.5, 0.08, 0.42), STEEL.lightened(0.2))
			if kind == "shop":
				for box: Array in [[3.4, 0.4, 0.8], [3.3, 1.05, 0.5], [-3.3, 0.45, 0.9]]:
					_block(holder, Vector3(box[0], box[1], 0.78), Vector3(box[2], box[2], 0.62), WOOD.lightened(0.12))
					_block(holder, Vector3(box[0], box[1], 0.78), Vector3(box[2] + 0.04, 0.08, 0.66), WOOD.darkened(0.25))


## Posts between the cells of a wall, a beam above and a base below.
static func _wall_trim(holder: Node3D, kind: String, many: int, door := false) -> void:
	var wide := many * 4.0
	var post := STEEL if kind != "home" else (WOOD if _what != "manor" else TONES.manor.wall.lightened(0.25))
	for i in range(1, many):
		if door and absf(i - many * 0.5) < 1.0:
			continue # the door has a frame of its own
		_block(holder, Vector3(i * 4.0 - wide * 0.5, 2.45, 0.42), Vector3(0.18 if kind == "home" else 0.42, 4.9, 0.14 if kind == "home" else 0.2), post)
	for side: float in ([-1.0, 1.0] if door else [0.0]):
		var long := (wide - 4.0) * 0.5 if door else wide
		var x := side * (2.0 + long * 0.5)
		_block(holder, Vector3(x, 4.74, 0.44), Vector3(long, 0.26, 0.14), post)
		if kind == "home":
			_block(holder, Vector3(x, 0.3, 0.42), Vector3(long, 0.6, 0.12), CONCRETE.darkened(0.15))
		else:
			_block(holder, Vector3(x, 0.28, 0.44), Vector3(long, 0.56, 0.16), STEEL)


## What stands before the door of a home.
static func _porch(root: Node3D, half: Vector2, wide: float) -> void:
	var tone: Dictionary = TONES[_what]
	match _what:
		"house": # a veranda along the whole front
			var roof := _block(root, Vector3(0, 3.62, half.y - 0.25), Vector3(wide * 2.0 + 1.4, 0.14, 2.0), Color(0.34, 0.2, 0.14))
			roof.rotation_degrees.x = 6.0
			_block(root, Vector3(0, 3.36, half.y - 0.1), Vector3(wide * 2.0 + 1.0, 0.2, 0.14), WOOD)
			for x: float in [-wide - 0.3, -2.4, 2.4, wide + 0.3]:
				_block(root, Vector3(x, 1.7, half.y - 0.1), Vector3(0.18, 3.4, 0.18), WOOD)
			for side: float in [-1.0, 1.0]:
				for y: float in [0.5, 0.95]:
					_block(root, Vector3(side * (wide + 2.7) * 0.5, y, half.y - 0.1), Vector3(wide - 2.1, 0.08, 0.08), WOOD)
		"manor": # columns and a heavy lintel
			_block(root, Vector3(0, 3.72, half.y - 0.35), Vector3(5.6, 0.36, 1.6), tone.wall.lightened(0.25))
			_block(root, Vector3(0, 3.95, half.y - 0.35), Vector3(5.9, 0.12, 1.8), STEEL.lightened(0.1))
			_block(root, Vector3(0, 4.3, half.y + 0.32), Vector3(4.2, 0.62, 0.1), STEEL) # the name stands on its edge
			for x: float in [-1.0, 1.0]:
				var column := _block(root, Vector3(x * 2.4, 1.8, half.y - 0.05), Vector3.ONE, tone.wall.lightened(0.3))
				column.mesh = CylinderMesh.new()
				column.mesh.top_radius = 0.2
				column.mesh.bottom_radius = 0.25
				column.mesh.height = 3.5
				column.mesh.radial_segments = 16
				_block(root, Vector3(x * 2.4, 0.12, half.y - 0.05), Vector3(0.66, 0.24, 0.66), tone.wall.lightened(0.2))
				_block(root, Vector3(x * 2.4, 3.48, half.y - 0.05), Vector3(0.6, 0.14, 0.6), tone.wall.lightened(0.2))
		_:
			_block(root, Vector3(0, 3.62, half.y - 0.35), Vector3(5.0, 0.14, 1.5), Color(0.36, 0.17, 0.12))
			_block(root, Vector3(0, 3.5, half.y + 0.34), Vector3(5.0, 0.2, 0.12), WOOD)
			for x: float in [-1.0, 1.0]:
				_block(root, Vector3(x * 2.38, 1.75, half.y - 0.12), Vector3(0.16, 3.5, 0.16), WOOD)
	if _what == "manor":
		return
	# A bench beside the door.
	for i in 3:
		_block(root, Vector3(3.6, 0.46, half.y - 0.5 + i * 0.12), Vector3(1.5, 0.05, 0.1), WOOD.lightened(0.1))
	for x: float in [3.0, 4.2]:
		_block(root, Vector3(x, 0.22, half.y - 0.38), Vector3(0.08, 0.44, 0.32), STEEL.lightened(0.1))


static var _room: ShaderMaterial
static var _rooms := 0


## How dark it is outside, from 0 to 1: by day a room behind glass looks dim, at night its light shows.
static func set_dark(dark: float) -> void:
	if absf(dark - _dark) < 0.02:
		return
	_dark = dark
	for made: StandardMaterial3D in _beams.values():
		_light(made)
	if _room != null:
		_room.set_shader_parameter("dark", dark)
	load("res://scenes/structures/home_room.gd").set_dark(dark)


static var _dark := 0.0


static func _light(made: StandardMaterial3D) -> void:
	made.emission_energy_multiplier = float(made.get_meta("power")) * lerpf(float(made.get_meta("day")), 1.25, _dark)


static var _beams := {}


## A light strip: strong at night, faint by day.
static func _beam(root: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	if not _beams.has(color):
		var made := Art.tint(color, 1.0)
		made.set_meta("power", 2.0)
		made.set_meta("day", 0.4)
		_light(made)
		_beams[color] = made
	var mesh := _block(root, at, size, Color.WHITE)
	mesh.set_surface_override_material(0, _beams[color])
	return mesh


## A room behind glass, drawn on a flat square: see room_behind.gdshader. power is how brightly it is lit at night.
static func _back(root: Node3D, at: Vector3, size: Vector3, color: Color, power := 0.7) -> void:
	if _known:
		return
	if _room == null:
		_room = ShaderMaterial.new()
		_room.shader = load("res://scenes/structures/room_behind.gdshader")
		_room.set_shader_parameter("dark", _dark)
	_rooms += 1
	var tools := SurfaceTool.new()
	tools.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		tools.set_color(Color(color.srgb_to_linear(), power))
		tools.set_normal(Vector3(0, 0, 1))
		tools.set_uv(Vector2(corner.x + (_rooms % 5) * 10.0, corner.y))
		tools.set_uv2(Vector2(size.x, size.y))
		tools.add_vertex(Vector3((corner.x - 0.5) * size.x, (0.5 - corner.y) * size.y, size.z * 0.5))
	var pane := MeshInstance3D.new()
	pane.mesh = tools.commit()
	pane.mesh.surface_set_material(0, _room)
	pane.set_meta("plain", true)
	pane.position = at
	root.add_child(pane)


static var _glass: StandardMaterial3D


## A curtain that hangs in folds. By night the light of the room shows through it, as strongly as lit says.
static func _drape(root: Node3D, at: Vector3, size: Vector2, color: Color, lit: float) -> void:
	if _known:
		return
	var key := "%s %s" % [size, color]
	if not _drapes.has(key):
		var tools := SurfaceTool.new()
		tools.begin(Mesh.PRIMITIVE_TRIANGLES)
		var folds := 14
		for i in folds:
			var points: Array[Vector3] = []
			for end: int in [i, i + 1]:
				var x := (float(end) / folds - 0.5) * size.x
				var z := 0.045 if end % 2 else -0.02
				points.append(Vector3(x, size.y * 0.5, z * 0.6))
				points.append(Vector3(x, -size.y * 0.5 + 0.025 * sin(end * 2.1), z))
			var out := (points[2] - points[0]).cross(points[1] - points[0]).normalized() * -1.0
			if out.z < 0.0:
				out = -out
			tools.set_normal(out)
			for corner: int in [0, 2, 3, 0, 3, 1]:
				tools.add_vertex(points[corner])
		_drapes[key] = tools.commit()
	var name_of := "cloth %s %s" % [color, lit]
	if not _beams.has(name_of):
		var made := Art.tint(color, 1.0)
		made.roughness = 0.95
		made.cull_mode = BaseMaterial3D.CULL_DISABLED
		made.set_meta("power", lit)
		made.set_meta("day", 0.0)
		_light(made)
		_beams[name_of] = made
	var cloth := MeshInstance3D.new()
	cloth.mesh = _drapes[key]
	cloth.set_surface_override_material(0, _beams[name_of])
	cloth.set_meta("plain", true)
	cloth.position = at
	root.add_child(cloth)


static var _drapes := {}


static func _pane(root: Node3D, at: Vector3, size: Vector3) -> void:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.albedo_color = Color(0.2, 0.3, 0.38, 0.16)
		_glass.metallic = 0.5
		_glass.roughness = 0.05
	var pane := _block(root, at, size, Color.WHITE)
	pane.set_surface_override_material(0, _glass)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The porch and the slope people walk on.
func _add_stairs(body: StaticBody3D) -> void:
	var half := Catalog.half(type)
	_solid(body, Vector3(0, -DEPTH * 0.5, half.y + PORCH * 0.5), Vector3(STAIRS_WIDE, DEPTH, PORCH))
	var ramp := CollisionShape3D.new()
	var from := half.y + PORCH
	var long := steps + STAIRS_SINK
	var drop := long * STAIRS_FALL
	var points := PackedVector3Array()
	for x: float in [-STAIRS_WIDE * 0.5, STAIRS_WIDE * 0.5]:
		points.append_array([Vector3(x, 0, from), Vector3(x, -drop, from + long), Vector3(x, -drop - 2.0, from + long), Vector3(x, -drop - 2.0, from)])
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	ramp.shape = hull
	body.add_child(ramp)


## Porch, steps and lights in front of a high door. Asking again with another length replaces them.
static func show_stairs(parent: Node3D, what: String, length: float) -> void:
	var old := parent.get_node_or_null("Stairs")
	if old != null:
		if is_equal_approx(float(old.get_meta("length")), length):
			return
		parent.remove_child(old)
		old.queue_free()
	var root := Node3D.new()
	root.name = "Stairs"
	root.set_meta("length", length)
	parent.add_child(root)
	if length <= 0.0:
		return
	var glow: Color = GLOW[str(Catalog.spec(what).kind)]
	var from := Catalog.half(what).y + PORCH
	_block(root, Vector3(0, -DEPTH * 0.5 + 0.01, from - PORCH * 0.5), Vector3(STAIRS_WIDE, DEPTH, PORCH), Color(0.5, 0.49, 0.46) if what == "settlement" else STEEL.lightened(0.06))
	var treads := MultiMeshInstance3D.new()
	treads.multimesh = MultiMesh.new()
	treads.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	treads.multimesh.mesh = BoxMesh.new()
	treads.multimesh.instance_count = ceili((length + STAIRS_SINK) / 0.5)
	var stone := Color(0.5, 0.49, 0.46) if what == "settlement" else STEEL.lightened(0.14)
	treads.material_override = _paint(stone)
	for i in treads.multimesh.instance_count:
		# The top of a tread lies on the slope people walk on.
		var top := -(i + 0.5) * 0.5 * STAIRS_FALL
		treads.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(STAIRS_WIDE, 2.0, 0.5)), Vector3(0, top - 1.0, from + (i + 0.5) * 0.5)))
	root.add_child(treads)
	var edges := MultiMeshInstance3D.new() # a pale edge on every step
	edges.multimesh = MultiMesh.new()
	edges.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	edges.multimesh.mesh = BoxMesh.new()
	edges.multimesh.instance_count = treads.multimesh.instance_count
	edges.material_override = _paint(stone.lightened(0.25))
	for i in edges.multimesh.instance_count:
		edges.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(STAIRS_WIDE + 0.02, 0.05, 0.07)), Vector3(0, -(i + 0.5) * 0.5 * STAIRS_FALL - 0.015, from + (i + 1) * 0.5 - 0.025)))
	root.add_child(edges)
	for side: float in [-1.0, 1.0]:
		for i in ceili(length / 2.0) + 1:
			var along := minf(i * 2.0, length)
			var foot := Vector3(side * (STAIRS_WIDE * 0.5 - 0.12), -along * STAIRS_FALL, from + along)
			_block(root, foot + Vector3(0, 0.45, 0), Vector3(0.1, 0.9, 0.1), STEEL)
			_lamp(root, foot + Vector3(0, 0.95, 0), Vector3(0.14, 0.1, 0.14), glow)


## One floor of outward facing wall pieces between steel corners, under a flat roof.
static func _storey(root: Node3D, cells: Vector2i, y: float, look: Array, door: bool, glow: Color, kind := "", top := true) -> void:
	var make := KitRoom.new(root)
	var wide := cells.x * 4.0
	var deep := cells.y * 4.0
	var kit := not look.is_empty()
	for i in cells.x:
		var x := (i + 0.5) * 4.0 - wide * 0.5
		for piece: String in look[(i + 1) % 2] if kit else []:
			make.kit(piece, Vector3(x, y, -deep * 0.5 - 2.4), KitRoom.TURN["S"])
		if door and i == cells.x / 2:
			continue
		if not _bay(root, kind, i, Vector3(x, y, deep * 0.5), glow):
			for piece: String in look[(i + 1) % 2]:
				make.kit(piece, Vector3(x, y, deep * 0.5 + 2.4), KitRoom.TURN["N"])
	if not kit:
		var walls := [[Vector3(-wide * 0.5, y, 0), -90.0, cells.y], [Vector3(wide * 0.5, y, 0), 90.0, cells.y], [Vector3(0, y, -deep * 0.5), 180.0, cells.x]]
		for wall: Array in walls:
			var holder := Node3D.new()
			holder.position = wall[0]
			holder.rotation_degrees.y = wall[1]
			root.add_child(holder)
			_side(holder, kind, wall[2], glow, door and wall[1] == 180.0)
		if kind != "shop":
			var front := Node3D.new()
			front.position = Vector3(0, y, deep * 0.5)
			root.add_child(front)
			_wall_trim(front, kind, cells.x, door)
	for i in cells.y if kit else 0:
		var z := (i + 0.5) * 4.0 - deep * 0.5
		for piece: String in look[i % 2]:
			make.kit(piece, Vector3(-wide * 0.5 - 2.4, y, z), KitRoom.TURN["E"])
			make.kit(piece, Vector3(wide * 0.5 + 2.4, y, z), KitRoom.TURN["W"])
	var corner: Color = {"cabin": WOOD.darkened(0.25), "house": WOOD, "manor": TONES.manor.wall.lightened(0.25)}.get(_what, STEEL)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_block(root, Vector3(x * (wide * 0.5 + 0.2), y + 2.5, z * (deep * 0.5 + 0.2)), Vector3(0.7, 5.0, 0.7) if kind == "home" else Vector3(0.9, 5.0, 0.9), corner)
	# A dark core, so nothing shows through windows and gaps.
	_block(root, Vector3(0, y + 2.45, 0), Vector3(wide - 0.3, 4.9, deep - 0.3), Color(0.05, 0.06, 0.08))
	if _what == "cabin":
		_gable(root, wide, deep)
	else:
		_flat_roof(root, wide, deep, y, top)
	if kind != "home":
		_beam(root, Vector3(0, y + 4.95, deep * 0.5 + 0.86), Vector3(wide * 0.9, 0.06, 0.06), glow)
	if door:
		_door(root, Vector3(0, y, deep * 0.5 + 0.35), glow, kind)


static func _flat_roof(root: Node3D, wide: float, deep: float, y: float, top: bool) -> void:
	_block(root, Vector3(0, y + 4.93, 0), Vector3(wide + 0.66, 0.2, deep + 0.66), STEEL) # no slit above the walls
	var slab := STEEL.lightened(0.08)
	_block(root, Vector3(0, y + 5.15, 0), Vector3(wide + 1.7, 0.35, deep + 1.7), STEEL)
	_block(root, Vector3(0, y + 5.4, 0), Vector3(wide + 0.9, 0.3, deep + 0.9), slab)
	for i in range(1, int(wide / 4.0)):
		_block(root, Vector3(i * 4.0 - wide * 0.5, y + 5.555, 0), Vector3(0.1, 0.03, deep + 0.9), STEEL)
	if not top:
		return
	for side: float in [-1.0, 1.0]: # a raised edge
		_block(root, Vector3(side * (wide * 0.5 + 0.32), y + 5.7, 0), Vector3(0.26, 0.4, deep + 0.9), STEEL.lightened(0.16))
		_block(root, Vector3(0, y + 5.7, side * (deep * 0.5 + 0.32)), Vector3(wide + 0.9, 0.4, 0.26), STEEL.lightened(0.16))


## The pitched roof of a cabin, with its chimney. The ridge runs from side to side.
static func _gable(root: Node3D, wide: float, deep: float) -> void:
	var tiles := Color(0.33, 0.15, 0.11)
	var foot := 5.25
	var rise := 2.2
	var run := deep * 0.5 + 0.5
	_block(root, Vector3(0, 5.07, 0), Vector3(wide + 0.9, 0.36, deep + 0.9), WOOD.darkened(0.25))
	var loft := _block(root, Vector3(0, foot + rise * 0.5, 0), Vector3.ONE, TONES.cabin.wall)
	loft.mesh = PrismMesh.new()
	loft.mesh.size = Vector3(run * 2.0, rise, wide + 0.5)
	loft.rotation_degrees.y = 90.0
	var fall := atan(rise / run)
	var long := Vector2(run, rise).length() + 0.55
	for side: float in [-1.0, 1.0]:
		var slope := Basis(Vector3.RIGHT, side * fall)
		var middle := Vector3(0, foot + rise, 0) + slope * Vector3(0, 0.1, side * long * 0.5)
		_block(root, Vector3.ZERO, Vector3(wide + 1.8, 0.18, long), tiles).transform = Transform3D(slope, middle)
		for i in range(1, 6): # rows of tiles
			_block(root, Vector3.ZERO, Vector3(wide + 1.84, 0.05, 0.12), tiles.darkened(0.35)).transform = Transform3D(slope, middle + slope * Vector3(0, 0.1, (i / 6.0 - 0.5) * long))
	_block(root, Vector3(0, foot + rise + 0.16, 0), Vector3(wide + 1.9, 0.16, 0.34), tiles.darkened(0.35))
	for side: float in [-1.0, 1.0]: # a small round-cornered window under each gable
		_back(root, Vector3(side * (wide * 0.5 + 0.27), foot + 0.75, 0), Vector3(0.04, 0.7, 0.9), Color(1.0, 0.7, 0.4), 0.6)
		_block(root, Vector3(side * (wide * 0.5 + 0.28), foot + 0.75, 0), Vector3(0.08, 0.76, 0.07), WOOD)
		for y: float in [-0.38, 0.38]:
			_block(root, Vector3(side * (wide * 0.5 + 0.28), foot + 0.75 + y, 0), Vector3(0.1, 0.08, 1.0), WOOD)
	var chimney := Vector3(-wide * 0.3, foot + 1.9, -deep * 0.2)
	_block(root, chimney, Vector3(0.9, 3.0, 0.9), Color(0.4, 0.37, 0.34))
	_block(root, chimney + Vector3(0, 1.5, 0), Vector3(1.1, 0.18, 1.1), Color(0.28, 0.26, 0.25))
	_block(root, chimney + Vector3(0, 1.62, 0), Vector3(0.5, 0.2, 0.5), Color(0.05, 0.05, 0.05))


## The entrance. front is the middle of its sill.
static func _door(root: Node3D, front: Vector3, glow: Color, kind: String) -> void:
	var home := kind == "home"
	var leaf: Color = TONES[_what].door if home else Color(0.3, 0.34, 0.39)
	var jamb: Color = {"cabin": WOOD.darkened(0.25), "house": WOOD, "manor": TONES.manor.wall.lightened(0.25)}.get(_what, STEEL)
	for side: float in [-1.0, 1.0]:
		_block(root, front + Vector3(side * 1.75, 2.2, 0), Vector3(0.5, 4.4, 0.9), jamb)
		if home: # a lantern on each side
			_block(root, front + Vector3(side * 1.75, 2.45, 0.52), Vector3(0.2, 0.42, 0.16), STEEL)
			_beam(root, front + Vector3(side * 1.75, 2.43, 0.54), Vector3(0.14, 0.26, 0.17), glow)
		else:
			_beam(root, front + Vector3(side * 1.45, 1.9, 0.47), Vector3(0.07, 3.2, 0.05), glow)
		if kind == "hall": # a second, pale frame
			_block(root, front + Vector3(side * 2.45, 2.45, 0.2), Vector3(0.7, 4.9, 1.0), HALL.lightened(0.25))
	_block(root, front + Vector3(0, 4.25, 0), Vector3(4.0, 1.3, 0.9), jamb if home else STEEL)
	if home and _what != "manor": # the board that carries the name
		_block(root, front + Vector3(0, 4.42, 0.44), Vector3(3.8, 0.7, 0.08), STEEL)
	_block(root, front + Vector3(0, 1.8, -0.1), Vector3(3.0, 3.6, 0.3), leaf.darkened(0.25))
	_block(root, front + Vector3(0, 1.8, 0.07), Vector3(0.06, 3.6, 0.04), Color(0.05, 0.06, 0.08))
	for side: float in [-1.0, 1.0]: # two leaves with panels, a small window and a handle
		var x := side * 0.74
		_block(root, front + Vector3(x, 0.75, 0.06), Vector3(1.08, 1.1, 0.06), leaf)
		if not home:
			_block(root, front + Vector3(x, 1.52, 0.06), Vector3(1.08, 0.14, 0.05), glow.darkened(0.45))
		_block(root, front + Vector3(x, 2.55, 0.06), Vector3(1.08, 1.5, 0.06), leaf)
		_back(root, front + Vector3(x, 2.6, 0.1), Vector3(0.62, 0.9, 0.03), glow.lerp(Color(1.0, 0.85, 0.65), 0.5))
		for edge: float in [-1.0, 1.0]:
			_block(root, front + Vector3(x + edge * 0.34, 2.6, 0.11), Vector3(0.06, 1.02, 0.06), leaf.darkened(0.35))
			_block(root, front + Vector3(x, 2.6 + edge * 0.48, 0.11), Vector3(0.74, 0.06, 0.06), leaf.darkened(0.35))
		_block(root, front + Vector3(side * 0.16, 1.25, 0.13), Vector3(0.05, 0.6, 0.06), Color(0.7, 0.72, 0.75))
	_spot(root, front + Vector3(0, 3.3, 1.4), glow, 1.4, 8.0)


static func _spot(root: Node3D, at: Vector3, color: Color, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.light_specular = 0.0 # or it is a white dot in every pane
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 45.0
	root.add_child(lamp)


## A machine for the air on a flat roof.
static func _cooler(root: Node3D, at: Vector3) -> void:
	_block(root, at + Vector3(0, 0.5, 0), Vector3(1.7, 0.9, 1.1), Color(0.55, 0.57, 0.58))
	for i in 5:
		_block(root, at + Vector3(0, 0.25 + i * 0.13, 0.56), Vector3(1.4, 0.05, 0.03), Color(0.12, 0.13, 0.14))
	_block(root, at + Vector3(0, 0.97, 0), Vector3(0.8, 0.06, 0.8), Color(0.12, 0.13, 0.14))


static func _hatch(root: Node3D, at: Vector3) -> void:
	_block(root, at + Vector3(0, 0.14, 0), Vector3(1.2, 0.28, 1.2), STEEL.lightened(0.2))
	_block(root, at + Vector3(0, 0.32, 0), Vector3(1.0, 0.08, 1.0), STEEL.lightened(0.32))


## A small sign that stands out from the wall, to be seen from the side.
static func _blade(root: Node3D, at: Vector3, glow: Color, kind: String) -> void:
	_block(root, at, Vector3(0.14, 1.1, 1.0), STEEL)
	_block(root, at + Vector3(0, 0.45, -0.55), Vector3(0.06, 0.06, 0.4), STEEL.lightened(0.2))
	for side: float in [-1.0, 1.0]:
		var face := Node3D.new()
		face.position = at + Vector3(side * 0.09, 0, 0)
		face.rotation_degrees.y = side * 90.0
		root.add_child(face)
		_icon(face, 0.6, glow, kind)


## A bag for a shop, a cogwheel for a workshop, made of lit bars. It faces Z.
static func _icon(root: Node3D, size: float, glow: Color, kind: String) -> void:
	if kind == "shop":
		_beam(root, Vector3(0, -size * 0.14, 0), Vector3(size, size * 0.72, 0.04), glow)
		for side: float in [-1.0, 1.0]:
			_beam(root, Vector3(side * size * 0.24, size * 0.36, 0), Vector3(size * 0.09, size * 0.3, 0.04), glow)
		_beam(root, Vector3(0, size * 0.52, 0), Vector3(size * 0.57, size * 0.09, 0.04), glow)
		return
	for i in 4:
		var bar := _beam(root, Vector3.ZERO, Vector3(size, size * 0.26, 0.04), glow)
		bar.rotation_degrees.z = i * 45.0
	_block(root, Vector3(0, 0, 0.012), Vector3(size * 0.3, size * 0.3, 0.05), STEEL)


## What tells the kinds apart from afar.
static func _trimmings(root: Node3D, kind: String, cells: Vector2i, roof: float, half: Vector2, glow: Color, storeys: int) -> void:
	var wide := cells.x * 2.0
	var deep := cells.y * 2.0
	var high := roof + 5.55 if storeys > 1 else roof
	match kind:
		"home":
			_porch(root, half, wide)
			if _what != "cabin":
				_model(root, Art.NATURE + "SolarPanel_Roof.gltf", 3.0, Vector3(0.0, high, -deep * 0.25))
				_model(root, Art.NATURE + "Roof_Antenna.gltf", 2.6, Vector3(wide * 0.4, high, -deep * 0.5))
			if _what == "house":
				_cooler(root, Vector3(-wide * 0.55, roof, deep * 0.55))
				_hatch(root, Vector3(wide * 0.5, roof, deep * 0.55))
			if _what == "manor":
				_terrace(root, wide, deep, roof)
			for x: float in [-1.0, 1.0]:
				_block(root, Vector3(x * (half.x - 1.6), 0.3, half.y - 0.42), Vector3(2.0, 0.6, 0.6), STEEL.lightened(0.1))
				_bush(root, Vector3(x * (half.x - 1.6), 0.5, half.y - 0.42))
		"shop":
			# A bright awning over the whole front, in stripes.
			var count := int(wide)
			for i in count:
				var color := glow.darkened(0.35) if i % 2 == 0 else Color(0.85, 0.87, 0.9)
				var part := _block(root, Vector3((i + 0.5) * 2.0 - wide, 3.95, deep + 1.0), Vector3(2.0, 0.08, 1.9), color)
				part.rotation_degrees.x = 16.0
			_block(root, Vector3(0, 4.22, deep + 1.93), Vector3(4.2, 0.66, 0.1), STEEL) # the name, in front of the awning
			_beam(root, Vector3(0, 3.86, deep + 1.95), Vector3(4.2, 0.05, 0.1), glow)
			for x: float in [-1.8, 1.8]:
				_block(root, Vector3(x, 4.36, deep + 1.4), Vector3(0.06, 0.06, 1.1), STEEL.lightened(0.2))
			var board := Vector3(0, roof + 2.35, 0)
			_block(root, board, Vector3(3.0, 1.9, 0.14), STEEL)
			for y: float in [-0.95, 0.95]:
				_block(root, board + Vector3(0, y, 0), Vector3(3.2, 0.12, 0.26), STEEL.lightened(0.2))
			for x: float in [-1.0, 1.0]:
				_block(root, board + Vector3(x * 1.54, 0, 0), Vector3(0.12, 1.9, 0.26), STEEL.lightened(0.2))
				_block(root, Vector3(x * 1.1, roof + 0.8, -0.2), Vector3(0.15, 2.4, 0.15), STEEL)
				_beam(root, board + Vector3(x * 1.1, 0, 0.09), Vector3(0.06, 1.3, 0.04), glow)
			var bag := Node3D.new()
			bag.position = board + Vector3(0, -0.06, 0.09)
			root.add_child(bag)
			_icon(bag, 1.2, glow, kind)
			_blade(root, Vector3(wide + 0.35, 2.9, deep + 1.15), glow, kind)
			_cooler(root, Vector3(-wide * 0.6, roof, -deep * 0.45))
			_hatch(root, Vector3(wide * 0.6, roof, -deep * 0.45))
		"workshop":
			for x: float in [-1.0, 0.0]:
				var stack := MeshInstance3D.new()
				stack.mesh = CylinderMesh.new()
				stack.mesh.top_radius = 0.42
				stack.mesh.bottom_radius = 0.6
				stack.mesh.height = 4.6
				stack.set_surface_override_material(0, _paint(Color(0.32, 0.3, 0.3)))
				stack.position = Vector3(x * 1.8 - 1.5, roof + 2.2, -deep * 0.5)
				root.add_child(stack)
				_beam(root, stack.position + Vector3(0, 1.7, 0), Vector3(1.0, 0.14, 1.0), glow)
			_model(root, Art.NATURE + "Roof_Radar.gltf", 2.4, Vector3(wide * 0.55, roof, deep * 0.4))
			_model(root, Art.NATURE + "Roof_VentL.gltf", 2.0, Vector3(wide * 0.5, roof, -deep * 0.4))
			_blade(root, Vector3(wide + 0.35, 2.9, deep + 1.15), glow, kind)
			_cooler(root, Vector3(-wide * 0.55, roof, deep * 0.4))
		"hall":
			for x: float in [-1.0, 1.0]:
				_block(root, Vector3(x * (wide + 0.25), 4.8, deep + 0.25), Vector3(1.5, 9.6, 1.5), STEEL)
				_block(root, Vector3(x * (wide + 0.25), 0.4, deep + 0.25), Vector3(1.8, 0.8, 1.8), HALL.darkened(0.2))
				_beam(root, Vector3(x * (wide + 0.25), 9.8, deep + 0.25), Vector3(1.1, 0.5, 1.1), glow)
				_beam(root, Vector3(x * (wide + 0.25), 5.2, deep + 1.01), Vector3(0.12, 7.6, 0.05), glow)
				_spot(root, Vector3(x * (wide - 1.2), 1.0, deep + 2.2), glow.lightened(0.3), 1.6, 7.0)
				var cloth := MeshInstance3D.new() # a banner on each side of the door
				cloth.mesh = PlaneMesh.new()
				cloth.mesh.size = Vector2(1.3, 3.7)
				cloth.mesh.orientation = PlaneMesh.FACE_Z
				cloth.mesh.subdivide_depth = 12
				cloth.mesh.subdivide_width = 3
				cloth.position = Vector3(x * 6.0, 2.75, deep + 1.0)
				cloth.set_surface_override_material(0, load("res://scenes/structures/town_exterior.gd")._cloth(Color(0.36, 0.2, 0.6)))
				cloth.set_meta("keep", true)
				root.add_child(cloth)
				_block(root, Vector3(x * 6.0, 4.65, deep + 0.95), Vector3(1.6, 0.08, 0.12), STEEL.lightened(0.2))
			_block(root, Vector3(0, 4.42, deep + 0.98), Vector3(6.2, 0.9, 0.16), STEEL)
			_beam(root, Vector3(0, 3.94, deep + 1.0), Vector3(6.2, 0.05, 0.12), glow)
			_model(root, Art.ESSENTIALS + "Prop_SatelliteDish.gltf", 4.0, Vector3(0, high, -deep * 0.3))
			_cooler(root, Vector3(-wide * 0.8, roof, -deep * 0.3))
			_hatch(root, Vector3(wide * 0.8, roof, -deep * 0.3))


## The roof of a manor's ground floor is a terrace: a railing, plants and a bench.
static func _terrace(root: Node3D, wide: float, deep: float, roof: float) -> void:
	var pale: Color = TONES.manor.wall.lightened(0.25)
	var front := deep + 0.45
	var side := wide + 0.45
	for y: float in [0.5, 1.0]:
		_block(root, Vector3(0, roof + y, front), Vector3(side * 2.0, 0.07, 0.07), STEEL.lightened(0.15))
		for x: float in [-1.0, 1.0]:
			_block(root, Vector3(x * side, roof + y, 0), Vector3(0.07, 0.07, front * 2.0), STEEL.lightened(0.15))
	for i in int(wide) + 1:
		_block(root, Vector3(lerpf(-side, side, float(i) / int(wide)), roof + 0.52, front), Vector3(0.12, 1.05, 0.12), pale)
	for i in int(deep):
		for x: float in [-1.0, 1.0]:
			_block(root, Vector3(x * side, roof + 0.52, lerpf(-front, front, float(i) / int(deep))), Vector3(0.12, 1.05, 0.12), pale)
	for x: float in [-1.0, 1.0]:
		_block(root, Vector3(x * wide * 0.82, roof + 0.3, deep * 0.72), Vector3(1.8, 0.6, 0.7), STEEL.lightened(0.1))
		_bush(root, Vector3(x * wide * 0.82, roof + 0.5, deep * 0.72))
	_block(root, Vector3(0, roof + 0.45, deep * 0.5), Vector3(2.4, 0.1, 0.6), WOOD)
	for x: float in [-0.9, 0.9]:
		_block(root, Vector3(x, roof + 0.2, deep * 0.5), Vector3(0.12, 0.4, 0.5), STEEL)


static func _model(root: Node3D, path: String, longest: float, at: Vector3) -> void:
	if ResourceLoader.exists(path):
		Art.place_sized(root, path, longest, at)


static var _known := false # the plain parts of this type are one mesh already, so none have to be made
static var _nobody: MeshInstance3D
static var _cube := BoxMesh.new()


static func _block(root: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	if _known:
		if _nobody == null:
			_nobody = MeshInstance3D.new()
		_nobody.mesh = _cube
		return _nobody
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.set_surface_override_material(0, _paint(color))
	mesh.position = at
	root.add_child(mesh)
	return mesh


static var _paints := {}


static func _paint(color: Color) -> StandardMaterial3D:
	if not _paints.has(color):
		var made := StandardMaterial3D.new()
		made.albedo_color = color
		made.metallic = 0.3
		made.roughness = 0.6
		_paints[color] = made
	return _paints[color]


## A bush as it grows on the land, leaves in the wind and all.
static func _bush(root: Node3D, at: Vector3) -> void:
	var leaves: Mesh = load("res://scenes/look/trees.gd").mesh("Bush_Common")
	if leaves == null:
		return
	var bush := MeshInstance3D.new()
	bush.mesh = leaves
	bush.scale = Vector3.ONE * 1.3 / maxf(0.1, leaves.get_aabb().size.y)
	bush.position = at
	root.add_child(bush)


static var _lamps := {}


static func _lamp(root: Node3D, at: Vector3, size: Vector3, color: Color, power := 2.4) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	var key := [color, power]
	if not _lamps.has(key):
		_lamps[key] = Art.tint(color, power)
	mesh.set_surface_override_material(0, _lamps[key])
	mesh.position = at
	root.add_child(mesh)
