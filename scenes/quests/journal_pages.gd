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

static var page := "Quests"


static func build(panel: Node, body: VBoxContainer, player: Node) -> void:
	var row := HBoxContainer.new()
	body.add_child(row)
	for name in ["Quests", "Goals", "People", "Codex", "Catalog", "Standing", "Fabrication"]:
		var tab := _button(name, func() -> void:
			page = name
			panel.refresh())
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if name == page:
			tab.add_theme_color_override("font_color", UiTheme.ACCENT)
		row.add_child(tab)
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
		_text(box, "%s %s  %d/%d" % ["✓" if row.done else "·", row.title, row.have, row.need], 12, UiTheme.OK if row.done else UiTheme.TEXT)


static func _codex(body: VBoxContainer, state: Dictionary) -> void:
	var landmarks := Story.spots_of("landmark")
	var seen := landmarks.filter(func(id: String) -> bool: return state.found.has(id)).size()
	_text(body, "Records %d of %d.  Landmarks %d of %d.  Echo marks %d of %d.  Hidden caches %d of %d." % [state.codex.size(), Story.CODEX.size(), seen, landmarks.size(), Journal._count_found(state, "echo"), Story.spots_of("echo").size(), Journal._count_found(state, "cache"), Story.spots_of("cache").size()], 12, UiTheme.CYAN)
	if (state.codex as Array).is_empty():
		_text(body, "Read old screens, find landmarks and use your scanner ({scan}). What you learn is kept here.", 13, UiTheme.MUTED)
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


static func _standing(body: VBoxContainer, state: Dictionary) -> void:
	_text(body, "Quests and contracts raise your standing. Traders sell more to people they trust. Contracts finished: %d." % int(state.contract_count), 12, UiTheme.MUTED)
	for id: String in Story.FACTIONS:
		var spec: Dictionary = Story.FACTIONS[id]
		var points := int(state.rep.get(id, 0))
		var rank := Story.rep_rank(points)
		var top: bool = rank >= Story.REP_STEPS.size() - 1
		var low := int(Story.REP_STEPS[rank])
		var high := int(Story.REP_STEPS[rank]) + 1 if top else int(Story.REP_STEPS[rank + 1])
		_text(body, "%s: %s" % [spec.name, Story.REP_NAMES[rank]], 15, spec.color)
		_text(body, str(spec.note), 12, UiTheme.MUTED)
		_bar(body, 1.0 if top else float(points - low) / float(high - low), spec.color)
		_text(body, "%d points. The next crate comes in %d." % [points, Journal.HONOR_STEP - (points - low) % Journal.HONOR_STEP] if top else "%d of %d points to %s" % [points, high, Story.REP_NAMES[rank + 1]], 11, UiTheme.MUTED)
		if rank > 0:
			_text(body, "✓ %s." % Story.REP_PERKS[rank], 12, UiTheme.OK)
		if top:
			_text(body, "✓ " + str(Story.REP_GIFT[id]), 12, UiTheme.OK)
		else:
			_text(body, "· %s: %s." % [Story.REP_NAMES[rank + 1], Story.REP_PERKS[rank + 1]], 12, UiTheme.MUTED)
		for qid: String in Story.QUESTS:
			var trust: Array = Story.QUESTS[qid].get("trust", [])
			if not trust.is_empty() and str(trust[0]) == id and not state.done.has(qid) and not state.active.has(qid):
				_text(body, "%s has a private job for you." % Journal.who_name(str(Story.QUESTS[qid].giver)) if Journal.offered(state, qid) else "%s keeps a private job for people they trust and have worked with." % Journal.who_name(str(Story.QUESTS[qid].giver)), 12, UiTheme.ACCENT if Journal.offered(state, qid) else UiTheme.MUTED)


