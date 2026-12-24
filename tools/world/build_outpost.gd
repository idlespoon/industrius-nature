extends "res://tools/terrain/build_terrain_hill.gd"

## Creates the first version of scenes/world/outpost.tscn: an arrival outpost in the valley south of
## the terrain hill. Run once:
## godot --headless --path . --script res://tools/world/build_outpost.gd
## The saved scenes are the source of truth afterwards, so it refuses to overwrite without "-- --force".

const Maker = preload("res://tools/world/building_maker.gd")
const BUILDING_DIR := "res://scenes/world/outpost/"
const GRAVEL := 3
## The outpost is level at height 0 because player-built foundations only fit ground at 0.
const PAD_CENTER := Vector2(0, 84)
const PAD_HALF := Vector2(35, 26)
const FIELD := Rect2(8.5, 60.0, 23.0, 16.0)
const SPAWN := Vector2(0, 105)
const WORKSHOP := Vector2(-19.5, 80)
const STORE := Vector2(13.5, 85.5)
const SHELTER := Vector3(7.2, 0, 98.5)
const SHELTER_YAW := -110.0
## Gravel yards: around the workshop, in front of the store, and the arrival stop.
const YARDS: Array[Rect2] = [Rect2(-31, 63, 25, 31), Rect2(4, 79, 6, 13), Rect2(-4, 100, 8, 8)]
## Extra roads on top of the hill trail: points and half width.
const ROADS := [
	[[Vector2(0, 106), Vector2(1.2, 97), Vector2(0, 88), Vector2(-0.8, 78), Vector2(0.4, 68), Vector2(2.5, 57), Vector2(3.0, 46), Vector2(1.0, 37), Vector2(0, 30)], 2.6],
	[[Vector2(0, 80), Vector2(-6, 80)], 2.4],
	[[Vector2(0, 70), Vector2(5, 68.5), Vector2(9, 68)], 1.7],
	[[Vector2(0, 85.5), Vector2(6, 85.5)], 1.8],
]

var _roads: Array[Dictionary] = []


func _initialize() -> void:
	scene_path = "res://scenes/world/outpost.tscn"
	script_path = "res://scenes/world/outpost.gd"
	world_dir = "res://world/outpost"
	area = Rect2i(-64, -64, 128, 192)
	ground_textures["gravel"] = 0.62
	super()


func _prepare_trail() -> void:
	super()
	for road: Array in ROADS:
		var curve := Curve2D.new()
		var points: Array = road[0]
		for i in points.size():
			var tangent: Vector2 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
			curve.add_point(points[i], -tangent, tangent)
		var heights := PackedFloat32Array()
		var count := int(curve.get_baked_length()) + 1
		for i in count:
			var total := 0.0
			var weight := 0.0
			for j in range(maxi(i - 9, 0), mini(i + 10, count)):
				var at := curve.sample_baked(float(j))
				total += _wild_height(at.x, at.y) * (10.0 - absf(i - j))
				weight += 10.0 - absf(i - j)
			heights.append(total / weight)
		_roads.append({"curve": curve, "heights": heights, "half": float(road[1])})


## Distance is measured as if every road were as wide as the trail, so painting and shaping still fit.
func _trail_info(x: float, z: float) -> Vector2:
	var best := super(x, z)
	var at := Vector2(x, z)
	for road in _roads:
		var along: float = road.curve.get_closest_offset(at)
		var away: float = maxf(0.0, road.curve.sample_baked(along).distance_to(at) - road.half + TRAIL_HALF_WIDTH)
		if away < best.x:
			best = Vector2(away, road.heights[clampi(roundi(along), 0, road.heights.size() - 1)])
	return best


func _outside(at: Vector2, rect: Rect2) -> float:
	var away := (at - rect.get_center()).abs() - rect.size * 0.5
	return Vector2(maxf(away.x, 0), maxf(away.y, 0)).length() + minf(maxf(away.x, away.y), 0.0)


func _pad_distance(at: Vector2) -> float:
	return _outside(at, Rect2(PAD_CENTER - PAD_HALF, PAD_HALF * 2.0))


