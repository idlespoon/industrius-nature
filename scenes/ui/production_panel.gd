extends CanvasLayer

const GridViewScript = preload("res://scenes/ui/grid_view.gd")
const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const ItemIconRenderer = preload("res://scenes/ui/item_icon_renderer.gd")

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
var _shown := 0 # what the recipe cards were built from
var _progress: ProgressBar
var _progress_label: Label
var _queue_now: Label
var _queue_wait: Label
var _help: Button
var _controls_label: Label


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
		_feedback.visible = not message.is_empty()


func refresh(player_inventory: InventoryGrid) -> void:
	_player_inventory = player_inventory
	if not visible:
		return
	if has_node("Root"):
		_fit_root(get_node("Root"))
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
	_feedback.visible = not _feedback.text.is_empty()
	_capacity_label.text = "Missing %d    Input %d stacks, %dx%d    Output %d stacks, %dx%d" % [
		_missing_count,
		station.input_inventory.items.size(),
		station.input_inventory.width,
		station.input_inventory.height,
		station.output_inventory.items.size(),
		station.output_inventory.width,
		station.output_inventory.height,
	]
	if _controls_label:
		_controls_label.text = "[Shift+Click] Transfer stack    [Ctrl+Click] Transfer one    [Click] Pick up, then click a cell"
	_refresh_queue_view(station)


func _refresh_project() -> void:
	var project := get_node_or_null(_project_path)
	if project == null:
		_title.text = "Project unavailable"
		return
	_title.text = "Industrial generator"
	_status.visible = true
	_feedback.visible = not _feedback.text.is_empty()
	_bind(_player_view, _player_inventory, "bag")
	_bind(_project_view, project.inventory, "project")
	_input_view.visible = false
	_output_view.visible = false
	_project_view.visible = true
	var state := "complete" if bool(project.completed) else "waiting for 1 industrial generator"
	_status.text = "Status: %s\nContributions: %s\nShift+click the generator to deliver it." % [state, str(project.contributions)]
	_capacity_label.text = "Project slots %d/%d" % [project.inventory.items.size(), project.inventory.width * project.inventory.height]
	if _controls_label:
		_controls_label.text = "[Shift+Click] Deliver generator"
	_clear_recipes()
	if _queue_label:
		_queue_label.text = ""
	if _queue_now:
		_queue_now.text = ""
	if _queue_wait:
		_queue_wait.text = ""
	if _progress_label:
		_progress_label.text = ""
	if _progress:
		_progress.value = 0


func _rebuild_recipes(station: Node) -> void:
	var needle := _filter.text.strip_edges().to_lower()
	# Dozens of cards take a while to build, and most changes do not touch them.
	var now_shown := _shown_state(station, needle)
	if now_shown == _shown and _recipe_box.get_child_count() > 0:
		return
	_clear_recipes()
	_shown = now_shown
	_recipe_box.add_child(_case_row(station))
	var missing_lines: PackedStringArray = []
	for recipe in RecipeRegistry.recipes_for_station(str(station.station_type)):
		var recipe_id := str(recipe.id)
		if not needle.is_empty() and not recipe_id.contains(needle) and not _recipe_matches(recipe, needle):
			continue
		var ready := _recipe_ready(station, recipe)
		var locked := _recipe_locked(recipe)
		_recipe_box.add_child(_make_recipe_card(station, recipe, ready, locked))
		if not ready or locked:
			missing_lines.append(recipe_id)
	_missing_count = missing_lines.size()


## What a job can draw on: the machine, and on quest worlds the bag and the materials case as well.
func _have(station: Node, def_id: String) -> int:
	var count: int = station.input_inventory.count_def(def_id)
	if Journal.active and get_parent() != null and get_parent().get("inventory") != null:
		count += Journal.held(get_parent(), def_id)
	return count


