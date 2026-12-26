extends Control

## Trade terminal, shipyard and residence tower. It only shows what the server sent and asks for orders.

const Galaxy = preload("res://game/galaxy.gd")
const Market = preload("res://game/market.gd")
const Furnishings = preload("res://game/furnishings.gd")
const Homes = preload("res://net/homes.gd")
const ShipHull = preload("res://scenes/space/ship_hull.gd")
const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const ItemIconRenderer = preload("res://scenes/ui/item_icon_renderer.gd")
const CYAN := Color(0.45, 0.9, 1.0)
const GOLD := Color(1.0, 0.8, 0.4)
const GREEN := Color(0.4, 1.0, 0.7)
const PRICE_WIDE := 50.0
const ORDER_WIDE := 46.0
## Freight is no item of the bag, so it borrows pictures.
const FREIGHT_ICONS := {
	"water_ice": "resources.epoxy_resin", "rations": "items.box_cans", "refined_metal": "materials.superalloy",
	"coolant": "industrial.barrel_blue_closed", "biogel": "industrial.barrel_green_closed", "medicine": "items.medkit",
	"machine_parts": "general.gear_wheels_group", "relics": "materials.statue_head_marble", "ghost_cores": "general.gem_purple",
}

var view: Node3D
var action := ""
var state := {}
var tab := ""
var _title: Label
var _money: Label
var _said: Label
var _tabs: HBoxContainer
var _list: VBoxContainer
var _tab_buttons := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.02, 0.04, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(860, 480)
	var style := UiTheme.panel_style()
	style.bg_color.a = 0.98
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	_title = _text(head, "", 20, UiTheme.TEXT)
	_title.add_theme_font_override("font", UiTheme.title_font())
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_money = _text(head, "", 18, GOLD)
	_tabs = HBoxContainer.new()
	column.add_child(_tabs)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 5)
	scroll.add_child(_list)
	var foot := HBoxContainer.new()
	column.add_child(foot)
	_said = _text(foot, "", 14, GREEN)
	_said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(foot, "Close", close)


