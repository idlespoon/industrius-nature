extends CanvasLayer

signal place_requested(inventory_id: String, uid: String, x: int, y: int, from_player: bool)
signal take_requested(inventory_id: String, uid: String, x: int, y: int)
signal rotate_requested(inventory_id: String, uid: String)
signal drop_requested(uid: String, quantity: int)
signal split_requested(uid: String)
signal split_place_requested(inventory_id: String, uid: String, x: int, y: int, quantity: int, from_player: bool)
signal split_amount_requested(inventory_id: String, uid: String, quantity: int)
signal sort_requested()
signal transfer_requested(uid: String)
signal hotbar_bind_requested(slot: int, uid: String)
signal closed

const Arsenal = preload("res://game/combat/arsenal.gd")
const Quality = preload("res://game/combat/quality.gd")
const GridViewScript = preload("res://scenes/ui/grid_view.gd")
const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const ItemIconRenderer = preload("res://scenes/ui/item_icon_renderer.gd")
const SIDE_WIDTH := 172.0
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
var _weight_label: Label
var _credits_label: Label
var _details: Label
## Damage, rate and magazine of a weapon: a column with its big number, its word and the difference to the one in hand.
var _stats: HBoxContainer
var _stat_cells: Array[VBoxContainer] = []
var _versus: Label
var _kind: Label
var _measures: Label
var _container_keys: Array[Control] = []
var _player_caption: Label
var _help: Button
var _controls_label: Label
var _item_name: Label
var _preview: TextureRect
var _hotbar_icons: Array[TextureRect] = []
var _status_label: Label
var _player_view: Control
var _container_view: Control
var _container_caption: Label
var _row: HBoxContainer
var _hover_uid := ""
var _hover_from_player := true
var trade_mode := false
var bank_mode := false
var side_view := false
const READABLE_CELL := 28
const COLUMN_CELL := 29
var _split_dialog: ConfirmationDialog
var _split_spin: SpinBox
var _split_uid := ""
var _split_inventory_id := ""
var _split_error: Label


func _ready() -> void:
	layer = 20
	visible = false
	_build()


func set_side_view(enabled: bool) -> void:
	if side_view == enabled:
		return
	side_view = enabled
	if not visible or not has_node("Root"):
		return
	var root := get_node("Root") as Control
	var window := root.get_node_or_null("Window") as Control
	if window == null:
		return
	var view := root.get_viewport().get_visible_rect().size
	var bias := 0.96 if side_view and _container_grid == null and not trade_mode and not bank_mode else 0.46
	window.position.x = clampf((view.x - window.size.x) * bias, 6.0, maxf(6.0, view.x - window.size.x - 6.0))


func set_trade_mode(enabled: bool) -> void:
	trade_mode = enabled
	if has_node("Root"):
		_fit_root(get_node("Root"))


func open_player(grid: InventoryGrid) -> void:
	_player_grid = grid
	player_inventory_id = grid.inventory_id
	_container_grid = null
	container_inventory_id = ""
	bank_mode = false
	_clear_hold()
	visible = true
	_title.text = "Bag"
	if has_node("Root"):
		_fit_root(get_node("Root"))
	_refresh()


func open_with_container(player_grid: InventoryGrid, container_grid: InventoryGrid) -> void:
	bank_mode = false
	_player_grid = player_grid
	_container_grid = container_grid
	player_inventory_id = player_grid.inventory_id
	container_inventory_id = container_grid.inventory_id
	_clear_hold()
	visible = true
	_title.text = "Bag and shipping container" if container_grid.height >= 40 else "Bag and storage"
	if has_node("Root"):
		_fit_root(get_node("Root"))
	_refresh()


func open_bank(player_grid: InventoryGrid, bank_grid: InventoryGrid) -> void:
	bank_mode = true
	_player_grid = player_grid
	_container_grid = bank_grid
	player_inventory_id = player_grid.inventory_id
	container_inventory_id = bank_grid.inventory_id
	_clear_hold()
	visible = true
	_title.text = "Bag and vault"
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
	_hover_uid = ""
	_container_grid = null
	closed.emit()


