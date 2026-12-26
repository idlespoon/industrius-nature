extends CanvasLayer

## Class, talents and gear. Opens with N, and by itself for a new character.

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const Arsenal = preload("res://game/combat/arsenal.gd")
const Abilities = preload("res://game/combat/abilities.gd")
const Talents = preload("res://game/combat/talents.gd")
const Quality = preload("res://game/combat/quality.gd")
const Glyphs = preload("res://scenes/combat/power_glyphs.gd")
const TalentIcons = preload("res://scenes/combat/talent_icons.gd")
const CharacterPreview = preload("res://scenes/player/character_preview.gd")
const GearVisual = preload("res://scenes/player/gear_visual.gd")
const ClassHomes = preload("res://game/class_homes.gd")
const PAGES := {"class": "Class", "talents": "Talents", "armor": "Gear"}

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
	return [str(player.class_id), kit.worn.hash(), kit.granted.size(), player.inventory.to_dict().hash(), player.skill_ranks.hash(), kit.power_ranks.hash(), kit.mastery.hash(), kit.free_talent_points()]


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
	var at := int(_scrolls.get(key, 0))
	scroll.get_v_scroll_bar().value_changed.connect(func(value: float) -> void: _scrolls[key] = int(value))
	_restore.call_deferred(scroll, at)
	return column


func _restore(scroll: ScrollContainer, at: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(scroll):
		scroll.scroll_vertical = at


## A figure in full armor that can be turned with the mouse.
func _figure(parent: Node, look: String, wide: float) -> void:
	var figure := CharacterPreview.new()
	parent.add_child(figure)
	figure.custom_minimum_size = Vector2(wide, 330)
	figure.size_flags_vertical = Control.SIZE_EXPAND_FILL
	figure.show_appearance(str(player.model_id), str(player.skin_id), str(player.hair_id))
	GearVisual.apply(figure._host, look)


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
	var def := Abilities.class_def(_pick)
	var active: bool = _pick == str(player.class_id)
	_text(info, str(def.title), 22, def.color)
	_text(info, str(def.summary), 13)
	_text(info, _strengths(def.mods), 12, UiTheme.CYAN)
	var home := ClassHomes.home(_pick)
	if not home.is_empty():
		_text(info, "Home world: %s" % home.world, 14, UiTheme.ACCENT)
		_text(info, str(home.line) + ("" if not kit.granted.is_empty() else " Your story starts here."), 12, UiTheme.MUTED)
	var mastery := int(kit.mastery.get(_pick, 0))
	var rank := Talents.mastery_rank(mastery)
	var progress := "Mastery %d" % rank
	if rank < Talents.MASTERY_MAX:
		progress += "   %d / %d experience to the next rank" % [mastery - Talents.mastery_xp(rank), Talents.mastery_xp(rank + 1) - Talents.mastery_xp(rank)]
	if active and kit.free_power_points() > 0:
		progress += "   %d power points to spend" % kit.free_power_points()
	_text(info, progress, 12, UiTheme.ACCENT)
	for i in Abilities.KEYS.size():
		_power_row(info, def, i, active, rank)
	var goods := PackedStringArray()
	for item_id: String in def.loadout:
		var item: ItemDef = Items.catalog().get_def(item_id)
		goods.append(item.display_name + (" x%d" % def.loadout[item_id] if def.loadout[item_id] > 1 else ""))
	goods.append("%s armor" % Arsenal.SETS[def.armor].name)
	if not _pick in kit.granted:
		_text(info, "You start with: " + ", ".join(goods), 12, UiTheme.ACCENT)
	var current: bool = active and _pick in kit.granted
	var choose := _button("This is your class" if current else "Play as %s" % def.title)
	choose.custom_minimum_size = Vector2(230, 38)
	choose.size_flags_horizontal = Control.SIZE_SHRINK_END
	if not current:
		UiTheme.apply_primary(choose)
	choose.disabled = current
	choose.pressed.connect(func() -> void:
		player.request_select_class.rpc_id(1, _pick)
		close_panel())
	middle.add_child(choose)
	_figure(_body, ",".join([def.armor, def.armor, def.armor, def.armor]), 210)


func _power_row(info: Node, def: Dictionary, i: int, active: bool, mastery: int) -> void:
	var kit: Node = player._kit
	var trained := int(kit.power_ranks.get("%s/%s" % [_pick, Abilities.power_of(_pick, i).id], 0))
	var power := Abilities.ranked(Abilities.power_of(_pick, i), trained)
	var open_now := i < 3 or mastery >= Talents.ULTIMATE_AT
	var color: Color = def.color if open_now else UiTheme.MUTED
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	info.add_child(row)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(48, 48)
	icon.draw.connect(func() -> void:
		icon.draw_circle(Vector2(24, 24), 23, Color(0.03, 0.045, 0.06, 0.9))
		icon.draw_arc(Vector2(24, 24), 23, 0, TAU, 48, color, 3.0 if i == 3 else 2.0, true)
		Glyphs.paint(icon, str(power.id), Vector2(24, 24), 13.0, color))
	row.add_child(icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 1)
	row.add_child(words)
	var title := "{power_%d}   %s" % [i + 1, power.name]
	if i == 3:
		title += "   Ultimate" + ("" if open_now else ", unlocks at mastery %d" % Talents.ULTIMATE_AT)
	if trained > 0:
		title += "   Rank %d" % trained
	_text(words, title, 14, UiTheme.TEXT if open_now else UiTheme.MUTED)
	_text(words, "%s  Costs %d flux, ready again in %d s." % [power.text, power.cost, roundi(power.cool)], 12, UiTheme.MUTED)
	if active and open_now and trained < Talents.POWER_RANK_MAX:
		var train := _button("Improve")
		train.tooltip_text = "12% stronger and 5% quicker to recharge"
		train.disabled = kit.free_power_points() <= 0
		train.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		train.pressed.connect(func() -> void: kit.request_train_power.rpc_id(1, i))
		row.add_child(train)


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
	icon.texture = TalentIcons.picture(_talent)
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
	var most := 0
	var best := ""
	for slot: String in kit.worn:
		var kind := str(Arsenal.armor_info(str(kit.worn[slot].get("def_id", ""))).get("set", ""))
		var same := (kit.worn as Dictionary).values().filter(func(w: Dictionary) -> bool: return str(Arsenal.armor_info(str(w.get("def_id", ""))).get("set", "")) == kind).size()
		if same > most and not kind.is_empty():
			most = same
			best = kind
	if most > 0:
		_text(left, "%s%s set %d of 4: +25%% shield" % ["✓ " if most >= 4 else "", Arsenal.SETS[best].name, most], 12, UiTheme.OK if most >= 4 else UiTheme.MUTED)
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
	icon.texture = IconRegistry.texture_for_item(Items.catalog().get_def(item.def_id))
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
