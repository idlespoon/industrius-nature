extends Node3D

## Small Terrain3D landscape. Everything visible is saved in terrain_hill.tscn and
## world/terrain_hill, so it can be sculpted and rearranged in the editor.

const GroundEdge = preload("res://game/ground_edge.gd")


func _ready() -> void:
	if not _terrain_ready():
		# A flat stand-in would hide the fault and let players drift from the server, so stop instead.
		push_error("Terrain3D ground did not load. Run tools/install_worldbuilding_plugins.ps1.")
		if Session.mode == "server":
			Session.write_report("FAIL terrain missing")
			get_tree().quit(1)
		return
	GroundEdge.keep_closed($Terrain3D)
	if Session.mode == "server":
		_start_server()
	elif multiplayer.multiplayer_peer != null and not multiplayer.is_server():
		_request_player()


func _terrain_ready() -> bool:
	var terrain := get_node_or_null("Terrain3D")
	return terrain != null and terrain.is_class("Terrain3D") and terrain.data.get_region_count() > 0


func _start_server() -> void:
	# The first frames build every collision shape and can take many seconds. Someone who joins during
	# that time gets a connection that resends lost messages far too late, and is dropped.
	for i in 3:
		await get_tree().process_frame
	var err := Session.start_server()
	if err != OK:
		Session.write_report("FAIL listen %s" % error_string(err))
		get_tree().quit(1)
		return
	err = Persist.boot_server()
	if err != OK:
		Session.write_report("FAIL persist %s" % error_string(err))
		get_tree().quit(1)
		return
	_prepare_world()
	Session.write_report("LISTENING")


## Runs on the server once it is up, before players can join. Larger worlds fill in their contents here.
func _prepare_world() -> void:
	pass


func _request_player() -> void:
	# Loading the world blocks this computer for a while, which the old connection takes for a slow network.
	if not await Session.freshen_connection() or not is_inside_tree():
		return
	$Spawner.warm_link()
	if Session.playtest_join:
		$Spawner.request_join.rpc_id(1, Session.protocol, Session.display_name, Session.credential, Session.discriminator)
	else:
		$Spawner.request_spawn.rpc_id(1, Session.character_id, Session.dev_token)
