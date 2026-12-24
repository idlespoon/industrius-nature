extends "res://tools/terrain/build_terrain_hill.gd"

## Creates the first version of scenes/world/facility.tscn (the valley) and
## scenes/world/facility/research_facility.tscn (the building). Run once:
## godot --headless --path . --script res://tools/world/build_facility.gd
## The saved scenes are the source of truth afterwards, so it refuses to overwrite without "-- --force".
## The ground covers the 128 m north of the terrain hill valley, so the two can be joined later.

const Maker = preload("res://tools/world/building_maker.gd")
const KIT := "res://art/world/scifi/"
const BUILDING := "res://scenes/world/facility/"
const PAD := Rect2(-32, -170, 64, 54)
const SITE := Vector3(0, 0.14, -150)
const SPAWN := Vector2(0, -90)
const CELL := 4.0
## Yaw of a kit wall for each side of a cell: west, north, east, south.
const TURN := {"W": 0.0, "N": -90.0, "E": 180.0, "S": 90.0}
const PIECE := {
	"A": "WallAstra_Straight", "B": "WallAstra_Straight_Broken", "F": "WallAstra_Straight_Flat", "W": "WallAstra_Straight_Flat_Window",
	"b": "WallBand_Straight", "x": "WallBand_Straight_Broken", "P": "WallPipe_Straight",
	"c": "TopCables_Straight", "h": "TopCables_Straight_Hanging", "s": "TopSimple_Straight", "p": "TopPlates_Straight",
}
## Rooms in building coordinates (front is +Z). Each side lists one letter per cell, from low to high
## x or z: the wall and, after the slash, the band above it. "D" leaves the cell open for a door.
const ROOMS := {
	"Lab": {"from": Vector2(-10, -12), "cells": Vector2i(5, 4), "floor": "Platform_DarkPlates", "ceiling": "Platform_Metal2",
		"N": "FBAAF/chcpc", "S": "AFDFA/pp.pp", "W": "ADBF/c.hc", "E": "BFDW/hc.c", "open_sky": [Vector2i(1, 2), Vector2i(2, 2)]},
	"Reception": {"from": Vector2(-6, 4.8), "cells": Vector2i(3, 2), "floor": "Platform_Metal2", "ceiling": "Platform_DarkPlates",
		"N": "bDb/s.s", "S": "bDb/s.s", "W": "bx/ss", "E": "bb/ss"},
	"Control": {"from": Vector2(10.8, -4), "cells": Vector2i(2, 2), "floor": "Platform_CenterPlate", "ceiling": "Platform_DarkPlates",
		"N": "FA/pp", "S": "AF/pp", "W": "DW/.p", "E": "FF/cc"},
	"Service": {"from": Vector2(-18.8, -12), "cells": Vector2i(2, 3), "floor": "Platform_DarkPlates", "ceiling": "Platform_DarkPlates",
		"N": "PP/cc", "S": "Pb/cs", "W": "PPD/hc.", "E": "PDP/c.h"},
}
## Doorways: middle, and whether the way through runs along X.
const DOORS := {
	"Entrance": [Vector3(0, 0, 13.2), false], "LabDoor": [Vector3(0, 0, 4.4), false], "ControlDoor": [Vector3(10.4, 0, -2), true],
	"ServiceDoor": [Vector3(-10.4, 0, -6), true], "BackDoor": [Vector3(-19.2, 0, -2), true],
}
## Outer walls, outside on the right when walking along the points.
const OUTLINE: Array[Vector2] = [
	Vector2(-6.95, 13.75), Vector2(6.95, 13.75), Vector2(6.95, 4.95), Vector2(19.75, 4.95), Vector2(19.75, -4.95), Vector2(10.95, -4.95),
	Vector2(10.95, -12.95), Vector2(-19.75, -12.95), Vector2(-19.75, 0.95), Vector2(-10.95, 0.95), Vector2(-10.95, 4.95), Vector2(-6.95, 4.95),
]
const ROOF := 5.25
const WALL_TOP := 6.3


func _initialize() -> void:
	scene_path = "res://scenes/world/facility.tscn"
	script_path = "res://scenes/world/facility.gd"
	world_dir = "res://world/facility"
	area = Rect2i(-64, -192, 128, 128)
	trail_points = [Vector2(0, -86), Vector2(0, -92), Vector2(3.5, -101), Vector2(2.5, -111), Vector2(-0.5, -120), Vector2(0, -128), Vector2(0, -134)] as Array[Vector2]
	super()


# --- ground ------------------------------------------------------------------------------------

func _outside(at: Vector2, rect: Rect2) -> float:
	var away := (at - rect.get_center()).abs() - rect.size * 0.5
	return Vector2(maxf(away.x, 0), maxf(away.y, 0)).length() + minf(maxf(away.x, away.y), 0.0)


func _wild_height(x: float, z: float) -> float:
	var at := Vector2(x, z)
	var h := _noise.get_noise_2d(x, z) * 1.9 + 0.8
	h += 3.4 * exp(-0.5 * pow(at.distance_to(Vector2(-30, -104)) / 9.0, 2.0))
	h += 2.8 * exp(-0.5 * pow(at.distance_to(Vector2(33, -108)) / 8.0, 2.0))
	h = lerpf(0.6, h, smoothstep(5.0, 13.0, at.distance_to(SPAWN)))
	return lerpf(0.0, h, smoothstep(0.0, 11.0, _outside(at, PAD))) + _rim(x, z)


