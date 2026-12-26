extends SceneTree

## Leaves a game that was opened the way M's start file does it, looks at what is left, and presses PLAY again.
## Run through tests/leave_game.sh.

const AUTOLOADS := ["Fleet", "Journal", "Vehicles", "Social", "AudioManager"]

var fleet: Node
var session: Node
var me: Node3D
var failed := 0


func _initialize() -> void:
	_run()


func say(good: bool, what: String) -> void:
	print(("PASS " if good else "FAIL ") + what)
	if not good:
		failed += 1


func until(what: Callable, seconds: float) -> bool:
	var stop := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < stop:
		if what.call():
			return true
		await process_frame
	return false


func inside() -> bool:
	me = fleet.player_of(root.multiplayer.get_unique_id()) if fleet.active and root.multiplayer.has_multiplayer_peer() else null
	return me != null and int(me.level) > 0 and not me.hotbar.is_empty()


func at_menu() -> bool:
	return current_scene != null and current_scene.name == "Boot" and current_scene.get("_host") != null and session.mode == "menu"


## What is on screen or makes noise apart from the menu.
func leftovers() -> PackedStringArray:
	var out := PackedStringArray()
	for each in root.get_children():
		if each == current_scene:
			continue
		for node in [each] + each.find_children("*", "", true, false):
			if node is CanvasLayer and node.visible or node is VisualInstance3D or node is CollisionObject3D or node is Camera3D:
				out.append(str(node.get_path()))
			elif (node is AudioStreamPlayer or node is AudioStreamPlayer3D) and node.playing and node.name != "Music":
				out.append("sound " + str(node.get_path()))
	for group in ["player", "enemy", "interactable", "vehicle", "building"]:
		for node in get_nodes_in_group(group):
			out.append("%s in group %s" % [node.name, group])
	return out


func _run() -> void:
	await process_frame
	fleet = root.get_node("Fleet")
	session = root.get_node("Session")
	change_scene_to_file("res://scenes/boot/boot.tscn")
	if OS.get_environment("OPENS_MENU") == "1":
		say(await until(at_menu, 30.0), "the start file opens the main menu")
		say(current_scene._continue.text == "Continue as alpha", "PLAY says '%s'" % current_scene._continue.text)
		current_scene._host.pressed.emit()
	if not await until(inside, 120.0):
		say(false, "joined")
		quit(1)
		return
	var who := str(me.character_id)
	say(who == "alpha", "in the game as %s" % who)
	for wait in OS.get_environment("STAYS").split(",", false):
		await create_timer(3.0).timeout
		if me._menu == null:
			# Without a window a player has no panels.
			me._menu = load("res://scenes/player/in_game_menu.gd").new()
			me.add_child(me._menu)
		me._menu.show_menu("regular_male", "dark", "none")
		say(me._menu._front.visible, "Escape opens the short menu")
		var spot := me.global_position
		(me._menu._front.get_node("MainMenu") as Button).pressed.emit()
		say(await until(at_menu, 20.0), "Main menu leads to the main menu")
		for i in 5:
			await process_frame
		var left := leftovers()
		say(left.is_empty(), "nothing of the game stays behind %s" % [left])
		say(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "the mouse is free")
		await create_timer(float(wait)).timeout
		say(at_menu() and not fleet.active, "still at the main menu after %s s, status '%s'" % [wait, current_scene._status.text])
		var began := Time.get_ticks_msec()
		current_scene._host.pressed.emit()
		if not await until(inside, 120.0):
			say(false, "PLAY works after %s s: %s" % [wait, current_scene.get("_status").text if current_scene.get("_status") else "in the world"])
			break
		say(true, "PLAY after %s s works, in %.1f s" % [wait, (Time.get_ticks_msec() - began) / 1000.0])
		say(str(me.character_id) == who, "as the same character")
		await create_timer(1.0).timeout
		say(me.global_position.distance_to(spot) < 3.0, "at the same place, %.1f m away" % me.global_position.distance_to(spot))
	print("DONE failed=%d" % failed)
	quit(1 if failed else 0)
