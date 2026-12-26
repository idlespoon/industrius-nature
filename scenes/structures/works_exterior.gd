extends "res://scenes/structures/structure_exterior.gd"

## The outside of a machine that works by itself: generator, well, mine or factory. It has no rooms.
## A label says what it is doing to whoever walks up, and its moving part turns while it runs.

const PROPS := "res://art/props/factory/" # Kenney factory kit, CC0
const Extractors = preload("res://scenes/structures/extractor_art.gd") # the pump jack, gas extractor and refinery
const TINT := {"pumpjack": Color(0.8, 0.5, 1.0), "gas_tap": Color(0.6, 1.0, 0.6), "refinery": Color(1.0, 0.6, 0.35), "generator": Color(1.0, 0.72, 0.25), "well": Color(0.35, 0.75, 1.0), "mine": Color(1.0, 0.5, 0.25), "factory": Color(0.5, 1.0, 0.7)}

var running := false
var _time := 0.0 # of the extractors: stands still when they do
var _speed := 0.0
var _label: Label3D


func setup(structure_index: int, structure_type: String, slot: int, ground: float, stairs := 0.0) -> void:
	index = structure_index
	type = structure_type
	name = "Out_%d" % index
	steps = stairs
	var half := Catalog.half(type)
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	_solid(body, Vector3(0, -DEPTH * 0.5, 0), Vector3(half.x * 2.0, DEPTH, half.y * 2.0))
	var core: Vector3 = Catalog.spec(type).core
	_solid(body, Vector3(0, core.y * 0.5, -0.4), core)
	if steps > 0.0:
		_add_stairs(body)
	add_child(Console.make("Door", slot, "works_panel", "Look at the %s" % str(Catalog.spec(type).name).to_lower(), Vector3(2.2, 2.6, 0.8), Vector3(0, clampf(ground, -1.6, 0.0) + 1.4, half.y - 0.5)))
	get_node("Door").max_range = 4.0
	set_process(DisplayServer.get_name() != "headless")


