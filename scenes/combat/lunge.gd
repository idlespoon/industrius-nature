extends RefCounted

## How an enemy throws its body into a blow: it draws back while it warns, then snaps forward at the moment the blow counts.

const SNAP_SEC := 0.1
const BACK_SEC := 0.35


static func play(visual: Node3D, sec: float, size: float, share: float = 1.0) -> void:
	if DisplayServer.get_name() == "headless" or visual == null or not visual.is_inside_tree():
		return
	stop(visual)
	var pose := func(amount: float) -> void: # -1 is drawn back, 1 is all the way forward
		var ahead := -visual.basis.z
		ahead.y = 0.0
		var step := ahead.normalized() * size * share * (0.45 if amount > 0.0 else 0.22) * amount
		visual.rotation.x = -(0.24 if amount > 0.0 else 0.17) * amount * share
		visual.position.x = step.x
		visual.position.z = step.z
		visual.set_meta("throw", amount)
	var tween := visual.create_tween()
	tween.tween_method(pose, 0.0, -1.0, maxf(0.05, sec - SNAP_SEC)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(pose, -1.0, 1.0, SNAP_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_interval(0.06)
	tween.tween_method(pose, 1.0, 0.0, BACK_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	visual.set_meta("lunge", tween)


## Where a blade points: 0 is up, and less is forward. It goes over the shoulder and comes down with the blow.
static func blade_angle(visual: Node3D) -> float:
	var amount := float(visual.get_meta("throw", 0.0))
	return -0.9 - amount * (1.3 if amount < 0.0 else 1.1)


static func stop(visual: Node3D) -> void:
	var old := visual.get_meta("lunge") as Tween if visual.has_meta("lunge") else null
	if old != null and old.is_valid():
		old.kill()
	visual.rotation.x = 0.0
	visual.position.x = 0.0
	visual.position.z = 0.0
	visual.set_meta("throw", 0.0)