func _uses_column(grid: InventoryGrid) -> bool:
	if grid == null:
		return false
	return bank_mode or grid.height >= 40


func _fit_root(root: Control) -> void:
	var view := UiTheme.fit_root(root)
	var window := root.get_node_or_null("Window") as Control
	if window == null:
		return
	var storage_open := _container_grid != null
	var column_open := storage_open and _uses_column(_container_grid)
	var wide_storage := storage_open and _container_grid.width > 8 and not column_open
	var screen := Vector2(1120, 960) if column_open else (Vector2(1560, 920) if wide_storage else (Vector2(1280, 860) if storage_open else Vector2(780, 820)))
	var floor_size := Vector2(820, 512) if column_open else (Vector2(900, 560) if wide_storage else (Vector2(720, 520) if storage_open else Vector2(500, 480)))
	var bag_only := _container_grid == null and not trade_mode and not bank_mode
	var bias := 0.28 if trade_mode else (0.96 if bag_only and side_view else 0.46)
	var size := UiTheme.place_window(window, view, screen, floor_size, bias)
	_size_grids(size)


func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	UiTheme.apply_to(root)
	add_child(root)
	get_viewport().size_changed.connect(func() -> void: _fit_root(root))
	var catcher := ColorRect.new()
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.color = Color(0, 0, 0, 0)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(catcher)
	var window := PanelContainer.new()
	window.name = "Window"
	window.clip_contents = true
	window.add_theme_stylebox_override("panel", UiTheme.panel_style())
	root.add_child(window)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	window.add_child(box)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	box.add_child(header)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_title(_title, 19, UiTheme.TEXT)
	header.add_child(_title)
	_weight_label = Label.new()
	_weight_label.mouse_filter = Control.MOUSE_FILTER_STOP
	UiTheme.apply_label(_weight_label, 12)
	header.add_child(_weight_label)
	_credits_label = Label.new()
	UiTheme.apply_label(_credits_label, 12)
	header.add_child(_credits_label)
	_help = Button.new()
	_help.text = "?"
	_help.tooltip_text = "{inventory} or Esc closes.\nClick to select. Shift-click moves items across only while a container is open.\n{inventory_rotate} turn. {inventory_split} split. {inventory_drop} drop one. Shift+{inventory_drop} drop all. {inventory_transfer} move. {inventory_sort} sort. {hotbar_1}-{hotbar_5} hotbar."
	UiTheme.apply_button(_help)
	header.add_child(_help)
	var close := Button.new()
	close.text = "Close"
	UiTheme.apply_button(close)
	close.pressed.connect(_request_close)
	header.add_child(close)
	_status_label = Label.new()
	_status_label.visible = false
	UiTheme.apply_label(_status_label, 12, UiTheme.ACCENT)
	box.add_child(_status_label)
	_controls_label = Label.new()
	# Never shown: the row of keys below took its place, and a test reads the keys from here.
	_controls_label.visible = false
	_controls_label.text = "[{inventory_rotate}] Turn   [{inventory_split}] Split   [{inventory_drop}] Drop one   [{inventory_sort}] Sort"
	_row = HBoxContainer.new()
	_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_row.add_theme_constant_override("separation", 14)
	box.add_child(_row)
	_player_view = _make_grid("Bag")
	_row.add_child(_player_view)
	_container_view = _make_grid("Storage")
	_row.add_child(_container_view)
	_row.add_child(_make_side())
	box.add_child(_controls_label)
	_make_keys(box)
	_fit_root(root)


