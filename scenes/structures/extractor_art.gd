extends RefCounted

## The looks of the pump jack, the gas extractor and the refinery, and how they move. The rest of a machine (base,
## controls, sign) is in works_exterior.gd, which calls make() once and pose() every frame.

const Art = preload("res://game/art.gd")
const Catalog = preload("res://game/structure_catalog.gd")
const TYPES := ["pumpjack", "gas_tap", "refinery"]
const FRAME := Color(0.72, 0.5, 0.16) # working yellow, like the older machines
const IRON := Color(0.42, 0.44, 0.47)
const DARK := Color(0.2, 0.21, 0.23)
const PALE := Color(0.62, 0.63, 0.6)
const RUST := Color(0.46, 0.27, 0.18)
const FLAME := Color(1.0, 0.55, 0.16)
# The beam engine, much larger than the one on a well.
const PIVOT := Vector3(-0.55, 3.75, -0.35)
const CRANK := Vector3(-0.55, 1.25, -2.05)
const THROW := 0.55
const TAIL := 1.75 # from the pivot back to the connecting rods
const HEAD := 2.05 # and forward to the horse head

static var _looks := {}


static func make(root: Node3D, type: String, glow: Color) -> void:
	match type:
		"pumpjack":
			_pumpjack(root, glow)
		"gas_tap":
			_gas_tap(root, glow)
		"refinery":
			_refinery(root, glow)


## time is the machine's own, which stands still when it does. speed is 0 to 1.
static func pose(root: Node3D, type: String, time: float, speed: float) -> void:
	match type:
		"pumpjack":
			_pump(root, time * 1.1)
		"gas_tap":
			(root.get_node("Wheel") as Node3D).rotation.y = time * 1.4
	var flame := root.get_node_or_null("Flame") as Node3D
	if flame != null:
		flame.visible = speed > 0.02
		var flicker := 1.0 + 0.14 * sin(time * 17.0) + 0.1 * sin(time * 9.1 + 1.0)
		flame.scale = Vector3(speed * (2.0 - flicker), speed * flicker, speed * (2.0 - flicker)).max(Vector3.ONE * 0.01)
		flame.rotation = Vector3(0.12 * sin(time * 2.3), 0, 0.16 + 0.1 * sin(time * 3.1))
		(root.get_node("FlameLight") as OmniLight3D).light_energy = speed * flicker * 1.6


## Crank, connecting rods and beam belong together: the beam follows the crank pin.
static func _pump(root: Node3D, angle: float) -> void:
	(root.get_node("Crank") as Node3D).rotation.x = angle
	var pin := CRANK + Vector3(0, cos(angle), sin(angle)) * THROW
	var tilt := asin(clampf((pin.y - CRANK.y) / TAIL, -0.6, 0.6))
	(root.get_node("Beam") as Node3D).rotation.x = tilt
	var tail := PIVOT + Vector3(0, sin(tilt), -cos(tilt)) * TAIL
	var pitman := root.get_node("Pitman") as Node3D
	pitman.position = (pin + tail) * 0.5
	pitman.rotation.x = atan2(tail.z - pin.z, tail.y - pin.y)
	(root.get_node("Rod") as Node3D).position.y = -sin(tilt) * HEAD


