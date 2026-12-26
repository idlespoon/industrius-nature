extends "res://scenes/enemies/encounter.gd"

## Enemies made from the admin console. A camp without a place: it never fills itself again, and lets go of
## enemies nobody is near to.

const LIMIT := 40


func _ready() -> void:
	members = []
	super()


func alive() -> int:
	return _alive.size()


func spawn_at(kind: String, rank: String, enemy_level: int, at: Vector3) -> void:
	_next += 1
	var id := _next
	var enemy := _make(id, kind, rank, enemy_level, at)
	add_child(enemy)
	enemy.tree_exited.connect(_gone.bind(id))
	_alive[id] = enemy
	for peer in _present():
		appear.rpc_id(peer, id, kind, rank, enemy_level, at)


func clear_all() -> int:
	var count := 0
	for enemy: Variant in _alive.values():
		if is_instance_valid(enemy):
			enemy.queue_free()
			count += 1
	_alive.clear()
	return count


func reinforce(boss: Node3D) -> void:
	for i in 2:
		spawn_at("stinger" if str(boss.kind_id).begins_with("mech") else "skitter", "normal", int(boss.level), boss.global_position + Vector3.FORWARD.rotated(Vector3.UP, PI * i) * 4.0)


func _physics_process(delta: float) -> void:
	if multiplayer.multiplayer_peer == null or not multiplayer.is_server():
		return
	_check -= delta
	if _check > 0.0:
		return
	_check = 1.0
	var players := get_tree().get_nodes_in_group("player")
	for id: int in _alive.keys():
		var enemy: Variant = _alive[id]
		if not is_instance_valid(enemy):
			_alive.erase(id)
		elif not players.any(func(one: Node3D) -> bool: return one.global_position.distance_to(enemy.global_position) < 150.0):
			_alive.erase(id)
			enemy.queue_free()
