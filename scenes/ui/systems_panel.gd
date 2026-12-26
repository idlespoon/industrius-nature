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
	["Journal", [["Quests", "quests", "Quests"], ["Goals", "quests", "Goals"], ["People", "quests", "People"], ["Codex", "quests", "Codex"], ["Catalog", "quests", "Catalog"], ["Standing", "quests", "Standing"]]],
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
## The colour chosen for a weapon that comes in several: name of the weapon -> recipe id.
var _colours := {}
## Pictures whose empty border is still to be measured: [control, texture].
var _waiting := []
## The part of each picture that is not empty, by texture.
static var _cuts := {}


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
	JournalPages.fade_edge(_scroll)
	set_process(false)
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
	_waiting.clear()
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
	# What can be made now comes first, then what lacks materials, then one group for each lock.
	var ready := []
	var short := []
	var locked := {}
	for recipe: Dictionary in CraftRegistry.recipes_for(_station):
		var why: String = Journal.recipe_block(Journal.mine, str(recipe.get("id", "")))
		if not why.is_empty():
			if not locked.has(why):
				locked[why] = []
			locked[why].append(recipe)
		elif _can_craft(recipe):
			ready.append(recipe)
		else:
			short.append(recipe)
	for group: Array in [[ready, "You have the materials for these", UiTheme.OK], [short, "More materials needed", UiTheme.TEXT]]:
		if (group[0] as Array).is_empty():
			continue
		var head := Label.new()
		head.text = group[1]
		UiTheme.apply_label(head, 13, group[2])
		_body.add_child(head)
		var grid := _card_grid(2)
		for family: Array in _families(group[0], false):
			grid.add_child(_recipe_card(family, near))
		JournalPages.fill_row(grid)
	for why: String in JournalPages.sorted_reasons(locked.keys()):
		JournalPages.lock_heading(_body, why)
		var grid := _card_grid(3)
		for family: Array in _families(locked[why], true):
			grid.add_child(_locked_card(family))
		JournalPages.fill_row(grid)


func _card_grid(columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	_body.add_child(grid)
	return grid


func _output_of(recipe: Dictionary) -> String:
	var outputs: Array = recipe.get("outputs", [])
	return str(outputs[0].get("def_id", "")) if not outputs.is_empty() else ""


## "Arc Blade" for a weapon named "Arc Blade, Azure", and nothing for one that has no colours.
func _stem(def_id: String) -> String:
	var called := str(Arsenal.weapon(def_id).get("name", ""))
	return called.get_slice(", ", 0) if called.contains(", ") else ""


## Recipes that share a card: the colours of one weapon and, with sets, the pieces of one armor.
func _families(recipes: Array, sets: bool) -> Array:
	var out := {}
	for recipe: Dictionary in recipes:
		var id := _output_of(recipe)
		var key := _stem(id)
		if key.is_empty() and sets:
			key = str(Arsenal.armor_info(id).get("set", ""))
		if key.is_empty():
			key = str(recipe.get("id", ""))
		if not out.has(key):
			out[key] = []
		out[key].append(recipe)
	return out.values()


## The one of a family that its card shows: the chosen colour, or the chest piece of an armor.
func _shown(family: Array) -> Dictionary:
	var chosen := str(_colours.get(_stem(_output_of(family[0])), ""))
	for recipe: Dictionary in family:
		if str(recipe.get("id", "")) == chosen or str(Arsenal.armor_info(_output_of(recipe)).get("slot", "")) == "chest":
			return recipe
	return family[0]


func _near(station: String) -> bool:
	return station == "inventory" or (_player != null and _player.has_method("near_station") and bool(_player.near_station(station)))


func _recipe_card(family: Array, near: bool) -> Control:
	var recipe := _shown(family)
	var outputs: Array = recipe.get("outputs", [])
	var output_id := _output_of(recipe)
	var def: ItemDef = Items.catalog().get_def(output_id)
	var able := _can_craft(recipe)
	var card := _plate(0.55 if able else 0.16, 6)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	row.add_child(_picture(def, 38.0))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 1)
	row.add_child(words)
	var made := int(outputs[0].get("qty", 1)) if not outputs.is_empty() else 1
	var head := HBoxContainer.new()
	words.add_child(head)
	_card_title(head, (def.display_name if def else output_id) + (" x%d" % made if made > 1 else ""), 14, UiTheme.TEXT)
	_colour_dots(head, family, recipe, card, func() -> Control: return _recipe_card(family, near))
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


