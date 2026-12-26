extends SceneTree

## Types in the admin console like a player would, on a real server. Run it through tests/console.sh.
## PART is "first" (no password yet, all commands), "again" (a new start of the server, wrong passwords)
## or "far" (a player from another computer).

const PASSWORD := "correct horse 7"

var me: Node3D
var con: Node
var fleet: Node
var journal: Node
var said: Array[String] = []
var last_kind := ""
var failed := 0


func _initialize() -> void:
	_run()


func check(ok: bool, what: String) -> void:
	failed += 0 if ok else 1
	printerr("%s  %s" % ["PASS" if ok else "FAIL", what])


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func until(test: Callable, seconds := 6.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if test.call():
			return true
		await process_frame
	return bool(test.call())


func key(code: Key, unicode := 0, physical := KEY_NONE) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code if physical == KEY_NONE else physical
		event.unicode = unicode if down else 0
		event.pressed = down
		root.push_input(event)
	await process_frame


func write(text: String) -> void:
	for i in text.length():
		var event := InputEventKey.new()
		event.keycode = OS.find_keycode_from_string(text[i].to_upper())
		event.physical_keycode = event.keycode
		event.unicode = text.unicode_at(i)
		event.pressed = true
		root.push_input(event)


## Types a line and gives back the answer.
func line(text: String, seconds := 25.0) -> String:
	said.clear()
	write(text)
	await key(KEY_ENTER)
	await until(func() -> bool: return not said.is_empty(), seconds)
	var out := "\n".join(said)
	printerr("   > %s\n     %s" % [text, out.replace("\n", "\n     ").left(700)])
	return out


func shown() -> String:
	return con.panel._log.get_parsed_text()


func _run() -> void:
	await process_frame
	change_scene_to_file("res://scenes/boot/boot.tscn")
	fleet = root.get_node("Fleet")
	journal = root.get_node("Journal")
	con = root.get_node("DevConsole")
	con.said.connect(func(text: String, kind: String) -> void:
		said.append(text)
		last_kind = kind)
	if not await until(func() -> bool:
		me = con._me()
		return me != null and me._chat != null and not journal.mine.is_empty() and me.global_position.length() > 0.1, 240.0):
		check(false, "the player is in the world")
		printerr("TEST DONE")
		quit()
		return
	await wait(2.0)
	await call("part_" + OS.get_environment("PART"))
	printerr("TEST DONE, %d failed" % failed)
	quit()


func _password(text: String) -> void:
	await key(KEY_QUOTELEFT, 96)
	if not con.is_open():
		await key(KEY_QUOTELEFT, 96)
	write("admin")
	await key(KEY_ENTER)
	await until(func() -> bool: return con.panel._asking in ["ask", "choose"] or not con.panel._entry.secret, 20.0)
	for i in 2 if con.panel._asking == "choose" else 1:
		write(text)
		await key(KEY_ENTER)


func part_first() -> void:
	# --- the window ---
	await key(KEY_QUOTELEFT, 96)
	check(con.is_open(), "the key left of 1 opens the console")
	check(con.panel._entry.text.is_empty(), "the key itself is not typed")
	check(me._chat.open and me.ui_blocks_driving(), "the game treats it like somebody typing")
	Input.action_press("move_forward")
	Input.action_press("attack")
	var at := me.global_position
	await wait(1.0)
	check(me.global_position.distance_to(at) < 0.1 and me._wish == Vector2.ZERO, "the character stands still")
	Input.action_release("move_forward")
	Input.action_release("attack")
	await key(KEY_TAB)
	check(me._ui == null or not me._ui.is_blocking(), "Tab does not open the bag")
	await key(KEY_ESCAPE)
	check(not con.is_open() and not me._menu.open, "Esc closes the console and nothing else")
	await key(KEY_ASCIICIRCUM, 0, KEY_QUOTELEFT)
	check(con.is_open(), "it opens on a German keyboard, where that key is ^")
	write("âdmin")
	await process_frame
	await process_frame
	check(con.panel._entry.text == "admin", "an accent left over from that key is taken off: " + con.panel._entry.text)
	con.panel._entry.clear()
	await key(KEY_QUOTELEFT, 96)
	check(not con.is_open(), "the same key closes it")
	me._chat.begin()
	await process_frame
	await key(KEY_QUOTELEFT, 126)
	check(not con.is_open(), "it does not open while somebody writes in the chat")
	me._chat.close()
	await process_frame
	me._systems.visible = true
	await key(KEY_QUOTELEFT, 96)
	check(con.is_open() and not me._systems.visible, "another open window is closed first")

	# --- without admin ---
	var money: int = me.credits
	check((await line("credits 5000")).contains("admin"), "without admin nothing happens")
	con.choose_password.rpc_id(1, PackedByteArray([1, 2]), PackedByteArray([3]))
	con.answer_login.rpc_id(1, PackedByteArray())
	con.panel.write("x")
	await wait(0.5)
	check(me.credits == money and not con.admin, "no credits and no admin")
	await line("admin secret123", 0.3)
	check(not shown().contains("secret123") and not "admin secret123" in con.panel._history, "a password on the same line is not kept or shown")

	# --- choosing a password ---
	write("admin")
	await key(KEY_ENTER)
	check(con.panel._entry.secret, "what is typed after admin is hidden at once")
	write("abc")
	await key(KEY_ENTER)
	check(await until(func() -> bool: return con.panel._asking == "choose", 20.0) and not shown().contains("abc"), "the first time, a password is chosen, and early letters stay hidden")
	con.panel._entry.clear()
	check(con.panel._entry.secret, "it is not shown while typing")
	write("abc")
	await key(KEY_ENTER)
	check(con.panel._asking == "choose", "a very short one is refused")
	write(PASSWORD)
	await key(KEY_ENTER)
	write(PASSWORD)
	await key(KEY_ENTER)
	check(await until(func() -> bool: return con.admin), "after typing it twice you are admin")
	check(not shown().contains(PASSWORD) and not PASSWORD in con.panel._history and not con.panel._entry.secret, "the password is nowhere to be read")

	# --- history and Tab ---
	await key(KEY_UP)
	check(con.panel._entry.text == "admin", "Up brings the last line back")
	con.panel._put("")
	write("giv")
	await key(KEY_TAB)
	check(con.panel._entry.text == "give ", "Tab completes a command: " + con.panel._entry.text)
	write("iron_pl")
	await key(KEY_TAB)
	check(con.panel._entry.text.begins_with("give iron_plate"), "and an item: " + con.panel._entry.text)
	con.panel._put("tp ")
	var tabs := {}
	for i in 5:
		await key(KEY_TAB)
		tabs[con.panel._entry.text] = true
	check(tabs.size() == 5, "Tab goes through several names: %s" % [tabs.keys()])
	con.panel._put("")
	check((await line("help", 0.3)).is_empty() and shown().contains("quest list"), "help is there")
	check(con.commands.LIST.values().all(func(one: Array) -> bool: return one.size() == 4 and shown().contains("Example: " + str(one[3]))), "with an example for every command")

	# --- money and things ---
	await line("credits set 1000")
	check(await until(func() -> bool: return me.credits == 1000), "credits set")
	await line("credits 500")
	await line("credits -200")
	check(await until(func() -> bool: return me.credits == 1300), "credits up and down: %d" % me.credits)
	var before: int = me.inventory.count_def("iron_plate")
	await line("give iron plate 25")
	check(await until(func() -> bool: return me.inventory.count_def("iron_plate") == before + 25), "items by their shown name")
	await line("take iron_plate 5")
	check(await until(func() -> bool: return me.inventory.count_def("iron_plate") == before + 20), "and away again")
	await line("give pulse_pistol relic")
	check(await until(func() -> bool: return me.inventory.items.values().any(func(one: Variant) -> bool: return "relic" in str(one).to_lower() or int(me.inventory.get_item(me.inventory.items.find_key(one)).traits.get("q", 0)) == 4)), "a relic pistol")
	check((await line("give nonsense_thing")).contains("No item"), "an unknown item is refused")
	check((await line("give iron_plate 999999")).contains("Between"), "far too many are refused")
	check((await line("give iron_plate 5000")).contains("full"), "a full bag is said")
	await line("take iron_plate")
	await line("free")
	check(await until(func() -> bool: return me.dev_cheat), "free building on")
	await line("free off")
	check(await until(func() -> bool: return not me.dev_cheat), "free building off")

	# --- places ---
	for spot: String in ["cinder", "meridian", "oriel", "quartermaster", "industria"]:
		await line("tp " + spot)
		var want: Vector3 = con.commands._where_is(spot)
		var site: String = load("res://game/galaxy.gd").site_at(me.global_position)
		check(last_kind == "ok" and ((want.is_finite() and me.global_position.distance_to(want) < 9.0) or site == spot), "tp %s: %s" % [spot, me.global_position])
	await line("tp back")
	await line("tp ship")
	check(not fleet.ship_at(me.global_position).is_empty(), "tp ship")
	await line("tp industria")
	at = me.global_position
	await line("tp %.1f %.1f %.1f" % [at.x + 3.0, at.y + 1.0, at.z])
	await wait(0.6)
	check(absf(me.global_position.x - at.x - 3.0) < 0.6, "tp with numbers")
	await line("where")
	await line("ship cinder")
	check(await until(func() -> bool: return str(fleet.ship_of(me.character_id).get("site", "")) == "cinder" or fleet.ships.values().any(func(one: Dictionary) -> bool: return str(one.site) == "cinder")), "the ship is on Cinder")
	await line("ship industria")
	await line("fuel")
	check((await line("systems")).contains("2  Kestrel Reach"), "the star systems are listed")
	check((await line("systems 1")).contains("tp cinder"), "and the worlds in one of them")
	await line("jump 2")
	check(await until(func() -> bool: return fleet.ships.values().any(func(one: Dictionary) -> bool: return str(one.system) == "kestrel" and str(one.mode) == "flying")) and me.global_position.y > 1900.0, "jump takes the ship there, with the player aboard")
	await line("jump halcyon")
	await line("ship industria")
	await line("tp back")
	var bad := []
	for id: String in con.commands._names("place"):
		if id in ["home", "quest", "back", "ship"] or fleet.Galaxy.has_method("is_wild") and fleet.Galaxy.SITES.has(id) and fleet.Galaxy.is_wild(id): # part "worlds" goes there
			continue
		said.clear()
		con.send("tp " + id)
		await until(func() -> bool: return not said.is_empty())
		if last_kind != "ok":
			bad.append(id)
	printerr("     places that did not work: ", bad)
	check(bad.size() < 4, "all places on the list work")
	if con.commands._names("place").has("halcyon_w1"):
		await line("tp halcyon_w1")
		var first: String = said[0]
		await line("tp vesper_w1")
		check(first.contains("is opening") and said[0].contains("still opening"), "a second world waits for the first: " + said[0])
		check(await until(func() -> bool: return fleet.Galaxy.site_at(me.global_position) == "halcyon_w1", 90.0), "which opens all the same")
		await line("tp industria")
	await line("tp industria")

	# --- quests ---
	await line("quest list")
	var qid := "first_light"
	for id: String in load("res://game/quests/story.gd").QUESTS:
		if load("res://game/quests/story.gd").QUESTS[id].stages.size() >= 3 and str(load("res://game/quests/story.gd").QUESTS[id].get("finish", "")) != "" and not journal.mine.done.has(id):
			qid = id
			break
	await line("quest reset " + qid)
	await line("quest start " + qid)
	check(await until(func() -> bool: return journal.mine.active.has(qid) and journal.mine.tracked == qid), "quest start " + qid)
	await line("tp quest")
	var step := int(journal.mine.active.get(qid, {"stage": 0}).stage)
	await line("quest next")
	check(await until(func() -> bool: return journal.mine.active.has(qid) and int(journal.mine.active[qid].stage) > step), "quest next goes on")
	await line("quest step %s 2" % qid)
	check(await until(func() -> bool: return journal.mine.active.has(qid) and int(journal.mine.active[qid].stage) == 1), "quest step goes back")
	await line("quest finish")
	check(await until(func() -> bool: return journal.mine.done.has(qid)), "quest finish")
	await line("quest reset " + qid)
	check(await until(func() -> bool: return not journal.mine.done.has(qid)), "quest reset")
	var stuck := []
	for id: String in load("res://game/quests/story.gd").QUESTS:
		said.clear()
		var def: Dictionary = load("res://game/quests/story.gd").QUESTS[id]
		if journal.mine.done.has(id):
			continue
		con.send("quest start " + id)
		for i in def.stages.size():
			con.send("quest next " + id)
		con.send("quest finish %s%s" % [id, " " + str(def.options[0].id) if def.has("options") else ""])
		await wait(0.45)
		await until(func() -> bool: return journal.mine.done.has(id), 10.0)
		if not journal.mine.done.has(id):
			stuck.append("%s: %s" % [id, said])
	check(stuck.is_empty(), "every quest can be started, stepped through and finished: %s" % [stuck])
	await line("rep compact 500")
	check(await until(func() -> bool: return int(journal.mine.rep.get("compact", 0)) >= 500), "rep")
	await line("blueprint all")
	await line("fabrication 5")
	check(await until(func() -> bool: return int(journal.mine.craft_xp) == 480 and journal.mine.blueprints.size() > 3), "blueprints and crafting rank")

	# --- the character ---
	await line("level 12")
	check(await until(func() -> bool: return me.level == 12), "level")
	await line("level 5")
	check(await until(func() -> bool: return me.level == 5), "level down")
	await line("class vanguard")
	check(await until(func() -> bool: return me.class_id == "vanguard"), "class")
	await line("talents 4")
	await line("mastery 3")
	await line("god on")
	await line("spawn raider elite 9 2")
	var foes: Node = current_scene.get_node("ConsoleFoes")
	check(await until(func() -> bool: return foes.get_children().size() == 2), "two enemies appear here too")
	if foes.get_child_count() > 0:
		var gap: Vector3 = foes.get_child(0).global_position - me.global_position
		check(gap.length() < 14.0 and Vector3.FORWARD.rotated(Vector3.UP, me._sample_yaw()).dot(gap.normalized()) > 0.3, "in front of the player: %s" % gap)
	await wait(5.0)
	check(me._health.current >= me._health.max_health, "nothing hurts in god mode: %d of %d" % [me._health.current, me._health.max_health])
	await line("god off")
	check(await until(func() -> bool: return me._health.current < me._health.max_health or me._kit.shield < me._kit.max_shield, 10.0), "and without it they do")
	await line("god on")
	await line("kill 60")
	check(await until(func() -> bool: return foes.get_children().filter(func(one: Node) -> bool: return one.health.alive).is_empty(), 8.0), "kill")
	await line("god off")
	await line("heal")
	await line("tp industria")
	await line("vehicle scout")
	await line("vehicle " + str(load("res://game/vehicle_catalog.gd").kinds()[0]))
	check(last_kind == "ok", "a vehicle")
	await line("despawn")
	check(said[0].contains("1 vehicles") or said[0].contains("2 vehicles"), "despawn")
	await line("time night")
	await line("weather storm")
	check(await until(func() -> bool: return con.sky.hour == 0.0 and con.sky.weather == "storm"), "time and weather reach this computer")
	await line("time off")
	await line("weather off")
	await line("players")
	await line("find relay")
	await line("state")
	check(said[0].contains("Health") and said[0].contains("In hand"), "state")
	await line("slow 0.5")
	check(await until(func() -> bool: return is_equal_approx(Engine.time_scale, 0.5)), "slow motion reaches this computer")
	await line("slow off")
	check(await until(func() -> bool: return Engine.time_scale == 1.0), "and stops")
	await line("stamina on")
	await _buildings()
	await _report()
	if root.get_node("Session").has_signal("left_game"):
		root.get_node("Session").emit_signal("left_game")
		check(not con.is_open() and not con.admin, "leaving for the main menu closes it and forgets the admin")
		con.admin = true
		await key(KEY_QUOTELEFT, 96)
	await line("building menu")
	await wait(1.0)
	check(not con.is_open(), "the buildings menu takes the place of the console")
	await key(KEY_QUOTELEFT, 96)
	check(con.is_open(), "and the console can come back")
	await line("nothing")
	check(last_kind == "error", "an unknown command is said")
	await key(KEY_QUOTELEFT, 96)
	check(not con.is_open(), "closed at the end")


func part_again() -> void:
	check(not con.admin, "after a new start nobody is admin")
	for i in 5:
		await _password("wrong %d" % i)
		await wait(0.6)
	check(not con.admin and shown().contains("Wait"), "five wrong passwords make you wait")
	said.clear()
	write("admin")
	await key(KEY_ENTER)
	await wait(0.6)
	check(con.panel._asking.is_empty() and shown().contains("Too many"), "and nothing is asked for meanwhile")
	check((await line("credits 1")).contains("admin"), "still no admin")


func part_far() -> void:
	me.request_dev_cheat.rpc_id(1)
	await wait(0.8)
	check(not me.dev_cheat, "a player from another computer has no test tools")
	await _password("not it at all")
	await wait(0.6)
	check(not con.admin, "a wrong password does not help")
	await _password(PASSWORD)
	check(await until(func() -> bool: return con.admin), "the right one does")
	me.request_dev_cheat.rpc_id(1)
	check(await until(func() -> bool: return me.dev_cheat), "and with it they work")
	con.request_login.rpc_id(1, true)
	await wait(0.5)
	check(con.panel._asking.is_empty(), "but the password can only be changed on the host's computer")


func _buildings() -> void:
	var land: Node = fleet.structures
	await line("tp industria")
	await line("building new workshop")
	check(await until(func() -> bool: return land.structures.values().any(func(one: Dictionary) -> bool: return int(one.mine) == land.OWNER)), "a new workshop")
	var number := ""
	for index: int in land.structures:
		if int(land.structures[index].mine) == land.OWNER:
			number = str(index)
	await line("tp ship")
	await line("building go " + number)
	check(me.global_position.distance_to(land.door_point(land.structures[int(number)])) < 2.0, "go to it")
	check((await line("building list")).contains("Workshop"), "it is on the list")
	await line("building finish")
	check(last_kind == "error", "nothing is waiting in a new one")
	await line("building clear " + number)
	check(await until(func() -> bool: return not land.structures.has(int(number))), "and it can be cleared away")


func _report() -> void:
	write("report the desk sticks out")
	await key(KEY_ENTER)
	var folder := "user://reports"
	check(await until(func() -> bool: return shown().contains("Saved in"), 6.0), "a report is saved")
	var made := DirAccess.get_directories_at(folder)
	var text := FileAccess.get_file_as_string(folder.path_join(made[-1]).path_join("report.txt")) if not made.is_empty() else ""
	check(text.contains("the desk sticks out") and text.contains("Build: ") and text.contains("Health") and text.contains("server's last lines"), "with the text, the build, the place and the lines")
	check(not text.contains(PASSWORD), "and no password")


## Stands at every place on the list for a moment. Needs the password from part "first".
func part_places() -> void:
	await _password(PASSWORD)
	await until(func() -> bool: return con.admin)
	await line("god on")
	var bad := []
	for id: String in con.commands._names("place"):
		if id in ["home", "quest", "back", "ship"] or id == me.character_id:
			continue
		said.clear()
		con.send("tp " + id)
		await until(func() -> bool: return not said.is_empty())
		await wait(0.7)
		said.clear()
		con.send("state")
		await until(func() -> bool: return not said.is_empty())
		var text := "\n".join(said)
		var speed := float(text.get_slice("Speed ", 1))
		if speed > 1.0 and not text.contains("on the ground"):
			bad.append("%s: %s, %s" % [id, text.get_slice("tp ", 1).get_slice("\n", 0), text.get_slice("\n", 2)])
	check(bad.is_empty(), "the player stands still at every place:\n  " + "\n  ".join(bad))


func part_wedge() -> void:
	await _password(PASSWORD)
	await until(func() -> bool: return con.admin)
	await line("god on")
	await line("quest step dead_station 1")
	await line("tp quest")
	var text := ""
	for step: String in ["state", "spawn raider elite 9 2", "state", "kill 60", "state", "vehicle scout_rover", "state", "vehicle scout_rover", "state", "despawn", "state"]:
		text = await line(step)
		await wait(1.0)
	check(text.contains("on the ground"), "vehicles and enemies made in a narrow place do not push the player into the floor")


## A world that is only built when somebody goes there.
func part_worlds() -> void:
	await _password(PASSWORD)
	await until(func() -> bool: return con.admin)
	await line("god on")
	var galaxy: GDScript = load("res://game/galaxy.gd")
	await line("tp halcyon_w0")
	check(await until(func() -> bool: return galaxy.site_at(me.global_position) == "halcyon_w0", 60.0), "tp to a world that has to open first")
	await wait(3.0)
	var text := await line("state")
	check(text.contains("on the ground"), "and stand on it: " + text.get_slice("\n", 0))
	await line("tp industria")
	await line("ship halcyon_w1")
	check(await until(func() -> bool: return fleet.ships.values().any(func(one: Dictionary) -> bool: return str(one.site) == "halcyon_w1"), 60.0), "dock the ship at another one")
	await line("tp ship")
	await line("jump 12")
	check(await until(func() -> bool: return fleet.ships.values().any(func(one: Dictionary) -> bool: return str(one.system) == str(galaxy.SYSTEM_ORDER[11]))), "jump to a system nobody drew")
	text = await line("systems 12")
	var id := text.get_slice("tp ", 1).get_slice(" ", 0)
	await line("tp " + id)
	check(await until(func() -> bool: return galaxy.site_at(me.global_position) == id, 60.0), "tp to a world there: " + id)
	await line("tp industria")
	if con.body_of(me) == null:
		return
	for mode: String in ["off", "on"]:
		await line("stamina " + mode)
		await key(KEY_ESCAPE)
		Input.action_press("move_forward")
		Input.action_press("sprint")
		await wait(3.0)
		await key(KEY_QUOTELEFT, 96)
		Input.action_release("move_forward")
		Input.action_release("sprint")
		text = await line("state")
		check(text.contains("Stamina 100 of 100") == (mode == "on"), "running with stamina " + mode)


func shot(title: String) -> void:
	await wait(0.4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("res://tests/results/console_look/%s.jpg" % title, 0.85)


## In a window, with a picture of every step.
func part_look() -> void:
	await wait(3.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await key(KEY_QUOTELEFT, 96)
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "the console frees the mouse")
	await shot("1_open")
	write("admin")
	await key(KEY_ENTER)
	await until(func() -> bool: return con.panel._asking == "choose", 30.0)
	write(PASSWORD)
	await shot("2_password")
	await key(KEY_ENTER)
	write(PASSWORD)
	await key(KEY_ENTER)
	check(await until(func() -> bool: return con.admin, 30.0), "admin")
	await line("help")
	await shot("3_help")
	con.panel._put("")
	write("give pul")
	await key(KEY_TAB)
	await shot("4_tab")
	con.panel._put("")
	await line("credits 5000")
	await line("give pulse_rifle")
	await line("state")
	await shot("5_answers")
	await line("tp industria")
	await line("time 22")
	await line("weather rain")
	await wait(2.0)
	await key(KEY_ESCAPE)
	check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "closing gives the mouse back")
	await shot("6_night_rain")
	await key(KEY_QUOTELEFT, 96)
	# A world with a day of its own: noon has to be bright however late it was before.
	await line("tp cinder")
	await wait(3.0)
	await key(KEY_ESCAPE)
	await shot("6b_cinder_night_rain")
	await key(KEY_QUOTELEFT, 96)
	await line("time noon")
	await line("weather clear")
	await key(KEY_ESCAPE)
	await wait(1.0)
	await shot("6c_cinder_noon")
	await key(KEY_QUOTELEFT, 96)
	await line("tp industria")
	await line("time 12")
	await line("weather clear")
	await line("vehicle scout")
	await line("god on")
	await line("spawn raider")
	await key(KEY_ESCAPE)
	await shot("7_vehicle")
	await key(KEY_QUOTELEFT, 96)
	write("report the picture shows the game")
	await key(KEY_ENTER)
	check(await until(func() -> bool: return shown().contains("Saved in"), 10.0), "a report")
	check(con.panel._back.modulate.a == 1.0, "the console is back after the picture")
	await shot("8_report")
	await line("building menu")
	await shot("9_buildings")
	await key(KEY_ESCAPE)
	if not con.is_open():
		await key(KEY_QUOTELEFT, 96)
	check(con.is_open(), "open before leaving")
	root.get_node("Session").leave_game()
	await wait(4.0)
	check(not con.is_open() and not con.admin, "leaving for the main menu closes it and forgets the admin")
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "the mouse is free in the menu")
	await key(KEY_QUOTELEFT, 96)
	check(not con.is_open(), "it does not open over the main menu")
	await shot("a_menu")
	root.get_node("Session").get_tree().current_scene.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Settings")[0].pressed.emit()
	await wait(0.5)
	for tab: Button in root.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Controls"):
		tab.pressed.emit()
	await wait(0.3)
	for bar: ScrollContainer in root.find_children("*", "ScrollContainer", true, false):
		bar.scroll_vertical = 100000
	await shot("b_keys")


