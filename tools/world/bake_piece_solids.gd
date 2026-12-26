extends "res://tools/world/bake_colony_solids.gd"

## The same for the pieces that planets are built from: writes scenes/places/piece_solids.gd, for a model at its own size.
## godot --headless --path . -s tools/world/bake_piece_solids.gd

const Art = preload("res://game/art.gd")


func _initialize() -> void:
	await process_frame
	var Place: GDScript = load("res://scenes/places/place.gd")
	var out := "extends RefCounted\n\n## Made by tools/world/bake_piece_solids.gd. Do not edit by hand.\n## Name of the piece: parts of [bottom, top, outline], in metres from the origin of the model.\n\nconst PARTS := {\n"
	for piece: String in Place.SOLID.keys() + Place.ROCKS:
		var stand := Node3D.new()
		root.add_child(stand)
		Art.place(stand, Place.path_of(piece))
		var box: AABB = load("res://game/world_models.gd").parent_aabb(stand)
		var parts := _cut(stand)
		stand.free()
		print("%s: %d parts, box was %s, model is %s from %s" % [piece, parts.size(), Place.SOLID.get(piece, "none"), box.size.snappedf(0.1), box.position.snappedf(0.1)])
		if not parts.is_empty():
			out += _written(piece, parts)
	var file := FileAccess.open("res://scenes/places/piece_solids.gd", FileAccess.WRITE)
	file.store_string(out + "}\n")
	file.close()
	quit()
