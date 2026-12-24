extends SceneTree

## Creates the first version of scenes/development/terrain_hill.tscn and its Terrain3D data.
## Run once: godot --headless --path . --script res://tools/terrain/build_terrain_hill.gd
## The saved scene and terrain are the source of truth afterwards and are meant to be edited by
## hand in the editor, so this refuses to overwrite them unless "-- --force" is passed.

const SCENE_PATH := "res://scenes/development/terrain_hill.tscn"
const WORLD_DIR := "res://world/terrain_hill"
const DATA_DIR := WORLD_DIR + "/data"
const TEXTURE_DIR := "res://art/world/terrain/"
const HALF := 64
const GRASS := 0
const ROCK := 1
const DIRT := 2
const SUMMIT := Vector2(16, -18)
## Trail from the spawn clearing, around the west side, to the summit.
const TRAIL: Array[Vector2] = [
	Vector2(0, 30), Vector2(-2, 18), Vector2(-7, 6), Vector2(-9, -8), Vector2(-5, -22),
	Vector2(5, -33), Vector2(17, -35), Vector2(25, -28), Vector2(23, -20), Vector2(16, -18),
]
const TRAIL_HALF_WIDTH := 1.7
## The shared rock model is a flat slab; stretched upwards it reads as a boulder.
const ROCK_STRETCH := 2.4

var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _trail := Curve2D.new()
var _trail_height := PackedFloat32Array()
var _terrain: Terrain3D
var _root: Node3D
## Natural colours for the shared low-poly props, whose own materials are teal and fully metallic.
var _prop_colors := {
	"leafsGreen": Color(0.27, 0.41, 0.17), "leafsDark": Color(0.17, 0.32, 0.18),
	"dirt": Color(0.43, 0.42, 0.4), "grass": Color(0.34, 0.4, 0.27),
	"woodBark": Color(0.36, 0.26, 0.18), "woodBarkDark": Color(0.28, 0.2, 0.15),
}
var _prop_materials := {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if ResourceLoader.exists(SCENE_PATH) and not OS.get_cmdline_user_args().has("--force"):
		push_error("%s exists. Pass -- --force to replace it and lose any hand edits." % SCENE_PATH)
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DATA_DIR))
	for old in DirAccess.get_files_at(DATA_DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DATA_DIR.path_join(old)))
	_rng.seed = 7
	_noise.seed = 7
	_noise.frequency = 0.035
	_noise.fractal_octaves = 3
	_prepare_trail()
	_root = Node3D.new()
	_root.name = "TerrainHill"
	root.add_child(_root)
	_build_terrain()
	await process_frame
	_paint()
	_scatter_grass()
	_terrain.data.save_directory(DATA_DIR)
	# Saved to their own files so other scenes can share them.
	_terrain.assets.save(WORLD_DIR + "/assets.tres")
	_terrain.material.save(WORLD_DIR + "/material.tres")
	_build_scene_nodes()
	_place_props()
	_root.set_script(load("res://scenes/development/terrain_hill.gd"))
	var packed := PackedScene.new()
	var err := packed.pack(_root)
	if err == OK:
		err = ResourceSaver.save(packed, SCENE_PATH)
	print("saved ", SCENE_PATH, " ", error_string(err), " heights ", _terrain.data.get_height_range())
	quit(0 if err == OK else 1)


func _prepare_trail() -> void:
	for i in TRAIL.size():
		var before := TRAIL[maxi(i - 1, 0)]
		var after := TRAIL[mini(i + 1, TRAIL.size() - 1)]
		var tangent := (after - before) / 6.0
		_trail.add_point(TRAIL[i], -tangent, tangent)
	# Smooth the ground along the trail so it climbs at a steady, walkable grade.
	var count := int(_trail.get_baked_length()) + 1
	var raw := PackedFloat32Array()
	for i in count:
		var at := _trail.sample_baked(float(i))
		raw.append(_wild_height(at.x, at.y))
	for i in count:
		var total := 0.0
		var weight := 0.0
		for j in range(maxi(i - 9, 0), mini(i + 10, count)):
			var w := 10.0 - absf(float(i - j))
			total += raw[j] * w
			weight += w
		_trail_height.append(total / weight)


