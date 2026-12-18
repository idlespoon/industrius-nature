extends RefCounted
class_name InventoryGrid

## Tetris-style inventory. All fields serialize to Dictionary for later DB storage.

var width := 1
var height := 1
var inventory_id := ""
var items := {} # uid -> { "item": ItemInstance, "x": int, "y": int }
var _cells: PackedStringArray = PackedStringArray()


func setup(grid_width: int, grid_height: int, id: String = "") -> void:
	width = maxi(1, grid_width)
	height = maxi(1, grid_height)
	inventory_id = id
	items.clear()
	_cells.resize(width * height)
	for i in _cells.size():
		_cells[i] = ""


func cell(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= width or y >= height:
		return ""
	return _cells[y * width + x]


func get_entry(uid: String) -> Dictionary:
	return items.get(uid, {}) as Dictionary


func get_item(uid: String) -> ItemInstance:
	var entry: Dictionary = get_entry(uid)
	return entry.get("item") as ItemInstance


func occupied_rect(uid: String) -> Rect2i:
	var entry := get_entry(uid)
	if entry.is_empty():
		return Rect2i()
	var item: ItemInstance = entry.item
	var size := item.footprint(Items.catalog())
	return Rect2i(int(entry.x), int(entry.y), size.x, size.y)


func can_place(item: ItemInstance, x: int, y: int, ignore_uid: String = "") -> bool:
	if item == null or not Items.catalog().has_def(item.def_id):
		return false
	var size := item.footprint(Items.catalog())
	if x < 0 or y < 0 or x + size.x > width or y + size.y > height:
		return false
	for oy in size.y:
		for ox in size.x:
			var occupant := cell(x + ox, y + oy)
			if occupant.is_empty() or occupant == ignore_uid:
				continue
			return false
	return true


func place(item: ItemInstance, x: int, y: int) -> bool:
	if item == null or item.uid.is_empty() or items.has(item.uid):
		return false
	if not can_place(item, x, y):
		return false
	_stamp(item.uid, x, y, item.footprint(Items.catalog()), true)
	items[item.uid] = {"item": item, "x": x, "y": y}
	return true


func remove(uid: String) -> ItemInstance:
	var entry := get_entry(uid)
	if entry.is_empty():
		return null
	var item: ItemInstance = entry.item
	_stamp(uid, int(entry.x), int(entry.y), item.footprint(Items.catalog()), false)
	items.erase(uid)
	return item


func move(uid: String, x: int, y: int) -> bool:
	var entry := get_entry(uid)
	if entry.is_empty():
		return false
	var item: ItemInstance = entry.item
	if not can_place(item, x, y, uid):
		return false
	_stamp(uid, int(entry.x), int(entry.y), item.footprint(Items.catalog()), false)
	_stamp(uid, x, y, item.footprint(Items.catalog()), true)
	entry.x = x
	entry.y = y
	items[uid] = entry
	return true


func set_rotated(uid: String, rotated: bool) -> bool:
	var entry := get_entry(uid)
	if entry.is_empty():
		return false
	var item: ItemInstance = entry.item
	if item.rotated == rotated:
		return true
	var previous := item.rotated
	_stamp(uid, int(entry.x), int(entry.y), item.footprint(Items.catalog()), false)
	item.rotated = rotated
	if can_place(item, int(entry.x), int(entry.y), uid):
		_stamp(uid, int(entry.x), int(entry.y), item.footprint(Items.catalog()), true)
		items[uid] = entry
		return true
	item.rotated = previous
	_stamp(uid, int(entry.x), int(entry.y), item.footprint(Items.catalog()), true)
	return false


func find_fit(item: ItemInstance) -> Vector2i:
	if item == null:
		return Vector2i(-1, -1)
	for y in height:
		for x in width:
			if can_place(item, x, y):
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func try_stack_into_existing(item: ItemInstance) -> int:
	if item == null:
		return 0
	var remaining := item.quantity
	for uid in items.keys():
		if remaining <= 0:
			break
		var entry: Dictionary = items[uid]
		var other: ItemInstance = entry.item
		if other.def_id != item.def_id or other.rotated != item.rotated:
			continue
		var room := other.stack_room(Items.catalog())
		if room <= 0:
			continue
		var take := mini(room, remaining)
		other.quantity += take
		remaining -= take
	return remaining


func add_or_stack(item: ItemInstance) -> ItemInstance:
	if item == null:
		return null
	var leftover_qty := try_stack_into_existing(item)
	if leftover_qty <= 0:
		return null
	item.quantity = leftover_qty
	var spot := find_fit(item)
	if spot.x < 0:
		return item
	if not place(item, spot.x, spot.y):
		return item
	return null


func transfer_to(dest: InventoryGrid, uid: String, x: int, y: int) -> bool:
	if dest == null or dest == self:
		return false
	var entry := get_entry(uid)
	if entry.is_empty():
		return false
	var item: ItemInstance = entry.item
	var from_x := int(entry.x)
	var from_y := int(entry.y)
	if not dest.can_place(item, x, y):
		return false
	var removed := remove(uid)
	if removed == null:
		return false
	if dest.place(removed, x, y):
		return true
	# Never lose the item if destination placement fails after removal.
	place(removed, from_x, from_y)
	return false


func split_stack(uid: String, amount: int, x: int, y: int, new_uid: String = "") -> ItemInstance:
	if amount <= 0:
		return null
	var entry := get_entry(uid)
	if entry.is_empty():
		return null
	var source: ItemInstance = entry.item
	if source.quantity <= amount:
		return null
	var split := ItemInstance.make(
		new_uid if not new_uid.is_empty() else Items.catalog().next_uid("split"),
		source.def_id,
		amount,
		source.rotated
	)
	if not can_place(split, x, y):
		return null
	source.quantity -= amount
	if not place(split, x, y):
		source.quantity += amount
		return null
	return split


func count_def(def_id: String) -> int:
	var total := 0
	for uid in items.keys():
		var item: ItemInstance = items[uid].item
		if item.def_id == def_id:
			total += item.quantity
	return total


func sort_compact() -> void:
	var packed: Array = []
	for uid in items.keys():
		var entry: Dictionary = items[uid]
		packed.append((entry.item as ItemInstance).to_dict())
	packed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ca := str(a.get("def_id", ""))
		var cb := str(b.get("def_id", ""))
		if ca == cb:
			return int(a.get("quantity", 0)) > int(b.get("quantity", 0))
		return ca < cb
	)
	setup(width, height, inventory_id)
	for data in packed:
		var item := ItemInstance.from_dict(data)
		if add_or_stack(item) != null:
			var spot := find_fit(item)
			if spot.x >= 0:
				place(item, spot.x, spot.y)


