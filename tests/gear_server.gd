extends SceneTree

## The server for tools/arms/gear.sh: gives the first player all movement gear and a companion on request,
## and passes the network through a relay that holds every packet for DELAY milliseconds each way.

const Companions = preload("res://game/combat/companions.gd")

var _relay := UDPServer.new()
var _links: Array[Dictionary] = []
var _held: Array[Dictionary] = []
var _port := int(OS.get_environment("GEAR_PORT"))
var _delay := int(OS.get_environment("DELAY"))


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	_relay.listen(_port + 1, "127.0.0.1")
	_run()


func _run() -> void:
	while get_nodes_in_group("player").is_empty():
		await create_timer(0.2).timeout
	await create_timer(3.0).timeout
	var kit: Node = get_first_node_in_group("player")._kit
	kit.grant({"rigs": ["lift", "drift", "burst", "grip"]})
	for id: String in ["raptor", "watcher"]:
		kit.companions.append(Companions.make(id))
	kit._push_state(true)
	print("GEAR given")
	while is_instance_valid(kit):
		kit.hear("player_hurt", kit.player.global_position)
		kit.hear("dry_fire", kit.player.global_position)
		await create_timer(4.0).timeout


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec()
	_relay.poll()
	while _relay.is_connection_available():
		var up := PacketPeerUDP.new()
		up.connect_to_host("127.0.0.1", _port)
		_links.append({"down": _relay.take_connection(), "up": up})
	for link in _links:
		for pair: Array in [[link.down, link.up], [link.up, link.down]]:
			while pair[0].get_available_packet_count() > 0:
				_held.append({"at": now + _delay, "to": pair[1], "data": pair[0].get_packet()})
	while not _held.is_empty() and int(_held[0].at) <= now:
		var one: Dictionary = _held.pop_front()
		one.to.put_packet(one.data)
	return false
