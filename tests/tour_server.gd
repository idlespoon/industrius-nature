extends SceneTree

## The server of tools/tour_vehicles.sh. It sets a player beside one vehicle after another, on every world.
## TOUR limits it to terminals whose key contains the word, TOUR_KINDS to some kinds.

const Layout = preload("res://game/vehicle_layout.gd")
const Catalog = preload("res://game/vehicle_catalog.gd")

var _stops := []
var _ready_players := {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	call_deferred("_run")


func _run() -> void:
	var vehicles := root.get_node("Vehicles")
	while current_scene == null or not current_scene.has_node("Spawner"):
		await create_timer(0.5).timeout
	await create_timer(3.0).timeout
	var only := OS.get_environment("TOUR")
	var kinds := OS.get_environment("TOUR_KINDS").split(",", false)
	for spec: Dictionary in Layout.terminals_for(current_scene.scene_file_path):
		if not only.is_empty() and not str(spec.key).contains(only):
			continue
		for domain: String in spec.domains:
			for kind in Catalog.kinds(domain):
				if kinds.is_empty() or kinds.has(kind):
					_stops.append([spec, kind])
	print("TOUR %d stops" % _stops.size())
	var player := await _player(vehicles)
	for stop: Array in _stops:
		var spec: Dictionary = stop[0]
		var def := Catalog.def(stop[1])
		var at: Vector3 = spec.bay
		if str(def.domain) == Catalog.WATER:
			at.x += (def.body as Vector3).x * 0.5
		for old: Node3D in vehicles.all():
			if old.pad_key == "tour" or (old.global_position.distance_to(at) < 9.0 and not old.occupied()):
				vehicles.remove_vehicle(old)
		var craft: Node3D = vehicles.spawn_vehicle(stop[1], at, float(spec.yaw) if str(def.domain) == Catalog.WATER else vehicles.open_yaw(at, float(spec.yaw)), "tour")
		if craft == null:
			print("TOUR no room for %s at %s" % [stop[1], spec.key])
			continue
		await create_timer(0.8).timeout
		player = await _player(vehicles)
		var beside: Vector3 = craft.exit_point()
		player.global_position = beside if beside.is_finite() else craft.global_position + Vector3.UP * 4.0
		print("TOUR %s %s player at %s beside %s" % [spec.key, stop[1], player.global_position.snapped(Vector3.ONE * 0.1), beside.is_finite()])
		var began := Time.get_ticks_msec()
		var rode := false
		while Time.get_ticks_msec() - began < (60000 if rode else 25000):
			await create_timer(0.2).timeout
			if not is_instance_valid(craft):
				break
			rode = rode or craft.occupied()
			if rode and not craft.occupied():
				break
		if not rode:
			print("TOUR nobody got into %s at %s" % [stop[1], spec.key])
		await create_timer(2.5).timeout
	print("TOUR over")
	quit()


## The player who is still here. A slow client connects twice.
func _player(vehicles: Node) -> Node3D:
	while true:
		for player: Node3D in get_nodes_in_group("player"):
			if root.multiplayer.get_peers().has(player.owner_peer_id) and vehicles._listeners.has(player.owner_peer_id):
				if not _ready_players.has(player.owner_peer_id):
					_ready_players[player.owner_peer_id] = true
					await create_timer(6.0).timeout
					break
				return player
		await create_timer(0.5).timeout
	return null
