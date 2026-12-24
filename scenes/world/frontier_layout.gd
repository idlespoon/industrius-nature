extends RefCounted

## Builds the 0.1.1b industrial frontier environment (zones A–F).
## Decorative geometry is never a harvestable resource node.

const MapBuilder = preload("res://scenes/world/map_builder.gd")
const WORLD_LAYER := 1


static func dress(world: Node3D) -> void:
	var host := Node3D.new()
	host.name = "FrontierTerrain"
	world.add_child(host)
	_terrain_base(world, host)
	_zone_paths(host)
	_zone_e_elevated(host)
	_zone_d_research(host)
	_zone_b_industrial_dress(host)
	_zone_c_wilderness_dress(host)
	_zone_f_boundary(host)
	_grass_cover(world)


static func _terrain_base(world: Node3D, host: Node3D) -> void:
	var ground_mesh := world.get_node_or_null("Ground/MeshInstance3D") as MeshInstance3D
	if ground_mesh:
		ground_mesh.visible = false
	# Terrain3D is editor/client sculpt tooling. Dedicated server and headless probes rely on
	# MapBuilder pads/slopes so authority matches without requiring sculpted region assets.
	var use_terrain3d := ClassDB.class_exists("Terrain3D") and not OS.has_feature("dedicated_server") and DisplayServer.get_name() != "headless"
	if use_terrain3d:
		var terrain := ClassDB.instantiate("Terrain3D") as Node3D
		terrain.name = "Terrain3D"
		host.add_child(terrain)
		if terrain.has_method("set_collision_enabled"):
			terrain.call("set_collision_enabled", true)
		if "collision_layer" in terrain:
			terrain.set("collision_layer", WORLD_LAYER)
		if "collision_mask" in terrain:
			terrain.set("collision_mask", 0)
	# Authoritative walkable pads / hills always present (headless + dedicated server safe).
	host.add_child(MapBuilder.solid_model("PlazaPad", "res://art/world/building/floor.glb", Vector3(0.0, -0.1, 8.0), Vector3(14.0, 0.2, 10.0), 4.0))
	host.add_child(MapBuilder.solid_model("YardPad", "res://art/world/building/floor.glb", Vector3(14.0, -0.1, -2.0), Vector3(12.0, 0.2, 10.0), 4.0))
	host.add_child(MapBuilder.solid_model("LabApproach", "res://art/world/building/floor.glb", Vector3(-8.0, -0.1, -12.0), Vector3(8.0, 0.2, 8.0), 3.0))


static func _zone_paths(host: Node3D) -> void:
	# Settlement → industrial (east road)
	host.add_child(MapBuilder.solid_model("RoadAB", "res://art/world/building/floor.glb", Vector3(7.0, -0.12, 3.0), Vector3(10.0, 0.16, 2.4), 3.0))
	# Settlement → wilderness trail (northwest)
	host.add_child(MapBuilder.solid_model("TrailAC", "res://art/world/building/floor.glb", Vector3(-8.0, -0.12, 12.0), Vector3(8.0, 0.16, 2.0), 2.5))
	# Industrial → research service road
	host.add_child(MapBuilder.solid_model("RoadBD", "res://art/world/building/floor.glb", Vector3(2.0, -0.12, -10.0), Vector3(12.0, 0.16, 2.0), 3.0))
	# Path toward elevated overlook
	host.add_child(MapBuilder.slope_model("PathERamp", "res://art/world/building/stairs-open.glb", Vector3(12.0, 0.0, 12.0), Vector3(2.4, 1.2, 3.6)))
	host.add_child(MapBuilder.solid_model("PathEPad", "res://art/world/building/floor.glb", Vector3(16.0, 1.1, 15.0), Vector3(4.0, 0.2, 4.0), 2.0))


