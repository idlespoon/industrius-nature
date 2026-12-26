extends Node3D

## A control that belongs to a ship: pilot seat, star map, airlock, hatch and so on. What it does is
## decided by the fleet on the server.

@export var prompt_text := "Use"
@export var max_range := 3.2

var slot := 0
var action := ""


static func make(label: String, ship_slot: int, what: String, prompt: String, size: Vector3, at: Vector3) -> Node3D:
	var node: Node3D = load("res://scenes/space/ship_console.gd").new()
	node.name = label
	node.slot = ship_slot
	node.action = what
	node.prompt_text = prompt
	node.position = at
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 4
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	node.add_child(body)
	return node


func _ready() -> void:
	add_to_group("interactable")


func can_reach(from_position: Vector3) -> bool:
	return global_position.distance_to(from_position + Vector3(0, 0.9, 0)) <= max_range


func focus_point() -> Vector3:
	return global_position


@rpc("any_peer", "reliable", "call_remote")
func request_interact() -> void:
	if multiplayer.is_server():
		var peer_id := multiplayer.get_remote_sender_id()
		# On a busy server a player can still be a few steps behind where they see themselves: wait for them.
		for i in 10:
			if apply_interact_for_test(peer_id, Vector3.INF):
				if i > 0:
					print("Peer %d reached %s after %.1f s" % [peer_id, name, i * 0.2])
				return
			var player: Node3D = Fleet.player_of(peer_id)
			if player == null or player.global_position.distance_to(global_position) > max_range + 8.0:
				break
			await get_tree().create_timer(0.2).timeout
		var still: Node3D = Fleet.player_of(peer_id)
		if still != null:
			print("Peer %d is out of reach of %s: %.1f m away, at %s here" % [peer_id, name, still.global_position.distance_to(global_position), still.global_position])


func apply_interact_for_test(peer_id: int, from_position: Vector3) -> bool:
	var player: Node3D = Fleet.player_of(peer_id)
	if player == null:
		return false
	if not can_reach(player.global_position if from_position == Vector3.INF else from_position):
		return false
	Fleet.use_console(slot, action, peer_id)
	return true
