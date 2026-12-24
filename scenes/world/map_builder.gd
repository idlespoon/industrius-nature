extends RefCounted

## Builds the expanded 4x test range while leaving the probe lane clear.

const WORLD_LAYER := 1
const CollisionShapes = preload("res://game/collision_shapes.gd")


static func dress(world: Node3D) -> void:
	var host := Node3D.new()
	host.name = "Terrain"
	world.add_child(host)
	_ground(world)
	_hills(host)
	_cabin(host)
	_factory(host)
	_climb_course(host)
	_combat_yard(host)
	_scatter(host)


static func solid_model(node_name: String, path: String, at: Vector3, box_size: Vector3, _scale: float = 1.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = box_size
	shape.shape = box
	shape.position = Vector3(0.0, box_size.y * 0.5, 0.0)
	body.add_child(shape)
	var WorldModels = load("res://game/world_models.gd")
	var yaw := 90.0 if box_size.x > box_size.z and path.contains("wall") else 0.0
	WorldModels.show_fitted(body, path, box_size, Vector3.ZERO, yaw)
	return body


static func slope_model(node_name: String, path: String, at: Vector3, box_size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	body.position = at
	CollisionShapes.add_wedge(body, box_size, 0.0)
	var WorldModels = load("res://game/world_models.gd")
	WorldModels.show_fitted(body, path, box_size, Vector3.ZERO, 0.0)
	return body


static func doorway_model(node_name: String, path: String, at: Vector3, box_size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	body.position = at
	CollisionShapes.add_doorway(body, box_size, 0.0)
	var WorldModels = load("res://game/world_models.gd")
	var yaw := 90.0 if box_size.x > box_size.z and path.contains("wall") else 0.0
	WorldModels.show_fitted(body, path, box_size, Vector3.ZERO, yaw)
	return body


static func _ground(world: Node3D) -> void:
	var ground_mesh := world.get_node_or_null("Ground/MeshInstance3D") as MeshInstance3D
	if ground_mesh:
		ground_mesh.visible = false
	var packed := load("res://art/world/ground_grass.glb") as PackedScene
	if packed == null:
		return
	var cover := Node3D.new()
	cover.name = "GrassCover"
	world.add_child(cover)
	for x in range(-10, 10):
		for z in range(-10, 10):
			var tile := packed.instantiate() as Node3D
			tile.scale = Vector3(8.0, 1.0, 8.0)
			tile.position = Vector3(float(x) * 8.0 + 4.0, 0.05, float(z) * 8.0 + 4.0)
			cover.add_child(tile)
	_grass_clumps(cover)


static func _grass_clumps(cover: Node3D) -> void:
	var packed := load("res://art/props/survival/grass-large.glb") as PackedScene
	if packed == null:
		packed = load("res://art/props/survival/grass.glb") as PackedScene
	if packed == null:
		return
	var spots := [
		Vector3(-6, 0, 8), Vector3(5, 0, 9), Vector3(-9, 0, -4), Vector3(11, 0, -6),
		Vector3(3, 0, 14), Vector3(-14, 0, 3), Vector3(16, 0, 4), Vector3(-4, 0, -12),
		Vector3(9, 0, 12), Vector3(-18, 0, -6), Vector3(20, 0, -8), Vector3(-8, 0, 18),
	]
	for at in spots:
		var clump := packed.instantiate() as Node3D
		clump.position = at
		clump.scale = Vector3.ONE * 2.2
		cover.add_child(clump)


static func _tile_wall(body: Node, path: String, box_size: Vector3) -> void:
	var old := body.get_node_or_null("AssetModel")
	if old:
		old.free()
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var WorldModels = load("res://game/world_models.gd")
	var along_x := box_size.x >= box_size.z
	var length := box_size.x if along_x else box_size.z
	var count := maxi(1, int(round(length / 2.0)))
	var span := length / float(count)
	for i in count:
		var segment := packed.instantiate() as Node3D
		segment.name = "WallSeg%d" % i
		segment.rotation_degrees.y = 90.0 if along_x else 0.0
		body.add_child(segment)
		var target := Vector3(span, box_size.y, box_size.z) if along_x else Vector3(box_size.x, box_size.y, span)
		WorldModels.fit(segment, target)
		var cursor := -length * 0.5 + span * (float(i) + 0.5)
		var offset := Vector3(cursor, 0.0, 0.0) if along_x else Vector3(0.0, 0.0, cursor)
		WorldModels.ground(segment, offset)


static func _tile_surface(body: Node, path: String, box_size: Vector3, tile_x: float, tile_z: float) -> void:
	var old := body.get_node_or_null("AssetModel")
	if old:
		old.free()
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var WorldModels = load("res://game/world_models.gd")
	var count_x := maxi(1, int(round(box_size.x / tile_x)))
	var count_z := maxi(1, int(round(box_size.z / tile_z)))
	var span_x := box_size.x / float(count_x)
	var span_z := box_size.z / float(count_z)
	for x in count_x:
		for z in count_z:
			var tile := packed.instantiate() as Node3D
			tile.name = "Tile_%d_%d" % [x, z]
			body.add_child(tile)
			WorldModels.fit(tile, Vector3(span_x, box_size.y, span_z))
			var at := Vector3(
				-box_size.x * 0.5 + span_x * (float(x) + 0.5),
				0.0,
				-box_size.z * 0.5 + span_z * (float(z) + 0.5)
			)
			WorldModels.ground(tile, at)


static func _hills(host: Node3D) -> void:
	var spots := [
		Vector3(24, 0, 22), Vector3(28, 0, 20), Vector3(26, 0, 26),
		Vector3(-30, 0, 24), Vector3(-26, 0, 28), Vector3(32, 0, -28),
	]
	var i := 0
	for at in spots:
		i += 1
		var hill := solid_model("Hill%d" % i, "res://art/world/cliff_block_rock.glb", at, Vector3(4.0, 2.2, 4.0), 4.0)
		host.add_child(hill)
		var slope := slope_model("Slope%d" % i, "res://art/world/cliff_blockSlope_rock.glb", at + Vector3(3.2, 0, 0), Vector3(3.2, 1.4, 3.2))
		host.add_child(slope)


static func _cabin(host: Node3D) -> void:
	var origin := Vector3(-32, 0, 18)
	# Floor tiles are 20 cm tall. Sink the slab so its top meets the ground objects stand on.
	host.add_child(solid_model("CabinFloor", "res://art/world/building/floor.glb", origin + Vector3(0.0, -0.196, 0.0), Vector3(8.0, 0.2, 8.0), 4.0))
	_tile_surface(host.get_node("CabinFloor"), "res://art/world/building/floor.glb", Vector3(8.0, 0.2, 8.0), 2.0, 2.0)
	host.add_child(solid_model("CabinWallN", "res://art/world/building/wall.glb", origin + Vector3(0, 0, -4), Vector3(8.0, 3.0, 0.3), 4.0))
	_tile_wall(host.get_node("CabinWallN"), "res://art/world/building/wall.glb", Vector3(8.0, 3.0, 0.3))
	host.add_child(doorway_model("CabinDoorL", "res://art/world/building/wall-doorway-square.glb", origin + Vector3(-2.6, 0, 4), Vector3(2.6, 3.0, 0.3)))
	host.add_child(solid_model("CabinDoorR", "res://art/world/building/wall.glb", origin + Vector3(2.6, 0, 4), Vector3(2.6, 3.0, 0.3), 4.0))
	host.add_child(solid_model("CabinWallW", "res://art/world/building/wall.glb", origin + Vector3(-4, 0, 0), Vector3(0.3, 3.0, 8.0), 4.0))
	_tile_wall(host.get_node("CabinWallW"), "res://art/world/building/wall.glb", Vector3(0.3, 3.0, 8.0))
	host.add_child(solid_model("CabinWallE", "res://art/world/building/wall.glb", origin + Vector3(4, 0, 0), Vector3(0.3, 3.0, 8.0), 4.0))
	_tile_wall(host.get_node("CabinWallE"), "res://art/world/building/wall.glb", Vector3(0.3, 3.0, 8.0))
	host.add_child(solid_model("CabinRoof", "res://art/world/building/roof-flat-center.glb", origin + Vector3(0, 3.0, 0), Vector3(8.2, 0.25, 8.2), 4.0))
	_tile_surface(host.get_node("CabinRoof"), "res://art/world/building/roof-flat-center.glb", Vector3(8.2, 0.25, 8.2), 2.0, 2.0)
	host.add_child(slope_model("CabinStairs", "res://art/world/building/stairs-open.glb", origin + Vector3(2.4, 0, 1.2), Vector3(1.6, 1.6, 2.4)))


static func _factory(host: Node3D) -> void:
	var origin := Vector3(34, 0, -26)
	# Keep the factory floor top on the same walk surface as the machines placed at y=0.
	host.add_child(solid_model("FactoryFloor", "res://art/world/building/floor.glb", origin + Vector3(0.0, -0.196, 0.0), Vector3(10.0, 0.2, 8.0), 4.5))
	_tile_surface(host.get_node("FactoryFloor"), "res://art/world/building/floor.glb", Vector3(10.0, 0.2, 8.0), 2.0, 2.0)
	host.add_child(solid_model("FactoryWallN", "res://art/world/factory/structure-wall.glb", origin + Vector3(0, 0, -4), Vector3(10.0, 3.2, 0.35), 4.0))
	_tile_wall(host.get_node("FactoryWallN"), "res://art/world/factory/structure-wall.glb", Vector3(10.0, 3.2, 0.35))
	host.add_child(doorway_model("FactoryDoorL", "res://art/world/factory/structure-doorway.glb", origin + Vector3(-3.2, 0, 4), Vector3(3.2, 3.2, 0.35)))
	host.add_child(solid_model("FactoryDoorR", "res://art/world/factory/structure-wall.glb", origin + Vector3(3.2, 0, 4), Vector3(3.2, 3.2, 0.35), 4.0))
	host.add_child(solid_model("FactoryWallW", "res://art/world/factory/structure-wall.glb", origin + Vector3(-5, 0, 0), Vector3(0.35, 3.2, 8.0), 4.0))
	_tile_wall(host.get_node("FactoryWallW"), "res://art/world/factory/structure-wall.glb", Vector3(0.35, 3.2, 8.0))
	host.add_child(solid_model("FactoryWallE", "res://art/world/factory/structure-wall.glb", origin + Vector3(5, 0, 0), Vector3(0.35, 3.2, 8.0), 4.0))
	_tile_wall(host.get_node("FactoryWallE"), "res://art/world/factory/structure-wall.glb", Vector3(0.35, 3.2, 8.0))
	host.add_child(solid_model("FactoryMachine", "res://art/props/factory/machine.glb", origin + Vector3(-2.2, 0, -1.4), Vector3(2.2, 2.0, 2.2), 3.0))


static func _climb_course(host: Node3D) -> void:
	host.add_child(solid_model("ClimbWallA", "res://art/world/building/wall.glb", Vector3(-18, 0, -22), Vector3(0.4, 4.4, 6.0), 4.2))
	_tile_wall(host.get_node("ClimbWallA"), "res://art/world/building/wall.glb", Vector3(0.4, 4.4, 6.0))
	host.add_child(solid_model("ClimbWallB", "res://art/world/factory/structure-wall.glb", Vector3(-14, 0, -24), Vector3(6.0, 3.2, 0.4), 4.0))
	_tile_wall(host.get_node("ClimbWallB"), "res://art/world/factory/structure-wall.glb", Vector3(6.0, 3.2, 0.4))
	host.add_child(solid_model("ClimbLedge", "res://art/world/cliff_blockHalf_rock.glb", Vector3(-16, 0, -18), Vector3(3.4, 1.6, 3.4), 3.6))
	host.add_child(solid_model("ClimbTower", "res://art/world/cliff_block_rock.glb", Vector3(-22, 0, -18), Vector3(3.6, 3.6, 3.6), 4.4))


static func _combat_yard(host: Node3D) -> void:
	host.add_child(solid_model("YardCoverA", "res://art/props/survival/barrel.glb", Vector3(-8, 0, 30), Vector3(1.0, 1.2, 1.0), 1.4))
	host.add_child(solid_model("YardCoverB", "res://art/props/survival/chest.glb", Vector3(6, 0, 32), Vector3(1.2, 0.9, 0.9), 1.4))
	host.add_child(solid_model("YardRock", "res://art/world/rock_largeA.glb", Vector3(0, 0, 36), Vector3(2.4, 1.4, 2.2), 2.2))
	host.add_child(solid_model("YardWall", "res://art/world/building/wall.glb", Vector3(12, 0, 30), Vector3(6.0, 2.4, 0.35), 3.6))
	_tile_wall(host.get_node("YardWall"), "res://art/world/building/wall.glb", Vector3(6.0, 2.4, 0.35))


static func _scatter(host: Node3D) -> void:
	var trees := [
		Vector3(18, 0, 8), Vector3(-20, 0, 6), Vector3(16, 0, -18), Vector3(-24, 0, -8),
		Vector3(40, 0, 12), Vector3(-42, 0, -16), Vector3(8, 0, 42), Vector3(-12, 0, 44),
	]
	var i := 0
	for at in trees:
		i += 1
		var path := "res://art/world/tree_tall.glb" if i % 2 == 0 else "res://art/world/tree_pineTallA.glb"
		host.add_child(solid_model("Tree%d" % i, path, at, Vector3(1.1, 4.2, 1.1), 2.6))
	host.add_child(solid_model("BushA", "res://art/world/plant_bush.glb", Vector3(14, 0, 14), Vector3(1.2, 0.8, 1.2), 2.0))
	host.add_child(solid_model("RockA", "res://art/world/rock_smallA.glb", Vector3(-16, 0, 12), Vector3(1.0, 0.7, 1.0), 2.0))
	host.add_child(solid_model("CampTent", "res://art/props/survival/tent.glb", Vector3(-28, 0, -30), Vector3(3.4, 2.2, 3.4), 4.0))
	host.add_child(solid_model("CampFire", "res://art/props/survival/campfire.glb", Vector3(-25, 0, -28), Vector3(1.2, 0.6, 1.2), 4.0))
