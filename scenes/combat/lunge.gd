extends RefCounted

## How an enemy throws its body into a blow. It rears back while it warns, holds for a moment at the top, then comes down on
## its target at the moment the blow counts. It stops in front of the target instead of going through it.

const SNAP_SEC := 0.13
const HOLD_SEC := 0.12
const BACK_SEC := 0.4


## room is how far the body may go ahead, in metres. share is smaller for people, who also swing an arm.
static func play(visual: Node3D, sec: float, size: float, share: float, room: float) -> void:
	if DisplayServer.get_name() == "headless" or visual == null or not visual.is_inside_tree():
		return
	stop(visual)
	var ahead_by := clampf(room, -0.15, 0.3 + size * 0.45)
	var flies := bool(visual.get_meta("flies", false))
	var pose := func(amount: float) -> void: # -1 is drawn back, 1 is all the way forward
		var ahead := -visual.basis.z
		ahead.y = 0.0
		var step := ahead.normalized() * (ahead_by * amount if amount > 0.0 else size * share * 0.3 * amount)
		visual.rotation.x = -(0.27 if amount > 0.0 else 0.26) * amount * share
		visual.position.x = step.x
		visual.position.z = step.z
		visual.set_meta("throw", amount)
	var hop := func(share_of_way: float) -> void:
		pose.call(lerpf(-1.0, 1.0, share_of_way * share_of_way))
		if not flies: # the feet leave the ground instead of sliding
			visual.position.y = sin(share_of_way * PI) * 0.13 * size * share
	var rear := maxf(0.05, sec - SNAP_SEC - HOLD_SEC)
	var tween := visual.create_tween()
	tween.tween_method(pose, 0.0, -1.0, rear).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_interval(maxf(0.0, sec - SNAP_SEC - rear))
	tween.tween_method(hop, 0.0, 1.0, SNAP_SEC)
	tween.tween_interval(0.08)
	tween.tween_method(pose, 1.0, 0.0, BACK_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	visual.set_meta("lunge", tween)


## Where a blade points: 0 is up, and less is forward. It goes over the shoulder and comes down with the blow.
static func blade_angle(visual: Node3D) -> float:
	var amount := float(visual.get_meta("throw", 0.0))
	return -0.9 - amount * (1.3 if amount < 0.0 else 1.1)


static func stop(visual: Node3D) -> void:
	var old := visual.get_meta("lunge") as Tween if visual.has_meta("lunge") else null
	if old == null:
		return
	if old.is_valid():
		old.kill()
		if not bool(visual.get_meta("flies", false)):
			visual.position.y = 0.0
	visual.remove_meta("lunge")
	visual.rotation.x = 0.0
	visual.position.x = 0.0
	visual.position.z = 0.0
	visual.set_meta("throw", 0.0)
