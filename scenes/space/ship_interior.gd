extends Node3D

## The inside of one starship: cockpit, build bay and rear section. The server builds only the solid
## parts and the controls; clients add the art.

const Art = preload("res://game/art.gd")
const Layout = preload("res://game/ship_layout.gd")
const Console = preload("res://scenes/space/ship_console.gd")
const KitRoom = preload("res://scenes/space/kit_room.gd")
const STORAGE := preload("res://scenes/interact/storage_container.tscn")
const CrewMember = preload("res://scenes/space/crew_member.gd")
const CELL := Layout.CELL

var slot := 0
var hull_id := ""
var spec := {}
var hold: Node3D
var _solid: StaticBody3D
var _art: Node3D
var _make: KitRoom
var finish := 0
var decks := 0


func setup(ship_slot: int, hull: String, hull_spec: Dictionary) -> void:
	slot = ship_slot
	hull_id = hull
	spec = hull_spec
	name = "Ship_%d" % slot


func _ready() -> void:
	_solid = StaticBody3D.new()
	_solid.name = "Solid"
	_solid.collision_layer = 1
	_solid.collision_mask = 0
	add_child(_solid)
	_build_solid()
	_build_controls()
	if DisplayServer.get_name() != "headless":
		_art = Node3D.new()
		_art.name = "Art"
		add_child(_art)
		_make = KitRoom.new(_art)
		_make.closed_ends = true


## Metal looks black without something to reflect, so each room gets a probe with a soft grey surround.
func _add_probe(from: float, to: float, wide: float) -> void:
	var probe := ReflectionProbe.new()
	probe.interior = true
	probe.box_projection = true
	probe.size = Vector3(wide, Layout.HEIGHT + 1.0, to - from)
	probe.position = Vector3(0, Layout.HEIGHT * 0.5, (from + to) * 0.5)
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.62, 0.7, 0.8)
	probe.ambient_color_energy = 0.55
	probe.intensity = 1.0
	_art.add_child(probe)


## Both the server and the clients put the same people in the same places.
func set_crew(ids: Array[String]) -> void:
	for child in get_children():
		if child is CrewMember and not str(child.name).trim_prefix("Crew_") in ids:
			remove_child(child)
			child.queue_free()
	for id in ids:
		if has_node("Crew_" + id):
			continue
		var post: Dictionary = CrewMember.Crew.ROLES[CrewMember.Crew.PEOPLE[id].role]
		var node: Node3D = CrewMember.make(id)
		node.position = post.at + Vector3(0, 0.02, Layout.bay_back(spec) if post.has("rear") else 0.0)
		node.rotation_degrees.y = post.yaw
		add_child(node)


func set_finish(index: int) -> void:
	finish = index
	if _art != null and _art.get_child_count() > 0:
		load("res://game/furniture_models.gd").paint(_art, finish)


func set_art_visible(shown: bool) -> void:
	if _art != null:
		if shown and _art.get_child_count() == 0:
			_build_art()
			if decks > 0:
				_build_deck_art()
			set_finish(finish)
			var half := Layout.half_width(spec) * 2.0
			_add_probe(Layout.COCKPIT_FRONT, Layout.BAY_FRONT, 12.0)
			_add_probe(Layout.BAY_FRONT, Layout.bay_back(spec), half)
			_add_probe(Layout.bay_back(spec), Layout.rear_back(spec), half)
		_art.visible = shown


## The decks bought for this ship. The rest of the ship, and what lies in its hold, stays as it is.
func set_decks(level: int) -> void:
	if level == decks:
		return
	decks = level
	spec = spec.merged({"decks": level}, true)
	for old in ["Decks", "Art/Decks"]:
		var node := get_node_or_null(old)
		if node != null:
			node.get_parent().remove_child(node)
			node.queue_free()
	var holder := Node3D.new()
	holder.name = "Decks"
	add_child(holder)
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = 1
	body.collision_mask = 0
	holder.add_child(body)
	var main := _solid
	_solid = body
	var stops := Layout.decks(spec)
	for deck in stops:
		var y := float(deck.y)
		var at := (Layout.lift_point(spec) if y == 0.0 else Layout.DECK_LIFT) + Vector3(0, y + 1.0, 0)
		holder.add_child(Console.make("Lift_%d" % stops.find(deck), slot, "lift", "Take the lift to the %s" % Layout.lift_stop(spec, y).name, Vector3(1.5, 2.2, 1.5), at))
		if y == 0.0:
			continue
		var half := float(deck.half)
		var long := float(deck.back) - float(deck.front)
		var middle := (float(deck.back) + float(deck.front)) * 0.5
		_box(Vector3(0, y - 0.5, middle), Vector3(half * 2 + 4, 1, long + 4))
		_box(Vector3(0, y + Layout.HEIGHT + 0.5, middle), Vector3(half * 2 + 4, 1, long + 4))
		for side in [-1.0, 1.0]:
			_box(Vector3(side * (half + 0.45), y + Layout.HEIGHT * 0.5, middle), Vector3(1.0, Layout.HEIGHT, long))
			_box(Vector3(0, y + Layout.HEIGHT * 0.5, middle + side * (long * 0.5 + 0.45)), Vector3(half * 2 + 2, Layout.HEIGHT, 1.0))
	_solid = main
	if _art != null and _art.get_child_count() > 0:
		_build_deck_art()
		set_finish(finish)


