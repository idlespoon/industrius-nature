extends CanvasLayer

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const ItemIconRenderer = preload("res://scenes/ui/item_icon_renderer.gd")
const GridViewScript = preload("res://scenes/ui/grid_view.gd")
const JournalPages = preload("res://scenes/quests/journal_pages.gd")

signal craft_requested(recipe_id: String)
signal class_requested(class_id: String)
signal skill_requested(skill_id: String)
signal tracker_autohide_changed(autohide: bool)
signal settlement_access_requested(use_open: bool, build_open: bool)
signal bank_move_requested(from_bank: bool, uid: String)
signal closed

var _window: PanelContainer
var _title: Label
var _tabs: HBoxContainer
var _scroll: ScrollContainer
var _body: VBoxContainer
var _page := "quests"
var _player: Node
var _quest := {}
var _tracker_autohide := false


func _ready() -> void:
	layer = 27
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.04, 0.35)
	root.add_child(dim)
	_window = PanelContainer.new()
	_window.set_anchors_preset(Control.PRESET_CENTER)
	_window.anchor_left = 0.5
	_window.anchor_right = 0.5
	_window.anchor_top = 0.5
	_window.anchor_bottom = 0.5
	_window.offset_left = -360
	_window.offset_right = 360
	_window.offset_top = -300
	_window.offset_bottom = 300
	_window.add_theme_stylebox_override("panel", UiTheme.glass_panel_style(0.86))
	root.add_child(_window)
	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 8)
	_window.add_child(shell)
	var header := HBoxContainer.new()
	shell.add_child(header)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_label(_title, 18, UiTheme.ACCENT)
	header.add_child(_title)
	var close := Button.new()
	close.text = "Close"
	UiTheme.apply_button(close)
	close.pressed.connect(close_panel)
	header.add_child(close)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	shell.add_child(_tabs)
	for tab_name in ["quests", "craft", "skills", "class", "bank", "settlement"]:
		var button := Button.new()
		button.text = tab_name.capitalize()
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.apply_button(button)
		button.pressed.connect(open_page.bind(tab_name))
		_tabs.add_child(button)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.custom_minimum_size = Vector2(0, 460)
	UiTheme.apply_scroll(_scroll)
	shell.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 6)
	_scroll.add_child(_body)
	_fit_window()


func bind_player(player: Node) -> void:
	if not Journal.changed.is_connected(_on_journal):
		Journal.changed.connect(_on_journal)
	_player = player


func _on_journal() -> void:
	if visible and _page == "quests":
		refresh()


func _fit_window() -> void:
	if _window == null:
		return
	var view := get_viewport().get_visible_rect().size
	var half_w := minf(360.0, maxf(220.0, view.x * 0.5 - 16.0))
	var half_h := minf(300.0, maxf(180.0, view.y * 0.5 - 16.0))
	_window.offset_left = -half_w
	_window.offset_right = half_w
	_window.offset_top = -half_h
	_window.offset_bottom = half_h
	if _scroll:
		_scroll.custom_minimum_size = Vector2(0, maxf(200.0, half_h * 2.0 - 120.0))


func open_page(page: String) -> void:
	_page = page
	visible = true
	_fit_window()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _player != null and _player.has_method("_current_quest"):
		_quest = _player._current_quest()
	refresh()


func close_panel() -> void:
	visible = false
	closed.emit()


func set_quest(quest: Dictionary) -> void:
	_quest = quest
	if visible and _page == "quests":
		refresh()


func refresh() -> void:
	_title.text = _page.capitalize()
	for child in _body.get_children():
		child.queue_free()
	match _page:
		"craft":
			_build_craft()
		"skills":
			_build_skills()
		"class":
			_build_class()
		"bank":
			_build_bank()
		"settlement":
			_build_settlement()
		_:
			_build_quests()