static func _pumpjack(root: Node3D, glow: Color) -> void:
	var x := PIVOT.x
	# The skid everything stands on.
	for side: float in [-0.75, 0.75]:
		_box(root, Vector3(x + side, 0.24, -0.55), Vector3(0.22, 0.3, 4.6), DARK)
	for z: float in [-2.6, -1.4, 0.2, 1.4]:
		_box(root, Vector3(x, 0.2, z), Vector3(1.7, 0.16, 0.2), DARK)
	# The samson post: four legs with cross ties and a ladder.
	for side: float in [-1.0, 1.0]:
		_bar(root, Vector3(x + side * 0.72, 0.35, PIVOT.z + 0.95), Vector3(x + side * 0.24, PIVOT.y - 0.12, PIVOT.z + 0.05), 0.17, FRAME)
		_bar(root, Vector3(x + side * 0.72, 0.35, PIVOT.z - 0.75), Vector3(x + side * 0.24, PIVOT.y - 0.12, PIVOT.z - 0.05), 0.17, FRAME)
		for high: float in [0.25, 0.55]:
			_bar(root, Vector3(x + side * lerpf(0.72, 0.24, high), lerpf(0.35, 3.6, high), PIVOT.z + lerpf(0.95, 0.05, high)), Vector3(x + side * lerpf(0.72, 0.24, high), lerpf(0.35, 3.6, high), PIVOT.z - lerpf(0.75, 0.05, high)), 0.1, FRAME)
	for i in 8:
		var high := 0.1 + i * 0.11
		_bar(root, Vector3(x - lerpf(0.72, 0.24, high), lerpf(0.35, 3.6, high), PIVOT.z + lerpf(0.95, 0.05, high)), Vector3(x + lerpf(0.72, 0.24, high), lerpf(0.35, 3.6, high), PIVOT.z + lerpf(0.95, 0.05, high)), 0.05, IRON)
	_tube(root, PIVOT - Vector3(0.42, 0, 0), PIVOT + Vector3(0.42, 0, 0), 0.14, DARK)
	var beam := _holder(root, "Beam", PIVOT)
	_box(beam, Vector3(0, 0.12, 0.1), Vector3(0.16, 0.42, 3.9), FRAME)
	for high: float in [-0.1, 0.34]:
		_box(beam, Vector3(0, high, 0.1), Vector3(0.36, 0.05, 3.9), FRAME)
	# The horse head: an arc around the pivot, so that the rod hangs straight.
	for i in 7:
		var turn := deg_to_rad(-30.0 + i * 10.0)
		_box(beam, Vector3(0, -sin(turn) * HEAD, cos(turn) * HEAD - 0.17), Vector3(0.34, 0.42, 0.42), RUST if i in [0, 6] else FRAME).rotation.x = turn
	_box(beam, Vector3(0, 0.12, -TAIL), Vector3(1.24, 0.2, 0.2), DARK)
	var crank := _holder(root, "Crank", CRANK)
	var pitman := _holder(root, "Pitman", CRANK)
	for side: float in [-1.0, 1.0]:
		_box(crank, Vector3(side * 0.45, 0.05, 0), Vector3(0.12, 1.25, 0.32), IRON)
		_box(crank, Vector3(side * 0.45, -0.62, 0), Vector3(0.26, 0.55, 1.0), RUST)
		_box(pitman, Vector3(side * 0.6, 0, 0), Vector3(0.09, PIVOT.y - CRANK.y, 0.13), IRON)
	_tube(crank, Vector3(-0.66, 0, 0), Vector3(0.66, 0, 0), 0.11, DARK)
	# Gearbox, belt guard and motor.
	_box(root, Vector3(x, 0.85, CRANK.z), Vector3(0.62, 1.1, 0.85), Color(0.33, 0.37, 0.4))
	_tube(root, Vector3(x + 0.95, 0.75, -1.35), Vector3(x + 0.95, 0.75, -0.55), 0.32, Color(0.33, 0.37, 0.4))
	_box(root, Vector3(x + 0.95, 0.4, -0.95), Vector3(0.5, 0.2, 0.9), DARK)
	_box(root, Vector3(x + 0.95, 0.85, -1.62), Vector3(0.9, 0.9, 0.14), FRAME)
	_lamp(root, Vector3(x + 0.95, 1.12, -0.95), Vector3(0.3, 0.05, 0.4), glow)
	# Rod, stuffing box and the line to the tanks.
	var rod := _holder(root, "Rod", Vector3.ZERO)
	var mouth := Vector3(x, 0.0, PIVOT.z + HEAD + 0.05)
	_tube(rod, mouth + Vector3(0, 1.25, 0), mouth + Vector3(0, 3.3, 0), 0.035, Color(0.78, 0.8, 0.82))
	_box(rod, mouth + Vector3(0, 2.2, 0), Vector3(0.44, 0.09, 0.12), DARK)
	for side: float in [-0.17, 0.17]:
		_tube(rod, mouth + Vector3(side, 2.2, 0), mouth + Vector3(side, 3.75, 0), 0.016, IRON)
	_tube(root, mouth, mouth + Vector3(0, 0.95, 0), 0.2, IRON)
	for high: float in [0.3, 0.62, 0.95]:
		_tube(root, mouth + Vector3(0, high, 0), mouth + Vector3(0, high + 0.08, 0), 0.31, DARK)
	_tube(root, mouth + Vector3(0, 0.95, 0), mouth + Vector3(0, 1.35, 0), 0.12, FRAME)
	var line := Color(0.26, 0.2, 0.3)
	_tube(root, mouth + Vector3(0, 0.8, 0), Vector3(1.9, 0.8, mouth.z), 0.09, line)
	_tube(root, Vector3(1.9, 0.8, mouth.z), Vector3(1.9, 0.8, 0.4), 0.09, line)
	_wheel(root, Vector3(0.75, 1.0, mouth.z), 0.2, Color(0.7, 0.16, 0.12))
	_tank(root, Vector3(1.95, 0.1, -0.35), 0.82, 1.9, Color(0.3, 0.29, 0.33), glow)
	_tank(root, Vector3(1.95, 0.1, -2.05), 0.82, 1.9, Color(0.3, 0.29, 0.33), glow)
	_pump(root, 0.9)


