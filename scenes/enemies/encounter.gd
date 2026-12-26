extends Node3D

## A camp of enemies that comes back after a while. Drop this node into any world scene:
## every computer needs the same node, and the server fills it. Players who join late see it too.

signal cleared(camp: Node3D)

const Robot = preload("res://scenes/enemies/robot.gd")
const Bestiary = preload("res://game/combat/bestiary.gd")

## Bestiary ids, optionally with a rank, such as ["watcher", "strider:elite", "mech_scout:boss"].
## "mech_siege:boss:calm" leaves people alone until somebody shoots it.
@export var members: Array[String] = ["watcher", "watcher"]
@export var level := 1
@export var radius := 6.0
@export var respawn_sec := 120.0
## Enemies are only kept alive while a player is within this distance.
@export var wake_range := 90.0

## Players whose game has built this camp. The built-in spawner cannot be used here: it lists what exists once,
## when a player connects, and the planets' places are only built some time after that.
var _watchers := {}
var _alive := {}
var _next := 0
var _wait := 0.0
var _check := 0.0


func _ready() -> void:
	add_to_group("encounter")
	# The game opens a second connection once the world is loaded, and the server knows nobody on it yet.
	multiplayer.connected_to_server.connect(_ask)
	var peer := multiplayer.multiplayer_peer
	if peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and not multiplayer.is_server():
		_ask.call_deferred()


func _ask() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		if child is Robot:
			remove_child(child)
			child.queue_free()
	ask_for_enemies.rpc_id(1)


@rpc("any_peer", "reliable", "call_remote")
func ask_for_enemies() -> void:
	if not multiplayer.is_server():
		return
	var peer := multiplayer.get_remote_sender_id()
	_watchers[peer] = true
	for id: int in _alive:
		var enemy: Node3D = _alive[id]
		if is_instance_valid(enemy) and enemy.health.alive:
			appear.rpc_id(peer, id, enemy.kind_id, enemy.rank_id + ("/" + str(enemy.trait_id) if not enemy.trait_id.is_empty() else ""), enemy.level, enemy.global_position)


## The rank of an elite also carries its trait, as in "elite/swift".
@rpc("authority", "reliable", "call_remote")
func appear(id: int, kind: String, rank: String, enemy_level: int, at: Vector3) -> void:
	if has_node("Foe%d" % id):
		return
	add_child(_make(id, kind, rank, enemy_level, at))
	i_have.rpc_id(1, id)


@rpc("any_peer", "reliable", "call_remote")
func i_have(id: int) -> void:
	if multiplayer.is_server() and is_instance_valid(_alive.get(id)):
		_alive[id].known_by[multiplayer.get_remote_sender_id()] = true


@rpc("authority", "reliable", "call_remote")
func vanish(id: int) -> void:
	var enemy := get_node_or_null("Foe%d" % id)
	if enemy != null:
		enemy.queue_free()


## Runs on the server when an enemy is gone for good.
func _gone(id: int) -> void:
	if not is_inside_tree() or multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	for peer in _present():
		vanish.rpc_id(peer, id)


## A player's game no longer has this camp: the world or rift it stands in was taken down there. Whatever is still
## sent about its enemies would only be errors, and a slow computer drowns in them until it loses the connection.
func forget(peer: int) -> void:
	_watchers.erase(peer)
	for enemy: Variant in _alive.values():
		if is_instance_valid(enemy):
			enemy.known_by.erase(peer)


func _present() -> Array[int]:
	var here := multiplayer.get_peers()
	var out: Array[int] = []
	for peer: int in _watchers.keys():
		if here.has(peer):
			out.append(peer)
		else:
			_watchers.erase(peer)
	return out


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
	var space := get_world_3d().direct_space_state
	# Under a roof the search starts below it, so that a cave's enemies do not end up on the hill above.
	var top := global_position + Vector3.UP * 0.5
	var roof := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.UP * 12.0, 1))
	# Nobody starts inside a wall: stop short of whatever stands between the middle and the spot.
	var reach := spot.length()
	if reach > 0.1 and not roof.is_empty():
		var body := float(Bestiary.kind(entry.get_slice(":", 0)).radius) + 0.4
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(top + Vector3.UP * 0.5, top + Vector3.UP * 0.5 + spot / reach * (reach + body), 1))
		if not wall.is_empty():
			at = global_position + spot / reach * maxf(0.0, top.distance_to(wall.position) - body)
	var high := 12.0
	if not roof.is_empty():
		# A cave's ceiling comes down towards its edges.
		var own := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.UP * 13.0, 1))
		high = 1.0 if own.is_empty() else maxf(1.0, float(own.position.y) - at.y - 0.3)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * high, at + Vector3.DOWN * 30.0, 1))
	if not hit.is_empty():
		at = hit.position + Vector3.UP * 0.1
	var kind := entry.get_slice(":", 0)
	var rank := entry.get_slice(":", 1) if entry.contains(":") else "normal"
	if rank == "elite":
		rank += "/" + str(Bestiary.TRAITS.keys().pick_random())
	var enemy := _make(_next, kind, rank, level, at)
	enemy.calm = entry.ends_with(":calm") # only the server thinks for its enemies
	add_child(enemy)
	enemy.tree_exited.connect(_gone.bind(_next))
	_alive[_next] = enemy
	for peer in _present():
		appear.rpc_id(peer, _next, kind, rank, level, at)


func _make(id: int, kind: String, rank: String, enemy_level: int, at: Vector3) -> Node3D:
	var enemy := Robot.new()
	enemy.name = "Foe%d" % id
	enemy.kind_id = kind
	enemy.rank_id = rank.get_slice("/", 0)
	enemy.trait_id = rank.get_slice("/", 1) if rank.contains("/") else ""
	enemy.level = enemy_level
	enemy.position = global_transform.affine_inverse() * at
	return enemy


## A boss calls for help twice during its fight.
func reinforce(boss: Node3D) -> void:
	# Two for someone alone, one more for each friend in the fight.
	var near := get_tree().get_nodes_in_group("player").filter(func(one: Node3D) -> bool: return one.global_position.distance_to(boss.global_position) < 45.0).size()
	var count := clampi(near + 1, 2, 5)
	for i in count:
		_add("stinger" if str(boss.kind_id).begins_with("mech") or boss._def.model.begins_with(Bestiary.KIT) else "skitter", boss.global_position - global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / count) * 4.0)


func member_died(enemy: Node) -> void:
	for id: int in _alive:
		if _alive[id] == enemy:
			_alive.erase(id)
			break
	if _alive.is_empty():
		_wait = respawn_sec
		for node in get_tree().get_nodes_in_group("player"):
			if node.has_node("Kit") and node.is_alive() and (node as Node3D).global_position.distance_to(global_position) < 45.0:
				node.get_node("Kit").note_deed("camps", str(name))
		cleared.emit(self)
