extends "res://tests/newcomer.gd"

## Pictures of every window of the game, for somebody who judges the looks. Run through tests/windows_look.sh.

var _done := {}


## Presses each button with exactly this text and takes a picture.
func tabs(prefix: String, names: Array) -> void:
	for words: String in names:
		var found: Button
		for each: Button in root.find_children("*", "Button", true, false):
			if each.is_visible_in_tree() and each.text == words:
				found = each
		if found == null:
			say("no button '%s' in %s" % [words, prefix])
			continue
		found.pressed.emit()
		await wait(0.7)
		await shot("%s_%s" % [prefix, words.to_lower().replace(" ", "_").replace("'", "")])


## Says which buttons a window offers, so that no page is forgotten.
func buttons(label: String) -> void:
	var words := []
	for each: Button in root.find_children("*", "Button", true, false):
		if each.is_visible_in_tree() and not each.text.is_empty():
			words.append(each.text)
	say("%s offers %s" % [label, words.slice(0, 40)])


func part_windows() -> void:
	await wait(3.0)
	await shot("hud_ship")
	await press("inventory")
	await wait(1.2)
	buttons("bag")
	await shot("bag")
	await press("inventory")
	for key: String in ["quests", "skills", "craft_menu", "class_menu"]:
		await press(key)
		await wait(1.0)
		buttons(key)
		await shot(key)
		if key == "class_menu":
			await tabs("class", ["Talents", "Gear"])
		elif not _done.has("pages"):
			_done.pages = true
			await tabs("journal", ["Quests", "Goals", "People", "Codex", "Catalog", "Standing", "Fabrication", "Gathering", "Materials", "Blueprints", "Crafting", "Workbench", "Fabricator", "Settlement"])
		await press("ui_cancel")
		await wait(0.4)
	await press("ui_cancel")
	await wait(0.6)
	await shot("escape")
	buttons("escape")
	if me._menu.has_method("_show_tab"):
		me._menu._show_tab("Character")
		await wait(0.6)
		await shot("menu_character")
		for tab: String in me._menu._tab_buttons:
			me._menu._show_tab(tab)
			await wait(0.6)
			await shot("menu_" + tab.to_lower())
	for i in 3:
		if me._menu.open:
			await press("ui_cancel")
			await wait(0.3)
	await press("chat")
	await wait(0.4)
	await shot("chat")
	me._chat._entry.text_submitted.emit("hello")
	await press("build")
	await wait(1.0)
	buttons("build")
	await shot("build")
	for i in 2:
		me._build.step_category(1)
		me._build.cycle(1)
		await wait(0.6)
		await shot("build_%d" % i)
	await press("build")


func part_ashore() -> void:
	var lock := find_prop("Ship_%d/Airlock" % int(mine().slot)) as Node3D
	await walk_to(lock.global_position + Vector3(0, 0, -2.0), 20.0)
	look(PI, 0.0)
	await wait(0.6)
	await shot("prompt")
	await press("interact")
	await wait(3.0)
	await shot("hud_valley")
	if await talk_to("quartermaster"):
		await wait(0.6)
		await shot("talk")
		buttons("talk")
	await leave_talk()
	await use_spot("ontract", Vector2(6.4, 91.0), Vector2(6.4, 93.0))
	await wait(1.0)
	buttons("board")
	await shot("board")
	await press("ui_cancel")
	var desk := find_prop("Terminal_industria") as Node3D
	if desk != null:
		await use_desk(desk)
		buttons("shop")
		await shot("shop")
		await tabs("shop", ["Supplies", "Upgrades", "Crew", "Ships", "Hulls", "Rooms", "Paint"])
		await press("ui_cancel")
		await wait(0.4)
	await press("trade")
	await wait(0.6)
	await shot("trade")
	await press("ui_cancel")