func _text(parent: Node, text: String, size_px: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _button(parent: Node, text: String, what: Callable, enabled := true) -> Button:
	var button := Button.new()
	button.text = text
	UiTheme.apply_button(button)
	parent.add_child(button)
	button.disabled = not enabled
	# After the click is dealt with, because most buttons rebuild the list they are in.
	button.pressed.connect(what, CONNECT_DEFERRED)
	return button


func open(what: String, now: Dictionary) -> void:
	state = now
	if action != what or not visible:
		tab = {"market": "goods", "home": "rooms", "teleport": "places"}.get(what, "upgrades")
		view.play("computerNoise_000", -16.0)
	action = what
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()


func order_home(kind: String, value := 0) -> void:
	view.play("computerNoise_003", -18.0)
	Fleet.homes.request_home.rpc_id(1, kind, value)
	if kind in ["enter", "visit"]:
		close()


func close() -> void:
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func order(kind: String, id: String, qty := 1) -> void:
	view.play("computerNoise_003", -18.0)
	Fleet.request_trade.rpc_id(1, kind, id, qty)


func _refresh() -> void:
	var data: Dictionary = state.mine if action == "home" else state if action == "teleport" else Fleet.ship(int(state.slot))
	if data.is_empty() and not action in ["home", "teleport"]:
		close()
		return
	var place := str(Galaxy.SITES[str(state.site)].name) if action != "teleport" else ""
	_title.text = "Teleporter pad" if action == "teleport" else str({"market": "%s trade terminal", "home": "%s residences"}.get(action, "%s shipyard")) % place
	_money.text = "%d credits" % int(state.credits)
	_said.text = str(state.said)
	for child in _tabs.get_children() + _list.get_children():
		child.free()
	var tabs := {"goods": "Trade goods", "supplies": "Supplies", "crew": "Crew"} if action == "market" else {"upgrades": "Upgrades", "hulls": "Hulls", "paint": "Hull finish", "trim": "Interior finish"}
	if action == "home":
		tabs = {"rooms": "Your home", "walls": "Wall finish", "visit": "Visit"} if not data.is_empty() else {"rooms": "Your home", "visit": "Visit"}
	if action == "teleport":
		tabs = {"places": "Destinations"}
	for id: String in tabs:
		var button := _button(_tabs, tabs[id], func() -> void:
			tab = id
			_refresh())
		button.custom_minimum_size = Vector2(120, 26)
		if id == tab:
			button.add_theme_stylebox_override("normal", UiTheme.primary_style())
	call("_show_" + tab, data)


func _row(title: String, note: String, color := Color(0.88, 0.96, 1.0), picture: Texture2D = null) -> HBoxContainer:
	var panel := PanelContainer.new()
	var style := UiTheme.panel_style()
	style.bg_color = UiTheme.WELL
	style.border_color.a = 0.4
	style.set_content_margin_all(7)
	panel.add_theme_stylebox_override("panel", style)
	_list.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	if picture != null:
		var icon := TextureRect.new()
		icon.texture = ItemIconRenderer.display_texture(picture)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(32, 32)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	_text(words, title, 15, color)
	_text(words, note, 12, Color(0.6, 0.74, 0.82)).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return row


## Prices and buttons stand in columns, so that the eye can run down them.
func _price_cell(row: Node, word: String, amount: int, color := GOLD) -> void:
	var cell := VBoxContainer.new()
	cell.custom_minimum_size.x = PRICE_WIDE
	cell.alignment = BoxContainer.ALIGNMENT_CENTER
	cell.add_theme_constant_override("separation", -2)
	row.add_child(cell)
	for part: Array in [[word, 10, UiTheme.MUTED], [str(amount), 15, color]]:
		_text(cell, part[0], part[1], part[2]).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _order_cell(row: Node, text: String, what: Callable, enabled: bool) -> void:
	var button := _button(row, text, what, enabled)
	button.custom_minimum_size = Vector2(ORDER_WIDE, 28)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER


## What can not be sold still takes the room of a price and two buttons, so that the columns stay straight.
func _empty_cells(row: Node) -> void:
	for wide: float in [PRICE_WIDE, ORDER_WIDE, ORDER_WIDE]:
		var cell := Control.new()
		cell.custom_minimum_size.x = wide
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(cell)


func _price_color(price: int) -> Color:
	return GOLD if int(state.credits) >= price else UiTheme.DANGER


## A button that costs credits. The price stands on it, in red when it is too high.
func _pay_button(row: Node, text: String, what: Callable, price: int) -> void:
	var button := _button(row, text, what, int(state.credits) >= price)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_color_override("font_disabled_color", Color(UiTheme.DANGER, 0.85))


func _show_goods(data: Dictionary) -> void:
	var cargo: Dictionary = data.get("cargo", {})
	var room: int = Fleet.freight_room(data)
	_text(_list, "Freight bay: %d of %d. Buy low, fly it to a world that wants it, sell high." % [Market.freight_used(cargo), room], 13, Color(0.75, 0.86, 0.92))
	for id: String in Market.GOODS:
		var good: Dictionary = Market.GOODS[id]
		var buy := Market.price(str(state.site), id, int(state.bucket))
		var have := int(cargo.get(id, 0))
		var wanted: Array = good.wants.map(func(site: String) -> String: return str(Galaxy.SITES[site].name))
		var note := "Made here. " if str(state.site) in good.home else ("In demand here. " if str(state.site) in good.wants else "")
		if bool(good.get("illegal", false)):
			note = "Illegal. Patrols may seize it when you jump into patrolled space. " + note
		var row := _row("%s   x%d aboard" % [good.name, have] if have > 0 else str(good.name), "%sPays well: %s" % [note, ", ".join(wanted)], GREEN if str(state.site) in good.home else (GOLD if str(state.site) in good.wants else Color(0.88, 0.96, 1.0)), IconRegistry.get_texture(FREIGHT_ICONS[id]) if FREIGHT_ICONS.has(id) else null)
		_price_cell(row, "Buy", buy, _price_color(buy))
		_order_cell(row, "+1", order.bind("buy_good", id, 1), int(state.credits) >= buy)
		_order_cell(row, "+10", order.bind("buy_good", id, 10), int(state.credits) >= buy)
		_price_cell(row, "Sell", Market.sell_price(buy, Fleet.Crew.adds(data, "sell")))
		_order_cell(row, "-1", order.bind("sell_good", id, 1), have > 0)
		_order_cell(row, "All", order.bind("sell_good", id, have), have > 0)


func _show_crew(data: Dictionary) -> void:
	var Crew := Fleet.Crew
	var crew: Dictionary = data.get("crew", {})
	var aboard: Array[String] = Crew.aboard(data)
	_text(_list, "%d of %d berths taken. One person for each job. Every world has its own people to hire." % [aboard.size(), Crew.berths(str(data.hull_id))], 13, Color(0.75, 0.86, 0.92))
	for id: String in Crew.PEOPLE:
		var who: Dictionary = Crew.PEOPLE[id]
		if not crew.has(id) and str(who.site) != str(state.site):
			continue
		var row := _row("%s   %s" % [who.name, Crew.ROLES[who.role].name], str(who.note), GREEN if id in aboard else Color(0.88, 0.96, 1.0))
		if not crew.has(id):
			_pay_button(row, "Hire for %d" % who.price, order.bind("crew_hire", id), int(who.price))
		else:
			_button(row, "Send ashore" if id in aboard else "Call aboard", order.bind("crew_move", id))


func _show_supplies(_data: Dictionary) -> void:
	_text(_list, "Building and crafting materials, straight to and from your bag.", 13, Color(0.75, 0.86, 0.92))
	for id: String in Market.AMMO:
		var box: Array = Market.AMMO[id]
		var def: ItemDef = Items.catalog().get_def(id)
		var line := _row("%s   box of %d" % [def.display_name, box[0]], "You carry %d" % int(state.bag.get(id, 0)), Color(0.88, 0.96, 1.0), IconRegistry.texture_for_item(def))
		_price_cell(line, "Buy", box[1], _price_color(int(box[1])))
		_order_cell(line, "+1", order.bind("buy_ammo", id, 1), int(state.credits) >= int(box[1]))
		_order_cell(line, "+5", order.bind("buy_ammo", id, 5), int(state.credits) >= int(box[1]))
		_empty_cells(line)
	for id: String in Market.SUPPLIES:
		var price := int(Market.SUPPLIES[id])
		var have := int(state.bag.get(id, 0))
		var def: ItemDef = Items.catalog().get_def(id)
		var row := _row(def.display_name, "You carry %d" % have, Color(0.88, 0.96, 1.0), IconRegistry.texture_for_item(def))
		_price_cell(row, "Buy", price, _price_color(price))
		_order_cell(row, "+1", order.bind("buy_item", id, 1), int(state.credits) >= price)
		_order_cell(row, "+10", order.bind("buy_item", id, 10), int(state.credits) >= price)
		_price_cell(row, "Sell", Market.supply_sell_price(id))
		_order_cell(row, "-1", order.bind("sell_item", id, 1), have > 0)
		_order_cell(row, "All", order.bind("sell_item", id, have), have > 0)


func _show_upgrades(data: Dictionary) -> void:
	for id: String in Market.UPGRADES:
		var level: int = Fleet.upgrade(data, id)
		var spec: Dictionary = Market.UPGRADES[id]
		var row := _row("%s   %s%s" % [spec.name, "■".repeat(level), "□".repeat(Market.UPGRADE_LEVELS - level)], str(spec.note))
		if level >= Market.UPGRADE_LEVELS:
			_text(row, "Fully upgraded", 14, GREEN)
			continue
		var price := Market.upgrade_price(id, level + 1)
		_pay_button(row, "Level %d for %d" % [level + 1, price], order.bind("upgrade", id), price)


func _show_hulls(data: Dictionary) -> void:
	_text(_list, "Everything built aboard moves with you. Hulls you have bought stay yours.", 13, Color(0.75, 0.86, 0.92))
	for id: String in Galaxy.HULL_ORDER:
		var spec: Dictionary = Galaxy.HULLS[id]
		var row := _row(str(spec.name), "%s\nHull %d   Shield %d   Speed %d%%   Guns %d%%   Bay %d x %d m   Freight %d" % [spec.note, spec.hull, spec.shield, spec.speed * 100, spec.damage * 100, spec.bay_cols * 4, spec.bay_rows * 4, Market.FREIGHT[id]])
		if str(data.hull_id) == id:
			_text(row, "You fly this", 14, GREEN)
		elif id in data.get("hulls", []):
			_button(row, "Switch to it", order.bind("hull", id))
		else:
			_pay_button(row, "Buy for %d" % int(spec.price), order.bind("hull", id), int(spec.price))


func _show_rooms(home: Dictionary) -> void:
	_text(_list, "Rooms high above the landing site, with a vault of their own. Furnish them in build mode ({build}).", 13, Color(0.75, 0.86, 0.92))
	if not home.is_empty() and not bool(state.inside):
		_button(_row("Go home", "Straight up from this door."), "Enter", order_home.bind("enter"))
	var now := int(home.size) if not home.is_empty() else -1
	for i in Homes.SIZES.size():
		var spec: Dictionary = Homes.SIZES[i]
		var row := _row(str(spec.name), "%s  %d x %d m" % [spec.note, spec.cols * 4, spec.rows * 4], GREEN if i == now else Color(0.88, 0.96, 1.0))
		if i <= now:
			_text(row, "You live here" if i == now else "", 14, GREEN)
		elif i == now + 1:
			_pay_button(row, "%s for %d" % ["Buy" if now < 0 else "Enlarge", spec.price], order_home.bind("buy" if now < 0 else "size", i), int(spec.price))
		else:
			_text(row, "After the %s" % str(Homes.SIZES[i - 1].name).to_lower(), 14, Color(0.6, 0.74, 0.82))
	if not home.is_empty():
		var open_now := bool(home.open)
		_button(_row("Front door: %s" % ("open to visitors" if open_now else "locked"), "Visitors can look around. Only you can open the vault."), "Lock it" if open_now else "Open it", order_home.bind("open", 0 if open_now else 1))


func _show_walls(home: Dictionary) -> void:
	_show_finishes(home, "trim")


func _show_places(now: Dictionary) -> void:
	if bool(now.mine):
		var open := bool(now.open)
		var row := _row("This pad: %s" % ("your group and company may come here" if open else "only you may come here"), "Friends need a pad of their own to start from, or yours.", GOLD)
		_button(row, "Only me" if open else "Let friends in", func() -> void:
			view.play("computerNoise_003", -18.0)
			Fleet.teleporters.request_open.rpc_id(1, str(now.pad), not open))
	for place: Dictionary in now.places:
		var problem := str(place.problem)
		var row := _row(str(place.name), str(place.note) if problem.is_empty() else problem)
		_button(row, "Go", func() -> void:
			close()
			Fleet.teleporters.request_travel.rpc_id(1, str(now.pad), str(place.id)), problem.is_empty())
	if (now.places as Array).size() < 2:
		_text(_list, "Place a second pad in your home, or aboard your ship, to step between them.", 13, Color(0.75, 0.86, 0.92))


func _show_visit(_home: Dictionary) -> void:
	if (state.others as Array).is_empty():
		_text(_list, "Nobody has an open door here right now.", 13, Color(0.75, 0.86, 0.92))
	for other: Dictionary in state.others:
		_button(_row("%s's home" % other.owner_name, str(Homes.SIZES[int(other.size)].name)), "Visit", order_home.bind("visit", int(other.index)))


func _show_paint(data: Dictionary) -> void:
	_show_finishes(data, "paint")


func _show_trim(data: Dictionary) -> void:
	_show_finishes(data, "trim")


func _show_finishes(data: Dictionary, kind: String) -> void:
	for i in Furnishings.FINISHES.size():
		var look := Furnishings.finish(i)
		var price := 0 if i == 0 else int(Market.PAINT_PRICE[int(look.tier)])
		var row := _row(str(look.name), "Tier %d" % look.tier)
		var swatch := ColorRect.new()
		swatch.color = look.color
		swatch.custom_minimum_size = Vector2(90, 26)
		row.add_child(swatch)
		if int(data.get(kind, 0)) == i:
			_text(row, "Fitted", 14, GREEN)
		else:
			_pay_button(row, "Apply for %d" % price if price > 0 else "Apply", order_home.bind(kind, i) if action == "home" else order.bind(kind, str(i)), price)
