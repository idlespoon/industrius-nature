extends CanvasLayer

const UiTheme = preload("res://scenes/ui/ui_theme.gd")

signal accepted

var _panel: PanelContainer
var _body: Label


func _ready() -> void:
	layer = 30
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.04, 0.45)
	root.add_child(dim)
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -220
	_panel.offset_right = 220
	_panel.offset_top = -120
	_panel.offset_bottom = 120
	_panel.add_theme_stylebox_override("panel", UiTheme.glass_panel_style(0.92))
	root.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)
	var title := Label.new()
	title.text = "Quest complete"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_label(title, 20, UiTheme.ACCENT)
	box.add_child(title)
	_body = Label.new()
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_label(_body, 14, UiTheme.TEXT)
	box.add_child(_body)
	var close := Button.new()
	close.text = "Accept"
	UiTheme.apply_button(close)
	close.pressed.connect(_on_accept)
	box.add_child(close)


func show_reward(xp_amount: int) -> void:
	_body.text = "Industrial Outpost established.\nReward: %d XP." % xp_amount
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func hide_reward() -> void:
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_accept() -> void:
	hide_reward()
	accepted.emit()
