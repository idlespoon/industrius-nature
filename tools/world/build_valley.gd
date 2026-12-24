extends SceneTree

## Joins the saved outpost and facility worlds into scenes/world/valley.tscn, cutting a pass through
## the mountains between them. Run:
## godot --headless --path . --script res://tools/world/build_valley.gd
## It reads the two saved worlds, so edits made to them are carried over. It replaces the joined world,
## so it refuses to overwrite one without "-- --force".

const Maker = preload("res://tools/world/building_maker.gd")
const SCENE := "res://scenes/world/valley.tscn"
const SOUTH := "res://scenes/world/outpost.tscn"
const NORTH := "res://scenes/world/facility.tscn"
const DATA := "res://world/valley/data"
## The two worlds meet here.
const SEAM := -64
const ROAD: Array[Vector2] = [
	Vector2(-7, 6), Vector2(-9.5, -6), Vector2(-13, -18), Vector2(-16, -32), Vector2(-14, -45), Vector2(-7, -57), Vector2(-1.5, -69), Vector2(0, -80), Vector2(0, -88),
]
const HALF_WIDTH := 2.3
## Distance from the road at which the mountains are back to their full height.
const PASS_REACH := 14.0
const EDITED := Rect2i(-40, -92, 64, 102)
const GRASS := 0
const DIRT := 2

var _road := Curve2D.new()
var _road_height := PackedFloat32Array()
var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _terrain: Terrain3D
var _root: Node3D


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if ResourceLoader.exists(SCENE) and not OS.get_cmdline_user_args().has("--force"):
		push_error("%s exists. Pass -- --force to replace it and lose any hand edits." % SCENE)
		quit(1)
		return
	_rng.seed = 11
	_noise.seed = 7
	_noise.frequency = 0.035
	_copy_ground()
	_root = _open(SOUTH)
	_root.name = "Valley"
	_terrain = _root.get_node("Terrain3D")
	# Off while editing, so nothing in the scene starts running.
	_terrain.owner = null
	_root.remove_child(_terrain)
	_terrain.data_directory = DATA
	root.add_child(_terrain)
	await process_frame
	_shape()
	_paint()
	_fix_grass()
	_terrain.data.save_directory(DATA)
	_bring_north()
	_settle_props()
	_add_signs()
	root.remove_child(_terrain)
	_root.add_child(_terrain)
	_terrain.owner = _root
	_root.set_script(load("res://scenes/world/valley.gd"))
	_root.set("play_bounds", AABB(Vector3(-55, -4, -184), Vector3(110, 44, 304)))
	var packed := PackedScene.new()
	var err := packed.pack(_root)
	if err == OK:
		err = ResourceSaver.save(packed, SCENE)
	print("saved ", SCENE, " ", error_string(err), " regions ", _terrain.data.get_region_count())
	quit(0 if err == OK else 1)


func _open(path: String) -> Node3D:
	return (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_MAIN) as Node3D


func _copy_ground() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DATA))
	for old in DirAccess.get_files_at(DATA):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DATA.path_join(old)))
	for source: String in ["res://world/outpost/data", "res://world/facility/data"]:
		for file in DirAccess.get_files_at(source):
			DirAccess.copy_absolute(ProjectSettings.globalize_path(source.path_join(file)), ProjectSettings.globalize_path(DATA.path_join(file)))


# --- ground ------------------------------------------------------------------------------------

func _pixel(x: int, z: int) -> float:
	return _terrain.data.get_pixel(Terrain3DRegion.TYPE_HEIGHT, Vector3(x, 0, z)).r


func _ground(x: float, z: float) -> float:
	var left := floori(x)
	var top := floori(z)
	return lerpf(lerpf(_pixel(left, top), _pixel(left + 1, top), x - left), lerpf(_pixel(left, top + 1), _pixel(left + 1, top + 1), x - left), z - top)