func _rim(x: float, z: float) -> float:
	const CORNER := 22.0
	var q := (Vector2(x, z) - Vector2(0, -128)).abs() - Vector2(47, 50) + Vector2(CORNER, CORNER)
	var away := Vector2(maxf(q.x, 0), maxf(q.y, 0)).length() + minf(maxf(q.x, q.y), 0.0) - CORNER
	away += _noise.get_noise_2d(x * 0.55 + 210.0, z * 0.55) * 6.0 + _noise.get_noise_2d(x * 1.7 + 90.0, z * 1.7) * 2.0
	return (16.0 + _noise.get_noise_2d(x * 0.7 - 80.0, z * 0.7) * 7.0) * smoothstep(0.0, 9.0, away)


func _height(x: float, z: float) -> float:
	return super(x, z) * smoothstep(0.0, 4.0, _outside(Vector2(x, z), PAD))


func _built_up(at: Vector2, margin: float) -> bool:
	var here := at - Vector2(SITE.x, SITE.z)
	return _outside(here, Rect2(-20.6, -13.8, 41.2, 19.6)) < margin or _outside(here, Rect2(-8, 4, 16, 17)) < margin


func _open_spot(margin: float, max_slope: float) -> Vector3:
	for _try in 80:
		var spot := Vector2(_rng.randf_range(-54, 54), _rng.randf_range(-182, -74))
		# Trees use the widest margin. They have grown up close to the walls, but not over the road.
		if _trail_info(spot.x, spot.y).x < (5.5 if margin >= 3.0 else margin) or _built_up(spot, 2.6 if margin >= 3.0 else 0.15) or spot.distance_to(SPAWN) < margin + 1.0:
			continue
		var at := Vector3(spot.x, 0, spot.y)
		if rad_to_deg(_terrain.data.get_normal(at).angle_to(Vector3.UP)) > max_slope:
			continue
		at.y = _ground(at)
		return at
	return Vector3.INF


# --- building ----------------------------------------------------------------------------------

func _save(building: Node3D, path: String) -> PackedScene:
	for child in building.find_children("*", "", true, false):
		# Leave the insides of kit pieces to their own files.
		if child.owner == null:
			child.owner = building
	var packed := PackedScene.new()
	packed.pack(building)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BUILDING))
	ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS if path.ends_with(".scn") else 0)
	building.free()
	return load(path)


## Concrete outside with a flat roof that has fallen in over the lab.
func _shell() -> PackedScene:
	var make := Maker.new("Shell")
	for i in OUTLINE.size():
		var a := OUTLINE[i]
		var b := OUTLINE[(i + 1) % OUTLINE.size()]
		var openings := []
		for spec: Array in DOORS.values():
			var middle := Vector2(spec[0].x, spec[0].z)
			var nearest := Geometry2D.get_closest_point_to_segment(middle, a, b)
			if nearest.distance_to(middle) < 0.7 and nearest.distance_to(a) > 1.5 and nearest.distance_to(b) > 1.5:
				openings.append({"at": a.distance_to(nearest), "width": 3.0, "bottom": 0.0, "top": 3.75, "kind": "open"})
		make.wall(a, b, -0.4, WALL_TOP + 0.4, "concrete_worn", "concrete_worn", _raised(openings, 0.4), 0.3)
		make.wall(a, b, 4.5, 0.45, "steel", "steel", [], 0.42, false)
		make.wall(a, b, WALL_TOP, 0.14, "steel", "steel", [], 0.5, false)
		var count := maxi(1, roundi(a.distance_to(b) / 4.6))
		for j in range(1, count):
			var at := a.lerp(b, float(j) / count)
			if DOORS.values().any(func(spec: Array) -> bool: return Vector2(spec[0].x, spec[0].z).distance_to(at) < 2.6):
				continue
			make.box(Vector3(at.x, WALL_TOP * 0.5 - 0.2, at.y), Vector3(0.6, WALL_TOP + 0.3, 0.6), "concrete_worn")
	# Slab under the floor plates, sill plates between rooms and a step around the walls.
	for spec in [[Vector2(0, -4), Vector2(22.6, 18.6)], [Vector2(0, 9.4), Vector2(14.6, 9.4)], [Vector2(15.4, 0), Vector2(9.4, 10.6)], [Vector2(-15.4, -6), Vector2(9.4, 14.6)]]:
		make.box(Vector3(spec[0].x, -0.35, spec[0].y), Vector3(spec[1].x, 0.3, spec[1].y), "concrete_worn")
	for spec: Array in DOORS.values():
		make.box(spec[0] + Vector3(0, -0.11, 0), Vector3(1.3, 0.2, 3.2) if spec[1] else Vector3(3.2, 0.2, 1.3), "steel")
	# Roofs, leaving the hole over the lab.
	var roofs := [
		Rect2(-6.9, 4.9, 13.8, 8.8), Rect2(10.9, -4.9, 8.8, 9.8), Rect2(-19.7, -12.9, 8.8, 13.8),
		Rect2(-10.9, -12.9, 21.8, 8.9), Rect2(-10.9, 0, 21.8, 4.9), Rect2(-10.9, -4, 4.9, 4), Rect2(2, -4, 8.9, 4),
	]
	for rect: Rect2 in roofs:
		var middle := rect.get_center()
		make.box(Vector3(middle.x, ROOF + 0.17, middle.y), Vector3(rect.size.x, 0.34, rect.size.y), "concrete_worn")
	for x in [-4.6, -3.2, -0.4, 1.0]:
		make.box(Vector3(x, ROOF + 0.05, -2), Vector3(0.12, 0.2, 4.0), "steel", false)
	make.box(Vector3.ZERO, Vector3(0.12, 3.4, 0.2), "steel", false, Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(-1.9, ROOF - 1.4, -3.0)))
	# Slabs that came down with it.
	for spec in [[Vector3(-4.4, 0.22, -1.4), Vector3(1.9, 0.3, 1.3), 0.3, 0.16], [Vector3(-3.3, 0.45, -2.2), Vector3(1.2, 0.26, 1.0), 1.1, -0.35], [Vector3(-5.1, 0.12, -3.0), Vector3(0.7, 0.24, 0.6), 0.7, 0.0], [Vector3(-2.6, 0.1, -0.7), Vector3(0.5, 0.22, 0.4), 0.2, 0.1]]:
		make.box(Vector3.ZERO, spec[1], "concrete_worn", true, Transform3D(Basis(Vector3.UP, spec[2]) * Basis(Vector3.RIGHT, spec[3]), spec[0]))
	# Entrance canopy: one post has gone and the corner sags.
	make.box(Vector3.ZERO, Vector3(8.4, 0.22, 3.4), "concrete_worn", true, Transform3D(Basis(Vector3.BACK, 0.035), Vector3(0, 4.25, 15.5)))
	make.box(Vector3(3.8, 2.0, 16.8), Vector3(0.3, 4.6, 0.3), "steel")
	make.box(Vector3.ZERO, Vector3(0.3, 4.3, 0.3), "steel", true, Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(-5.6, 0.12, 18.6)))
	make.sign_board("RESEARCH STATION 7", Transform3D(Basis(Vector3.BACK, -0.03), Vector3(0, WALL_TOP + 1.0, 13.7)), 9.4, 1.1)
	for x in [-3.4, 3.4]:
		make.box(Vector3(x, WALL_TOP + 0.5, 13.55), Vector3(0.14, 1.6, 0.14), "steel", false)
	return _save(make.finish(), BUILDING + "shell.scn")