static func _gas_tap(root: Node3D, glow: Color) -> void:
	# The well head in the middle: a stack of valves.
	var foot := Vector3(-0.7, 0.1, 0.0)
	_tube(root, foot, foot + Vector3(0, 0.35, 0), 0.62, DARK)
	_tube(root, foot, foot + Vector3(0, 2.5, 0), 0.2, FRAME)
	for i in 5:
		_tube(root, foot + Vector3(0, 0.4 + i * 0.5, 0), foot + Vector3(0, 0.5 + i * 0.5, 0), 0.34, IRON)
	for side: float in [-1.0, 1.0]:
		_tube(root, foot + Vector3(0, 1.2, 0), foot + Vector3(side * 0.85, 1.2, 0), 0.13, FRAME)
		_tube(root, foot + Vector3(side * 0.42, 1.2, 0), foot + Vector3(side * 0.5, 1.2, 0), 0.24, IRON)
		_wheel(root, foot + Vector3(side * 0.62, 1.2, 0.34), 0.22, Color(0.7, 0.16, 0.12), true)
		_wheel(root, foot + Vector3(0, 0.75 + (side + 1.0) * 0.5, 0.42), 0.2, Color(0.7, 0.16, 0.12), true)
	var top := _holder(root, "Wheel", foot + Vector3(0, 2.72, 0))
	_wheel(top, Vector3.ZERO, 0.34, Color(0.7, 0.16, 0.12))
	_tube(root, foot + Vector3(0, 2.5, 0), foot + Vector3(0, 2.72, 0), 0.06, IRON)
	# Lines to the ball tank and the flare.
	var line := Color(0.4, 0.5, 0.36)
	_tube(root, foot + Vector3(0.85, 1.2, 0), Vector3(1.5, 1.3, 0.0), 0.11, line)
	_tube(root, Vector3(1.5, 1.3, 0.0), Vector3(1.5, 1.3, -0.6), 0.11, line)
	_tube(root, foot + Vector3(-0.85, 1.2, 0), foot + Vector3(-0.85, 0.35, 0), 0.11, line)
	_tube(root, foot + Vector3(-0.85, 0.35, 0), Vector3(-1.55, 0.45, -1.9), 0.11, line)
	var middle := Vector3(1.3, 2.05, -1.1)
	_ball(root, middle, 1.2, PALE)
	_ring(root, middle, 1.21, 0.07, DARK)
	for i in 6:
		var way := Vector3(cos(i * TAU / 6.0 + 0.3), 0, sin(i * TAU / 6.0 + 0.3))
		_tube(root, Vector3(middle.x, 0.1, middle.z) + way * 1.14, middle + way * 1.14, 0.075, IRON)
	_lamp(root, middle + Vector3(-0.1, 0.35, 1.16), Vector3(0.5, 0.09, 0.04), glow)
	_box(root, Vector3(-0.7, 0.55, -1.0), Vector3(0.8, 0.9, 0.55), Color(0.33, 0.37, 0.4))
	_lamp(root, Vector3(-0.7, 0.85, -0.71), Vector3(0.5, 0.06, 0.03), glow)
	_flare(root, Vector3(-1.55, 0.1, -1.9), 4.6)


