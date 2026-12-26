extends Translation

## The player's own keys, and the names of keys in texts.
##
## Every action in the InputMap can be changed in Settings, Controls. An action that is not listed in GROUPS
## still appears there, under "More", with its name in plain words.
##
## Write a key in any text as {action}, for example "[{interact}] Open" or "Press {build} to furnish it".
## Labels and buttons show the player's own key by themselves, because this is also a Translation that every
## Control asks for its text. Code that draws text itself calls Keys.say(text).

const SECTION := "keys"

## Where a key counts. Two actions with the same key only get in each other's way in the same place.
const PLACES := {
	"dodge": ["world"], "lock_on": ["world"], "aim": ["world"],
	"move_forward": ["world", "build", "ship"], "move_back": ["world", "build", "ship"], "move_left": ["world", "build", "ship"], "move_right": ["world", "build", "ship"],
	"jump": ["world", "build", "ship"], "sprint": ["world", "build", "ship"], "walk": ["world", "build", "ship"], "crouch": ["world", "build", "ship"], "prone": ["world", "build", "ship"],
	"attack": ["world", "build", "ship"], "interact": ["world", "build", "ship"], "pickup_object": ["world", "build", "ship"], "reload": ["world", "build", "ship"],
	"inventory": ["world", "build", "bag"], "chat": ["world", "build", "ship"], "voice": ["world", "build", "ship"], "build": ["world", "build", "ship"],
	"admin_console": ["world", "build", "ship", "bag"],
	"inventory_drop": ["bag", "build"], "inventory_rotate": ["bag"], "inventory_sort": ["bag"], "inventory_split": ["bag"], "inventory_transfer": ["bag"],
	"call_vehicle": ["world"],
	"scan": ["world", "ship"], "scan_choose": ["world", "ship"],
	"build_repair": ["build"], "build_dismantle": ["build"], "build_permission": ["build"], "build_lock": ["build", "ship"],
	"hotbar_1": ["world", "build", "bag"], "hotbar_2": ["world", "build", "bag"], "hotbar_3": ["world", "build", "bag"],
	"hotbar_4": ["world", "build", "bag"], "hotbar_5": ["world", "build", "bag"], "hotbar_6": ["world", "build", "ship"],
}

const GROUPS := [
	["Moving", [
		["move_forward", "Forward, throttle up"], ["move_back", "Back, throttle down"], ["move_left", "Left"], ["move_right", "Right"],
		["jump", "Jump, launch, brake"], ["sprint", "Sprint, boost"], ["walk", "Walk, sink"], ["crouch", "Crouch, outside view"], ["prone", "Lie down"],
	]],
	["Fighting", [
		["attack", "Attack, harvest, place"], ["aim", "Aim or guard"], ["dodge", "Dodge"], ["lock_on", "Keep an enemy in view"], ["reload", "Reload, turn a piece, use a Repair Kit"],
		["power_1", "First power"], ["power_2", "Second power"], ["power_3", "Third power"], ["power_4", "Ultimate"],
		["equip", "Draw or put away"],
		["hotbar_1", "Hotbar 1"], ["hotbar_2", "Hotbar 2"], ["hotbar_3", "Hotbar 3"], ["hotbar_4", "Hotbar 4"], ["hotbar_5", "Hotbar 5"], ["hotbar_6", "Hotbar 6"],
	]],
	["World", [
		["interact", "Use, talk, get out"], ["pickup_object", "Pick up a placed object, work on a signal, finish"], ["scan", "Scanner. Hold it to take a sample"], ["scan_choose", "Choose what to scan for"], ["call_vehicle", "Call your vehicle"],
		["build", "Build"], ["star_map", "Star map"],
	]],
	["Windows", [
		["inventory", "Bag"], ["quests", "Journal"], ["skills", "Talents"], ["class_menu", "Class"], ["craft_menu", "Craft from the bag"],
		["settlement_menu", "Settlement"], ["free_cursor", "Free the cursor"],
	]],
	["Other players", [
		["chat", "Chat"], ["voice", "Talk"], ["trade", "Trade"], ["accept_invite", "Accept an invitation"],
	]],
	["While the bag is open", [
		["inventory_drop", "Drop one, previous category"], ["inventory_rotate", "Turn an item"], ["inventory_split", "Split a stack"],
		["inventory_transfer", "Transfer"], ["inventory_sort", "Sort"],
	]],
	["While building", [
		["build_repair", "Repair"], ["build_dismantle", "Take down"], ["build_permission", "Who may use it"], ["build_lock", "Lock, land the ship"],
	]],
	["Testing", [
		["admin_console", "Admin console"],
	]],
]

const MOUSE := {
	MOUSE_BUTTON_LEFT: "Left mouse", MOUSE_BUTTON_RIGHT: "Right mouse", MOUSE_BUTTON_MIDDLE: "Middle mouse",
	MOUSE_BUTTON_XBUTTON1: "Mouse 4", MOUSE_BUTTON_XBUTTON2: "Mouse 5",
}

## Keys whose own names nobody would know.
const SIGNS := {KEY_QUOTELEFT: "~", KEY_ASCIITILDE: "~", KEY_ASCIICIRCUM: "^"}

## action -> the events the game gave it
static var standard := {}
## action -> "key:69" or "mouse:4", only for what the player changed
static var chosen := {}
static var _words: Translation


## Called again whenever actions were added; new ones get the player's key.
static func take_in() -> void:
	for action: StringName in InputMap.get_actions():
		var id := str(action)
		if standard.has(id) or id.begins_with("ui_") or id.begins_with("spatial_editor") or InputMap.action_get_events(action).is_empty():
			continue
		standard[id] = InputMap.action_get_events(action)
		if chosen.has(id):
			_apply(id)
	if _words == null:
		_words = (load("res://game/keys.gd") as GDScript).new()
		_words.locale = "en"
		TranslationServer.add_translation(_words)


