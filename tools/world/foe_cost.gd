extends SceneTree

## How long each kind of enemy takes to appear for the first and the second time.
## Run: godot --path . -s tools/world/foe_cost.gd

func _initialize() -> void:
	await process_frame
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0, 2, 8)
	for kind in ["raider", "raider_gunner", "raptor", "mech_siege", "skitter", "gnasher", "drifter_moth", "enforcer", "trilobite", "void_adept", "brood_giant"]:
		var took := []
		for i in 2:
			var began := Time.get_ticks_msec()
			var foe = load("res://scenes/enemies/robot.gd").new()
			foe.kind_id = kind
			root.add_child(foe)
			took.append(Time.get_ticks_msec() - began)
			await process_frame
			await process_frame
			took.append(Time.get_ticks_msec() - began)
			foe.free()
		print("foe ", kind, " made, drawn, again, drawn ms ", took)
	quit()