## One little row for each key, so that they can wrap where the window is narrow.
func _make_keys(parent: Node) -> void:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	parent.add_child(flow)
	for pair: Array in [["{inventory_rotate}", "turn"], ["{inventory_split}", "split"], ["{inventory_drop}", "drop one"], ["Shift + {inventory_drop}", "drop all"], ["{inventory_sort}", "sort"], ["{hotbar_1}-{hotbar_5}", "hotbar"]]:
		UiTheme.key_row(flow, [pair], 4)
	# Moving things across only matters with something else open.
	for pair: Array in [["{inventory_transfer}", "move"], ["Shift + Click", "move at once"]]:
		_container_keys.append(UiTheme.key_row(flow, [pair], 4))


func _make_side() -> Control:
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(SIDE_WIDTH, 0)
	side.add_theme_constant_override("separation", 5)
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(SIDE_WIDTH, 104)
	frame.add_theme_stylebox_override("panel", UiTheme.slot_style())
	side.add_child(frame)
	_preview = _make_icon()
	frame.add_child(_preview)
	_item_name = Label.new()
	_item_name.custom_minimum_size = Vector2(SIDE_WIDTH, 0)
	_item_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_label(_item_name, 15, UiTheme.TEXT)
	side.add_child(_item_name)
	_kind = Label.new()
	UiTheme.apply_label(_kind, 11, UiTheme.MUTED)
	side.add_child(_kind)
	_stats = HBoxContainer.new()
	_stats.add_theme_constant_override("separation", 4)
	side.add_child(_stats)
	for word: String in ["Damage", "Attacks/s", "Magazine"]:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", -2)
		_stats.add_child(cell)
		_stat_cells.append(cell)
		for part: Array in [["", 20, UiTheme.TEXT], [word, 10, UiTheme.MUTED], ["", 12, UiTheme.OK]]:
			var label := Label.new()
			label.text = part[0]
			UiTheme.apply_label(label, part[1], part[2])
			cell.add_child(label)
	_versus = Label.new()
	_versus.custom_minimum_size = Vector2(SIDE_WIDTH, 0)
	_versus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_label(_versus, 10, UiTheme.MUTED)
	side.add_child(_versus)
	# A long description scrolls instead of pushing the window out of the screen.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UiTheme.apply_scroll(scroll)
	side.add_child(scroll)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 5)
	scroll.add_child(words)
	_details = Label.new()
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_label(_details, 12, Color(UiTheme.TEXT, 0.82))
	words.add_child(_details)
	_measures = Label.new()
	_measures.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_label(_measures, 11, UiTheme.MUTED)
	words.add_child(_measures)
	var caption := Label.new()
	caption.text = "Hotbar"
	UiTheme.apply_label(caption, 12, UiTheme.MUTED)
	side.add_child(caption)
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 4)
	side.add_child(slots)
	for i in HOTBAR_SLOTS:
		# The key stands above its slot, where no picture can run into it.
		var place := VBoxContainer.new()
		place.add_theme_constant_override("separation", 1)
		slots.add_child(place)
		var number := Label.new()
		number.text = "{hotbar_%d}" % (i + 1)
		number.clip_text = true
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.apply_label(number, 10, UiTheme.MUTED)
		place.add_child(number)
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2((SIDE_WIDTH - 16.0) / HOTBAR_SLOTS, 34)
		slot.add_theme_stylebox_override("panel", UiTheme.slot_style())
		place.add_child(slot)
		var icon := _make_icon()
		slot.add_child(icon)
		_hotbar_icons.append(icon)
	return side


func _make_icon() -> TextureRect:
	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_PASS
	return icon


func _icon_for(def: ItemDef) -> Texture2D:
	var icons := get_node_or_null("/root/IconRegistry")
	if def == null or icons == null:
		return null
	return ItemIconRenderer.display_texture(icons.texture_for_item(def))


