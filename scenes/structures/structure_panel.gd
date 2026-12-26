extends "res://scenes/space/service_panel.gd"

## Land office, the panel inside a structure, the counter of a shop, the notice board and the test menu.
## It only shows what the server sent and asks for orders.

const Catalog = preload("res://game/structure_catalog.gd")
const Tenants = preload("res://game/tenants.gd")
const PANELS := ["land", "structure", "counter", "board", "tenant", "works", "town", "stall", "structure_test"]
const FIRST_TAB := {"land": "deeds", "structure": "general", "counter": "goods", "board": "notice", "tenant": "tenant", "works": "works", "town": "town", "stall": "stall", "structure_test": "test"}
const SOFT := Color(0.75, 0.86, 0.92)

const Towns = preload("res://game/towns.gd")
const Works = preload("res://game/works.gd")
const Machines = preload("res://net/works.gd")

var _field: LineEdit
var _price: SpinBox
var _leaving := "" # who is about to be let go
var _sure := false


func open(what: String, now: Dictionary) -> void:
	state = now
	if action != what or not visible:
		tab = FIRST_TAB[what]
		if what == "counter" and int(now.get("level", 0)) == 3:
			tab = "goods"
		_leaving = ""
		_sure = false
		view.play("computerNoise_000", -16.0)
	if what == "town" and bool(now.town.get("fresh", false)):
		tab = "rules"
	action = what
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()


func ask(kind: String, id := "", value := 0) -> void:
	view.play("computerNoise_003", -18.0)
	Fleet.structures.request_order.rpc_id(1, int(state.index), kind, id, value)
	if kind in ["test_spawn", "test_goto", "test_ship", "pack"]:
		close()


func _data() -> Dictionary:
	return Fleet.structures.structures.get(int(state.index), {})


func _refresh() -> void:
	var data := _data()
	if data.is_empty() and action in ["structure", "counter", "board", "tenant", "works", "town", "stall"]:
		close()
		return
	_title.text = {"land": "LAND OFFICE", "structure_test": "STRUCTURE TEST MENU"}.get(action, str(data.get("name", "")).to_upper())
	_money.text = "%d credits" % int(state.credits)
	_said.text = str(state.said)
	for child in _tabs.get_children() + _list.get_children():
		child.free()
	var tabs := {}
	match action:
		"land":
			tabs = {"deeds": "Deeds", "mine": "My structures", "places": "Settlements"}
		"structure":
			tabs = {"general": "General", "people": "People", "paint": "Outside", "trim": "Walls", "deck": "Floor"}
		"counter":
			tabs = {"goods": "For sale"}
			if int(state.level) == 3:
				tabs = {"goods": "For sale", "add": "Put up for sale", "till": "Till"}
		"works":
			tabs = {"works": "Work", "care": "Name and colour"} if int(state.get("level", 0)) == Fleet.structures.OWNER else {"works": "Work"}
		"town":
			tabs = {"town": "Settlement", "staff": "People at work", "members": "Members"}
			if bool(state.town.own):
				tabs.rules = "Rules and name"
		"stall":
			tabs = {"stall": "For sale"}
			if bool(state.town.member):
				tabs.stall_add = "Put up for sale"
	for id: String in tabs:
		var button := _button(_tabs, tabs[id], func() -> void:
			tab = id
			_refresh())
		button.custom_minimum_size = Vector2(130, 34)
		if id == tab:
			button.add_theme_color_override("font_color", GREEN)
	match tab:
		"paint", "trim", "deck":
			_show_looks(data, tab)
		_:
			call("_list_" + tab, data)


# --- land office -------------------------------------------------------------------------------

