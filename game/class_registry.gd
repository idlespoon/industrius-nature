extends Node

## Classes and the shared skill tree. What each class does in a fight is in game/combat/abilities.gd.

const Abilities = preload("res://game/combat/abilities.gd")


func class_ids() -> PackedStringArray:
	return PackedStringArray(Abilities.CLASSES.keys())


func class_def(class_id: String) -> Dictionary:
	var id := class_id if Abilities.CLASSES.has(class_id) else "survivor"
	var out: Dictionary = (Abilities.CLASSES[id] as Dictionary).duplicate(true)
	out.id = id
	return out
