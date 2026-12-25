extends Node3D

## A camp of enemies that comes back after a while. Drop this node into any world scene:
## every computer needs the same node, and the server fills it. Players who join late see it too.

signal cleared(camp: Node3D)

const Robot = preload("res://scenes/enemies/robot.gd")
const Bestiary = preload("res://game/combat/bestiary.gd")

## Bestiary ids, optionally with a rank, such as ["watcher", "strider:elite", "mech_scout:boss"].
@export var members: Array[String] = ["watcher", "watcher"]
@export var level := 1
@export var radius := 6.0
@export var respawn_sec := 120.0
## Enemies are only kept alive while a player is within this distance.
@export var wake_range := 90.0

var _spawner: MultiplayerSpawner
var _alive := {}
var _next := 0
var _wait := 0.0
var _check := 0.0


func _ready() -> void:
	_spawner = MultiplayerSpawner.new()
	_spawner.name = "Spawner"
	_spawner.spawn_function = _make
	add_child(_spawner)
	_spawner.spawn_path = NodePath("..")
	add_to_group("encounter")


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_wait = maxf(0.0, _wait - delta)
	_check -= delta
	if _check > 0.0:
		return
	_check = 1.0
	var near := false
	for node in get_tree().get_nodes_in_group("player"):
		if (node as Node3D).global_position.distance_to(global_position) < wake_range:
			near = true
			break
	if near and _alive.is_empty() and _wait <= 0.0:
		fill()
	elif not near and not _alive.is_empty():
		for enemy: Node in _alive.values():
			if is_instance_valid(enemy):
				enemy.queue_free()
		_alive.clear()


func fill() -> void:
	for i in members.size():
		var spot := Vector3.ZERO if members.size() == 1 else Vector3.FORWARD.rotated(Vector3.UP, TAU * i / members.size()) * radius * randf_range(0.5, 1.0)
		_add(members[i], spot)


func _add(entry: String, spot: Vector3) -> void:
	_next += 1
	var at := global_position + spot
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 12.0, at + Vector3.DOWN * 30.0, 1))
	if not hit.is_empty():
		at = hit.position + Vector3.UP * 0.1
	var enemy := _spawner.spawn({"id": _next, "kind": entry.get_slice(":", 0), "rank": entry.get_slice(":", 1) if entry.contains(":") else "normal", "level": level, "at": at})
	_alive[_next] = enemy


func _make(data: Dictionary) -> Node:
	var enemy := Robot.new()
	enemy.name = "Foe%d" % int(data.id)
	enemy.kind_id = str(data.kind)
	enemy.rank_id = str(data.rank)
	enemy.level = int(data.level)
	enemy.position = global_transform.affine_inverse() * (data.at as Vector3)
	return enemy


## A boss calls for help twice during its fight.
func reinforce(boss: Node3D) -> void:
	for i in 3:
		_add("stinger" if str(boss.kind_id).begins_with("mech") or boss._def.model.begins_with(Bestiary.KIT) else "skitter", boss.global_position - global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 3.0) * 4.0)


func member_died(enemy: Node) -> void:
	for id: int in _alive:
		if _alive[id] == enemy:
			_alive.erase(id)
			break
	if _alive.is_empty():
		_wait = respawn_sec
		cleared.emit(self)