static func _fabrication(panel: Node, body: VBoxContainer, state: Dictionary, player: Node) -> void:
	var xp := int(state.craft_xp)
	var rank := Crafting.rank(xp)
	var top: bool = rank >= Crafting.RANK_XP.size()
	_text(body, "Fabrication rank %d: %s" % [rank, Crafting.RANK_NAMES[rank - 1]], 15, UiTheme.ACCENT)
	var low := int(Crafting.RANK_XP[rank - 1])
	_bar(body, 1.0 if top else float(xp - low) / float(int(Crafting.RANK_XP[rank]) - low), UiTheme.ACCENT)
	_text(body, "Every finished job teaches you something. Harder recipes teach more, and the first time you make a thing teaches four times as much.", 12, UiTheme.MUTED)
	for need: int in Crafting.PERKS:
		_text(body, "%s Rank %d: %s" % ["✓" if rank >= need else "·", need, Crafting.PERKS[need]], 12, UiTheme.OK if rank >= need else UiTheme.MUTED)
	var meal: String = Journal.homestead.meal_in(state)
	if not meal.is_empty():
		_text(body, "Your last meal was %s: %s. %d min left." % [Homestead.meal(meal).name, Homestead.meal(meal).text, ceili((int(state.meal.until) - Journal.homestead.now()) / 60.0)], 12, UiTheme.OK)
	var supplies := false
	for def_id: String in ["fuel_cell", "ration_pack"] + Homestead.MEALS.keys().map(func(id: String) -> String: return "meal_" + id):
		var held: int = Journal.held(player, def_id) if def_id.begins_with("meal_") else player.inventory.count_def(def_id)
		if held <= 0:
			continue
		if not supplies:
			_text(body, "Supplies", 13, UiTheme.ACCENT)
			supplies = true
		var row := HBoxContainer.new()
		body.add_child(row)
		var label := _text(row, "%s x%d. %s" % [Story.item_name(def_id), held, {"fuel_cell": "Adds 25 fuel to your ship.", "ration_pack": "Restores 35 health."}.get(def_id, "Gives %s." % Homestead.meal_text(def_id.trim_prefix("meal_")) if def_id.begins_with("meal_") else "")], 12, UiTheme.TEXT)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(_button("Eat" if def_id.begins_with("meal_") else "Use", func() -> void:
			Journal.request_use.rpc_id(1, def_id)
			panel.get_tree().create_timer(0.3).timeout.connect(panel.refresh)))
	_case(panel, body, state)
	_professions(panel, body, state, player)
	_text(body, "Blueprints", 13, UiTheme.ACCENT)
	for id: String in Crafting.BLUEPRINTS:
		var known: bool = state.blueprints.has(id)
		_text(body, "%s %s%s" % ["✓" if known else "·", Crafting.BLUEPRINTS[id].title, "" if known else ". Source: %s" % Crafting.BLUEPRINTS[id].hint], 12, UiTheme.OK if known else UiTheme.MUTED)
	_text(body, "Advanced recipes", 13, UiTheme.ACCENT)
	for row: Dictionary in Crafting.RECIPES:
		var why: String = Journal.recipe_block(state, str(row.id))
		var parts := PackedStringArray()
		for entry: Array in row["in"]:
			parts.append("%d %s" % [int(entry[1]), Story.item_name(str(entry[0]))])
		_text(body, "%s  (%s: %s)%s" % [Story.item_name(str(row.out[0])), str(row.station_type).capitalize(), ", ".join(parts), "" if why.is_empty() else "  " + why], 12, UiTheme.TEXT if why.is_empty() else UiTheme.MUTED)


