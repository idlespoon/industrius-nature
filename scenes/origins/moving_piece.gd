extends Node3D

## Scenery that looks different once this computer's player has done something: a lid that closes, a lamp that is lit.
## Everybody sees their own mission. It blocks nobody, so the server knows nothing about it.

const Fx = preload("res://scenes/combat/combat_fx.gd")

## [quest, stage]: changed from that stage on, and when the quest is done. With a third value, that goal of the stage
## is enough.
var until := []
## "path": child to change, "property", "to", "seconds", and "sound" when it happens in front of the player.
var change := {}
var _done := false


func _ready() -> void:
	Journal.changed.connect(_look)
	_look(true)


func _reached() -> bool:
	var mine: Dictionary = Journal.mine
	if mine.is_empty():
		return false
	var quest := str(until[0])
	var run: Dictionary = (mine.active as Dictionary).get(quest, {})
	var stage := int(run.get("stage", -1))
	if (mine.done as Dictionary).has(quest):
		return true
	if until.size() > 2:
		return stage > int(until[1]) or stage == int(until[1]) and int(run.have[until[2]]) > 0
	return stage >= int(until[1])


func _look(at_once := false) -> void:
	if _done or not _reached():
		return
	_done = true
	var piece := get_node(str(change.path))
	if at_once:
		piece.set(str(change.property), change.to)
		return
	var seconds := float(change.get("seconds", 0.8))
	create_tween().tween_property(piece, str(change.property), change.to, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if change.has("sound"):
		get_tree().create_timer(seconds).timeout.connect(func() -> void: Fx.sound(str(change.sound), global_position, 4.0))
