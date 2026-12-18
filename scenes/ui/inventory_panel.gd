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

const CELL := 36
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
var _root: Control
var _player_draw: Control
var _container_draw: Control
var _held_label: Label
var _title: Label
var _credits_label: Label
var _help_label: Label
var _hotbar_label: Label


func _ready() -> void:
	layer = 20
	visible = false
	_build()


func open_player(grid: InventoryGrid) -> void:
	_player_grid = grid
	player_inventory_id = grid.inventory_id
	_container_grid = null
	container_inventory_id = ""
	_held_uid = ""
	visible = true
	_title.text = "Inventory"
	_refresh()


func open_with_container(player_grid: InventoryGrid, container_grid: InventoryGrid) -> void:
	_player_grid = player_grid
	_container_grid = container_grid
	player_inventory_id = player_grid.inventory_id
	container_inventory_id = container_grid.inventory_id
	_held_uid = ""
	visible = true
	_title.text = "Inventory + Storage"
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


func close() -> void:
	visible = false
	_held_uid = ""
	_container_grid = null
	closed.emit()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.45)
	_root.add_child(dim)
	var panel := PanelContainer.new()
	panel.position = Vector2(24, 48)
	_root.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	_title = Label.new()
	box.add_child(_title)
	_credits_label = Label.new()
	box.add_child(_credits_label)
	_held_label = Label.new()
	box.add_child(_held_label)
	_hotbar_label = Label.new()
	box.add_child(_hotbar_label)
	_help_label = Label.new()
	_help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help_label.custom_minimum_size = Vector2(520, 0)
	_help_label.text = "LMB pick/place · Ctrl+LMB quick transfer · Shift+LMB split half · Alt+LMB bind hotbar · R rotate · Q drop · X split · F transfer · Z sort · 1-5 hotbar · T trade"
	box.add_child(_help_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	_player_draw = _make_grid_view("Player")
	row.add_child(_player_draw)
	_container_draw = _make_grid_view("Storage")
	row.add_child(_container_draw)


func _make_grid_view(label_text: String) -> Control:
	var wrap := VBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	wrap.add_child(label)
	var draw := Control.new()
	draw.name = "Draw"
	draw.custom_minimum_size = Vector2(CELL * 8, CELL * 6)
	draw.gui_input.connect(_on_grid_input.bind(wrap))
	draw.draw.connect(_on_grid_draw.bind(wrap))
	wrap.add_child(draw)
	return wrap


func _refresh() -> void:
	if _credits_label:
		_credits_label.text = "Credits: %d" % credits
	if _held_label:
		if _held_uid.is_empty():
			_held_label.text = "Hand: empty"
		else:
			var item := _item_for_held()
			var name := item.def_id if item else _held_uid
			var qty := item.quantity if item else 1
			_held_label.text = "Hand: %s x%d%s" % [name, qty, " (rotated)" if _held_rotated else ""]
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
	if _container_draw:
		_container_draw.visible = _container_grid != null
	if _player_draw:
		_player_draw.get_node("Draw").queue_redraw()
	if _container_draw and _container_draw.visible:
		_container_draw.get_node("Draw").queue_redraw()


func _item_for_held() -> ItemInstance:
	if _held_uid.is_empty():
		return null
	var grid := _player_grid if _held_from_player else _container_grid
	if grid == null:
		return null
	return grid.get_item(_held_uid)


func _grid_for(wrap: Control) -> InventoryGrid:
	if wrap == _player_draw:
		return _player_grid
	return _container_grid


func _on_grid_draw(wrap: Control) -> void:
	var draw: Control = wrap.get_node("Draw")
	var grid := _grid_for(wrap)
	if grid == null:
		return
	draw.custom_minimum_size = Vector2(CELL * grid.width + 2, CELL * grid.height + 2)
	for y in grid.height:
		for x in grid.width:
			var rect := Rect2(x * CELL, y * CELL, CELL - 1, CELL - 1)
			draw.draw_rect(rect, Color(0.12, 0.13, 0.15))
			draw.draw_rect(rect, Color(0.28, 0.3, 0.34), false, 1.0)
	for uid in grid.items.keys():
		var entry: Dictionary = grid.items[uid]
		var item: ItemInstance = entry.item
		var def: ItemDef = Items.catalog().get_def(item.def_id)
		var size: Vector2i = item.footprint(Items.catalog())
		var rect := Rect2(int(entry.x) * CELL, int(entry.y) * CELL, size.x * CELL - 1, size.y * CELL - 1)
		var color: Color = def.color if def else Color(0.7, 0.7, 0.7)
		if uid == _held_uid:
			color = color.lightened(0.25)
		# Dim plate behind icon for contrast / missing-texture fallback.
		draw.draw_rect(rect, Color(color.r, color.g, color.b, 0.35))
		var border := Color(0, 0, 0, 0.7)
		var thick := 1.0
		if not equipped_uid.is_empty() and uid == equipped_uid:
			border = Color(0.95, 0.82, 0.25, 1.0)
			thick = 2.0
		elif trade_offer_uids.has(uid):
			border = Color(0.35, 0.75, 1.0, 1.0)
			thick = 2.0
		elif uid == _held_uid:
			border = Color(1.0, 1.0, 1.0, 0.85)
		draw.draw_rect(rect, border, false, thick)
		var tex: Texture2D = null
		if IconRegistry:
			tex = IconRegistry.texture_for_item(def)
		if tex:
			var pad := 3.0
			var icon_rect := Rect2(rect.position + Vector2(pad, pad), rect.size - Vector2(pad * 2.0, pad * 2.0 + 10.0))
			if icon_rect.size.y < 8.0:
				icon_rect.size.y = maxf(8.0, rect.size.y - pad * 2.0)
			var modulate := Color.WHITE
			if uid == _held_uid:
				modulate = Color(1.15, 1.15, 1.15)
			elif trade_offer_uids.has(uid):
				modulate = Color(0.85, 0.95, 1.15)
			draw.draw_texture_rect(tex, icon_rect, false, modulate)
		var label := def.display_name if def else item.def_id
		if item.quantity > 1:
			label = "x%d" % item.quantity
			draw.draw_string(ThemeDB.fallback_font, Vector2(rect.position.x + 3, rect.end.y - 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		elif tex == null:
			draw.draw_string(ThemeDB.fallback_font, Vector2(rect.position.x + 3, rect.position.y + 14), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)


func _on_grid_input(event: InputEvent, wrap: Control) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var grid := _grid_for(wrap)
		if grid == null:
			return
		var draw: Control = wrap.get_node("Draw")
		var local := draw.get_local_mouse_position()
		var x := int(local.x / CELL)
		var y := int(local.y / CELL)
		_click_cell(wrap == _player_draw, grid, x, y, event)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		var grid := _grid_for(wrap)
		if grid == null:
			return
		var draw: Control = wrap.get_node("Draw")
		var local := draw.get_local_mouse_position()
		var uid := grid.cell(int(local.x / CELL), int(local.y / CELL))
		if uid.is_empty():
			return
		_held_uid = uid
		_held_from_player = wrap == _player_draw
		drop_requested.emit(uid) if _held_from_player else transfer_requested.emit(uid)
		_held_uid = ""
		_refresh()
		get_viewport().set_input_as_handled()


func _click_cell(is_player: bool, grid: InventoryGrid, x: int, y: int, event: InputEvent) -> void:
	var ctrl: bool = event is InputEventWithModifiers and event.ctrl_pressed
	var shift: bool = event is InputEventWithModifiers and event.shift_pressed
	var alt: bool = event is InputEventWithModifiers and event.alt_pressed
	var uid := grid.cell(x, y)
	if alt and is_player and not uid.is_empty():
		hotbar_bind_requested.emit(0, uid)
		return
	if ctrl and not uid.is_empty():
		_held_uid = uid
		_held_from_player = is_player
		transfer_requested.emit(uid)
		_held_uid = ""
		_refresh()
		return
	if shift and not uid.is_empty() and is_player:
		split_requested.emit(uid)
		return
	if _held_uid.is_empty():
		if uid.is_empty():
			return
		_held_uid = uid
		_held_from_player = is_player
		var item := grid.get_item(uid)
		_held_rotated = item.rotated if item else false
		_refresh()
		return
	if is_player:
		if _held_from_player:
			place_requested.emit(player_inventory_id, _held_uid, x, y, true)
		else:
			take_requested.emit(container_inventory_id, _held_uid, x, y)
	else:
		place_requested.emit(container_inventory_id, _held_uid, x, y, _held_from_player)
	_held_uid = ""
	_refresh()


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
		_held_uid = ""
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory_split") and not _held_uid.is_empty() and _held_from_player:
		split_requested.emit(_held_uid)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory_transfer") and not _held_uid.is_empty():
		transfer_requested.emit(_held_uid)
		_held_uid = ""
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