func _build_deck_art() -> void:
	var holder := Node3D.new()
	holder.name = "Decks"
	_art.add_child(holder)
	for deck in Layout.decks(spec):
		if float(deck.y) == 0.0:
			continue
		var level := Node3D.new()
		level.position.y = float(deck.y)
		holder.add_child(level)
		var make := KitRoom.new(level)
		var rows := int((float(deck.back) - float(deck.front)) / CELL)
		var glass := float(deck.y) > 0.0
		var window := ["WallAstra_Straight_Flat_Window", "TopAstra_Straight"]
		var plain := ["WallAstra_Straight_Flat", "TopPlates_Straight"]
		var dark := ["WallPipe_Straight", "TopCables_Straight"]
		var sides := []
		for i in rows:
			sides.append(window if glass or i % 3 == 1 else (dark if i % 3 == 0 else plain))
		var end := [window, window, window] if glass else [plain, dark, plain]
		make.room(Vector2(-float(deck.half), float(deck.front)), Vector2i(3, rows), ["Platform_Metal2", "Platform_3Plates"] if glass else ["Platform_DarkPlates", "Platform_3Plates"], "Platform_DarkPlates",
			{"N": end, "S": end, "W": sides, "E": sides})
		make.kit("Prop_Teleporter", Layout.DECK_LIFT).scale = Vector3.ONE * 0.62
		make.light(Layout.DECK_LIFT + Vector3(0, 1.0, 0), Color(0.3, 0.8, 1.0), 1.4, 4.5)
		for i in rows:
			if i % 2 == 0:
				var z := float(deck.front) + (i + 0.5) * CELL
				make.kit("Prop_Light_Wide", Vector3(0, 4.95, z), 0)
				make.light(Vector3(0, 4.2, z), Color(0.78, 0.9, 1.0) if glass else Color(1.0, 0.88, 0.72), 2.0, 10.0)


func _box(center: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = center
	_solid.add_child(shape)


func _build_solid() -> void:
	var back := Layout.rear_back(spec)
	var bay_back := Layout.bay_back(spec)
	var wide := Layout.half_width(spec)
	var length := back - Layout.COCKPIT_FRONT
	var middle := (back + Layout.COCKPIT_FRONT) * 0.5
	var top := Layout.HEIGHT
	_box(Vector3(0, -0.5, middle), Vector3(wide * 2 + 4, 1, length + 4))
	_box(Vector3(0, top + 0.5, middle), Vector3(wide * 2 + 4, 1, length + 4))
	_box(Vector3(0, top * 0.5, Layout.COCKPIT_FRONT - 0.4), Vector3(16, top, 1.0))
	# As thick as the airlock door in front of it, or the camera ends up inside the door.
	_box(Vector3(0, top * 0.5, back + 0.15), Vector3(16, top, 1.5))
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 6.45, top * 0.5, (Layout.COCKPIT_FRONT + Layout.BAY_FRONT) * 0.5), Vector3(1.0, top, 8.0))
		_box(Vector3(side * (wide + 0.45), top * 0.5, (Layout.BAY_FRONT + bay_back) * 0.5), Vector3(1.0, top, bay_back - Layout.BAY_FRONT))
		_box(Vector3(side * 6.45, top * 0.5, (bay_back + back) * 0.5), Vector3(1.0, top, back - bay_back))
	for z in [Layout.BAY_FRONT, bay_back]:
		for side in [-1.0, 1.0]:
			_box(Vector3(side * (wide + 1.0) * 0.5 + side * 0.72, top * 0.5, z), Vector3(wide - 0.45, top, 0.5))
		_box(Vector3(0, top - 0.75, z), Vector3(4, 1.5, 0.5))


