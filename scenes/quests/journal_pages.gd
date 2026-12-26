extends RefCounted

## The journal inside the menu on J: quests, codex, standing with the factions, and fabrication.

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const Story = preload("res://game/quests/story.gd")
const Crafting = preload("res://game/quests/crafting.gd")
const Professions = preload("res://game/quests/professions.gd")
const Pursuits = preload("res://game/quests/pursuits.gd")
const Galaxy = preload("res://game/galaxy.gd")
const PeoplePage = preload("res://scenes/quests/people_page.gd")
const Homestead = preload("res://game/quests/homestead.gd")
const Reactions = preload("res://game/combat/reactions.gd")
const TalentIcons = preload("res://scenes/combat/talent_icons.gd")

static var page := "Quests"
## Which part of the Fabrication page is open.
static var part := "Rank"


static func build(panel: Node, body: VBoxContainer, player: Node) -> void:
	var state: Dictionary = Journal.mine
	if state.is_empty():
		_text(body, "Your journal is still loading.", 13, UiTheme.MUTED)
		return
	match page:
		"Goals":
			_goals(panel, body, state, player)
		"People":
			PeoplePage.build(panel, body, player)
		"Codex":
			_codex(body, state)
		"Catalog":
			_catalog(body, state)
		"Standing":
			_standing(body, state)
		"Fabrication":
			_fabrication(panel, body, state, player)
		_:
			_quests(panel, body, state, player)


static func _quests(panel: Node, body: VBoxContainer, state: Dictionary, player: Node) -> void:
	var toggle := CheckButton.new()
	toggle.text = "Hide the tracked quest when nothing changes"
	toggle.button_pressed = bool(Session.quest_autohide)
	toggle.toggled.connect(func(on: bool) -> void: panel.tracker_autohide_changed.emit(on))
	body.add_child(toggle)
	if (state.active as Dictionary).is_empty():
		_text(body, "Nothing on your list. Talk to people or read a contract board.", 13, UiTheme.MUTED)
	for group: Array in [["main", "Main story"], ["side", "Side stories"], ["secret", "Mysteries"], ["contract", "Contracts"]]:
		var shown := false
		for qid: String in state.active:
			var def: Dictionary = Journal.quest_def(state, qid)
			if str(def.get("kind", "")) != str(group[0]):
				continue
			if not shown:
				_text(body, str(group[1]), 13, UiTheme.ACCENT)
				shown = true
			_quest_card(panel, body, state, qid, def, player)
	var done: Array = (state.done as Dictionary).keys()
	if not done.is_empty():
		_text(body, "Finished", 13, UiTheme.ACCENT)
		for qid: String in done:
			if not Story.QUESTS.has(qid):
				continue
			var line := str(Story.QUESTS[qid].title)
			for option: Dictionary in Story.QUESTS[qid].get("options", []):
				if str(option.id) == str(state.done[qid]):
					line += ". You chose: %s" % str(option.label)
			_text(body, "✓ " + line, 12, UiTheme.OK)


