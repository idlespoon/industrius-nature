extends Control

signal cell_pressed(x: int, y: int, uid: String, shift: bool, ctrl: bool, alt: bool)
signal cell_released(x: int, y: int, uid: String)
signal cell_hovered(x: int, y: int, uid: String)

var grid: InventoryGrid
var cell_size := 32
var selected_uid := ""
var held_uid := ""
var held_item: ItemInstance
var equipped_uid := ""
var trade_offer_uids: Array[String] = []
var _hover := Vector2i(-1, -1)
var _press_cell := Vector2i(-1, -1)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	resized.connect(queue_redraw)
	mouse_exited.connect(_clear_hover)
	set_process(true)


func _process(_delta: float) -> void:
	if grid == null or not is_visible_in_tree():
		return
	var local := get_local_mouse_position()
	var inside := Rect2(Vector2.ZERO, size).has_point(local)
	_set_hover(_cell_at(local) if inside else Vector2i(-1, -1))


func bind_grid(next_grid: InventoryGrid) -> void:
	grid = next_grid
	_fit_cell()
	queue_redraw()


func set_selection(uid: String, item: ItemInstance) -> void:
	held_uid = uid
	held_item = item
	selected_uid = uid
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_fit_cell()


func _fit_cell() -> void:
	if grid == null:
		return
	var fit_x := int(size.x / maxf(1.0, float(grid.width)))
	var fit_y := int(size.y / maxf(1.0, float(grid.height)))
	if size.x < 2.0 or size.y < 2.0:
		cell_size = 18
	else:
		cell_size = clampi(mini(fit_x, fit_y), 12, 96)
	var compact := Vector2(grid.width * 12 + 2, grid.height * 12 + 2)
	if custom_minimum_size != compact:
		custom_minimum_size = compact


func _gui_input(event: InputEvent) -> void:
	if grid == null:
		return
	if event is InputEventMouseMotion:
		_set_hover(_cell_at(event.position))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var cell := _cell_at(event.position)
		if cell.x < 0:
			return
		var uid := grid.cell(cell.x, cell.y)
		if event.pressed:
			_press_cell = cell
			cell_pressed.emit(cell.x, cell.y, uid, event.shift_pressed, event.ctrl_pressed, event.alt_pressed)
		else:
			cell_released.emit(cell.x, cell.y, uid)
			_press_cell = Vector2i(-1, -1)
		accept_event()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		var cell := _cell_at(event.position)
		if cell.x < 0:
			return
		cell_pressed.emit(cell.x, cell.y, grid.cell(cell.x, cell.y), false, true, false)
		accept_event()


func _clear_hover() -> void:
	_set_hover(Vector2i(-1, -1))


func _set_hover(cell: Vector2i) -> void:
	if cell == _hover:
		return
	_hover = cell
	var uid := ""
	if grid != null and cell.x >= 0:
		uid = grid.cell(cell.x, cell.y)
	cell_hovered.emit(cell.x, cell.y, uid)
	_update_tooltip(uid)
	queue_redraw()


func _cell_at(local: Vector2) -> Vector2i:
	if grid == null or cell_size <= 0:
		return Vector2i(-1, -1)
	var x := int(local.x / cell_size)
	var y := int(local.y / cell_size)
	if x < 0 or y < 0 or x >= grid.width or y >= grid.height:
		return Vector2i(-1, -1)
	return Vector2i(x, y)


func _update_tooltip(uid: String) -> void:
	if grid == null or uid.is_empty():
		tooltip_text = ""
		return
	var item := grid.get_item(uid)
	if item == null:
		tooltip_text = ""
		return
	var def: ItemDef = Items.catalog().get_def(item.def_id)
	var size := item.footprint(Items.catalog())
	var lines: PackedStringArray = []
	lines.append(def.display_name if def else item.def_id)
	lines.append("Quantity: %d" % item.quantity)
	if def:
		lines.append("Category: %s" % def.category)
		lines.append("Size: %dx%d" % [size.x, size.y])
		lines.append("Weight: %.2f  (stack %.2f)" % [def.weight, item.total_weight(Items.catalog())])
		lines.append("Stack limit: %d" % def.max_stack)
		if not def.tool_type.is_empty():
			lines.append("Tool: %s" % def.tool_type)
		if def.damage > 0.0:
			lines.append("Damage: %.1f" % def.damage)
		if not def.equip_slot.is_empty():
			lines.append("Slot: %s" % def.equip_slot)
	if item.rotated:
		lines.append("Rotated")
	tooltip_text = "\n".join(lines)


