extends SceneTree

## How long each landing site takes to build and how long the frame after it takes, as on a server.
## Run: godot --headless --path . -s tools/world/load_cost.gd

const Galaxy = preload("res://game/galaxy.gd")


func _initialize() -> void:
	await process_frame
	for id: String in Galaxy.SITES:
		var kind := str(Galaxy.SITES[id].kind)
		if kind == "valley":
			continue
		var script: GDScript = load("res://scenes/space/%s_site.gd" % kind)
		var began := Time.get_ticks_msec()
		var site: Node3D = script.new()
		site.setup(id)
		root.add_child(site)
		var built := Time.get_ticks_msec()
		for i in 3:
			await process_frame
		var shapes := site.find_children("*", "CollisionShape3D", true, false)
		var faces := 0
		for shape: CollisionShape3D in shapes:
			if shape.shape is ConcavePolygonShape3D:
				faces += shape.shape.get_faces().size() / 3
		print("%s: build %d ms, first frames %d ms, %d shapes, %d triangles" % [id, built - began, Time.get_ticks_msec() - built, shapes.size(), faces])
	quit()
