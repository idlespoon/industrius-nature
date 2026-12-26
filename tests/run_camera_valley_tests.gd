extends SceneTree

## The view in Industria Valley, among its houses, rocks and slopes, and behind every kind of vehicle there and
## on steep ground: nothing solid may stand between the camera and whoever it follows, or touch the camera.

class Walker extends CharacterBody3D:
	var riding: Node3D = null
	func is_local_owner() -> bool:
		return true

var failed := 0
var walker: Walker
var rig: Node3D
var arm: SpringArm3D
var space: PhysicsDirectSpaceState3D


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failed += 1


## Turns all the way round. Returns how many views are blocked or touch something.
func _look_round(turns: int, tilts: Array) -> int:
	var bad := 0
	for turn in turns:
		rig.rotation.y = TAU * turn / turns
		for tilt: float in tilts:
			rig.pitch = tilt
			arm.rotation.x = tilt
			rig.place_view(10.0)
			var at := (arm.get_node("Camera3D") as Camera3D).get_camera_transform().origin
			var skip: Array[RID] = [walker.get_rid()]
			if walker.riding != null:
				skip.append((walker.riding as CollisionObject3D).get_rid())
			var ray := PhysicsRayQueryParameters3D.create(at - arm.global_basis.z * rig._back, at, 1, skip) # from beside the shoulder, where the view looks past the player
			var touch := PhysicsShapeQueryParameters3D.new()
			touch.shape = SphereShape3D.new()
			touch.shape.radius = 0.07
			touch.transform.origin = at
			touch.collision_mask = 1
			touch.exclude = skip
			var wall := space.intersect_ray(ray)
			var near := space.intersect_shape(touch, 1)
			if not wall.is_empty() or not near.is_empty():
				bad += 1
				if OS.has_environment("WHERE"):
					var what: Object = wall.collider if not wall.is_empty() else near[0].collider
					print("PASS? %s from %s to %s: %s %s side %.2f rise %.2f back %.2f, %.2f from the start" % ["wall" if not wall.is_empty() else "touch", rig.global_position, at, (what as Node).get_path(), turn, rig._side, rig._rise, rig._back, rig.global_position.distance_to(wall.position) if not wall.is_empty() else -1.0])
	return bad


func _initialize() -> void:
	await process_frame
	var world: Node3D = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(world)
	for _i in 6:
		await physics_frame
	walker = Walker.new()
	walker.collision_layer = 2
	var scene: Node = load("res://scenes/player/player.tscn").instantiate()
	rig = scene.get_node("CameraRig")
	scene.remove_child(rig)
	rig.owner = null
	for child in rig.find_children("*", "", true, false):
		child.owner = null
	scene.free()
	walker.add_child(rig)
	root.add_child(walker)
	arm = rig.get_node("SpringArm3D")
	rig.position.y = 1.2
	await physics_frame
	space = walker.get_world_3d().direct_space_state
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var body := CapsuleShape3D.new()
	body.radius = 0.35
	body.height = 1.8
	var spots: Array[Vector3] = []
	var steep: Array[Vector3] = []
	var tries := 0
	while spots.size() < 160 and tries < 6000:
		tries += 1
		var x := rng.randf_range(-70, 70)
		var z := rng.randf_range(-180, 110)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 60, z), Vector3(x, -30, z), 1))
		if hit.is_empty() or not (hit.position as Vector3).is_finite() or hit.normal.y < 0.6:
			continue
		var room := PhysicsShapeQueryParameters3D.new()
		room.shape = body
		room.transform.origin = hit.position + Vector3(0, 1.15, 0)
		room.collision_mask = 1
		if not space.intersect_shape(room, 1).is_empty():
			continue
		# Half of the places are beside something: a wall, a rock or a slope.
		var beside: bool = hit.normal.y < 0.9
		for way in 8:
			beside = beside or not space.intersect_ray(PhysicsRayQueryParameters3D.create(hit.position + Vector3(0, 1, 0), hit.position + Vector3(0, 1, 0) + Vector3(1.6, 0, 0).rotated(Vector3.UP, way * PI / 4), 1)).is_empty()
		if beside or spots.size() < 80 and rng.randf() < 0.2:
			spots.append(hit.position)
			if hit.normal.y < 0.9:
				steep.append(hit.position)
	var bad := 0
	for at in spots:
		walker.global_position = at + Vector3(0, 0.03, 0)
		bad += _look_round(16, [-0.6, -0.1, 0.4])
	_check(spots.size() > 60 and bad == 0, "on foot in the valley: %d places, %d steep, %d of %d views blocked" % [spots.size(), steep.size(), bad, spots.size() * 48])
	var catalog: Dictionary = load("res://game/vehicle_catalog.gd").DEFS
	var kinds := 0
	bad = 0
	var worst := ""
	for id: String in catalog:
		var def: Dictionary = catalog[id]
		kinds += 1
		var ride := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = def.get("size", Vector3(2.4, 1.6, 4.5))
		shape.position.y = shape.shape.size.y * 0.5
		ride.add_child(shape)
		root.add_child(ride)
		walker.riding = ride
		arm.spring_length = float(def.camera)
		rig.shoulder_offset = 0.0
		var here := 0
		for i in range(0, spots.size(), 8):
			ride.global_position = spots[i] + Vector3(0, 0.4, 0)
			walker.global_position = ride.global_position + (def.seats as Array)[0]
			await physics_frame
			# A seat inside a tree or a wall is no place to look from.
			var room := PhysicsShapeQueryParameters3D.new()
			room.shape = SphereShape3D.new()
			room.shape.radius = 0.25
			room.transform.origin = rig.global_position
			room.collision_mask = 1
			room.exclude = [ride.get_rid()]
			if space.intersect_shape(room, 1).is_empty():
				here += _look_round(12, [-0.6, 0.0, 0.4])
		bad += here
		if here > 0:
			worst += " %s %d" % [id, here]
		ride.free()
		walker.riding = null
	_check(kinds > 5 and bad == 0, "behind %d kinds of vehicle: %d views blocked%s" % [kinds, bad, worst])
	print("OK" if failed == 0 else "FAIL %d checks" % failed)
	quit(1 if failed else 0)
