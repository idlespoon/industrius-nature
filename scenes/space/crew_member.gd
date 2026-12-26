extends "res://scenes/places/resident.gd"

## Somebody who works aboard a ship. The medic also treats whoever comes to talk.

const Crew = preload("res://game/crew.gd")


static func make(id: String) -> Node3D:
	var who: Dictionary = Crew.PEOPLE[id]
	var node: Node3D = load("res://scenes/space/crew_member.gd").new()
	node.name = "Crew_" + id
	node.npc_id = "crew_" + id
	node.display_name = who.name
	node.look = "res://assets/scifi_runtime/worlds/people/%s.gltf" % who.look
	node.role = Crew.ROLES[who.role].name
	node.talk = {"lines": who.lines}
	return node


func _open_for(peer_id: int) -> void:
	var player := _player_for(peer_id)
	if player != null and can_reach(player.global_position) and float(Crew.PEOPLE[npc_id.trim_prefix("crew_")].adds.get("heal", 0.0)) > 0.0:
		player.server_treat()
	super(peer_id)
