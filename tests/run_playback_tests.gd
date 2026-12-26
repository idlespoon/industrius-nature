extends SceneTree

## Somebody runs, turns and climbs at an even pace while the messages about it arrive late, in bunches, or not at all.

const Playback = preload("res://scenes/player/playback.gd")

var _bad := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	_bad += int(not ok)


## rate: messages per second. jitter: how unevenly they arrive, in seconds. lost: share that never arrives.
func _run(rate: float, jitter: float, lost: float, fps: float) -> Dictionary:
	seed(7)
	var play := Playback.new()
	var mail := []
	var sent := 0.0
	var arrives := 0.0
	while sent < 12.0:
		var step := roundf(sent * 60.0) / 60.0
		arrives = maxf(arrives, sent + 0.06 + randf() * jitter)
		if randf() >= lost:
			mail.append([arrives, step])
		sent += 1.0 / rate
	var now := 0.0
	var slowest := INF
	var fastest := 0.0
	var behind := 0.0
	var last := Vector3.ZERO
	while now < 11.5:
		now += 1.0 / fps
		while not mail.is_empty() and mail[0][0] <= now:
			var one: Array = mail.pop_front()
			play.push(one[1], Vector3(one[1] * 5.0, 0, 0), 0.0)
		play.advance(1.0 / fps)
		if now > 3.0:
			var pace := (play.place.x - last.x) * fps
			slowest = minf(slowest, pace)
			fastest = maxf(fastest, pace)
			behind = maxf(behind, now - play.place.x / 5.0)
		last = play.place
	return {"slowest": slowest, "fastest": fastest, "behind": behind}


func _initialize() -> void:
	for how: Array in [["even", 60.0, 0.0, 0.0, 60.0], ["on a fast screen", 60.0, 0.01, 0.0, 144.0], ["a slow server", 20.0, 0.01, 0.0, 60.0], ["uneven", 60.0, 0.05, 0.0, 60.0], ["uneven and with losses", 30.0, 0.05, 0.1, 60.0]]:
		var got := _run(how[1], how[2], how[3], how[4])
		_check(got.slowest > 3.0 and got.fastest < 7.0, "%s: 5 m/s is shown as %.1f to %.1f m/s, %.0f ms late" % [how[0], got.slowest, got.fastest, got.behind * 1000.0])
		_check(got.behind < 0.4, "%s: not far behind" % how[0])
	var play := Playback.new()
	for i in 60:
		play.push(i / 60.0, Vector3(0 if i < 30 else 200, 0, 0), 0.0)
		play.advance(1.0 / 60.0)
		_check(play.place.x < 1.0 or play.place.x > 199.0, "a teleport is not glided through") if play.place.x > 1.0 and play.place.x < 199.0 else null
	_check(play.place.x > 199.0, "and arrives")
	play.push(500.0, Vector3(3, 0, 0), 0.0)
	_check(play.place.is_equal_approx(Vector3(3, 0, 0)), "after a long silence the newest place counts")
	print("OK" if _bad == 0 else "FAIL %d" % _bad)
	quit(0 if _bad == 0 else 1)