func _build_quests() -> void:
	if Journal.active and _player != null:
		JournalPages.build(self, _body, _player)
		return
	if Session:
		_tracker_autohide = bool(Session.quest_autohide)
	var toggle := CheckButton.new()
	toggle.text = "Autohide tracked quest"
	toggle.button_pressed = _tracker_autohide
	toggle.toggled.connect(func(on: bool) -> void:
		_tracker_autohide = on
		tracker_autohide_changed.emit(on)
	)
	_body.add_child(toggle)
	var note := Label.new()
	note.text = "The tracked quest stays transparent on the right side of the screen."
	UiTheme.apply_label(note, 12, UiTheme.MUTED)
	_body.add_child(note)
	if bool(_quest.get("complete", false)):
		var done := Label.new()
		done.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		done.text = "No active quest. Industrial Outpost is complete."
		UiTheme.apply_label(done, 13, UiTheme.OK)
		_body.add_child(done)
		return
	var summary := Label.new()
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.text = str(_quest.get("summary", "No active quest."))
	UiTheme.apply_label(summary, 13)
	_body.add_child(summary)
	var progress := Label.new()
	progress.text = "Progress %d / %d" % [int(_quest.get("done", 0)), int(_quest.get("total", 0))]
	UiTheme.apply_label(progress, 12, UiTheme.CYAN)
	_body.add_child(progress)
	var chest_header := false
	for objective in _quest.get("objectives", []):
		if not chest_header and str(objective.get("id", "")).begins_with("stores_"):
			chest_header = true
			var header := Label.new()
			header.text = "Project chest supplies"
			UiTheme.apply_label(header, 13, UiTheme.ACCENT)
			_body.add_child(header)
		_body.add_child(_icon_row(str(objective.get("icon_id", "")), "%s  %d/%d" % [str(objective.get("title", "")), int(objective.get("have", 0)), int(objective.get("need", 0))], bool(objective.get("done", false))))


func _build_settlement() -> void:
	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.text = "Settlement access applies to every structure you own. {build_permission} toggles visitor use. A wall panel can replace this menu later. Key: {settlement_menu}."
	UiTheme.apply_label(note, 12, UiTheme.MUTED)
	_body.add_child(note)
	if _player == null or Construction == null or not Construction.has_method("access_for"):
		return
	var access: Dictionary = Construction.access_for(str(_player.get("character_id")))
	var use_toggle := CheckButton.new()
	use_toggle.text = "Visitors can use doors, storage, and stations"
	use_toggle.button_pressed = bool(access.get("use_open", true))
	_body.add_child(use_toggle)
	var build_toggle := CheckButton.new()
	build_toggle.text = "Visitors can build and modify"
	build_toggle.button_pressed = bool(access.get("build_open", false))
	_body.add_child(build_toggle)
	var apply := func() -> void:
		settlement_access_requested.emit(use_toggle.button_pressed, build_toggle.button_pressed)
	use_toggle.toggled.connect(func(_on: bool) -> void: apply.call())
	build_toggle.toggled.connect(func(_on: bool) -> void: apply.call())


func _build_craft() -> void:
	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.text = "Inventory crafting makes placeable kits. Stations still manufacture materials. Place a kit on a foundation, then press {pickup_object} to pick the object back up."
	UiTheme.apply_label(note, 12, UiTheme.MUTED)
	_body.add_child(note)
	if CraftRegistry == null:
		return
	for station in ["inventory", "workbench", "fabricator"]:
		var header := Label.new()
		header.text = "Inventory" if station == "inventory" else station.capitalize()
		UiTheme.apply_label(header, 13, UiTheme.ACCENT)
		_body.add_child(header)
		for recipe in CraftRegistry.recipes_for(station):
			_body.add_child(_recipe_card(recipe))


func _build_skills() -> void:
	var note := Label.new()
	note.text = "Skill points: %d. This tree is the shared layout for later progression." % _skill_points()
	UiTheme.apply_label(note, 12, UiTheme.MUTED)
	_body.add_child(note)
	if ClassRegistry == null:
		return
	for node in ClassRegistry.skill_nodes():
		var rank := 0
		if _player != null:
			rank = int(_player.skill_ranks.get(str(node.id), 0))
		var row := _icon_row(str(node.icon_id), "%s  %s  rank %d" % [str(node.branch), str(node.title), rank], rank > 0)
		var button := Button.new()
		button.text = "Spend"
		UiTheme.apply_button(button)
		button.pressed.connect(func() -> void: skill_requested.emit(str(node.id)))
		row.add_child(button)
		_body.add_child(row)


func _build_class() -> void:
	var note := Label.new()
	note.text = "Each class has its own strengths and three powers. The first time you pick one, it comes with gear. N shows your class and armor."
	UiTheme.apply_label(note, 12, UiTheme.MUTED)
	_body.add_child(note)
	if ClassRegistry == null:
		return
	var current := str(_player.class_id) if _player != null else "survivor"
	for class_id in ClassRegistry.class_ids():
		var def: Dictionary = ClassRegistry.class_def(str(class_id))
		var row := _icon_row(str(def.icon_id), "%s  %s" % [str(def.title), str(def.summary)], str(class_id) == current)
		var button := Button.new()
		button.text = "Selected" if str(class_id) == current else "Select"
		button.disabled = str(class_id) == current
		UiTheme.apply_button(button)
		button.pressed.connect(func() -> void: class_requested.emit(str(class_id)))
		row.add_child(button)
		_body.add_child(row)


