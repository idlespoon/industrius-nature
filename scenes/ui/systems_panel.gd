extends CanvasLayer

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const Arsenal = preload("res://game/combat/arsenal.gd")
const ItemIconRenderer = preload("res://scenes/ui/item_icon_renderer.gd")
const GridViewScript = preload("res://scenes/ui/grid_view.gd")
const JournalPages = preload("res://scenes/quests/journal_pages.gd")

signal craft_requested(recipe_id: String)
signal tracker_autohide_changed(autohide: bool)
signal settlement_access_requested(use_open: bool, build_open: bool)
signal closed

## The list at the side: caption, page, part of the page.
const SECTIONS := [
	["Journal", [["Quests", "quests", "Quests"], ["Goals", "quests", "Goals"], ["People", "quests", "People"], ["Codex", "quests", "Codex"], ["Standing", "quests", "Standing"]]],
	["Workshop", [["Crafting", "craft", ""], ["Fabrication", "quests", "Fabrication"]]],
	["You", [["Class", "class", "class"], ["Talents", "class", "talents"], ["Vault", "bank", ""], ["Settlement", "settlement", ""]]],
]

## A material the bag has too little of.
const MISSING := Color(0.93, 0.47, 0.42)
const STATIONS := {
	"inventory": ["By hand", "Things you can make anywhere. Kits become furniture and machines: press {build} to place one, and {pickup_object} to take it back.", ""],
	"workbench": ["Workbench", "You are at a workbench.", "Stand next to a workbench to make these."],
	"fabricator": ["Fabricator", "You are at a fabricator.", "Stand next to a fabricator to make these."],
}

var _window: PanelContainer
var _title: Label
var _side: VBoxContainer
var _entries := []
var _scroll: ScrollContainer
var _body: VBoxContainer
var _page := "quests"
var _player: Node
var _quest := {}
var _tracker_autohide := false
var _station := "inventory"


func _ready() -> void:
	layer = 27
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.02, 0.03, 0.55)
	root.add_child(dim)
	_window = PanelContainer.new()
	_window.add_theme_stylebox_override("panel", UiTheme.glass_panel_style(0.92))
	root.add_child(_window)
	var shell := HBoxContainer.new()
	shell.add_theme_constant_override("separation", 14)
	_window.add_child(shell)
	_side = VBoxContainer.new()
	_side.custom_minimum_size.x = 148
	_side.add_theme_constant_override("separation", 2)
	shell.add_child(_side)
	for group: Array in SECTIONS:
		var head := Label.new()
		head.text = str(group[0]).to_upper()
		UiTheme.apply_title(head, 11, Color(UiTheme.CYAN, 0.75))
		head.custom_minimum_size.y = 24
		head.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_side.add_child(head)
		for entry: Array in group[1]:
			var button := Button.new()
			button.text = entry[0]
			button.focus_mode = Control.FOCUS_NONE
			button.pressed.connect(_go.bind(str(entry[1]), str(entry[2])))
			_side.add_child(button)
			_entries.append([button, str(entry[1]), str(entry[2])])
	shell.add_child(VSeparator.new())
	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 8)
	shell.add_child(main)
	var header := HBoxContainer.new()
	main.add_child(header)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_title(_title, 20, UiTheme.TEXT)
	header.add_child(_title)
	var close := Button.new()
	close.text = "Close"
	close.focus_mode = Control.FOCUS_NONE
	UiTheme.apply_button(close)
	close.pressed.connect(close_panel)
	header.add_child(close)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UiTheme.apply_scroll(_scroll)
	main.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 6)
	_scroll.add_child(_body)
	get_viewport().size_changed.connect(_fit_window)
	_fit_window()


func bind_player(player: Node) -> void:
	if not Journal.changed.is_connected(_on_journal):
		Journal.changed.connect(_on_journal)
	_player = player


## The server has sent something new.
func _on_journal() -> void:
	# Not while a name is being typed: the page would throw the text away.
	if visible and _page == "quests" and not get_viewport().gui_get_focus_owner() is LineEdit:
		refresh()


func _fit_window() -> void:
	if _window == null:
		return
	var view := get_viewport().get_visible_rect().size
	_window.size = Vector2(minf(860.0, view.x - 24.0), minf(480.0, view.y - 24.0))
	_window.position = ((view - _window.size) * 0.5).round()


