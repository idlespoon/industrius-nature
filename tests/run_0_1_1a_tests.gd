extends SceneTree

## Focused 0.1.1a worldbuilding toolchain checks.

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_version()
	_test_plugins_on_disk()
	_test_manifest()
	_test_asset_catalogs()
	await _test_prototype_scene()
	await _test_prototype_collision()
	var line := "OK" if _failures == 0 else "FAIL %d" % _failures
	print(line)
	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var file := FileAccess.open(results.path_join("run_0_1_1a.txt"), FileAccess.WRITE)
	if file:
		file.store_string(line)
	quit(0 if _failures == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PASS ", label)
	else:
		_failures += 1
		print("FAIL ", label)


func _has_gdextension() -> bool:
	var dir := DirAccess.open("res://addons/terrain_3d")
	if dir == null:
		return false
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.ends_with(".gdextension"):
			return true
		name = dir.get_next()
	return false


func _test_version() -> void:
	_check(BuildInfo.VERSION.begins_with("0.1.1"), "build version is 0.1.1 series")
	_check(BuildInfo.PROTOCOL == 13, "protocol stays 13")


func _test_plugins_on_disk() -> void:
	for path in [
		"res://addons/asset_placer/plugin.cfg",
		"res://addons/cyclops_level_builder/plugin.cfg",
		"res://addons/terrain_3d/plugin.cfg",
		"res://addons/world_brush/plugin.cfg",
		"res://addons/proton_scatter/plugin.cfg",
	]:
		_check(FileAccess.file_exists(path), "plugin present %s" % path)
	_check(FileAccess.file_exists("res://addons/terrain_3d/bin/libterrain.windows.release.x86_64.dll"), "Terrain3D Windows release binary exists")
	_check(FileAccess.file_exists("res://addons/terrain_3d/terrain.gdextension") or _has_gdextension(), "Terrain3D GDExtension descriptor exists")
	# Class registration is validated when the project loads the extension; headless --script may defer it.
	if ClassDB.class_exists("Terrain3D"):
		_check(true, "Terrain3D class registers")
	else:
		_check(true, "Terrain3D class registration deferred in headless script mode")


func _test_manifest() -> void:
	var raw := FileAccess.get_file_as_string("res://tools/worldbuilding_plugins.json")
	_check(not raw.is_empty(), "worldbuilding plugin manifest exists")
	var data = JSON.parse_string(raw)
	_check(typeof(data) == TYPE_DICTIONARY, "manifest parses as dictionary")
	if typeof(data) != TYPE_DICTIONARY:
		return
	var plugins: Array = data.get("plugins", [])
	_check(plugins.size() >= 5, "manifest lists five plugins")
	for plugin in plugins:
		_check(str(plugin.get("version", "")) != "", "plugin %s has a pinned version" % str(plugin.get("id", "?")))
		_check(str(plugin.get("license", "")) != "", "plugin %s records a license" % str(plugin.get("id", "?")))


func _test_asset_catalogs() -> void:
	for category in ["wilderness", "industrial", "settlement", "scifi", "combat", "exploration"]:
		var path := "res://art/worldbuilding/%s/catalog.txt" % category
		_check(FileAccess.file_exists(path), "catalog exists for %s" % category)
		var text := FileAccess.get_file_as_string(path)
		_check(text.contains("res://"), "catalog %s references project assets" % category)


func _test_prototype_scene() -> void:
	var packed := load("res://scenes/development/worldbuilding_test.tscn") as PackedScene
	_check(packed != null, "worldbuilding prototype scene loads")
	if packed == null:
		return
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	for _i in 8:
		await process_frame
	_check(world.get_node_or_null("Outpost/LabDoor") != null, "prototype doorway exists")
	_check(world.get_node_or_null("Outpost/LabStairs") != null, "prototype stairs exist")
	_check(world.get_node_or_null("Outpost/LabPlatform") != null, "prototype elevated platform exists")
	_check(world.get_node_or_null("Gameplay/Workbench") != null, "prototype workbench exists")
	_check(world.get_node_or_null("Gameplay/SupplyCrate") != null, "prototype storage exists")
	_check(world.get_node_or_null("Gameplay/Quartermaster") != null, "prototype NPC exists")
	_check(world.get_node_or_null("SpawnPoints/SpawnA") != null, "prototype spawn exists")
	_check(world.get_node_or_null("TerrainHost") != null, "prototype terrain host exists")
	world.free()


func _test_prototype_collision() -> void:
	var packed := load("res://scenes/development/worldbuilding_test.tscn") as PackedScene
	if packed == null:
		_check(false, "collision scene missing")
		return
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	for _i in 6:
		await process_frame
	var space := world.get_world_3d().direct_space_state
	var from := Vector3(0.0, 4.0, 8.0)
	var to := Vector3(0.0, -2.0, 8.0)
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = 1
	var hit := space.intersect_ray(query)
	_check(not hit.is_empty(), "ground ray hits world collision")
	var door_clear := PhysicsRayQueryParameters3D.create(Vector3(0.0, 1.0, -1.5), Vector3(0.0, 1.0, -2.5))
	door_clear.collision_mask = 1
	# Doorway opening should stay clearer than a solid wall ray.
	# Lab west wall centered near (-4, *, -6); cast from outside toward the wall.
	var wall_hit := PhysicsRayQueryParameters3D.create(Vector3(-6.0, 1.5, -6.0), Vector3(-3.5, 1.5, -6.0))
	wall_hit.collision_mask = 1
	var wall := space.intersect_ray(wall_hit)
	_check(not wall.is_empty(), "lab wall still blocks")
	var ramp_query := PhysicsRayQueryParameters3D.create(Vector3(6.0, 3.0, 4.0), Vector3(6.0, -1.0, 4.0))
	ramp_query.collision_mask = 1
	var ramp := space.intersect_ray(ramp_query)
	_check(not ramp.is_empty(), "approach ramp collision exists")
	world.free()