func _draw() -> void:
	if grid == null:
		return
	_fit_cell()
	for y in grid.height:
		for x in grid.width:
			var rect := Rect2(x * cell_size, y * cell_size, cell_size - 1, cell_size - 1)
			draw_rect(rect, Color(0.11, 0.12, 0.14))
			var edge := Color(0.32, 0.30, 0.26)
			if _hover == Vector2i(x, y):
				edge = Color(0.62, 0.58, 0.46)
			draw_rect(rect, edge, false, 1.0)
	if held_item != null and _hover.x >= 0 and Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position()):
		_draw_preview()
	for uid in grid.items.keys():
		_draw_item(str(uid))


func _draw_preview() -> void:
	var size := held_item.footprint(Items.catalog())
	var occupant := grid.cell(_hover.x, _hover.y)
	var valid := false
	if not occupant.is_empty():
		var target := grid.get_item(occupant)
		valid = grid.can_stack_with(held_item, target) and target.stack_room(Items.catalog()) > 0
	else:
		valid = grid.can_place(held_item, _hover.x, _hover.y, held_uid)
	var color := Color(0.25, 0.75, 0.35, 0.35) if valid else Color(0.8, 0.2, 0.2, 0.35)
	var preview := Rect2(_hover.x * cell_size, _hover.y * cell_size, size.x * cell_size - 1, size.y * cell_size - 1)
	for oy in size.y:
		for ox in size.x:
			var cell_x := _hover.x + ox
			var cell_y := _hover.y + oy
			if cell_x < 0 or cell_y < 0 or cell_x >= grid.width or cell_y >= grid.height:
				continue
			var rect := Rect2(cell_x * cell_size, cell_y * cell_size, cell_size - 1, cell_size - 1)
			draw_rect(rect, color)
	var def: ItemDef = Items.catalog().get_def(held_item.def_id)
	var tex: Texture2D = IconRegistry.texture_for_item(def) if IconRegistry else null
	if tex:
		_draw_icon(tex, preview.grow(-4.0))


func _draw_item(uid: String) -> void:
	var entry: Dictionary = grid.get_entry(uid)
	if entry.is_empty():
		return
	var item: ItemInstance = entry.item
	var def: ItemDef = Items.catalog().get_def(item.def_id)
	var footprint: Vector2i = item.footprint(Items.catalog())
	var rect := Rect2(int(entry.x) * cell_size, int(entry.y) * cell_size, footprint.x * cell_size - 1, footprint.y * cell_size - 1)
	var color: Color = def.color if def else Color(0.7, 0.7, 0.7)
	draw_rect(rect, Color(color.r, color.g, color.b, 0.35))
	var border := Color(0, 0, 0, 0.7)
	var thick := 1.0
	if uid == selected_uid or uid == held_uid:
		border = Color(1, 1, 1, 0.95)
		thick = 2.0
	elif not equipped_uid.is_empty() and uid == equipped_uid:
		border = Color(0.95, 0.82, 0.25, 1.0)
		thick = 2.0
	elif trade_offer_uids.has(uid):
		border = Color(0.35, 0.75, 1.0, 1.0)
		thick = 2.0
	draw_rect(rect, border, false, thick)
	var tex: Texture2D = null
	if IconRegistry:
		tex = IconRegistry.texture_for_item(def)
	var label_space := 12.0 if def != null and def.max_stack > 1 else 4.0
	if tex:
		var pad := 3.0
		var icon_box := Rect2(rect.position + Vector2(pad, pad), rect.size - Vector2(pad * 2.0, pad * 2.0 + label_space))
		_draw_icon(tex, icon_box)
	var font := ThemeDB.fallback_font
	var font_size := clampi(int(cell_size * 0.32), 10, 14)
	if def != null and def.max_stack > 1:
		draw_string(font, Vector2(rect.position.x + 3, rect.end.y - 3), "x%d" % item.quantity, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	elif tex == null:
		var name := def.display_name if def else item.def_id
		draw_string(font, Vector2(rect.position.x + 3, rect.position.y + font_size + 2), name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)


func _draw_icon(tex: Texture2D, box: Rect2) -> void:
	if box.size.x < 4.0 or box.size.y < 4.0:
		return
	var tex_size := tex.get_size()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		return
	var scale := minf(box.size.x / tex_size.x, box.size.y / tex_size.y)
	var drawn := tex_size * scale
	var pos := box.position + (box.size - drawn) * 0.5
	draw_texture_rect(tex, Rect2(pos, drawn), false)
