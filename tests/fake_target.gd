extends Node3D

## Stands still and remembers what hit it.

var taken := 0.0
var by := 0


func _ready() -> void:
	add_to_group("enemy")


func server_receive_damage(amount: float, peer: int) -> void:
	taken += amount
	by = peer