func _wild_height(x: float, z: float) -> float:
	var at := Vector2(x, z)
	# The hill keeps its shape; open rolling ground takes over south of it.
	var rolling := _noise.get_noise_2d(x, z) * 1.6 + 0.7
	rolling += 3.2 * exp(-0.5 * pow(at.distance_to(Vector2(-40, 52)) / 7.0, 2.0))
	rolling += 2.6 * exp(-0.5 * pow(at.distance_to(Vector2(38, 48)) / 8.0, 2.0))
	var h := rolling
	if z < 52.0:
		h = lerpf(super(x, z) - _rim(x, z), rolling, smoothstep(38.0, 52.0, z))
	return lerpf(0.0, h, smoothstep(0.0, 13.0, _pad_distance(at))) + _rim(x, z)


## A winding valley wall with rounded corners and an uneven crest.
func _rim(x: float, z: float) -> float:
	const CORNER := 24.0
	var q := (Vector2(x, z) - Vector2(0, 32)).abs() - Vector2(47, 79) + Vector2(CORNER, CORNER)
	var away := Vector2(maxf(q.x, 0), maxf(q.y, 0)).length() + minf(maxf(q.x, q.y), 0.0) - CORNER
	away += _noise.get_noise_2d(x * 0.55 + 210.0, z * 0.55) * 7.0 + _noise.get_noise_2d(x * 1.7 + 90.0, z * 1.7) * 2.0
	var crest := 14.0 + _noise.get_noise_2d(x * 0.7 - 80.0, z * 0.7) * 7.0
	return crest * smoothstep(0.0, 10.0, away)


func _height(x: float, z: float) -> float:
	# Exactly level inside the outpost, roads included.
	return super(x, z) * smoothstep(0.0, 4.0, _pad_distance(Vector2(x, z)))


func _gravel(x: float, z: float) -> float:
	var nearest := INF
	for yard in YARDS:
		nearest = minf(nearest, _outside(Vector2(x, z), yard))
	return 1.0 - smoothstep(-1.0, 1.6, nearest + _noise.get_noise_2d(x * 5.0, z * 5.0) * 1.8)


func _paint() -> void:
	super()
	var data := _terrain.data
	for z in range(PAD_CENTER.y - PAD_HALF.y - 6, PAD_CENTER.y + PAD_HALF.y + 6):
		for x in range(-PAD_HALF.x - 6, PAD_HALF.x + 6):
			var weight := _gravel(x, z)
			if weight < 0.04:
				continue
			var at := Vector3(x, 0, z)
			var on_road := _trail_info(x, z).x < TRAIL_HALF_WIDTH + 0.6
			data.set_control_auto(at, false)
			data.set_control_base_id(at, DIRT if on_road else GRASS)
			data.set_control_overlay_id(at, GRAVEL)
			data.set_control_blend(at, weight * (0.55 if on_road else 1.0))
	data.update_maps(Terrain3DRegion.TYPE_MAX, true, true)


func _built_up(at: Vector2, margin: float) -> bool:
	return _outside(at, Rect2(WORKSHOP - Vector2(6, 9), Vector2(12, 18))) < margin or _outside(at, Rect2(STORE - Vector2(4.5, 5.5), Vector2(9, 11))) < margin or _outside(at, FIELD) < margin


func _floored(at: Vector3) -> bool:
	# Tufts reach about 0.4 m past their centre.
	var in_shelter := Transform3D(Basis(Vector3.UP, deg_to_rad(SHELTER_YAW)), SHELTER).affine_inverse() * at
	return _outside(Vector2(in_shelter.x, in_shelter.z), Rect2(-2.6, -2.1, 5.2, 4.2)) < 0.45


func _open_spot(margin: float, max_slope: float) -> Vector3:
	for _try in 80:
		var x := _rng.randf_range(-54, 54)
		var z := _rng.randf_range(-54, 117)
		var spot := Vector2(x, z)
		if _trail_info(x, z).x < margin or _gravel(x, z) > 0.05 or _built_up(spot, minf(margin, 1.0)):
			continue
		# Trees use the widest margin and stay outside the outpost.
		if margin >= 3.0 and _pad_distance(spot) < 0.5:
			continue
		var at := Vector3(x, 0, z)
		if rad_to_deg(_terrain.data.get_normal(at).angle_to(Vector3.UP)) > max_slope:
			continue
		at.y = _ground(at)
		return at
	return Vector3.INF


# --- buildings ---------------------------------------------------------------------------------