func _list_deeds(_data: Dictionary) -> void:
	_text(_list, "Carry the deed to open ground, press {build}, pick Structures and choose the spot. You can pack it up again.", 13, SOFT)
	for type: String in Catalog.ORDER:
		var kind: Dictionary = Catalog.TYPES[type]
		var row := _row(str(kind.name), "%s\nOutside %d x %d m, rooms %d x %d m, vault %d x %d" % [kind.note, kind.outer.x * 4, kind.outer.y * 4, kind.inner.x * 4, kind.inner.y * 4, kind.vault.x, kind.vault.y])
		_button(row, "Buy for %d" % int(kind.price), ask.bind("deed", type), int(state.credits) >= int(kind.price))
	var marker: Dictionary = Catalog.TYPES.settlement
	_button(_row(str(marker.name), "%s\nOne for each founder." % marker.note), "Buy for %d" % int(marker.price), ask.bind("deed", "settlement"), int(state.credits) >= int(marker.price))
	_text(_list, "Machines work by themselves, also while you are away. Put a generator near them.", 13, SOFT)
	for type: String in Catalog.WORKS:
		var kind: Dictionary = Catalog.TYPES[type]
		_button(_row(str(kind.name), "%s\nYou can own %d." % [kind.note, Works.MOST[type]]), "Buy for %d" % int(kind.price), ask.bind("deed", type), int(state.credits) >= int(kind.price))


func _list_mine(_data: Dictionary) -> void:
	var mine: Array[int] = Fleet.structures.owned_by(str(Session.character_id))
	var me: Node3D = Fleet.player_of(multiplayer.get_unique_id())
	if mine.is_empty():
		_text(_list, "You have not placed a structure yet.", 13, SOFT)
	for index in mine:
		var data: Dictionary = Fleet.structures.structures[index]
		var far := ""
		if me != null and str(data.site) == Galaxy.site_at(me.global_position):
			var way: Vector3 = Fleet.structures.at(data) - me.global_position
			far = ", %d m %s of here" % [Vector2(way.x, way.z).length(), _direction(way)]
		_row(str(data.name), "%s on %s%s" % [Catalog.spec(str(data.type)).name, Galaxy.SITES[str(data.site)].name, far])


## Settlements of all players, so that people find each other.
func _list_places(_data: Dictionary) -> void:
	_text(_list, "Founded by players, on any world. Most of them are glad about company.", 13, SOFT)
	var none := true
	for site: String in Galaxy.SITES:
		for town: Dictionary in Fleet.structures.settlements(site):
			none = false
			var jobs := PackedStringArray((town.staff as Array).map(func(role: String) -> String: return str(Towns.STAFF[role].title).to_lower()))
			_row(str(town.name), "On %s, founded by %s. %d %s, %s. At work: %s." % [Galaxy.SITES[site].name, town.founder, int(town.members), "resident" if int(town.members) == 1 else "residents", "anybody may join" if town.join else "closed to new members", ", ".join(jobs) if not jobs.is_empty() else "nobody"], GREEN if town.mine else Color(0.88, 0.96, 1.0))
	if none:
		_text(_list, "There is no settlement yet. Yours could be the first.", 13, SOFT)


static func _direction(way: Vector3) -> String:
	return ["east", "southeast", "south", "southwest", "west", "northwest", "north", "northeast"][posmod(roundi(atan2(way.z, way.x) / (PI / 4.0)), 8)]


# --- inside ------------------------------------------------------------------------------------

func _line(text: String, hint: String, most: int, wide := 330) -> LineEdit:
	var field := LineEdit.new()
	field.text = text
	field.placeholder_text = hint
	field.max_length = most
	field.custom_minimum_size = Vector2(wide, 32)
	return field