static func _refinery(root: Node3D, glow: Color) -> void:
	# Two columns, the tall one with platforms and a ladder.
	_column(root, Vector3(-2.2, 0.1, -1.6), 0.85, 7.4, PALE, glow, 3)
	_column(root, Vector3(-0.1, 0.1, -2.2), 0.6, 5.6, PALE.darkened(0.12), glow, 2)
	var pipe := RUST.lightened(0.1)
	_tube(root, Vector3(-2.2, 7.7, -1.6), Vector3(-2.2, 8.0, -1.6), 0.16, pipe)
	_tube(root, Vector3(-2.2, 7.95, -1.6), Vector3(-0.1, 7.95, -2.2), 0.14, pipe)
	_tube(root, Vector3(-0.1, 7.95, -2.2), Vector3(-0.1, 5.9, -2.2), 0.14, pipe)
	# The furnace, with fire behind slots.
	_box(root, Vector3(2.45, 1.45, -1.7), Vector3(2.5, 2.7, 2.5), Color(0.36, 0.33, 0.31))
	_box(root, Vector3(2.45, 2.9, -1.7), Vector3(2.7, 0.22, 2.7), DARK)
	for i in 4:
		_lamp(root, Vector3(1.6 + i * 0.56, 0.95, -0.43), Vector3(0.34, 0.12, 0.05), Color(1.0, 0.42, 0.1), 3.0)
		_box(root, Vector3(1.6 + i * 0.56, 1.75, -0.42), Vector3(0.3, 0.9, 0.05), DARK)
	_tube(root, Vector3(2.9, 2.9, -2.1), Vector3(2.9, 6.6, -2.1), 0.36, RUST)
	for high: float in [4.0, 5.2, 6.4]:
		_tube(root, Vector3(2.9, high, -2.1), Vector3(2.9, high + 0.14, -2.1), 0.42, DARK)
	_tube(root, Vector3(1.2, 1.9, -1.7), Vector3(-1.4, 1.9, -1.7), 0.18, pipe)
	# Lying tanks in front, joined by a rack of pipes.
	for i in 2:
		var at := Vector3(-2.2 + i * 0.0, 0.95 + i * 1.35, 0.95)
		_tube(root, at - Vector3(1.35, 0, 0), at + Vector3(1.35, 0, 0), 0.55, Color(0.42, 0.45, 0.47))
		for end: float in [-1.35, 1.35]:
			_ball(root, at + Vector3(end, 0, 0), 0.55, Color(0.42, 0.45, 0.47), 0.45)
		for side: float in [-0.85, 0.85]:
			_tube(root, at + Vector3(side - 0.05, 0, 0), at + Vector3(side + 0.05, 0, 0), 0.59, DARK)
	for side: float in [-0.85, 0.85]:
		for z: float in [0.45, 1.45]:
			_box(root, Vector3(-2.2 + side, 1.2, z), Vector3(0.12, 2.3, 0.12), FRAME)
	for i in 3:
		var high := 3.0 + i * 0.24
		_tube(root, Vector3(-3.2, high, 0.1 - i * 0.05), Vector3(3.3, high, 0.1 - i * 0.05), 0.085, [pipe, Color(0.4, 0.5, 0.36), Color(0.3, 0.45, 0.55)][i])
	for x: float in [-0.5, 1.2, 3.2]:
		_box(root, Vector3(x, 1.55, 0.05), Vector3(0.14, 3.0, 0.14), FRAME)
		_box(root, Vector3(x, 2.88, 0.05), Vector3(0.14, 0.12, 0.7), FRAME)
	for i in 3:
		_tube(root, Vector3(0.1 + i * 0.35, 3.0 + i * 0.24, 0.05), Vector3(0.1 + i * 0.35, 0.8, 0.05), 0.07, IRON)
		_wheel(root, Vector3(0.1 + i * 0.35, 1.35, 0.22), 0.15, Color(0.7, 0.16, 0.12), true)
	_tank(root, Vector3(2.5, 0.1, 1.45), 0.95, 1.7, Color(0.47, 0.42, 0.36), glow)
	_box(root, Vector3(0.45, 0.45, 0.05), Vector3(1.3, 0.75, 0.6), Color(0.33, 0.37, 0.4))
	_flare(root, Vector3(-3.6, 0.1, -3.6), 7.6)


# --- pieces ------------------------------------------------------------------------------------