func _build_controls() -> void:
	var back := Layout.rear_back(spec)
	var bay_back := Layout.bay_back(spec)
	add_child(Console.make("PilotSeat", slot, "pilot", "Take the helm", Vector3(1.2, 1.7, 1.2), Layout.SEAT + Vector3(0, 0.85, 0)))
	add_child(Console.make("StarMap", slot, "map", "Open star map", Vector3(3.6, 1.6, 1.8), Vector3(-3.6, 0.8, -10.4)))
	_box(Vector3(-3.6, 0.5, -10.4), Vector3(3.4, 1.0, 1.7))
	add_child(Console.make("Airlock", slot, "airlock", "Leave the ship", Vector3(2.4, 3.0, 0.4), Vector3(0, 1.5, back - 0.5)))
	add_child(Console.make("HatchLock", slot, "lock", "Lock or unlock the hatch", Vector3(0.8, 1.7, 0.7), Vector3(2.6, 0.85, back - 1.0)))
	add_child(Console.make("Repair", slot, "repair", "Patch the hull (2 scrap metal)", Vector3(0.9, 1.7, 0.8), Vector3(5.1, 0.85, bay_back + 1.8)))
	hold = STORAGE.instantiate()
	hold.name = "CargoHold"
	hold.entity_id = "ship_cargo_%d" % slot
	hold.prompt_text = "Open cargo hold"
	hold.grid_width = 12
	hold.grid_height = 10
	hold.model_path = Art.ESSENTIALS + "Prop_Chest.gltf" if ResourceLoader.exists(Art.ESSENTIALS + "Prop_Chest.gltf") else hold.model_path
	hold.position = Vector3(5.0, 0, back - 3.4)
	hold.rotation_degrees.y = -90
	add_child(hold)


# --- art ---------------------------------------------------------------------------------------