## The sign says what it does, so the name is only in the prompt.
func dress(paint: int, _title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _art == null:
		_art = make_art(self, type)
		show_stairs(self, type, steps)
		_label = Label3D.new()
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.pixel_size = 0.006
		_label.font_size = 40
		_label.outline_size = 10
		_label.modulate = TINT[type].lightened(0.4)
		_label.position = Vector3(0, 3.3, Catalog.half(type).y - 0.4)
		_label.visibility_range_end = 26.0
		add_child(_label)
		show_sign(Fleet.structures.works.seen.get(index, ["", 0]))
	if finish != paint:
		finish = paint
		load("res://game/furniture_models.gd").paint(_art, finish)


## now: why it stands still, or "", and how much is in it.
func show_sign(now: Array) -> void:
	running = str(now[0]).is_empty() or str(now[0]) == "Low power"
	if _label == null:
		return
	var held := "%d minutes of fuel" % int(now[1]) if type == "generator" else "%d ready" % int(now[1])
	_label.text = "%s\n%s\n%s" % [Catalog.spec(type).name, str(now[0]) if not str(now[0]).is_empty() else "Running", held]


func _process(delta: float) -> void:
	if _art != null and type in Extractors.TYPES and is_visible_in_tree():
		var was := _speed
		_speed = move_toward(_speed, 1.0 if running else 0.0, delta * 0.6)
		_time += delta * _speed
		if _speed > 0.0 or was > 0.0:
			Extractors.pose(_art, type, _time, _speed)
		return
	if _art == null or not running or not is_visible_in_tree():
		return
	var part := _art.get_node_or_null("Moves") as Node3D
	if part == null:
		return
	if type == "well":
		part.rotation.x = sin(Time.get_ticks_msec() * 0.0016) * 0.22
	else:
		part.rotate_y(delta * {"generator": 2.6, "mine": 4.0, "factory": 1.2}[type])


## The look alone, also used by the preview in build mode.
static func make_art(parent: Node3D, what: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Art"
	parent.add_child(root)
	var half := Catalog.half(what)
	var glow: Color = TINT[what]
	var plate := STEEL.lightened(0.1)
	_block(root, Vector3(0, -DEPTH * 0.5, 0), Vector3(half.x * 2.0, DEPTH - 0.02, half.y * 2.0), STEEL)
	_block(root, Vector3(0, 0.05, 0), Vector3(half.x * 2.0 - 0.6, 0.1, half.y * 2.0 - 0.6), plate)
	# The stand with the controls, at the front of every machine.
	_block(root, Vector3(0, 0.6, half.y - 0.6), Vector3(1.0, 1.1, 0.4), plate)
	_lamp(root, Vector3(0, 1.0, half.y - 0.38), Vector3(0.7, 0.35, 0.04), glow, 1.6)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_block(root, Vector3(x * (half.x - 0.35), 0.5, z * (half.y - 0.35)), Vector3(0.16, 1.0, 0.16), plate)
			_lamp(root, Vector3(x * (half.x - 0.35), 1.05, z * (half.y - 0.35)), Vector3(0.2, 0.1, 0.2), glow)
	var moves := Node3D.new()
	moves.name = "Moves"
	root.add_child(moves)
	match what:
		"pumpjack", "gas_tap", "refinery":
			Extractors.make(root, what, glow)
		"generator":
			_drum(root, Vector3(0, 1.1, -0.4), 1.25, 2.0, Color(0.3, 0.32, 0.36))
			_lamp(root, Vector3(0, 1.1, -0.4), Vector3(2.56, 0.14, 0.5), glow)
			_lamp(root, Vector3(0, 1.1, -0.4), Vector3(0.5, 0.14, 2.56), glow)
			moves.position = Vector3(0, 2.35, -0.4)
			for i in 4:
				var arm := _block(moves, Vector3.ZERO, Vector3(2.0, 0.08, 0.3), Color(0.62, 0.65, 0.7))
				arm.rotation = Vector3(0.35, i * PI * 0.5, 0)
			_model(root, PROPS + "machine-fortified.glb", 2.2, Vector3(1.9, 0.1, 0.9))
			_drum(root, Vector3(-1.9, 1.5, -1.6), 0.28, 3.0, Color(0.32, 0.3, 0.3))
		"well":
			_drum(root, Vector3(1.4, 1.3, -1.2), 1.0, 2.6, Color(0.42, 0.55, 0.62))
			_lamp(root, Vector3(1.4, 1.5, -0.18), Vector3(0.12, 1.6, 0.05), glow)
			for x: float in [-1.0, 1.0]:
				var leg := _block(root, Vector3(-0.9 + x * 0.55, 1.4, -0.6), Vector3(0.18, 2.9, 0.18), plate)
				leg.rotation.z = x * 0.2
			moves.position = Vector3(-0.9, 2.85, -0.6)
			_block(moves, Vector3(0, 0, 0.1), Vector3(0.3, 0.32, 3.2), Color(0.7, 0.55, 0.2))
			_block(moves, Vector3(0, -0.25, 1.65), Vector3(0.45, 0.9, 0.35), Color(0.7, 0.55, 0.2))
			_drum(root, Vector3(-0.9, 0.5, 1.0), 0.3, 1.0, Color(0.3, 0.32, 0.36))
		"mine":
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					var leg := _block(root, Vector3(x * 1.25, 2.6, -0.4 + z * 1.25), Vector3(0.24, 5.4, 0.24), Color(0.7, 0.55, 0.2))
					leg.rotation = Vector3(-z * 0.16, 0, x * 0.16)
			_block(root, Vector3(0, 5.0, -0.4), Vector3(2.0, 0.8, 2.0), plate)
			_lamp(root, Vector3(0, 5.5, -0.4), Vector3(0.6, 0.25, 0.6), glow)
			moves.position = Vector3(0, 2.4, -0.4)
			_drum(moves, Vector3.ZERO, 0.32, 4.6, Color(0.55, 0.57, 0.6))
			for i in 7:
				var fin := _block(moves, Vector3(0, i * 0.6 - 1.9, 0), Vector3(1.3, 0.08, 0.35), Color(0.62, 0.65, 0.7))
				fin.rotation = Vector3(0.3, i * 0.9, 0)
			_model(root, Art.ESSENTIALS + "Prop_Crate_Large.gltf", 1.9, Vector3(-half.x + 1.5, 0.1, half.y - 1.8))
			_model(root, PROPS + "hopper-square.glb", 2.0, Vector3(half.x - 1.5, 0.1, half.y - 1.9))
			var chute := _block(root, Vector3(-1.9, 1.5, 0.9), Vector3(0.7, 0.12, 3.4), plate)
			chute.rotation = Vector3(0.45, 0.6, 0)
		"factory":
			_block(root, Vector3(0, 1.9, -0.6), Vector3(half.x * 2.0 - 2.4, 3.8, half.y * 2.0 - 3.4), Color(0.34, 0.37, 0.41))
			_block(root, Vector3(0, 3.95, -0.6), Vector3(half.x * 2.0 - 1.9, 0.3, half.y * 2.0 - 2.9), STEEL)
			var front := half.y - 2.3
			_lamp(root, Vector3(0, 3.3, front + 0.03), Vector3(half.x * 2.0 - 3.0, 0.1, 0.06), glow)
			for i in 3:
				_block(root, Vector3((i - 1) * 3.2, 1.5, front + 0.03), Vector3(2.2, 2.4, 0.08), Color(0.12, 0.14, 0.17))
				_lamp(root, Vector3((i - 1) * 3.2, 2.45, front + 0.09), Vector3(1.8, 0.08, 0.04), glow)
			_model(root, PROPS + "machine-window.glb", 2.3, Vector3(-half.x + 1.7, 0.1, half.y - 1.5))
			for x: float in [-1.0, 1.0]:
				_drum(root, Vector3(x * 2.6, 5.4, -1.8), 0.5, 3.2, Color(0.32, 0.3, 0.3))
				_lamp(root, Vector3(x * 2.6, 6.6, -1.8), Vector3(1.06, 0.14, 1.06), glow)
			moves.position = Vector3(0, 4.35, -0.6)
			for i in 3:
				_block(moves, Vector3.ZERO, Vector3(2.2, 0.1, 0.34), Color(0.62, 0.65, 0.7)).rotation = Vector3(0.3, i * PI / 3.0, 0)
			_model(root, Art.ESSENTIALS + "Prop_Crate_Tarp_Large.gltf", 2.2, Vector3(half.x - 1.8, 0.1, half.y - 1.3))
	return root


static func _drum(root: Node3D, at: Vector3, radius: float, tall: float, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = CylinderMesh.new()
	mesh.mesh.top_radius = radius
	mesh.mesh.bottom_radius = radius
	mesh.mesh.height = tall
	mesh.set_surface_override_material(0, _paint(color))
	mesh.position = at
	root.add_child(mesh)