static func _holder(root: Node3D, label: String, at: Vector3) -> Node3D:
	var out := Node3D.new()
	out.name = label
	out.position = at
	root.add_child(out)
	return out


## A distillation column with hoops, platforms with railings and a ladder in a cage.
static func _column(root: Node3D, at: Vector3, radius: float, tall: float, color: Color, glow: Color, floors: int) -> void:
	_tube(root, at, at + Vector3(0, 0.5, 0), radius + 0.18, DARK)
	_tube(root, at, at + Vector3(0, tall, 0), radius, color)
	_ball(root, at + Vector3(0, tall, 0), radius, color, 0.5, true)
	for i in int(tall / 0.95):
		_tube(root, at + Vector3(0, 0.9 + i * 0.95, 0), at + Vector3(0, 0.97 + i * 0.95, 0), radius + 0.035, IRON)
	for i in floors:
		var high := tall * (i + 1.0) / (floors + 0.35)
		_tube(root, at + Vector3(0, high, 0), at + Vector3(0, high + 0.07, 0), radius + 0.62, DARK)
		_ring(root, at + Vector3(0, high + 0.85, 0), radius + 0.6, 0.03, FRAME)
		_ring(root, at + Vector3(0, high + 0.45, 0), radius + 0.6, 0.02, FRAME)
		for k in 8:
			var way := Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * (radius + 0.6)
			_tube(root, at + way + Vector3(0, high, 0), at + way + Vector3(0, high + 0.85, 0), 0.025, FRAME)
		_lamp(root, at + Vector3(0, high - 0.12, radius + 0.45), Vector3(0.3, 0.06, 0.12), glow)
	for side: float in [-0.2, 0.2]:
		_tube(root, at + Vector3(side, 0.2, radius + 0.14), at + Vector3(side, tall * 0.94, radius + 0.14), 0.025, IRON)
	for i in int(tall / 0.32):
		_box(root, at + Vector3(0, 0.35 + i * 0.3, radius + 0.14), Vector3(0.4, 0.03, 0.03), IRON)


static func _tank(root: Node3D, at: Vector3, radius: float, tall: float, color: Color, glow: Color) -> void:
	_tube(root, at, at + Vector3(0, tall, 0), radius, color)
	for i in 3:
		_tube(root, at + Vector3(0, 0.08 + i * (tall - 0.2) * 0.5, 0), at + Vector3(0, 0.16 + i * (tall - 0.2) * 0.5, 0), radius + 0.04, DARK)
	_ball(root, at + Vector3(0, tall, 0), radius, color, 0.25, true)
	_box(root, at + Vector3(0, tall * 0.5, radius), Vector3(0.18, tall * 0.7, 0.1), DARK)
	_lamp(root, at + Vector3(0, tall * 0.42, radius + 0.055), Vector3(0.08, tall * 0.46, 0.02), glow, 1.6)


## A stack that burns off what is left over. It only burns while the machine runs.
static func _flare(root: Node3D, at: Vector3, tall: float) -> void:
	_tube(root, at, at + Vector3(0, tall, 0), 0.13, IRON)
	_tube(root, at + Vector3(0, tall - 0.45, 0), at + Vector3(0, tall, 0), 0.2, DARK)
	for i in 3:
		var way := Vector3(cos(i * TAU / 3.0), 0, sin(i * TAU / 3.0))
		_tube(root, at + way * 0.55, at + Vector3(0, tall * 0.55, 0), 0.04, FRAME)
	var flame := _holder(root, "Flame", at + Vector3(0, tall, 0))
	for layer: Array in [[0.26, 1.15, Color(1.0, 0.36, 0.08, 0.5), 2.6], [0.15, 0.75, Color(1.0, 0.75, 0.3, 0.85), 4.0]]:
		var mesh := MeshInstance3D.new()
		var drop := SphereMesh.new()
		drop.radius = layer[0]
		drop.height = layer[1]
		drop.radial_segments = 12
		drop.rings = 8
		mesh.mesh = drop
		mesh.position.y = float(layer[1]) * 0.42
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.set_surface_override_material(0, Art.tint(layer[2], layer[3]))
		flame.add_child(mesh)
	flame.visible = false
	var light := OmniLight3D.new()
	light.name = "FlameLight"
	light.position = at + Vector3(0, tall + 0.6, 0)
	light.light_color = FLAME
	light.light_energy = 0.0
	light.omni_range = 9.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 45.0
	root.add_child(light)


