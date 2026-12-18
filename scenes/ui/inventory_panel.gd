extends CanvasLayer

signal place_requested(inventory_id: String, uid: String, x: int, y: int, from_player: bool)
signal take_requested(inventory_id: String, uid: String, x: int, y: int)
signal rotate_requested(inventory_id: String, uid: String)
signal drop_requested(uid: String)
signal split_requested(uid: String)
signal sort_requested()
signal transfer_requested(uid: String)
signal hotbar_bind_requested(slot: int, uid: String)
signal closed

const GridViewScript = preload("res://scenes/ui/grid_view.gd")
const HOTBAR_SLOTS := 5

var player_inventory_id := ""
var container_inventory_id := ""
var credits := 0
var hotbar: Array[String] = ["", "", "", "", ""]
var trade_offer_uids: Array[String] = []
var equipped_uid := ""
var _player_grid: InventoryGrid
var _container_grid: InventoryGrid
var _held_uid := ""
var _held_from_player := true
var _held_rotated := false
var _drag_uid := ""
var _title: Label
var _credits_label: Label
var _held_label: Label
var _help_label: Label
var _hotbar_label: Label
var _status_label: Label
var _player_view: Control
var _container_view: Control
var _row: HBoxContainer


func _ready() -> void:
	layer = 20
	visible = false
	_build()


func open_player(grid: InventoryGrid) -> void:
	_player_grid = grid
	player_inventory_id = grid.inventory_id
	_container_grid = null
	container_inventory_id = ""
	_clear_hold()
	visible = true
	_title.text = "Inventory"
	if has_node("Root"):
		_fit_root(get_node("Root"))
	_refresh()


func open_with_container(player_grid: InventoryGrid, container_grid: InventoryGrid) -> void:
	_player_grid = player_grid
	_container_grid = container_grid
	player_inventory_id = player_grid.inventory_id
	container_inventory_id = container_grid.inventory_id
	_clear_hold()
	visible = true
	_title.text = "Inventory + Storage"
	if has_node("Root"):
		_fit_root(get_node("Root"))
	_refresh()


func apply_player_snapshot(data: Dictionary) -> void:
	if _player_grid == null:
		_player_grid = InventoryGrid.new()
	_player_grid.from_dict(data)
	player_inventory_id = _player_grid.inventory_id
	_refresh()


func apply_container_snapshot(data: Dictionary) -> void:
	if _container_grid == null:
		_container_grid = InventoryGrid.new()
	_container_grid.from_dict(data)
	container_inventory_id = _container_grid.inventory_id
	_refresh()


func set_credits(amount: int) -> void:
	credits = maxi(0, amount)
	_refresh()


func set_hotbar(slots: Array) -> void:
	hotbar.clear()
	for i in HOTBAR_SLOTS:
		hotbar.append(str(slots[i]) if i < slots.size() else "")
	_refresh()


func set_trade_offer(uids: Array) -> void:
	trade_offer_uids.clear()
	for uid in uids:
		trade_offer_uids.append(str(uid))
	_refresh()


func set_equipped(uid: String) -> void:
	equipped_uid = uid
	_refresh()


func show_feedback(message: String) -> void:
	if _status_label:
		_status_label.text = message


func close() -> void:
	visible = false
	_clear_hold()
	_container_grid = null
	closed.emit()


func _fit_root(root: Control) -> void:
	var rect := get_viewport().get_visible_rect()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.position = Vector2.ZERO
	root.size = rect.size
	var margin := root.get_node_or_null("Margin") as Control
	if margin:
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		margin.position = Vector2.ZERO
		margin.size = rect.size
		var panel := margin.get_node_or_null("Panel") as Control
		if panel:
			panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			panel.offset_left = 16
			panel.offset_top = 16
			panel.offset_right = -16
			panel.offset_bottom = -16
			panel.custom_minimum_size = Vector2.ZERO
	_size_grids(rect.size)


func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	add_child(root)
	_fit_root(root)
	get_viewport().size_changed.connect(func() -> void: _fit_root(root))
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.set_anchors_preset(Control.PRESET_TOP_LEFT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	root.add_child(margin)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _panel_style())
	margin.add_child(panel)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(box)
	_title = Label.new()
	box.add_child(_title)
	_credits_label = Label.new()
	box.add_child(_credits_label)
	_held_label = Label.new()
	box.add_child(_held_label)
	_hotbar_label = Label.new()
	box.add_child(_hotbar_label)
	_status_label = Label.new()
	box.add_child(_status_label)
	_help_label = Label.new()
	_help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help_label.text = "Click to select, click a cell to place or merge. Drag to move. Shift+click quick transfer. Ctrl+click also transfers. R rotate. Q drop. X split. Z sort. Tab or Esc closes."
	box.add_child(_help_label)
	_row = HBoxContainer.new()
	_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_row.add_theme_constant_override("separation", 16)
	box.add_child(_row)
	_player_view = _make_grid("Player bag")
	_row.add_child(_player_view)
	_container_view = _make_grid("Storage")
	_row.add_child(_container_view)
	_fit_root(root)


func _size_grids(viewport_size: Vector2) -> void:
	if _player_view == null:
		return
	var columns := 2 if _container_view != null and _container_view.visible else 1
	var width := maxf(180.0, (viewport_size.x - 72.0) / float(columns))
	var height := maxf(160.0, viewport_size.y - 250.0)
	for wrap in [_player_view, _container_view]:
		if wrap == null:
			continue
		var view: Control = wrap.get_node_or_null("Grid")
		if view == null:
			continue
		view.custom_minimum_size = Vector2(width, height)
		if view.has_method("_fit_cell"):
			view._fit_cell()
		view.queue_redraw()


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.09, 0.11, 0.96)
	style.border_color = Color(0.28, 0.32, 0.38, 1)
	style.set_border_width_all(1)
	style.set_content_margin_all(10)
	return style


