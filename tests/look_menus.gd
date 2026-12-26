extends SceneTree

## Pictures of the two places where a player chooses a look. Needs a display and an empty APPDATA folder.
##   godot --path . --resolution 1280x720 -s tests/look_menus.gd -- <picture folder>

var _out := ""


func _initialize() -> void:
	_run()


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, label])
	print("filmed ", label)


func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://scenes/boot/boot.tscn")
	await create_timer(1.5).timeout
	var boot := current_scene
	boot._show_page("Character")
	await create_timer(0.5).timeout
	if boot.get("_hair_color") != null:
		boot._hair.select(1)
		boot._hair_color.select(4)
		boot._refresh_preview()
	await create_timer(2.5).timeout
	await _shot("look_start")
	print("size ", boot._preview.size, " seen ", boot._preview._viewport.size, " scale ", boot._preview.get_screen_transform().get_scale(), " 3d ", boot._preview._viewport.scaling_3d_scale)
	boot.queue_free()
	var menu: CanvasLayer = load("res://scenes/player/in_game_menu.gd").new()
	root.add_child(menu)
	menu.show_menu("regular_female", "light", "female_bob:auburn", ",aegis,,")
	menu._show_tab("Character")
	await create_timer(2.5).timeout
	await _shot("look_game")
	quit()