static func _zone_e_elevated(host: Node3D) -> void:
	host.add_child(MapBuilder.solid_model("OverlookHill", "res://art/world/cliff_block_rock.glb", Vector3(20.0, 0.0, 18.0), Vector3(4.0, 2.0, 4.0), 3.5))
	host.add_child(MapBuilder.slope_model("OverlookSlope", "res://art/world/cliff_blockSlope_rock.glb", Vector3(16.5, 0.0, 18.0), Vector3(3.2, 1.6, 3.6)))
	host.add_child(MapBuilder.solid_model("OverlookPlatform", "res://art/world/building/floor.glb", Vector3(20.0, 1.9, 18.0), Vector3(3.2, 0.2, 3.2), 2.0))
	host.add_child(MapBuilder.solid_model("OverlookLandmark", "res://art/props/survival/signpost.glb", Vector3(20.0, 2.0, 16.6), Vector3(0.7, 1.7, 0.18), 1.0))


static func _zone_d_research(host: Node3D) -> void:
	var origin := Vector3(-10.0, 0.0, -16.0)
	host.add_child(MapBuilder.solid_model("LabFloor", "res://art/world/building/floor.glb", origin + Vector3(0.0, -0.196, 0.0), Vector3(10.0, 0.2, 10.0), 4.0))
	MapBuilder._tile_surface(host.get_node("LabFloor"), "res://art/world/building/floor.glb", Vector3(10.0, 0.2, 10.0), 2.0, 2.0)
	host.add_child(MapBuilder.solid_model("LabWallN", "res://art/world/factory/structure-wall.glb", origin + Vector3(0, 0, -5), Vector3(10.0, 3.2, 0.35), 4.0))
	MapBuilder._tile_wall(host.get_node("LabWallN"), "res://art/world/factory/structure-wall.glb", Vector3(10.0, 3.2, 0.35))
	host.add_child(MapBuilder.solid_model("LabWallW", "res://art/world/factory/structure-wall.glb", origin + Vector3(-5, 0, 0), Vector3(0.35, 3.2, 10.0), 4.0))
	MapBuilder._tile_wall(host.get_node("LabWallW"), "res://art/world/factory/structure-wall.glb", Vector3(0.35, 3.2, 10.0))
	host.add_child(MapBuilder.solid_model("LabWallE", "res://art/world/factory/structure-wall.glb", origin + Vector3(5, 0, 0), Vector3(0.35, 3.2, 10.0), 4.0))
	MapBuilder._tile_wall(host.get_node("LabWallE"), "res://art/world/factory/structure-wall.glb", Vector3(0.35, 3.2, 10.0))
	host.add_child(MapBuilder.doorway_model("LabDoor", "res://art/world/factory/structure-doorway.glb", origin + Vector3(0, 0, 5), Vector3(3.2, 3.2, 0.35)))
	# Secondary interior platform + stairs
	host.add_child(MapBuilder.solid_model("LabPlatform", "res://art/world/building/floor.glb", origin + Vector3(2.5, 1.2, -2.0), Vector3(3.2, 0.2, 3.2), 2.0))
	host.add_child(MapBuilder.slope_model("LabStairs", "res://art/world/building/stairs-open.glb", origin + Vector3(0.2, 0, -2.0), Vector3(1.8, 1.2, 2.6)))
	host.add_child(MapBuilder.solid_model("LabMachine", "res://art/props/factory/machine.glb", origin + Vector3(-2.4, 0, -1.5), Vector3(2.2, 1.8, 2.2), 2.5))
	host.add_child(MapBuilder.solid_model("LabDebris", "res://art/props/survival/barrel.glb", origin + Vector3(3.2, 0, 2.0), Vector3(1.0, 1.2, 1.0), 1.3))
	# Exterior service clutter
	host.add_child(MapBuilder.solid_model("LabServiceBarrel", "res://art/props/survival/barrel.glb", origin + Vector3(6.5, 0, 3.0), Vector3(1.0, 1.2, 1.0), 1.3))