func _make_grid(label_text: String) -> Control:
	var wrap := VBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var label := Label.new()
	label.text = label_text
	wrap.add_child(label)
	var view: Control = GridViewScript.new()
	view.name = "Grid"
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.custom_minimum_size = Vector2(180, 120)
	view.cell_pressed.connect(_on_cell_pressed.bind(wrap))
	view.cell_released.connect(_on_cell_released.bind(wrap))
	wrap.add_child(view)
	return wrap


func _refresh() -> void:
	if _credits_label:
		_credits_label.text = "Credits: %d" % credits
	if _held_label:
		if _held_uid.is_empty():
			_held_label.text = "Selected: none"
		else:
			var item := _item_for_held()
			var def: ItemDef = Items.catalog().get_def(item.def_id) if item else null
			var name := def.display_name if def else _held_uid
			var qty := item.quantity if item else 1
			_held_label.text = "Selected: %s x%d%s" % [name, qty, " (rotated)" if _held_rotated else ""]
	if _hotbar_label:
		var parts: PackedStringArray = PackedStringArray()
		for i in HOTBAR_SLOTS:
			var uid := hotbar[i] if i < hotbar.size() else ""
			var label := "-"
			if not uid.is_empty() and _player_grid != null:
				var item: ItemInstance = _player_grid.get_item(uid)
				if item:
					var d: ItemDef = Items.catalog().get_def(item.def_id)
					label = d.display_name if d else item.def_id
			parts.append("%d:%s" % [i + 1, label])
		_hotbar_label.text = "Hotbar  " + "  ".join(parts)
	if _container_view:
		_container_view.visible = _container_grid != null
	if has_node("Root"):
		_size_grids(get_viewport().get_visible_rect().size)
	_bind_view(_player_view, _player_grid, true)
	if _container_grid != null:
		_bind_view(_container_view, _container_grid, false)


func _bind_view(wrap: Control, grid: InventoryGrid, is_player: bool) -> void:
	if wrap == null:
		return
	var view: Control = wrap.get_node("Grid")
	view.bind_grid(grid)
	view.equipped_uid = equipped_uid if is_player else ""
	view.trade_offer_uids = trade_offer_uids if is_player else []
	var held_item := _item_for_held()
	view.set_selection(_held_uid if _held_from_player == is_player else "", held_item)


func _item_for_held() -> ItemInstance:
	if _held_uid.is_empty():
		return null
	var grid := _player_grid if _held_from_player else _container_grid
	if grid == null:
		return null
	return grid.get_item(_held_uid)


func _grid_for(wrap: Control) -> InventoryGrid:
	if wrap == _player_view:
		return _player_grid
	return _container_grid


func _on_cell_pressed(x: int, y: int, uid: String, shift: bool, ctrl: bool, alt: bool, wrap: Control) -> void:
	var grid := _grid_for(wrap)
	if grid == null:
		return
	var is_player := wrap == _player_view
	if alt and is_player and not uid.is_empty():
		hotbar_bind_requested.emit(0, uid)
		return
	if (shift or ctrl) and not uid.is_empty():
		transfer_requested.emit(uid)
		return
	if _held_uid.is_empty():
		if uid.is_empty():
			return
		_held_uid = uid
		_held_from_player = is_player
		_drag_uid = uid
		var item := grid.get_item(uid)
		_held_rotated = item.rotated if item else false
		_refresh()
		return
	_drag_uid = _held_uid
	_place_held(is_player, x, y)


func _on_cell_released(x: int, y: int, _uid: String, wrap: Control) -> void:
	if _drag_uid.is_empty() or _held_uid.is_empty():
		return
	var view: Control = wrap.get_node("Grid")
	if view._press_cell.x < 0:
		return
	if view._press_cell == Vector2i(x, y):
		_drag_uid = ""
		return
	_place_held(wrap == _player_view, x, y)
	_drag_uid = ""


func _place_held(is_player: bool, x: int, y: int) -> void:
	if _held_uid.is_empty():
		return
	if is_player:
		if _held_from_player:
			place_requested.emit(player_inventory_id, _held_uid, x, y, true)
		else:
			take_requested.emit(container_inventory_id, _held_uid, x, y)
	else:
		place_requested.emit(container_inventory_id, _held_uid, x, y, _held_from_player)
	_clear_hold()
	_refresh()


func _clear_hold() -> void:
	_held_uid = ""
	_drag_uid = ""
	_held_rotated = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("inventory_rotate") and not _held_uid.is_empty():
		var inv_id := player_inventory_id if _held_from_player else container_inventory_id
		rotate_requested.emit(inv_id, _held_uid)
		_held_rotated = not _held_rotated
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory_drop") and not _held_uid.is_empty() and _held_from_player:
		drop_requested.emit(_held_uid)
		_clear_hold()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory_split") and not _held_uid.is_empty() and _held_from_player:
		split_requested.emit(_held_uid)
		_clear_hold()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory_transfer") and not _held_uid.is_empty():
		transfer_requested.emit(_held_uid)
		_clear_hold()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory_sort"):
		sort_requested.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("hotbar_1"):
		hotbar_bind_requested.emit(0, _held_uid)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("hotbar_2"):
		hotbar_bind_requested.emit(1, _held_uid)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("hotbar_3"):
		hotbar_bind_requested.emit(2, _held_uid)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("hotbar_4"):
		hotbar_bind_requested.emit(3, _held_uid)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("hotbar_5"):
		hotbar_bind_requested.emit(4, _held_uid)
		get_viewport().set_input_as_handled()
