extends RefCounted

## Builds the expanded 4x test range while leaving the probe lane clear.

const WORLD_LAYER := 1


static func dress(world: Node3D) -> void:
	var host := Node3D.new()
	host.name = "Terrain"
	world.add_child(host)
	_hills(host)
	_cabin(host)
	_factory(host)
	_climb_course(host)
	_combat_yard(host)
	_scatter(host)


static func solid_model(node_name: String, path: String, at: Vector3, box_size: Vector3, scale: float = 1.0) -> StaticBody3D:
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
	var packed := load(path) as PackedScene
	if packed:
		var visual := packed.instantiate() as Node3D
		visual.scale = Vector3.ONE * scale
		body.add_child(visual)
	return body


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
		var slope := solid_model("Slope%d" % i, "res://art/world/cliff_blockSlope_rock.glb", at + Vector3(3.2, 0, 0), Vector3(3.2, 1.4, 3.2), 3.4)
		host.add_child(slope)


static func _cabin(host: Node3D) -> void:
	var origin := Vector3(-32, 0, 18)
	host.add_child(solid_model("CabinFloor", "res://art/world/building/floor.glb", origin, Vector3(8.0, 0.2, 8.0), 4.0))
	host.add_child(solid_model("CabinWallN", "res://art/world/building/wall.glb", origin + Vector3(0, 0, -4), Vector3(8.0, 3.0, 0.3), 4.0))
	host.add_child(solid_model("CabinDoorL", "res://art/world/building/wall-doorway-square.glb", origin + Vector3(-2.6, 0, 4), Vector3(2.6, 3.0, 0.3), 4.0))
	host.add_child(solid_model("CabinDoorR", "res://art/world/building/wall.glb", origin + Vector3(2.6, 0, 4), Vector3(2.6, 3.0, 0.3), 4.0))
	host.add_child(solid_model("CabinWallW", "res://art/world/building/wall.glb", origin + Vector3(-4, 0, 0), Vector3(0.3, 3.0, 8.0), 4.0))
	host.add_child(solid_model("CabinWallE", "res://art/world/building/wall.glb", origin + Vector3(4, 0, 0), Vector3(0.3, 3.0, 8.0), 4.0))
	host.add_child(solid_model("CabinRoof", "res://art/world/building/roof-flat-center.glb", origin + Vector3(0, 3.0, 0), Vector3(8.2, 0.25, 8.2), 4.0))
	host.add_child(solid_model("CabinStairs", "res://art/world/building/stairs-open.glb", origin + Vector3(2.4, 0, 1.2), Vector3(1.6, 1.6, 2.4), 3.2))


static func _factory(host: Node3D) -> void:
	var origin := Vector3(34, 0, -26)
	host.add_child(solid_model("FactoryFloor", "res://art/world/building/floor.glb", origin, Vector3(10.0, 0.2, 8.0), 4.5))
	host.add_child(solid_model("FactoryWallN", "res://art/world/factory/structure-wall.glb", origin + Vector3(0, 0, -4), Vector3(10.0, 3.2, 0.35), 4.0))
	host.add_child(solid_model("FactoryDoorL", "res://art/world/factory/structure-doorway.glb", origin + Vector3(-3.2, 0, 4), Vector3(3.2, 3.2, 0.35), 4.0))
	host.add_child(solid_model("FactoryDoorR", "res://art/world/factory/structure-wall.glb", origin + Vector3(3.2, 0, 4), Vector3(3.2, 3.2, 0.35), 4.0))
	host.add_child(solid_model("FactoryWallW", "res://art/world/factory/structure-wall.glb", origin + Vector3(-5, 0, 0), Vector3(0.35, 3.2, 8.0), 4.0))
	host.add_child(solid_model("FactoryWallE", "res://art/world/factory/structure-wall.glb", origin + Vector3(5, 0, 0), Vector3(0.35, 3.2, 8.0), 4.0))
	host.add_child(solid_model("FactoryMachine", "res://art/props/factory/machine.glb", origin + Vector3(-2.2, 0, -1.4), Vector3(2.2, 2.0, 2.2), 3.0))


static func _climb_course(host: Node3D) -> void:
	host.add_child(solid_model("ClimbWallA", "res://art/world/building/wall.glb", Vector3(-18, 0, -22), Vector3(0.4, 4.4, 6.0), 4.2))
	host.add_child(solid_model("ClimbWallB", "res://art/world/factory/structure-wall.glb", Vector3(-14, 0, -24), Vector3(6.0, 3.2, 0.4), 4.0))
	host.add_child(solid_model("ClimbLedge", "res://art/world/cliff_blockHalf_rock.glb", Vector3(-16, 0, -18), Vector3(3.4, 1.6, 3.4), 3.6))
	host.add_child(solid_model("ClimbTower", "res://art/world/cliff_block_rock.glb", Vector3(-22, 0, -18), Vector3(3.6, 3.6, 3.6), 4.4))


static func _combat_yard(host: Node3D) -> void:
	host.add_child(solid_model("YardCoverA", "res://art/props/survival/barrel.glb", Vector3(-8, 0, 30), Vector3(1.0, 1.2, 1.0), 1.4))
	host.add_child(solid_model("YardCoverB", "res://art/props/survival/chest.glb", Vector3(6, 0, 32), Vector3(1.2, 0.9, 0.9), 1.4))
	host.add_child(solid_model("YardRock", "res://art/world/rock_largeA.glb", Vector3(0, 0, 36), Vector3(2.4, 1.4, 2.2), 2.2))
	host.add_child(solid_model("YardWall", "res://art/world/building/wall.glb", Vector3(12, 0, 30), Vector3(6.0, 2.4, 0.35), 3.6))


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