func merge_stack(source_uid: String, target_uid: String) -> bool:
	if source_uid == target_uid:
		return false
	var source_entry := get_entry(source_uid)
	var target_entry := get_entry(target_uid)
	if source_entry.is_empty() or target_entry.is_empty():
		return false
	var source: ItemInstance = source_entry.item
	var target: ItemInstance = target_entry.item
	if source.def_id != target.def_id:
		return false
	var room := target.stack_room(Items.catalog())
	if room <= 0:
		return false
	var take := mini(room, source.quantity)
	target.quantity += take
	source.quantity -= take
	if source.quantity <= 0:
		remove(source_uid)
	return true


func total_weight() -> float:
	var sum := 0.0
	for uid in items.keys():
		var item: ItemInstance = items[uid].item
		sum += item.total_weight(Items.catalog())
	return sum


func to_dict() -> Dictionary:
	var packed_items := []
	for uid in items.keys():
		var entry: Dictionary = items[uid]
		var item: ItemInstance = entry.item
		packed_items.append({
			"x": int(entry.x),
			"y": int(entry.y),
			"item": item.to_dict(),
		})
	return {
		"inventory_id": inventory_id,
		"width": width,
		"height": height,
		"items": packed_items,
	}


func from_dict(data: Dictionary) -> void:
	setup(int(data.get("width", width)), int(data.get("height", height)), str(data.get("inventory_id", inventory_id)))
	var packed: Array = data.get("items", [])
	for entry in packed:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var item := ItemInstance.from_dict(entry.get("item", {}))
		place(item, int(entry.get("x", 0)), int(entry.get("y", 0)))


func _stamp(uid: String, x: int, y: int, size: Vector2i, fill: bool) -> void:
	for oy in size.y:
		for ox in size.x:
			var index := (y + oy) * width + (x + ox)
			_cells[index] = uid if fill else ""
