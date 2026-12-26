extends Node3D

## The rooms of one home. The origin is the middle of the door sill, and the rooms run towards -Z.
## The server builds only the solid parts and the controls; clients add the art for the home they are in.

const Art = preload("res://game/art.gd")
const Homes = preload("res://net/homes.gd")
const Console = preload("res://scenes/space/ship_console.gd")
const KitRoom = preload("res://scenes/space/kit_room.gd")
const STORAGE := preload("res://scenes/interact/storage_container.tscn")

var index := 0
var size_id := 0
var finish := 0
var vault: Node3D
var _solid: StaticBody3D
var _art: Node3D


func setup(home_index: int, home_size: int) -> void:
	index = home_index
	size_id = home_size
	name = "Home_%d" % index


func _ready() -> void:
	var spec: Dictionary = Homes.SIZES[size_id]
	var wide := int(spec.cols) * Homes.CELL
	var deep := int(spec.rows) * Homes.CELL
	var top := Homes.HEIGHT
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
	for side in [-1.0, 1.0]:
		_box(Vector3(side * (wide * 0.5 + 0.45), top * 0.5, -deep * 0.5), Vector3(1, top, deep + 2))
	var slot := Homes.SLOT_BASE + index
	add_child(Console.make("Door", slot, "home_exit", "Go outside", Vector3(2.4, 3.0, 0.4), Vector3(0, 1.5, -0.5)))
	add_child(Console.make("Panel", slot, "home_panel", "Change your home", Vector3(0.9, 1.7, 0.7), Vector3(2.4, 0.85, -0.9)))
	vault = STORAGE.instantiate()
	vault.name = "Vault"
	vault.entity_id = "home_vault_%d" % index
	vault.prompt_text = "Open vault"
	vault.grid_width = 12
	vault.grid_height = 10
	if ResourceLoader.exists(Art.ESSENTIALS + "Prop_Chest.gltf"):
		vault.model_path = Art.ESSENTIALS + "Prop_Chest.gltf"
	vault.position = Vector3(-2.6, 0, -1.0)
	vault.rotation_degrees.y = 180
	add_child(vault)


## Asked by the vault: visitors may look around, but what is stored here belongs to the owner.
func can_use(character_id: String) -> bool:
	return str(Fleet.homes.homes.get(index, {}).get("owner", "")) == character_id


func _box(center: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = center
	_solid.add_child(shape)


func set_finish(value: int) -> void:
	finish = value
	if _art != null:
		load("res://game/furniture_models.gd").paint(_art, finish)


func set_art_visible(shown: bool) -> void:
	if shown and _art == null:
		_art = Node3D.new()
		_art.name = "Art"
		add_child(_art)
		_build_art()
		set_finish(finish)
	if _art != null:
		_art.visible = shown


func _build_art() -> void:
	var make := KitRoom.new(_art)
	var spec: Dictionary = Homes.SIZES[size_id]
	var cols := int(spec.cols)
	var rows := int(spec.rows)
	var deep := rows * Homes.CELL
	var plain := ["WallAstra_Straight_Flat", "TopPlates_Straight"]
	var window := ["WallAstra_Straight_Flat_Window", "TopAstra_Straight"]
	var band := ["WallWideBand_Straight", "TopSimple_Straight"]
	var side := []
	for i in rows:
		side.append(window if i % 2 == 0 else plain)
	var front := []
	var back := []
	for i in cols:
		front.append(null if i == cols / 2 else band)
		back.append(null)
	make.room(Vector2(-cols * 2.0, -deep), Vector2i(cols, rows), ["Platform_Simple2", "Platform_CenterPlate"], "Platform_DarkPlates",
		{"N": back, "S": front, "W": side, "E": side})
	make.kit("Door_Frame_Square_Blocked", Vector3(0, 0, -0.1))
	make.kit("Prop_Computer", Vector3(2.4, 0, -0.9), 180)
	# The far wall is one wide window with slim struts.
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.09, 0.11, 0.15)
	metal.metallic = 0.3
	metal.roughness = 0.5
	var bars := [[Vector3(cols * 4.0, 0.5, 0.4), Vector3(0, 0.25, 0)], [Vector3(cols * 4.0, 0.3, 0.4), Vector3(0, Homes.HEIGHT - 0.15, 0)]]
	for i in cols + 1:
		bars.append([Vector3(0.12 if i > 0 and i < cols else 0.3, Homes.HEIGHT, 0.25), Vector3((i - cols * 0.5) * 4.0, Homes.HEIGHT * 0.5, 0)])
	for bar: Array in bars:
		var strut := MeshInstance3D.new()
		strut.mesh = BoxMesh.new()
		strut.mesh.size = bar[0]
		strut.position = bar[1] + Vector3(0, 0, -deep + 0.15)
		strut.material_override = metal
		_art.add_child(strut)
	for i in rows:
		for x: float in ([-5.0, 5.0] if cols > 3 else [0.0]):
			var at := Vector3(x, 4.95, -(i + 0.5) * Homes.CELL)
			make.kit("Prop_Light_Wide", at)
			make.light(at - Vector3(0, 0.7, 0), Color(1.0, 0.93, 0.84), 2.6, 11.0)