static func _zone_b_industrial_dress(host: Node3D) -> void:
	host.add_child(MapBuilder.solid_model("YardMachine", "res://art/props/factory/machine-fortified.glb", Vector3(18.0, 0.0, -4.0), Vector3(2.4, 2.0, 2.4), 2.8))
	host.add_child(MapBuilder.solid_model("YardPipeA", "res://art/props/factory/cog-a.glb", Vector3(11.0, 0.0, -6.0), Vector3(1.2, 1.2, 1.2), 1.5))
	host.add_child(MapBuilder.solid_model("YardBarrelA", "res://art/props/survival/barrel.glb", Vector3(12.5, 0.0, 1.5), Vector3(1.0, 1.2, 1.0), 1.3))
	host.add_child(MapBuilder.solid_model("YardBarrelB", "res://art/props/survival/barrel.glb", Vector3(13.6, 0.0, 1.2), Vector3(1.0, 1.2, 1.0), 1.3))
	host.add_child(MapBuilder.solid_model("LoadingPlatform", "res://art/world/building/floor.glb", Vector3(17.0, 0.4, 0.0), Vector3(3.0, 0.2, 3.0), 2.0))
	host.add_child(MapBuilder.slope_model("LoadingRamp", "res://art/world/building/stairs-open.glb", Vector3(14.8, 0.0, 0.0), Vector3(1.8, 0.5, 2.4)))


static func _zone_c_wilderness_dress(host: Node3D) -> void:
	# Decorative only — harvestables are spawned as resource nodes separately.
	var trees := [
		Vector3(-18, 0, 14), Vector3(-24, 0, 16), Vector3(-16, 0, 22), Vector3(-28, 0, 20),
		Vector3(-22, 0, 26), Vector3(-12, 0, 20), Vector3(-30, 0, 12),
	]
	var i := 0
	for at in trees:
		i += 1
		var path := "res://art/world/tree_tall.glb" if i % 2 == 0 else "res://art/world/tree_pineTallA.glb"
		host.add_child(MapBuilder.solid_model("DecorTree%d" % i, path, at, Vector3(1.0, 4.0, 1.0), 2.4))
	host.add_child(MapBuilder.solid_model("DecorRockA", "res://art/world/rock_largeA.glb", Vector3(-14, 0, 16), Vector3(2.2, 1.2, 2.0), 2.0))
	host.add_child(MapBuilder.solid_model("DecorRockB", "res://art/world/rock_smallA.glb", Vector3(-26, 0, 14), Vector3(1.4, 0.9, 1.4), 1.6))
	host.add_child(MapBuilder.solid_model("DecorBushA", "res://art/world/plant_bush.glb", Vector3(-15, 0, 11), Vector3(1.2, 0.8, 1.2), 2.0))
	host.add_child(MapBuilder.solid_model("DecorBushB", "res://art/world/plant_bush.glb", Vector3(-21, 0, 24), Vector3(1.2, 0.8, 1.2), 2.0))


static func _zone_f_boundary(host: Node3D) -> void:
	var rim := [
		Vector3(36, 0, 8), Vector3(-36, 0, 4), Vector3(8, 0, 38), Vector3(-6, 0, -38),
		Vector3(32, 0, -24), Vector3(-32, 0, -20), Vector3(28, 0, 32), Vector3(-28, 0, 34),
	]
	var i := 0
	for at in rim:
		i += 1
		host.add_child(MapBuilder.solid_model("BoundaryRock%d" % i, "res://art/world/rock_largeA.glb", at, Vector3(2.6, 1.6, 2.4), 2.4))
		if i % 2 == 0:
			host.add_child(MapBuilder.solid_model("BoundaryTree%d" % i, "res://art/world/tree_pineTallA.glb", at + Vector3(3.0, 0, -2.0), Vector3(1.0, 4.0, 1.0), 2.4))


static func _grass_cover(world: Node3D) -> void:
	var packed := load("res://art/world/ground_grass.glb") as PackedScene
	if packed == null:
		return
	var cover := Node3D.new()
	cover.name = "GrassCover"
	world.add_child(cover)
	# Denser near settlement, thinner at rim — intentional clusters, not a full 20×20 grid.
	var spots := [
		Vector3(-4, 0.05, 8), Vector3(4, 0.05, 8), Vector3(0, 0.05, 4), Vector3(10, 0.05, 2),
		Vector3(14, 0.05, -4), Vector3(-10, 0.05, 14), Vector3(-18, 0.05, 18), Vector3(18, 0.05, 14),
		Vector3(-8, 0.05, -12), Vector3(6, 0.05, -8), Vector3(-20, 0.05, 8), Vector3(22, 0.05, 0),
	]
	for at in spots:
		var tile := packed.instantiate() as Node3D
		tile.scale = Vector3(6.0, 1.0, 6.0)
		tile.position = at
		cover.add_child(tile)
