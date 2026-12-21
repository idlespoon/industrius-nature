extends CanvasLayer

var _log: RichTextLabel
var _entry: LineEdit
var open := false


func _ready() -> void:
	layer = 24
	_log = RichTextLabel.new()
	_log.position = Vector2(12, 360)
	_log.size = Vector2(420, 120)
	_log.bbcode_enabled = false
	_log.scroll_following = true
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_log)
	_entry = LineEdit.new()
	_entry.position = Vector2(12, 486)
	_entry.size = Vector2(420, 28)
	_entry.placeholder_text = "Chat"
	_entry.visible = false
	_entry.text_submitted.connect(_on_submit)
	add_child(_entry)
	if Social:
		Social.chat_received.connect(_on_chat)


func toggle() -> void:
	if open:
		close()
	else:
		begin()


func begin() -> void:
	open = true
	_entry.visible = true
	_entry.text = ""
	_entry.grab_focus()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	open = false
	_entry.visible = false
	_entry.release_focus()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_submit(text: String) -> void:
	if Social:
		Social.send_chat(text)
	close()


func _on_chat(peer_id: int, text: String) -> void:
	_log.append_text("%s: %s\n" % [_display_name(peer_id), text])


func _display_name(peer_id: int) -> String:
	for node in get_tree().get_nodes_in_group("player"):
		if int(node.get("owner_peer_id")) != peer_id:
			continue
		var shown := str(node.get("display_name")).strip_edges()
		if not shown.is_empty():
			return shown
	return "Player"
