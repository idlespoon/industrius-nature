extends Node3D

## A door, hatch or cave mouth that takes a player somewhere else on the same site. The server checks
## the distance and moves them, so clients cannot travel on their own.

@export var prompt_text := "Enter"
@export var max_range := 3.6

## Where the player comes out, relative to this node's parent, and which way they look.
var to := Vector3.ZERO
var facing := 0.0
var size := Vector3(2.4, 2.6, 0.8)


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("passage")
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 4
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	add_child(body)


func can_reach(from_position: Vector3) -> bool:
	return global_position.distance_to(from_position + Vector3(0, 0.9, 0)) <= max_range + maxf(size.x, size.z) * 0.25


func focus_point() -> Vector3:
	return global_position


@rpc("any_peer", "reliable", "call_remote")
func request_interact() -> void:
	if multiplayer.is_server():
		apply_interact_for_test(multiplayer.get_remote_sender_id(), Vector3.INF)


func apply_interact_for_test(peer_id: int, from_position: Vector3) -> bool:
	var fleet := get_node_or_null("/root/Fleet")
	var player: Node3D = fleet.player_of(peer_id) if fleet != null else null
	if player == null or not can_reach(player.global_position if from_position == Vector3.INF else from_position):
		return false
	fleet.move_player(player, (get_parent() as Node3D).to_global(to), deg_to_rad(facing))
	return true