func _shape() -> void:
	for i in ROAD.size():
		var tangent := (ROAD[mini(i + 1, ROAD.size() - 1)] - ROAD[maxi(i - 1, 0)]) / 6.0
		_road.add_point(ROAD[i], -tangent, tangent)
	# Even out the step where the two worlds touch.
	for x in range(-64, 64):
		var step := _pixel(x, SEAM) - _pixel(x, SEAM - 1)
		for away in 12:
			var share := step * 0.5 * (1.0 - away / 12.0)
			_set_height(x, SEAM + away, _pixel(x, SEAM + away) - share)
			_set_height(x, SEAM - 1 - away, _pixel(x, SEAM - 1 - away) + share)
	# The road follows the open ground at both ends and climbs steadily over the pass between them.
	var count := int(_road.get_baked_length()) + 1
	var raw := PackedFloat32Array()
	for i in count:
		var at := _road.sample_baked(i)
		raw.append(_ground(at.x, at.y))
	var first := 0
	var last := count - 1
	for i in count:
		var z := _road.sample_baked(i).y
		if z > -40.0:
			first = i
		if z > -84.0:
			last = i
	for i in range(first, last + 1):
		var along := float(i - first) / (last - first)
		raw[i] = lerpf(raw[first], raw[last], along) + sin(along * PI) * 2.6
	for i in count:
		var total := 0.0
		var weight := 0.0
		for j in range(maxi(i - 7, 0), mini(i + 8, count)):
			total += raw[j] * (8.0 - absf(i - j))
			weight += 8.0 - absf(i - j)
		_road_height.append(lerpf(raw[i], total / weight, smoothstep(0.0, 8.0, minf(i, count - 1 - i))))
	var heights := {}
	for z in range(EDITED.position.y, EDITED.end.y):
		for x in range(EDITED.position.x, EDITED.end.x):
			var info := _road_info(x, z)
			var now := _pixel(x, z)
			# Wide cut through the mountains, but only a narrow shoulder across open ground.
			var deep := smoothstep(1.0, 6.0, now - info.y)
			var reach := lerpf(HALF_WIDTH + 4.0, PASS_REACH + _noise.get_noise_2d(x * 1.6, z * 1.6) * 7.0, deep)
			var shoulder := smoothstep(HALF_WIDTH + 0.3, reach, info.x)
			var rough := _noise.get_noise_2d(x * 2.2 + 40.0, z * 2.2) * 2.4 * smoothstep(0.1, 0.5, shoulder) * (1.0 - shoulder) * deep
			heights[Vector2i(x, z)] = lerpf(info.y, now, shoulder * shoulder * (3.0 - 2.0 * shoulder)) + rough
	for at: Vector2i in heights:
		_set_height(at.x, at.y, heights[at])
	_terrain.data.update_maps(Terrain3DRegion.TYPE_HEIGHT, true, false)


func _set_height(x: int, z: int, height: float) -> void:
	_terrain.data.set_pixel(Terrain3DRegion.TYPE_HEIGHT, Vector3(x, 0, z), Color(height, 0, 0))


## Distance to the road, and the road's height there.
func _road_info(x: float, z: float) -> Vector2:
	var along := _road.get_closest_offset(Vector2(x, z))
	return Vector2(_road.sample_baked(along).distance_to(Vector2(x, z)), _road_height[clampi(roundi(along), 0, _road_height.size() - 1)])


func _paint() -> void:
	var data := _terrain.data
	for z in range(EDITED.position.y, EDITED.end.y):
		for x in range(EDITED.position.x, EDITED.end.x):
			var worn := 1.0 - smoothstep(HALF_WIDTH - 0.7, HALF_WIDTH + 1.2, _road_info(x, z).x + _noise.get_noise_2d(x * 5.0, z * 5.0) * 0.8)
			if worn < 0.05:
				continue
			var at := Vector3(x, 0, z)
			data.set_control_auto(at, false)
			data.set_control_base_id(at, GRASS)
			data.set_control_overlay_id(at, DIRT)
			data.set_control_blend(at, maxf(worn, data.get_control_blend(at) if data.get_control_overlay_id(at) == DIRT else 0.0))
	data.update_maps(Terrain3DRegion.TYPE_MAX, true, true)


func _steep(at: Vector3) -> bool:
	return rad_to_deg(_terrain.data.get_normal(at).angle_to(Vector3.UP)) > 27.0


