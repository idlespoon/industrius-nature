extends CanvasLayer

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const Hud = preload("res://scenes/ui/hud.gd")
const ItemIconRenderer = preload("res://scenes/ui/item_icon_renderer.gd")

var _panel: PanelContainer
var _title: Label
var _progress: Label
var _list: VBoxContainer
var transparent := true
var _shown := ""
const MAX_ROWS := 5


func _ready() -> void:
	layer = 16
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -300
	_panel.offset_right = -12
	_panel.offset_top = 12
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.custom_minimum_size.x = 288
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_panel.add_child(box)
	_title = Label.new()
	UiTheme.apply_title(_title, 13, UiTheme.ACCENT)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_title)
	_progress = Label.new()
	UiTheme.apply_label(_progress, 11, UiTheme.MUTED)
	box.add_child(_progress)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 3)
	box.add_child(_list)
	_apply_style()


func _process(delta: float) -> void:
	_panel.modulate.a = move_toward(_panel.modulate.a, 0.0 if Hud.covered(get_parent()) else 1.0, delta * 6.0)
	if visible:
		UiTheme.shrink(_panel)


func set_transparent(_on: bool = true) -> void:
	transparent = true
	_apply_style()


func apply_quest(quest: Dictionary) -> void:
	_title.text = str(quest.get("title", "Quest"))
	if bool(quest.get("complete", false)):
		_progress.text = "Complete  %d / %d" % [int(quest.get("done", 0)), int(quest.get("total", 0))]
	else:
		_progress.text = "%d / %d" % [int(quest.get("done", 0)), int(quest.get("total", 0))]
	if quest.has("hint"):
		_progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_progress.text = str(quest.hint)
	_progress.visible = not _progress.text.strip_edges().is_empty()
	var shown := str(quest.get("objectives", []))
	if shown == _shown:
		return
	_shown = shown
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	# What is left to do comes first. A long list would cover the view.
	var open: Array = quest.get("objectives", []).filter(func(entry: Dictionary) -> bool: return not bool(entry.get("done", false)))
	for objective: Dictionary in open.slice(0, MAX_ROWS):
		_list.add_child(_row(objective))
	if open.size() > MAX_ROWS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_list.add_child(row)
		var more := Label.new()
		more.text = "and %d more" % (open.size() - MAX_ROWS)
		UiTheme.apply_label(more, 11, UiTheme.MUTED)
		row.add_child(more)
		UiTheme.key_cap(row, "{quests}", 10)


func _row(objective: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var done := bool(objective.get("done", false))
	# An open diamond for what is left to do, a tick for what is done.
	var mark := Label.new()
	mark.text = "✓" if done else "◆"
	mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UiTheme.apply_label(mark, 12 if done else 9, UiTheme.OK if done else UiTheme.ACCENT)
	mark.custom_minimum_size = Vector2(12, 17)
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(mark)
	var label := Label.new()
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = str(objective.get("title", ""))
	if int(objective.get("need", 0)) > 1:
		label.text += "  %d / %d" % [int(objective.get("have", 0)), int(objective.get("need", 0))]
	UiTheme.apply_label(label, 12, UiTheme.OK if bool(objective.get("done", false)) else UiTheme.TEXT)
	row.add_child(label)
	return row


func _apply_style() -> void:
	if _panel == null:
		return
	_panel.add_theme_stylebox_override("panel", UiTheme.glass_panel_style(0.66))
