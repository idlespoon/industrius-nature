extends CanvasLayer

const GridViewScript = preload("res://scenes/ui/grid_view.gd")

var _station_path := NodePath()
var _project_path := NodePath()
var _player_inventory: InventoryGrid
var _title: Label
var _status: Label
var _filter: LineEdit
var _recipe_box: VBoxContainer
var _queue_label: Label
var _capacity_label: Label
var _player_view: Control
var _input_view: Control
var _output_view: Control
var _project_view: Control
var _columns: BoxContainer
var _tabs: TabContainer
var _held_uid := ""
var _held_bin := ""
var _held_item: ItemInstance
var _feedback: Label
var _missing_count := 0


func _ready() -> void:
	layer = 25
	visible = false
	_build()
	get_viewport().size_changed.connect(_relayout)


func open_station(station_path: NodePath, player_inventory: InventoryGrid) -> void:
	_station_path = station_path
	_project_path = NodePath()
	_player_inventory = player_inventory
	_clear_hold()
	visible = true
	refresh(player_inventory)


func open_project(project_path: NodePath, player_inventory: InventoryGrid) -> void:
	_project_path = project_path
	_station_path = NodePath()
	_player_inventory = player_inventory
	_clear_hold()
	visible = true
	refresh(player_inventory)


func close() -> void:
	visible = false
	_clear_hold()


func show_feedback(message: String) -> void:
	if _feedback:
		_feedback.text = message


func refresh(player_inventory: InventoryGrid) -> void:
	_player_inventory = player_inventory
	if not visible:
		return
	_relayout()
	if not _station_path.is_empty():
		_refresh_station()
	elif not _project_path.is_empty():
		_refresh_project()


func _refresh_station() -> void:
	var station := get_node_or_null(_station_path)
	if station == null:
		_title.text = "Station unavailable"
		return
	_title.text = "%s" % str(station.prompt_text)
	_bind(_player_view, _player_inventory, "bag")
	_bind(_input_view, station.input_inventory, "input")
	_bind(_output_view, station.output_inventory, "output")
	_project_view.visible = false
	_input_view.visible = true
	_output_view.visible = true
	_rebuild_recipes(station)
	_status.visible = false
	_capacity_label.text = "Missing %d    Input %d stacks, %dx%d    Output %d stacks, %dx%d" % [
		_missing_count,
		station.input_inventory.items.size(),
		station.input_inventory.width,
		station.input_inventory.height,
		station.output_inventory.items.size(),
		station.output_inventory.width,
		station.output_inventory.height,
	]
	_queue_label.text = _queue_text(station)


func _refresh_project() -> void:
	var project := get_node_or_null(_project_path)
	if project == null:
		_title.text = "Project unavailable"
		return
	_title.text = "Industrial generator"
	_status.visible = true
	_bind(_player_view, _player_inventory, "bag")
	_bind(_project_view, project.inventory, "project")
	_input_view.visible = false
	_output_view.visible = false
	_project_view.visible = true
	var state := "complete" if bool(project.completed) else "waiting for 1 industrial generator"
	_status.text = "Status: %s\nContributions: %s\nShift+click the generator to deliver it." % [state, str(project.contributions)]
	_capacity_label.text = "Project slots %d/%d" % [project.inventory.items.size(), project.inventory.width * project.inventory.height]
	_clear_recipes()
	_queue_label.text = ""


func _rebuild_recipes(station: Node) -> void:
	_clear_recipes()
	var needle := _filter.text.strip_edges().to_lower()
	var missing_lines: PackedStringArray = []
	for recipe in RecipeRegistry.recipes_for_station(str(station.station_type)):
		var recipe_id := str(recipe.id)
		if not needle.is_empty() and not recipe_id.contains(needle) and not _recipe_matches(recipe, needle):
			continue
		var button := Button.new()
		var ready := _recipe_ready(station, recipe)
		button.text = "%s  %.0fs%s" % [recipe_id, float(recipe.duration_sec), "" if ready else "  missing"]
		button.clip_text = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = int(recipe.get("min_level", 1)) > 99
		button.pressed.connect(func() -> void: _start_recipe(recipe_id))
		_recipe_box.add_child(button)
		var detail := Label.new()
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.text = _ingredient_text(station, recipe)
		_recipe_box.add_child(detail)
		if not ready:
			missing_lines.append(recipe_id)
	_missing_count = missing_lines.size()


func _recipe_matches(recipe: Dictionary, needle: String) -> bool:
	for entry in recipe.get("inputs", []):
		if str(entry.get("def_id", "")).contains(needle):
			return true
	for entry in recipe.get("outputs", []):
		if str(entry.get("def_id", "")).contains(needle):
			return true
	return false


func _recipe_ready(station: Node, recipe: Dictionary) -> bool:
	for entry in recipe.get("inputs", []):
		if station.input_inventory.count_def(str(entry.get("def_id", ""))) < int(entry.get("qty", 0)):
			return false
	return true


