extends Control

const Quality = preload("res://game/combat/quality.gd")
const ItemIconRenderer = preload("res://scenes/ui/item_icon_renderer.gd")

signal cell_pressed(x: int, y: int, uid: String, shift: bool, ctrl: bool, alt: bool)
signal cell_right_pressed(x: int, y: int, uid: String, shift: bool)
signal cell_released(x: int, y: int, uid: String)
signal cell_hovered(x: int, y: int, uid: String)

var grid: InventoryGrid
var cell_size := 32
var lock_cell := 0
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
	if lock_cell > 0:
		cell_size = lock_cell
		var locked := Vector2(grid.width * cell_size + 2, grid.height * cell_size + 2)
		if custom_minimum_size != locked:
			custom_minimum_size = locked
		size = locked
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
		cell_right_pressed.emit(cell.x, cell.y, grid.cell(cell.x, cell.y), event.shift_pressed)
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
			draw_rect(rect, Color(0.085, 0.095, 0.115))
			var edge := Color(0.19, 0.21, 0.24)
			if _hover == Vector2i(x, y):
				edge = Color(0.62, 0.56, 0.40)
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
	var preview := ItemIconRenderer.footprint_rect(Vector2(_hover.x * cell_size, _hover.y * cell_size), size, cell_size)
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
	ItemIconRenderer.draw_item(self, preview, tex, def, held_item.quantity, held_item.rotated, 0.72)


func _draw_item(uid: String) -> void:
	var entry: Dictionary = grid.get_entry(uid)
	if entry.is_empty():
		return
	var item: ItemInstance = entry.item
	var def: ItemDef = Items.catalog().get_def(item.def_id)
	var footprint: Vector2i = item.footprint(Items.catalog())
	var rect := ItemIconRenderer.footprint_rect(Vector2(int(entry.x) * cell_size, int(entry.y) * cell_size), footprint, cell_size)
	var color: Color = def.color if def else Color(0.7, 0.7, 0.7)
	var border := color.lerp(Color(0.5, 0.54, 0.58), 0.55)
	var thick := 1
	if _hover.x >= 0 and grid.cell(_hover.x, _hover.y) == uid:
		border = Color(0.86, 0.78, 0.55)
	if uid == selected_uid or uid == held_uid:
		border = Color(1, 1, 1, 0.95)
		thick = 2
	elif not equipped_uid.is_empty() and uid == equipped_uid:
		border = Color(0.95, 0.82, 0.25, 1.0)
		thick = 2
	elif trade_offer_uids.has(uid):
		border = Color(0.35, 0.75, 1.0, 1.0)
		thick = 2
	elif Quality.of(item.traits) > 0:
		border = Quality.color(item.traits)
		thick = 2
	ItemIconRenderer.draw_tile(self, rect, color, border, thick)
	var tex: Texture2D = null
	if IconRegistry:
		tex = IconRegistry.texture_for_item(def)
	var alpha := 0.45 if uid == held_uid else 1.0
	ItemIconRenderer.draw_item(self, rect, tex, def, item.quantity, item.rotated, alpha)