func _save_building(building: Node3D) -> PackedScene:
	for child in building.find_children("*", "", true, false):
		child.owner = building
	var packed := PackedScene.new()
	packed.pack(building)
	var path := BUILDING_DIR + building.name.to_snake_case() + ".scn"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BUILDING_DIR))
	ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS)
	building.free()
	return load(path)


## Rusted steel workshop, 16 x 10 m, front towards +Z: a garage bay, a door and a side office.
func _workshop() -> PackedScene:
	var make := Maker.new("Workshop")
	var w := 8.0
	var d := 5.0
	var eaves := 4.2
	make.box(Vector3(0, -0.11, 0), Vector3(16.9, 0.38, 10.9), "concrete")
	var front := [
		{"at": 4.4, "width": 4.4, "bottom": 0.0, "top": 3.4, "kind": "open"},
		{"at": 9.2, "width": 1.4, "bottom": 0.0, "top": 2.35, "kind": "open"},
		{"at": 13.7, "width": 2.4, "bottom": 1.1, "top": 2.5, "kind": "window"},
	]
	var back := [
		{"at": 2.4, "width": 1.8, "bottom": 1.2, "top": 2.5, "kind": "window"},
		{"at": 7.2, "width": 2.6, "bottom": 1.9, "top": 3.1, "kind": "window"},
		{"at": 11.8, "width": 2.6, "bottom": 1.9, "top": 3.1, "kind": "window"},
	]
	var side := [{"at": 5.0, "width": 2.6, "bottom": 1.2, "top": 2.6, "kind": "window"}]
	for run in [[Vector2(-w, d), Vector2(w, d), front], [Vector2(w, -d), Vector2(-w, -d), back], [Vector2(w, d), Vector2(w, -d), side], [Vector2(-w, -d), Vector2(-w, d), side]]:
		make.wall(run[0], run[1], 0.08, eaves - 0.08, "metal_green", "metal_roof", run[2])
		make.wall(run[0], run[1], 0.08, 0.6, "concrete", "concrete", run[2], 0.32, false, false)
	make.gable(Vector2(w, d), Vector2(w, -d), eaves, 2.2, "metal_green", "metal_roof")
	make.gable(Vector2(-w, -d), Vector2(-w, d), eaves, 2.2, "metal_green", "metal_roof")
	make.pitched_roof(16.0, 10.0, eaves, 2.2, 0.55, "metal_roof", "planks")
	for corner in [Vector2(-w, -d), Vector2(w, -d), Vector2(-w, d), Vector2(w, d)]:
		make.box(Vector3(corner.x, eaves * 0.5, corner.y), Vector3(0.36, eaves, 0.36), "steel")
	# Office partition, with a doorway.
	make.wall(Vector2(3.4, 4.9), Vector2(3.4, -4.9), 0.08, 3.1, "planks", "planks", [{"at": 5.4, "width": 1.4, "bottom": 0.0, "top": 2.3, "kind": "open"}], 0.14)
	# Roof trusses.
	for x in [-4.6, -1.0, 3.4]:
		make.box(Vector3(x, eaves - 0.1, 0), Vector3(0.18, 0.24, 9.8), "steel")
		make.box(Vector3(x, eaves + 1.0, 0), Vector3(0.14, 2.0, 0.14), "steel", false)
	# Rolled-up garage shutter and a stove pipe above the furnace.
	make.box(Vector3(-3.6, 3.72, 4.72), Vector3(4.6, 0.46, 0.4), "metal_roof", false)
	make.box(Vector3(-6.2, 4.6, -3.7), Vector3(0.36, 5.2, 0.36), "steel", false)
	make.box(Vector3(-6.2, 7.25, -3.7), Vector3(0.6, 0.12, 0.6), "steel", false)
	make.lamp(Vector3(-4.6, 3.75, -0.5), 9.0)
	make.lamp(Vector3(0.6, 3.75, -0.5), 9.0)
	make.lamp(Vector3(5.7, 3.0, 0.0), 6.5, 0.9)
	make.sign_board("WORKSHOP", Transform3D(Basis.IDENTITY, Vector3(2.0, 3.3, d + 0.2)), 4.2, 0.8)
	return _save_building(make.finish())


