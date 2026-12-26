extends Node3D

## The rooms of one structure. The origin is the middle of the door sill, and the rooms run towards -Z.
## The server builds only the solid parts, the controls and what is built in; clients add the art.

const Art = preload("res://game/art.gd")
const Catalog = preload("res://game/structure_catalog.gd")
const Console = preload("res://scenes/space/ship_console.gd")
const KitRoom = preload("res://scenes/space/kit_room.gd")
const Access = preload("res://scenes/structures/structure_access.gd")
const HomeRoom = preload("res://scenes/structures/home_room.gd")
const STORAGE := preload("res://scenes/interact/storage_container.tscn")
const STATION := preload("res://scenes/interact/production_station.tscn")

const LOOKS := {
	"home": {"light": Color(1.0, 0.92, 0.8)},
	"shop": {"side": [["WallWideBand_Straight", "TopSimple_Straight"], ["WallAstra_Straight_Flat", "TopAstra_Straight"]], "end": ["WallWideBand_Straight", "TopSimple_Straight"], "floor": ["Platform_Squares", "Platform_Simple"], "light": Color(0.88, 0.96, 1.0)},
	"workshop": {"side": [["WallPipe_Straight", "TopCables_Straight"], ["WallBand_Straight", "TopPlates_Straight"]], "end": ["WallBand_Straight", "TopCables_Straight"], "floor": ["Platform_Metal", "Platform_Metal2"], "light": Color(1.0, 0.84, 0.66)},
	"hall": {"side": [["WallWideBand_Straight_TallBand", "TopSimple_Straight"], ["WallAstra_Straight", "TopAstra_Straight"]], "end": ["WallPadded_Straight", "TopPadded_Flat_Straight"], "floor": ["Platform_CenterPlate", "Platform_3Plates"], "light": Color(0.95, 0.9, 1.0)},
}

var index := 0
var type := "cabin"
var vault: Node3D
var stations: Array[Node3D] = []
var trim := 0
var deck := 0
var _solid: StaticBody3D
var _art: Node3D
var _walls: Node3D
var _floor: Node3D
var _machines := []


func setup(structure_index: int, structure_type: String, slot: int) -> void:
	index = structure_index
	type = structure_type
	name = "In_%d" % index
	var spec := Catalog.spec(type)
	var wide: float = spec.inner.x * Catalog.CELL
	var deep: float = spec.inner.y * Catalog.CELL
	var top := Catalog.HEIGHT
	_solid = StaticBody3D.new()
	_solid.name = "Solid"
	_solid.collision_layer = 1
	_solid.collision_mask = 0
	add_child(_solid)
	_box(Vector3(0, -0.5, -deep * 0.5), Vector3(wide + 4, 1, deep + 4))
	_box(Vector3(0, top + 0.5, -deep * 0.5), Vector3(wide + 4, 1, deep + 4))
	# As thick as the door in front of it, or the camera ends up inside the door.
	_box(Vector3(0, top * 0.5, 0.15), Vector3(wide + 4, top, 1.5))
	_box(Vector3(0, top * 0.5, -deep - 0.45), Vector3(wide + 4, top, 1))
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * (wide * 0.5 + 0.45), top * 0.5, -deep * 0.5), Vector3(1, top, deep + 2))
	add_child(Console.make("Exit", slot, "structure_exit", "Go outside", Vector3(2.4, 3.0, 0.4), Vector3(0, 1.5, -0.5)))
	add_child(Console.make("Panel", slot, "structure_panel", "Manage this %s" % str(spec.name).to_lower(), Vector3(0.9, 1.7, 0.7), Vector3(3.2, 0.85, -0.95)))
	# Only the people trusted to decorate reach the vault. Everybody who may come in can use the machines.
	var safe := Access.new()
	safe.setup(index, 2)
	safe.name = "Safe"
	safe.position = Vector3(-2.6, 0, -1.0)
	safe.rotation_degrees.y = 180
	add_child(safe)
	vault = STORAGE.instantiate()
	vault.name = "Vault"
	vault.entity_id = "structure_vault_%d" % index
	vault.prompt_text = "Open vault"
	vault.grid_width = spec.vault.x
	vault.grid_height = spec.vault.y
	if ResourceLoader.exists(Art.ESSENTIALS + "Prop_Chest.gltf"):
		vault.model_path = Art.ESSENTIALS + "Prop_Chest.gltf"
	safe.add_child(vault)
	match str(spec.kind):
		"shop":
			_box(Vector3(0, 0.55, -8.2), Vector3(6.2, 1.1, 0.9))
			var till: Node3D = Console.make("Counter", slot, "structure_counter", "Look at the goods", Vector3(6.4, 1.6, 1.4), Vector3(0, 0.9, -8.0))
			till.max_range = 4.6
			add_child(till)
		"hall":
			add_child(Console.make("Board", slot, "structure_board", "Read the notice board", Vector3(2.6, 2.4, 0.5), Vector3(-6.0, 1.7, -0.8)))
		"workshop":
			for row: Array in Catalog.MACHINES:
				_add_machine(row)