func _list_general(data: Dictionary) -> void:
	_text(_list, "Press {build} in here to furnish it. Aim at a piece and press {pickup_object} to pick it up again.", 13, SOFT)
	var row := _row("Name on the sign", "Up to 40 letters")
	_field = _line(str(data.name), "Name", 40)
	row.add_child(_field)
	_button(row, "Change", func() -> void: ask("name", _field.text))
	var open_now := bool(data.open)
	_button(_row("Front door: %s" % ("open to everybody" if open_now else "only people on the list"), "Whoever comes in can use the machines and take what is in them. The vault and shelves stay closed to guests."), "Close it" if open_now else "Open it", ask.bind("open", "", 0 if open_now else 1))
	if str(Catalog.spec(str(data.type)).kind) == "home":
		_show_home(data)
	if str(Catalog.spec(str(data.type)).kind) == "hall":
		var crew := str(state.get("crew", ""))
		var company: Variant = Journal.get("company")
		if crew.is_empty():
			_button(_row("Company", "Open the hall to your company. Members may decorate and use the vault, recruits may come in."), "Give it to my company", ask.bind("crew", "", 1), company != null)
		else:
			_button(_row("Company: %s" % crew, "Everybody in the company may come in."), "Take it back", ask.bind("crew", "", 0))
	var pack := _row("Pack it up", "The deed goes back into your bag. Furniture, vault, machines and counter must be empty.", GOLD)
	_button(pack, "Yes, pack it up" if _sure else "Pack up", func() -> void:
		if _sure:
			ask("pack")
		else:
			_sure = true
			_refresh())


func _count(stock: Dictionary) -> String:
	return ", ".join(stock.keys().map(func(id: String) -> String: return "%d %s" % [int(stock[id]), _title_of(id)])) if not stock.is_empty() else "nothing"


func _title_of(id: String) -> String:
	var def: ItemDef = Items.catalog().get_def(id)
	return def.display_name if def != null else id