func _build_bank() -> void:
	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.text = "Personal bank storage opens as a long scrolling column. Talk to Iris, use the bank vault, or open it here."
	UiTheme.apply_label(note, 12, UiTheme.MUTED)
	_body.add_child(note)
	var open := Button.new()
	open.text = "Open bank storage"
	UiTheme.apply_button(open)
	open.pressed.connect(func() -> void:
		close_panel()
		if _player != null and _player.has_method("_on_dialogue_bank"):
			_player._on_dialogue_bank()
	)
	_body.add_child(open)


func _bank_list(title: String, grid: InventoryGrid, from_bank: bool) -> Control:
	var box := VBoxContainer.new()
	var label := Label.new()
	label.text = title
	UiTheme.apply_label(label, 13, UiTheme.ACCENT)
	box.add_child(label)
	if grid == null:
		return box
	for uid in grid.items.keys():
		var item: ItemInstance = grid.get_item(str(uid))
		if item == null:
			continue
		var def: ItemDef = Items.catalog().get_def(item.def_id)
		var row := _icon_row(def.icon_id if def else "", "%s x%d" % [def.display_name if def else item.def_id, item.quantity], false)
		var button := Button.new()
		button.text = "Withdraw" if from_bank else "Deposit"
		UiTheme.apply_button(button)
		button.pressed.connect(func() -> void: bank_move_requested.emit(from_bank, str(uid)))
		row.add_child(button)
		box.add_child(row)
	return box


func _recipe_card(recipe: Dictionary) -> Control:
	var outputs: Array = recipe.get("outputs", [])
	var output_id := str(outputs[0].get("def_id", "")) if not outputs.is_empty() else ""
	var def: ItemDef = Items.catalog().get_def(output_id)
	var row := _icon_row(def.icon_id if def else "", def.display_name if def else output_id, _can_craft(recipe))
	var needs := PackedStringArray()
	for entry in recipe.get("inputs", []):
		var input_def: ItemDef = Items.catalog().get_def(str(entry.get("def_id", "")))
		var have := 0
		if _player != null:
			have = _player.inventory.count_def(str(entry.get("def_id", "")))
		needs.append("%s %d/%d" % [input_def.display_name if input_def else str(entry.get("def_id", "")), have, int(entry.get("qty", 0))])
	var detail := Label.new()
	detail.text = ", ".join(needs)
	UiTheme.apply_label(detail, 11, UiTheme.MUTED)
	row.add_child(detail)
	var button := Button.new()
	button.text = "Craft"
	var station := str(recipe.get("station_type", "inventory"))
	var near := station == "inventory" or (_player != null and _player.has_method("near_station") and bool(_player.near_station(station)))
	button.disabled = not _can_craft(recipe) or not near
	if not near:
		button.text = "Need %s" % station.capitalize()
	var why: String = Journal.recipe_block(Journal.mine, str(recipe.get("id", "")))
	if not why.is_empty():
		button.disabled = true
		button.text = why
	UiTheme.apply_button(button)
	button.pressed.connect(func() -> void: craft_requested.emit(str(recipe.get("id", ""))))
	row.add_child(button)
	return row


func _can_craft(recipe: Dictionary) -> bool:
	if _player == null:
		return false
	if _player.has_method("free_actions_active") and bool(_player.free_actions_active()):
		return true
	for entry in recipe.get("inputs", []):
		if _player.inventory.count_def(str(entry.get("def_id", ""))) < int(entry.get("qty", 0)):
			return false
	return true


func _icon_row(icon_id: String, text: String, done: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(28, 28)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if IconRegistry:
		icon.texture = IconRegistry.get_texture(icon_id)
	row.add_child(icon)
	var label := Label.new()
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.text = text
	UiTheme.apply_label(label, 12, UiTheme.OK if done else UiTheme.TEXT)
	row.add_child(label)
	return row


func _skill_points() -> int:
	if _player == null:
		return 0
	var spent := 0
	for key in _player.skill_ranks.keys():
		spent += int(_player.skill_ranks[key])
	return maxi(0, int(_player.level) - 1 - spent)