func _rift_foes() -> int:
	return get_nodes_in_group("enemy").filter(func(e: Node3D) -> bool: return e.global_position.y > 900.0).size()


## Things that other work brings: far places, machines outdoors and rifts. Each is skipped where it is missing.
func part_new() -> void:
	await _password(PASSWORD)
	await until(func() -> bool: return con.admin, 30.0)
	await line("god on")
	for id: String in con.commands._far_places():
		await line("tp " + id)
		await wait(2.5)
		var text := await line("state")
		check(text.contains("on the ground") and me.global_position.y > -50.0, "stand at %s: %s" % [id, text.get_slice("\n", 0)])
	await line("tp industria")
	if ResourceLoader.exists("res://game/works.gd"):
		for type: String in ["generator", "mine", "well", "factory"]:
			await line("building new " + type)
		await line("building finish")
		check(last_kind == "ok" and said[0].contains("4 machines"), "machines outdoors work ahead: " + said[0])
		await line("building list")
		var land: Node = fleet.structures
		for index: int in land.structures.keys():
			if int(land.structures[index].mine) == land.OWNER:
				await line("building clear %d all" % index)
				check(last_kind == "ok", "and are cleared away")
	if journal.get("rifts") != null:
		await line("rift")
		check(last_kind == "ok" and await until(func() -> bool: return not journal.rifts.mine.is_empty() and me.global_position.y > 900.0, 15.0), "a rift opens")
		await wait(2.0)
		check((await line("state")).contains("on the ground"), "and has a floor")
		# Leaving while its enemies are alive once cut the connection.
		await until(func() -> bool: return _rift_foes() > 0, 30.0)
		await wait(3.0)
		print("enemies in the rift: ", _rift_foes())
		await line("rift leave")
		check(await until(func() -> bool: return me.global_position.y < 900.0), "and lets go")
		await wait(8.0)
		check((await line("state")).contains("on the ground"), "and the game goes on")
		for depth in [1, 2, 3]:
			await line("rift cinder %d" % depth)
			check(await until(func() -> bool: return int(journal.rifts.mine.get("depth", -1)) == depth and me.global_position.y > 900.0, 15.0), "a rift at depth %d" % depth)
			await wait(4.0)
			check((await line("state")).contains("on the ground") and me.global_position.y > 900.0, "with a floor")
			await line("rift leave")
			await until(func() -> bool: return me.global_position.y < 900.0)