## Brick store and bank, 10 x 7.5 m, front towards +Z, flat roof with a parapet.
func _store() -> PackedScene:
	var make := Maker.new("Store")
	var w := 5.0
	var d := 3.75
	var top := 3.5
	make.box(Vector3(0, -0.11, 0), Vector3(10.7, 0.38, 8.2), "concrete")
	make.box(Vector3(0, 0.085, 0), Vector3(9.8, 0.03, 7.3), "planks")
	var front := [
		{"at": 2.6, "width": 2.6, "bottom": 0.95, "top": 2.45, "kind": "window"},
		{"at": 5.6, "width": 1.5, "bottom": 0.0, "top": 2.4, "kind": "open"},
		{"at": 8.2, "width": 1.8, "bottom": 0.95, "top": 2.45, "kind": "window"},
	]
	var side := [{"at": 3.75, "width": 1.8, "bottom": 1.1, "top": 2.45, "kind": "window"}]
	for run in [[Vector2(-w, d), Vector2(w, d), front], [Vector2(w, -d), Vector2(-w, -d), []], [Vector2(w, d), Vector2(w, -d), side], [Vector2(-w, -d), Vector2(-w, d), side]]:
		make.wall(run[0], run[1], 0.08, top + 0.55, "brick", "brick", run[2])
	make.box(Vector3(0, top + 0.05, 0), Vector3(9.8, 0.16, 7.3), "concrete")
	for x in [-3.0, 0.0, 3.0]:
		make.box(Vector3(x, top - 0.14, 0), Vector3(0.2, 0.22, 7.3), "planks", false)
	for z in [-d, d]:
		make.box(Vector3(0, top + 0.68, z), Vector3(10.4, 0.12, 0.42), "trim", false)
	for x in [-w, w]:
		make.box(Vector3(x, top + 0.68, 0), Vector3(0.42, 0.12, 7.9), "trim", false)
	# Awning over the entrance.
	make.box(Vector3.ZERO, Vector3(8.6, 0.06, 1.5), "metal_roof", false, Transform3D(Basis(Vector3.RIGHT, 0.32), Vector3(0, 2.86, d + 0.8)))
	for x in [-4.1, 4.1]:
		make.box(Vector3(x, 1.38, d + 1.42), Vector3(0.1, 2.6, 0.1), "steel")
	# Counter that separates the banker.
	make.box(Vector3(1.9, 0.6, -0.9), Vector3(3.4, 1.02, 0.6), "planks")
	make.box(Vector3(1.9, 1.14, -0.9), Vector3(3.6, 0.07, 0.76), "steel", false)
	make.lamp(Vector3(-2.4, 3.1, 0.4), 7.0)
	make.lamp(Vector3(2.2, 3.1, 0.4), 7.0)
	make.sign_board("STORE & BANK", Transform3D(Basis.IDENTITY, Vector3(0.4, 3.35, d + 0.2)), 4.2)
	return _save_building(make.finish())


## Open shelter where new players meet the quartermaster, 5 x 4 m, front towards +Z.
func _shelter() -> PackedScene:
	var make := Maker.new("Shelter")
	make.box(Vector3(0, -0.05, 0), Vector3(5.2, 0.3, 4.2), "planks")
	for x in [-2.35, 2.35]:
		for z in [-1.85, 1.85]:
			make.box(Vector3(x, 1.35, z), Vector3(0.18, 2.5, 0.18), "planks")
	make.wall(Vector2(2.35, -1.9), Vector2(-2.35, -1.9), 0.1, 2.5, "metal_green", "planks", [], 0.1)
	make.gable(Vector2(2.4, 1.95), Vector2(2.4, -1.95), 2.6, 0.9, "planks", "planks")
	make.gable(Vector2(-2.4, -1.95), Vector2(-2.4, 1.95), 2.6, 0.9, "planks", "planks")
	make.pitched_roof(4.9, 3.9, 2.6, 0.9, 0.4, "metal_roof", "planks")
	make.sign_board("ARRIVALS", Transform3D(Basis.IDENTITY, Vector3(0, 2.45, 2.0)), 2.6, 0.5)
	return _save_building(make.finish())


