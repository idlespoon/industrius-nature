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


func skill_nodes() -> Array[Dictionary]:
	return [
		{"id": "haul", "title": "Haul", "branch": "Field", "icon_id": "item.wood", "cost": 1, "requires": ""},
		{"id": "harvest", "title": "Harvest", "branch": "Field", "icon_id": "tool.primitive_axe", "cost": 1, "requires": "haul"},
		{"id": "craft", "title": "Craft", "branch": "Workshop", "icon_id": "item.fastener", "cost": 1, "requires": ""},
		{"id": "smelt", "title": "Smelt", "branch": "Workshop", "icon_id": "item.iron_ingot", "cost": 1, "requires": "craft"},
		{"id": "frame", "title": "Frame", "branch": "Build", "icon_id": "item.wood_plank", "cost": 1, "requires": ""},
		{"id": "outfit", "title": "Outfit", "branch": "Build", "icon_id": "item.machine_frame", "cost": 2, "requires": "frame"},
	]