## A machine: what it does, what is in it and what it needs.
func _list_works(data: Dictionary) -> void:
	var now: Dictionary = state.get("works", {})
	var type := str(data.type)
	var why := str(now.state)
	var bag: Dictionary = now.bag
	var words := {"No power": "No generator of yours with fuel is within 60 metres.", "Low power": "It runs at %d%% of its speed. Another generator would help." % roundi(100.0 * float(now.power[0]) / maxf(1.0, float(now.power[1]))), "Store is full": "Take something out and it goes on.", "Missing materials": "Bring what the order needs, water too."}
	var own: bool = int(state.get("level", 0)) == int(Fleet.structures.OWNER)
	if not own:
		_text(_list, "%s shares this with you. You can take goods, bring materials and fill the tank." % str(data.owner_name), 13, SOFT)
	_row(why if not why.is_empty() else "Running", str(words.get(why, str(Catalog.spec(type).note))), GREEN if why.is_empty() else GOLD)
	if type == "generator":
		var minutes := int(now.fuel)
		_row("Fuel for %d h %d min" % [minutes / 60, minutes % 60], "At full load. It burns less when your machines need less. Room for %d hours." % int(Works.FUEL_ROOM / 60.0))
		for id: String in Works.FUEL:
			_button(_row(_title_of(id), "You have %d. One piece lasts %d minutes." % [int(bag.get(id, 0)), int(Works.FUEL[id])]), "Fill the tank", ask.bind("fuel", id), int(bag.get(id, 0)) > 0)
		_row("Power", "Gives %d. The machines around it need %d." % [int(now.power[0]), int(now.power[1])])
		_share_row(now, own)
		return
	var store: Dictionary = now.store
	var passed_on := store.is_empty() and why in ["", "Low power"] and not type in Works.MAKERS
	_button(_row("Ready: %s" % _count(store), "Your machines around it may be using what comes up." if passed_on else "Goes into your bag, as much as fits."), "Take it", ask.bind("take"), not store.is_empty())
	_row("Power", "Needs %d. Around here %d is given and %d needed." % [int(Works.NEEDS[type]), int(now.power[0]), int(now.power[1])])
	if not type in Works.MAKERS:
		var item := "water" if type == "well" else str(now.ore)
		_row("%d %s an hour" % [roundi(Works.per_hour(type, float(now.rich), str(now.ore))), _title_of(item)], "This spot is %d%% as rich as the best. Holds up to %d." % [roundi(float(now.rich) * 100.0), int(Works.ROOM[type])])
		_share_row(now, own)
		return
	var recipe: Dictionary = Machines.recipe(str(now.recipe)) if not str(now.recipe).is_empty() else {}
	var feeds := bool(now.get("feed", true))
	_button(_row("Takes materials from your machines nearby: %s" % ("yes" if feeds else "no"), "Everything of yours that shares its power, whatever stands ready there."), "Switch off" if feeds else "Switch on", ask.bind("feed", "", 0 if feeds else 1), own)
	if not recipe.is_empty() and int(now.left) > 0:
		var parts := []
		var endless := bool(now.get("endless", false))
		for need: Dictionary in Works._needs(recipe):
			var inside := Works.Variety.count(now.inputs, str(need.def_id))
			parts.append("%s %s (you have %d)" % [_title_of(str(need.def_id)), str(inside) if endless else "%d of %d" % [inside, int(need.qty) * int(now.left)], int(bag.get(need.def_id, 0))])
		var row := _row("Making %s, %s" % [_title_of(str(recipe.outputs[0].def_id)), "until you stop it" if endless else "%d to go, %s of work" % [int(now.left), _time(Works.seconds_for(recipe) * int(now.left))]], "In the machine: %s." % ", ".join(parts), GREEN)
		var each := Works.seconds_for(recipe)
		var many := int(recipe.outputs[0].qty)
		var share := clampf(float(now.power[0]) / maxf(1.0, float(now.power[1])), 0.0, 1.0)
		var bar := ProgressBar.new()
		bar.custom_minimum_size.y = 12
		bar.max_value = 1.0
		bar.step = 0.001
		bar.value = clampf(float(now.get("made", 0.0)), 0.0, 1.0)
		UiTheme.apply_bar(bar, GREEN)
		bar.show_percentage = false
		_list.add_child(bar)
		_text(_list, _pace(recipe, now, each / maxf(share, 0.01), many), 13, SOFT)
		_button(row, "Bring materials", ask.bind("supply"))
		if own:
			_button(row, "Stop", ask.bind("stop"))
	_share_row(now, own)
	if not own:
		return
	_text(_list, "Pick what it makes, and how many times.", 13, SOFT)
	for one: Dictionary in Machines.all_recipes(type):
		var made: Dictionary = one.outputs[0]
		var needs := ", ".join((one.inputs as Array).map(func(need: Dictionary) -> String: return "%d %s" % [int(need.qty), _title_of(str(need.def_id))]))
		var cool := " and %d water" % Works.COOLANT if type == "factory" else ""
		var row := _row("%s   x%d" % [_title_of(str(made.def_id)), int(made.qty)], "%s%s. %s each, %s for 50." % [needs, cool, _time(Works.seconds_for(one)), _time(Works.seconds_for(one) * 50)])
		if (now.get("locked", {}) as Dictionary).has(str(one.id)):
			_text(row, str(now.locked[str(one.id)]), 13, SOFT)
			continue
		for many: int in [10, 50, 200]:
			_button(row, str(many), ask.bind("make", str(one.id), many))
		_button(row, "Always", ask.bind("make", str(one.id), 0))


## The owner decides whether others may use a machine.
func _share_row(now: Dictionary, own: bool) -> void:
	if own:
		var on := bool(now.get("share", false))
		_button(_row("Shared: %s" % ("yes" if on else "no"), "Your company and the members of this settlement may take goods, bring materials and fill tanks. Orders stay yours."), "Stop sharing" if on else "Share", ask.bind("share", "", 0 if on else 1))


## How fast an order comes along, and what holds it back.
func _pace(recipe: Dictionary, now: Dictionary, each: float, many: int) -> String:
	var top := 3600.0 / each * many
	var made := _title_of(str(recipe.outputs[0].def_id)).to_lower()
	var bring: Dictionary = now.get("bring", {})
	var slow := top
	var short := ""
	for need: Dictionary in Works._needs(recipe):
		var id := str(need.def_id)
		if bring.has(id):
			var rate := float(bring[id]) / float(need.qty) * many
			if rate < slow:
				slow = rate
				short = id
	var out := "At most %d %s an hour." % [maxi(1, roundi(top)), made]
	if not short.is_empty():
		out += " Your machines bring %d %s an hour, enough for about %d." % [roundi(float(bring[short])), _title_of(short).to_lower(), roundi(slow)]
	elif not bring.is_empty():
		out += " What your machines bring keeps up with it."
	return out