func _wild_height(x: float, z: float) -> float:
	var at := Vector2(x, z)
	var h := _noise.get_noise_2d(x, z) * 1.1 + 0.6
	# Main hill, with a steeper rocky east face.
	var offset := at - SUMMIT
	var reach := 13.0 if offset.x < 0.0 else lerpf(13.0, 7.5, clampf(offset.x / 9.0, 0.0, 1.0))
	var d := Vector2(offset.x / reach, offset.y / 14.0).length()
	h += 9.5 * exp(-0.5 * pow(maxf(d - 0.25, 0.0), 2.0))
	# Two lower rises give the skyline some variety.
	h += 3.6 * exp(-0.5 * pow(at.distance_to(Vector2(-32, -6)) / 9.0, 2.0))
	h += 2.4 * exp(-0.5 * pow(at.distance_to(Vector2(28, 24)) / 8.0, 2.0))
	# Shallow bowl between spawn and the hill.
	h -= 1.3 * exp(-0.5 * pow(at.distance_to(Vector2(14, 8)) / 7.0, 2.0))
	# Level clearing around spawn.
	h = lerpf(0.6, h, smoothstep(7.0, 15.0, at.distance_to(Vector2(0, 32))))
	# Steep rim closes the area, so there is no invisible wall and no visible edge.
	var edge := maxf(absf(x), absf(z)) + _noise.get_noise_2d(x * 1.7 + 90.0, z * 1.7) * 2.5
	h += 15.0 * smoothstep(50.0, 60.0, edge)
	return h


func _trail_info(x: float, z: float) -> Vector2:
	var at := Vector2(x, z)
	var along := _trail.get_closest_offset(at)
	return Vector2(_trail.sample_baked(along).distance_to(at), _trail_height[clampi(roundi(along), 0, _trail_height.size() - 1)])


func _height(x: float, z: float) -> float:
	var info := _trail_info(x, z)
	return lerpf(info.y, _wild_height(x, z), smoothstep(TRAIL_HALF_WIDTH, TRAIL_HALF_WIDTH + 4.0, info.x))


func _build_terrain() -> void:
	_terrain = Terrain3D.new()
	_terrain.name = "Terrain3D"
	_terrain.material = _make_material()
	_terrain.assets = _make_assets()
	_terrain.collision_mode = Terrain3DCollision.FULL_GAME
	_terrain.collision_layer = 1
	_terrain.collision_mask = 0
	_root.add_child(_terrain)
	# Terrain3D creates its data object and shader on entering the tree; settings made earlier are lost.
	_tune_material()
	_terrain.change_region_size(Terrain3D.SIZE_64)
	_terrain.data_directory = DATA_DIR
	var size := HALF * 2
	var heights := Image.create_empty(size, size, false, Image.FORMAT_RF)
	for z in size:
		for x in size:
			heights.set_pixel(x, z, Color(_height(x - HALF, z - HALF), 0, 0))
	_terrain.data.import_images([heights, null, null] as Array[Image], Vector3(-HALF, 0, -HALF), 0.0, 1.0)


func _make_material() -> Terrain3DMaterial:
	var material := Terrain3DMaterial.new()
	material.world_background = Terrain3DMaterial.NONE
	material.auto_shader_enabled = true
	material.dual_scaling_enabled = false
	return material


func _tune_material() -> void:
	var material := _terrain.material
	# Rock shows through where the ground is steeper than roughly 30 degrees.
	material.set_shader_param("auto_base_texture", ROCK)
	material.set_shader_param("auto_overlay_texture", GRASS)
	material.set_shader_param("auto_slope", 2.2)
	material.set_shader_param("auto_height_reduction", 0.0)
	material.set_shader_param("blend_sharpness", 0.75)


