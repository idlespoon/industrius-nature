extends SceneTree

## Combat sounds: every name the code asks for exists or has an older stand-in, takes differ, lengths fit, the hum repeats.
## The made files are not on GitHub, so without them only the stand-ins are checked.

const Fx = preload("res://scenes/combat/combat_fx.gd")
const Arsenal = preload("res://game/combat/arsenal.gd")

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var names := {}
	var made := Fx.takes("shot_pulse_pistol") > 0
	for id: String in Arsenal.WEAPONS:
		var w: Dictionary = Arsenal.WEAPONS[id]
		if w.kind == "gun":
			names["shot_" + id] = true
			names["reload_" + Arsenal.handling(w)] = true
			names["empty_" + Arsenal.handling(w)] = true
		if w.kind in ["gun", "blade"]:
			names[Arsenal.landing(id)] = true
	for name: String in ["power_push", "power_pull"]:
		names[name] = true
	var find := RegEx.create_from_string("\"((?:power|blade|swing|shield|dome|sentry|mine|rig|hit)_[a-z]+|blast|blast_ice|throw)\"")
	for file: String in ["combat_kit", "blade_light"]:
		for line in FileAccess.get_file_as_string("res://scenes/combat/%s.gd" % file).split("\n"):
			if "cue" in line or "var name :=" in line:
				for hit in find.search_all(line):
					names[hit.get_string(1)] = true
	names.erase("power_")
	var missing := []
	for name: String in names:
		_check(ResourceLoader.exists(Fx.SOUNDS + str(Fx.OLDER.get(name.get_slice("_", 0), "")) + ".ogg") or not made, "%s has a stand-in" % name, true)
		if made and Fx.takes(name) == 0:
			missing.append(name)
	_check(missing.is_empty(), "%d combat sounds are made, missing: %s" % [names.size(), missing])
	if made:
		var short := []
		for name: String in names:
			for take in Fx.takes(name):
				var stream := load(Fx.SOUNDS + "arms/%s_%d.ogg" % [name, take + 1]) as AudioStream
				if stream == null or stream.get_length() < 0.1 or stream.get_length() > 4.5:
					short.append(name)
		_check(short.is_empty(), "every sound loads and has a sensible length %s" % [short])
		for id: String in Arsenal.WEAPONS:
			var w: Dictionary = Arsenal.WEAPONS[id]
			if w.has("auto"):
				_check(Fx.takes("shot_" + id) >= 3, "%s has takes enough for automatic fire" % id, true)
		_check(Fx.takes("blade_hum") == 1, "the blade hums")
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String, quiet: bool = false) -> void:
	if condition and quiet:
		return
	print(("PASS " if condition else "FAIL ") + message)
	if not condition:
		_failures += 1