static func _time(seconds: float) -> String:
	if seconds < 100.0:
		return "%d s" % roundi(seconds)
	var minutes := roundi(seconds / 60.0)
	return "%d min" % minutes if minutes < 100 else "%d h %02d min" % [minutes / 60, minutes % 60]


func _list_care(data: Dictionary) -> void:
	var row := _row("Name", "Up to 40 letters")
	_field = _line(str(data.name), "Name", 40)
	row.add_child(_field)
	_button(row, "Change", func() -> void: ask("name", _field.text))
	var pack := _row("Pack it up", "The deed goes back into your bag. Take everything out first. Fuel in the tank is lost.", GOLD)
	_button(pack, "Yes, pack it up" if _sure else "Pack up", func() -> void:
		if _sure:
			ask("pack")
		else:
			_sure = true
			_refresh())
	_show_looks(data, "paint")


## Who lives here, or what is missing before somebody moves in.
func _show_home(data: Dictionary) -> void:
	var home: Dictionary = state.get("home", {})
	var tenant: Dictionary = data.get("tenant", {})
	if tenant.is_empty():
		var missing: PackedStringArray = home.get("missing", PackedStringArray())
		if missing.is_empty():
			_row("Room for a tenant", "The house is ready. Somebody will move in soon.", GREEN)
		else:
			_row("Room for a tenant", "Still missing: %s." % ", ".join(missing))
		_text(_list, "What you put in decides who comes. " + " ".join(Tenants.KINDS.keys().map(func(id: String) -> String: return "%s: %s." % [Tenants.KINDS[id].title, Tenants.KINDS[id].hint])), 13, SOFT).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		_row("%s lives here" % tenant.name, "%s. Talk to them, they sometimes need something." % Tenants.KINDS[str(tenant.kind)].title, GREEN)
	if not tenant.is_empty() or int(home.get("rent", 0)) > 0:
		_rent_row(home, 0)


func _rent_row(home: Dictionary, from: int) -> void:
	var rent := int(home.get("rent", 0))
	_button(_row("Rent box: %d credits" % rent, "%d credits an hour, up to %d hours at a time." % [Tenants.RENT_PER_HOUR, Tenants.RENT_HOURS], GOLD), "Take the rent", ask.bind("rent", "", from), rent > 0)


func _list_tenant(data: Dictionary) -> void:
	var tenant: Dictionary = data.get("tenant", {})
	if tenant.is_empty():
		close()
		return
	var kind: Dictionary = Tenants.KINDS[str(tenant.kind)]
	_title.text = str(tenant.name).to_upper()
	var words := _text(_list, "\"%s\"" % kind.lines[int(Time.get_ticks_msec() / 20000) % kind.lines.size()], 18, Color(0.95, 0.95, 1.0))
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if int(state.level) < 3:
		return
	var home: Dictionary = state.get("home", {})
	var task: Dictionary = home.get("job", {})
	if task.is_empty():
		_text(_list, "%s needs nothing right now. Ask again later." % tenant.name, 13, SOFT)
	else:
		var item: String = Items.catalog().get_def(str(task.item)).display_name
		_button(_row("Could you bring me %d %s?" % [int(task.qty), item], "You have %d. Pays %d credits." % [int(home.have), int(task.pay)]), "Hand it over", ask.bind("job", "", 1), int(home.have) >= int(task.qty))
	_rent_row(home, 1)


# --- settlements -------------------------------------------------------------------------------