func _raised(openings: Array, by: float) -> Array:
	return openings.map(func(gap: Dictionary) -> Dictionary: return gap.merged({"bottom": gap.bottom, "top": gap.top + by}, true))


## Adds a kit piece and returns it.
func _kit(parent: Node, piece: String, at: Vector3, yaw := 0.0, tilt := Vector3.ZERO, solid := true) -> Node3D:
	var node := (load(KIT + piece + ".gltf") as PackedScene).instantiate() as Node3D
	node.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(tilt.x), deg_to_rad(yaw), deg_to_rad(tilt.z))), at)
	parent.add_child(node, true)
	node.name = "%s_%d" % [piece, node.get_index()]
	if not solid:
		for body in node.find_children("*", "CollisionObject3D", true, false):
			body.collision_layer = 0
	return node


func _build_room(building: Node3D, label: String) -> Node3D:
	var spec: Dictionary = ROOMS[label]
	var room := Node3D.new()
	room.name = label
	building.add_child(room)
	var cells: Vector2i = spec.cells
	var middle := func(x: int, z: int) -> Vector3:
		return Vector3(spec.from.x + (x + 0.5) * CELL, 0, spec.from.y + (z + 0.5) * CELL)
	for x in cells.x:
		for z in cells.y:
			_kit(room, spec.floor, middle.call(x, z), 90.0 if (x + z) % 2 else 0.0)
			if not spec.get("open_sky", []).has(Vector2i(x, z)):
				_kit(room, spec.ceiling, middle.call(x, z) + Vector3(0, 5, 0), 0.0, Vector3(180, 0, 0), false)
	for side: String in TURN:
		var rows: PackedStringArray = (spec[side] as String).split("/")
		for i in rows[0].length():
			var at: Vector3 = middle.call(i, 0 if side == "N" else cells.y - 1) if side in ["N", "S"] else middle.call(0 if side == "W" else cells.x - 1, i)
			for row in rows:
				if PIECE.has(row[i]):
					_kit(room, PIECE[row[i]], at, TURN[side])
	for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var at: Vector2 = spec.from + corner * Vector2(cells) * CELL
		_kit(room, "Column_SimpleSquare", Vector3(at.x, 0, at.y))
	# Daylight only comes in through the openings.
	var probe := ReflectionProbe.new()
	probe.name = "Shade"
	var size := Vector2(cells) * CELL
	probe.position = Vector3(spec.from.x + size.x * 0.5, 2.5, spec.from.y + size.y * 0.5)
	probe.size = Vector3(size.x + 0.8, 5.4, size.y + 0.8)
	probe.interior = true
	probe.box_projection = true
	probe.blend_distance = 0.3
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.62, 0.72, 0.74)
	probe.ambient_color_energy = 0.52
	room.add_child(probe)
	return room


func _light(parent: Node3D, at: Vector3, color: Color, energy: float, reach: float, shadows := false) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = shadows
	light.distance_fade_enabled = true
	light.distance_fade_begin = 40.0
	parent.add_child(light)
	light.name = "Light_%d" % light.get_index()


## Glowing tank fluid behind a pod's glass.
func _fluid(pod: Node3D, level: float) -> void:
	var path := Maker.MATERIAL_DIR + "facility/fluid.tres"
	if not ResourceLoader.exists(path):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.12, 0.42, 0.24, 0.72)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.emission_enabled = true
		material.emission = Color(0.1, 0.62, 0.28)
		material.emission_energy_multiplier = 0.55
		ResourceSaver.save(material, path)
	var shape := CylinderMesh.new()
	shape.top_radius = 0.72
	shape.bottom_radius = 0.72
	shape.height = level
	shape.material = load(path)
	var fluid := MeshInstance3D.new()
	fluid.name = "Fluid"
	fluid.mesh = shape
	fluid.position.y = 0.9 + level * 0.5
	pod.get_parent().add_child(fluid)
	fluid.transform = pod.transform * fluid.transform
	fluid.name = "Fluid_%d" % fluid.get_index()


