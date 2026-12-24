extends SceneTree

const CharacterVisual = preload("res://scenes/player/character_visual.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 0.2, 8)
	shape.shape = box
	shape.position = Vector3(0, -0.1, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)
	var player: Node3D = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector3(0, 0.1, 0)
	root.add_child(player)
	for _i in 16:
		await physics_frame
		await process_frame
	var WorldModels = load("res://game/world_models.gd")
	var packed := load(WorldModels.item_path("basic_firearm")) as PackedScene
	var sample := packed.instantiate() as Node3D
	player.add_child(sample)
	sample.transform = Transform3D.IDENTITY
	var points: PackedVector3Array = CharacterVisual._hold_points(sample)
	var low: Array[Vector3] = []
	for point in points:
		if point.y <= 0.04:
			low.append(point)
	print("LOW COUNT ", low.size())
	for point in low:
		print("  low ", point)
	sample.free()
	CharacterVisual.attach_held(player, Items.catalog().get_def("basic_firearm"))
	await process_frame
	var held := player.find_child("HeldItem", true, false) as Node3D
	var info: Dictionary = CharacterVisual._grip_info(CharacterVisual._hold_points(held), true, false, false)
	var grip: Vector3 = held.global_transform * (info.grip as Vector3)
	var tip: Vector3 = held.global_transform * (info.tip as Vector3)
	var skeleton := player.find_child("Skeleton3D", true, false) as Skeleton3D
	skeleton.force_update_all_bone_transforms()
	var bone := skeleton.find_bone("hand_r")
	var hand := skeleton.global_transform * skeleton.get_bone_global_pose(bone)
	print("HAND ", hand.origin)
	print("GRIP ", grip, " dist ", grip.distance_to(hand.origin))
	print("TIP ", tip)
	print("BARREL ", (tip - grip).normalized())
	print("FACING ", -player.get_node("Visual").global_transform.basis.z)
	print("HELD BASIS Z ", held.global_transform.basis.z.normalized())
	quit(0)
