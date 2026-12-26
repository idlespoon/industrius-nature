extends Node3D

## The outside of a parked ship, with the hatch that leads into its interior.

const Art = preload("res://game/art.gd")
const Console = preload("res://scenes/space/ship_console.gd")
const LENGTHS := {"wayfarer": 13.0, "drover": 14.5, "corsair": 14.5, "leviathan": 19.0}

var slot := 0
var hull_id := ""
var _label: Label3D
var _model: Node3D
var _gear: Array[Node3D] = []
var _folded := false


func setup(ship_slot: int, hull: String) -> void:
	slot = ship_slot
	hull_id = hull
	name = "Hull_%d" % slot


func _ready() -> void:
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(5.0, 3.0, 9.0)
	shape.position = Vector3(0, 2.6, -2.0)
	body.add_child(shape)
	add_child(body)
	add_child(Console.make("Hatch", slot, "hatch", "Board ship", Vector3(3.0, 2.6, 0.8), Vector3(0, 1.3, 3.0)))
	if DisplayServer.get_name() == "headless":
		return
	_model = model(self, hull_id, float(LENGTHS.get(hull_id, 13.0)), Vector3(0, 1.0, -2.0))
	# Landing gear and boarding ramp.
	for x in [-1.8, 1.8]:
		for z in [-4.5, 0.6]:
			_gear.append(Art.place(self, Art.KIT + "Column_SmallSupport.gltf", Art.at(Vector3(x, 0, z))))
	var ramp := MeshInstance3D.new()
	ramp.mesh = BoxMesh.new()
	ramp.mesh.size = Vector3(2.2, 0.12, 2.9)
	ramp.position = Vector3(0, 0.55, 3.7)
	ramp.rotation.x = 0.42
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.32, 0.35, 0.4)
	metal.metallic = 0.4
	metal.roughness = 0.5
	ramp.material_override = metal
	add_child(ramp)
	_gear.append(ramp)
	for x in [-1.05, 1.05]:
		var strip := MeshInstance3D.new()
		strip.mesh = BoxMesh.new()
		strip.mesh.size = Vector3(0.06, 0.05, 2.8)
		strip.position = Vector3(x, 0.08, 0)
		strip.material_override = Art.tint(Color(0.5, 0.85, 1.0), 2.0)
		ramp.add_child(strip)
	var light := SpotLight3D.new()
	light.position = Vector3(0, 3.2, 3.2)
	light.rotation_degrees.x = -80
	light.light_color = Color(0.6, 0.85, 1.0)
	light.light_energy = 3.0
	light.spot_range = 7.0
	light.spot_angle = 50.0
	add_child(light)
	_gear.append(light)
	_label = Label3D.new()
	_label.position = Vector3(0, 3.6, 3.4)
	_label.pixel_size = 0.006
	_label.font_size = 64
	_label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_label.modulate = Color(0.65, 0.92, 1.0)
	add_child(_label)


## In the air the ramp and the landing gear are drawn in, and the name is gone.
func fold(up: bool) -> void:
	if up == _folded:
		return
	_folded = up
	for part in _gear:
		if part != null:
			part.visible = not up
	if _label != null:
		_label.visible = not up


## Only a ship that stands still can be walked into or boarded.
func set_solid(on: bool) -> void:
	for body: CollisionObject3D in find_children("*", "CollisionObject3D", true, false):
		if not body.has_meta("layer"):
			body.set_meta("layer", body.collision_layer)
		body.collision_layer = int(body.get_meta("layer")) if on else 0


func set_finish(index: int) -> void:
	if _model != null:
		load("res://game/furniture_models.gd").paint(_model, index)


func set_title(text: String) -> void:
	if _label != null:
		_label.text = text


## Ship models are drawn nose first along -Z, like the ships they stand for.
static func model(parent: Node3D, hull: String, longest: float, at := Vector3.ZERO) -> Node3D:
	var file := str(load("res://game/galaxy.gd").HULLS.get(hull, {}).get("model", hull))
	return Art.place_sized(parent, Art.SHIPS + file + ".gltf", longest, at, 180.0)