func _size_grids(window_size: Vector2) -> void:
	if _player_view == null:
		return
	var columns := 2 if _container_view != null and _container_view.visible else 1
	var width := maxf(160.0, (window_size.x - SIDE_WIDTH - 24.0 - 14.0 * columns) / float(columns))
	var height := maxf(120.0, window_size.y - 132.0)
	for wrap in [_player_view, _container_view]:
		if wrap == null:
			continue
		var view: Control = _view_of(wrap)
		if view == null:
			continue
		var scroll := wrap.get_node_or_null("Scroll") as ScrollContainer
		var grid: InventoryGrid = _player_grid if wrap == _player_view else _container_grid
		var column: bool = wrap == _container_view and _uses_column(grid)
		wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var readable: bool = wrap == _container_view and grid != null and not column and grid.width * grid.height >= 60
		if column:
			var cell := COLUMN_CELL
			view.set("lock_cell", cell)
			view.custom_minimum_size = Vector2(grid.width * cell + 2, grid.height * cell + 2)
			wrap.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			if scroll:
				scroll.custom_minimum_size = Vector2(grid.width * cell + 22, height)
				scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
				scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		elif readable:
			view.set("lock_cell", READABLE_CELL)
			view.custom_minimum_size = Vector2(grid.width * READABLE_CELL + 2, grid.height * READABLE_CELL + 2)
			if scroll:
				scroll.custom_minimum_size = Vector2(width, height)
				scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
				scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		else:
			view.set("lock_cell", 0)
			view.custom_minimum_size = Vector2(width, height)
			if scroll:
				scroll.custom_minimum_size = Vector2(width, height)
				scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
				scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		if view.has_method("_fit_cell"):
			view._fit_cell()
		view.queue_redraw()


func _make_grid(label_text: String) -> Control:
	var wrap := VBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var label := Label.new()
	label.text = label_text
	UiTheme.apply_label(label, 12, UiTheme.MUTED)
	wrap.add_child(label)
	if label_text == "Storage":
		_container_caption = label
	else:
		_player_caption = label
	var view: Control = GridViewScript.new()
	view.name = "Grid"
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.custom_minimum_size = Vector2(160, 100)
	view.cell_pressed.connect(_on_cell_pressed.bind(wrap))
	view.cell_right_pressed.connect(_on_cell_right_pressed.bind(wrap))
	view.cell_released.connect(_on_cell_released.bind(wrap))
	view.cell_hovered.connect(_on_cell_hovered.bind(wrap))
	if label_text == "Storage":
		var scroll := ScrollContainer.new()
		scroll.name = "Scroll"
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.custom_minimum_size = Vector2(160, 100)
		UiTheme.apply_scroll(scroll)
		scroll.add_child(view)
		wrap.add_child(scroll)
	else:
		wrap.add_child(view)
	return wrap


func _request_close() -> void:
	var owner_player := get_parent()
	if owner_player != null and owner_player.get("_ui") != null:
		owner_player._ui.close_active()
	else:
		close()


func _on_cell_hovered(_x: int, _y: int, uid: String, wrap: Control) -> void:
	_hover_uid = uid
	_hover_from_player = wrap == _player_view
	_refresh_details()