func _list_town(data: Dictionary) -> void:
	var town: Dictionary = state.town
	_row("Founded by %s" % data.owner_name, "Reaches %d metres around this marker. %s." % [int(Towns.RADIUS), Towns.RULES[str(town.rule)]], GREEN)
	if not str(town.left).is_empty():
		_row(str(town.left), "Put money into the chest and hire them again under People at work.", GOLD)
	if not bool(town.member):
		_button(_row("Live here", "Members may sell at the stall and build where the founder allows it." if bool(town.join) else "The founder takes nobody in right now."), "Join", ask.bind("join"), bool(town.join))
	var chest := _row("Chest: %d credits" % int(town.money), _days(town), GOLD if int(town.wages) > int(town.money) else Color(0.88, 0.96, 1.0))
	var gift := _spin(maxi(100, int(town.wages)))
	chest.add_child(gift)
	_button(chest, "Put in", func() -> void: ask("give", "", int(gift.value)))
	if bool(town.own):
		_button(chest, "Take out", func() -> void: ask("take", "", int(gift.value)), int(town.money) > 0)
	elif bool(town.member):
		_button(_row("Leave %s" % data.name, "What you built stays yours, and so do your goods on the stall."), "Yes, leave" if _sure else "Leave", func() -> void:
			if _sure:
				_sure = false
				ask("leave")
			else:
				_sure = true
				_refresh())


func _days(town: Dictionary) -> String:
	if int(town.wages) == 0:
		return "Pays the people who work here. Nobody does yet."
	return "The people here cost %d credits a day. This lasts %d more days after today." % [int(town.wages), int(town.money) / int(town.wages)]


func _list_staff(_data: Dictionary) -> void:
	var town: Dictionary = state.town
	_text(_list, "Everybody is paid a day ahead out of the chest, real time, also while you are away. Without pay they leave. Nothing else is lost.", 13, SOFT)
	for role: String in Towns.STAFF:
		var job: Dictionary = Towns.STAFF[role]
		var row: Control
		if town.staff.has(role):
			var hours := maxi(0, ceili((float(town.staff[role].until) - float(town.now)) / 3600.0))
			row = _row("%s: %s" % [job.title, town.staff[role].name], "Hurt, back on duty in a few minutes." if town.down.has(role) else "%s %d credits a day, paid for %d more hours." % [job.note, int(job.wage), hours], GOLD if town.down.has(role) else GREEN)
			if bool(town.own):
				_button(row, "Really?" if _leaving == role else "Let go", func() -> void:
					if _leaving == role:
						_leaving = ""
						ask("dismiss", role)
					else: # asked once more, because the pay for today is lost
						_leaving = role
						_refresh())
		else:
			row = _row(str(job.title), "%s %d credits a day." % [job.note, int(job.wage)])
			if bool(town.own):
				_button(row, "Hire", ask.bind("hire", role), int(town.money) >= int(job.wage))


func _list_members(data: Dictionary) -> void:
	var town: Dictionary = state.town
	_row(str(data.owner_name), "Founder", GREEN)
	for id: String in town.members:
		var row := _row(str(town.members[id]), "Member")
		if bool(town.own):
			_button(row, "Remove", ask.bind("remove", id))
	if bool(town.own):
		var near: Dictionary = state.get("near", {})
		for id: String in near:
			if not town.members.has(id):
				_button(_row(str(near[id]), "In the game now", SOFT), "Take in", ask.bind("add", id))


func _list_rules(data: Dictionary) -> void:
	var town: Dictionary = state.town
	var row := _row("Name", "3 to 32 letters, seen by everybody")
	_field = _line(str(data.name), "Name", 32)
	row.add_child(_field)
	_button(row, "Change", func() -> void: ask("rename", _field.text))
	for rule: String in Towns.RULES:
		var line := _row(str(Towns.RULES[rule]), "", GREEN if str(town.rule) == rule else Color(0.88, 0.96, 1.0))
		if str(town.rule) == rule:
			_text(line, "Now", 14, GREEN)
		else:
			_button(line, "Choose", ask.bind("rule", rule))
	_button(_row("New members: %s" % ("anybody may join" if bool(town.join) else "only those you take in"), "What somebody has built stays, whoever leaves."), "Close it" if bool(town.join) else "Open it", ask.bind("joining"))
	var pack := _row("Give up the settlement", "The deed goes back into your bag. Buildings stay. Empty the chest first.", GOLD)
	_button(pack, "Yes, give it up" if _sure else "Give up", func() -> void:
		if _sure:
			ask("pack")
		else:
			_sure = true
			_refresh())
	_text(_list, "Colour of the square", 13, SOFT)
	_show_looks(data, "paint")


