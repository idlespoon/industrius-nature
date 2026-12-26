extends "res://tests/newcomer.gd"

## Joins from the main menu with the character and game of a start file, as Play_Voidstead.bat opens it.
## Give it the same words behind "--" as the start file gives the game.


func _run() -> void:
	await process_frame
	change_scene_to_file("res://scenes/boot/boot.tscn")
	var ready := await until(func() -> bool: return current_scene != null and current_scene.get("_continue") != null, 60.0)
	note(ready, "the menu is there")
	if not ready:
		quit(1)
		return
	var menu := current_scene
	await wait(2.0)
	await shot("1_menu")
	note(menu._continue.is_visible_in_tree(), "the first button says: %s" % menu._continue.text)
	menu._on_play_pressed()
	var session := root.get_node("/root/Session")
	var joined := await until(func() -> bool:
		for one in get_nodes_in_group("player"):
			if one.is_local_owner() and not str(one.character_id).is_empty() and not root.get_node("/root/Journal").mine.is_empty():
				me = one
				return true
		return false, 240.0)
	note(joined, "joined the world")
	if joined:
		await wait(6.0)
		await shot("2_world")
		say("character %s, port %d, level %s, at %s, quests done %d" % [me.character_id, session.port, me.get("level"), me.global_position, root.get_node("/root/Journal").mine.done.size()])
	session.quit_game()
