extends "res://scenes/places/resident.gd"

## A character of the story. Looks like the other residents, but the Journal decides what they say.

func _open_for(peer_id: int) -> void:
	var player := _player_for(peer_id)
	if player != null and can_reach(player.global_position):
		Journal.talk(player, npc_id)