func _refresh_details() -> void:
	if _details == null:
		return
	var uid := _held_uid if not _held_uid.is_empty() else _hover_uid
	# With the mouse on nothing, show what is in your hands.
	if uid.is_empty():
		uid = equipped_uid
	var from_player := _held_from_player if not _held_uid.is_empty() else (_hover_from_player or _hover_uid.is_empty())
	_item_name.text = ""
	_item_name.visible = false
	_kind.visible = false
	_stats.visible = false
	_versus.visible = false
	_measures.visible = false
	_details.visible = true
	_preview.texture = null
	if uid.is_empty():
		_details.text = "Point at an item to see it here."
		return
	var grid := _player_grid if from_player else _container_grid
	var item: ItemInstance = grid.get_item(uid) if grid else null
	if item == null:
		_details.text = "Point at an item to see it here."
		return
	var def: ItemDef = Items.catalog().get_def(item.def_id)
	var footprint := item.footprint(Items.catalog())
	var lines: PackedStringArray = []
	_item_name.text = Quality.title(item)
	_item_name.visible = true
	_item_name.add_theme_color_override("font_color", Quality.color(item.traits) if Quality.of(item.traits) > 0 else UiTheme.TEXT)
	_preview.texture = _icon_for(def)
	if def:
		_kind.text = def.category.capitalize()
		_kind.visible = true
		var numbers := _weapon_numbers(item)
		var weapon := Arsenal.weapon(def.id)
		if not numbers.is_empty():
			_show_numbers(numbers, uid)
			if not weapon.is_empty():
				lines.append(str(weapon.text))
			if int(numbers.shots) > 1:
				lines.append("%d x %d damage with each shot" % [numbers.shots, roundi(numbers.each)])
			if Arsenal.AMMO.has(def.ammo_def):
				lines.append("Uses %ss" % str(Arsenal.AMMO[def.ammo_def].name).to_lower())
			lines.append_array(Quality.lines(item))
		else:
			lines.append_array(Arsenal.describe(def.id))
			if not lines.is_empty():
				lines.append_array(Quality.lines(item))
			elif def.damage > 0.0:
				lines.append("Damage %.0f" % def.damage)
	_details.text = "\n".join(lines)
	_details.visible = not lines.is_empty()
	_measures.text = "%d %s, weight %.1f, size %dx%d%s" % [item.quantity, "piece" if item.quantity == 1 else "pieces", item.total_weight(Items.catalog()), footprint.x, footprint.y, ", turned" if item.rotated else ""]
	_measures.visible = true


## Empty for everything that is not a gun or a blade. "damage" is what one pull of the trigger or one blow does.
func _weapon_numbers(item: ItemInstance) -> Dictionary:
	var def: ItemDef = Items.catalog().get_def(item.def_id) if item != null else null
	if def == null or def.damage <= 0.0 or not def.equip_slot in ["firearm", "melee"]:
		return {}
	var weapon := Arsenal.weapon(def.id)
	var shots := int(weapon.get("pellets", 1)) * int(weapon.get("burst", 1))
	var each := def.damage * Quality.strength(item.traits)
	return {"damage": each * shots, "each": each, "shots": shots, "rate": 1.0 / def.attack_cooldown, "magazine": def.magazine_size}


## The numbers of a weapon, and how they differ from the weapon in hand if that is another one.
func _show_numbers(numbers: Dictionary, uid: String) -> void:
	var in_hand: ItemInstance = _player_grid.get_item(equipped_uid) if _player_grid != null and not equipped_uid.is_empty() and equipped_uid != uid else null
	var other := _weapon_numbers(in_hand)
	_stats.visible = true
	var keys := ["damage", "rate", "magazine"]
	for i in keys.size():
		var cell := _stat_cells[i]
		# Rounded first, so that the difference fits the numbers on the screen.
		var step := 0.1 if keys[i] == "rate" else 1.0
		var value := snappedf(float(numbers[keys[i]]), step)
		var against := snappedf(float(other.get(keys[i], 0.0)), step)
		cell.visible = value > 0.0
		var form := "%.1f" if keys[i] == "rate" else "%.0f"
		(cell.get_child(0) as Label).text = form % value
		var more := value - against
		var difference := cell.get_child(2) as Label
		difference.visible = not other.is_empty()
		# A blade has no magazine to compare with.
		var same := absf(more) < step * 0.5 or against <= 0.0
		difference.text = "" if same else ("+" if more > 0.0 else "") + form % more
		difference.add_theme_color_override("font_color", UiTheme.OK if more > 0.0 else UiTheme.DANGER)
	_versus.visible = not other.is_empty()
	if in_hand != null:
		_versus.text = "Compared with the %s in your hand" % Quality.title(in_hand)


