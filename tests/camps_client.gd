extends SceneTree

## The late player for tests/camps_walk.sh. Reports which camp enemies this computer knows and whether
## the server's position updates reach them.

var _last := ""


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	_run()


func _run() -> void:
	var start := Time.get_ticks_msec()
	while true:
		await create_timer(0.5).timeout
		var seen := []
		for camp in get_nodes_in_group("encounter"):
			for foe in camp.get_children():
				if foe.get("kind_id") != null:
					seen.append("%s/%s%s" % [camp.name, foe.name, " moving" if foe._net_ready else " SILENT"])
		var session := root.get_node("Session")
		if not str(session.last_fail_reason).is_empty():
			print("LATE could not join: %s" % session.last_fail_reason)
			quit(1)
			return
		var now := "camps %d, players %d, foes %s" % [get_nodes_in_group("encounter").size(), get_nodes_in_group("player").size(), seen]
		if now != _last:
			_last = now
			print("LATE %.1f s: %s" % [(Time.get_ticks_msec() - start) / 1000.0, now])