func _gate() -> PackedScene:
	var make := Maker.new("Gate")
	for x in [-4.2, 4.2]:
		make.box(Vector3(x, 0.35, 0), Vector3(1.0, 1.0, 1.0), "concrete")
		make.box(Vector3(x, 2.9, 0), Vector3(0.34, 5.0, 0.34), "steel")
	make.box(Vector3(0, 5.2, 0), Vector3(9.4, 0.22, 0.3), "steel")
	make.box(Vector3(0, 4.2, 0), Vector3(8.6, 0.16, 0.22), "steel")
	make.sign_board("FRONTIER OUTPOST", Transform3D(Basis.IDENTITY, Vector3(0, 4.7, 0.18)), 6.6, 0.8)
	return _save_building(make.finish())


func _yard_fence(length: float) -> PackedScene:
	var make := Maker.new("YardFence%d" % int(length))
	make.wall(Vector2(-length * 0.5, 0), Vector2(length * 0.5, 0), 0.0, 2.1, "metal_roof", "metal_roof", [], 0.08)
	for i in int(length / 3.0) + 1:
		make.box(Vector3(-length * 0.5 + i * length / int(length / 3.0), 1.1, 0), Vector3(0.16, 2.4, 0.16), "steel", false)
	return _save_building(make.finish())


func _street_light() -> PackedScene:
	var make := Maker.new("StreetLight")
	make.box(Vector3(0, 0.2, 0), Vector3(0.42, 0.5, 0.42), "concrete")
	make.box(Vector3(0, 2.6, 0), Vector3(0.14, 4.8, 0.14), "steel")
	make.box(Vector3(0, 4.95, 0.7), Vector3(0.1, 0.1, 1.5), "steel", false)
	make.box(Vector3(0, 4.88, 1.35), Vector3(0.28, 0.1, 0.55), "lamp", false)
	return _save_building(make.finish())


# --- placing -----------------------------------------------------------------------------------

func _put(parent: Node3D, scene: PackedScene, label: String, at: Vector3, yaw: float) -> Node3D:
	var node := scene.instantiate() as Node3D
	node.name = label
	node.position = at
	node.rotation_degrees.y = yaw
	return _own(node, parent) as Node3D


func _bounds(node: Node3D, at := Transform3D.IDENTITY) -> AABB:
	var total := AABB()
	if node is MeshInstance3D:
		total = at * (node as MeshInstance3D).mesh.get_aabb()
	for child in node.get_children():
		if child is Node3D:
			var part := _bounds(child, at * child.transform)
			if part.size != Vector3.ZERO:
				total = part if total.size == Vector3.ZERO else total.merge(part)
	return total


## Places a model at its true proportions, standing on `at`, with a box collider unless solid is false.
func _prop(parent: Node3D, label: String, path: String, at: Vector3, scale_by: float, yaw := 0.0, solid := true) -> void:
	var holder: Node3D = StaticBody3D.new() if solid else Node3D.new()
	holder.name = label
	holder.position = at
	holder.rotation_degrees.y = yaw
	_own(holder, parent)
	var model := (load("res://art/" + path + ".glb") as PackedScene).instantiate() as Node3D
	model.name = "Model"
	if PropColors.apply(model):
		_root.set_editable_instance(model, true)
	var size := _bounds(model, model.transform)
	model.scale *= scale_by
	var middle := size.get_center() * scale_by
	model.position = model.position * scale_by - Vector3(middle.x, size.position.y * scale_by, middle.z)
	_own(model, holder)
	if solid:
		holder.collision_layer = 1
		holder.collision_mask = 0
		var shape := BoxShape3D.new()
		shape.size = size.size * scale_by
		var collision := CollisionShape3D.new()
		collision.name = "Collision"
		collision.shape = shape
		collision.position.y = shape.size.y * 0.5
		_own(collision, holder)


func _build_scene_nodes() -> void:
	super()
	_root.get_node("OverviewCamera").position = Vector3(6, 24, 122)
	_root.get_node("OverviewCamera").look_at(Vector3(-2, 0, 74))
	for marker: Node3D in _root.get_node("SpawnPoints").get_children():
		marker.position = Vector3(marker.position.x, 0.15, SPAWN.y)