func _facility() -> PackedScene:
	var building := Node3D.new()
	building.name = "ResearchFacility"
	building.add_child(_shell().instantiate())
	var lab := _build_room(building, "Lab")
	var reception := _build_room(building, "Reception")
	var control := _build_room(building, "Control")
	var service := _build_room(building, "Service")
	var doors := Node3D.new()
	doors.name = "Doors"
	building.add_child(doors)
	for label: String in DOORS:
		var frame := _kit(doors, "Door_Frame_Square", DOORS[label][0], 90.0 if DOORS[label][1] else 0.0)
		frame.name = label
	_dress_roof(building)
	_dress_lab(lab)
	_dress_others(reception, control, service)
	return _save(building, BUILDING + "research_facility.tscn")


func _dress_roof(building: Node3D) -> void:
	var roof := Node3D.new()
	roof.name = "Roof"
	building.add_child(roof)
	var top := ROOF + 0.34
	_kit(roof, "Prop_Fan_Big", Vector3(-15.5, top, -9.0))
	_kit(roof, "Prop_Fan_Big", Vector3(14.6, top, 1.6), 40)
	_kit(roof, "Column_Pipes", Vector3(16.8, top, -2.4))
	_kit(roof, "Column_Pipes", Vector3(16.8, top + 5.0, -2.4))
	_kit(roof, "Prop_Light_Floor", Vector3(16.8, top + 10.0, -2.4))
	for z in [-10.0, -6.0]:
		_kit(roof, "Prop_Pipe_Thick_Straight", Vector3(6.2, top + 0.3, z))
	_kit(roof, "Prop_Crate3", Vector3(6.2, top + 0.5, -3.6))
	# Company mark on the control room wall.
	_kit(roof, "Decal_Logo", Vector3(13.35, 2.3, 5.12), 0, Vector3(90, 0, 0), false).scale = Vector3.ONE * 1.6


func _dress_lab(lab: Node3D) -> void:
	var white := Color(0.82, 0.93, 1.0)
	var green := Color(0.25, 1.0, 0.5)
	_kit(lab, "Platform_Round1", Vector3(0, 0, -5))
	_fluid(_kit(lab, "Prop_Pod", Vector3(0, 0.14, -5)), 1.5)
	_light(lab, Vector3(0, 1.9, -3.6), green, 1.5, 7.0)
	# Specimen tanks along the back wall. One has been pulled over.
	for x in [-6.4, -2.6, 6.4]:
		var pod := _kit(lab, "Prop_Pod_Short", Vector3(x, 0, -10.3))
		if x != -2.6:
			_fluid(pod, 1.4 if x > 0 else 0.7)
	_light(lab, Vector3(6.4, 1.9, -8.7), green, 1.0, 5.0)
	_kit(lab, "Prop_Pod_Short", Vector3(5.4, 1.0, -7.2), 62, Vector3(90, 0, 0))
	# Consoles facing the tank, and a workplace under the control room window.
	for spec in [[-3.4, 1.0, 200.0], [3.4, 1.0, 160.0], [8.9, 1.6, -90.0], [8.9, 3.0, -90.0]]:
		_kit(lab, "Prop_Computer", Vector3(spec[0], 0, spec[1]), spec[2])
	for spec in [[Vector3(2.4, 0.02, -1.6), 25.0], [Vector3(-2.4, 0.02, -8.0), 200.0], [Vector3(7.0, 0.02, -4.4), 110.0], [Vector3(-7.4, 0.02, -2.0), 80.0]]:
		_kit(lab, "Prop_Cable", spec[0], spec[1], Vector3.ZERO, false)
	_kit(lab, "Prop_WallBand_BrokenPlate", Vector3(-8.0, 0.12, 0.6), 20, Vector3(4, 0, 0), false)
	for spec in [["Prop_Crate4", Vector3(-8.6, 0.56, 2.6), 8.0], ["Prop_Crate3", Vector3(-7.4, 0.5, 3.0), 30.0], ["Prop_Crate3", Vector3(-8.5, 1.62, 2.6), 24.0], ["Prop_Chest", Vector3(6.4, 0, 3.0), 175.0], ["Prop_Barrel_Large", Vector3(8.8, 0, -8.6), 0.0], ["Prop_Barrel_Large", Vector3(8.2, 0, -9.4), 60.0]]:
		_kit(lab, spec[0], spec[1], spec[2])
	_kit(lab, "Prop_Barrel_Large", Vector3(-1.6, 0.28, 2.2), 70, Vector3(90, 0, 0))
	# Ceiling lights: two still work, one hangs by its cable, the rest are gone.
	_kit(lab, "Prop_Light_Wide", Vector3(-6, 4.95, -8), 0)
	_light(lab, Vector3(-6, 4.3, -8), white, 1.6, 8.5, true)
	_kit(lab, "Prop_Light_Wide", Vector3(7, 4.95, 1), 90)
	_light(lab, Vector3(7, 4.3, 1), white, 1.5, 8.0)
	_kit(lab, "Prop_Light_Wide", Vector3(4.6, 3.9, -6.2), 25, Vector3(0, 0, 38), false)
	for x in [-3.9, 3.9]:
		_kit(lab, "Prop_Pipe_Thick_Straight", Vector3(x, 4.6, -10), 0)
		_kit(lab, "Prop_Pipe_Thick_Straight", Vector3(x, 4.6, -6), 0)
	_kit(lab, "Prop_Pipe_Medium_Straight", Vector3(4.8, 4.7, -2), 0)
	_kit(lab, "Prop_Pipe_Medium_Straight", Vector3(4.8, 4.7, 2), 0)
	_kit(lab, "Decal_Warning", Vector3(-9.96, 3.9, -3.2), 90, Vector3(90, 0, 0), false)
	_overgrow(lab)


