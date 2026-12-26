extends SceneTree

## Pictures of the main menu's background with several ships and poses, and of the menu itself. Opens a window.
## godot --path . --resolution 1920x1080 -s tests/menu_picture.gd    OUT is the folder for the pictures.

const MenuScene = preload("res://scenes/boot/menu_scene.gd")


func _initialize() -> void:
	var out := OS.get_environment("OUT")
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	var poses := OS.get_environment("POSES")
	for line in poses.split(";", false):
		var part := line.split(",")
		MenuScene.hero = part[0]
		MenuScene.turn = Vector3(float(part[1]), float(part[2]), float(part[3]))
		MenuScene.spot = Vector3(float(part[4]), float(part[5]), float(part[6]))
		MenuScene.long = float(part[7])
		var layer := CanvasLayer.new()
		root.add_child(layer)
		var scene := MenuScene.new()
		scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		layer.add_child(scene)
		for i in 40:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, part[0], line.md5_text().left(4)])
		print("%s %s_%s" % [line, part[0], line.md5_text().left(4)])
		layer.free()
	if OS.has_environment("MENU"):
		change_scene_to_file("res://scenes/boot/boot.tscn")
		await create_timer(5.0).timeout
		root.get_texture().get_image().save_png(out + "/menu.png")
		var frames := []
		for i in 60:
			frames.append(Time.get_ticks_usec())
			await process_frame
		print("60 frames in %d ms" % ((frames[-1] - frames[0]) / 1000))
		for i in 8:
			await process_frame
			root.get_texture().get_image().save_png("%s/frame_%d.png" % [out, i])
		for caption: String in ["Character", "Host a game", "What's new"]:
			current_scene._on_tab(caption)
			await create_timer(1.5).timeout
			root.get_texture().get_image().save_png("%s/page_%s.png" % [out, caption.to_lower().left(4)])
	quit()
