extends SceneTree

## Does nothing, 60 times a second, and tells when it was held up. Run beside another test, it shows which halts come
## from the computer and not from the game.

var _last := 0


func _initialize() -> void:
	Engine.max_fps = 60


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec()
	if _last > 0 and now - _last > 150:
		print("PC held up for %d ms, until %.1f" % [now - _last, fmod(Time.get_unix_time_from_system(), 10000.0)])
	_last = now
	return false