static func load_from(cfg: ConfigFile) -> void:
	chosen.clear()
	if cfg.has_section(SECTION):
		for id: String in cfg.get_section_keys(SECTION):
			var code := str(cfg.get_value(SECTION, id))
			if event_of(code) != null:
				chosen[id] = code
	for id: String in standard:
		_apply(id)
	_show_again()


static func save_to(cfg: ConfigFile) -> void:
	if cfg.has_section(SECTION):
		cfg.erase_section(SECTION)
	for id: String in chosen:
		cfg.set_value(SECTION, id, chosen[id])


static func set_key(id: String, event: InputEvent) -> void:
	var code := code_of(event)
	if code.is_empty() or not standard.has(id):
		return
	if (standard[id] as Array).size() == 1 and code_of(standard[id][0]) == code:
		chosen.erase(id)
	else:
		chosen[id] = code
	_apply(id)
	_show_again()


static func reset(id: String = "") -> void:
	if id.is_empty():
		chosen.clear()
	else:
		chosen.erase(id)
	for one: String in standard:
		_apply(one)
	_show_again()


static func _apply(id: String) -> void:
	Input.action_release(id)
	InputMap.action_erase_events(id)
	var own: InputEvent = event_of(str(chosen.get(id, "")))
	for event: InputEvent in ([own] if own != null else standard[id]):
		InputMap.action_add_event(id, event)


## Everything on screen asks for its text again.
static func _show_again() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.propagate_notification(MainLoop.NOTIFICATION_TRANSLATION_CHANGED)


static func code_of(event: InputEvent) -> String:
	if event is InputEventKey:
		var key := event as InputEventKey
		var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		return "key:%d" % code if code != KEY_NONE else ""
	if event is InputEventMouseButton and MOUSE.has(event.button_index):
		return "mouse:%d" % event.button_index
	return ""


static func event_of(code: String) -> InputEvent:
	var number := code.get_slice(":", 1).to_int()
	if code.begins_with("key:") and number > 0 and number != KEY_ESCAPE:
		var key := InputEventKey.new()
		key.physical_keycode = number as Key
		return key
	if code.begins_with("mouse:") and MOUSE.has(number):
		var mouse := InputEventMouseButton.new()
		mouse.button_index = number as MouseButton
		return mouse
	return null


static func event_name(event: InputEvent) -> String:
	if event is InputEventMouseButton:
		return str(MOUSE.get(event.button_index, "Mouse %d" % event.button_index))
	if not event is InputEventKey:
		return ""
	var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	# The letter printed on this keyboard, which is another one on a French or German keyboard.
	if DisplayServer.get_name() != "headless":
		var printed := DisplayServer.keyboard_get_label_from_physical(code)
		if printed != KEY_NONE:
			code = printed
	return str(SIGNS.get(code, OS.get_keycode_string(code)))


## The key of an action, as the player knows it.
static func name_of(id: String) -> String:
	if not InputMap.has_action(id):
		return ""
	var events := InputMap.action_get_events(id)
	return event_name(events[0]) if not events.is_empty() else ""


static func names_of(id: String) -> String:
	var out := PackedStringArray()
	for event: InputEvent in InputMap.action_get_events(id):
		out.append(event_name(event))
	return " or ".join(out)


## Puts the player's keys into a text: "Press {build}".
static func say(text: String) -> String:
	var from := text.find("{")
	while from >= 0:
		var to := text.find("}", from)
		if to < 0:
			break
		var key := name_of(text.substr(from + 1, to - from - 1))
		if key.is_empty():
			from = text.find("{", from + 1)
			continue
		text = text.left(from) + key + text.substr(to + 1)
		from = text.find("{", from + key.length())
	return text


func _get_message(message: StringName, _context: StringName) -> StringName:
	var text := str(message)
	if text.find("{") < 0:
		return &""
	return StringName(say(text))


## The groups of the settings page: [[title, [[action, words], ...]], ...]
static func pages() -> Array:
	take_in()
	var out := []
	var listed := {}
	for group: Array in GROUPS:
		var rows: Array = group[1].filter(func(row: Array) -> bool: return standard.has(row[0]))
		for row: Array in rows:
			listed[row[0]] = true
		if not rows.is_empty():
			out.append([group[0], rows])
	var more := []
	for id: String in standard:
		if not listed.has(id):
			more.append([id, id.capitalize()])
	if not more.is_empty():
		out.append(["More", more])
	return out


static func label_of(id: String) -> String:
	for group: Array in GROUPS:
		for row: Array in group[1]:
			if row[0] == id:
				return row[1]
	return id.capitalize()


## Other actions that the same key sets off in the same place, unless the game itself planned it so.
static func clashes(id: String) -> Array[String]:
	var out: Array[String] = []
	var mine := _codes(InputMap.action_get_events(id))
	for other: String in standard:
		if other == id or not _share_place(id, other):
			continue
		if not chosen.has(id) and not chosen.has(other):
			continue
		for code: String in _codes(InputMap.action_get_events(other)):
			if mine.has(code):
				out.append(other)
				break
	return out


static func _share_place(a: String, b: String) -> bool:
	for place: String in PLACES.get(a, ["world", "ship"]):
		if (PLACES.get(b, ["world", "ship"]) as Array).has(place):
			return true
	return false


static func _codes(events: Array) -> Array:
	return events.map(func(event: InputEvent) -> String: return code_of(event))