func _refresh() -> void:
	if _status_label:
		_status_label.visible = not _status_label.text.is_empty()
	if _credits_label:
		_credits_label.text = "%d credits" % credits
	if _weight_label and _player_grid != null:
		var used := _player_grid.occupied_count()
		var slots := _player_grid.width * _player_grid.height
		_weight_label.text = "Space %d / %d" % [used, slots]
		_weight_label.tooltip_text = "Everything in here weighs %.1f. You can carry any weight, only the space is limited." % _player_grid.total_weight()
	for row in _container_keys:
		row.visible = _container_grid != null
	if _player_caption:
		_player_caption.visible = _container_grid != null
	_refresh_details()
	for i in _hotbar_icons.size():
		var uid := hotbar[i] if i < hotbar.size() else ""
		var item: ItemInstance = _player_grid.get_item(uid) if _player_grid != null and not uid.is_empty() else null
		var def: ItemDef = Items.catalog().get_def(item.def_id) if item else null
		_hotbar_icons[i].texture = _icon_for(def)
		_hotbar_icons[i].tooltip_text = def.display_name if def else ""
	if _container_view:
		_container_view.visible = _container_grid != null
	if _container_caption:
		if bank_mode:
			_container_caption.text = "Vault"
		elif _container_grid != null and _uses_column(_container_grid) and not bank_mode:
			_container_caption.text = "Shipping Container"
		else:
			_container_caption.text = "Storage"
	if has_node("Root"):
		_fit_root(get_node("Root"))
	_bind_view(_player_view, _player_grid, true)
	if _container_grid != null:
		_bind_view(_container_view, _container_grid, false)


func _bind_view(wrap: Control, grid: InventoryGrid, is_player: bool) -> void:
	if wrap == null:
		return
	var view: Control = _view_of(wrap)
	view.bind_grid(grid)
	view.equipped_uid = equipped_uid if is_player else ""
	var offered: Array[String] = []
	if is_player:
		offered = trade_offer_uids
	view.trade_offer_uids = offered
	var held_item := _item_for_held()
	view.set_selection(_held_uid if _held_from_player == is_player else "", held_item)


func _item_for_held() -> ItemInstance:
	if _held_uid.is_empty():
		return null
	var grid := _player_grid if _held_from_player else _container_grid
	if grid == null:
		return null
	return grid.get_item(_held_uid)


func _view_of(wrap: Control) -> Control:
	if wrap == null:
		return null
	var direct := wrap.get_node_or_null("Grid") as Control
	if direct != null:
		return direct
	return wrap.get_node_or_null("Scroll/Grid") as Control


func _grid_for(wrap: Control) -> InventoryGrid:
	if wrap == _player_view:
		return _player_grid
	return _container_grid


func _on_cell_right_pressed(x: int, y: int, uid: String, shift: bool, wrap: Control) -> void:
	var grid := _grid_for(wrap)
	if grid == null:
		return
	var inventory_id := player_inventory_id if wrap == _player_view else container_inventory_id
	if shift and not uid.is_empty():
		_open_split_dialog(inventory_id, uid, grid)
		return
	if _held_uid.is_empty():
		return
	split_place_requested.emit(inventory_id, _held_uid, x, y, 1, _held_from_player)
	var held := _item_for_held()
	if held == null or held.quantity <= 1:
		_clear_hold()
	_refresh()


func _open_split_dialog(inventory_id: String, uid: String, grid: InventoryGrid) -> void:
	var item := grid.get_item(uid)
	if item == null or item.quantity < 2:
		show_feedback("That stack cannot be split.")
		return
	_ensure_split_dialog()
	_split_uid = uid
	_split_inventory_id = inventory_id
	_split_spin.min_value = 1
	_split_spin.max_value = item.quantity - 1
	_split_spin.value = 1
	_split_error.text = ""
	_split_dialog.popup_centered()


func _ensure_split_dialog() -> void:
	if _split_dialog != null:
		return
	_split_dialog = ConfirmationDialog.new()
	_split_dialog.title = "Split stack"
	_split_dialog.ok_button_text = "Confirm"
	_split_dialog.cancel_button_text = "Cancel"
	var box := VBoxContainer.new()
	var label := Label.new()
	label.text = "Quantity"
	box.add_child(label)
	_split_spin = SpinBox.new()
	_split_spin.min_value = 1
	_split_spin.step = 1
	_split_spin.rounded = true
	box.add_child(_split_spin)
	_split_error = Label.new()
	_split_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_split_error)
	_split_dialog.add_child(box)
	_split_dialog.confirmed.connect(_confirm_split_dialog)
	add_child(_split_dialog)


