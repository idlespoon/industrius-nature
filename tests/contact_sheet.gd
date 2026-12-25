extends SceneTree

## Joins pictures into one, three to a row: godot --headless --path . -s res://tests/contact_sheet.gd -- <out.png> <in.png> ...

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var files := args.slice(1)
	var sheet := Image.create(640 * 3, 360 * ceili(files.size() / 3.0), false, Image.FORMAT_RGB8)
	for i in files.size():
		var shot := Image.load_from_file(files[i])
		shot.convert(Image.FORMAT_RGB8)
		shot.resize(640, 360)
		sheet.blit_rect(shot, Rect2i(0, 0, 640, 360), Vector2i(i % 3 * 640, i / 3 * 360))
	sheet.save_png(args[0])
	quit()
