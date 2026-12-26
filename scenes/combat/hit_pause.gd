extends RefCounted

## The very short freeze when a blow lands. Only the bodies stop, on the screen; the fight itself goes on by the server's clock.

const LIGHT_SEC := 0.05
const HEAVY_SEC := 0.11


static func hold(who: Node, seconds: float) -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(who) or not who.is_inside_tree():
		return
	var body: Node = who.find_child("LocomotionTree", true, false)
	if body == null:
		body = who.find_child("AnimationPlayer", true, false)
	if body == null:
		return
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	if until <= int(body.get_meta("held_until", 0)):
		return
	body.set_meta("held_until", until)
	body.process_mode = Node.PROCESS_MODE_DISABLED
	who.get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if is_instance_valid(body) and Time.get_ticks_msec() >= int(body.get_meta("held_until", 0)) - 4:
			body.process_mode = Node.PROCESS_MODE_INHERIT)