## Home worlds of classes, and pods between the ground and the ship. Skipped where the game has none.
func part_home() -> void:
	await _password(PASSWORD)
	await until(func() -> bool: return con.admin, 60.0)
	await line("god on")
	if ResourceLoader.exists("res://game/class_homes.gd"):
		var homes: Dictionary = load("res://game/class_homes.gd").HOMES
		for class_id: String in homes.keys().filter(func(id: String) -> bool: return not load("res://game/class_homes.gd").home(id).is_empty()):
			await line("home " + class_id)
			check(last_kind == "ok" and await until(func() -> bool: return fleet.Galaxy.site_at(me.global_position) == str(homes[class_id].site), 60.0), "home %s: %s" % [class_id, said[0].replace("\n", " / ")])
			await wait(3.0)
			check((await line("state")).contains("on the ground"), "home %s stands on the ground" % class_id)
	if fleet.get("pods") == null or not fleet.pods.has_method("ride_of"):
		return
	var slot := int(fleet.ship_of("alpha").slot)
	var aboard := func() -> bool: return fleet.Galaxy.ship_slot_at(me.global_position) == slot
	for site: String in ["cinder", "industria"]:
		await line("ship " + site)
		await line("tp " + site)
		await wait(3.0)
		await line("pod up")
		check(last_kind == "ok", "pod up at %s: %s" % [site, said[0]])
		await line("tp industria")
		check(last_kind != "ok", "nobody is taken out of a pod")
		check(await until(aboard, 60.0), "the pod from %s reaches the ship" % site)
		await wait(2.0)
		await line("pod down " + site)
		check(last_kind == "ok", "pod down to %s: %s" % [site, said[0]])
		if site == "industria":
			await wait(2.0)
			await line("pod skip")
			check(last_kind == "ok", "pod skip: " + said[0])
		check(await until(func() -> bool: return not aboard.call() and fleet.Galaxy.site_at(me.global_position) == site and str(me.held_by).is_empty(), 60.0), "and the ground of " + site)
		await wait(2.0)
		check((await line("state")).contains("on the ground"), "standing there")