func _place_props() -> void:
	var town := _group("Outpost")
	# _place_props() of the hill adds trees, rocks and the summit camp.
	super()
	var workshop := _put(town, _workshop(), "Workshop", Vector3(WORKSHOP.x, 0, WORKSHOP.y), 90)
	var store := _put(town, _store(), "Store", Vector3(STORE.x, 0, STORE.y), -90)
	var shelter := _put(town, _shelter(), "Shelter", SHELTER, SHELTER_YAW)
	_put(town, _gate(), "Gate", Vector3(1.0, 0, 95.5), 4)
	var fence := _yard_fence(12.0)
	for i in 2:
		_put(town, fence, "YardFenceWest%d" % (i + 1), Vector3(-32.0, 0, 70.0 + i * 13.0), 90)
	_put(town, fence, "YardFenceNorth", Vector3(-25.5, 0, 62.4), 0)
	var light := _street_light()
	for spec in [[Vector2(-4.4, 88.5), 90], [Vector2(4.6, 78.0), -90], [Vector2(-5.2, 72.0), 90], [Vector2(5.0, 91.5), -90]]:
		_put(town, light, "StreetLight%d" % (town.get_child_count()), Vector3(spec[0].x, 0, spec[0].y), spec[1])
	_dress_yard(town)
	_dress_inside(town, workshop, store, shelter)
	_dress_field(town)
	# Interactive objects run code as soon as they are in the tree, so take the scene out first.
	root.remove_child(_root)
	_add_gameplay(workshop, store, shelter)


func _dress_yard(town: Node3D) -> void:
	var yard := Node3D.new()
	yard.name = "Yard"
	_own(yard, town)
	_prop(yard, "WaterTower", "world/industrial/water-tower", Vector3(-27.6, 0, 66.5), 4.6, 20)
	_prop(yard, "FuelTank", "world/industrial/detail-tank", Vector3(-28.8, 0, 92.0), 4.6, 90)
	_prop(yard, "ContainerRed", "world/industrial/shipping-container-a", Vector3(-20.2, 0, 65.2), 7.0, 90)
	_prop(yard, "ContainerGreen", "world/industrial/shipping-container-c", Vector3(-27.6, 0, 74.8), 7.0, 4)
	_prop(yard, "Truck", "world/vehicles/truck-flat", Vector3(-8.6, 0, 67.6), 2.0, 160)
	_prop(yard, "Loader", "world/vehicles/tractor-shovel", Vector3(-10.4, 0, 91.6), 1.7, 65)
	_prop(yard, "PipeStackA", "world/factory/pipe-large-long", Vector3(-29.6, 0, 82.0), 0.9, 90)
	_prop(yard, "PipeStackB", "world/factory/pipe-large-long", Vector3(-28.4, 0, 82.3), 0.9, 84)
	_prop(yard, "Hopper", "world/factory/hopper-high-square", Vector3(-22.6, 0, 91.8), 1.9, 0)
	for spec in [["TireA", Vector3(-11.4, 0, 70.4)], ["TireB", Vector3(-10.6, 0, 71.0)]]:
		_prop(yard, spec[0], "world/vehicles/debris-tire", spec[1], 1.5, _rng.randf() * 90.0)
	for spec in [[-11.6, 88.6, 0.0], [-12.4, 89.2, 0.4], [-25.0, 65.2, 0.2]]:
		_prop(yard, "Barrel%d" % yard.get_child_count(), "props/survival/barrel", Vector3(spec[0], 0, spec[1]), 2.7, spec[2] * 90.0)
	_prop(yard, "BarrelOpen", "props/survival/barrel-open", Vector3(-24.4, 0, 66.2), 2.7)
	_prop(yard, "PlanksA", "props/survival/resource-planks", Vector3(-25.2, 0, 71.0), 3.4, 12)
	_prop(yard, "PlanksB", "props/survival/resource-planks", Vector3(-7.4, 0, 72.6), 3.4, 80)
	for spec in [["ConeA", Vector3(-5.6, 0, 65.0)], ["ConeB", Vector3(-5.9, 0, 70.0)], ["ConeC", Vector3(-7.6, 0, 93.4)]]:
		_prop(yard, spec[0], "world/factory/cone", spec[1], 2.2, 0, false)
	_prop(yard, "Scrap", "world/vehicles/debris-plate-a", Vector3(-24.6, 0, 88.6), 1.6, 30, false)