static func _plain(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.3
	material.roughness = 0.5
	return material


func _build_art() -> void:
	var cool := Color(0.78, 0.9, 1.0)
	var bay_back := Layout.bay_back(spec)
	var back := Layout.rear_back(spec)
	var cols := int(spec.get("bay_cols", 3))
	var rows := int(spec.get("bay_rows", 3))
	var plain := ["WallAstra_Straight_Flat", "TopPlates_Straight"]
	var ribbed := ["WallAstra_Straight", "TopCables_Straight"]
	var window := ["WallAstra_Straight_Flat_Window", "TopAstra_Straight"]
	var dark := ["WallPipe_Straight", "TopCables_Straight"]
	var blue := ["WallAstra_Straight", "TopPlates_Straight"]
	# Cockpit: one open pane across the whole front with slim struts, so the pilot sees out.
	var metal := _plain(Color(0.09, 0.11, 0.15))
	for bar: Array in [
		[Vector3(12, 0.62, 0.5), Vector3(0, 0.31, 0)], [Vector3(12, 0.3, 0.4), Vector3(0, Layout.HEIGHT - 0.15, 0)],
		[Vector3(0.25, Layout.HEIGHT, 0.4), Vector3(-5.9, Layout.HEIGHT * 0.5, 0)], [Vector3(0.25, Layout.HEIGHT, 0.4), Vector3(5.9, Layout.HEIGHT * 0.5, 0)],
		[Vector3(0.07, Layout.HEIGHT, 0.16), Vector3(-3.4, Layout.HEIGHT * 0.5, 0)], [Vector3(0.07, Layout.HEIGHT, 0.16), Vector3(3.4, Layout.HEIGHT * 0.5, 0)],
	]:
		var strut := MeshInstance3D.new()
		strut.mesh = BoxMesh.new()
		strut.mesh.size = bar[0]
		strut.position = bar[1] + Vector3(0, 0, Layout.COCKPIT_FRONT + 0.25)
		strut.material_override = metal
		_art.add_child(strut)
	_make.room(Vector2(-6, Layout.COCKPIT_FRONT), Vector2i(3, 2), ["Platform_Metal2", "Platform_CenterPlate"], "Platform_DarkPlates",
		{"N": [null, null, null], "W": [window, blue], "E": [window, blue], "S": [plain, null, plain]}) # a leaning wall would come out in the bay behind it
	# Build bay, kept clear so there is room for a base.
	var west := []
	var east := []
	for i in rows:
		west.append(window if i % 3 == 1 else (ribbed if i % 3 == 0 else plain))
		east.append(window if i % 3 == 1 else (plain if i % 3 == 0 else ribbed))
	var ends := []
	for i in cols:
		ends.append(null if i == cols / 2 else plain)
	_make.room(Vector2(-cols * 2.0, Layout.BAY_FRONT), Vector2i(cols, rows), ["Platform_3Plates", "Platform_Metal2"], "Platform_DarkPlates",
		{"N": ends, "S": ends, "W": west, "E": east})
	# Rear: airlock, cargo and machinery.
	_make.room(Vector2(-6, bay_back), Vector2i(3, 2), ["Platform_DarkPlates", "Platform_3Plates"], "Platform_Metal2",
		{"N": [plain, null, plain], "W": [ribbed, plain], "E": [dark, dark], "S": [dark, null, dark]})
	for z in [Layout.BAY_FRONT, bay_back]:
		_make.kit("Door_Frame_Square_Symmetric", Vector3(0, 0, z))
	_make.kit("Door_Frame_Square_Blocked", Vector3(0, 0, back - 0.1))
	_make.kit("Decal_Authorized", Vector3(0, 2.6, back - 0.42), 180, Vector3(90, 0, 0))
	# Helm.
	var seat := Node3D.new()
	seat.set_script(load("res://scenes/space/pilot_seat.gd"))
	seat.position = Layout.SEAT + Vector3(0, 0, 0.12)
	seat.scale = Vector3.ONE * 1.1
	_art.add_child(seat)
	var helm := Node3D.new()
	helm.set_script(load("res://scenes/space/helm.gd"))
	helm.slot = slot
	helm.position = Layout.SEAT + Vector3(0, 1.75, -0.35)
	_art.add_child(helm)
	for x in [-3.1, 3.1]:
		_make.kit("Prop_Computer", Layout.SEAT + Vector3(x, 0, -1.6), -signf(x) * 40.0)
	var desk := _make.prop("Prop_Desk_Large", Vector3(-3.6, 0, -10.4))
	load("res://scenes/space/map_table.gd").darken(desk)
	var map := Node3D.new()
	map.set_script(load("res://scenes/space/map_table.gd"))
	map.slot = slot
	map.position = Vector3(-3.6, 1.004, -10.4)
	_art.add_child(map)
	_make.light(Vector3(-3.6, 1.7, -10.4), Color(0.2, 0.75, 1.0), 0.6, 4.0).light_specular = 0.0 # or it lies on the glass as a blob
	_make.prop("Prop_Shelves_WideShort", Vector3(5.4, 0, -10.4), -90)
	_make.prop("Prop_Locker", Vector3(5.5, 0, -12.6), -90)
	# Rear fittings.
	_make.kit("Prop_Pod_Short", Vector3(-4.7, 0, bay_back + 2.0), 90)
	_make.light(Vector3(-4.4, 1.9, bay_back + 2.0), Color(0.25, 1.0, 0.75), 1.0, 4.5)
	_make.kit("Prop_Computer", Vector3(5.1, 0, bay_back + 1.8), -90)
	_make.kit("Prop_Computer", Vector3(2.6, 0, back - 1.0), 180)
	_make.kit("Prop_Teleporter", Vector3(-4.0, 0, back - 2.4)).scale = Vector3.ONE * 0.62
	_make.light(Vector3(-4.0, 1.0, back - 2.4), Color(0.3, 0.8, 1.0), 1.4, 4.5)
	_make.kit("Prop_Barrel_Large", Vector3(5.3, 0, back - 1.0))
	for z in [bay_back + 1.6, back - 2.0]:
		_make.kit("Prop_Pipe_Thick_Straight", Vector3(5.5, 4.4, z))
	# Lights.
	for spot: Vector3 in [Vector3(-3, 4.95, -10), Vector3(3, 4.95, -10), Vector3(0, 4.95, bay_back + 4)]:
		_make.kit("Prop_Light_Wide", spot, 0)
		_make.light(spot - Vector3(0, 0.7, 0), cool, 1.4, 8.0)
	for i in rows:
		if i % 2 == 0:
			var z := Layout.BAY_FRONT + (i + 0.5) * CELL
			for x: float in ([-4.0, 4.0] if cols > 3 else [0.0]):
				_make.kit("Prop_Light_Wide", Vector3(x, 4.95, z), 0)
				_make.light(Vector3(x, 4.2, z), cool, 2.0, 10.0)
