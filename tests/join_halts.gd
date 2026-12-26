extends SceneTree

## How long the server stands still while players join. Run by tests/join_halts.sh.

const LIMIT := 100
var _last := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec()
	if _last > 0 and now - _last > LIMIT:
		print("JOIN halt of %d ms, until %.1f, %d players" % [now - _last, fmod(Time.get_unix_time_from_system(), 10000.0), get_nodes_in_group("player").size()])
	_last = now
	return false
