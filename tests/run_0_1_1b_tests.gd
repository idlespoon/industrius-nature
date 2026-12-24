extends SceneTree

## Focused 0.1.1b industrial frontier reconstruction checks.

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_version()
	_test_world_files()
	await _test_frontier_scene()
	await _test_frontier_collision()
	await _test_spawn_sanitizer()
	var line := "OK" if _failures == 0 else "FAIL %d" % _failures
	print(line)
	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var file := FileAccess.open(results.path_join("run_0_1_1b.txt"), FileAccess.WRITE)
	if file:
		file.store_string(line)
	quit(0 if _failures == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PASS ", label)
	else:
		_failures += 1
		print("FAIL ", label)


func _test_version() -> void:
	_check(BuildInfo.VERSION.begins_with("0.1.1b"), "build version is 0.1.1b series")
	_check(BuildInfo.PROTOCOL == 13, "protocol stays 13")


func _test_world_files() -> void:
	_check(FileAccess.file_exists("res://scenes/world/industrial_frontier.tscn"), "frontier scene exists")
	_check(FileAccess.file_exists("res://scenes/world/industrial_frontier.gd"), "frontier script exists")
	_check(FileAccess.file_exists("res://scenes/world/frontier_layout.gd"), "frontier layout exists")
	_check(FileAccess.file_exists("res://scenes/world/test_range.tscn"), "original test_range preserved")
	_check(FileAccess.file_exists("res://docs/0_1_1b/WORLD_SPATIAL_PLAN.md"), "spatial plan documented")
	var boot := FileAccess.get_file_as_string("res://scenes/boot/boot.gd")
	_check(boot.contains("industrial_frontier.tscn"), "boot defaults to industrial_frontier")


func _test_frontier_scene() -> void:
	var packed := load("res://scenes/world/industrial_frontier.tscn") as PackedScene
	_check(packed != null, "frontier packed scene loads")
	if packed == null:
		return
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	for _i in 10:
		await process_frame
	_check(world.get_node_or_null("Zones/ZoneA_Settlement") != null, "zone A marker")
	_check(world.get_node_or_null("Zones/ZoneB_Industrial") != null, "zone B marker")
	_check(world.get_node_or_null("Zones/ZoneC_Wilderness") != null, "zone C marker")
	_check(world.get_node_or_null("Zones/ZoneD_Research") != null, "zone D marker")
	_check(world.get_node_or_null("Zones/ZoneE_Elevated") != null, "zone E marker")
	_check(world.get_node_or_null("Zones/ZoneF_Boundary") != null, "zone F marker")
	_check(world.get_node_or_null("FrontierTerrain/LabDoor") != null, "research doorway")
	_check(world.get_node_or_null("FrontierTerrain/LabStairs") != null, "research stairs")
	_check(world.get_node_or_null("FrontierTerrain/OverlookPlatform") != null, "elevated overlook")
	_check(world.get_node_or_null("Production/Workbench") != null, "workbench present")
	_check(world.get_node_or_null("Production/Furnace") != null, "furnace present")
	_check(world.get_node_or_null("Production/Fabricator") != null, "fabricator present")
	_check(world.get_node_or_null("BankVault") != null, "bank vault present")
	_check(world.get_node_or_null("ShippingContainer") != null, "shipping present")
	_check(world.get_node_or_null("SupplyCrate") != null, "supply crate present")
	_check(world.get_node_or_null("Settlement/OutpostProject") != null, "settlement project present")
	_check(world.get_node_or_null("Settlement/SettlementPad") != null, "construction pad present")
	_check(world.get_node_or_null("TownNpcs/Mara") != null, "NPC Mara present")
	_check(world.get_node_or_null("TownNpcs/Iris") != null, "NPC Iris present")
	_check(world.get_node_or_null("Resources") != null and world.get_node("Resources").get_child_count() >= 6, "resource nodes present")
	_check(world.get_node_or_null("SpawnPoints/SpawnA") != null, "spawn A present")
	# Decorative trees must not be resource nodes.
	var decor_ok := world.get_node_or_null("FrontierTerrain/DecorTree1") != null
	_check(decor_ok, "decorative wilderness props present")
	if decor_ok:
		var decor := world.get_node("FrontierTerrain/DecorTree1")
		_check(not decor.is_in_group("interactable") and not ("resource_id" in decor), "decorative tree is not a harvest node")
	world.free()


func _test_frontier_collision() -> void:
	var packed := load("res://scenes/world/industrial_frontier.tscn") as PackedScene
	if packed == null:
		_check(false, "collision frontier missing")
		return
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	for _i in 8:
		await process_frame
	var space := world.get_world_3d().direct_space_state
	var ground_q := PhysicsRayQueryParameters3D.create(Vector3(0, 4, 10), Vector3(0, -2, 10))
	ground_q.collision_mask = 1
	var ground := space.intersect_ray(ground_q)
	_check(not ground.is_empty(), "spawn ground collision")
	var wall_q := PhysicsRayQueryParameters3D.create(Vector3(-16.0, 1.5, -16.0), Vector3(-11.0, 1.5, -16.0))
	wall_q.collision_mask = 1
	var wall_hit := space.intersect_ray(wall_q)
	_check(not wall_hit.is_empty(), "lab wall blocks")
	var ramp_q := PhysicsRayQueryParameters3D.create(Vector3(12.0, 3.0, 12.0), Vector3(12.0, -1.0, 12.0))
	ramp_q.collision_mask = 1
	var ramp := space.intersect_ray(ramp_q)
	_check(not ramp.is_empty(), "elevated path ramp collision")
	var overlook_q := PhysicsRayQueryParameters3D.create(Vector3(20.0, 5.0, 18.0), Vector3(20.0, 1.0, 18.0))
	overlook_q.collision_mask = 1
	var overlook := space.intersect_ray(overlook_q)
	_check(not overlook.is_empty(), "overlook platform collision")
	world.free()


func _test_spawn_sanitizer() -> void:
	var spawner_script := load("res://net/spawner.gd") as Script
	_check(spawner_script != null, "spawner script loads")
	var node := Node.new()
	node.set_script(spawner_script)
	# Avoid _ready MultiplayerSpawner dependency by calling the helper if present after free-safe setup.
	if node.has_method("_sanitize_spawn_origin"):
		var bad := Vector3(200.0, -10.0, 200.0)
		var fallback := Vector3(0.0, 0.15, 10.0)
		var fixed: Vector3 = node.call("_sanitize_spawn_origin", bad, fallback)
		_check(fixed.distance_to(fallback) < 0.01, "invalid save position remaps to spawn marker")
		var good := Vector3(2.0, 0.2, 9.0)
		var kept: Vector3 = node.call("_sanitize_spawn_origin", good, fallback)
		_check(kept.distance_to(good) < 0.01, "valid save position kept")
	else:
		_check(false, "spawn sanitizer missing")
	node.free()
