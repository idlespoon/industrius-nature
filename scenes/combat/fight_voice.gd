extends Node

## What a fighter lets out: a shout with a heavy blow, now and then a breath with a light one, a grunt when hurt.

const CharacterVisual = preload("res://scenes/player/character_visual.gd")
const Tempo = preload("res://game/combat/tempo.gd")

const LIGHT_SHARE := 0.4

var player: Node3D
var _layer: Node
var _dead := false


func _process(_delta: float) -> void:
	var dead: bool = CharacterVisual._host_dead(player)
	if dead and not _dead:
		_say("pain", 0.0)
	_dead = dead


func clip(action: String) -> void:
	var name := action.get_slice("@", 0)
	if name.begins_with("Hit_"):
		_say("hurt", 1.0)
	elif Tempo.is_heavy(action):
		_say("strike", 1.0)
	elif Tempo.is_light(action) and randf() < LIGHT_SHARE:
		_say("swing", 5.0)


func _say(kind: String, quieter: float) -> void:
	if not is_instance_valid(_layer):
		_layer = player.find_child("BodyMotion", true, false)
	if _layer != null:
		_layer.speak(kind, quieter)