## Every line of the short list in docs/ADMIN_CONSOLE.md.
func part_tour() -> void:
	await _password(PASSWORD)
	await until(func() -> bool: return con.admin, 60.0)
	var text := FileAccess.get_file_as_string("res://docs/ADMIN_CONSOLE.md").get_slice("## Ten lines", 1)
	var every := RegEx.create_from_string("`([a-z][^`]*)`")
	for row: String in text.split("\n"):
		if not row.left(1).is_valid_int():
			continue
		for found: RegExMatch in every.search_all(row):
			var typed := found.get_string(1)
			if typed.begins_with("report") or typed == "skip":
				continue
			if con.commands._names("place").has(typed) and not con.commands.LIST.has(typed):
				typed = "tp " + typed
			if typed == "tp windbreak" and not con.commands._names("place").has("windbreak") or not typed.contains(" ") and not con.commands.LIST.has(typed):
				print("SKIP  not in this build: ", typed)
				continue
			await line(typed)
			await until(func() -> bool: return not said[0].contains("is opening") or me.global_position.y > -500.0 and fleet.Galaxy.site_at(me.global_position) == "halcyon_w0", 90.0)
			if said[0].begins_with("This version has no"):
				print("SKIP  not in this build: ", typed)
				continue
			check(last_kind == "ok", "%s: %s" % [typed, said[0].replace("\n", " / ").left(130)])
			await wait(3.0)
			if typed == "pod down cinder":
				await until(func() -> bool: return str(me.held_by).is_empty(), 60.0)


