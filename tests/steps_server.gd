extends SceneTree

## The server for tools/arms/steps.sh. Its network passes through a relay that holds every packet for DELAY
## milliseconds each way, and now and then a little longer.

var _relay := UDPServer.new()
var _links: Array[Dictionary] = []
var _held: Array[Dictionary] = []
var _port := int(OS.get_environment("STEPS_PORT"))
var _delay := int(OS.get_environment("DELAY"))


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	_relay.listen(_port + 1, "127.0.0.1")


func _process(_delta: float) -> bool:
	for node in get_nodes_in_group("player"):
		if node._health == null:
			continue
		if not node.has_meta("watched"):
			node.set_meta("watched", true)
			node._health.died.connect(func(_by: int = 0) -> void: print("STEPS the player was killed at %s and starts again at %s" % [node.global_position.snappedf(0.1), node._respawn_at.snappedf(0.1)]))
		# This measures walking, so the camps may not kill the player. MORTAL=1 lets them.
		if not OS.has_environment("MORTAL"):
			node._health.current = node._health.max_health
	var now := Time.get_ticks_msec()
	_relay.poll()
	while _relay.is_connection_available():
		var up := PacketPeerUDP.new()
		up.connect_to_host("127.0.0.1", _port)
		_links.append({"down": _relay.take_connection(), "up": up})
	for link in _links:
		for pair: Array in [[link.down, link.up], [link.up, link.down]]:
			while pair[0].get_available_packet_count() > 0:
				_held.append({"at": now + _delay + (25 if randf() < 0.05 else 0), "to": pair[1], "data": pair[0].get_packet()})
	while not _held.is_empty() and int(_held[0].at) <= now:
		var one: Dictionary = _held.pop_front()
		one.to.put_packet(one.data)
	return false
