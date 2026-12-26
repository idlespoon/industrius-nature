extends CanvasLayer

## Class, talents and gear. Opens with N, and by itself for a new character.

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const Arsenal = preload("res://game/combat/arsenal.gd")
const Abilities = preload("res://game/combat/abilities.gd")
const Talents = preload("res://game/combat/talents.gd")
const Quality = preload("res://game/combat/quality.gd")
const Forms = preload("res://game/combat/forms.gd")
const Relics = preload("res://game/combat/relics.gd")
const Rigs = preload("res://game/combat/rigs.gd")
const Modules = preload("res://game/combat/modules.gd")
const Companions = preload("res://game/combat/companions.gd")
const Glyphs = preload("res://scenes/combat/power_glyphs.gd")
const TalentIcons = preload("res://scenes/combat/talent_icons.gd")
const CharacterPreview = preload("res://scenes/player/character_preview.gd")
const GearVisual = preload("res://scenes/player/gear_visual.gd")
const JournalPages = preload("res://scenes/quests/journal_pages.gd")
const ItemIconRenderer = preload("res://scenes/ui/item_icon_renderer.gd")
const ClassHomes = preload("res://game/class_homes.gd")
const PAGES := {"class": "Class", "talents": "Talents", "armor": "Gear", "suit": "Suit", "companions": "Companions"}

var player: CharacterBody3D
var _page := "class"
var _pick := "survivor"
var _gear := ""
var _talent := "t_steady"
var _tabs := {}
var _body: HBoxContainer
var _title: Label
var _sig := []
var _scrolls := {}


## The item whose first "Take apart" click is waiting for the second one.
var _sure := ""


func _ready() -> void:
	layer = 28
	visible = false
	player = get_parent() as CharacterBody3D
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.make_theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.025, 0.035, 0.72)
	root.add_child(dim)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(middle)
	var window := PanelContainer.new()
	window.custom_minimum_size = Vector2(920, 506)
	window.add_theme_stylebox_override("panel", UiTheme.panel_style())
	middle.add_child(window)
	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 8)
	window.add_child(shell)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	shell.add_child(header)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_title(_title, 19, UiTheme.TEXT)
	header.add_child(_title)
	for page: String in PAGES:
		var tab := _button(PAGES[page])
		tab.pressed.connect(func() -> void: open(page))
		header.add_child(tab)
		_tabs[page] = tab
	var close := _button("Close")
	close.pressed.connect(close_panel)
	header.add_child(close)
	_body = HBoxContainer.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 16)
	shell.add_child(_body)


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	UiTheme.apply_button(button)
	return button


func toggle(page: String) -> void:
	if visible:
		close_panel()
	else:
		open(page)


func open(page: String) -> void:
	if not visible:
		_pick = str(player.class_id)
	_page = page
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build()


func close_panel() -> void:
	visible = false
	# A figure in a closed window would go on being drawn.
	for child in _body.get_children():
		child.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close_panel()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not visible:
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# A rebuild between press and release would swallow the click.
	if _signature() != _sig and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_build()


func _signature() -> Array:
	var kit: Node = player._kit
	return [str(player.class_id), kit.worn.hash(), kit.granted.size(), player.inventory.to_dict().hash(), player.skill_ranks.hash(), kit.power_ranks.hash(), kit.power_forms.hash(), kit.rigs.hash(), kit.rig_on.hash(), kit.deeds.hash() if _page == "suit" else 0, kit.companions.hash(), kit.companion_out, kit.modules.hash(), kit.modules_on.hash(), kit.mastery.hash(), kit.free_talent_points()]


func _build() -> void:
	_sig = _signature()
	for child in _body.get_children():
		child.queue_free()
	for page: String in _tabs:
		_tabs[page].add_theme_stylebox_override("normal", UiTheme.primary_style() if page == _page else UiTheme.button_style())
	match _page:
		"class":
			_title.text = "Choose your class" if player._kit.granted.is_empty() else "Class"
			_build_class()
		"talents":
			_title.text = "Talents"
			_build_talents()
		"companions":
			_title.text = "Companions"
			_build_companions()
		"suit":
			_title.text = "Suit"
			_build_suit()
		_:
			_title.text = "Gear"
			_build_gear()


