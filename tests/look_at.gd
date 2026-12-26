extends SceneTree

## Close pictures of what people wear, side by side. tools/moves/look_at.sh <folder> <boots|suit|body|hair> [model:look:skin:hair ...]
## look is what Arsenal.SETS wear in the four slots, such as ,nomad,nomad,nomad.

const Look = preload("res://scenes/player/character_visual.gd")
const Gear = preload("res://scenes/player/gear_visual.gd")
const CELL := 420

class Doll extends Node3D:
	var character_id := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	(floor_mesh.mesh as PlaneMesh).size = Vector2(60, 60)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.42, 0.43, 0.45)
	floor_mesh.material_override = paint
	world.add_child(floor_mesh)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0)
	sun.shadow_enabled = not OS.has_environment("NO_SHADOW")
	sun.light_energy = 1.3
	world.add_child(sun)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color(0.62, 0.67, 0.72)
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.75, 0.8, 0.88)
	air.environment.ambient_light_energy = 0.7
	world.add_child(air)
	var camera := Camera3D.new()
	camera.near = 0.02
	camera.fov = 20.0
	world.add_child(camera)
	camera.make_current()
	# Which way it is seen from, how far away and how high the middle is.
	var views: Array = {
		"boots": [[-55.0, 1.7, 0.13, 12.0], [-120.0, 1.7, 0.13, 6.0], [150.0, 1.7, 0.13, 20.0], [-80.0, 1.5, 0.05, -12.0]],
		"body": [[-20.0, 6.2, 0.93, 4.0], [-90.0, 6.2, 0.93, 4.0], [160.0, 6.2, 0.93, 4.0]],
		"suit": [[-25.0, 3.0, 1.25, 4.0], [-85.0, 3.0, 0.75, 4.0], [165.0, 3.0, 1.2, 6.0], [20.0, 3.0, 0.6, 4.0]],
		"hair": [[-3.0, 1.6, 1.58, 3.0], [-40.0, 1.6, 1.58, 5.0], [-90.0, 2.0, 1.62, 5.0], [170.0, 2.0, 1.62, 10.0]],
	}[args[1]]
	var people := args.slice(2)
	var sheet := Image.create(CELL * views.size(), CELL * people.size(), false, Image.FORMAT_RGB8)
	for row in people.size():
		var who := people[row].split(":", true, 3) # the hair may have a color: female_bob:auburn
		var doll := Doll.new()
		doll.character_id = "doll%d" % row
		var visual := Node3D.new()
		visual.name = "Visual"
		doll.add_child(visual)
		world.add_child(doll)
		var anim := Look.rebuild(doll, who[0], who[2] if who.size() > 2 else "light", who[3] if who.size() > 3 else "none")
		Look.play_locomotion(anim, 0, "", false)
		Gear.apply(doll, who[1] if who.size() > 1 else ",,,")
		for i in 90:
			await process_frame
		Look.align_soles(doll)
		for column in views.size():
			var view: Array = views[column]
			var middle := Vector3(0, view[2], 0)
			var turn := deg_to_rad(view[0])
			var up := deg_to_rad(view[3])
			camera.look_at_from_position(middle + Vector3(sin(turn) * cos(up), sin(up), -cos(turn) * cos(up)) * float(view[1]), middle)
			for i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			var side := mini(picture.get_width(), picture.get_height())
			picture = picture.get_region(Rect2i((picture.get_width() - side) / 2, (picture.get_height() - side) / 2, side, side))
			picture.resize(CELL, CELL, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(picture, Rect2i(0, 0, CELL, CELL), Vector2i(column * CELL, row * CELL))
		doll.queue_free()
		await process_frame
	sheet.save_png("%s/%s.png" % [args[0], OS.get_environment("NAME") if OS.has_environment("NAME") else args[1]])
	print("filmed %s" % args[1])
	quit()