func _make_assets() -> Terrain3DAssets:
	var assets := Terrain3DAssets.new()
	var names := ["grass", "rock", "dirt"]
	var scales := [0.22, 0.14, 0.25]
	for i in names.size():
		var texture := Terrain3DTextureAsset.new()
		texture.name = str(names[i]).capitalize()
		texture.id = i
		texture.albedo_texture = load(TEXTURE_DIR + names[i] + "_albedo_height.png")
		texture.normal_texture = load(TEXTURE_DIR + names[i] + "_normal_rough.png")
		texture.uv_scale = scales[i]
		texture.detiling_rotation = 0.12
		assets.set_texture_asset(i, texture)
	for i in 2:
		var mesh := Terrain3DMeshAsset.new()
		mesh.name = ["Grass short", "Grass tall"][i]
		mesh.id = i
		mesh.scene_file = _make_grass_tuft(i)
		mesh.lod0_range = 55.0
		mesh.fade_margin = 6.0
		mesh.cast_shadows = RenderingServer.SHADOW_CASTING_SETTING_OFF
		assets.set_mesh_asset(i, mesh)
	return assets


## Saves a tuft of thin curved blades. Vertex colour runs from a dark base to a light tip.
func _make_grass_tuft(kind: int) -> PackedScene:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tall := kind == 1
	for _blade in (22 if tall else 26):
		var base := Vector3(_rng.randf_range(-0.3, 0.3), -0.04, _rng.randf_range(-0.3, 0.3))
		var facing := _rng.randf() * TAU
		var side := Vector3(cos(facing), 0, sin(facing)) * _rng.randf_range(0.013, 0.022)
		var lean := Vector3(-sin(facing), 0, cos(facing)) * _rng.randf_range(0.05, 0.2)
		var length := _rng.randf_range(0.35, 0.62) if tall else _rng.randf_range(0.16, 0.32)
		var mid := base + lean * 0.35 + Vector3.UP * length * 0.6
		var tip := base + lean + Vector3.UP * length
		var tint := _rng.randf_range(0.85, 1.1)
		var low := Color(0.20, 0.31, 0.12) * tint
		var high := (Color(0.52, 0.58, 0.28) if tall else Color(0.42, 0.56, 0.24)) * tint
		var middle := low.lerp(high, 0.55)
		for vertex in [[base - side, low], [mid - side * 0.8, middle], [base + side, low], [base + side, low], [mid - side * 0.8, middle], [mid + side * 0.8, middle], [mid - side * 0.8, middle], [tip, high], [mid + side * 0.8, middle]]:
			tool.set_color(vertex[1])
			# Upward normals light the grass like the ground under it.
			tool.set_normal(Vector3.UP)
			tool.add_vertex(vertex[0])
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 1.0
	material.metallic_specular = 0.1
	tool.set_material(material)
	var instance := MeshInstance3D.new()
	instance.name = "Tuft"
	instance.mesh = tool.commit()
	var scene := PackedScene.new()
	scene.pack(instance)
	instance.free()
	var path := WORLD_DIR + "/grass_%s.scn" % ("tall" if tall else "short")
	ResourceSaver.save(scene, path)
	return load(path)


func _paint() -> void:
	var data := _terrain.data
	for z in range(-HALF, HALF):
		for x in range(-HALF, HALF):
			var at := Vector3(x, 0, z)
			var worn := 1.0 - smoothstep(TRAIL_HALF_WIDTH - 0.6, TRAIL_HALF_WIDTH + 1.3, _trail_info(x, z).x + _noise.get_noise_2d(x * 5.0, z * 5.0) * 0.8)
			worn = maxf(worn, 1.0 - smoothstep(2.5, 5.0, Vector2(x, z).distance_to(Vector2(0, 32))))
			data.set_control_auto(at, worn < 0.05)
			if worn >= 0.05:
				data.set_control_base_id(at, GRASS)
				data.set_control_overlay_id(at, DIRT)
				data.set_control_blend(at, worn)
			var shade := 0.93 + _noise.get_noise_2d(x * 0.6 + 40.0, z * 0.6) * 0.22
			data.set_color(at, Color(minf(shade * 1.03, 1.0), minf(shade, 1.0), minf(shade * 0.93, 1.0)))
	data.update_maps(Terrain3DRegion.TYPE_MAX, true, true)