func _confirm_split_dialog() -> void:
	var quantity := int(_split_spin.value)
	if quantity < 1 or quantity > int(_split_spin.max_value):
		_split_error.text = "Choose a quantity from 1 to %d." % int(_split_spin.max_value)
		_split_dialog.popup_centered()
		return
	split_amount_requested.emit(_split_inventory_id, _split_uid, quantity)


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
	if trade_mode and is_player and not uid.is_empty():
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
	var view: Control = _view_of(wrap)
	if view._press_cell == Vector2i(x, y):
		_drag_uid = ""
		return
	_place_held(wrap == _player_view, x, y)
	_drag_uid = ""


func _input(event: InputEvent) -> void:
	if not visible or _held_uid.is_empty():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_drop_drag_under_mouse()


func _drop_drag_under_mouse() -> void:
	if _held_uid.is_empty():
		return
	for wrap in [_player_view, _container_view]:
		if wrap == null or not wrap.visible:
			continue
		var view: Control = _view_of(wrap)
		var local: Vector2 = view.get_local_mouse_position()
		if not Rect2(Vector2.ZERO, view.size).has_point(local):
			continue
		var cell: Vector2i = view._cell_at(local)
		if cell.x < 0:
			return
		if view._press_cell == cell and _drag_uid == _held_uid:
			_drag_uid = ""
			return
		_place_held(wrap == _player_view, cell.x, cell.y)
		return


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


func _selected_uid() -> String:
	if not _held_uid.is_empty():
		return _held_uid
	return _hover_uid


func _selected_from_player() -> bool:
	if not _held_uid.is_empty():
		return _held_from_player
	return _hover_from_player


func _rotate_selected() -> void:
	var uid := _selected_uid()
	if uid.is_empty():
		show_feedback("Select an item to rotate.")
		return
	var inv_id := player_inventory_id if _selected_from_player() else container_inventory_id
	rotate_requested.emit(inv_id, uid)


func _split_selected() -> void:
	var uid := _selected_uid()
	if uid.is_empty() or not _selected_from_player():
		show_feedback("Select a bag stack to split.")
		return
	var inventory_id := player_inventory_id
	if _player_grid:
		_open_split_dialog(inventory_id, uid, _player_grid)


func _drop_selected(quantity: int) -> void:
	var uid := _selected_uid()
	if uid.is_empty() or not _selected_from_player():
		show_feedback("Select a bag item to drop.")
		return
	drop_requested.emit(uid, quantity)
	if _held_uid == uid:
		_clear_hold()


func _transfer_selected() -> void:
	var uid := _selected_uid()
	if uid.is_empty():
		show_feedback("Select an item to transfer.")
		return
	transfer_requested.emit(uid)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var uid := _selected_uid()
	if event.is_action_pressed("inventory_rotate") and not uid.is_empty():
		_rotate_selected()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory_drop") and not uid.is_empty():
		var drop_all := event is InputEventWithModifiers and (event as InputEventWithModifiers).shift_pressed
		_drop_selected(-1 if drop_all else 1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory_split") and not uid.is_empty():
		_split_selected()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory_transfer") and not uid.is_empty():
		_transfer_selected()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory_sort"):
		sort_requested.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("hotbar_1"):
		hotbar_bind_requested.emit(0, uid)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("hotbar_2"):
		hotbar_bind_requested.emit(1, uid)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("hotbar_3"):
		hotbar_bind_requested.emit(2, uid)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("hotbar_4"):
		hotbar_bind_requested.emit(3, uid)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("hotbar_5"):
		hotbar_bind_requested.emit(4, uid)
		get_viewport().set_input_as_handled()
