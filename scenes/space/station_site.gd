extends Node3D

## Meridian Station: an open hangar deck with four pads and a covered concourse.

const Galaxy = preload("res://game/galaxy.gd")
const Art = preload("res://game/art.gd")
const KitRoom = preload("res://scenes/space/kit_room.gd")
const Console = preload("res://scenes/space/ship_console.gd")
const DECK := Rect2(-64, -4, 128, 52)
const HALL := Vector2(-14, -20)
const HALL_CELLS := Vector2i(7, 4)

var site_id := ""
var _solid: StaticBody3D


func setup(id: String) -> void:
	site_id = id
	name = "Site_" + id
	position = Galaxy.SITES[id].at


static func pad_spot(pad: int) -> Vector3:
	return Vector3((pad - 1.5) * 30.0, 0, 26.0)


func height(_x: float, _z: float) -> float:
	return 0.0


func _box(center: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = center
	_solid.add_child(shape)


func _ready() -> void:
	_solid = StaticBody3D.new()
	_solid.name = "Solid"
	_solid.collision_layer = 1
	_solid.collision_mask = 0
	add_child(_solid)
	var mid := DECK.get_center()
	var hall := Vector2(HALL_CELLS) * 4.0
	_box(Vector3(mid.x, -0.5, mid.y), Vector3(DECK.size.x, 1, DECK.size.y))
	_box(Vector3(0, -0.5, HALL.y + hall.y * 0.5), Vector3(hall.x + 2, 1, hall.y + 2))
	for side in [-1.0, 1.0]:
		_box(Vector3(side * DECK.size.x * 0.5, 4, mid.y), Vector3(1, 10, DECK.size.y))
		_box(Vector3(side * (hall.x * 0.5 + 0.4), 2.5, HALL.y + hall.y * 0.5), Vector3(1, 5, hall.y))
		# The deck's back wall, either side of the hall, and the front of the hall around its doors.
		_box(Vector3(side * 39.0, 4, DECK.position.y), Vector3(50, 10, 1))
		_box(Vector3(side * 8.5, 2.5, DECK.position.y), Vector3(11, 5, 0.6))
	_box(Vector3(0, 4, DECK.end.y), Vector3(DECK.size.x, 10, 1))
	_box(Vector3(0, 2.5, HALL.y - 0.4), Vector3(hall.x, 5, 1))
	_box(Vector3(0, 5.5, HALL.y + hall.y * 0.5), Vector3(hall.x + 2, 1, hall.y + 2))
	add_child(Console.make("Shipyard", -1, "shipyard", "Shipyard", Vector3(1.4, 1.8, 1.2), Vector3(-10, 0.9, -17)))
	add_child(Console.make("Fuel", -1, "refuel", "Refuel and repair ship", Vector3(1.4, 1.8, 1.2), Vector3(10, 0.9, -17)))
	add_child(Console.make("Market", -1, "market", "Cargo market", Vector3(4.4, 1.6, 2.2), Vector3(0, 0.8, -15.5)))
	_box(Vector3(0, 0.5, -15.5), Vector3(4, 1, 2))
	preload("res://scenes/space/planet_site.gd").add_places(self, site_id)


func show_art() -> void:
	if not has_node("Art"):
		_build_art()


func _build_art() -> void:
	var art := Node3D.new()
	art.name = "Art"
	add_child(art)
	var make := KitRoom.new(art)
	var floors := ["Platform_Squares", "Platform_3Plates", "Platform_Squares", "Platform_DarkPlates"]
	for x in 32:
		for z in 13:
			make.kit(floors[(x * 7 + z * 3) % 4], Vector3(DECK.position.x + (x + 0.5) * 4.0, 0, DECK.position.y + (z + 0.5) * 4.0))
	for z in 13:
		var at := DECK.position.y + (z + 0.5) * 4.0
		for side in ["W", "E"]:
			var x := (DECK.position.x + 2.0) * (1.0 if side == "W" else -1.0)
			make.kit("WallPipe_Straight" if z % 3 else "WallBand_Straight", Vector3(x, 0, at), KitRoom.TURN[side])
			make.kit("TopCables_Straight", Vector3(x, 0, at), KitRoom.TURN[side])
	for x in 32:
		var at := DECK.position.x + (x + 0.5) * 4.0
		if absf(at) > 14.0:
			make.kit("WallWideBand_Straight", Vector3(at, 0, DECK.position.y + 2.0), KitRoom.TURN.N)
			make.kit("TopPlates_Straight", Vector3(at, 0, DECK.position.y + 2.0), KitRoom.TURN.N)
		make.kit("WallWindow_Straight", Vector3(at, 0, DECK.end.y - 2.0), KitRoom.TURN.S)
	var plain := ["WallAstra_Straight_Flat", "TopPlates_Straight"]
	var rib := ["WallAstra_Straight", "TopAstra_Straight"]
	var blue := ["WallWideBand_Straight_TallBand", "TopSimple_Straight"]
	var window := ["WallAstra_Straight_Flat_Window", "TopAstra_Straight"]
	make.room(HALL, HALL_CELLS, ["Platform_Simple2", "Platform_Metal2"], "Platform_DarkPlates", {
		"N": [blue, plain, window, window, window, plain, blue], "S": [plain, window, plain, null, plain, window, plain],
		"W": [rib, plain, rib, plain], "E": [plain, rib, plain, rib]})
	make.kit("Door_Frame_Square_Symmetric", Vector3(0, 0, -4))
	for x in [-10.0, 10.0]:
		make.kit("Prop_Computer", Vector3(x, 0, -17), 0)
		make.prop("Prop_Desk_L", Vector3(x + 2.2, 0, -17.4), 0)
	make.prop("Prop_Desk_Large", Vector3(0, 0, -15.5))
	make.prop("Prop_HologramMap2", Vector3(0, 1.05, -15.5)).scale = Vector3.ONE * 0.8
	for spot in [[-11.5, -8.0, "Prop_Crate_Tarp_Large"], [11.5, -8.0, "Prop_Crate_Large"], [-11.5, -10.5, "Prop_Crate"], [11.8, -10.6, "Prop_Crate_Tarp"], [-12.6, -12.6, "Prop_Shelves_WideTall"]]:
		make.prop(spot[2], Vector3(spot[0], 0, spot[1]), 90)
	for x in [-9.0, 0.0, 9.0]:
		for z in [-15.0, -8.0]:
			make.kit("Prop_Light_Wide", Vector3(x, 4.95, z))
			make.light(Vector3(x, 4.2, z), Color(0.82, 0.92, 1.0), 1.8, 9.0)
	for i in 8:
		make.light(Vector3(-56 + i * 16, 7, 6 + (i % 2) * 34), Color(0.7, 0.85, 1.0), 3.0, 20.0)
	for x in [-60.0, -30.0, 0.0, 30.0, 60.0]:
		make.kit("Column_Hollow", Vector3(x, 0, 46.5))
	for spot: Vector3 in [Vector3(-52, 0, 2), Vector3(-48, 0, 1), Vector3(22, 0, 1), Vector3(50, 0, 3), Vector3(56, 0, 40), Vector3(-57, 0, 42)]:
		make.prop(["Prop_Crate_Large", "Prop_Crate_Tarp_Large", "Prop_Crate"][int(absf(spot.x)) % 3], spot, spot.x * 7.0)