## Terrain3D's get_height() steps from grid point to grid point, which leaves props hovering on slopes.
func _ground(at: Vector3) -> float:
	var x := floorf(at.x)
	var z := floorf(at.z)
	var corner := func(dx: int, dz: int) -> float:
		return _terrain.data.get_pixel(Terrain3DRegion.TYPE_HEIGHT, Vector3(x + dx, 0, z + dz)).r
	var near := lerpf(corner.call(0, 0), corner.call(1, 0), at.x - x)
	var far := lerpf(corner.call(0, 1), corner.call(1, 1), at.x - x)
	return lerpf(near, far, at.z - z)


func _open_spot(margin: float, max_slope: float) -> Vector3:
	for _try in 60:
		var x := _rng.randf_range(-54, 54)
		var z := _rng.randf_range(-54, 54)
		if _trail_info(x, z).x < margin or Vector2(x, z).distance_to(Vector2(0, 32)) < 8.0 + margin:
			continue
		var at := Vector3(x, 0, z)
		if rad_to_deg(_terrain.data.get_normal(at).angle_to(Vector3.UP)) > max_slope:
			continue
		at.y = _ground(at)
		return at
	return Vector3.INF


func _scatter_grass() -> void:
	for id in 2:
		var transforms: Array[Transform3D] = []
		var colors := PackedColorArray()
		for _i in (9000 if id == 0 else 3500):
			var at := _open_spot(2.2, 27.0)
			if not at.is_finite() or _noise.get_noise_2d(at.x * 2.0, at.z * 2.0) < -0.12:
				continue
			var turn := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.4))
			transforms.append(Transform3D(turn, at))
			colors.append(Color.WHITE)
		_terrain.instancer.add_transforms(id, transforms, colors)


func _own(node: Node, parent: Node) -> Node:
	parent.add_child(node)
	node.owner = _root
	return node


func _group(label: String) -> Node3D:
	var node := Node3D.new()
	node.name = label
	return _own(node, _root) as Node3D


func _build_scene_nodes() -> void:
	_terrain.owner = _root
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.27, 0.47, 0.74)
	sky_material.sky_horizon_color = Color(0.74, 0.81, 0.86)
	sky_material.ground_horizon_color = Color(0.74, 0.81, 0.86)
	var sky := Sky.new()
	sky.sky_material = sky_material
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.7
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.ssao_enabled = true
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.74, 0.81, 0.86)
	environment.fog_density = 0.0022
	environment.fog_sky_affect = 0.15
	var world_environment := WorldEnvironment.new()
	world_environment.name = "WorldEnvironment"
	world_environment.environment = environment
	_own(world_environment, _root)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-42, -58, 0)
	sun.light_color = Color(1, 0.95, 0.86)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	_own(sun, _root)
	var camera := Camera3D.new()
	camera.name = "OverviewCamera"
	camera.position = Vector3(-14, 13, 46)
	camera.current = true
	_own(camera, _root)
	camera.look_at(Vector3(8, 3, -8))
	var spawns := _group("SpawnPoints")
	for i in 2:
		var marker := Marker3D.new()
		marker.name = "Spawn" + ["A", "B"][i]
		var at := Vector3(-1.0 + 2.0 * i, 0, 32)
		at.y = _ground(at) + 0.15
		marker.position = at
		_own(marker, spawns)
	_group("Players")
	_add_spawner("Spawner", "res://net/spawner.gd", "../../Players", 0)
	_group("WorldItems")
	_add_spawner("ItemSpawner", "res://net/world_items.gd", "../../WorldItems", 16)