func _ingredient_text(station: Node, recipe: Dictionary) -> String:
	var parts: PackedStringArray = []
	for entry in recipe.get("inputs", []):
		var def_id := str(entry.get("def_id", ""))
		var need := int(entry.get("qty", 0))
		var have: int = station.input_inventory.count_def(def_id)
		var def: ItemDef = Items.catalog().get_def(def_id)
		var name := def.display_name if def else def_id
		parts.append("%s %d/%d" % [name, have, need])
	return "Needs " + ", ".join(parts)


func _queue_text(station: Node) -> String:
	if station.queue.is_empty():
		return "Queue: idle"
	var now := Production.now() if Production else Time.get_unix_time_from_system()
	var lines: PackedStringArray = ["Queue"]
	var index := 0
	for job in station.queue:
		index += 1
		var progress := 0.0
		var duration := maxf(0.1, float(job.get("duration_sec", 1.0)))
		var status := str(job.get("status", ""))
		if status == "running" or status == "blocked":
			progress = clampf((now - float(job.get("started_unix", now))) / duration, 0.0, 1.0)
		lines.append("%d. %s  %s  %d%%" % [index, str(job.get("recipe_id", "")), status, int(progress * 100.0)])
	return "\n".join(lines)


func _bind(wrap: Control, grid: InventoryGrid, _bin: String) -> void:
	if wrap == null or grid == null:
		return
	var view: Control = wrap.get_node("Grid")
	view.bind_grid(grid)
	view.set_selection(_held_uid, _held_item)


func _start_recipe(recipe_id: String) -> void:
	var station := get_node_or_null(_station_path)
	if station == null:
		return
	var request_id := "%d_%s_%d" % [multiplayer.get_unique_id(), recipe_id, Time.get_ticks_msec()]
	station.request_start.rpc_id(1, recipe_id, request_id)


func _on_pressed(x: int, y: int, uid: String, shift: bool, ctrl: bool, _alt: bool, bin: String) -> void:
	if shift or ctrl:
		_quick(bin, uid)
		return
	if _held_uid.is_empty():
		if uid.is_empty():
			return
		_held_uid = uid
		_held_bin = bin
		_held_item = _item_in(bin, uid)
		refresh(_player_inventory)
		return
	if uid == _held_uid and bin == _held_bin:
		return
	_drop_held(bin, x, y)


func _on_released(x: int, y: int, _uid: String, bin: String) -> void:
	if _held_uid.is_empty():
		return
	var view := _view_for(bin)
	if view != null and view._press_cell == Vector2i(x, y):
		return
	_drop_held(bin, x, y)


func _drop_held(bin: String, x: int, y: int) -> void:
	if _held_uid.is_empty():
		return
	var request_id := _tx()
	if not _project_path.is_empty():
		_drop_project(bin, request_id)
		return
	var station := get_node_or_null(_station_path)
	if station == null:
		return
	if _held_bin == "bag" and bin == "input":
		station.request_deposit.rpc_id(1, _held_uid, x, y, -1, request_id)
	elif _held_bin != "bag" and bin == "bag":
		station.request_take.rpc_id(1, _held_bin, _held_uid, x, y, -1, request_id)
	elif _held_bin == bin and bin != "bag":
		station.request_move.rpc_id(1, bin, _held_uid, x, y, -1, request_id)
	elif _held_bin == "bag" and bin == "bag":
		var owner_player := get_parent()
		if owner_player != null and owner_player.has_method("request_move_item"):
			owner_player.request_move_item.rpc_id(1, _held_uid, x, y, -1, request_id)
	else:
		_feedback.text = "Move station items to the bag, or rearrange them inside the same station grid."
	_clear_hold()


func _drop_project(bin: String, _request_id: String) -> void:
	var project := get_node_or_null(_project_path)
	if project and _held_bin == "bag" and bin == "project":
		project.request_contribute.rpc_id(1, _held_uid)
	_clear_hold()


func _quick(bin: String, uid: String) -> void:
	if uid.is_empty():
		return
	if not _project_path.is_empty():
		var project := get_node_or_null(_project_path)
		if project and bin == "bag":
			project.request_contribute.rpc_id(1, uid)
		return
	var station := get_node_or_null(_station_path)
	if station == null:
		return
	var request_id := _tx()
	if bin == "bag":
		station.request_deposit.rpc_id(1, uid, -1, -1, -1, request_id)
	else:
		station.request_take.rpc_id(1, bin, uid, -1, -1, -1, request_id)


