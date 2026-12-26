extends RefCounted

## The journal page about other people: the group, the crew with its store, and who is around to invite.

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const Crafting = preload("res://game/quests/crafting.gd")
const Story = preload("res://game/quests/story.gd")
const Quality = preload("res://game/combat/quality.gd")
const Ventures = preload("res://game/quests/ventures.gd")

static var _panel: Node
static var _built := 0
static var _said_leave := 0


static func build(panel: Node, body: VBoxContainer, player: Node) -> void:
	_panel = panel
	if not Journal.company.changed.is_connected(_on_changed):
		Journal.company.changed.connect(_on_changed)
	var view: Dictionary = Journal.company.view
	_built = _shape(view)
	if view.is_empty():
		_text(body, "Looking for other people.", 13, UiTheme.MUTED)
		return
	var ask: Dictionary = view.invite
	if not ask.is_empty():
		var row := _row(body)
		_text(row, "%s invites you to their %s." % [str(ask.by), "group" if str(ask.kind) == "group" else "company, %s" % str(ask.crew)], 13, UiTheme.ACCENT)
		_wish(row, "Join (F6)", "accept")
		_wish(row, "No, thanks", "decline")
	_group(body, view)
	_crew(body, view, player)
	_around(body, view)


## Health changes all the time and is shown on the screen. The page is only rebuilt for what it shows itself.
static func _shape(view: Dictionary) -> int:
	var plain := view.duplicate(true)
	for row: Dictionary in plain.get("group", []):
		row.erase("hp")
		row.erase("max")
	return hash(plain)


static func _on_changed() -> void:
	if not is_instance_valid(_panel) or not _panel.visible or load("res://scenes/quests/journal_pages.gd").page != "People" or _shape(Journal.company.view) == _built:
		return
	# Not under the fingers of somebody who is typing a name.
	var typing := _panel.get_viewport().gui_get_focus_owner()
	if typing is LineEdit and not (typing as LineEdit).text.is_empty():
		return
	_panel.refresh.call_deferred()


static func _group(body: VBoxContainer, view: Dictionary) -> void:
	var group: Array = view.group
	_text(body, "Group", 15, UiTheme.ACCENT)
	if group.is_empty():
		_text(body, "You play alone. In a group of up to five you see each other's health, and share quest progress, finds and experience within %d metres." % int(Journal.company.REACH), 12, UiTheme.MUTED)
		return
	var leads: bool = str(view.lead) == str(view.me)
	for one: Dictionary in group:
		var row := _row(body)
		var place := "lost the connection" if not bool(one.here) else ("level %d%s" % [int(one.level), "" if bool(one.near) else ", far away"])
		_text(row, "%s%s, %s" % [str(one.name), " (leads)" if str(one.id) == str(view.lead) else "", place], 13, UiTheme.TEXT if bool(one.here) else UiTheme.MUTED)
		if leads and str(one.id) != str(view.me):
			_wish(row, "Remove", "kick", str(one.id))
	var row := _row(body)
	_text(row, "Share a quest with the button next to it on the Quests page.", 12, UiTheme.MUTED)
	_wish(row, "Leave the group", "leave")