## Grass that has seeded itself where the roof lets rain and light in.
func _overgrow(lab: Node3D) -> void:
	_grass_patch(lab, [[Vector3(-2.9, 0, -1.7), Vector2(2.6, 1.8), 48], [Vector3(5.2, 0, -3.3), Vector2(1.6, 0.9), 16]])


## Patches are [middle, reach, number of short tufts]. Joined into one mesh, because MultiMesh contents
## are lost when saving without a display.
func _grass_patch(room: Node3D, patches: Array) -> void:
	for kind in ["short", "tall"]:
		var tuft := (load(world_dir + "/grass_%s.scn" % kind) as PackedScene).instantiate() as MeshInstance3D
		var joined := SurfaceTool.new()
		for patch: Array in patches:
			for _i in (patch[2] if kind == "short" else patch[2] / 3):
				var out: Vector2 = Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * patch[1]
				var turn := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.3))
				joined.append_from(tuft.mesh, 0, Transform3D(turn, patch[0] + Vector3(out.x, 0, out.y)))
		joined.set_material(tuft.mesh.surface_get_material(0))
		tuft.free()
		var instance := MeshInstance3D.new()
		instance.name = "Grass" + kind.capitalize()
		instance.mesh = joined.commit()
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		room.add_child(instance)


# Furniture is assembled from boxes, in building coordinates.

func _chair(make: Maker, at: Vector3, yaw: float, fallen := false) -> void:
	var stand := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at)
	if fallen:
		stand = stand * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.27, 0.4))
	make.box(Vector3(0, 0.47, 0), Vector3(0.5, 0.09, 0.5), "seat_worn", true, stand)
	make.box(Vector3(0, 0.82, -0.23), Vector3(0.46, 0.55, 0.07), "seat_worn", true, stand)
	make.box(Vector3(0, 0.24, 0), Vector3(0.07, 0.4, 0.07), "steel_worn", false, stand)
	make.box(Vector3(0, 0.04, 0), Vector3(0.5, 0.05, 0.08), "steel_worn", false, stand)
	make.box(Vector3(0, 0.04, 0), Vector3(0.08, 0.05, 0.5), "steel_worn", false, stand)


## Desk monitor facing +Z before turning. A lit one shows text.
func _monitor(make: Maker, at: Vector3, yaw: float, text := "") -> void:
	var stand := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at)
	make.box(Vector3(0, 0.02, 0), Vector3(0.3, 0.04, 0.2), "steel_worn", false, stand)
	make.box(Vector3(0, 0.14, -0.02), Vector3(0.05, 0.22, 0.05), "steel_worn", false, stand)
	make.box(Vector3(0, 0.42, 0), Vector3(0.74, 0.46, 0.06), "steel_worn", false, stand)
	make.box(Vector3(0, 0.42, 0.032), Vector3(0.68, 0.4, 0.01), "steel" if text == "" else "screen_on", false, stand)
	if text != "":
		_text(make.node, text, stand * Transform3D(Basis.IDENTITY, Vector3(-0.31, 0.42, 0.04)), 0.0011, Color(0.4, 1.0, 0.6), false)


func _text(parent: Node3D, text: String, at: Transform3D, pixel: float, color: Color, shaded := true) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.outline_size = 0
	label.pixel_size = pixel
	label.modulate = color
	label.shaded = shaded
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.transform = at
	parent.add_child(label)
	label.name = "Text_%d" % label.get_index()


func _papers(make: Maker, middle: Vector2, reach: float, count: int) -> void:
	for i in count:
		var out := middle + Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * reach
		make.box(Vector3.ZERO, Vector3(0.21, 0.004, 0.29), "paper", false, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(out.x, 0.02 + i * 0.0004, out.y)))


func _dress_others(reception: Node3D, control: Node3D, service: Node3D) -> void:
	_dress_reception(reception)
	_dress_control(control)
	_dress_service(service)


