extends CanvasLayer

signal offer_changed(uids: Array)
signal credits_changed(amount: int)
signal ready_pressed
signal cancel_pressed
signal accept_pressed
signal decline_pressed

const UiTheme = preload("res://scenes/ui/ui_theme.gd")

var _title: Label
var _yours: Label
var _theirs: Label
var _credits_edit: LineEdit
var _status: Label
var _ready_btn: Button
var _cancel_btn: Button
var _accept_btn: Button
var _decline_btn: Button
var _offer_box: VBoxContainer
var _trade: Dictionary = {}
var _mode := "trade"
var _closed_label: Label


func _ready() -> void:
	layer = 22
	visible = false
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply_to(root)
	add_child(root)
	var panel := PanelContainer.new()
	panel.name = "Window"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style())
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	_title = Label.new()
	UiTheme.apply_header(_title)
	box.add_child(_title)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_label(_status, 12)
	box.add_child(_status)
	_closed_label = Label.new()
	_closed_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_closed_label.visible = false
	UiTheme.apply_label(_closed_label, 12, UiTheme.ACCENT)
	box.add_child(_closed_label)
	_offer_box = VBoxContainer.new()
	box.add_child(_offer_box)
	var offers := HBoxContainer.new()
	offers.add_theme_constant_override("separation", 10)
	_offer_box.add_child(offers)
	_yours = Label.new()
	_yours.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_yours.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_label(_yours, 12)
	offers.add_child(_yours)
	_theirs = Label.new()
	_theirs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_theirs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_label(_theirs, 12, UiTheme.MUTED)
	offers.add_child(_theirs)
	var row := HBoxContainer.new()
	_offer_box.add_child(row)
	var credit_label := Label.new()
	credit_label.text = "Your credits"
	UiTheme.apply_label(credit_label, 12)
	row.add_child(credit_label)
	_credits_edit = LineEdit.new()
	_credits_edit.custom_minimum_size = Vector2(72, 0)
	_credits_edit.text = "0"
	UiTheme.apply_line_edit(_credits_edit)
	_credits_edit.text_submitted.connect(func(text: String) -> void: credits_changed.emit(maxi(0, int(text))))
	row.add_child(_credits_edit)
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = "Click a bag item to add or remove it. Both players must ready before the trade completes."
	UiTheme.apply_label(hint, 11, UiTheme.MUTED)
	_offer_box.add_child(hint)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	box.add_child(buttons)
	_ready_btn = Button.new()
	_ready_btn.text = "Ready"
	UiTheme.apply_button(_ready_btn)
	_ready_btn.pressed.connect(_on_ready_pressed)
	buttons.add_child(_ready_btn)
	_accept_btn = Button.new()
	_accept_btn.text = "Accept"
	UiTheme.apply_button(_accept_btn)
	_accept_btn.pressed.connect(func() -> void: accept_pressed.emit())
	buttons.add_child(_accept_btn)
	_decline_btn = Button.new()
	_decline_btn.text = "Decline"
	UiTheme.apply_button(_decline_btn)
	_decline_btn.pressed.connect(func() -> void: decline_pressed.emit())
	buttons.add_child(_decline_btn)
	_cancel_btn = Button.new()
	_cancel_btn.text = "Cancel"
	UiTheme.apply_button(_cancel_btn)
	_cancel_btn.pressed.connect(func() -> void: cancel_pressed.emit())
	buttons.add_child(_cancel_btn)
	get_viewport().size_changed.connect(_fit)
	_fit()


func open_invite(from_peer: int, from_name: String) -> void:
	_mode = "invite"
	visible = true
	_closed_label.visible = false
	_title.text = "Trade request"
	_status.text = "%s wants to trade." % _safe_name(from_name)
	_set_mode_visibility()
	_fit()


func open_waiting(target_peer: int, target_name: String) -> void:
	_mode = "waiting"
	visible = true
	_closed_label.visible = false
	_title.text = "Trade request"
	_status.text = "Waiting for %s to accept." % _safe_name(target_name)
	_set_mode_visibility()
	_fit()


func open_trade(data: Dictionary, local_peer: int) -> void:
	_mode = "trade"
	visible = true
	_closed_label.visible = false
	refresh(data, local_peer)


