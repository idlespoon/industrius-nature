extends Node

## Display classes and a shared skill tree used by the prototype UI.


func class_ids() -> PackedStringArray:
	return PackedStringArray(["survivor", "builder", "smith", "scout"])


func class_def(class_id: String) -> Dictionary:
	match class_id:
		"builder":
			return {"id": "builder", "title": "Builder", "summary": "Reads structure costs and placement rules.", "icon_id": "item.wood_plank"}
		"smith":
			return {"id": "smith", "title": "Smith", "summary": "Focuses on furnaces, plates, and station kits.", "icon_id": "item.iron_plate"}
		"scout":
			return {"id": "scout", "title": "Scout", "summary": "Tracks routes, harvests, and field supplies.", "icon_id": "item.ration_pack"}
		_:
			return {"id": "survivor", "title": "Survivor", "summary": "A balanced start with no locked specialty.", "icon_id": "item.scrap_metal"}


func skill_nodes() -> Array[Dictionary]:
	return [
		{"id": "haul", "title": "Haul", "branch": "Field", "icon_id": "item.wood", "cost": 1, "requires": ""},
		{"id": "harvest", "title": "Harvest", "branch": "Field", "icon_id": "tool.primitive_axe", "cost": 1, "requires": "haul"},
		{"id": "craft", "title": "Craft", "branch": "Workshop", "icon_id": "item.fastener", "cost": 1, "requires": ""},
		{"id": "smelt", "title": "Smelt", "branch": "Workshop", "icon_id": "item.iron_ingot", "cost": 1, "requires": "craft"},
		{"id": "frame", "title": "Frame", "branch": "Build", "icon_id": "item.wood_plank", "cost": 1, "requires": ""},
		{"id": "outfit", "title": "Outfit", "branch": "Build", "icon_id": "item.machine_frame", "cost": 2, "requires": "frame"},
	]
