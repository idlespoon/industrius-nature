extends SceneTree

## Puts pictures side by side: sheet.gd -- out.png columns width file [file ...]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var columns := int(args[1])
	var width := int(args[2])
	var files := args.slice(3)
	var cells: Array[Image] = []
	var tall := 0
	for file in files:
		var image := Image.load_from_file(file)
		image.convert(Image.FORMAT_RGBA8)
		var scale := minf(float(width) / image.get_width(), float(width) / image.get_height())
		image.resize(int(image.get_width() * scale), int(image.get_height() * scale), Image.INTERPOLATE_LANCZOS)
		tall = maxi(tall, image.get_height())
		cells.append(image)
	var out := Image.create(columns * width, ceili(cells.size() / float(columns)) * tall, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.1, 0.12, 0.14))
	for i in cells.size():
		out.blend_rect(cells[i], Rect2i(Vector2i.ZERO, cells[i].get_size()), Vector2i((i % columns) * width, (i / columns) * tall))
	out.save_png(args[0])
	quit()
