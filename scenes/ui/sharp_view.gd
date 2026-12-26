extends TextureRect

## A 3D picture inside a menu, drawn at the resolution of the screen. A SubViewportContainer draws it at the size of
## the interface, which is 960 x 540, and that looks blocky once it is stretched.

var view: SubViewport


func _init() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	view = SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	texture = view.get_texture()


func _enter_tree() -> void:
	if not get_viewport().size_changed.is_connected(_fit_view):
		get_viewport().size_changed.connect(_fit_view)
	if not resized.is_connected(_fit_view):
		resized.connect(_fit_view)
	_fit_view()


func _exit_tree() -> void:
	if get_viewport().size_changed.is_connected(_fit_view):
		get_viewport().size_changed.disconnect(_fit_view)


func _fit_view() -> void:
	if not is_inside_tree():
		return
	var pixels := size * get_viewport().get_final_transform().get_scale()
	view.size = Vector2i(clampi(roundi(pixels.x), 16, 3840), clampi(roundi(pixels.y), 16, 2160))


## Keeps showing the last picture, without drawing new ones.
func pause(stopped: bool) -> void:
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED if stopped else SubViewport.UPDATE_ALWAYS
