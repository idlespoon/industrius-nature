extends CanvasLayer

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const Hud = preload("res://scenes/ui/hud.gd")

var _log: RichTextLabel
var _entry: LineEdit
var _panel: PanelContainer
## Also true while the admin console is open: everything that must wait while somebody types asks here.
var open: bool:
	get:
		var console := get_node_or_null("/root/DevConsole")
		return _typing or (console != null and console.is_open())
var _typing := false
var _has_history := false


func _ready() -> void:
	layer = 24
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = 12
	_panel.offset_right = 420
	_panel.offset_top = -280
	_panel.offset_bottom = -188
	_panel.add_theme_stylebox_override("panel", UiTheme.transparent_panel_style())
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	add_child(_panel)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.fit_content = false
	_log.scroll_active = true
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var clear := StyleBoxEmpty.new()
	_log.add_theme_stylebox_override("normal", clear)
	_log.add_theme_stylebox_override("focus", clear)
	_log.add_theme_color_override("default_color", UiTheme.TEXT)
	_log.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04, 0.88))
	_log.add_theme_constant_override("outline_size", 4)
	_panel.add_child(_log)
	_entry = LineEdit.new()
	_entry.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_entry.anchor_top = 1.0
	_entry.anchor_bottom = 1.0
	_entry.offset_left = 12
	_entry.offset_right = 420
	_entry.offset_top = -184
	_entry.offset_bottom = -156
	_entry.placeholder_text = "Chat"
	_entry.visible = false
	UiTheme.apply_line_edit(_entry)
	_entry.text_submitted.connect(_on_submit)
	add_child(_entry)
	var social := get_node_or_null("/root/Social")
	if social != null and social.has_signal("chat_received"):
		social.chat_received.connect(_on_chat)
	get_viewport().size_changed.connect(_fit)
	_fit()
	_apply_chrome()


## The lines go while a window is open, unless the player is typing.
func _process(delta: float) -> void:
	var shown := _typing or not Hud.covered(get_parent())
	_panel.modulate.a = move_toward(_panel.modulate.a, 1.0 if shown else 0.0, delta * 6.0)


func _fit() -> void:
	var view := get_viewport().get_visible_rect().size
	var width := clampf(view.x * 0.32, 220.0, 420.0)
	var compact := view.y < 600.0
	_panel.offset_right = 12.0 + width
	_entry.offset_right = 12.0 + width
	_panel.offset_top = -240.0 if compact else -280.0
	_panel.offset_bottom = -168.0 if compact else -188.0
	_entry.offset_top = -164.0 if compact else -184.0
	_entry.offset_bottom = -136.0 if compact else -156.0


func toggle() -> void:
	if _typing:
		close()
	else:
		begin()


func begin() -> void:
	_typing = true
	_panel.modulate.a = 1.0
	_entry.visible = true
	_entry.text = ""
	_entry.grab_focus()
	_apply_chrome()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	_typing = false
	_entry.visible = false
	_entry.release_focus()
	_apply_chrome()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _apply_chrome() -> void:
	if _panel == null or _log == null:
		return
	if _typing:
		_panel.visible = true
		_panel.mouse_filter = Control.MOUSE_FILTER_STOP
		_log.mouse_filter = Control.MOUSE_FILTER_STOP
		_panel.add_theme_stylebox_override("panel", UiTheme.panel_style())
		return
	_panel.visible = _has_history
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", UiTheme.transparent_panel_style())


func _on_submit(text: String) -> void:
	var social := get_node_or_null("/root/Social")
	if social != null and social.has_method("send_chat"):
		social.send_chat(text)
	close()


func _on_chat(peer_id: int, text: String) -> void:
	var body := _escape(text.trim_prefix("[System]").strip_edges())
	if peer_id <= 0 or text.begins_with("[System]"):
		_log.append_text("[color=#5cc7d1]System:[/color] %s\n" % body)
	else:
		var name := _escape(_display_name(peer_id))
		_log.append_text("[color=#dbad47]%s:[/color] %s\n" % [name, body])
	_has_history = true
	_apply_chrome()


func _display_name(peer_id: int) -> String:
	for node in get_tree().get_nodes_in_group("player"):
		if int(node.get("owner_peer_id")) != peer_id:
			continue
		var shown := str(node.get("display_name")).strip_edges()
		if not shown.is_empty() and not shown.begins_with("peer_"):
			return shown
	return "Player"


func _escape(text: String) -> String:
	return text.replace("[", "[lb]")