func _runs_possible(station: Node, recipe: Dictionary) -> int:
	var runs := 99
	for entry: Dictionary in recipe.get("inputs", []):
		runs = mini(runs, _have(station, str(entry.def_id)) / maxi(1, int(entry.qty)))
	return runs


## Two buttons that save most of the dragging.
func _case_row(station: Node) -> Control:
	var row := HBoxContainer.new()
	if not Journal.active:
		return row
	var label := Label.new()
	label.text = "Machines use what is in your bag and your materials case."
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_label(label, 11, UiTheme.MUTED)
	row.add_child(label)
	var stow := Button.new()
	stow.text = "Store materials"
	stow.tooltip_text = "Moves every crafting material from your bag into your materials case"
	UiTheme.apply_button(stow)
	stow.pressed.connect(func() -> void: Journal.request_case.rpc_id(1, "stow", ""))
	row.add_child(stow)
	var take := Button.new()
	take.text = "Take finished"
	take.disabled = station.output_inventory.items.is_empty()
	UiTheme.apply_button(take)
	take.pressed.connect(func() -> void:
		for uid: String in station.output_inventory.items.keys():
			station.request_take.rpc_id(1, "output", uid, -1, -1, -1, "%s_%s" % [_tx(), uid]))
	row.add_child(take)
	return row


func _shown_state(station: Node, needle: String) -> int:
	var state := [str(station.get_path()) if station.is_inside_tree() else "", needle, station.output_inventory.items.is_empty()]
	for recipe in RecipeRegistry.recipes_for_station(str(station.station_type)):
		state.append(_recipe_ready(station, recipe))
		state.append(_recipe_locked(recipe))
		for entry in recipe.get("inputs", []):
			state.append(_have(station, str(entry.get("def_id", ""))))
	return hash(state)


func _recipe_title(recipe: Dictionary) -> String:
	var outputs: Array = recipe.get("outputs", [])
	if outputs.is_empty():
		return str(recipe.get("id", "Recipe"))
	var def_id := str(outputs[0].get("def_id", ""))
	var def: ItemDef = Items.catalog().get_def(def_id)
	return def.display_name if def else def_id


func _recipe_matches(recipe: Dictionary, needle: String) -> bool:
	if str(recipe.get("id", "")).contains(needle):
		return true
	if _recipe_title(recipe).to_lower().contains(needle):
		return true
	for entry in recipe.get("inputs", []):
		if str(entry.get("def_id", "")).contains(needle):
			return true
	for entry in recipe.get("outputs", []):
		if str(entry.get("def_id", "")).contains(needle):
			return true
	return false


func _recipe_ready(station: Node, recipe: Dictionary) -> bool:
	var owner_player := get_parent()
	if owner_player != null and owner_player.has_method("free_actions_active") and bool(owner_player.free_actions_active()):
		return true
	for entry in recipe.get("inputs", []):
		if _have(station, str(entry.get("def_id", ""))) < int(entry.get("qty", 0)):
			return false
	return true


func _ingredient_text(station: Node, recipe: Dictionary) -> String:
	var parts: PackedStringArray = []
	for entry in recipe.get("inputs", []):
		var def_id := str(entry.get("def_id", ""))
		var need := int(entry.get("qty", 0))
		var have := _have(station, def_id)
		var def: ItemDef = Items.catalog().get_def(def_id)
		var name := def.display_name if def else def_id
		parts.append("%s %d/%d" % [name, have, need])
	return "Needs " + ", ".join(parts)


func _recipe_locked(recipe: Dictionary) -> bool:
	var owner_player := get_parent()
	var level := 1
	if owner_player != null and owner_player.get("level") != null:
		level = int(owner_player.get("level"))
	return level < int(recipe.get("min_level", 1)) or not Journal.recipe_block(Journal.mine, str(recipe.get("id", ""))).is_empty()


