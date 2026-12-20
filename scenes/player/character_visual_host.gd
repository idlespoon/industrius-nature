extends Node3D

## Reusable presentation host. It does not own movement or combat authority.

const CharacterVisual = preload("res://scenes/player/character_visual.gd")

var animation: AnimationPlayer


func show_character(model_id: String, tone_id: String, hair_id: String = "none", role: String = "player") -> AnimationPlayer:
	if get_node_or_null("Visual") == null:
		var visual := Node3D.new()
		visual.name = "Visual"
		add_child(visual)
	animation = CharacterVisual.rebuild(self, model_id, tone_id, hair_id, role)
	return animation
