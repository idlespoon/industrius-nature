extends CanvasLayer

## Covers the screen while the worlds are built one after another, with a bar that moves. The picture used to stand still
## for up to 14 seconds here.

const UiTheme = preload("res://scenes/ui/ui_theme.gd")

var _bar: ProgressBar
var _name: Label


func _init() -> void:
	layer = 100
	var back := ColorRect.new()
	back.color = Color(0.012, 0.022, 0.04)
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	add_child(middle)
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 400
	box.add_theme_constant_override("separation", 10)
	middle.add_child(box)
	var title := Label.new()
	title.text = "Building the worlds"
	UiTheme.apply_label(title, 20, UiTheme.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size.y = 8
	_bar.max_value = 1.0
	_bar.step = 0.0
	UiTheme.apply_bar(_bar, UiTheme.CYAN)
	box.add_child(_bar)
	_name = Label.new()
	UiTheme.apply_label(_name, 14, UiTheme.MUTED)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.custom_minimum_size.y = 20
	box.add_child(_name)


func tell(done: float, what: String) -> void:
	_bar.value = done
	_name.text = what
