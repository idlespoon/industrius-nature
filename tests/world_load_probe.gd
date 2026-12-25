extends SceneTree

## Times each step of entering the galaxy, and lists the files that are only read once the world is
## running. Those freeze the screen, so the start menu should load them first.

func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var path := "res://scenes/world/galaxy.tscn"
	var from := Time.get_ticks_msec()
	var warm: GDScript = load("res://game/warm_up.gd")
	warm.start(path, "regular_male", "")
	var longest := 0
	while true:
		var began := Time.get_ticks_msec()
		var done: float = warm.step()
		longest = maxi(longest, Time.get_ticks_msec() - began)
		if done >= 1.0:
			break
		await process_frame
	print("PROBE read %d ms, longest step %d ms" % [Time.get_ticks_msec() - from, longest])
	var packed: PackedScene = warm.world(path)
	from = Time.get_ticks_msec()
	var world := packed.instantiate()
	print("PROBE instantiate %d ms" % (Time.get_ticks_msec() - from))
	node_added.connect(_seen)
	from = Time.get_ticks_msec()
	_last = Time.get_ticks_usec()
	root.add_child(world)
	print("PROBE enter tree %d ms" % (Time.get_ticks_msec() - from))
	for i in 6:
		from = Time.get_ticks_msec()
		await process_frame
		print("PROBE frame %d: %d ms" % [i, Time.get_ticks_msec() - from])
	quit()


var _last := 0
var _name := ""

func _seen(node: Node) -> void:
	var now := Time.get_ticks_usec()
	if now - _last > 60000:
		print("PROBE   %d ms between %s and %s" % [(now - _last) / 1000, _name, node.get_path()])
	_last = Time.get_ticks_usec()
	_name = str(node.get_path())
