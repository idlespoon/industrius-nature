extends Node3D

## Isolated 0.1.1a worldbuilding prototype. Does not replace test_range.

const MapBuilder = preload("res://scenes/world/map_builder.gd")
const STATION_SCENE := preload("res://scenes/interact/production_station.tscn")
const STORAGE_SCENE := preload("res://scenes/interact/storage_container.tscn")
const WORLD_LAYER := 1

var _terrain: Node3D


func _ready() -> void:
	_build_terrain()
	_build_structure()
	_build_environment()
	_build_gameplay()
	_build_spawn()
	if Session.mode == "server":
		var err := Session.start_server()
		if err != OK:
			push_error("Worldbuilding prototype server listen failed: %s" % error_string(err))
			Session.write_report("FAIL listen %s" % error_string(err))
			get_tree().quit(1)
			return
		var perr := Persist.boot_server()
		if perr != OK:
			Session.write_report("FAIL persist %s" % error_string(perr))
			get_tree().quit(1)
			return
		Session.write_report("LISTENING")
		return
	if multiplayer.multiplayer_peer != null and not multiplayer.is_server():
		if Session.playtest_join:
			$Spawner.request_join.rpc_id(1, Session.protocol, Session.display_name, Session.credential, Session.discriminator)
		else:
			var cid := Session.character_id if not Session.character_id.is_empty() else ""
			var token := Session.dev_token if not Session.dev_token.is_empty() else ""
			$Spawner.request_spawn.rpc_id(1, cid, token)


func _build_terrain() -> void:
	var host := Node3D.new()
	host.name = "TerrainHost"
	add_child(host)
	# Prefer Terrain3D when the GDExtension is available. Fall back to a walkable slab.
	if ClassDB.class_exists("Terrain3D"):
		var terrain := ClassDB.instantiate("Terrain3D") as Node3D
		terrain.name = "Terrain3D"
		host.add_child(terrain)
		_terrain = terrain
		_configure_terrain3d(terrain)
	else:
		push_warning("Terrain3D class missing; using fallback ground slab for the prototype.")
		host.add_child(MapBuilder.solid_model("FallbackGround", "res://art/world/ground_grass.glb", Vector3(0, 0, 0), Vector3(40, 0.2, 40), 8.0))
		_terrain = host.get_node("FallbackGround") as Node3D
	# Gentle authored hills / path pads that stay within the 45 degree walk limit.
	host.add_child(MapBuilder.slope_model("ApproachRamp", "res://art/world/building/stairs-open.glb", Vector3(6, 0, 4), Vector3(2.4, 1.2, 3.2)))
	host.add_child(MapBuilder.solid_model("HillA", "res://art/world/cliff_block_rock.glb", Vector3(-10, 0, 8), Vector3(3.2, 1.6, 3.2), 3.0))
	host.add_child(MapBuilder.slope_model("HillASlope", "res://art/world/cliff_blockSlope_rock.glb", Vector3(-7.2, 0, 8), Vector3(2.8, 1.2, 3.0)))


func _configure_terrain3d(terrain: Node3D) -> void:
	# Keep configuration defensive: Terrain3D APIs differ slightly across patches.
	if terrain.has_method("set_collision_enabled"):
		terrain.call("set_collision_enabled", true)
	if "collision_layer" in terrain:
		terrain.set("collision_layer", WORLD_LAYER)
	if "collision_mask" in terrain:
		terrain.set("collision_mask", 0)
	if terrain.has_method("set_mesh_size"):
		terrain.call("set_mesh_size", 48)
	# Soft warning if regions are empty; artists sculpt in the editor after opening this scene.
	push_warning("Terrain3D node is present. Sculpt hills and paths in the editor; authored props remain walkable without a sculpt.")


