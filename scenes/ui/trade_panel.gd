extends CanvasLayer

signal offer_changed(uids: Array)
signal credits_changed(amount: int)
signal ready_pressed
signal cancel_pressed

var _title: Label
var _yours: Label
var _theirs: Label
var _credits_edit: LineEdit
var _status: Label
var _trade: Dictionary = {}


func _ready() -> void:
	layer = 22
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.5)
	root.add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left = -180
	panel.offset_right = 180
	panel.offset_top = 72
	panel.offset_bottom = 280
	root.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	_title = Label.new()
	_title.text = "Trade"
	box.add_child(_title)
	_yours = Label.new()
	box.add_child(_yours)
	_theirs = Label.new()
	box.add_child(_theirs)
	var row := HBoxContainer.new()
	box.add_child(row)
	var credit_label := Label.new()
	credit_label.text = "Offer credits:"
	row.add_child(credit_label)
	_credits_edit = LineEdit.new()
	_credits_edit.custom_minimum_size = Vector2(80, 0)
	_credits_edit.text = "0"
	_credits_edit.text_submitted.connect(func(t: String) -> void: credits_changed.emit(int(t)))
	row.add_child(_credits_edit)
	_status = Label.new()
	box.add_child(_status)
	var buttons := HBoxContainer.new()
	box.add_child(buttons)
	var ready_btn := Button.new()
	ready_btn.text = "Ready"
	ready_btn.pressed.connect(func() -> void: ready_pressed.emit())
	buttons.add_child(ready_btn)
	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.pressed.connect(func() -> void: cancel_pressed.emit())
	buttons.add_child(cancel_btn)
	var hint := Label.new()
	hint.text = "Ctrl+click inventory items while trading to toggle them into your offer."
	box.add_child(hint)


func open_trade(data: Dictionary, local_peer: int) -> void:
	_trade = data.duplicate(true)
	visible = true
	refresh(data, local_peer)


func refresh(data: Dictionary, local_peer: int) -> void:
	_trade = data.duplicate(true)
	var peer_a := int(data.get("peer_a", 0))
	var mine_offer: Array = data.get("offer_a", []) if local_peer == peer_a else data.get("offer_b", [])
	var their_offer: Array = data.get("offer_b", []) if local_peer == peer_a else data.get("offer_a", [])
	var mine_credits := int(data.get("credits_a", 0) if local_peer == peer_a else data.get("credits_b", 0))
	var their_credits := int(data.get("credits_b", 0) if local_peer == peer_a else data.get("credits_a", 0))
	var mine_ready := bool(data.get("ready_a", false) if local_peer == peer_a else data.get("ready_b", false))
	var their_ready := bool(data.get("ready_b", false) if local_peer == peer_a else data.get("ready_a", false))
	_title.text = "Trade with peer %d" % (int(data.get("peer_b", 0)) if local_peer == peer_a else peer_a)
	_yours.text = "Your offer: %s | %d cr | ready=%s" % [_format_offer(mine_offer), mine_credits, mine_ready]
	_theirs.text = "Their offer: %s | %d cr | ready=%s" % [_format_offer(their_offer), their_credits, their_ready]
	_credits_edit.text = str(mine_credits)
	_status.text = "Both ready settles the trade on the server." if not (mine_ready and their_ready) else "Settling..."


func close_trade() -> void:
	visible = false
	_trade.clear()


func _format_offer(uids: Array) -> String:
	if uids.is_empty():
		return "(empty)"
	var parts: PackedStringArray = PackedStringArray()
	for uid in uids:
		parts.append(str(uid))
	return ", ".join(parts)