func refresh(data: Dictionary, local_peer: int) -> void:
	_trade = data.duplicate(true)
	_trade["local_peer"] = local_peer
	_mode = "trade"
	var peer_a := int(data.get("peer_a", 0))
	var mine_items: Array = data.get("items_a", []) if local_peer == peer_a else data.get("items_b", [])
	var their_items: Array = data.get("items_b", []) if local_peer == peer_a else data.get("items_a", [])
	var mine_credits := int(data.get("credits_a", 0) if local_peer == peer_a else data.get("credits_b", 0))
	var their_credits := int(data.get("credits_b", 0) if local_peer == peer_a else data.get("credits_a", 0))
	var mine_ready := bool(data.get("ready_a", false) if local_peer == peer_a else data.get("ready_b", false))
	var their_ready := bool(data.get("ready_b", false) if local_peer == peer_a else data.get("ready_a", false))
	var mine_name := _safe_name(str(data.get("name_a", "Player") if local_peer == peer_a else data.get("name_b", "Player")))
	var their_name := _safe_name(str(data.get("name_b", "Player") if local_peer == peer_a else data.get("name_a", "Player")))
	_title.text = "Trade: %s and %s" % [mine_name, their_name]
	_yours.text = "%s offers\n%s\nCredits: %d\n%s" % [mine_name, _format_items(mine_items), mine_credits, "Confirmed" if mine_ready else "Waiting to confirm"]
	_theirs.text = "%s offers\n%s\nCredits: %d\n%s" % [their_name, _format_items(their_items), their_credits, "Confirmed" if their_ready else "Waiting to confirm"]
	if not _credits_edit.has_focus():
		_credits_edit.text = str(mine_credits)
	_ready_btn.text = "Cancel ready" if mine_ready else "Ready"
	if mine_ready and their_ready:
		_status.text = "Both players confirmed."
	elif mine_ready:
		_status.text = "Waiting for %s to confirm." % their_name
	elif their_ready:
		_status.text = "%s confirmed." % their_name
	else:
		_status.text = "Review both offers, then ready."
	_set_mode_visibility()
	_fit()


func show_closed(result: String) -> void:
	visible = true
	_mode = "closed"
	_offer_box.visible = false
	_ready_btn.visible = false
	_accept_btn.visible = false
	_decline_btn.visible = false
	_cancel_btn.visible = false
	_title.text = "Trade"
	_closed_label.visible = true
	match result:
		"ok":
			_status.text = "Trade completed."
			_closed_label.text = "Confirmation: both offers were exchanged."
		"declined":
			_status.text = "Trade declined."
			_closed_label.text = "Cancellation: the request was declined."
		_:
			_status.text = "Trade cancelled."
			_closed_label.text = "Cancellation: no items or credits moved."
	_fit()


func close_trade() -> void:
	visible = false
	_trade.clear()
	_mode = "trade"
	if _closed_label:
		_closed_label.visible = false


func _on_ready_pressed() -> void:
	var amount := maxi(0, int(_credits_edit.text))
	var peer_a := int(_trade.get("peer_a", 0))
	var local_peer := int(_trade.get("local_peer", 0))
	var current := int(_trade.get("credits_a", 0) if local_peer == peer_a else _trade.get("credits_b", 0))
	if amount != current:
		credits_changed.emit(amount)
	ready_pressed.emit()


func _set_mode_visibility() -> void:
	var trading := _mode == "trade"
	_offer_box.visible = trading
	_ready_btn.visible = trading
	_accept_btn.visible = _mode == "invite"
	_decline_btn.visible = _mode == "invite"
	_cancel_btn.visible = _mode != "invite" and _mode != "closed"


func _fit() -> void:
	var root := get_node_or_null("Root") as Control
	if root == null:
		return
	var view := UiTheme.fit_root(root)
	var window := root.get_node_or_null("Window") as Control
	if window == null:
		return
	var target := Vector2(360, 168) if _mode != "trade" else Vector2(460, 420)
	var floor_size := Vector2(260, 120) if _mode != "trade" else Vector2(280, 240)
	var size := UiTheme.place_window(window, view, target, floor_size, 0.82)
	window.size = size


func _format_items(items: Array) -> String:
	if items.is_empty():
		return "nothing"
	var parts: PackedStringArray = PackedStringArray()
	for entry in items:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		parts.append("%s x%d" % [str(entry.get("name", "Item")), int(entry.get("qty", 1))])
	return ", ".join(parts)


func _safe_name(value: String) -> String:
	var shown := value.strip_edges()
	if shown.is_empty() or shown.begins_with("peer_"):
		return "Player"
	return shown