func _make_recipe_card(station: Node, recipe: Dictionary, ready: bool, locked: bool) -> Control:
	var recipe_id := str(recipe.get("id", ""))
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.13, 0.15, 1)
	style.set_border_width_all(1)
	style.set_content_margin_all(6)
	if locked:
		style.border_color = Color(0.75, 0.28, 0.24, 1)
	elif ready:
		style.border_color = Color(0.32, 0.68, 0.36, 1)
	else:
		style.border_color = Color(0.78, 0.58, 0.22, 1)
	card.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	card.add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	column.add_child(header)
	var outputs: Array = recipe.get("outputs", [])
	var output_id := str(outputs[0].get("def_id", "")) if not outputs.is_empty() else ""
	var output_qty := int(outputs[0].get("qty", 1)) if not outputs.is_empty() else 1
	var output_def: ItemDef = Items.catalog().get_def(output_id)
	header.add_child(_icon_rect(output_def, 36))
	var title := Label.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var state_text := "Locked" if locked else ("Ready" if ready else "Missing")
	title.text = "%s x%d\n%.0fs  %s  Lv %d" % [
		output_def.display_name if output_def else output_id,
		output_qty,
		float(recipe.get("duration_sec", 0.0)),
		str(recipe.get("station_type", "")),
		int(recipe.get("min_level", 1)),
	]
	var why: String = Journal.recipe_block(Journal.mine, recipe_id)
	if not why.is_empty():
		title.text += "\n" + why
	UiTheme.apply_label(title, 12)
	title.tooltip_text = "%s. %s" % [state_text, _ingredient_text(station, recipe)]
	header.add_child(title)
	var craft := Button.new()
	craft.text = state_text
	craft.disabled = locked
	craft.tooltip_text = title.tooltip_text
	UiTheme.apply_button(craft)
	craft.pressed.connect(func() -> void: _start_recipe(recipe_id), CONNECT_DEFERRED)
	header.add_child(craft)
	if Journal.active and ready and not locked and _runs_possible(station, recipe) >= 5:
		var many := Button.new()
		many.text = "x5"
		many.tooltip_text = "Start five jobs"
		UiTheme.apply_button(many)
		many.pressed.connect(func() -> void:
			for i in 5:
				_start_recipe(recipe_id, i))
		header.add_child(many)
	var ingredients := HFlowContainer.new()
	ingredients.add_theme_constant_override("h_separation", 8)
	ingredients.add_theme_constant_override("v_separation", 2)
	column.add_child(ingredients)
	for entry in recipe.get("inputs", []):
		ingredients.add_child(_ingredient_block(station, entry))
	return card


func _ingredient_block(station: Node, entry: Dictionary) -> Control:
	var def_id := str(entry.get("def_id", ""))
	var need := int(entry.get("qty", 0))
	var have := _have(station, def_id)
	var missing := maxi(0, need - have)
	var def: ItemDef = Items.catalog().get_def(def_id)
	var block := HBoxContainer.new()
	block.tooltip_text = "%s  have %d  need %d  missing %d" % [def.display_name if def else def_id, have, need, missing]
	block.add_child(_icon_rect(def, 22))
	var label := Label.new()
	label.text = "%d/%d" % [have, need]
	UiTheme.apply_label(label, 11, UiTheme.TEXT if missing == 0 else Color(0.92, 0.72, 0.32, 1))
	block.add_child(label)
	return block


func _icon_rect(def: ItemDef, size: int) -> TextureRect:
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(size, size)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.tooltip_text = def.display_name if def else ""
	if IconRegistry:
		icon.texture = ItemIconRenderer.display_texture(IconRegistry.texture_for_item(def))
	return icon


func _queue_text(station: Node) -> String:
	var summary := _queue_summary(station)
	if str(summary.get("state", "")) == "idle":
		return "Queue idle"
	return "%s  %d%%  %.1fs left  %s" % [
		str(summary.get("title", "")),
		int(summary.get("percent", 0)),
		float(summary.get("remaining", 0.0)),
		str(summary.get("waiting_text", "")),
	]