## One line of the list at the side. Class, talents and the vault have windows of their own.
func _go(page: String, part: String) -> void:
	match page:
		"class":
			close_panel()
			if _player != null and _player.has_node("CombatControl"):
				_player.get_node("CombatControl").panel.open(part)
		"bank":
			close_panel()
			if _player != null and _player.has_method("_on_dialogue_bank"):
				_player._on_dialogue_bank()
		_:
			if page == "quests":
				JournalPages.page = part
			_scroll.scroll_vertical = 0
			open_page(page)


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
	var part: String = JournalPages.page if _page == "quests" else ""
	for entry: Array in _entries:
		var here: bool = entry[1] == _page and entry[2] == part
		UiTheme.apply_plain(entry[0], here)
		if here:
			_title.text = entry[0].text
	for child in _body.get_children():
		child.queue_free()
	match _page:
		"craft":
			_build_craft()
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
	note.text = "This counts for every structure you own. While you build, {build_permission} changes it for the piece you look at."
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
	if CraftRegistry == null:
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_body.add_child(row)
	for station: String in STATIONS:
		var tab := Button.new()
		tab.text = STATIONS[station][0]
		tab.focus_mode = Control.FOCUS_NONE
		tab.custom_minimum_size = Vector2(120, 26)
		UiTheme.apply_button(tab)
		UiTheme.mark_tab(tab, station == _station)
		tab.pressed.connect(func() -> void:
			_station = station
			_scroll.scroll_vertical = 0
			refresh(), CONNECT_DEFERRED)
		row.add_child(tab)
	var near := _near(_station)
	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.text = str(STATIONS[_station][1]) if near else str(STATIONS[_station][2])
	UiTheme.apply_label(note, 12, UiTheme.MUTED if near else UiTheme.ACCENT)
	_body.add_child(note)
	# What can be made now comes first, what is still locked comes last.
	var ranked := []
	for recipe: Dictionary in CraftRegistry.recipes_for(_station):
		var locked: String = Journal.recipe_block(Journal.mine, str(recipe.get("id", "")))
		ranked.append([0 if locked.is_empty() and _can_craft(recipe) else 1 if locked.is_empty() else 2, ranked.size(), recipe, locked])
	ranked.sort_custom(func(one: Array, two: Array) -> bool: return one[0] < two[0] if one[0] != two[0] else one[1] < two[1])
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	_body.add_child(grid)
	# Armor that is still locked would fill the page four pieces at a time, so a set takes one card.
	var folded := {}
	for entry: Array in ranked:
		var outputs: Array = entry[2].get("outputs", [])
		var kind := str(Arsenal.armor_info(str(outputs[0].def_id)).get("set", "")) if not outputs.is_empty() else ""
		if str(entry[3]).is_empty() or kind.is_empty():
			grid.add_child(_recipe_card(entry[2], near, entry[3]))
			continue
		var fold := kind + str(entry[3])
		if not folded.has(fold):
			folded[fold] = 0
			for other: Array in ranked:
				var made: Array = other[2].get("outputs", [])
				if not made.is_empty() and str(Arsenal.armor_info(str(made[0].def_id)).get("set", "")) == kind and other[3] == entry[3]:
					folded[fold] += 1
			grid.add_child(_recipe_card(entry[2], near, entry[3], "%s armor, %d pieces" % [Arsenal.SETS[kind].name, folded[fold]] if folded[fold] > 1 else ""))


func _near(station: String) -> bool:
	return station == "inventory" or (_player != null and _player.has_method("near_station") and bool(_player.near_station(station)))


func _recipe_card(recipe: Dictionary, near: bool, locked: String, heading: String = "") -> Control:
	var outputs: Array = recipe.get("outputs", [])
	var output_id := str(outputs[0].get("def_id", "")) if not outputs.is_empty() else ""
	var def: ItemDef = Items.catalog().get_def(output_id)
	var able := _can_craft(recipe)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := UiTheme.glass_panel_style(0.5)
	style.set_content_margin_all(6)
	style.border_color = Color(UiTheme.CYAN, 0.55 if able and locked.is_empty() else 0.16)
	card.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(38, 38)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if IconRegistry and def != null:
		icon.texture = IconRegistry.texture_for_item(def)
	row.add_child(icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 1)
	row.add_child(words)
	var title := Label.new()
	var made := int(outputs[0].get("qty", 1)) if not outputs.is_empty() else 1
	title.text = (def.display_name if def else output_id) + (" x%d" % made if made > 1 else "")
	if not heading.is_empty():
		title.text = heading
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UiTheme.apply_label(title, 14, UiTheme.TEXT if locked.is_empty() else UiTheme.MUTED)
	words.add_child(title)
	if not locked.is_empty():
		var why := Label.new()
		why.text = locked
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiTheme.apply_label(why, 11, UiTheme.MUTED)
		words.add_child(why)
		row.modulate.a = 0.7
		return card
	var needs := HFlowContainer.new()
	needs.add_theme_constant_override("h_separation", 10)
	needs.add_theme_constant_override("v_separation", 0)
	words.add_child(needs)
	for entry: Dictionary in recipe.get("inputs", []):
		var id := str(entry.get("def_id", ""))
		var input: ItemDef = Items.catalog().get_def(id)
		var have: int = _player.inventory.count_def(id) if _player != null else 0
		var part := Label.new()
		part.text = "%s %d/%d" % [input.display_name if input else id, have, int(entry.get("qty", 0))]
		UiTheme.apply_label(part, 11, UiTheme.OK if have >= int(entry.get("qty", 0)) else MISSING)
		needs.add_child(part)
	var button := Button.new()
	button.text = "Craft"
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.disabled = not able or not near
	UiTheme.apply_button(button)
	button.pressed.connect(func() -> void: craft_requested.emit(str(recipe.get("id", ""))))
	row.add_child(button)
	return card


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
