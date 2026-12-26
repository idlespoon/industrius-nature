extends Node

## Puts a player beside the ship on the ground at once. net/pods.gd takes its place.

var fleet: Node


func ride_down(player: Node3D, data: Dictionary) -> bool:
	fleet.leave(player, data)
	return true


## Nobody rides here.
func ride_of(_peer_id: int) -> Dictionary:
	return {}
