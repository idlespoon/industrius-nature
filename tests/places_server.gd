extends SceneTree

## The server for tests/places_walk.sh: an ordinary galaxy server that also puts the player wherever the
## test asks, through a file, so that a walk does not have to begin with a flight.

var order := OS.get_environment("WALK_OUT") + "/goto.txt"


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	while true:
		await create_timer(0.1).timeout
		if OS.get_environment("WALK_SITE").begins_with("far_") and not get_nodes_in_group("player").is_empty(): # nobody has flown there
			root.get_node("Fleet").wilds.open(OS.get_environment("WALK_SITE"))
		var tired := OS.get_environment("WALK_OUT") + "/strain.txt" # sets how much a suit has taken
		if FileAccess.file_exists(tired) and not get_nodes_in_group("player").is_empty():
			root.get_node("Fleet").wilds.strain[int(get_nodes_in_group("player")[0].owner_peer_id)] = float(FileAccess.get_file_as_string(tired))
			DirAccess.remove_absolute(tired)
		if FileAccess.file_exists(order):
			var spot := FileAccess.get_file_as_string(order).split_floats(",")
			var players := get_nodes_in_group("player")
			if spot.size() < 3 or players.is_empty():
				continue
			root.get_node("Fleet").move_player(players[0], Vector3(spot[0], spot[1], spot[2]), 0.0)
			DirAccess.remove_absolute(order)


var _last_frame := 0
var _next_note := 0


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec()
	if now - _last_frame > 500 and _last_frame > 0:
		var players := get_nodes_in_group("player")
		print("at a server halt of ", now - _last_frame, " ms, ", players[0].global_position if not players.is_empty() else "nobody here", "  %.1f s" % (now * 0.001))
	var net: MultiplayerPeer = root.multiplayer.multiplayer_peer
	if net is ENetMultiplayerPeer and now > _next_note:
		_next_note = now + 2000
		for id in root.multiplayer.get_peers():
			var line: ENetPacketPeer = net.get_peer(id)
			print("at link: rtt %s loss %s unanswered %s last heard %s ago  %.1f s" % [line.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME), line.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS), line.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE), line.get_statistic(ENetPacketPeer.PEER_LAST_ROUND_TRIP_TIME), now * 0.001])
	_last_frame = now
	return false
