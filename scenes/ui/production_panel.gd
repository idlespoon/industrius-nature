extends CanvasLayer

var _station_path := NodePath()
var _project_path := NodePath()
var _title: Label
var _body: Label
var _recipe_box: VBoxContainer
var _selected_uid := ""


func _ready() -> void:
	layer = 25
	visible = false
	_build()


func open_station(station_path: NodePath, player_inventory: InventoryGrid) -> void:
	_station_path = station_path
	_project_path = NodePath()
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	refresh(player_inventory)


func open_project(project_path: NodePath, player_inventory: InventoryGrid) -> void:
	_project_path = project_path
	_station_path = NodePath()
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	refresh(player_inventory)


func refresh(player_inventory: InventoryGrid) -> void:
	if not visible:
		return
	_clear_recipes()
	if not _station_path.is_empty():
		_refresh_station(player_inventory)
	elif not _project_path.is_empty():
		_refresh_project(player_inventory)


func _refresh_station(player_inventory: InventoryGrid) -> void:
	var station := get_node_or_null(_station_path)
	if station == null:
		_body.text = "Station unavailable."
		return
	_title.text = "%s  (%s)" % [str(station.prompt_text), str(station.station_type)]
	var lines: PackedStringArray = []
	lines.append("Input: %s" % _summarize(station.input_inventory))
	lines.append("Output: %s" % _summarize(station.output_inventory))
	lines.append("Bag: %s" % _summarize(player_inventory))
	var now := Production.now() if Production else Time.get_unix_time_from_system()
	if station.queue.is_empty():
		lines.append("Queue: idle")
	else:
		var index := 0
		for job in station.queue:
			index += 1
			var recipe: Dictionary = RecipeRegistry.get_recipe(str(job.get("recipe_id", "")))
			var progress := 0.0
			var duration := maxf(0.1, float(job.get("duration_sec", 1.0)))
			if str(job.get("status", "")) == "running" or str(job.get("status", "")) == "blocked":
				progress = clampf((now - float(job.get("started_unix", now))) / duration, 0.0, 1.0)
			lines.append("%d. %s  %s  %d%%" % [index, str(job.get("recipe_id", "")), str(job.get("status", "")), int(progress * 100.0)])
			if not recipe.is_empty():
				lines.append("    needs %s  makes %s  %.0fs" % [_pairs(recipe.inputs), _pairs(recipe.outputs), float(recipe.duration_sec)])
	_body.text = "\n".join(lines)
	for recipe in RecipeRegistry.recipes_for_station(str(station.station_type)):
		var button := Button.new()
		button.text = "%s  %.0fs  tier %d" % [str(recipe.id), float(recipe.duration_sec), int(recipe.tier)]
		var recipe_id := str(recipe.id)
		button.pressed.connect(func() -> void: _start_recipe(recipe_id))
		_recipe_box.add_child(button)
	_add_bag_buttons(player_inventory, true)
	_add_take_buttons(station.input_inventory, "input")
	_add_take_buttons(station.output_inventory, "output")


func _refresh_project(player_inventory: InventoryGrid) -> void:
	var project := get_node_or_null(_project_path)
	if project == null:
		_body.text = "Project unavailable."
		return
	_title.text = "Industrial generator"
	var state := "complete" if bool(project.completed) else "waiting for 1 industrial generator"
	_body.text = "Status: %s\nContributions: %s\nSite: %s\nBag: %s" % [
		state,
		str(project.contributions),
		_summarize(project.inventory),
		_summarize(player_inventory),
	]
	if bool(project.completed):
		return
	for uid in player_inventory.items.keys():
		var item: ItemInstance = player_inventory.get_item(str(uid))
		if item == null or item.def_id != "industrial_generator":
			continue
		var button := Button.new()
		button.text = "Deliver industrial generator"
		var captured := str(uid)
		button.pressed.connect(func() -> void: _deliver(captured))
		_recipe_box.add_child(button)


func _add_bag_buttons(player_inventory: InventoryGrid, deposit: bool) -> void:
	if not deposit:
		return
	for uid in player_inventory.items.keys():
		var item: ItemInstance = player_inventory.get_item(str(uid))
		if item == null:
			continue
		var button := Button.new()
		var def: ItemDef = Items.catalog().get_def(item.def_id)
		button.text = "Deposit %s x%d" % [def.display_name if def else item.def_id, item.quantity]
		_set_icon(button, def)
		var captured := str(uid)
		button.pressed.connect(func() -> void: _deposit(captured))
		_recipe_box.add_child(button)


func _add_take_buttons(grid: InventoryGrid, bin: String) -> void:
	for uid in grid.items.keys():
		var item: ItemInstance = grid.get_item(str(uid))
		if item == null:
			continue
		var button := Button.new()
		var def: ItemDef = Items.catalog().get_def(item.def_id)
		button.text = "Take %s x%d from %s" % [def.display_name if def else item.def_id, item.quantity, bin]
		_set_icon(button, def)
		var captured := str(uid)
		button.pressed.connect(func() -> void: _take(bin, captured))
		_recipe_box.add_child(button)


func _set_icon(button: Button, def: ItemDef) -> void:
	if IconRegistry == null or def == null:
		return
	button.icon = IconRegistry.texture_for_item(def)


func _deposit(uid: String) -> void:
	var station := get_node_or_null(_station_path)
	if station:
		station.request_deposit.rpc_id(1, uid)


func _take(bin: String, uid: String) -> void:
	var station := get_node_or_null(_station_path)
	if station:
		station.request_take.rpc_id(1, bin, uid)


func _start_recipe(recipe_id: String) -> void:
	var station := get_node_or_null(_station_path)
	if station == null:
		return
	var request_id := "%d_%s_%d" % [multiplayer.get_unique_id(), recipe_id, Time.get_ticks_msec()]
	station.request_start.rpc_id(1, recipe_id, request_id)


func _deliver(uid: String) -> void:
	var project := get_node_or_null(_project_path)
	if project:
		project.request_contribute.rpc_id(1, uid)


func _summarize(grid: InventoryGrid) -> String:
	if grid == null or grid.items.is_empty():
		return "empty"
	var parts: PackedStringArray = []
	for uid in grid.items.keys():
		var item: ItemInstance = grid.get_item(str(uid))
		if item:
			parts.append("%s x%d" % [item.def_id, item.quantity])
	return ", ".join(parts)


func _pairs(entries: Array) -> String:
	var parts: PackedStringArray = []
	for entry in entries:
		if typeof(entry) == TYPE_DICTIONARY:
			parts.append("%s x%d" % [str(entry.get("def_id", "")), int(entry.get("qty", 0))])
	return ", ".join(parts)


func _clear_recipes() -> void:
	for child in _recipe_box.get_children():
		child.queue_free()


func _build() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(280, 24)
	panel.custom_minimum_size = Vector2(640, 480)
	add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(620, 460)
	panel.add_child(scroll)
	var box := VBoxContainer.new()
	scroll.add_child(box)
	_title = Label.new()
	box.add_child(_title)
	_body = Label.new()
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_body)
	_recipe_box = VBoxContainer.new()
	box.add_child(_recipe_box)
	var close := Button.new()
	close.text = "Close"
	close.pressed.connect(func() -> void:
		visible = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	)
	box.add_child(close)