## Furniture and machines, in building coordinates (front is +Z).
func _dress_inside(town: Node3D, workshop: Node3D, store: Node3D, shelter: Node3D) -> void:
	var inside := Node3D.new()
	inside.name = "Interiors"
	_own(inside, town)
	for spec in [
		[workshop, "Conveyor", "world/factory/conveyor-long", Vector3(-6.6, 0.08, 1.2), 1.5, 90.0],
		[workshop, "RobotArm", "world/factory/robot-arm-a", Vector3(-6.9, 0.08, -1.4), 0.75, 120.0],
		[workshop, "WorkshopBarrel", "props/survival/barrel", Vector3(2.6, 0.08, -4.2), 2.6, 0.0],
		[workshop, "WorkshopBox", "props/survival/box-large", Vector3(2.6, 0.08, -3.0), 3.0, 0.0],
		[workshop, "ToolShelf", "props/furniture/bookcaseClosedWide", Vector3(2.9, 0.08, 3.6), 2.2, -90.0],
		[workshop, "OfficeDesk", "props/furniture/desk", Vector3(5.8, 0.08, 3.6), 2.1, 180.0],
		[workshop, "OfficeChair", "props/furniture/chairDesk", Vector3(5.8, 0.08, 2.5), 1.6, 0.0],
		[workshop, "OfficeShelf", "props/furniture/bookcaseOpen", Vector3(7.5, 0.08, -2.6), 2.2, -90.0],
		[workshop, "Bunk", "props/furniture/bedBunk", Vector3(6.6, 0.08, -4.2), 1.9, 90.0],
		[store, "ShelfA", "props/furniture/bookcaseOpen", Vector3(-4.55, 0.1, -1.8), 2.2, 90.0],
		[store, "ShelfB", "props/furniture/bookcaseOpen", Vector3(-4.55, 0.1, 1.9), 2.2, 90.0],
		[store, "ShelfC", "props/furniture/bookcaseClosedWide", Vector3(-2.6, 0.1, -3.3), 2.2, 0.0],
		[store, "StoreBox", "props/survival/box", Vector3(-3.6, 0.1, 3.0), 2.8, 15.0],
		[store, "StoreBarrel", "props/survival/barrel", Vector3(4.4, 0.1, 3.1), 2.6, 0.0],
		[shelter, "ShelterTable", "props/furniture/table", Vector3(-1.4, 0.1, -1.0), 2.0, 0.0],
		[shelter, "ShelterBox", "props/survival/box-large", Vector3(1.9, 0.1, -1.2), 2.8, 90.0],
		[shelter, "Bedroll", "props/survival/bedroll-packed", Vector3(1.0, 0.1, -1.4), 2.6, 20.0],
	]:
		var place: Vector3 = spec[0].transform * (spec[3] as Vector3)
		_prop(inside, spec[1], spec[2], place, spec[4], spec[0].rotation_degrees.y + spec[5])
	var desk: Vector3 = workshop.transform * Vector3(5.8, 0.88, 3.7)
	_prop(inside, "Computer", "props/furniture/computerScreen", desk, 1.8, workshop.rotation_degrees.y + 180.0, false)


func _dress_field(town: Node3D) -> void:
	var field := Node3D.new()
	field.name = "BuildingField"
	_own(field, town)
	# Open on the road side; fence sections along the other three.
	var spots := []
	for i in 16:
		spots.append([Vector2(FIELD.position.x + 0.7 + i * 1.45, FIELD.position.y - 0.4), 0.0])
	for i in 11:
		spots.append([Vector2(FIELD.end.x + 0.6, FIELD.position.y + 0.4 + i * 1.45), 90.0])
	for i in 9:
		spots.append([Vector2(FIELD.end.x - 0.5 - i * 1.45, FIELD.end.y + 0.4), 0.0])
	for i in spots.size():
		_prop(field, "Fence%02d" % (i + 1), "props/survival/fence", Vector3(spots[i][0].x, 0, spots[i][0].y), 2.9, spots[i][1])
	_prop(field, "Logs", "props/survival/tree-log", Vector3(28.8, 0, 78.2), 2.6, 70)
	_prop(field, "Planks", "props/survival/resource-planks", Vector3(26.0, 0, 78.4), 3.4, 0)


func _interactive(parent: Node3D, scene: String, label: String, at: Vector3, yaw := 0.0, values := {}) -> void:
	var node := (load("res://scenes/" + scene + ".tscn") as PackedScene).instantiate() as Node3D
	node.name = label
	node.position = at
	node.rotation_degrees.y = yaw
	for key: String in values:
		node.set(key, values[key])
	_own(node, parent)