func _dress_reception(room: Node3D) -> void:
	var white := Color(0.82, 0.93, 1.0)
	var make := Maker.new("ReceptionFittings")
	# L-shaped counter facing the way in.
	make.box(Vector3(-3.0, 0.52, 8.6), Vector3(0.6, 1.04, 3.4), "panel_worn")
	make.box(Vector3(-3.0, 1.09, 8.6), Vector3(0.84, 0.07, 3.6), "steel_worn")
	make.box(Vector3(-2.69, 0.52, 8.6), Vector3(0.03, 0.14, 3.4), "seat_worn", false)
	make.box(Vector3(-4.35, 0.4, 7.2), Vector3(2.1, 0.8, 0.6), "panel_worn")
	make.box(Vector3(-4.35, 0.83, 7.2), Vector3(2.2, 0.06, 0.72), "steel_worn")
	_monitor(make, Vector3(-4.2, 0.86, 7.15), 8.0, "VISITORS TODAY  0\nLAST ENTRY  DAY 41\nLOCKDOWN  LIFTED")
	_monitor(make, Vector3(-3.05, 1.13, 9.6), -80.0)
	_chair(make, Vector3(-4.3, 0, 8.3), 170.0)
	# Waiting area: one row still stands, the other was thrown over.
	for spec in [[Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(5.3, 0, 8.0)), 0], [Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(3.1, 0.3, 10.4)), 1]]:
		make.box(Vector3(0, 0.42, 0), Vector3(2.3, 0.1, 0.52), "seat_worn", true, spec[0])
		make.box(Vector3(0, 0.76, -0.24), Vector3(2.3, 0.5, 0.08), "seat_worn", true, spec[0])
		for x in [-0.95, 0.95]:
			make.box(Vector3(x, 0.2, 0), Vector3(0.08, 0.4, 0.46), "steel_worn", false, spec[0])
	make.box(Vector3(4.95, 0.26, 5.75), Vector3(0.8, 0.52, 0.8), "panel_worn")
	make.box(Vector3(4.95, 0.525, 5.75), Vector3(0.7, 0.02, 0.7), "steel_worn", false)
	# Ceiling panel that has dropped on one side.
	make.box(Vector3.ZERO, Vector3(1.9, 0.06, 1.9), "panel_worn", false, Transform3D(Basis(Vector3.BACK, 0.75), Vector3(3.7, 4.35, 7.4)))
	_papers(make, Vector2(-1.5, 9.4), 1.9, 16)
	make.sign_board("<  SERVICE     LABORATORY     CONTROL  >", Transform3D(Basis.IDENTITY, Vector3(0, 4.45, 5.25)), 6.6, 0.5)
	make.box(Vector3(-2.4, 4.85, 5.25), Vector3(0.05, 0.4, 0.05), "steel_worn", false)
	make.box(Vector3(2.4, 4.85, 5.25), Vector3(0.05, 0.4, 0.05), "steel_worn", false)
	room.add_child(_save(make.finish(), BUILDING + "reception_fittings.scn").instantiate())
	_grass_patch(room, [[Vector3(4.95, 0.5, 5.75), Vector2(0.28, 0.28), 8]])
	_kit(room, "Prop_Light_Wide", Vector3(0, 4.95, 9.4), 90)
	_light(room, Vector3(0, 4.2, 9.4), white, 1.5, 8.5)
	_light(room, Vector3(-4.2, 1.5, 7.7), Color(0.35, 1.0, 0.6), 0.5, 2.6)
	_kit(room, "Decal_Logo", Vector3(-5.96, 3.3, 8.8), 90, Vector3(90, 0, 0), false).scale = Vector3.ONE * 1.1
	_kit(room, "Decal_Authorized", Vector3(3.6, 2.4, 4.86), 0, Vector3(90, 0, 0), false)
	_kit(room, "Prop_AccessPoint", Vector3(2.5, 0, 5.1), -90)
	for spec in [[Vector3(4.9, 0.5, 11.7), 6.0], [Vector3(3.8, 0.5, 12.0), -8.0], [Vector3(4.8, 1.5, 11.75), 24.0]]:
		_kit(room, "Prop_Crate1", spec[0], spec[1])
	_kit(room, "Prop_Barrel_Small", Vector3(-5.1, 0, 11.9), 30)
	_kit(room, "Prop_Cable", Vector3(3.4, 0.02, 7.2), 150, Vector3.ZERO, false)


func _dress_control(room: Node3D) -> void:
	var make := Maker.new("ControlFittings")
	# Desk under the window that looks into the lab.
	make.box(Vector3(11.5, 0.38, 2.0), Vector3(0.7, 0.76, 3.6), "panel_worn")
	make.box(Vector3(11.6, 0.79, 2.0), Vector3(1.0, 0.06, 3.8), "steel_worn")
	_monitor(make, Vector3(11.45, 0.82, 0.9), 78.0, "TANK 1   STABLE\nTANK 2   LOW\nTANK 3   EMPTY\nTANK 4   STABLE\nTANK 5   NO SIGNAL")
	_monitor(make, Vector3(11.45, 0.82, 2.0), 90.0)
	_monitor(make, Vector3(11.45, 0.82, 3.1), 102.0, "ROOF SENSOR\n\n  FAULT")
	for z in [0.9, 2.0, 3.1]:
		make.box(Vector3(11.9, 0.835, z), Vector3(0.18, 0.02, 0.46), "steel", false)
	_chair(make, Vector3(12.7, 0, 1.0), -80.0)
	_chair(make, Vector3(12.9, 0, 2.9), 30.0, true)
	# Computer racks along the back wall. The last one still blinks, one door hangs open.
	for i in 5:
		var z := -3.1 + i * 0.95
		make.box(Vector3(18.2, 1.1, z), Vector3(0.9, 2.2, 0.86), "steel_worn")
		make.box(Vector3(17.735, 1.1, z), Vector3(0.03, 2.06, 0.74), "steel", false)
		for shelf in 7:
			make.box(Vector3(17.715, 0.26 + shelf * 0.28, z), Vector3(0.02, 0.2, 0.66), "steel_worn", false)
			if i in [0, 3] or shelf == 2 and i == 4:
				for dot in 3:
					make.box(Vector3(17.7, 0.3 + shelf * 0.28, z - 0.26 + dot * 0.07), Vector3(0.012, 0.025, 0.025), "led", false)
	make.box(Vector3.ZERO, Vector3(0.03, 2.06, 0.74), "steel_worn", false, Transform3D(Basis(Vector3.UP, 0.9), Vector3(17.4, 1.1, -1.45)))
	# Planning table with a lit top.
	make.box(Vector3(15.3, 0.06, 1.9), Vector3(2.0, 0.12, 1.2), "steel_worn")
	make.box(Vector3(15.3, 0.45, 1.9), Vector3(1.9, 0.78, 1.1), "panel_worn")
	make.box(Vector3(15.3, 0.88, 1.9), Vector3(2.2, 0.08, 1.4), "steel_worn")
	make.box(Vector3(15.3, 0.925, 1.9), Vector3(1.8, 0.01, 1.0), "screen_on", false)
	# Floor plan of the station on the table, drawn from the real rooms.
	for spec: Dictionary in ROOMS.values():
		var size := Vector2(spec.cells) * CELL * 0.04
		var corner: Vector2 = spec.from * 0.04 + Vector2(15.3, 1.9)
		for line in [Rect2(0, 0, size.x, 0), Rect2(0, size.y, size.x, 0), Rect2(0, 0, 0, size.y), Rect2(size.x, 0, 0, size.y)]:
			var middle: Vector2 = corner + line.position + line.size * 0.5
			make.box(Vector3(middle.x, 0.932, middle.y), Vector3(line.size.x + 0.012, 0.006, line.size.y + 0.012), "led", false)
	# Notes left on the wall board.
	make.box(Vector3(14.8, 2.0, -3.9), Vector3(2.6, 1.3, 0.05), "paper", false)
	make.box(Vector3(14.8, 1.33, -3.87), Vector3(2.7, 0.05, 0.12), "steel_worn", false)
	_text(make.node, "DAY 41\nTANK 3 IS EMPTY.\nWE DID NOT EMPTY IT.", Transform3D(Basis.IDENTITY, Vector3(13.7, 2.05, -3.865)), 0.0042, Color(0.1, 0.1, 0.12))
	_papers(make, Vector2(14.2, 0.2), 1.6, 12)
	room.add_child(_save(make.finish(), BUILDING + "control_fittings.scn").instantiate())
	_kit(room, "Prop_Light_Wide", Vector3(14.8, 4.95, 0), 0)
	_light(room, Vector3(14.8, 4.2, 0), Color(0.82, 0.93, 1.0), 1.3, 7.5)
	_light(room, Vector3(15.3, 1.6, 1.9), Color(0.35, 1.0, 0.6), 0.9, 3.4)
	_light(room, Vector3(12.0, 1.5, 1.6), Color(0.35, 1.0, 0.6), 0.5, 2.6)
	_kit(room, "Prop_Vent_Small", Vector3(17.2, 0, 3.0), 90, Vector3.ZERO, false)
	_kit(room, "Prop_Cable", Vector3(16.9, 0.02, -1.0), 10, Vector3.ZERO, false)
	_kit(room, "Prop_Crate1", Vector3(18.1, 0.5, 2.0), 4)


