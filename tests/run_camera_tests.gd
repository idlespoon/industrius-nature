extends SceneTree

## Turns the view all the way round at many steep and narrow spots on every planet and checks that the camera
## always sits above the ground it can see, clear of it, with nothing solid between it and the player.

const Site = preload("res://scenes/space/planet_site.gd")
const Galaxy = preload("res://game/galaxy.gd")

class Walker extends CharacterBody3D:
	var riding: Node3D = null
	func is_local_owner() -> bool:
		return true

var failed := 0
var walker: Walker
var rig: Node3D


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failed += 1


func _view() -> Vector3:
	return (rig.get_node("SpringArm3D/Camera3D") as Camera3D).get_camera_transform().origin


func _settle() -> void:
	for _i in 2:
		await physics_frame
	await process_frame


func _initialize() -> void:
	await process_frame
	walker = Walker.new()
	walker.collision_layer = 2
	var capsule := CollisionShape3D.new()
	capsule.shape = CapsuleShape3D.new()
	capsule.shape.radius = 0.35
	capsule.shape.height = 1.8
	capsule.position.y = 0.9
	walker.add_child(capsule)
	var scene: Node = load("res://scenes/player/player.tscn").instantiate()
	rig = scene.get_node("CameraRig")
	scene.remove_child(rig)
	rig.owner = null
	for child in rig.find_children("*", "", true, false):
		child.owner = null
	scene.free()
	walker.add_child(rig)
	root.add_child(walker)
	rig.position.y = 1.2
	var arm := rig.get_node("SpringArm3D") as SpringArm3D
	for id: String in Galaxy.SITES:
		if not str(Galaxy.SITES[id].get("biome", "")) in Site.BIOMES or str(Galaxy.SITES[id].kind) != "planet":
			continue
		if bool(Galaxy.SITES[id].get("wide", false)): # its ground is made in tiles by wide_site.gd, which this test can't build
			print("NOT LOOKED AT: ", id)
			continue
		var site: Node3D = Site.new()
		site.setup(id)
		site.position = Vector3.ZERO
		site._ground_mesh()
		site._build_ground()
		var holder := Node3D.new()
		root.add_child(holder)
		var ground: Node = site.get_node("Ground")
		site.remove_child(ground)
		holder.add_child(ground)
		await _settle()
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var under := 0
		var hidden := 0
		var tried := 0
		var worst := INF
		var spots := 0
		while spots < 14:
			var x := rng.randf_range(-150, 150)
			var z := rng.randf_range(-150, 150)
			var slope := Vector2(site.height(x + 1, z) - site.height(x - 1, z), site.height(x, z + 1) - site.height(x, z - 1)).length() * 0.5
			if slope < (0.9 if spots < 9 else 0.3) or slope > 2.2:
				continue
			spots += 1
			walker.global_position = Vector3(x, site.height(x, z) + 0.35 * (sqrt(1.0 + slope * slope) - 1.0), z)
			for low in [1.2, 0.45]:
				rig.position.y = low
				for turn in 12:
					rig.rotation.y = TAU * turn / 12.0
					for tilt in [-0.6, -0.1, 0.4]:
						rig.pitch = tilt
						arm.rotation.x = tilt
						rig.place_view(10.0)
						var at := _view()
						var gap: float = at.y - site.height(at.x, at.z)
						tried += 1
						worst = minf(worst, gap)
						if gap < 0.08:
							under += 1
						if not walker.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(rig.global_position, at, 1)).is_empty():
							hidden += 1
		_check(under == 0 and hidden == 0, "%s: %d views, %d in or under the ground, %d behind something, lowest %.2f m above it" % [id, tried, under, hidden, worst])
		holder.free()
		site.free()
	await _room(arm)
	print("OK" if failed == 0 else "FAIL %d checks" % failed)
	quit(1 if failed else 0)


## A room as big as a ship's cockpit: the view stays inside, and in the open it keeps its full distance.
func _room(arm: SpringArm3D) -> void:
	var room := StaticBody3D.new()
	for side: Array in [[Vector3(0, -0.5, 0), Vector3(12, 1, 8)], [Vector3(0, 5.5, 0), Vector3(12, 1, 8)], [Vector3(-6.5, 2.5, 0), Vector3(1, 5, 8)], [Vector3(6.5, 2.5, 0), Vector3(1, 5, 8)], [Vector3(0, 2.5, -4.5), Vector3(12, 5, 1)], [Vector3(0, 2.5, 4.5), Vector3(12, 5, 1)]]:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = side[1]
		shape.position = side[0]
		room.add_child(shape)
	root.add_child(room)
	rig.position.y = 1.2
	await _settle()
	var out := 0
	for x in [-5.6, -3.0, 0.0, 5.6]:
		for z in [-3.6, 0.0, 3.6]:
			walker.global_position = Vector3(x, 0, z)
			for turn in 16:
				rig.rotation.y = TAU * turn / 16.0
				for tilt in [-0.6, 0.0, 0.4]:
					rig.pitch = tilt
					arm.rotation.x = tilt
					rig.place_view(10.0)
					var at := _view()
					if absf(at.x) > 5.92 or absf(at.z) > 3.92 or at.y < 0.08 or at.y > 4.92:
						out += 1
	_check(out == 0, "in a room the view never leaves it: %d of 576 outside" % out)
	room.free()
	await _settle()
	arm.rotation.x = 0.0
	rig.pitch = 0.0
	await _settle()
	rig.place_view(10.0)
	_check(absf(rig.global_position.distance_to(_view()) - Vector3(rig.shoulder_offset, rig.shoulder_rise, arm.spring_length).length()) < 0.05, "in the open the view keeps its distance")