func _text(parent: Node, text: String, size: int, color: Color = UiTheme.TEXT) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_label(label, size, color)
	parent.add_child(label)
	return label


## A column that scrolls and keeps its place when the page is rebuilt.
func _column(key: String, width: float = 0.0, parent: Node = null) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	if width > 0.0:
		scroll.custom_minimum_size.x = width
	else:
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	(parent if parent != null else _body).add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 6)
	scroll.add_child(column)
	JournalPages.fade_edge(scroll)
	var at := int(_scrolls.get(key, 0))
	scroll.get_v_scroll_bar().value_changed.connect(func(value: float) -> void: _scrolls[key] = int(value))
	_restore.call_deferred(scroll, at)
	return column


func _restore(scroll: ScrollContainer, at: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(scroll):
		scroll.scroll_vertical = at


## How far the player has turned the figure.
var _turned := PI


## A figure in full armor that can be turned with the mouse.
func _figure(parent: Node, look: String, wide: float) -> void:
	var figure := CharacterPreview.new()
	parent.add_child(figure)
	figure.custom_minimum_size = Vector2(wide, 330)
	figure.size_flags_vertical = Control.SIZE_EXPAND_FILL
	figure.show_appearance(str(player.model_id), str(player.skin_id), str(player.hair_id))
	GearVisual.apply(figure._host, look)
	figure._host.rotation.y = _turned
	figure.tree_exiting.connect(func() -> void: _turned = figure._host.rotation.y)


# --- Class ---------------------------------------------------------------------------------------

func _build_class() -> void:
	var kit: Node = player._kit
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = 190
	list.add_theme_constant_override("separation", 4)
	_body.add_child(list)
	for id: String in Abilities.CLASSES:
		var entry: Dictionary = Abilities.CLASSES[id]
		var rank := Talents.mastery_rank(int(kit.mastery.get(id, 0)))
		var row := _button(str(entry.title) + ("   %d" % rank if rank > 0 else ""))
		UiTheme.apply_plain(row, id == _pick)
		row.custom_minimum_size.y = 40
		row.add_theme_color_override("font_color", entry.color)
		for look: String in ["normal", "hover"]:
			var plate: StyleBoxFlat = row.get_theme_stylebox(look).duplicate()
			plate.content_margin_left = 44
			row.add_theme_stylebox_override(look, plate)
		var sign := Control.new()
		sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sign.draw.connect(func() -> void: Glyphs.paint(sign, str(Abilities.power_of(id, 3).id), Vector2(23, 20), 8.0, entry.color))
		row.add_child(sign)
		row.pressed.connect(func() -> void:
			_pick = id
			_build())
		list.add_child(row)
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_child(middle)
	var info := _column("class", 0.0, middle)
	info.add_theme_constant_override("separation", 12)
	var def := Abilities.class_def(_pick)
	var active: bool = _pick == str(player.class_id)
	var current: bool = active and _pick in kit.granted
	var intro := _block(info)
	var head := HBoxContainer.new()
	intro.add_child(head)
	_text(head, str(def.title), 22, def.color)
	if current:
		_word(head, "Your class", 12, UiTheme.OK).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_text(intro, str(def.summary), 13)
	_text(intro, _strengths(def.mods), 12, UiTheme.CYAN)
	var home := ClassHomes.home(_pick)
	if not home.is_empty():
		var place := _block(info)
		_text(place, "Home world: %s" % home.world, 14, UiTheme.ACCENT)
		_text(place, str(home.line) + ("" if not kit.granted.is_empty() else " Your story starts here."), 12, UiTheme.MUTED)
	var rank := Talents.mastery_rank(int(kit.mastery.get(_pick, 0)))
	_mastery(info, rank, kit.free_power_points() if active else 0)
	for i in Abilities.KEYS.size():
		_power_row(info, def, i, active, rank)
	if not _pick in kit.granted:
		var goods := PackedStringArray()
		for item_id: String in def.loadout:
			var item: ItemDef = Items.catalog().get_def(item_id)
			goods.append(item.display_name + (" x%d" % def.loadout[item_id] if def.loadout[item_id] > 1 else ""))
		goods.append("%s armor" % Arsenal.SETS[def.armor].name)
		_text(info, "You start with: " + ", ".join(goods), 12, UiTheme.ACCENT)
	if not current:
		var choose := _button("Play as %s" % def.title)
		choose.custom_minimum_size = Vector2(230, 38)
		choose.size_flags_horizontal = Control.SIZE_SHRINK_END
		UiTheme.apply_primary(choose)
		choose.pressed.connect(func() -> void:
			player.request_select_class.rpc_id(1, _pick)
			close_panel())
		middle.add_child(choose)
	var right := VBoxContainer.new()
	_body.add_child(right)
	_figure(right, ",".join([def.armor, def.armor, def.armor, def.armor]), 210)
	# The same for every class, so it stays out of the text.
	var mixes := _button("Combining effects")
	mixes.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	mixes.add_theme_font_size_override("font_size", 12)
	mixes.add_theme_color_override("font_color", UiTheme.MUTED)
	mixes.tooltip_text = "From weapons and powers of anyone in the fight\n%s\nClick to read it in the codex of your journal" % "\n".join(JournalPages.reaction_lines())
	mixes.pressed.connect(func() -> void:
		# Without a class this window is the first thing to deal with.
		if kit.granted.is_empty():
			return
		close_panel()
		JournalPages.page = "Codex"
		player._open_systems("quests"))
	right.add_child(mixes)


## Lines that belong together.
func _block(parent: Node) -> VBoxContainer:
	var block := VBoxContainer.new()
	block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	block.add_theme_constant_override("separation", 3)
	parent.add_child(block)
	return block


## A label that is only as wide as its text.
func _word(parent: Node, text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	UiTheme.apply_label(label, size, color)
	parent.add_child(label)
	return label


func _mastery(info: Node, rank: int, free: int) -> void:
	var gained := int(player._kit.mastery.get(_pick, 0)) - Talents.mastery_xp(rank)
	var step := Talents.mastery_xp(rank + 1) - Talents.mastery_xp(rank)
	var top := rank >= Talents.MASTERY_MAX
	var block := _block(info)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	block.add_child(line)
	_word(line, "Mastery %d" % rank, 12, UiTheme.TEXT)
	_text(line, "" if free <= 0 else "%d power point%s to spend" % [free, "" if free == 1 else "s"], 12, UiTheme.ACCENT)
	_word(line, "Highest rank" if top else "%d / %d" % [gained, step], 12, UiTheme.MUTED)
	var bar := ProgressBar.new()
	bar.custom_minimum_size.y = 5
	# The bar would keep room for a line of text.
	bar.add_theme_font_size_override("font_size", 1)
	bar.max_value = step
	bar.value = step if top else gained
	UiTheme.apply_bar(bar, UiTheme.ACCENT)
	block.add_child(bar)


## What a power costs or how long it takes, on a small plate.
func _tag(parent: Node, text: String, wide: float) -> void:
	var tag := _word(parent, text, 11, UiTheme.TEXT)
	tag.custom_minimum_size.x = wide
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(UiTheme.CYAN, 0.1)
	plate.set_corner_radius_all(3)
	plate.content_margin_left = 5
	plate.content_margin_right = 5
	tag.add_theme_stylebox_override("normal", plate)


func _power_row(info: Node, def: Dictionary, i: int, active: bool, mastery: int) -> void:
	var kit: Node = player._kit
	var trained := int(kit.power_ranks.get("%s/%s" % [_pick, Abilities.power_of(_pick, i).id], 0))
	var chosen_form := int(kit.power_forms.get("%s/%s" % [_pick, Abilities.power_of(_pick, i).id], 0)) if trained >= Forms.RANK else 0
	var power := Forms.apply(Abilities.ranked(Abilities.power_of(_pick, i), trained), chosen_form)
	var open_now := i < 3 or mastery >= Talents.ULTIMATE_AT
	var color: Color = def.color if open_now else UiTheme.MUTED
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	info.add_child(row)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(44, 44)
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	icon.draw.connect(func() -> void:
		icon.draw_circle(Vector2(22, 22), 21, Color(0.03, 0.045, 0.06, 0.9))
		icon.draw_arc(Vector2(22, 22), 21, 0, TAU, 48, color, 3.0 if i == 3 else 2.0, true)
		Glyphs.paint(icon, str(power.id), Vector2(22, 22), 12.0, color))
	row.add_child(icon)
	var block := _block(row)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	block.add_child(head)
	UiTheme.key_cap(head, "{power_%d}" % (i + 1)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_word(head, str(power.name), 14, UiTheme.TEXT if open_now else UiTheme.MUTED)
	if i == 3:
		_word(head, "Ultimate" if open_now else "Ultimate, unlocks at mastery %d" % Talents.ULTIMATE_AT, 11, UiTheme.MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if trained > 0:
		_word(head, "Rank %d" % trained, 11, color).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	_tag(head, "%d flux" % power.cost, 48)
	_tag(head, "%d s" % roundi(power.cool), 34)
	var lower := HBoxContainer.new()
	lower.add_theme_constant_override("separation", 10)
	block.add_child(lower)
	var words := _block(lower)
	_text(words, str(power.text), 12, UiTheme.MUTED)
	var forms := Forms.of(str(power.id))
	if active and not forms.is_empty():
		_form_row(words if trained < Forms.RANK else block, i, forms, trained, def.color)
	if active and open_now and trained < Talents.POWER_RANK_MAX:
		var side := VBoxContainer.new()
		side.add_theme_constant_override("separation", 1)
		lower.add_child(side)
		var train := _button("Improve")
		train.tooltip_text = "12% stronger and 5% quicker to recharge"
		train.disabled = kit.free_power_points() <= 0
		train.custom_minimum_size.x = 90
		train.pressed.connect(func() -> void: kit.request_train_power.rpc_id(1, i))
		side.add_child(train)
		if train.disabled:
			# Every rank of mastery gives one point.
			var why := "Needs mastery %d" % (mastery + 1) if mastery < Talents.MASTERY_MAX else "No points left"
			_word(side, why, 10, UiTheme.MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## The two forms of a power, side by side.
func _form_row(words: Node, index: int, forms: Array, trained: int, color: Color) -> void:
	if trained < Forms.RANK:
		_text(words, "Improve %s to choose %s or %s" % ["twice" if trained == 0 else "once more", forms[0].name, forms[1].name], 11, Color(UiTheme.MUTED, 0.75))
		return
	var kit: Node = player._kit
	var chosen := int(kit.power_forms.get("%s/%s" % [_pick, Abilities.power_of(_pick, index).id], 0))
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 6)
	words.add_child(pair)
	for choice in [1, 2]:
		var form: Dictionary = forms[choice - 1]
		var pick := _button("%s\n%s" % [form.name, form.text])
		pick.name = "Form%d_%d" % [index, choice]
		pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.custom_minimum_size.y = 44
		pick.add_theme_font_size_override("font_size", 11)
		if choice == chosen:
			pick.add_theme_stylebox_override("normal", UiTheme.slot_style(true))
			pick.add_theme_color_override("font_color", color)
		pick.pressed.connect(func() -> void: kit.request_power_form.rpc_id(1, index, choice))
		pair.add_child(pick)


func _strengths(mods: Dictionary) -> String:
	const WORDS := {"health": "%+d health", "shield": "%+d shield", "flux": "%+d flux", "melee": "%+d%% blade damage", "gun": "%+d%% gun damage",
		"speed": "%+d%% speed", "crit": "%+d%% critical damage", "blast": "%+d%% blast size and damage", "heal": "%+d%% healing", "power": "%+d%% power damage"}
	var out := PackedStringArray()
	for key: String in mods:
		var value := float(mods[key])
		out.append(str(WORDS[key]) % roundi(value if key in ["health", "shield", "flux"] else value * 100.0))
	return ", ".join(out) if not out.is_empty() else "No weaknesses and no bonuses"


# --- Talents -------------------------------------------------------------------------------------

func _build_talents() -> void:
	var kit: Node = player._kit
	var ranks: Dictionary = player.skill_ranks
	var free: int = kit.free_talent_points()
	var trees := HBoxContainer.new()
	trees.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trees.add_theme_constant_override("separation", 8)
	_body.add_child(trees)
	for tree_id: String in Talents.TREES:
		var tree: Dictionary = Talents.TREES[tree_id]
		var points := Talents.points_in(ranks, tree_id)
		var plate := PanelContainer.new()
		var style := UiTheme.glass_panel_style(0.4)
		style.border_color = Color(tree.color, 0.35)
		plate.add_theme_stylebox_override("panel", style)
		plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		trees.add_child(plate)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 5)
		plate.add_child(column)
		var head := _text(column, str(tree.name), 16, tree.color)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var spent := _text(column, "%d point%s" % [points, "" if points == 1 else "s"], 11, UiTheme.MUTED)
		spent.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var step := -1
		var row: HBoxContainer
		for id: String in tree.talents:
			var talent: Dictionary = tree.talents[id]
			if int(talent.need) != step:
				step = int(talent.need)
				if step > 0:
					var open := points >= step
					var gate := _text(column, "%d points" % step, 10, tree.color if open else UiTheme.MUTED)
					gate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					var line := ColorRect.new()
					line.color = Color(tree.color, 0.8 if open else 0.18)
					line.custom_minimum_size = Vector2(0, 1)
					column.add_child(line)
				row = HBoxContainer.new()
				row.alignment = BoxContainer.ALIGNMENT_CENTER
				row.add_theme_constant_override("separation", 8)
				column.add_child(row)
			row.add_child(_talent_tile(id, talent, tree.color, int(ranks.get(id, 0)), points >= int(talent.need)))
	_talent_details(kit, ranks, free)


func _talent_tile(id: String, talent: Dictionary, color: Color, have: int, open: bool) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var tile := _button("")
	tile.name = "Talent_" + id
	tile.custom_minimum_size = Vector2(44, 44)
	tile.tooltip_text = str(talent.name)
	var plate := UiTheme.slot_style(id == _talent)
	plate.border_color = Color.WHITE if id == _talent else Color(color, 1.0 if have > 0 else 0.4)
	plate.bg_color = Color(color.darkened(0.72), 0.95) if have > 0 else Color(0.03, 0.06, 0.085, 0.95)
	tile.add_theme_stylebox_override("normal", plate)
	var icon := TextureRect.new()
	icon.texture = TalentIcons.picture(id)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.modulate = color.lightened(0.25) if have > 0 else (UiTheme.TEXT if open else Color(UiTheme.MUTED, 0.4))
	tile.add_child(icon)
	tile.pressed.connect(func() -> void:
		_talent = id
		_build())
	box.add_child(tile)
	# One dot for every rank.
	var dots := Control.new()
	dots.custom_minimum_size = Vector2(44, 6)
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dots.draw.connect(func() -> void:
		var most := int(talent.max)
		for i in most:
			dots.draw_rect(Rect2(22 - most * 4 + i * 8 + 1, 1, 6, 3), color if i < have else Color(color, 0.22)))
	box.add_child(dots)
	return box


func _talent_details(kit: Node, ranks: Dictionary, free: int) -> void:
	var talent := Talents.find(_talent)
	var tree: Dictionary = Talents.TREES[talent.tree]
	var have := int(ranks.get(_talent, 0))
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 206
	side.add_theme_constant_override("separation", 6)
	_body.add_child(side)
	_text(side, "%d point%s to spend" % [free, "" if free == 1 else "s"], 15, UiTheme.ACCENT if free > 0 else UiTheme.MUTED)
	_text(side, "You get one with every level.", 11, UiTheme.MUTED)
	side.add_child(HSeparator.new())
	var icon := TextureRect.new()
	icon.texture = TalentIcons.picture(_talent, 52)
	icon.modulate = tree.color
	icon.custom_minimum_size = Vector2(52, 52)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	side.add_child(icon)
	_text(side, str(talent.name), 18, tree.color)
	_text(side, "Rank %d of %d" % [have, talent.max], 12, UiTheme.TEXT)
	_text(side, str(talent.text) + (" for each rank." if int(talent.max) > 1 else "."), 14, UiTheme.TEXT)
	var reason := Talents.block_reason(ranks, _talent, free)
	var learn := _button("Fully learned" if have >= int(talent.max) else "Learn")
	learn.custom_minimum_size.y = 36
	learn.disabled = not reason.is_empty()
	if not learn.disabled:
		UiTheme.apply_primary(learn)
	var wanted := _talent
	learn.pressed.connect(func() -> void: kit.request_talent.rpc_id(1, wanted))
	side.add_child(learn)
	if not reason.is_empty() and have < int(talent.max):
		_text(side, reason, 12, UiTheme.ACCENT)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(gap)
	var reset := _button("Reset talents")
	reset.tooltip_text = "Gives back every point. It costs nothing."
	reset.disabled = Talents.spent(ranks) == 0
	reset.pressed.connect(func() -> void: kit.request_reset_talents.rpc_id(1))
	side.add_child(reset)


# --- Gear ----------------------------------------------------------------------------------------

func _build_companions() -> void:
	var kit: Node = player._kit
	var page := _column("companions")
	_text(page, "Weaken a small creature or drone, then aim a Bond Snare at it. Make snares at a workbench or find them on beasts and machines. One companion walks with you at a time.", 12, UiTheme.MUTED)
	for i: int in kit.companions.size():
		var one: Dictionary = kit.companions[i]
		var out: bool = kit.companion_out == i
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		page.add_child(row)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_theme_constant_override("separation", 1)
		row.add_child(words)
		_text(words, "%s   Level %d" % [one.name, one.level], 14, UiTheme.ACCENT if out else UiTheme.TEXT)
		var grown: bool = int(one.level) >= mini(Companions.TOP_LEVEL, int(player.level))
		_text(words, "%s.  Health %d, damage %d.  %s" % [Companions.Bestiary.kind(one.kind).name, roundi(Companions.max_health(one)), roundi(Companions.damage(one)), "Level up yourself so that it can grow" if grown else "%d of %d wins to level %d" % [one.xp, Companions.need(int(one.level)), int(one.level) + 1]], 12, UiTheme.MUTED)
		var entry := LineEdit.new()
		entry.name = "Name_%d" % i
		entry.placeholder_text = "New name"
		entry.max_length = Companions.NAME_LENGTH
		entry.custom_minimum_size.x = 150
		entry.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UiTheme.apply_line_edit(entry)
		entry.text_submitted.connect(func(text: String) -> void: kit.request_companion_name.rpc_id(1, i, text))
		row.add_child(entry)
		var call := _button("Send away" if out else "Call")
		call.name = "Call_%d" % i
		call.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		call.pressed.connect(func() -> void: kit.request_companion.rpc_id(1, -1 if out else i))
		row.add_child(call)
		var free := _button("Release")
		free.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		free.pressed.connect(func() -> void:
			# The second press does it.
			if free.text == "Release":
				free.text = "Sure?"
			else:
				kit.request_companion_release.rpc_id(1, i))
		row.add_child(free)
	_text(page, "Can be caught", 15, UiTheme.CYAN)
	for id: String in Companions.SPECIES:
		_text(page, "%s, from level %d.  %s" % [Companions.Bestiary.kind(id).name, Companions.SPECIES[id].need, Companions.SPECIES[id].text], 12, UiTheme.MUTED)


## Movement gear: what is worn, what can be worn and how to earn the rest.
func _build_suit() -> void:
	var kit: Node = player._kit
	var page := _column("suit")
	_text(page, "Movement gear works for every class. Wear one piece on your legs and one in your thrusters.", 12, UiTheme.MUTED)
	for slot: String in Rigs.SLOTS:
		_text(page, Rigs.SLOTS[slot], 15, UiTheme.CYAN)
		for id: String in Rigs.RIGS:
			var rig: Dictionary = Rigs.RIGS[id]
			if rig.slot != slot:
				continue
			var have: bool = id in kit.rigs
			var on: bool = str(kit.rig_on.get(slot, "")) == id
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			page.add_child(row)
			var words := VBoxContainer.new()
			words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			words.add_theme_constant_override("separation", 1)
			row.add_child(words)
			_text(words, rig.name, 14, UiTheme.ACCENT if on else (UiTheme.TEXT if have else UiTheme.MUTED))
			_text(words, rig.text, 12, UiTheme.MUTED)
			if not have:
				_text(words, "%s   %d / %d" % [rig.how, mini(Rigs.done(kit.deeds, id), int(rig.need)), rig.need], 12, UiTheme.CYAN)
				continue
			var wear := _button("Take off" if on else "Wear")
			wear.name = "Rig_" + id
			wear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			wear.pressed.connect(func() -> void: kit.request_rig.rpc_id(1, slot, "" if on else id))
			row.add_child(wear)
	_build_modules(_column("modules", 400.0))


func _build_modules(page: VBoxContainer) -> void:
	var kit: Node = player._kit
	var room := Modules.room(int(player.level))
	_text(page, "Suit modules   %d of %d fitted" % [kit.modules_on.size(), room], 15, UiTheme.CYAN)
	_text(page, "Hot, frozen and poisonous places wear you down without them.%s" % ("" if room > 2 else " Level %d makes room for a third." % Modules.THIRD_AT), 12, UiTheme.MUTED)
	for id: String in Modules.MODULES:
		var module: Dictionary = Modules.MODULES[id]
		var rank := int(kit.modules.get(id, 0))
		var on: bool = id in kit.modules_on
		_text(page, "%s%s" % [module.name, "   rank %d of %d" % [rank, Modules.TOP] if rank > 0 else ""], 14, UiTheme.ACCENT if on else (UiTheme.TEXT if rank > 0 else UiTheme.MUTED))
		var shown := maxi(1, rank)
		_text(page, "%s Keeps out %d%%. Also gives %s." % [module.text, roundi(Modules.GUARD[shown] * 100), Modules.gain(id, shown)], 12, UiTheme.MUTED)
		var cost := Modules.cost(id, rank)
		if not cost.is_empty():
			var parts := PackedStringArray()
			for need: String in cost:
				parts.append("%s %d/%d" % [Items.catalog().get_def(need).display_name, player.inventory.count_def(need), cost[need]])
			_text(page, ("Next rank: " if rank > 0 else "Build: ") + ", ".join(parts), 12, UiTheme.CYAN)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		page.add_child(row)
		if not cost.is_empty():
			var build := _button("Improve" if rank > 0 else "Build")
			build.name = "Module_" + id
			build.disabled = cost.keys().any(func(need: String) -> bool: return player.inventory.count_def(need) < int(cost[need]))
			build.pressed.connect(func() -> void: kit.request_module.rpc_id(1, id))
			row.add_child(build)
		if rank > 0:
			var fit := _button("Take out" if on else "Fit")
			fit.pressed.connect(func() -> void: kit.request_module_fit.rpc_id(1, id, not on))
			row.add_child(fit)


func _build_gear() -> void:
	var kit: Node = player._kit
	_figure(_body, str(player.gear_look), 170)
	var left := _column("worn", 236)
	_text(left, "Wearing", 15, UiTheme.CYAN)
	for slot: String in Arsenal.SLOTS:
		var item: ItemInstance = ItemInstance.from_dict(kit.worn[slot]) if kit.worn.has(slot) else null
		_gear_row(left, item, Arsenal.SLOT_LABELS[slot], "Take off" if item else "", func() -> void: kit.request_unwear.rpc_id(1, slot))
	var totals := Arsenal.armor_totals(kit.worn)
	var sums := GridContainer.new()
	sums.columns = 4
	sums.add_theme_constant_override("h_separation", 14)
	left.add_child(sums)
	for sum: Array in [["Armor", "%d%%" % roundi(totals.resist * 100.0)], ["Shield", str(roundi(totals.shield))], ["Flux", "%+d" % roundi(totals.flux)], ["Speed", "%+d%%" % roundi(totals.speed * 100.0)]]:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", -2)
		sums.add_child(cell)
		_text(cell, sum[1], 15, UiTheme.TEXT)
		_text(cell, sum[0], 11, UiTheme.MUTED).autowrap_mode = TextServer.AUTOWRAP_OFF
	var pieces := Arsenal.set_pieces(kit.worn)
	for id: String in pieces:
		_text(left, "%s set, %d of 4" % [Arsenal.SETS[id].name, pieces[id]], 12, UiTheme.CYAN)
		for need: int in Relics.SETS[id]:
			_text(left, "%d pieces: %s" % [need, Relics.SETS[id][need].text], 11, UiTheme.TEXT if int(pieces[id]) >= need else UiTheme.MUTED)
	_text(left, "Four pieces of one set also add 25% to that set's shield.", 11, UiTheme.MUTED)
	var bag := _column("bag")
	_text(bag, "Weapons and armor in your bag", 15, UiTheme.CYAN)
	var found: Array[ItemInstance] = []
	for uid: String in player.inventory.items:
		var item: ItemInstance = player.inventory.items[uid].item
		if Quality.applies(item.def_id):
			found.append(item)
	found.sort_custom(func(a: ItemInstance, b: ItemInstance) -> bool: return Quality.of(a.traits) * 10 + Quality.tier(a.def_id) > Quality.of(b.traits) * 10 + Quality.tier(b.def_id))
	# Something is always chosen, so that improving a piece is there to be seen.
	if (_gear.is_empty() or kit.find_gear(_gear) == null) and not found.is_empty():
		_gear = found[0].uid
	for item in found:
		var armor := not Arsenal.armor_info(item.def_id).is_empty()
		_gear_row(bag, item, "", "Wear" if armor else "", func() -> void: kit.request_wear.rpc_id(1, item.uid))
	if found.is_empty():
		_text(bag, "Nothing yet. Make some at a workbench or fabricator, or take it from what you defeat.", 12, UiTheme.MUTED)
	_build_upgrade()


func _gear_row(parent: Node, item: ItemInstance, empty: String, action: String, on_action: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var pick := _button("")
	pick.custom_minimum_size = Vector2(46, 46)
	row.add_child(pick)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	if item == null:
		pick.disabled = true
		_text(words, empty, 13, UiTheme.MUTED)
		_text(words, "Empty", 11, UiTheme.MUTED)
		return
	if item.uid == _gear:
		pick.add_theme_stylebox_override("normal", UiTheme.slot_style(true))
	var icon := TextureRect.new()
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = ItemIconRenderer.display_texture(IconRegistry.texture_for_item(Items.catalog().get_def(item.def_id)))
	pick.add_child(icon)
	pick.tooltip_text = "Show upgrades"
	pick.pressed.connect(func() -> void:
		_gear = item.uid
		_sure = ""
		_build())
	_text(words, Quality.title(item), 13, Quality.color(item.traits))
	var facts := Array(Arsenal.describe(item.def_id)).filter(func(line: String) -> bool: return not line.contains("N to wear"))
	_text(words, ", ".join(facts.slice(1, mini(3, facts.size()))), 11, UiTheme.MUTED)
	if not action.is_empty():
		var button := _button(action)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.pressed.connect(on_action)
		row.add_child(button)


func _build_upgrade() -> void:
	var kit: Node = player._kit
	var side := _column("upgrade", 220)
	var item: ItemInstance = kit.find_gear(_gear) if not _gear.is_empty() else null
	if item == null:
		_text(side, "Pick a weapon or a piece of armor to improve it or take it apart.", 12, UiTheme.MUTED)
		return
	_text(side, Quality.title(item), 15, Quality.color(item.traits))
	for line in Arsenal.describe(item.def_id):
		_text(side, line, 11, UiTheme.MUTED)
	for line in Quality.lines(item):
		_text(side, line, 12, Quality.color(item.traits))
	if int(item.traits.get("up", 0)) < Quality.MAX_UPGRADE:
		_text(side, "Upgrade: 5% stronger", 13, UiTheme.CYAN)
		var cost := Quality.upgrade_cost(item)
		var ready := true
		for id: String in cost:
			var have: int = player.inventory.count_def(id)
			ready = ready and have >= int(cost[id])
			_text(side, "%s   %d / %d" % [Items.catalog().get_def(id).display_name, have, cost[id]], 12, UiTheme.TEXT if have >= int(cost[id]) else UiTheme.DANGER)
		_text(side, "%d credits" % Quality.upgrade_credits(item), 12)
		var upgrade := _button("Upgrade")
		upgrade.disabled = not ready
		upgrade.pressed.connect(func() -> void: kit.request_upgrade.rpc_id(1, item.uid))
		side.add_child(upgrade)
	if player.inventory.get_item(item.uid) != null and item.uid != str(player.equipped_uid):
		var parts := PackedStringArray()
		var yields := Quality.salvage_yield(item)
		for id: String in yields:
			parts.append("%d %s" % [yields[id], Items.catalog().get_def(id).display_name])
		var sure := _sure == item.uid
		var salvage := _button("Yes, take it apart" if sure else "Take apart")
		salvage.tooltip_text = "Gives " + ", ".join(parts)
		salvage.pressed.connect(func() -> void:
			if sure:
				kit.request_salvage.rpc_id(1, item.uid)
				_sure = ""
			else:
				_sure = item.uid
				_build())
		side.add_child(salvage)
		_text(side, "Gives " + ", ".join(parts), 11, UiTheme.MUTED)