func _dress_service(room: Node3D) -> void:
	var make := Maker.new("ServiceFittings")
	# Backup generator behind a rail, with its exhaust going out through the roof.
	make.box(Vector3(-15.0, 0.12, -9.7), Vector3(4.4, 0.24, 2.4), "concrete_worn")
	make.box(Vector3(-15.0, 1.05, -9.7), Vector3(3.8, 1.6, 1.7), "panel_worn")
	make.box(Vector3(-15.0, 1.9, -9.7), Vector3(3.9, 0.12, 1.8), "steel_worn")
	make.box(Vector3(-15.0, 0.5, -8.84), Vector3(3.8, 0.16, 0.04), "seat_worn", false)
	for i in 7:
		make.box(Vector3(-16.4 + i * 0.17, 1.2, -8.84), Vector3(0.07, 0.8, 0.05), "steel_worn", false)
	make.box(Vector3(-13.9, 1.25, -8.83), Vector3(0.8, 0.7, 0.06), "steel_worn", false)
	make.box(Vector3(-14.1, 1.4, -8.79), Vector3(0.12, 0.12, 0.03), "led", false)
	# Shelves on the lab side.
	for z in [-11.5, -9.0]:
		for x in [-11.65, -11.05]:
			make.box(Vector3(x, 1.1, z), Vector3(0.06, 2.2, 0.06), "steel_worn")
	for y in [0.3, 1.0, 1.7]:
		make.box(Vector3(-11.35, y, -10.25), Vector3(0.7, 0.05, 2.6), "steel_worn")
	# Water that comes in from the roof.
	for spec in [[Vector3(-17.0, 0.012, -7.0), Vector3(1.9, 0.004, 1.3), 0.3], [Vector3(-16.3, 0.014, -6.4), Vector3(1.2, 0.004, 1.1), 0.9]]:
		make.box(Vector3.ZERO, spec[1], "puddle", false, Transform3D(Basis(Vector3.UP, spec[2]), spec[0]))
	_papers(make, Vector2(-13.4, -1.8), 0.9, 5)
	room.add_child(_save(make.finish(), BUILDING + "service_fittings.scn").instantiate())
	_kit(room, "Prop_Pipe_Thick_Straight", Vector3(-16.4, 3.9, -9.9), 0, Vector3(90, 0, 0))
	_kit(room, "Prop_Fan_Big", Vector3(-13.6, 2.95, -11.75), 0, Vector3(90, 0, 0)).scale = Vector3.ONE * 0.75
	_kit(room, "Prop_Rail_4", Vector3(-12.95, 0, -7.7), 90)
	for y in [2.7, 3.5]:
		_kit(room, "Prop_Pipe_Thick_Straight", Vector3(-18.3, y, -10.0), 0)
		_kit(room, "Prop_Pipe_Thick_Straight", Vector3(-18.3, y, -6.0), 0)
	for x in [-16.8, -12.8]:
		_kit(room, "Prop_Pipe_Medium_Straight", Vector3(x, 4.7, -4.4), 90)
		_kit(room, "Prop_Pipe_Medium_Straight", Vector3(x, 4.7, -4.0), 90)
	for spec in [["Prop_Barrel_Small", Vector3(-11.35, 0.33, -11.0), 0.0], ["Prop_Barrel_Small", Vector3(-11.35, 0.33, -10.4), 70.0], ["Prop_Barrel_Small", Vector3(-11.35, 1.03, -9.5), 20.0], ["Prop_Barrel_Large", Vector3(-12.0, 0, -0.9), 0.0], ["Prop_Barrel_Large", Vector3(-12.7, 0, -1.3), 40.0], ["Prop_Barrel_Large", Vector3(-11.7, 0, -1.7), 90.0], ["Prop_Crate3", Vector3(-18.0, 0.5, -11.2), 12.0]]:
		_kit(room, spec[0], spec[1], spec[2])
	_kit(room, "Prop_ItemHolder", Vector3(-11.35, 1.03, -10.7), -90, Vector3.ZERO, false)
	_kit(room, "Decal_Warning", Vector3(-15.0, 1.6, -8.78), 0, Vector3(90, 0, 0), false).scale = Vector3.ONE * 0.6
	_kit(room, "Decal_Arrows", Vector3(-15.4, 0.02, -2.0), 180, Vector3.ZERO, false).scale = Vector3.ONE * 1.5
	_kit(room, "Prop_Cable", Vector3(-13.8, 0.02, -6.6), 60, Vector3.ZERO, false)
	_kit(room, "Prop_Light_Floor", Vector3(-17.6, 0, -8.4), 60)
	_light(room, Vector3(-17.0, 0.9, -8.0), Color(1.0, 0.3, 0.16), 2.0, 8.0)
	_kit(room, "Prop_Light_Wide", Vector3(-15.0, 4.95, -2.4), 0)
	_light(room, Vector3(-15.0, 4.2, -2.4), Color(1.0, 0.86, 0.66), 1.4, 7.0)


