extends SceneTree

## Measures capsule, visual drop, and foot bone height vs a y=0 floor.


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 1, 20)
	shape.shape = box
	floor_body.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var packed := load("res://scenes/player/player.tscn") as PackedScene
	var player := packed.instantiate() as CharacterBody3D
	player.owner_peer_id = 2
	player.position = Vector3(0, 0.05, 0)
	world.add_child(player)
	for _i in 12:
		await physics_frame
	var visual := player.get_node_or_null("Visual") as Node3D
	var model := visual.get_node_or_null("Model") if visual else null
	var skeleton: Skeleton3D = null
	if model:
		skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
		if skeleton == null:
			for child in model.get_children():
				if child is Skeleton3D:
					skeleton = child
					break
	print("BODY_Y=", player.global_position.y)
	print("ON_FLOOR=", player.is_on_floor())
	print("VISUAL_LOCAL_Y=", visual.position.y if visual else -999)
	print("VISUAL_GLOBAL_Y=", visual.global_position.y if visual else -999)
	if skeleton:
		print("SKELETON=", skeleton.name, " bones=", skeleton.get_bone_count())
		for bone_name in ["foot_l", "foot_r", "ball_l", "ball_r", "pelvis", "root", "Root"]:
			var idx := skeleton.find_bone(bone_name)
			if idx < 0:
				continue
			var origin := skeleton.global_transform * skeleton.get_bone_global_pose(idx).origin
			print("BONE ", bone_name, " y=", origin.y, " xyz=", origin)
		# AABB of skinned meshes
		var min_y := 999.0
		for mesh in _meshes(model):
			var aabb: AABB = mesh.global_transform * mesh.get_aabb()
			min_y = minf(min_y, aabb.position.y)
		print("MESH_MIN_Y=", min_y)
	else:
		print("NO_SKELETON")
		if model:
			for child in model.get_children():
				print("MODEL_CHILD ", child.name, " ", child.get_class())
	quit(0)


func _meshes(node: Node) -> Array:
	var out: Array = []
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		out.append_array(_meshes(child))
	return out