func _add_machine(row: Array) -> void:
	var host := Access.new()
	host.setup(index, 1)
	host.name = "Machine_" + str(row[0])
	host.position = row[2]
	host.rotation_degrees.y = row[3]
	add_child(host)
	var def: Dictionary = BuildingRegistry.get_def(row[1])
	var station: Node3D = STATION.instantiate()
	station.name = "Station"
	station.entity_id = "structure_%s_%d" % [row[0], index]
	station.station_type = row[0]
	station.prompt_text = str(def.display_name)
	host.add_child(station)
	stations.append(station)


func _ready() -> void:
	var headless := DisplayServer.get_name() == "headless"
	for station in stations:
		var host: Node3D = station.get_parent()
		var row: Array = Catalog.MACHINES.filter(func(r: Array) -> bool: return r[0] == station.station_type)[0]
		var def: Dictionary = BuildingRegistry.get_def(row[1])
		# The machine of the furniture list replaces the plain one of the station scene.
		for child in station.get_children():
			if child is Node3D and child.name != "ReadyMark" and not child is AudioStreamPlayer3D and not child is CollisionObject3D:
				child.visible = false
		var turned := Vector3(def.size.z, def.size.y, def.size.x)
		_box(host.position + Vector3(0, turned.y * 0.5, 0), turned)
		if not headless:
			_machines.append([host, def])


## The machines are drawn when somebody comes in for the first time.
func _show_machines() -> void:
	for one: Array in _machines:
		var host: Node3D = one[0]
		var def: Dictionary = one[1]
		var look := Node3D.new()
		look.name = "Look"
		look.position.y = def.size.y * 0.5
		host.add_child(look)
		var Models = load("res://game/furniture_models.gd")
		Models.show_piece(look, def)
		Models.add_light(look, def)