static func _quest_card(panel: Node, body: VBoxContainer, state: Dictionary, qid: String, def: Dictionary, player: Node) -> void:
	var card := PanelContainer.new()
	var tracked := str(state.tracked) == qid
	var style := UiTheme.glass_panel_style(0.5)
	if tracked:
		style.border_color = UiTheme.ACCENT
	card.add_theme_stylebox_override("panel", style)
	body.add_child(card)
	var box := VBoxContainer.new()
	card.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var title := _text(head, str(def.title), 14, UiTheme.TEXT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if str(def.kind) == "contract":
		head.add_child(_button("Give up", func() -> void: Journal.request_drop.rpc_id(1, qid)))
	if (Journal.company.view.get("group", []) as Array).size() > 1 and str(def.kind) != "secret":
		head.add_child(_button("Share", func() -> void: Journal.company.request.rpc_id(1, "share", qid, 0)))
	var track := _button("Tracked" if tracked else "Track", func() -> void: Journal.request_track.rpc_id(1, qid))
	track.disabled = tracked
	head.add_child(track)
	var view: Dictionary = Journal.quest_view(qid, player.inventory)
	_text(box, str(view.summary), 12, UiTheme.MUTED)
	for row: Dictionary in view.objectives:
		_text(box, ("%s %s   %d / %d" % ["✓" if row.done else "◆", row.title, row.have, row.need]) if int(row.need) > 1 else "%s %s" % ["✓" if row.done else "◆", row.title], 12, UiTheme.OK if row.done else UiTheme.TEXT)


static func _codex(body: VBoxContainer, state: Dictionary) -> void:
	var landmarks := Story.spots_of("landmark")
	var seen := landmarks.filter(func(id: String) -> bool: return state.found.has(id)).size()
	_text(body, "Records %d of %d.  Landmarks %d of %d.  Echo marks %d of %d.  Hidden caches %d of %d." % [state.codex.size(), Story.CODEX.size(), seen, landmarks.size(), Journal._count_found(state, "echo"), Story.spots_of("echo").size(), Journal._count_found(state, "cache"), Story.spots_of("cache").size()], 12, UiTheme.CYAN)
	if (state.codex as Array).is_empty():
		_text(body, "Read old screens, find landmarks and use your scanner ({scan}). What you learn is kept here.", 13, UiTheme.MUTED)
	_text(body, "Combining effects", 13, UiTheme.ACCENT)
	for line: String in reaction_lines():
		_text(body, line, 12, UiTheme.MUTED)
	for group in ["Relay records", "Memory shards", "Mystery", "People", "Places", "History"]:
		var shown := false
		for id: String in state.codex:
			if not Story.CODEX.has(id) or str(Story.CODEX[id].group) != group:
				continue
			if not shown:
				_text(body, group, 13, UiTheme.ACCENT)
				shown = true
			_text(body, str(Story.CODEX[id].title), 13, UiTheme.TEXT)
			_text(body, str(Story.CODEX[id].text), 12, UiTheme.MUTED)
	var heard := false
	for id: String in Story.spots_of("echo"):
		if state.found.has(id):
			if not heard:
				_text(body, "Echoes", 13, UiTheme.ACCENT)
				heard = true
			_text(body, "%s: %s" % [str(Galaxy.SITES[Story.SPOTS[id].site].name), str(Story.SPOTS[id].text)], 12, UiTheme.MUTED)


## Everything a survey pulse has recorded, page by page. What is still missing is only counted.
static func _catalog(body: VBoxContainer, state: Dictionary) -> void:
	_text(body, "A survey pulse ({scan}) records creatures, plants and places close to you. Relics lie buried on every world: the scanner finds them, digging brings them up, and they can stand on a shelf at home.", 12, UiTheme.MUTED)
	for set_id: String in Homestead.SETS:
		var all: Array = Homestead.members(set_id)
		var have: int = Journal.homestead.have(state, set_id)
		_text(body, "%s  %d of %d%s" % [Homestead.SETS[set_id].title, have, all.size(), "  ✓" if have >= all.size() else ""], 13, UiTheme.OK if have >= all.size() else UiTheme.ACCENT)
		_bar(body, float(have) / maxf(1.0, all.size()), UiTheme.CYAN)
		for id: String in all:
			if (state.catalog as Dictionary).has("%s:%s" % [set_id, id]):
				_text(body, "%s. %s" % [Homestead.entry_name(set_id, id), Homestead.entry_text(set_id, id)], 12, UiTheme.TEXT)
		if set_id == "relics":
			for site: String in Galaxy.SITES:
				var under := Homestead.relics_of(site)
				if not under.is_empty():
					var got := under.filter(func(r: String) -> bool: return (state.catalog as Dictionary).has("relics:" + r)).size()
					_text(body, "· %s: %d of %d" % [Galaxy.SITES[site].name, got, under.size()], 12, UiTheme.OK if got == under.size() else UiTheme.MUTED)


## What happens when one effect meets another on the same enemy. It is the same for every class.
static func reaction_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	for id: String in Reactions.KINDS:
		lines.append("%s: %s" % [str(Reactions.KINDS[id].name).capitalize(), Reactions.KINDS[id].text])
	return lines


static func _standing(body: VBoxContainer, state: Dictionary) -> void:
	_text(body, "Quests and contracts raise your standing. Traders sell more to people they trust. Contracts finished: %d." % int(state.contract_count), 12, UiTheme.MUTED)
	for id: String in Story.FACTIONS:
		var spec: Dictionary = Story.FACTIONS[id]
		var points := int(state.rep.get(id, 0))
		var rank := Story.rep_rank(points)
		var top: bool = rank >= Story.REP_STEPS.size() - 1
		var card := _card(body, spec.color)
		var head := HBoxContainer.new()
		card.add_child(head)
		_text(head, str(spec.name), 16, spec.color)
		_right(head, str(Story.REP_NAMES[rank]), 14, UiTheme.TEXT)
		_text(card, str(spec.note), 12, UiTheme.MUTED)
		# One stretch for every rank, named underneath.
		var track := HBoxContainer.new()
		track.add_theme_constant_override("separation", 4)
		card.add_child(track)
		for step in range(1, Story.REP_STEPS.size()):
			var cell := VBoxContainer.new()
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.add_theme_constant_override("separation", 1)
			track.add_child(cell)
			var low := int(Story.REP_STEPS[step - 1])
			_bar(cell, float(points - low) / float(maxi(1, int(Story.REP_STEPS[step]) - low)), spec.color, 6)
			_text(cell, str(Story.REP_NAMES[step]), 11, spec.color if rank >= step else UiTheme.MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if top:
			var above := points - int(Story.REP_STEPS[rank])
			_text(card, "%d points. The next crate comes in %d." % [points, Journal.HONOR_STEP - above % Journal.HONOR_STEP], 12, UiTheme.TEXT)
			_text(card, "✓ " + str(Story.REP_GIFT[id]), 12, UiTheme.OK)
		else:
			_text(card, "Next, at %d points (you have %d): %s" % [int(Story.REP_STEPS[rank + 1]), points, _lower(str(Story.REP_PERKS[rank + 1]))], 12, UiTheme.TEXT)
		if rank > 0:
			_text(card, "✓ %s" % Story.REP_PERKS[rank], 12, UiTheme.OK)
		for qid: String in Story.QUESTS:
			var trust: Array = Story.QUESTS[qid].get("trust", [])
			if not trust.is_empty() and str(trust[0]) == id and not state.done.has(qid) and not state.active.has(qid):
				var who: String = Journal.who_name(str(Story.QUESTS[qid].giver))
				var offered: bool = Journal.offered(state, qid)
				_text(card, "◆ %s has a private job for you." % who if offered else ("%s has a private job for you once you finish their other work." % who if rank >= int(trust[1]) else "%s has a private job for you once you are %s here." % [who, Story.REP_NAMES[int(trust[1])]]), 12, UiTheme.ACCENT if offered else UiTheme.MUTED)


static func _lower(text: String) -> String:
	return text.left(1).to_lower() + text.substr(1)


static func _fabrication(panel: Node, body: VBoxContainer, state: Dictionary, player: Node) -> void:
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	body.add_child(tabs)
	for title: String in ["Rank", "Gathering", "Materials", "Blueprints"]:
		var tab := _button(title, func() -> void:
			part = title
			panel.refresh())
		tab.custom_minimum_size = Vector2(112, 26)
		UiTheme.mark_tab(tab, title == part)
		tabs.add_child(tab)
	match part:
		"Gathering":
			_professions(panel, body, state, player)
		"Materials":
			_case(panel, body, state)
			_supplies(panel, body, player)
		"Blueprints":
			_blueprints(body, state)
		_:
			_rank(panel, body, state)


static func _rank(panel: Node, body: VBoxContainer, state: Dictionary) -> void:
	var xp := int(state.craft_xp)
	var rank := Crafting.rank(xp)
	var top: bool = rank >= Crafting.RANK_XP.size()
	var card := _card(body, UiTheme.ACCENT)
	var head := HBoxContainer.new()
	card.add_child(head)
	_text(head, str(Crafting.RANK_NAMES[rank - 1]), 20, UiTheme.ACCENT)
	_right(head, "Rank %d of %d" % [rank, Crafting.RANK_XP.size()], 14, UiTheme.TEXT)
	var low := int(Crafting.RANK_XP[rank - 1])
	_bar(card, 1.0 if top else float(xp - low) / float(int(Crafting.RANK_XP[rank]) - low), UiTheme.ACCENT, 8)
	_text(card, "The highest rank there is." if top else "%d / %d to %s" % [xp - low, int(Crafting.RANK_XP[rank]) - low, Crafting.RANK_NAMES[rank]], 12, UiTheme.TEXT)
	_text(card, "Every finished job teaches you something, harder ones more. The first time you make a thing counts four times.", 12, UiTheme.MUTED)
	var perks := GridContainer.new()
	perks.columns = Crafting.PERKS.size()
	perks.add_theme_constant_override("h_separation", 6)
	body.add_child(perks)
	for need: int in Crafting.PERKS:
		var have := rank >= need
		var perk := _card(perks, UiTheme.OK if have else UiTheme.BORDER)
		_text(perk, ("✓ Rank %d" if have else "Rank %d") % need, 12, UiTheme.OK if have else UiTheme.ACCENT)
		_text(perk, str(Crafting.PERKS[need]), 12, UiTheme.TEXT if have else UiTheme.MUTED)
	var mine := str(state.get("calling", ""))
	var ready := rank >= Professions.CALLING_RANK
	_text(body, "Your calling" if ready else "Your calling: choose one of four at rank %d" % Professions.CALLING_RANK, 14, UiTheme.ACCENT)
	var grid := _two(body)
	for id: String in Professions.CALLINGS:
		var calling := _card(grid, UiTheme.OK if id == mine else UiTheme.BORDER)
		_text(calling, str(Professions.CALLINGS[id].title), 14, UiTheme.OK if id == mine else (UiTheme.TEXT if ready else UiTheme.MUTED))
		_text(calling, str(Professions.CALLINGS[id].text), 12, UiTheme.MUTED)
		if id != mine and ready:
			var choose := _button("Choose" if mine.is_empty() else "Change for %d credits" % Professions.CHANGE_PRICE, func() -> void:
				Journal.request_calling.rpc_id(1, id)
				_again(panel))
			choose.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			calling.add_child(choose)


static func _supplies(panel: Node, body: VBoxContainer, player: Node) -> void:
	var titled := false
	var state: Dictionary = Journal.mine
	var meal: String = Journal.homestead.meal_in(state)
	if not meal.is_empty():
		_text(body, "Your last meal was %s: %s. %d min left." % [Homestead.meal(meal).name, Homestead.meal(meal).text, ceili((int(state.meal.until) - Journal.homestead.now()) / 60.0)], 12, UiTheme.OK)
	for def_id: String in ["fuel_cell", "ration_pack"] + Homestead.MEALS.keys().map(func(id: String) -> String: return "meal_" + id):
		var food := def_id.begins_with("meal_")
		var held: int = Journal.held(player, def_id) if food else player.inventory.count_def(def_id)
		if held <= 0:
			continue
		if not titled:
			_text(body, "Ready to use", 14, UiTheme.ACCENT)
			titled = true
		var card := _card(body, UiTheme.BORDER)
		var row := HBoxContainer.new()
		card.add_child(row)
		_text(row, "%s x%d" % [Story.item_name(def_id), held], 14, UiTheme.TEXT)
		_right(row, "Gives %s" % Homestead.meal_text(def_id.trim_prefix("meal_")) if food else ("Adds 25 fuel to your ship" if def_id == "fuel_cell" else "Restores 35 health"), 12, UiTheme.MUTED)
		row.add_child(_button("Eat" if food else "Use", func() -> void:
			Journal.request_use.rpc_id(1, def_id)
			_again(panel)))


static func _blueprints(body: VBoxContainer, state: Dictionary) -> void:
	_text(body, "What you have found stays known. The recipes are on the Crafting page and at the machines.", 12, UiTheme.MUTED)
	var grid := _two(body)
	for id: String in Crafting.BLUEPRINTS:
		var known: bool = state.blueprints.has(id)
		var card := _card(grid, UiTheme.OK if known else Color(UiTheme.BORDER, 0.5))
		var head := HBoxContainer.new()
		card.add_child(head)
		_text(head, str(Crafting.BLUEPRINTS[id].title), 14, UiTheme.TEXT if known else UiTheme.MUTED)
		_right(head, "Known" if known else "Not found", 12, UiTheme.OK if known else UiTheme.MUTED)
		if known:
			var makes := PackedStringArray()
			for row: Dictionary in Crafting.RECIPES:
				if str(row.blueprint) == id:
					makes.append(Story.item_name(str(row.out[0])))
			_text(card, "For %s" % ", ".join(makes), 12, UiTheme.MUTED)
		else:
			_text(card, "Where to look: %s" % Crafting.BLUEPRINTS[id].hint, 12, UiTheme.MUTED)
	_text(body, "Advanced recipes", 14, UiTheme.ACCENT)
	# One heading for each reason, instead of the reason on every card.
	var groups := {"": []}
	for row: Dictionary in Crafting.RECIPES:
		var why: String = Journal.recipe_block(state, str(row.id))
		if not groups.has(why):
			groups[why] = []
		groups[why].append(row)
	for why: String in sorted_reasons(groups.keys()):
		if (groups[why] as Array).is_empty():
			continue
		if not why.is_empty():
			lock_heading(body, why)
		var recipes := _two(body)
		for row: Dictionary in groups[why]:
			var parts := PackedStringArray()
			for entry: Array in row["in"]:
				parts.append("%d %s" % [int(entry[1]), Story.item_name(str(entry[0]))])
			var card := _card(recipes, UiTheme.BORDER if why.is_empty() else Color(UiTheme.BORDER, 0.5))
			var head := HBoxContainer.new()
			card.add_child(head)
			_text(head, Story.item_name(str(row.out[0])), 13, UiTheme.TEXT if why.is_empty() else UiTheme.MUTED)
			_right(head, str(row.station_type).capitalize(), 11, UiTheme.CYAN if why.is_empty() else UiTheme.MUTED)
			_text(card, ", ".join(parts), 12, UiTheme.MUTED)
		fill_row(recipes)


## A grid with fewer cards than columns would stretch them over the whole width.
static func fill_row(grid: GridContainer) -> void:
	while grid.get_child_count() < grid.columns:
		var room := Control.new()
		room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		room.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.add_child(room)


## Nothing in the way first, then the ranks from low to high, then the blueprints.
static func sorted_reasons(reasons: Array) -> Array:
	reasons.sort_custom(func(one: String, two: String) -> bool:
		var prints := one.contains("blueprint")
		return one.naturalnocasecmp_to(two) < 0 if prints == two.contains("blueprint") else not prints)
	return reasons


## Heads the recipes that share a reason from Journal.recipe_block.
static func lock_heading(parent: Node, reason: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.custom_minimum_size.y = 24
	parent.add_child(row)
	var sign := TextureRect.new()
	sign.texture = TalentIcons.picture("lock", 14)
	sign.modulate = UiTheme.MUTED
	sign.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(sign)
	_text(row, reason.replace("Needs fabrication rank", "Unlocks at fabrication rank"), 13, UiTheme.MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Lets the lower edge of a list fade out while there is more below. It hangs on the scroll bar, because a
## container would lay it out as content, and the bar is drawn above the content.
static func fade_edge(scroll: ScrollContainer, tall := 20.0) -> void:
	var bar := scroll.get_v_scroll_bar()
	var fade := Control.new()
	fade.name = "Fade"
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(fade)
	var dark := Color(UiTheme.BG, 0.96)
	fade.draw.connect(func() -> void:
		var clear := Color(dark, 0.0)
		fade.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(fade.size.x, 0), fade.size, Vector2(0, fade.size.y)]), PackedColorArray([clear, clear, dark, dark])))
	var place := func() -> void:
		var wide := scroll.size.x - bar.size.x
		fade.position = Vector2(-wide, bar.size.y - tall)
		fade.size = Vector2(wide, tall)
		fade.visible = wide > 1.0 and bar.value + bar.page < bar.max_value - 1.0
	bar.changed.connect(place)
	bar.value_changed.connect(func(_value: float) -> void: place.call())
	bar.resized.connect(place)
	scroll.resized.connect(place)
	place.call()


static func _goals(panel: Node, body: VBoxContainer, state: Dictionary, player: Node) -> void:
	var goals: Dictionary = state.get("goals", {})
	var sides := _two(body)
	for half: Array in [["daily", "Today", "All three: 1 Echo Prism"], ["weekly", "This week", "All three: 3 Echo Prisms"]]:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sides.add_child(column)
		var head := HBoxContainer.new()
		column.add_child(head)
		_text(head, str(half[1]), 15, UiTheme.ACCENT)
		_right(head, str(half[2]), 12, UiTheme.MUTED)
		var mine: Dictionary = goals.get(half[0], {})
		for id: String in mine:
			var goal := Pursuits.goal(id)
			if goal.is_empty():
				continue
			var have := int(mine[id])
			var need := int(goal.need)
			var done: bool = have >= need
			var pay := Pursuits.reward(id, int(player.level))
			var card := _card(column, UiTheme.OK if done else UiTheme.BORDER)
			var line := HBoxContainer.new()
			card.add_child(line)
			_text(line, str(goal.title), 14, UiTheme.OK if done else UiTheme.TEXT)
			_right(line, "✓ Paid" if done else "%d / %d" % [have, need], 13, UiTheme.OK if done else UiTheme.TEXT)
			_text(card, Pursuits.text(id), 12, UiTheme.MUTED)
			_bar(card, float(have) / float(need), UiTheme.OK if done else UiTheme.ACCENT, 5)
			if not done:
				_text(card, "%d credits   %d XP" % [pay.credits, pay.xp], 12, UiTheme.ACCENT)
	_text(body, "Depth", 15, UiTheme.ACCENT)
	if not Journal.can_tune(state, int(player.level)):
		_text(body, "At level 10, or after the end of the story, you can call anomalies up from deeper down.", 12, UiTheme.MUTED)
		return
	var depth := int(state.get("tune", 0))
	var open := mini(Pursuits.MAX_DEPTH, int(state.get("depth", 0)) + 1)
	_text(body, ("Anomalies you start are ordinary ones. " if depth == 0 else "Anomalies you start come from depth %d and pay %d%% of the usual reward. " % [depth, roundi(Pursuits.pay(depth) * 100.0)]) + "Deeper ones send stronger hostiles and leave a weapon or armor and Echo Prisms. Calm one at your deepest setting to open the next.", 12, UiTheme.TEXT)
	var today: Dictionary = Pursuits.TWISTS[Pursuits.twist()]
	_text(body, "Today they are %s. %s" % [str(today.title).to_lower(), today.text], 12, UiTheme.MUTED)
	var row := HBoxContainer.new()
	body.add_child(row)
	for step: Array in [["Shallower", depth - 1], ["Deeper", depth + 1], ["Deepest open: %d" % open, open]]:
		var button := _button(str(step[0]), func() -> void:
			Journal.request_tune.rpc_id(1, int(step[1]))
			panel.get_tree().create_timer(0.3).timeout.connect(panel.refresh))
		button.disabled = int(step[1]) < 0 or int(step[1]) > open or int(step[1]) == depth
		row.add_child(button)


static func _professions(panel: Node, body: VBoxContainer, state: Dictionary, player: Node) -> void:
	_text(body, "The more you gather of a kind, the more often you get one extra.", 12, UiTheme.MUTED)
	var cards := GridContainer.new()
	cards.columns = 2
	cards.add_theme_constant_override("h_separation", 6)
	body.add_child(cards)
	for skill: String in Professions.MASTERIES:
		var points := int((state.get("mastery", {}) as Dictionary).get(skill, 0))
		var rank := Professions.rank(points)
		var top: bool = rank >= Professions.STEPS.size()
		var low := int(Professions.STEPS[rank - 1])
		var card := _card(cards, UiTheme.BORDER)
		var head := HBoxContainer.new()
		card.add_child(head)
		_text(head, str(Professions.MASTERIES[skill].title), 15, UiTheme.TEXT)
		_right(head, "Rank %d" % rank, 13, UiTheme.OK)
		_bar(card, 1.0 if top else float(points - low) / float(int(Professions.STEPS[rank]) - low), UiTheme.OK, 6)
		_text(card, "The highest rank" if top else "%d / %d to rank %d" % [points, Professions.STEPS[rank], rank + 1], 12, UiTheme.MUTED)
		_text(card, "Extra yield %d%%" % roundi(Professions.extra(rank) * 100.0), 12, UiTheme.TEXT)
		var kinds := (Professions.MASTERIES[skill].items as Array).map(func(def_id: String) -> String: return Story.item_name(def_id))
		_text(card, ", ".join(PackedStringArray(kinds)), 11, UiTheme.MUTED)
	var found := int((state.get("mastery", {}) as Dictionary).get(Professions.PROSPECTING, 0))
	var level := Professions.rank(found)
	var last: bool = level >= Professions.STEPS.size()
	var under := int(Professions.STEPS[level - 1])
	var seeker := _card(cards, UiTheme.BORDER)
	var title := HBoxContainer.new()
	seeker.add_child(title)
	_text(title, "Prospecting", 15, UiTheme.TEXT)
	_right(title, "Rank %d" % level, 13, UiTheme.OK)
	_bar(seeker, 1.0 if last else float(found - under) / float(int(Professions.STEPS[level]) - under), UiTheme.OK, 6)
	_text(seeker, "The highest rank" if last else "%d / %d to rank %d" % [found, Professions.STEPS[level], level + 1], 12, UiTheme.MUTED)
	_text(seeker, "Your scanner ({scan}) reaches %d metres" % roundi(Journal.prospecting.reach_at(level, player.inventory)), 12, UiTheme.TEXT)
	_text(seeker, "%d varieties sampled" % (state.get("assays", []) as Array).size(), 11, UiTheme.MUTED)
	var prisms: int = player.inventory.count_def(Professions.PRISM)
	var prism := _card(body, Color(0.72, 0.52, 1.0))
	var row := HBoxContainer.new()
	prism.add_child(row)
	_text(row, "Echo Prisms", 15, Color(0.78, 0.64, 1.0))
	_right(row, "You carry %d" % prisms, 13, UiTheme.TEXT)
	_text(prism, "One turns up now and then while you gather. Spent on a weapon or armor, it makes the piece Refined or better.", 12, UiTheme.MUTED)
	var use := CheckButton.new()
	use.text = "Spend one whenever I make a weapon or armor"
	use.focus_mode = Control.FOCUS_NONE
	use.set_pressed_no_signal(bool(state.get("prism", false)))
	use.toggled.connect(func(_on: bool) -> void:
		Journal.request_calling.rpc_id(1, "prism")
		_again(panel))
	prism.add_child(use)


## The materials case: what is inside, how much fits, and a way in and out.
static func _case(panel: Node, body: VBoxContainer, state: Dictionary) -> void:
	var inside: Dictionary = state.get("case", {})
	var head := HBoxContainer.new()
	body.add_child(head)
	_text(head, "Materials case", 15, UiTheme.ACCENT)
	_right(head, "Holds %d of each" % Journal.case_room(state), 13, UiTheme.TEXT)
	head.add_child(_button("Store all from my bag", func() -> void:
		Journal.request_case.rpc_id(1, "stow", "")
		_again(panel)))
	_text(body, "Machines and people who ask for materials take from it, so your bag stays free. It grows with your rank. Click a material to take a stack out.", 12, UiTheme.MUTED)
	var held := inside.keys().filter(func(def_id: String) -> bool: return int(inside.get(def_id, 0)) > 0)
	if held.is_empty():
		_text(body, "The case is empty.", 13, UiTheme.TEXT)
		return
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	body.add_child(grid)
	for def_id: String in held:
		var out := _button("%s   %d" % [Story.item_name(def_id), int(inside[def_id])], func() -> void:
			Journal.request_case.rpc_id(1, "take", def_id)
			_again(panel))
		out.custom_minimum_size.y = 30
		var def: ItemDef = Items.catalog().get_def(def_id)
		if def != null:
			out.icon = IconRegistry.texture_for_item(def)
			out.add_theme_constant_override("icon_max_width", 22)
		out.tooltip_text = "Take a stack back into your bag"
		grid.add_child(out)


## The answer of the server takes a moment, then the page shows it.
static func _again(panel: Node) -> void:
	panel.get_tree().create_timer(0.3).timeout.connect(panel.refresh)


## A framed box that takes its share of the width.
static func _card(parent: Node, edge: Color) -> VBoxContainer:
	var card := PanelContainer.new()
	var style := UiTheme.glass_panel_style(0.5)
	style.border_color = Color(edge, 0.7)
	style.set_content_margin_all(8)
	card.add_theme_stylebox_override("panel", style)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	card.add_child(box)
	return box


static func _two(parent: Node) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	parent.add_child(grid)
	return grid


## A word at the end of a line.
static func _right(parent: Node, text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.apply_label(label, size, color)
	parent.add_child(label)
	return label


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
	# After the click is dealt with, because most buttons rebuild the page they are on.
	button.pressed.connect(pressed, CONNECT_DEFERRED)
	return button


static func _bar(parent: Node, share: float, color: Color, tall := 8) -> void:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, tall)
	bar.add_theme_font_size_override("font_size", 1)
	bar.max_value = 1.0
	bar.step = 0.001
	bar.value = clampf(share, 0.0, 1.0)
	UiTheme.apply_bar(bar, color)
	parent.add_child(bar)