## Small, because the heading above already says what is missing. The materials are in the tooltip.
func _locked_card(family: Array) -> Control:
	var recipe := _shown(family)
	var output_id := _output_of(recipe)
	var def: ItemDef = Items.catalog().get_def(output_id)
	var card := _plate(0.16, 4)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)
	row.add_child(_picture(def, 30.0, 0.85))
	var title: String = def.display_name if def else output_id
	var armor := str(Arsenal.armor_info(output_id).get("set", ""))
	if family.size() > 1:
		title = _stem(output_id) if armor.is_empty() else "%s armor, %d pieces" % [Arsenal.SETS[armor].name, family.size()]
	_card_title(row, title, 12, UiTheme.MUTED)
	_colour_dots(row, family, recipe, card, func() -> Control: return _locked_card(family))
	if armor.is_empty() or family.size() == 1:
		var parts := PackedStringArray()
		for entry: Dictionary in recipe.get("inputs", []):
			var input: ItemDef = Items.catalog().get_def(str(entry.get("def_id", "")))
			parts.append("%d %s" % [int(entry.get("qty", 0)), input.display_name if input else str(entry.get("def_id", ""))])
		card.tooltip_text = "%s\nMade from %s" % [def.display_name if def else output_id, ", ".join(parts)]
	return card


func _plate(edge: float, margin: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := UiTheme.glass_panel_style(0.5)
	style.set_content_margin_all(margin)
	style.border_color = Color(UiTheme.CYAN, edge)
	card.add_theme_stylebox_override("panel", style)
	return card


func _card_title(parent: Node, text: String, size: int, color: Color) -> void:
	var title := Label.new()
	title.text = text
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UiTheme.apply_label(title, size, color)
	parent.add_child(title)


## One dot for every colour of a weapon. A click puts the card of that colour in the place of this one.
func _colour_dots(parent: Node, family: Array, shown: Dictionary, card: Control, remake: Callable) -> void:
	var stem := _stem(_output_of(shown))
	if family.size() < 2 or stem.is_empty():
		return
	var dots := HBoxContainer.new()
	dots.add_theme_constant_override("separation", 0)
	dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(dots)
	for recipe: Dictionary in family:
		var weapon := Arsenal.weapon(_output_of(recipe))
		var chosen: bool = recipe.id == shown.id
		var dot := Button.new()
		dot.focus_mode = Control.FOCUS_NONE
		dot.custom_minimum_size = Vector2(16, 16)
		dot.tooltip_text = str(weapon.name)
		for look: String in ["normal", "hover", "pressed"]:
			dot.add_theme_stylebox_override(look, StyleBoxEmpty.new())
		dot.draw.connect(func() -> void:
			var middle := dot.size * 0.5
			dot.draw_circle(middle, 4.5, weapon.color, true, -1.0, true)
			if chosen or dot.is_hovered():
				dot.draw_arc(middle, 6.5, 0, TAU, 32, Color(Color.WHITE, 1.0 if chosen else 0.5), 1.0, true))
		dot.pressed.connect(func() -> void:
			_colours[stem] = str(recipe.id)
			if not card.is_inside_tree() or card.is_queued_for_deletion():
				return
			var made: Control = remake.call()
			card.add_sibling(made)
			card.get_parent().remove_child(card)
			card.queue_free(), CONNECT_DEFERRED)
		dots.add_child(dot)


## The picture of an item without the empty border around it, as large as fits. Long thin things lie across.
func _picture(def: ItemDef, side: float, strength := 1.0) -> Control:
	var view := Control.new()
	view.custom_minimum_size = Vector2(side, side)
	view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.modulate.a = strength
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if IconRegistry == null or def == null:
		return view
	var texture: Texture2D = IconRegistry.texture_for_item(def)
	view.draw.connect(_draw_picture.bind(view, texture))
	if not _cuts.has(texture.get_rid().get_id()):
		_waiting.append([view, texture])
		set_process(true)
	return view


func _draw_picture(view: Control, texture: Texture2D) -> void:
	var cut: Rect2 = _cuts.get(texture.get_rid().get_id(), Rect2())
	if not cut.has_area():
		return
	var full := texture.get_size()
	var across := full.y >= full.x * 3.0
	var side := view.size.x
	var factor := side * sqrt(2.0) / (cut.size.x + cut.size.y) if across else minf(side / cut.size.x, side / cut.size.y)
	view.draw_set_transform(view.size * 0.5, PI * 0.25 if across else 0.0)
	view.draw_texture_rect_region(texture, Rect2(cut.size * factor * -0.5, cut.size * factor), cut)


## Measuring a picture reads it back from the graphics card, so only a few are done in each frame.
func _process(_delta: float) -> void:
	var until := Time.get_ticks_usec() + 4000
	while not _waiting.is_empty() and Time.get_ticks_usec() < until:
		var entry: Array = _waiting.pop_front()
		_cuts[entry[1].get_rid().get_id()] = ItemIconRenderer.content_rect(entry[1])
		if is_instance_valid(entry[0]):
			entry[0].queue_redraw()
	if _waiting.is_empty():
		set_process(false)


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