func _queue_summary(station: Node) -> Dictionary:
	if station == null or station.queue.is_empty():
		return {"state": "idle", "title": "", "percent": 0, "remaining": 0.0, "waiting": 0, "waiting_text": "Queue idle"}
	var now := _production_now()
	var job: Dictionary = station.queue[0]
	var timing := _job_timing(job, now)
	var recipe: Dictionary = RecipeRegistry.get_recipe(str(job.get("recipe_id", "")))
	var title := _recipe_title(recipe) if not recipe.is_empty() else str(job.get("recipe_id", "Recipe"))
	var waiting := maxi(0, station.queue.size() - 1)
	var waiting_sec := 0.0
	for i in range(1, station.queue.size()):
		waiting_sec += maxf(0.1, float(station.queue[i].get("duration_sec", 1.0)))
	var status := str(job.get("status", ""))
	var state := "Crafting"
	if status == "blocked":
		state = "Output full"
	var waiting_text := "No jobs waiting"
	if waiting > 0:
		waiting_text = "%d waiting  %.0fs" % [waiting, waiting_sec]
	return {
		"state": state,
		"title": title,
		"percent": int(round(float(timing.progress) * 100.0)),
		"remaining": float(timing.remaining),
		"waiting": waiting,
		"waiting_text": waiting_text,
		"queue_remaining": float(timing.remaining) + waiting_sec,
	}


func _job_timing(job: Dictionary, now: float) -> Dictionary:
	var duration := maxf(0.1, float(job.get("duration_sec", 1.0)))
	var started := float(job.get("started_unix", 0.0))
	var completes := float(job.get("completes_unix", 0.0))
	if completes <= 0.0 and started > 0.0:
		completes = started + duration
	var status := str(job.get("status", ""))
	if status != "running" and status != "blocked":
		return {"progress": 0.0, "remaining": duration}
	if status == "blocked":
		return {"progress": 1.0, "remaining": 0.0}
	var remaining := duration
	if completes > 0.0:
		remaining = maxf(0.0, completes - now)
	elif started > 0.0:
		remaining = maxf(0.0, duration - (now - started))
	var progress := clampf(1.0 - (remaining / duration), 0.0, 1.0)
	return {"progress": progress, "remaining": remaining}


func _production_now() -> float:
	var production := get_node_or_null("/root/Production")
	if production != null and production.has_method("now"):
		return float(production.now())
	return float(Time.get_unix_time_from_system())


func _refresh_queue_view(station: Node) -> void:
	var summary := _queue_summary(station)
	if _queue_label:
		_queue_label.text = _queue_text(station)
	if str(summary.get("state", "")) == "idle":
		if _queue_now:
			_queue_now.text = "Queue idle"
		if _queue_wait:
			_queue_wait.text = "Start a recipe to craft."
		if _progress_label:
			_progress_label.text = "Idle"
		if _progress:
			_progress.value = 0
		return
	if _queue_now:
		_queue_now.text = "%s  %s" % [str(summary.get("state", "Crafting")), str(summary.get("title", ""))]
	if _queue_wait:
		_queue_wait.text = "%s    Queue time %.1fs" % [str(summary.get("waiting_text", "")), float(summary.get("queue_remaining", 0.0))]
	if _progress_label:
		_progress_label.text = "%s  %d%%  %.1fs left" % [
			str(summary.get("title", "")),
			int(summary.get("percent", 0)),
			float(summary.get("remaining", 0.0)),
		]
	if _progress:
		_progress.value = float(summary.get("percent", 0))


func _bind(wrap: Control, grid: InventoryGrid, _bin: String) -> void:
	if wrap == null or grid == null:
		return
	var view: Control = wrap.get_node("Grid")
	view.bind_grid(grid)
	view.set_selection(_held_uid, _held_item)


