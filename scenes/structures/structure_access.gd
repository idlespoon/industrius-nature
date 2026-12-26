extends Node3D

## Holds a vault or a machine in a structure and answers who may open it. See levels in net/structures.gd.

var index := 0
var need := 1


func setup(structure_index: int, level: int) -> void:
	index = structure_index
	need = level


func can_use(character_id: String) -> bool:
	return Fleet.structures.level(index, character_id) >= need