func _scripted(parent: Node3D, base: Node3D, script: String, label: String, at: Vector3, values: Dictionary) -> void:
	base.set_script(load(script))
	base.name = label
	base.position = at
	for key: String in values:
		base.set(key, values[key])
	_own(base, parent)


func _add_gameplay(workshop: Node3D, store: Node3D, shelter: Node3D) -> void:
	var production := _group("Production")
	for spec in [["Furnace", "furnace", "Furnace", -6.2, -3.7], ["Workbench", "workbench", "Workbench", -3.0, -4.1], ["Fabricator", "fabricator", "Mechanical Fabricator", 0.0, -4.0]]:
		_interactive(production, "interact/production_station", spec[0], workshop.transform * Vector3(spec[3], 0.08, spec[4]), 90.0, {"entity_id": str(spec[0]).to_lower(), "station_type": spec[1], "prompt_text": spec[2]})
	_interactive(production, "interact/generator_project", "GeneratorProject", Vector3(-16.6, 0, 91.8))
	_interactive(_root, "interact/storage_container", "SupplyCrate", store.transform * Vector3(-1.0, 0.1, -3.1), -90.0, {"entity_id": "SupplyCrate"})
	_interactive(_root, "interact/shipping_container", "ShippingContainer", Vector3(-14.4, 0, 66.6), 0.0, {"entity_id": "ShippingContainer"})
	_interactive(_root, "interact/bank_vault", "BankVault", store.transform * Vector3(3.9, 0.1, -3.0), -90.0)
	var settlement := _group("Settlement")
	_interactive(settlement, "interact/settlement_project", "OutpostProject", Vector3(9.4, 0, 65.4), 90.0, {"zone_center": Vector3(FIELD.get_center().x, 0, FIELD.get_center().y), "zone_half": Vector3(FIELD.size.x * 0.5, 6, FIELD.size.y * 0.5)})
	_interactive(settlement, "interact/storage_container", "ProjectCrate", Vector3(9.4, 0, 71.4), 90.0, {"entity_id": "outpost_stores", "prompt_text": "Open project stores", "grid_width": 12, "grid_height": 12})
	_group("Buildings").add_to_group("building_host", true)
	_add_spawner("BuildingSpawner", "res://net/building_spawner.gd", "../../Buildings", 0)
	var people := _group("TownNpcs")
	for spec in [
		["Mara", "quartermaster", "choices", "regular_female", "fair", "female_bob", shelter.transform * Vector3(0.0, 0.1, 0.3), false],
		["Bram", "surveyor", "pages", "regular_male", "dark", "none", Vector3(7.6, 0, 73.6), false],
		["Iris", "banker", "topics", "regular_female", "dark", "female_long", store.transform * Vector3(1.9, 0.1, -1.8), true],
	]:
		_scripted(people, Node3D.new(), "res://scenes/npc/town_npc.gd", spec[0], spec[6], {"display_name": spec[0], "npc_id": spec[1], "dialogue_style": spec[2], "model_id": spec[3], "skin_id": spec[4], "hair_id": spec[5], "opens_bank": spec[7]})
	var resources := _group("Resources")
	var spots := [
		["tree", -38, 82], ["tree", -41, 90], ["tree", -39, 73], ["tree", 38, 88], ["tree", 36, 98], ["tree", 12, 44], ["tree", -9, 47],
		["rock", -7, 40], ["rock", 39, 72], ["iron_deposit", 24, 38], ["iron_deposit", 41, 60], ["copper_deposit", -29, 42], ["copper_deposit", -42, 62],
		["scrap_pile", -24.4, 90.2], ["scrap_pile", -29.4, 78.6],
	]
	for i in spots.size():
		var at := Vector3(spots[i][1], 0, spots[i][2])
		at.y = _ground(at)
		_interactive(resources, "world/resource_node", "Resource_%s_%d" % [spots[i][0], i], at, 0.0, {"resource_id": spots[i][0]})
	var enemies := _group("Enemies")
	for spec in [["Wildlife", 0, Vector3(-30, 0, 24)], ["Scavenger", 1, Vector3(31, 0, 30)]]:
		var at: Vector3 = spec[2]
		at.y = _ground(at) + 0.2
		_scripted(enemies, CharacterBody3D.new(), "res://scenes/enemies/enemy.gd", spec[0], at, {"kind": spec[1]})