## Clears grass off the new road, sets the rest back on the ground and seeds the floor of the pass.
func _fix_grass() -> void:
	for region: Terrain3DRegion in _terrain.data.get_regions_active():
		var corner := Vector3(region.location.x, 0, region.location.y) * 64.0
		var patches: Dictionary = region.instances
		for id: int in patches:
			for cell: Vector2i in patches[id]:
				var content: Array = patches[id][cell]
				var kept: Array[Transform3D] = []
				var colors := PackedColorArray()
				for i in content[0].size():
					var spot: Transform3D = content[0][i]
					var at := corner + spot.origin
					if EDITED.has_point(Vector2i(floori(at.x), floori(at.z))):
						if _road_info(at.x, at.z).x < HALF_WIDTH + 0.4 or _steep(at):
							continue
						spot.origin.y = _ground(at.x, at.z)
					kept.append(spot)
					colors.append(content[1][i])
				patches[id][cell] = [kept, colors, true]
		region.instances = patches
		region.modified = true
	for id in 2:
		var added: Array[Transform3D] = []
		var tints := PackedColorArray()
		for _i in 900:
			var spot := Vector3(_rng.randf_range(-32, 14), 0, _rng.randf_range(-86, -42))
			var away := _road_info(spot.x, spot.z).x
			if away < HALF_WIDTH + 0.4 or away > 10.0 or _steep(spot):
				continue
			spot.y = _ground(spot.x, spot.z)
			added.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.4)), spot))
			tints.append(Color.WHITE)
		_terrain.instancer.add_transforms(id, added, tints)


# --- contents ----------------------------------------------------------------------------------

## Moves the facility's own nodes over; the shared ones (sky, sun, spawners) come from the outpost.
func _bring_north() -> void:
	var north := _open(NORTH)
	north.get_node("Trees").name = "NorthTrees"
	for label in ["NorthTrees", "Facility", "ResearchLocker", "ServiceWorkbench"]:
		var part := north.get_node(label)
		var mine := [part] + part.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node.owner == north)
		var opened := mine.filter(func(node: Node) -> bool: return node.scene_file_path != "" and north.is_editable_instance(node))
		for node: Node in mine:
			node.owner = null
		north.remove_child(part)
		_root.add_child(part)
		for node: Node in mine:
			node.owner = _root
		for node: Node in opened:
			_root.set_editable_instance(node, true)
	north.free()


func _settle_props() -> void:
	var moved := 0
	var removed := 0
	for group in ["Trees", "NorthTrees", "Rocks", "Resources", "Enemies"]:
		for prop: Node3D in _root.get_node(group).get_children():
			var at := prop.position
			if not EDITED.has_point(Vector2i(floori(at.x), floori(at.z))):
				continue
			var away := _road_info(at.x, at.z).x
			if group.ends_with("Trees") and (away < HALF_WIDTH + 2.0 or _steep(at)):
				prop.free()
				removed += 1
			elif group.ends_with("Trees"):
				prop.position.y = _ground(at.x, at.z)
				moved += 1
			elif group == "Rocks" and away < HALF_WIDTH + 2.0:
				# Roll it to the roadside, still sunk into the ground.
				var flat := Vector2(at.x, at.z)
				var out := (flat - _road.get_closest_point(flat)).normalized() * (HALF_WIDTH + 2.0 - away)
				prop.position = Vector3(at.x + out.x, _ground(at.x + out.x, at.z + out.y) - 0.45, at.z + out.y)
			elif away < HALF_WIDTH + 1.5:
				push_warning("%s stands on the new road" % prop.name)
	print("trees set down again ", moved, ", cleared from the road ", removed)


func _add_signs() -> void:
	var signs := Node3D.new()
	signs.name = "Signs"
	_root.add_child(signs)
	signs.owner = _root
	for spec in [["RoadSignHill", Vector2(-11.8, 1.5), 20.0, "<  RESEARCH STATION 7", "SUMMIT TRAIL  >"], ["RoadSignPass", Vector2(4.2, -84), 180.0, "FRONTIER OUTPOST", ""]]:
		var make := Maker.new(spec[0])
		make.box(Vector3(0, 1.1, 0), Vector3(0.14, 2.8, 0.14), "steel")
		make.sign_board(spec[3], Transform3D(Basis.IDENTITY, Vector3(0, 2.25, 0.1)), 2.8, 0.36)
		if spec[4] != "":
			make.sign_board(spec[4], Transform3D(Basis.IDENTITY, Vector3(0, 1.75, 0.1)), 2.8, 0.36)
		var post := make.finish()
		for child in post.find_children("*", "", true, false):
			child.owner = post
		var packed := PackedScene.new()
		packed.pack(post)
		var path := "res://scenes/world/outpost/%s.scn" % str(spec[0]).to_snake_case()
		ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS)
		post.free()
		var placed := (load(path) as PackedScene).instantiate() as Node3D
		placed.position = Vector3(spec[1].x, _ground(spec[1].x, spec[1].y), spec[1].y)
		placed.rotation_degrees.y = spec[2]
		signs.add_child(placed)
		placed.owner = _root
