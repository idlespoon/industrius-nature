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
			node._motion.acted.connect(func(kind: int) -> void: print("STEPS   server: act %d at %s, breath %.0f" % [kind, node.global_position.snappedf(0.01), node._motion.stamina]))
			node._health.died.connect(func(_by: int = 0) -> void: print("STEPS the player was killed at %s and starts again at %s" % [node.global_position.snappedf(0.1), node._respawn_at.snappedf(0.1)]))
		if node._motion.taken != int(node.get_meta("taken", 0)):
			node.set_meta("taken", node._motion.taken)
			if node._motion.act == 0:
				print("STEPS   server: wish %d refused at %s, breath %.0f, floor %s" % [(node._motion.taken >> 3) & 7, node.global_position.snappedf(0.01), node._motion.stamina, node.is_on_floor()])
		# This measures walking, so the camps may not kill the player. MORTAL=1 lets them.
		if not OS.has_environment("MORTAL"):
			node._health.current = node._health.max_health
	# A hit from behind pushes a climber off the way, and then the test says nothing about climbing.
	if OS.get_environment("CLIENT") == "climb_client" and not OS.has_environment("MORTAL"):
		for node in get_nodes_in_group("encounter") + get_nodes_in_group("enemy"):
			node.queue_free()
	_obey()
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


## Tests can ask for things only a server can do, through a file named in ORDERS: "lift 9" puts every player that many
## metres up, "shift 1 0 0" moves them, "place 1 0 0" puts them there, "hurt 80" takes health, "calm" stops all enemies, "enemy" puts something hostile in front of them.
func _obey() -> void:
	var path := OS.get_environment("ORDERS")
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	var words := FileAccess.get_file_as_string(path).strip_edges().split(" ")
	if not words[0] in ["lift", "shift", "enemy", "spent", "place", "calm"]:
		return
	DirAccess.remove_absolute(path)
	# Hits would count as movements, so between "calm" and "enemy" they all stand still.
	if words[0] in ["calm", "enemy"]:
		for node in get_nodes_in_group("encounter") + get_nodes_in_group("enemy"):
			node.process_mode = Node.PROCESS_MODE_DISABLED if words[0] == "calm" else Node.PROCESS_MODE_INHERIT
	for p in get_nodes_in_group("player"):
		# Somebody who only watches stays where they are.
		if "beta" in str(p.character_id):
			continue
		match words[0]:
			"lift":
				p.global_position.y += float(words[1])
			"shift":
				p.global_position += Vector3(float(words[1]), float(words[2]), float(words[3]))
			"place":
				p.global_position = Vector3(float(words[1]), float(words[2]), float(words[3]))
				p.velocity = Vector3.ZERO
			"spent":
				p._motion.stamina = 0.0
				p._motion.client_stamina.rpc_id(int(p.owner_peer_id), 0.0)
			"enemy":
				var near := get_nodes_in_group("enemy")
				if not near.is_empty():
					near[0].global_position = p.global_position + Vector3(4, 0.2, -4)
	print("STEPS did ", " ".join(words))
