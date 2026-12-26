extends SceneTree

## The server for looking at pods (SERVER=pod_host with tests/tour.sh): takes the ship of alpha wherever the client
## asks, by a file "go.txt" with a site in TOUR_OUT, and puts a crowd of ships and riders at home with CROWD=1.


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	await create_timer(1.0).timeout
	var fleet := root.get_node("Fleet")
	var wish := OS.get_environment("TOUR_OUT") + "/go.txt"
	while true:
		await create_timer(0.3).timeout
		if fleet.world == null or not FileAccess.file_exists(wish):
			continue
		var words := FileAccess.get_file_as_string(wish).strip_edges().split(" ")
		DirAccess.remove_absolute(wish)
		var ship: Dictionary = fleet.ship_of("alpha")
		if words[0] == "to":
			for player: Node3D in get_nodes_in_group("player"):
				fleet.move_player(player, Vector3(float(words[1]), float(words[2]), float(words[3])), float(words[4]))
		elif words[0] == "fly": # in front of a world, with alpha in the seat
			fleet.wilds.open(words[1])
			var spec: Dictionary = fleet.Galaxy.SITES[words[1]]
			ship.merge({"mode": "flying", "site": "", "system": spec.system, "pos": fleet.Galaxy.orbit_point(str(spec.system), str(spec.body), 3), "speed": 0.0, "throttle": 0.0, "course": "", "pilot": int(get_nodes_in_group("player")[0].owner_peer_id)}, true)
			fleet._broadcast()
		elif words[0] == "fuel":
			ship.fuel = 1000.0
			fleet._broadcast()
		elif words[0] == "town": # a settlement of alpha near where they stand
			var land: Node = fleet.structures
			var found: Dictionary = land.find_spot("settlement", get_nodes_in_group("player")[0].global_position)
			print("FOUNDED ", land.raise("alpha", "Alpha", "settlement", found, 0) if not found.is_empty() else -1)
		elif words[0] == "crowd":
			for i in 16:
				var one: Dictionary = fleet.create_ship("crowd%d" % i, "Crowd %d" % i, ["wayfarer", "corsair", "leviathan", "drover"][i % 4])
				fleet.pods.hold(one, str(ship.site), true)
			fleet._broadcast()
			_crowd(fleet, str(ship.site))
		else:
			print("BROUGHT ", words[0], " ", fleet.bring_to(ship, words[0]))


## Pods without riders, up and down for half a minute, as other people's look.
func _crowd(fleet: Node, site: String) -> void:
	var pods: Node = fleet.pods
	var station: Node3D = pods.station(site)
	for i in 40:
		var up := i % 2 == 0
		var now: float = pods.Clock.now()
		var spot: Dictionary = pods._book(station, Vector3.INF, now + (1.4 if up else 15.4))
		pods.rides[pods._next] = {"id": pods._next, "peer": 0, "cid": "", "slot": int(fleet.ship_of("crowd%d" % (i % 16)).slot), "up": up, "site": site, "station": station.key, "tube": spot.tube, "at": station.bay(spot.tube), "exit": station.exit_of(spot.tube), "yaw": 0.0, "start": float(spot.time) - (0.0 if up else 14.0), "open": false}
		pods._next += 1
		pods._tell_all()
		await create_timer(0.8).timeout
