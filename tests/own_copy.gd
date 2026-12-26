extends SceneTree

## M's own way of playing: a server from the start script and a client that joins as alpha. Run by own_copy.sh.
## STEP=class picks CLASS, STEP=back checks it after joining again, STEP=again also disconnects and presses PLAY.

var me: Node3D
var fleet: Node


func _initialize() -> void:
	_run()


func say(ok: bool, text: String) -> void:
	print(("PASS " if ok else "FAIL ") + text)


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


func _run() -> void:
	await process_frame
	fleet = root.get_node("Fleet")
	change_scene_to_file("res://scenes/boot/boot.tscn")
	var wanted := OS.get_environment("CLASS")
	if not await until(inside, 100.0):
		say(false, "joined")
		quit(1)
		return
	await create_timer(3.0).timeout
	var who := str(me.character_id)
	say(true, "joined as '%s', class on screen %s, level %d, saved pieces of gear for %s" % [who, me.class_id, me.level, me._kit.granted])
	if OS.get_environment("STEP") == "class":
		me.request_select_class.rpc_id(1, wanted)
		say(await until(func() -> bool: return me.class_id == wanted, 10.0), "took the class %s" % wanted)
		await create_timer(20.0).timeout
	else:
		say(me.class_id == wanted, "came back as %s" % me.class_id)
	if OS.get_environment("STEP") == "again":
		var stays := float(OS.get_environment("STAYS")) if OS.has_environment("STAYS") else 3.0
		me._menu._disconnect()
		if not await until(func() -> bool: return current_scene != null and current_scene.get("_host") != null, 20.0):
			say(false, "back at the start menu")
			quit(1)
			return
		await create_timer(stays).timeout
		print("NOTE start menu: name '%s' number '%s' port '%s'" % [current_scene._name.text, current_scene.get("_number").text if current_scene.get("_number") else "?", current_scene._port.text])
		var menu := current_scene
		var began := Time.get_ticks_msec()
		menu._host.pressed.emit()
		var worked := await until(inside, 100.0)
		say(worked, "PLAY after %.0f s works, in %.1f s" % [stays, (Time.get_ticks_msec() - began) / 1000.0])
		if worked:
			await create_timer(3.0).timeout
			say(str(me.character_id) == who, "still the same character: '%s', was '%s', class %s" % [me.character_id, who, me.class_id])
	quit()
