extends SceneTree
## Puts pictures side by side: godot --headless --path . -s tools/scifi/montage.gd -- <out.jpg> <columns> <pictures…>
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var cols := int(args[1])
	var cell := Vector2i(800, 450)
	var files := args.slice(2)
	var sheet := Image.create(cell.x * cols, cell.y * ceili(float(files.size()) / cols), false, Image.FORMAT_RGB8)
	for i in files.size():
		var image := Image.load_from_file(files[i])
		if image == null:
			print("ERROR: no picture " + files[i])
			quit(1)
			return
		image.convert(Image.FORMAT_RGB8)
		image.resize(cell.x, cell.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(image, Rect2i(Vector2i.ZERO, cell), Vector2i(i % cols, i / cols) * cell)
	sheet.save_jpg(args[0], 0.85)
	quit()
