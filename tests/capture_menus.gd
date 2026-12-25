extends SceneTree

## Pictures of the start menu and the panels at a few window sizes. Needs a display.
##   godot --path . -s tests/capture_menus.gd -- <picture folder>

var out := ""


func _initialize() -> void:
	_run()


func shot(label: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, label], 0.9)


func _run() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://scenes/boot/boot.tscn")
	await create_timer(1.5).timeout
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540), Vector2i(1920, 1080)]:
		DisplayServer.window_set_size(size)
		await create_timer(0.5).timeout
		await shot("start_%d" % size.x)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	current_scene.queue_free()
	var ground := ColorRect.new()
	ground.color = Color(0.32, 0.36, 0.34)
	ground.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(ground)
	var hud: CanvasLayer = load("res://scenes/ui/hud.gd").new()
	root.add_child(hud)
	var tracker: CanvasLayer = load("res://scenes/ui/quest_tracker.gd").new()
	root.add_child(tracker)
	var things: Array = []
	for i in 7:
		things.append({"title": "Objective number %d" % i, "icon_id": "item.wood_plank", "have": i, "need": 4, "done": i > 4})
	tracker.apply_quest({"title": "Establish the Industrial Outpost", "done": 2, "total": 7, "objectives": things})
	hud.apply({"hp": 60, "max_hp": 100, "level": 3, "xp": 60, "xp_need": 100, "ammo": 7, "mag": 12, "equipped_uid": "a", "hotbar": [{"uid": "a", "def_id": "basic_firearm", "quantity": 1}, {"uid": "b", "def_id": "ammo_ball", "quantity": 18}]})
	hud.set_prompt("[E] Take the pilot seat", true)
	hud.set_crosshair(true)
	hud.toast("Course set for Rustfall")
	await create_timer(0.3).timeout
	await shot("hud")
	hud.apply({"hp": 15, "max_hp": 100, "level": 3})
	await shot("hud_hurt")
	hud.visible = false
	var menu: CanvasLayer = load("res://scenes/player/in_game_menu.gd").new()
	root.add_child(menu)
	menu.show_menu("regular_male", "dark", "none")
	for tab in ["Character", "Audio", "Controls"]:
		menu._show_tab(tab)
		await create_timer(0.2).timeout
		await shot("menu_" + tab)
	quit()