func _box(center: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = center
	_solid.add_child(shape)


func set_finish(walls: int, ground: int) -> void:
	trim = walls
	deck = ground
	if _art != null:
		var Models = load("res://game/furniture_models.gd")
		Models.paint(_walls, trim)
		Models.paint(_floor, deck)


func set_art_visible(shown: bool) -> void:
	if shown and _art == null:
		_art = Node3D.new()
		_art.name = "Art"
		add_child(_art)
		_walls = Node3D.new()
		_art.add_child(_walls)
		_floor = Node3D.new()
		_art.add_child(_floor)
		_build_art()
		_show_machines()
		set_finish(trim, deck)
	if _art != null:
		_art.visible = shown


func _build_art() -> void:
	var spec := Catalog.spec(type)
	var look: Dictionary = LOOKS[str(spec.kind)]
	var make := KitRoom.new(_walls)
	var cells: Vector2i = spec.inner
	var deep := cells.y * Catalog.CELL
	var wide := cells.x * Catalog.CELL
	if str(spec.kind) == "home":
		HomeRoom.build(_walls, _floor, type, cells, make, look.light)
		HomeRoom.way_out(_walls, type, "home")
		make.kit("Prop_Computer", Vector3(3.2, 0, -0.95), 180)
		return
	var side := []
	for i in cells.y:
		side.append(look.side[i % look.side.size()])
	var front := []
	var back := []
	for i in cells.x:
		front.append(null if i == cells.x / 2 else look.end)
		back.append(look.get("back", look.end))
	make.room(Vector2(-cells.x * 2.0, -deep), cells, look.floor, "Platform_DarkPlates", {"N": back, "S": front, "W": side, "E": side})
	# The floor has a finish of its own.
	var tiles := _walls.get_children().slice(0, cells.x * cells.y * 2)
	for i in range(0, tiles.size(), 2): # a floor plate, then the ceiling plate above it
		tiles[i].reparent(_floor)
	# A dark shell around the panels, or the sky shines through where they meet in the corners.
	var night := Color(0.03, 0.035, 0.04)
	for way: float in [-1.0, 1.0]:
		_block(Vector3(way * (wide * 0.5 + 1.6), 2.5, -deep * 0.5), Vector3(0.1, 8.0, deep + 3.3), night)
		_block(Vector3(0, 2.5, -deep * 0.5 + way * (deep * 0.5 + 1.6)), Vector3(wide + 3.3, 8.0, 0.1), night)
		_block(Vector3(0, 2.5 + way * 4.0, -deep * 0.5), Vector3(wide + 3.3, 0.1, deep + 3.3), night)
	HomeRoom.corners(_walls, wide, deep)
	HomeRoom.way_out(_walls, type, str(spec.kind))
	make.kit("Prop_Computer", Vector3(3.2, 0, -0.95), 180)
	for i in cells.y:
		for x: float in ([-5.0, 5.0] if cells.x > 3 else [0.0]):
			var at := Vector3(x, 4.95, -(i + 0.5) * Catalog.CELL)
			make.kit("Prop_Light_Wide", at)
			make.light(at - Vector3(0, 0.7, 0), look.light, 2.4, 11.0)
	match str(spec.kind):
		"shop":
			_counter(make)
		"hall":
			_board()


func _counter(make: KitRoom) -> void:
	var steel := Color(0.14, 0.17, 0.21)
	_block(Vector3(0, 0.5, -8.2), Vector3(6.0, 1.0, 0.8), steel)
	_block(Vector3(0, 1.05, -8.2), Vector3(6.3, 0.1, 1.0), Color(0.55, 0.6, 0.66))
	_block(Vector3(0, 0.75, -7.78), Vector3(5.6, 0.06, 0.04), Color(0.3, 0.9, 1.0), 2.5)
	make.prop("Prop_Screen", Vector3(1.9, 1.1, -8.3), 0.0)
	make.kit("Prop_ItemHolder", Vector3(-1.4, 1.1, -8.2))


func _board() -> void:
	_block(Vector3(-6.0, 2.2, -0.75), Vector3(2.8, 1.9, 0.12), Color(0.1, 0.12, 0.16))
	_block(Vector3(-6.0, 2.2, -0.83), Vector3(2.5, 1.6, 0.03), Color(0.35, 0.3, 0.75), 0.5)
	var words := Label3D.new()
	words.name = "Words"
	words.text = "NOTICE BOARD"
	words.pixel_size = 0.005
	words.font_size = 40
	words.rotation_degrees.y = 180
	words.position = Vector3(-6.0, 2.75, -0.86)
	_art.add_child(words)


func _block(at: Vector3, size: Vector3, color: Color, glow := 0.0) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.set_surface_override_material(0, Art.tint(color, glow))
	mesh.position = at
	_art.add_child(mesh)