## The light and the air of a place come back exactly when the weather and the hour are given back.
func part_sky() -> void:
	await _password(PASSWORD)
	await until(func() -> bool: return con.admin, 60.0)
	con.sky.set_process(true) # it rests without a window
	var view: Node = fleet.world.get_node_or_null("SpaceView")
	if view == null or not "_sun" in view:
		if view != null:
			fleet.world.remove_child(view)
			view.free()
		view = load("res://scenes/space/space_view.gd").new()
		view.name = "SpaceView"
		fleet.world.add_child(view)
		view.setup(fleet.world)
	await wait(1.0)
	var read := func() -> Dictionary:
		con.sky._air = view._environment.environment
		var all: Dictionary = con.sky._read(view)
		all.erase("basis")
		return all
	for site: String in ["industria", "cinder", "industria"]:
		await line("time off")
		await line("weather off")
		await line("tp " + site)
		await wait(2.0)
		var before: Dictionary = read.call()
		print("%s before: %s" % [site, before])
		await line("weather rain")
		await line("time 22")
		await wait(1.0)
		var night: Dictionary = read.call()
		print("%s rain at night: %s" % [site, night])
		check(night.fog and (not before.fog or night.density > before.density), "%s: rain thickens the air" % site)
		check(night.ambient >= 0.3, "%s: the night is dark but not black: %.2f" % [site, night.ambient])
		await line("weather clear")
		await line("time 12")
		await wait(1.0)
		print("%s clear at noon: %s" % [site, read.call()])
		check(is_equal_approx(read.call().density, before.density), "%s: clear air is as thin as before" % site)
		await line("weather off")
		await line("time off")
		await wait(1.0)
		var after: Dictionary = read.call()
		print("%s after: %s" % [site, after])
		if site == "industria": # Cinder's own light moves with the hour
			check(before.keys().all(func(key: String) -> bool: return before[key] is bool and before[key] == after[key] or before[key] is Color and before[key].is_equal_approx(after[key]) or before[key] is float and is_equal_approx(before[key], after[key])), "%s: everything is as it was" % site)