func _start_recipe(recipe_id: String, turn := 0) -> void:
	var station := get_node_or_null(_station_path)
	if station == null:
		return
	var request_id := "%d_%s_%d" % [multiplayer.get_unique_id(), recipe_id, Time.get_ticks_msec() + turn]
	station.request_start.rpc_id(1, recipe_id, request_id)


func _on_pressed(x: int, y: int, uid: String, shift: bool, ctrl: bool, _alt: bool, bin: String) -> void:
	if shift or ctrl:
		_quick(bin, uid, 1 if ctrl and not shift else -1)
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


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("inventory_sort"):
		var owner_player := get_parent()
		if owner_player != null and owner_player.has_method("_on_sort_requested"):
			owner_player._on_sort_requested()
		get_viewport().set_input_as_handled()
		return
	if not visible or _held_uid.is_empty():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		for bin in ["bag", "input", "output", "project"]:
			var view := _view_for(bin)
			if view == null or not view.is_visible_in_tree():
				continue
			var local: Vector2 = view.get_local_mouse_position()
			if not Rect2(Vector2.ZERO, view.size).has_point(local):
				continue
			var cell: Vector2i = view._cell_at(local)
			if cell.x < 0:
				return
			if view._press_cell == cell:
				return
			_drop_held(bin, cell.x, cell.y)
			return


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


func _quick(bin: String, uid: String, quantity: int = -1) -> void:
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
		station.request_deposit.rpc_id(1, uid, -1, -1, quantity, request_id)
	else:
		station.request_take.rpc_id(1, bin, uid, -1, -1, quantity, request_id)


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
	_shown = 0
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
	var window := get_node_or_null("Root/Window") as Control
	var view := get_viewport().get_visible_rect().size
	var width := window.size.x if window != null else view.x
	var screen_width := width * float(DisplayServer.window_get_size().x) / maxf(1.0, view.x)
	var narrow := width < 700.0 or screen_width < 840.0
	var entering_tabs := narrow and not _tabs.visible
	if narrow:
		_park_in_tabs()
		if entering_tabs:
			_tabs.current_tab = 0
	else:
		_park_in_columns()
	_show_sections()
	_columns.visible = not narrow
	_tabs.visible = narrow


func _park_in_tabs() -> void:
	if _player_view.get_parent() != _tabs:
		var station_col := _input_view.get_parent()
		var recipe_col := _filter.get_parent()
		_player_view.name = "Bag"
		station_col.name = "Station"
		recipe_col.name = "Recipes"
		_player_view.reparent(_tabs)
		station_col.reparent(_tabs)
		recipe_col.reparent(_tabs)
		_tabs.set_tab_title(0, "Bag")
		_tabs.set_tab_title(1, "Station")
		_tabs.set_tab_title(2, "Recipes")
		_tabs.current_tab = 0


func _park_in_columns() -> void:
	if _player_view.get_parent() == _columns:
		return
	var station_col := _input_view.get_parent()
	var recipe_col := _filter.get_parent()
	_restore_column(_player_view)
	_restore_column(station_col)
	_restore_column(recipe_col)


func _restore_column(node: Control) -> void:
	node.reparent(_columns)
	node.set_anchors_preset(Control.PRESET_TOP_LEFT)
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.size_flags_vertical = Control.SIZE_EXPAND_FILL
	node.visible = true


func _show_sections() -> void:
	if _player_view:
		_player_view.visible = true
	if _input_view:
		_input_view.get_parent().visible = true
	if _filter:
		_filter.get_parent().visible = true