func _add_spawner(label: String, script_path: String, target: String, limit: int) -> void:
	var spawner := Node.new()
	spawner.name = label
	# Children first: the network scripts look up their MultiplayerSpawner when they become ready.
	var replicator := MultiplayerSpawner.new()
	replicator.name = "MultiplayerSpawner"
	replicator.spawn_limit = limit
	spawner.add_child(replicator)
	_own(spawner, _root)
	replicator.owner = _root
	replicator.spawn_path = NodePath(target)
	spawner.set_script(load(script_path))


func _place_props() -> void:
	var trees := _group("Trees")
	var kinds := ["res://art/world/tree_pineTallA.glb", "res://art/world/tree_default.glb", "res://art/world/tree_tall.glb"]
	var placed: Array[Vector3] = []
	while placed.size() < 70:
		var at := _open_spot(3.0, 30.0)
		if not at.is_finite():
			break
		if placed.any(func(other: Vector3) -> bool: return other.distance_to(at) < 3.2):
			continue
		placed.append(at)
		var pick := 0 if at.y > 3.5 or _rng.randf() < 0.45 else _rng.randi_range(1, 2)
		var size := _rng.randf_range(3.0, 4.6)
		var trunk := CylinderShape3D.new()
		trunk.radius = 0.28
		trunk.height = 4.0
		_solid(trees, "Tree%02d" % placed.size(), kinds[pick], at, size, trunk, 2.0)
	var rocks := _group("Rocks")
	# Boulders sit on the steep east face and beside the trail.
	var spots := [Vector2(27, -13), Vector2(28.5, -20), Vector2(26, -9), Vector2(-12.5, -3), Vector2(-9.5, -27), Vector2(12.5, -13), Vector2(4.5, 15), Vector2(-7, 23)]
	for i in spots.size():
		var at := Vector3(spots[i].x, 0, spots[i].y)
		at.y = _ground(at) - 0.45
		var scale_by := _rng.randf_range(2.2, 3.6)
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.66, 0.21 * ROCK_STRETCH, 0.86) * scale_by
		var rock := _solid(rocks, "Rock%d" % (i + 1), "res://art/world/rock_largeA.glb", at, scale_by, shape, shape.size.y * 0.5)
		# Lie along the slope so no side hangs in the air.
		(rock.get_node("Model") as Node3D).scale.y *= ROCK_STRETCH
		var up := _terrain.data.get_normal(at)
		rock.basis = Basis(Quaternion(Vector3.UP, up)) * rock.basis
	var landmark := _group("Summit")
	for spec in [["Tent", "tent", Vector2(17.5, -16.0), 3.4, Vector3(1.7, 1.5, 1.7)], ["Campfire", "campfire-pit", Vector2(14.2, -16.4), 3.4, Vector3(0.8, 0.3, 0.8)], ["Signpost", "signpost", Vector2(1.9, 26.0), 3.6, Vector3(0.7, 1.6, 0.18)]]:
		var at := Vector3(spec[2].x, 0, spec[2].y)
		at.y = _ground(at)
		var shape := BoxShape3D.new()
		shape.size = spec[4]
		_solid(landmark, spec[0], "res://art/props/survival/%s.glb" % spec[1], at, spec[3], shape, shape.size.y * 0.5)


func _solid(parent: Node, label: String, path: String, at: Vector3, size: float, shape: Shape3D, lift: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = label
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = at
	body.rotation.y = _rng.randf() * TAU
	_own(body, parent)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position.y = lift
	_own(collision, body)
	var model := (load(path) as PackedScene).instantiate() as Node3D
	model.name = "Model"
	model.scale = Vector3.ONE * size
	_own(model, body)
	_recolor(model)
	return body


func _recolor(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for i in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(i)
			if source == null or not _prop_colors.has(source.resource_name):
				continue
			if not _prop_materials.has(source.resource_name):
				var material := StandardMaterial3D.new()
				material.resource_name = source.resource_name
				material.albedo_color = _prop_colors[source.resource_name]
				material.roughness = 0.95
				_prop_materials[source.resource_name] = material
			mesh.set_surface_override_material(i, _prop_materials[source.resource_name])
			_root.set_editable_instance(model, true)