# --- world -------------------------------------------------------------------------------------

func _place_landmarks() -> void:
	var site := _group("Facility")
	var building := _facility().instantiate() as Node3D
	building.position = SITE
	_own(building, site)
	var outside := Node3D.new()
	outside.name = "Grounds"
	_own(outside, site)
	var make := Maker.new("Forecourt")
	for x in 3:
		for z in 2:
			var sink := _rng.randf_range(0.0, 0.05)
			make.box(Vector3(-4.4 + x * 4.4, -0.16 - sink, 2.2 + z * 4.4), Vector3(4.32, 0.46, 4.32), "concrete_worn", true, Transform3D(Basis(Vector3.RIGHT, _rng.randf_range(-0.008, 0.008)), Vector3.ZERO))
	var forecourt := _save(make.finish(), BUILDING + "forecourt.scn").instantiate() as Node3D
	forecourt.position = SITE + Vector3(0, -0.14, 13.95)
	_own(forecourt, outside)
	var fence := load("res://scenes/world/outpost/yard_fence_12.scn") as PackedScene
	for spec in [[Vector3(-14, 0, -122), 0.0, 0.0], [Vector3(-27, 0, -122), 3.0, 0.0], [Vector3(13, 0, -122), 0.0, 0.0], [Vector3(26.2, 0, -121.4), -9.0, 11.0]]:
		var section := fence.instantiate() as Node3D
		section.position = spec[0]
		section.rotation_degrees = Vector3(spec[2], spec[1], 0)
		_own(section, outside)
		section.name = "Fence%d" % section.get_index()
	for spec in [["Prop_Crate4", Vector3(9.4, 0.5, -133.4), 20.0, 0.0], ["Prop_Crate3", Vector3(10.8, 0.45, -132.6), 50.0, 0.0], ["Prop_Barrel_Large", Vector3(-8.6, 0, -134.4), 0.0, 0.0], ["Prop_Barrel_Large", Vector3(-9.6, 0.26, -133.2), 35.0, 90.0], ["Prop_Pipe_Thick_Straight", Vector3(-23.4, 0.26, -157.0), 8.0, 0.0], ["Prop_Pipe_Thick_Straight", Vector3(-24.1, 0.26, -156.4), 14.0, 0.0]]:
		_own(_kit(outside, spec[0], spec[1], spec[2], Vector3(spec[3], 0, 0)), outside)


func _own(node: Node, parent: Node) -> Node:
	if node.get_parent() == null:
		parent.add_child(node)
	node.owner = _root
	return node


func _build_scene_nodes() -> void:
	super()
	var camera := _root.get_node("OverviewCamera") as Camera3D
	camera.position = Vector3(24, 17, -112)
	camera.look_at(Vector3(-1, 1, -146))
	for marker: Node3D in _root.get_node("SpawnPoints").get_children():
		var at := Vector3(marker.position.x, 0, SPAWN.y)
		marker.position = Vector3(at.x, _ground(at) + 0.15, at.z)


func _place_props() -> void:
	_place_trees(64)
	_place_landmarks()
	# Interactive objects run code as soon as they are in the tree, so take the scene out first.
	root.remove_child(_root)
	for spec in [
		["storage_container", "ResearchLocker", Vector3(16.4, 0, -3.35), 0.0, {"entity_id": "research_locker", "prompt_text": "Open research locker", "model_path": KIT + "Prop_Chest.gltf"}],
		["production_station", "ServiceWorkbench", Vector3(-15.0, 0, -0.75), 180.0, {"entity_id": "service_workbench", "station_type": "workbench", "prompt_text": "Workbench"}],
	]:
		var node := (load("res://scenes/interact/%s.tscn" % spec[0]) as PackedScene).instantiate() as Node3D
		node.name = spec[1]
		node.position = SITE + spec[2]
		node.rotation_degrees.y = spec[3]
		for key: String in spec[4]:
			node.set(key, spec[4][key])
		_own(node, _root)