func _list_stall(_data: Dictionary) -> void:
	var town: Dictionary = state.town
	var open_now: bool = town.staff.has("keeper")
	_text(_list, "%s sells for members, also to travellers while nobody is here. They pay up to the price of a trade terminal." % town.staff.keeper.name if open_now else "Nobody works at the stall. The founder can hire a shopkeeper at the marker.", 13, SOFT)
	if int(town.due) > 0:
		_button(_row("%d credits for you" % int(town.due), "For what was sold of yours.", GOLD), "Take it", ask.bind("earnings"))
	if town.goods.is_empty():
		_text(_list, "Nothing is for sale yet.", 13, SOFT)
	for good: Dictionary in town.goods:
		var id := str(int(good.id))
		var many := int(good.item.quantity)
		var row := _row(_item_title(good.item), "%s%d credits each, from %s" % [_item_note(good.item), int(good.price), good.by_name])
		if str(good.by) == str(town.me):
			_button(row, "Take back", ask.bind("stall_back", id))
			continue
		_button(row, "Buy 1", ask.bind("stall_buy", id, 1), open_now and int(state.credits) >= int(good.price))
		if many > 1:
			_button(row, "Buy all for %d" % (many * int(good.price)), ask.bind("stall_buy", id, many), open_now and int(state.credits) >= many * int(good.price))


func _list_stall_add(_data: Dictionary) -> void:
	_offer("stall_add", "Set a price for one piece. Travellers buy at the price of a trade terminal or below, a few each hour. Other players buy at any price.")


func _list_people(data: Dictionary) -> void:
	var people: Dictionary = state.get("people", {})
	_text(_list, "%d of %d places on the list are taken." % [people.size(), Catalog.spec(str(data.type)).limit], 13, SOFT)
	for id: String in people:
		var level := int(people[id].level)
		var row := _row(str(people[id].name), Fleet.structures.LEVEL_NAMES[level], GREEN if level == 2 else Color(0.88, 0.96, 1.0))
		_button(row, "Guest only" if level == 2 else "Let them decorate", ask.bind("rights", id, 1 if level == 2 else 2))
		_button(row, "Remove", ask.bind("remove", id))
	var near: Dictionary = state.get("near", {})
	if near.is_empty():
		_text(_list, "Nobody else is in the game right now. Players show up here while they are online.", 13, SOFT)
	for id: String in near:
		_button(_row(str(near[id]), "In the game now"), "Add to the list", ask.bind("add", id))


func _show_looks(data: Dictionary, kind: String) -> void:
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
			_button(row, "Apply for %d" % price if price > 0 else "Apply", ask.bind(kind, "", i), int(state.credits) >= price)


# --- shop --------------------------------------------------------------------------------------

func _item_title(item: Dictionary) -> String:
	var def: ItemDef = Items.catalog().get_def(str(item.def_id))
	var title: String = def.display_name if def != null else str(item.def_id)
	return "%s   x%d" % [title, int(item.quantity)] if int(item.quantity) > 1 else title


func _item_note(item: Dictionary) -> String:
	if not item.has("traits"):
		return ""
	var tier := int((item.traits as Dictionary).get("tier", (item.traits as Dictionary).get("quality", 0)))
	return "Special item, quality %d. " % tier if tier > 0 else "Special item. "


func _list_goods(_data: Dictionary) -> void:
	var stock: Array = state.get("stock", [])
	var mine := int(state.level) == 3
	if stock.is_empty():
		_text(_list, "Nothing is for sale yet." + (" Put something up in the next tab." if mine else ""), 13, SOFT)
	for good: Dictionary in stock:
		var id := str(int(good.id))
		var many := int(good.item.quantity)
		var row := _row(_item_title(good.item), "%s%d credits each" % [_item_note(good.item), int(good.price)])
		if mine:
			var price := _spin(int(good.price))
			row.add_child(price)
			_button(row, "Set price", func() -> void: ask("price", id, int(price.value)))
			_button(row, "Take back", ask.bind("unstock", id))
			continue
		_button(row, "Buy 1", ask.bind("buy", id, 1), int(state.credits) >= int(good.price))
		if many > 1:
			_button(row, "Buy all for %d" % (many * int(good.price)), ask.bind("buy", id, many), int(state.credits) >= many * int(good.price))