func _build_structure() -> void:
	var host := Node3D.new()
	host.name = "Outpost"
	add_child(host)
	var origin := Vector3(0, 0, -6)
	# Floor sunk so the top meets walk height 0.
	host.add_child(MapBuilder.solid_model("LabFloor", "res://art/world/building/floor.glb", origin + Vector3(0.0, -0.196, 0.0), Vector3(8.0, 0.2, 8.0), 4.0))
	MapBuilder._tile_surface(host.get_node("LabFloor"), "res://art/world/building/floor.glb", Vector3(8.0, 0.2, 8.0), 2.0, 2.0)
	host.add_child(MapBuilder.solid_model("LabWallN", "res://art/world/factory/structure-wall.glb", origin + Vector3(0, 0, -4), Vector3(8.0, 3.2, 0.35), 4.0))
	MapBuilder._tile_wall(host.get_node("LabWallN"), "res://art/world/factory/structure-wall.glb", Vector3(8.0, 3.2, 0.35))
	host.add_child(MapBuilder.doorway_model("LabDoor", "res://art/world/factory/structure-doorway.glb", origin + Vector3(0, 0, 4), Vector3(3.2, 3.2, 0.35)))
	host.add_child(MapBuilder.solid_model("LabWallW", "res://art/world/factory/structure-wall.glb", origin + Vector3(-4, 0, 0), Vector3(0.35, 3.2, 8.0), 4.0))
	MapBuilder._tile_wall(host.get_node("LabWallW"), "res://art/world/factory/structure-wall.glb", Vector3(0.35, 3.2, 8.0))
	host.add_child(MapBuilder.solid_model("LabWallE", "res://art/world/factory/structure-wall.glb", origin + Vector3(4, 0, 0), Vector3(0.35, 3.2, 8.0), 4.0))
	MapBuilder._tile_wall(host.get_node("LabWallE"), "res://art/world/factory/structure-wall.glb", Vector3(0.35, 3.2, 8.0))
	# Interior platform and stairs.
	host.add_child(MapBuilder.solid_model("LabPlatform", "res://art/world/building/floor.glb", origin + Vector3(2.0, 1.2, -1.5), Vector3(3.0, 0.2, 3.0), 2.0))
	host.add_child(MapBuilder.slope_model("LabStairs", "res://art/world/building/stairs-open.glb", origin + Vector3(0.4, 0, -1.5), Vector3(1.6, 1.2, 2.4)))
	host.add_child(MapBuilder.solid_model("LabMachine", "res://art/props/factory/machine.glb", origin + Vector3(-2.0, 0, -1.2), Vector3(2.0, 1.8, 2.0), 2.5))


func _build_environment() -> void:
	var host := Node3D.new()
	host.name = "Environment"
	add_child(host)
	var trees := [Vector3(-14, 0, 2), Vector3(-12, 0, -10), Vector3(14, 0, -8), Vector3(12, 0, 10), Vector3(-8, 0, 14)]
	var i := 0
	for at in trees:
		i += 1
		var path := "res://art/world/tree_tall.glb" if i % 2 == 0 else "res://art/world/tree_pineTallA.glb"
		host.add_child(MapBuilder.solid_model("Tree%d" % i, path, at, Vector3(1.0, 4.0, 1.0), 2.4))
	host.add_child(MapBuilder.solid_model("RockA", "res://art/world/rock_largeA.glb", Vector3(10, 0, 2), Vector3(2.2, 1.2, 2.0), 2.0))
	host.add_child(MapBuilder.solid_model("BushA", "res://art/world/plant_bush.glb", Vector3(4, 0, 8), Vector3(1.2, 0.8, 1.2), 2.0))
	host.add_child(MapBuilder.solid_model("DebrisA", "res://art/props/survival/barrel.glb", Vector3(-3, 0, 3), Vector3(1.0, 1.2, 1.0), 1.3))
	host.add_child(MapBuilder.solid_model("Landmark", "res://art/props/survival/signpost.glb", Vector3(2, 0, 6), Vector3(0.7, 1.7, 0.18), 1.0))


func _build_gameplay() -> void:
	var host := Node3D.new()
	host.name = "Gameplay"
	add_child(host)
	var station := STATION_SCENE.instantiate()
	station.name = "Workbench"
	station.entity_id = "wb_prototype"
	station.station_type = "workbench"
	station.prompt_text = "Workbench"
	station.position = Vector3(-2.5, 0.0, 2.0)
	host.add_child(station)
	var crate := STORAGE_SCENE.instantiate()
	crate.name = "SupplyCrate"
	crate.entity_id = "crate_prototype"
	crate.position = Vector3(2.5, 0.0, 2.2)
	host.add_child(crate)
	if multiplayer.multiplayer_peer == null or multiplayer.is_server():
		crate.seed_item("wood_plank", 6, 0, 0)
		crate.seed_item("scrap_metal", 4, 1, 0)
	var resource_packed := load("res://scenes/world/resource_node.tscn") as PackedScene
	var resource := resource_packed.instantiate() as Node3D
	resource.name = "ScrapPile"
	resource.set("resource_id", "scrap_pile")
	resource.position = Vector3(8, 0, -2)
	host.add_child(resource)
	var npc_script := load("res://scenes/npc/town_npc.gd")
	var npc := Node3D.new()
	npc.set_script(npc_script)
	npc.name = "Quartermaster"
	npc.display_name = "Quartermaster"
	npc.npc_id = "quartermaster"
	npc.dialogue_style = "choices"
	npc.model_id = "regular_female"
	npc.skin_id = "fair"
	npc.hair_id = "female_bob"
	npc.position = Vector3(0.0, 0.0, 1.5)
	host.add_child(npc)


func _build_spawn() -> void:
	var marker: Marker3D = get_node_or_null("SpawnPoints/SpawnA") as Marker3D
	if marker == null:
		marker = Marker3D.new()
		marker.name = "PlayerSpawn"
		marker.position = Vector3(0.0, 0.2, 8.0)
		add_child(marker)
	if has_node("Spawner") and $Spawner.has_method("set_spawn_point"):
		$Spawner.call("set_spawn_point", marker.global_position)
