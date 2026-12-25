extends RefCounted

## Puts together rooms from the modular wall kit. Art only; collision is added by the caller.

const Art = preload("res://game/art.gd")
const CELL := 4.0
const HEIGHT := 5.0
const TURN := {"W": 0.0, "N": -90.0, "E": 180.0, "S": 90.0}

var root: Node3D


func _init(parent: Node3D) -> void:
	root = parent


func kit(piece: String, at: Vector3, yaw := 0.0, tilt := Vector3.ZERO) -> Node3D:
	var turn := Basis.from_euler(Vector3(deg_to_rad(tilt.x), deg_to_rad(yaw), deg_to_rad(tilt.z)))
	return Art.place(root, Art.KIT + piece + ".gltf", Transform3D(turn, at))


func prop(piece: String, at: Vector3, yaw := 0.0) -> Node3D:
	return Art.place(root, Art.ESSENTIALS + piece + ".gltf", Art.at(at, yaw))


## One room of kit pieces. sides maps N/S/E/W to a list of [wall, top] per cell; null leaves a gap.
func room(from: Vector2, cells: Vector2i, floors: Array, ceiling: String, sides: Dictionary) -> void:
	for x in cells.x:
		for z in cells.y:
			var middle := Vector3(from.x + (x + 0.5) * CELL, 0, from.y + (z + 0.5) * CELL)
			kit(floors[(x + z) % floors.size()], middle, 90.0 if (x + z) % 2 else 0.0)
			kit(ceiling, middle + Vector3(0, HEIGHT, 0), 0.0, Vector3(180, 0, 0))
	for side: String in sides:
		var row: Array = sides[side]
		for i in row.size():
			if row[i] == null:
				continue
			var cell := Vector2(i, 0 if side == "N" else cells.y - 1) if side in ["N", "S"] else Vector2(0 if side == "W" else cells.x - 1, i)
			var at := Vector3(from.x + (cell.x + 0.5) * CELL, 0, from.y + (cell.y + 0.5) * CELL)
			for piece: String in row[i]:
				kit(piece, at, TURN[side])
	var size := Vector2(cells) * CELL
	var probe := ReflectionProbe.new()
	probe.position = Vector3(from.x + size.x * 0.5, 2.4, from.y + size.y * 0.5)
	probe.size = Vector3(size.x + 0.6, 5.6, size.y + 0.6)
	probe.interior = true
	probe.box_projection = true
	probe.blend_distance = 0.4
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.55, 0.68, 0.8)
	probe.ambient_color_energy = 0.55
	root.add_child(probe)


func light(at: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.light_specular = 0.35
	light.distance_fade_enabled = true
	light.distance_fade_begin = 60.0
	root.add_child(light)
