extends SceneTree

const InGameMenuScript = preload("res://scenes/player/in_game_menu.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var dir := ProjectSettings.globalize_path("res://docs/0_1_0a_r4")
	DirAccess.make_dir_recursive_absolute(dir)
	var menu: CanvasLayer = InGameMenuScript.new()
	root.add_child(menu)
	await process_frame
	menu.call("show_menu", "regular_male", "dark", "none")
	var size := DisplayServer.window_get_size()
	menu.call("_fit_panel")
	await process_frame
	await process_frame
	await process_frame
	var rect: Rect2 = menu.call("panel_rect")
	var view := root.get_visible_rect()
	print("MENU %dx%d panel=%s view=%s window=%s" % [int(view.size.x), int(view.size.y), str(rect), str(view), str(size)])
	var image := root.get_viewport().get_texture().get_image()
	if image:
		image.save_png(dir.path_join("menu_window_%dx%d.png" % [size.x, size.y]))
	var scroll := menu.get("_scroll") as ScrollContainer
	if scroll:
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
		await process_frame
		await process_frame
		var scrolled := root.get_viewport().get_texture().get_image()
		if scrolled:
			scrolled.save_png(dir.path_join("menu_window_%dx%d_scrolled.png" % [size.x, size.y]))
	menu.call("close")
	quit(0)