func _item_in(bin: String, uid: String) -> ItemInstance:
	if bin == "bag" and _player_inventory:
		return _player_inventory.get_item(uid)
	if not _project_path.is_empty():
		var project := get_node_or_null(_project_path)
		if project:
			return project.inventory.get_item(uid)
	var station := get_node_or_null(_station_path)
	if station == null:
		return null
	if bin == "input":
		return station.input_inventory.get_item(uid)
	if bin == "output":
		return station.output_inventory.get_item(uid)
	return null


func _tx() -> String:
	return "%d_%d" % [multiplayer.get_unique_id(), Time.get_ticks_usec()]


func _clear_hold() -> void:
	_held_uid = ""
	_held_bin = ""
	_held_item = null


func _clear_recipes() -> void:
	for child in _recipe_box.get_children():
		child.queue_free()


func _view_for(bin: String) -> Control:
	var wrap: Control = null
	if bin == "bag":
		wrap = _player_view
	elif bin == "input":
		wrap = _input_view
	elif bin == "output":
		wrap = _output_view
	elif bin == "project":
		wrap = _project_view
	if wrap == null:
		return null
	return wrap.get_node("Grid")


func _relayout() -> void:
	if _columns == null or _tabs == null:
		return
	var narrow := get_viewport().get_visible_rect().size.x < 860.0
	if narrow:
		_park_in_tabs()
	else:
		_park_in_columns()
	_columns.visible = not narrow
	_tabs.visible = narrow


func _park_in_tabs() -> void:
	if _player_view.get_parent() != _tabs:
		var station_col := _input_view.get_parent()
		var recipe_col := _filter.get_parent()
		_player_view.reparent(_tabs)
		station_col.reparent(_tabs)
		recipe_col.reparent(_tabs)
		_tabs.set_tab_title(0, "Bag")
		_tabs.set_tab_title(1, "Station")
		_tabs.set_tab_title(2, "Recipes")
	_player_view.visible = true
	_input_view.get_parent().visible = true


func _park_in_columns() -> void:
	if _player_view.get_parent() == _columns:
		return
	var station_col := _input_view.get_parent()
	var recipe_col := _filter.get_parent()
	_player_view.reparent(_columns)
	station_col.reparent(_columns)
	recipe_col.reparent(_columns)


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
			panel.offset_left = 12
			panel.offset_top = 12
			panel.offset_right = -12
			panel.offset_bottom = -12
			panel.custom_minimum_size = Vector2.ZERO


func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	add_child(root)
	_fit_root(root)
	get_viewport().size_changed.connect(func() -> void:
		_fit_root(root)
		_relayout()
	)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.5)
	root.add_child(dim)
	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.set_anchors_preset(Control.PRESET_TOP_LEFT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	root.add_child(margin)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.clip_contents = true
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.09, 0.11, 0.96)
	style.border_color = Color(0.28, 0.32, 0.38, 1)
	style.set_border_width_all(1)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	margin.add_child(panel)
	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(outer)
	_title = Label.new()
	outer.add_child(_title)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	outer.add_child(_status)
	_capacity_label = Label.new()
	outer.add_child(_capacity_label)
	_feedback = Label.new()
	outer.add_child(_feedback)
	_columns = HBoxContainer.new()
	_columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columns.add_theme_constant_override("separation", 12)
	outer.add_child(_columns)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.visible = false
	outer.add_child(_tabs)
	_player_view = _make_grid("Player bag", "bag")
	var station_col := VBoxContainer.new()
	station_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	station_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_input_view = _make_grid("Station input", "input")
	_output_view = _make_grid("Station output", "output")
	_project_view = _make_grid("Project", "project")
	station_col.add_child(_input_view)
	station_col.add_child(_output_view)
	station_col.add_child(_project_view)
	var recipe_col := VBoxContainer.new()
	recipe_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recipe_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	recipe_col.clip_contents = true
	recipe_col.custom_minimum_size = Vector2(180, 0)
	_filter = LineEdit.new()
	_filter.placeholder_text = "Filter recipes"
	_filter.text_changed.connect(func(_text: String) -> void: refresh(_player_inventory))
	recipe_col.add_child(_filter)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.clip_contents = true
	recipe_col.add_child(scroll)
	_recipe_box = VBoxContainer.new()
	_recipe_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_recipe_box)
	_queue_label = Label.new()
	_queue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	recipe_col.add_child(_queue_label)
	_columns.add_child(_player_view)
	_columns.add_child(station_col)
	_columns.add_child(recipe_col)
	_hint(outer)
	_fit_root(root)
	_relayout()


func _hint(outer: VBoxContainer) -> void:
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = "Click an item, then click a destination cell. Shift+click quick-transfers. Tab or Esc closes."
	outer.add_child(hint)


func _make_grid(label_text: String, bin: String) -> Control:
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
	view.custom_minimum_size = Vector2(140, 90)
	view.cell_pressed.connect(_on_pressed.bind(bin))
	view.cell_released.connect(_on_released.bind(bin))
	wrap.add_child(view)
	return wrap