func _spin(value: int) -> SpinBox:
	var box := SpinBox.new()
	box.min_value = 1
	box.max_value = Fleet.structures.PRICE_LIMIT
	box.value = value
	box.custom_minimum_size = Vector2(110, 32)
	return box


func _list_add(_data: Dictionary) -> void:
	_offer("stock", "Set a price for one piece and put it on the counter. Other players buy it here, also while you are away.")


func _offer(order: String, words: String) -> void:
	_text(_list, words, 13, SOFT)
	var me: Node3D = Fleet.player_of(multiplayer.get_unique_id())
	if me == null:
		return
	for uid: String in me.inventory.items:
		var item: ItemInstance = me.inventory.get_item(uid)
		var worth := int(Market.SUPPLIES.get(item.def_id, 10))
		var row := _row(_item_title(item.to_dict()), _item_note(item.to_dict()) + ("Trade terminals sell it for %d" % worth if Market.SUPPLIES.has(item.def_id) else "In your bag"))
		var price := _spin(worth)
		row.add_child(price)
		_button(row, "Sell", func() -> void: ask(order, uid, int(price.value)))


func _list_till(_data: Dictionary) -> void:
	_button(_row("%d credits in the till" % int(state.get("till", 0)), "%d pieces sold so far" % int(state.get("sold", 0)), GOLD), "Take the money", ask.bind("till"), int(state.get("till", 0)) > 0)


# --- notice board and test menu ----------------------------------------------------------------

func _list_notice(_data: Dictionary) -> void:
	var note := str(state.get("note", ""))
	var words := _text(_list, note if not note.is_empty() else "Nobody has written anything yet.", 18, Color(0.95, 0.95, 1.0))
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if int(state.level) >= 2:
		_field = _line(note, "Write something for everybody who comes in", 240, 560)
		var row := HBoxContainer.new()
		_list.add_child(row)
		row.add_child(_field)
		_button(row, "Put it up", func() -> void: ask("note", _field.text))


func _list_test(_data: Dictionary) -> void:
	_text(_list, "For testing. Build one puts it on the nearest free ground, on another world if this one is full, and takes you to its door.", 13, SOFT)
	for type: String in Catalog.ORDER + Catalog.WORKS + Catalog.OTHERS:
		var row := _row(str(Catalog.TYPES[type].name), str(Catalog.TYPES[type].note))
		_button(row, "Build one", ask.bind("test_spawn", type))
		_button(row, "Give me the deed", ask.bind("test_deed", type))
	_button(_row("Furnish the room I am in", "Puts a sample set of furniture into your own empty structure."), "Furnish", ask.bind("test_furnish"))
	_button(_row("Find a tenant", "Somebody moves into the furnished house I am in right away."), "Move in", ask.bind("test_tenant"))
	_button(_row("My machines", "Fills your generators and lets everything run for two hours at once."), "Two hours on", ask.bind("test_works"))
	_button(_row("My settlement", "Everybody who works there is paid for the next day and the stall sells for a day."), "A day passes", ask.bind("test_towns"))
	for index: int in Fleet.structures.structures:
		var data: Dictionary = Fleet.structures.structures[index]
		_button(_row(str(data.name), "%s on %s" % [Catalog.TYPES[data.type].name, Galaxy.SITES[data.site].name], SOFT), "Take me there", ask.bind("test_goto", str(index)))
	_button(_row("Back to my ship", "From wherever you are."), "Go aboard", ask.bind("test_ship"))
	_button(_row("Credits", "For finishes, deeds and shopping."), "Add 5000", ask.bind("test_credits"))