func _fit_root(root: Control) -> void:
	var view := UiTheme.fit_root(root)
	var window := root.get_node_or_null("Window") as Control
	if window == null:
		return
	UiTheme.place_window(window, view, Vector2(1680, 980), Vector2(760, 500), 0.5)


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
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var catcher := ColorRect.new()
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.color = Color(0, 0, 0, 0)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(catcher)
	var panel := PanelContainer.new()
	panel.name = "Window"
	panel.clip_contents = true
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style())
	root.add_child(panel)
	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 4)
	panel.add_child(outer)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	outer.add_child(header)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_label(_title, 16, UiTheme.ACCENT)
	header.add_child(_title)
	_help = Button.new()
	_help.text = "?"
	_help.tooltip_text = "Click an item, then a destination cell.\nShift+Click transfers the whole stack.\nCtrl+Click transfers one item.\nTab or Esc closes."
	UiTheme.apply_button(_help)
	header.add_child(_help)
	var close := Button.new()
	close.text = "Close"
	UiTheme.apply_button(close)
	close.pressed.connect(_request_close)
	header.add_child(close)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_label(_status, 12)
	outer.add_child(_status)
	_capacity_label = Label.new()
	UiTheme.apply_label(_capacity_label, 11, UiTheme.MUTED)
	outer.add_child(_capacity_label)
	_controls_label = Label.new()
	_controls_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_controls_label.text = "Shift+Click stack   Ctrl+Click one   Z sort"
	UiTheme.apply_label(_controls_label, 12, UiTheme.TEXT)
	outer.add_child(_controls_label)
	_feedback = Label.new()
	_feedback.visible = false
	UiTheme.apply_label(_feedback, 12, UiTheme.ACCENT)
	outer.add_child(_feedback)
	_progress_label = Label.new()
	UiTheme.apply_label(_progress_label, 12, UiTheme.ACCENT)
	outer.add_child(_progress_label)
	_progress = ProgressBar.new()
	_progress.min_value = 0
	_progress.max_value = 100
	_progress.value = 0
	_progress.show_percentage = false
	_progress.custom_minimum_size = Vector2(0, 14)
	UiTheme.apply_progress(_progress)
	outer.add_child(_progress)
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
	_project_view.visible = false
	var recipe_col := VBoxContainer.new()
	recipe_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recipe_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	recipe_col.clip_contents = true
	recipe_col.custom_minimum_size = Vector2(180, 0)
	_filter = LineEdit.new()
	_filter.placeholder_text = "Filter recipes"
	_filter.add_theme_font_size_override("font_size", 12)
	_filter.text_changed.connect(func(_text: String) -> void: refresh(_player_inventory))
	recipe_col.add_child(_filter)
	var queue_panel := PanelContainer.new()
	queue_panel.add_theme_stylebox_override("panel", UiTheme.panel_style())
	recipe_col.add_child(queue_panel)
	var queue_box := VBoxContainer.new()
	queue_box.add_theme_constant_override("separation", 2)
	queue_panel.add_child(queue_box)
	_queue_now = Label.new()
	_queue_now.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_label(_queue_now, 13, UiTheme.TEXT)
	queue_box.add_child(_queue_now)
	_queue_wait = Label.new()
	_queue_wait.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_label(_queue_wait, 12, UiTheme.MUTED)
	queue_box.add_child(_queue_wait)
	_queue_label = Label.new()
	_queue_label.visible = false
	queue_box.add_child(_queue_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.clip_contents = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	recipe_col.add_child(scroll)
	_recipe_box = VBoxContainer.new()
	_recipe_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_recipe_box)
	_columns.add_child(_player_view)
	_columns.add_child(station_col)
	_columns.add_child(recipe_col)
	_fit_root(root)
	_relayout()


func _request_close() -> void:
	var owner_player := get_parent()
	if owner_player != null and owner_player.get("_ui") != null:
		owner_player._ui.close_active()
	else:
		close()


func _process(_delta: float) -> void:
	if not visible or _station_path.is_empty():
		return
	var station := get_node_or_null(_station_path)
	if station != null:
		_refresh_queue_view(station)


func _update_progress(station: Node) -> void:
	_refresh_queue_view(station)


func _make_grid(label_text: String, bin: String) -> Control:
	var wrap := VBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var label := Label.new()
	label.text = label_text
	UiTheme.apply_label(label, 12, UiTheme.MUTED)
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