static func _wheel(root: Node3D, at: Vector3, radius: float, color: Color, upright := false) -> void:
	var hub := Node3D.new()
	hub.position = at
	hub.rotation.x = PI * 0.5 if upright else 0.0
	root.add_child(hub)
	_ring(hub, Vector3.ZERO, radius, radius * 0.14, color)
	for i in 2:
		_box(hub, Vector3.ZERO, Vector3(radius * 2.0, radius * 0.14, radius * 0.16), color).rotation.y = i * PI * 0.5
	_tube(hub, Vector3(0, -radius, 0), Vector3(0, radius * 0.15, 0), radius * 0.16, IRON)


static func _ring(root: Node3D, at: Vector3, radius: float, thick: float, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = TorusMesh.new()
	mesh.mesh.inner_radius = radius - thick
	mesh.mesh.outer_radius = radius + thick
	mesh.mesh.rings = 28
	mesh.mesh.ring_segments = 6
	mesh.set_surface_override_material(0, look(color))
	mesh.position = at
	root.add_child(mesh)


## flat squashes it from above, or along x for the ends of a lying tank.
static func _ball(root: Node3D, at: Vector3, radius: float, color: Color, flat := 1.0, lid := false) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = SphereMesh.new()
	mesh.mesh.radius = radius
	mesh.mesh.height = radius * 2.0
	mesh.mesh.radial_segments = 32
	mesh.mesh.rings = 16
	mesh.scale = Vector3(1, flat, 1) if lid else Vector3(flat, 1, 1)
	mesh.set_surface_override_material(0, look(color))
	mesh.position = at
	root.add_child(mesh)


static func _box(root: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.set_surface_override_material(0, look(color))
	mesh.position = at
	root.add_child(mesh)
	return mesh


static func _tube(root: Node3D, from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = CylinderMesh.new()
	mesh.mesh.top_radius = radius
	mesh.mesh.bottom_radius = radius
	mesh.mesh.height = from.distance_to(to)
	mesh.mesh.radial_segments = 10 if radius < 0.1 else 20 if radius < 0.5 else 36
	mesh.mesh.rings = 1
	mesh.set_surface_override_material(0, look(color))
	mesh.transform = Transform3D(_along(to - from) * Basis(Vector3.BACK, PI * 0.5), (from + to) * 0.5)
	root.add_child(mesh)


static func _bar(root: Node3D, from: Vector3, to: Vector3, thick: float, color: Color) -> void:
	_box(root, Vector3.ZERO, Vector3(from.distance_to(to), thick, thick), color).transform = Transform3D(_along(to - from), (from + to) * 0.5)


static func _along(way: Vector3) -> Basis:
	var x := way.normalized()
	var z := x.cross(Vector3.UP if absf(x.y) < 0.99 else Vector3.BACK).normalized()
	return Basis(x, z.cross(x), z)


static func _lamp(root: Node3D, at: Vector3, size: Vector3, color: Color, power := 2.4) -> void:
	_box(root, at, size, color).set_surface_override_material(0, Art.tint(color, power))


## Painted metal that has been outside for a while.
static func look(color: Color) -> StandardMaterial3D:
	if not _looks.has(color):
		var made := StandardMaterial3D.new()
		made.albedo_color = color.lightened(0.12)
		made.albedo_texture = _stains()
		made.metallic = 0.4
		made.roughness = 0.62
		made.uv1_triplanar = true
		made.uv1_world_triplanar = false
		made.uv1_scale = Vector3.ONE * 0.5
		_looks[color] = made
	return _looks[color]


static func _stains() -> Texture2D:
	if not _looks.has("stains"):
		var noise := FastNoiseLite.new()
		noise.frequency = 0.012
		noise.fractal_octaves = 5
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.5, 0.45, 0.42))
		ramp.set_color(1, Color.WHITE)
		ramp.set_offset(1, 0.6)
		var out := NoiseTexture2D.new()
		out.noise = noise
		out.color_ramp = ramp
		out.seamless = true
		out.generate_mipmaps = true
		out.width = 256
		out.height = 256
		_looks.stains = out
	return _looks.stains