static func _goals(panel: Node, body: VBoxContainer, state: Dictionary, player: Node) -> void:
	var goals: Dictionary = state.get("goals", {})
	for part: Array in [["daily", "Today", "Finish all three for an Echo Prism."], ["weekly", "This week", "Finish all three for three Echo Prisms."]]:
		_text(body, "%s. %s" % [part[1], part[2]], 13, UiTheme.ACCENT)
		var mine: Dictionary = goals.get(part[0], {})
		for id: String in mine:
			var goal := Pursuits.goal(id)
			if goal.is_empty():
				continue
			var have := int(mine[id])
			var done: bool = have >= int(goal.need)
			var pay := Pursuits.reward(id, int(player.level))
			_text(body, "%s %s: %s. %s" % ["✓" if done else "·", goal.title, Pursuits.text(id), "Paid." if done else "%d of %d. Pays %d credits and %d XP." % [have, int(goal.need), pay.credits, pay.xp]], 12, UiTheme.OK if done else UiTheme.TEXT)
			_bar(body, float(have) / float(int(goal.need)), UiTheme.OK if done else UiTheme.ACCENT)
	_text(body, "Depth", 13, UiTheme.ACCENT)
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
	var again := func() -> void: panel.get_tree().create_timer(0.3).timeout.connect(panel.refresh)
	_text(body, "Gathering", 13, UiTheme.ACCENT)
	for skill: String in Professions.MASTERIES:
		var points := int((state.get("mastery", {}) as Dictionary).get(skill, 0))
		var rank := Professions.rank(points)
		var top: bool = rank >= Professions.STEPS.size()
		_text(body, "%s rank %d. %d%% chance of one more each time.%s" % [Professions.MASTERIES[skill].title, rank, roundi(Professions.extra(rank) * 100.0), "" if top else " Next rank at %d, you have %d." % [Professions.STEPS[rank], points]], 12, UiTheme.TEXT)
		_bar(body, 1.0 if top else float(points - int(Professions.STEPS[rank - 1])) / float(int(Professions.STEPS[rank]) - int(Professions.STEPS[rank - 1])), UiTheme.OK)
	var found := int((state.get("mastery", {}) as Dictionary).get(Professions.PROSPECTING, 0))
	var level := Professions.rank(found)
	var last: bool = level >= Professions.STEPS.size()
	_text(body, "Prospecting rank %d. Your scanner ({scan}) reaches %d metres.%s %d varieties sampled." % [level, roundi(Journal.prospecting.reach_at(level, player.inventory)), "" if last else " Next rank at %d, you have %d." % [Professions.STEPS[level], found], (state.get("assays", []) as Array).size()], 12, UiTheme.TEXT)
	_bar(body, 1.0 if last else float(found - int(Professions.STEPS[level - 1])) / float(int(Professions.STEPS[level]) - int(Professions.STEPS[level - 1])), UiTheme.OK)
	var prisms: int = player.inventory.count_def(Professions.PRISM)
	var row := HBoxContainer.new()
	body.add_child(row)
	_text(row, "Echo Prisms: %d. One turns up now and then while you gather. Used on a weapon or armor, it makes the piece Refined or better." % prisms, 12, UiTheme.TEXT)
	row.add_child(_button("Use them: %s" % ("yes" if bool(state.get("prism", false)) else "no"), func() -> void:
		Journal.request_calling.rpc_id(1, "prism")
		again.call()))
	var mine := str(state.get("calling", ""))
	var ready := Crafting.rank(int(state.craft_xp)) >= Professions.CALLING_RANK
	_text(body, "Your calling" if ready else "Your calling. Choose one at fabrication rank %d." % Professions.CALLING_RANK, 13, UiTheme.ACCENT)
	for id: String in Professions.CALLINGS:
		var line := HBoxContainer.new()
		body.add_child(line)
		_text(line, "%s: %s" % [Professions.CALLINGS[id].title, Professions.CALLINGS[id].text], 12, UiTheme.OK if id == mine else (UiTheme.TEXT if ready else UiTheme.MUTED))
		if id != mine and ready:
			line.add_child(_button("Choose" if mine.is_empty() else "Change (%d credits)" % Professions.CHANGE_PRICE, func() -> void:
				Journal.request_calling.rpc_id(1, id)
				again.call()))


## The materials case: what is inside, how much fits, and a way in and out.
static func _case(panel: Node, body: VBoxContainer, state: Dictionary) -> void:
	var inside: Dictionary = state.get("case", {})
	var again := func() -> void: panel.get_tree().create_timer(0.3).timeout.connect(panel.refresh)
	var head := HBoxContainer.new()
	body.add_child(head)
	_text(head, "Materials case. Holds %d of each material, and more with every rank. Machines and people who ask for materials take from it." % Journal.case_room(state), 12, UiTheme.ACCENT)
	head.add_child(_button("Store all", func() -> void:
		Journal.request_case.rpc_id(1, "stow", "")
		again.call()))
	if inside.is_empty():
		_text(body, "Empty.", 12, UiTheme.MUTED)
		return
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	body.add_child(grid)
	for def_id: String in inside:
		if int(inside.get(def_id, 0)) > 0:
			var out := _button("%s x%d" % [Story.item_name(def_id), int(inside[def_id])], func() -> void:
				Journal.request_case.rpc_id(1, "take", def_id)
				again.call())
			out.tooltip_text = "Take a stack back into your bag"
			grid.add_child(out)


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


static func _bar(parent: Node, share: float, color: Color) -> void:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 8)
	bar.max_value = 1.0
	bar.step = 0.001
	bar.value = clampf(share, 0.0, 1.0)
	UiTheme.apply_bar(bar, color)
	parent.add_child(bar)
