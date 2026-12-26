extends RefCounted

## The home valley draws its trees in batches, apart from the trunks that stop a player. A trunk that makes room for
## a building takes its picture along with this, and gets it back once the building is packed up.

var grove: Node3D
var _trees := [] # [where it stands, batch, number in the batch, how it was drawn]
var _gone := {} # trunk -> its rows of _trees


## True when the trees were planted since the last call, so the clearing has to be done again.
func look_for(world: Node) -> bool:
	var found := world.get_node_or_null("ValleyLook/Grove") as Node3D if world != null else null
	if found == null or found == grove:
		return false
	grove = found
	_trees.clear()
	_gone.clear()
	for node: Node in grove.get_children():
		if node is MultiMeshInstance3D:
			for i in node.multimesh.instance_count:
				var drawn: Transform3D = node.multimesh.get_instance_transform(i)
				_trees.append([Vector2(drawn.origin.x, drawn.origin.z), node.multimesh, i, drawn])
	return true


## These trunks are cleared away now, and no others.
func clear_only(trunks: Dictionary) -> void:
	if not is_instance_valid(grove):
		return
	for trunk: Variant in _gone.keys():
		if not is_instance_valid(trunk) or not trunks.has(trunk):
			for row: Array in _gone[trunk]:
				row[1].set_instance_transform(row[2], row[3])
			_gone.erase(trunk)
	for trunk: Node3D in trunks:
		if _gone.has(trunk):
			continue
		var foot := Vector2(trunk.global_position.x, trunk.global_position.z)
		_gone[trunk] = _trees.filter(func(row: Array) -> bool: return foot.distance_to(row[0]) < 0.2)
		for row: Array in _gone[trunk]:
			row[1].set_instance_transform(row[2], Transform3D((row[3] as Transform3D).basis.scaled(Vector3.ONE * 0.0001), row[3].origin))


## How many are drawn within a turned rectangle; for tests.
func drawn_in(turn: Basis, half: Vector2, spot: Vector3) -> int:
	return _trees.filter(func(row: Array) -> bool:
		var near: Vector3 = (row[3].origin - spot) * turn
		return absf(near.x) < half.x and absf(near.z) < half.y and row[1].get_instance_transform(row[2]).basis.get_scale().x > 0.01).size()