static func _crew(body: VBoxContainer, view: Dictionary, player: Node) -> void:
	var crew: Dictionary = view.crew
	if crew.is_empty():
		_text(body, "Company", 15, UiTheme.ACCENT)
		_text(body, "A company lasts longer than an evening. It has a name, ranks, and a store that everybody in it can use from anywhere.", 12, UiTheme.MUTED)
		var row := _row(body)
		var name := LineEdit.new()
		name.placeholder_text = "Name of your company"
		name.max_length = 24
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name)
		row.add_child(_button("Found a company (%d credits)" % Journal.company.CREW_PRICE, func() -> void:
			_ask("crew_new", name.text)
			name.release_focus()
			name.text = ""))
		return
	var rank := int(crew.rank)
	_text(body, "Company: %s" % str(crew.name), 15, UiTheme.ACCENT)
	_text(body, "You are %s. %s." % [str(Journal.company.RANKS[rank]).to_lower(), str(Journal.company.RANK_NOTES[rank])], 12, UiTheme.MUTED)
	var at := Ventures.level(int(crew.renown))
	var next := int(Ventures.LEVELS[at]) if at < Ventures.LEVELS.size() else 0
	_text(body, "Level %d. %s The store holds %d of each material and %d weapons or pieces of armor." % [at, "%d of %d renown for the next." % [int(crew.renown), next] if next > 0 else "%d renown, the highest level." % int(crew.renown), Ventures.store_room(at), Ventures.gear_room(at)], 12, UiTheme.TEXT)
	for goal: String in crew.ventures:
		var line: Array = crew.ventures[goal]
		var done: bool = int(line[0]) >= int(line[1])
		_text(body, "%s %s: %s. %s" % ["✓" if done else "·", str(Ventures.WEEKLY[goal].title), str(Ventures.WEEKLY[goal].text) % int(line[1]), "Done." if done else "%d so far this week." % int(line[0])], 12, UiTheme.OK if done else UiTheme.TEXT)
	for one: Dictionary in crew.members:
		var row := _row(body)
		_text(row, "%s, %s%s" % [str(one.name), str(Journal.company.RANKS[int(one.rank)]).to_lower(), "" if bool(one.here) else ", not here"], 13, UiTheme.TEXT if bool(one.here) else UiTheme.MUTED)
		if str(one.id) == str(view.me):
			continue
		if rank == 0:
			if int(one.rank) > 1:
				_wish(row, "Promote", "crew_rank", str(one.id), int(one.rank) - 1)
			else:
				_wish(row, "Hand over the company", "crew_rank", str(one.id), 0)
			if int(one.rank) < 3:
				_wish(row, "Demote", "crew_rank", str(one.id), int(one.rank) + 1)
		if rank <= 1 and int(one.rank) > rank:
			_wish(row, "Remove", "crew_kick", str(one.id))
	var may: bool = rank <= 2
	var head := _row(body)
	_text(head, "Store. Click something to take it out." if may else "Store. Recruits can put things in.", 13, UiTheme.ACCENT)
	_wish(head, "Put in all materials", "put_all")
	var purse := _row(body)
	_text(purse, "%d credits" % int(crew.credits), 12, UiTheme.TEXT)
	for amount in [100, 500]:
		_wish(purse, "Put in %d" % amount, "put_credits", "", amount)
		var out := _wish(purse, "Take %d" % amount, "take_credits", "", amount)
		out.disabled = not may or int(crew.credits) < amount
	var shelf := _shelf(body)
	var order := Crafting.VALUES.keys()
	var stored := (crew.goods as Dictionary).keys()
	stored.sort_custom(func(a: String, b: String) -> bool:
		var x := order.find(a.get_slice("~", 0))
		var y := order.find(b.get_slice("~", 0))
		return a < b if x == y else x < y)
	for def_id: String in stored: # each variety on its own
		if int(crew.goods.get(def_id, 0)) > 0:
			var many := mini(int(crew.goods[def_id]), 50)
			var out := _wish(shelf, "%s x%d" % [Story.item_name(def_id), int(crew.goods[def_id])], "take", def_id, many)
			out.disabled = not may
			out.tooltip_text = "Take %d into your materials case" % many
	for data: Dictionary in crew.gear:
		var item := ItemInstance.from_dict(data)
		var out := _wish(shelf, Quality.title(item), "take_gear", item.uid)
		out.disabled = not may
		out.tooltip_text = "\n".join(Quality.lines(item))
	if shelf.get_child_count() == 0:
		_text(body, "The shelves are empty.", 12, UiTheme.MUTED)
	var spare: Array = Journal._spare_gear(player)
	if not spare.is_empty():
		_text(body, "Your spare weapons and armor. Click to put one in.", 12, UiTheme.MUTED)
		var mine := _shelf(body)
		for item: ItemInstance in spare:
			_wish(mine, Quality.title(item), "put_gear", item.uid)
	if not (crew.log as Array).is_empty():
		_text(body, "Lately: " + ". ".join(PackedStringArray((crew.log as Array).slice(0, 6))) + ".", 11, UiTheme.MUTED)
	var last := _row(body)
	_text(last, "", 12, UiTheme.MUTED)
	last.add_child(_button("Leave the company", func() -> void:
		# Twice within five seconds, because there is no way back without an invitation.
		if Time.get_ticks_msec() - _said_leave < 5000:
			_ask("crew_leave")
		else:
			_said_leave = Time.get_ticks_msec()
			Journal.notice.emit("info", "Leave the company?", "Press the button again to leave.")))


static func _around(body: VBoxContainer, view: Dictionary) -> void:
	_text(body, "People around", 15, UiTheme.ACCENT)
	if (view.people as Array).is_empty():
		_text(body, "Nobody else is here right now.", 12, UiTheme.MUTED)
	var officer: bool = not (view.crew as Dictionary).is_empty() and int(view.crew.rank) <= 1
	for one: Dictionary in view.people:
		var row := _row(body)
		_text(row, "%s, level %d" % [str(one.name), int(one.level)], 13, UiTheme.TEXT)
		if not bool(one.grouped):
			_wish(row, "Invite to group", "invite", str(one.id))
		if officer and not bool(one.crewed):
			_wish(row, "Invite to company", "crew_invite", str(one.id))


static func _ask(what: String, arg := "", qty := 0) -> void:
	Journal.company.request.rpc_id(1, what, arg, qty)


static func _wish(parent: Node, text: String, what: String, arg := "", qty := 0) -> Button:
	var button := _button(text, func() -> void: _ask(what, arg, qty))
	parent.add_child(button)
	return button


static func _row(body: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	body.add_child(row)
	return row


static func _shelf(body: Node) -> HFlowContainer:
	var shelf := HFlowContainer.new()
	shelf.add_theme_constant_override("h_separation", 6)
	shelf.add_theme_constant_override("v_separation", 4)
	body.add_child(shelf)
	return shelf


static func _text(parent: Node, text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_label(label, size, color)
	parent.add_child(label)
	return label


static func _button(text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	UiTheme.apply_button(button)
	button.pressed.connect(pressed, CONNECT_DEFERRED)
	return button
