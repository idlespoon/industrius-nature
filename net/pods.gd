extends Node

## Pods carry people between the ground and ships, so that a ship needs no place on the ground of a settlement.
## Nobody waits for a free pod: whoever calls one is aboard at once, in a cabin of their own high above the worlds.
## Tubes and what is seen outside only decide how many seconds later it leaves. The server decides everything here;
## clients get the list of rides and draw it, see scenes/space/pod_view.gd.

const Galaxy = preload("res://game/galaxy.gd")
const Path = preload("res://game/pod_path.gd")
const Clock = preload("res://game/clock.gd")
const Station = preload("res://scenes/space/pod_station.gd")

## Cabins are beside the last ship berth, above every world.
const CABINS := Vector3(19120, 2000, -500)
const IN_ROW := 80
const APART := 3.2
const REACH := 5.0

signal changed
## For the panel of the player at this computer.
signal offered(state: Dictionary)

var fleet: Node
var rides := {} # id -> {id, peer, cid, up, slot, site, at: Transform3D, exit: Vector3, yaw, start, station, open}
var _next := 1
var _busy := {} # "station:tube" -> the moment the last pod booked there is out of the way
var _rode := {} # character id -> true once they have seen a whole ride
var _floor: StaticBody3D


func setup(owner_fleet: Node) -> void:
	fleet = owner_fleet


func reset() -> void:
	rides.clear()
	_busy.clear()
	_rode.clear()
	if is_instance_valid(_floor):
		_floor.queue_free()
	_floor = null
	if fleet.world == null:
		return
	_floor = StaticBody3D.new()
	_floor.name = "PodCabins"
	_floor.collision_layer = 1
	_floor.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(IN_ROW * APART + 8.0, 1.0, 60.0)
	_floor.add_child(shape)
	_floor.position = CABINS + Vector3(IN_ROW * APART * 0.5, -0.5, 0)
	fleet.world.add_child(_floor)


# --- lookups -----------------------------------------------------------------------------------

func ride_of(peer_id: int) -> Dictionary:
	for id: int in rides:
		if int(rides[id].peer) == peer_id:
			return rides[id]
	return {}


static func in_cabin(point: Vector3) -> bool:
	return absf(point.y - CABINS.y) < 60.0 and point.x > CABINS.x - 10.0


static func cabin(id: int) -> Vector3:
	var place := id % (IN_ROW * 12)
	return CABINS + Vector3((place % IN_ROW) * APART, 0.1, (place / IN_ROW - 6) * APART)


func stations() -> Array:
	return get_tree().get_nodes_in_group("pod_station").filter(func(s: Node) -> bool: return s.is_inside_tree() and not s.is_queued_for_deletion())


func station(key: String) -> Node3D:
	for one: Node3D in stations():
		if one.key == key:
			return one
	return null


func station_near(point: Vector3) -> Node3D:
	for one: Node3D in stations():
		if one.near(point):
			return one
	return null


## True while somebody is on the way to or from this world, so that it stays open.
func busy(site: String) -> bool:
	return rides.values().any(func(ride: Dictionary) -> bool: return str(ride.site) == site)


# --- ships in orbit ----------------------------------------------------------------------------

## Ships wait side by side above a place, each in a spot of its own, however many there are.
static func hold_point(site: String, slot: int) -> Vector3:
	var spec: Dictionary = Galaxy.SITES[site]
	var first := Galaxy.orbit_point(str(spec.system), str(spec.body), 2)
	var middle: Vector3 = Galaxy.body(str(spec.system), str(spec.body)).at
	var out := (first - middle).normalized()
	var side := out.cross(Vector3.UP).normalized()
	var up := side.cross(out)
	var row := slot / 12
	return first + side * ((slot % 12) - 5.5 + (row % 2) * 0.5) * 62.0 + up * (row * 44.0) + out * (row * 30.0)


## The planet lies to the left and below, so it fills the windows without hiding the stars.
static func hold_turn(site: String, slot: int) -> Quaternion:
	var spec: Dictionary = Galaxy.SITES[site]
	var down: Vector3 = (Galaxy.body(str(spec.system), str(spec.body)).at - hold_point(site, slot)).normalized()
	var ahead := down.cross(Vector3.UP).normalized() * 0.8 + down * 0.6
	return Quaternion(Basis.looking_at(ahead.normalized() + Vector3(0, 0.12, 0), Vector3.UP))


## The ship waits above a place from now on. at_once: it is there already, or else it glides there.
func hold(data: Dictionary, site: String, at_once := false) -> void:
	data.merge({"site": site, "last_site": site, "system": str(Galaxy.SITES[site].system), "mode": fleet.ORBIT, "timer": 0.0, "target": "", "course": "", "throttle": 0.0, "speed": 0.0,
		"stick": Vector3.ZERO, "spin": Vector3.ZERO, "boost": false, "firing": false}, true)
	data.erase("spot")
	if at_once:
		data.pos = hold_point(site, int(data.slot))
		data.rot = hold_turn(site, int(data.slot))


func drift(data: Dictionary, delta: float) -> void:
	var goal := hold_point(str(data.site), int(data.slot))
	var way := goal - (data.pos as Vector3)
	data.gliding = way.length() > 0.5
	if not data.gliding:
		return
	var step := 1.0 - exp(-0.9 * delta)
	data.pos = (data.pos as Vector3) + way * step if way.length() > 2.0 else goal
	data.rot = (data.rot as Quaternion).slerp(hold_turn(str(data.site), int(data.slot)), step).normalized()


# --- riding ------------------------------------------------------------------------------------

## Somebody stands at a terminal. With one ship to go to, they are on their way.
func use_terminal(player: Node3D) -> void:
	var peer_id := int(player.owner_peer_id)
	var ships := choices(player)
	if ships.is_empty():
		fleet.tell(peer_id, "No ship answers. You have none, and none here is open to visitors.")
	elif ships.size() == 1 or not fleet._remote(peer_id):
		ride_up(player, fleet.ship(int(ships[0].slot)))
	else:
		_offer.rpc_id(peer_id, {"ships": ships, "place": str(Galaxy.SITES.get(Galaxy.site_at(player.global_position), {}).get("name", ""))})


## The ships somebody can ride to: their own wherever it is, then open ones of friends, then other open ones here.
func choices(player: Node3D) -> Array:
	var cid := str(player.character_id)
	var here := Galaxy.site_at(player.global_position)
	var company: Node = get_node_or_null("/root/Journal").get("company") if has_node("/root/Journal") else null
	var out := []
	for slot: int in fleet.ships:
		var data: Dictionary = fleet.ships[slot]
		var mine := str(data.owner) == cid
		if not mine and (bool(data.locked) or str(data.site) != here or not str(data.mode) in [fleet.ORBIT, fleet.DOCKED]):
			continue
		var friend := false
		if not mine and company != null:
			var crew: String = company.crew_of(cid)
			var group: int = company.group_of(cid)
			friend = not crew.is_empty() and bool(company.is_in_crew(str(data.owner), crew)) or group != 0 and group == int(company.group_of(str(data.owner)))
		out.append({"slot": slot, "name": str(data.name), "hull": str(data.hull_id), "rank": 0 if mine else (1 if friend else 2), "where": where(data)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rank < b.rank or a.rank == b.rank and a.name.naturalnocasecmp_to(b.name) < 0)
	return out


func where(data: Dictionary) -> String:
	var site := str(data.site)
	match str(data.mode):
		fleet.ORBIT:
			return "In orbit above %s" % Galaxy.SITES[site].name
		fleet.DOCKED:
			return "Landed on %s" % Galaxy.SITES[site].name
	return "In flight, %s system" % Galaxy.SYSTEMS[str(data.system)].name


@rpc("authority", "reliable", "call_remote")
func _offer(state: Dictionary) -> void:
	offered.emit(state)


@rpc("any_peer", "reliable", "call_remote")
func request_ride(slot: int) -> void:
	if not multiplayer.is_server():
		return
	var player: Node3D = fleet.player_of(multiplayer.get_remote_sender_id())
	if player != null and choices(player).any(func(one: Dictionary) -> bool: return int(one.slot) == slot):
		ride_up(player, fleet.ship(slot))


func _may_ride(player: Node3D) -> bool:
	return player != null and player.is_alive() and str(player.get("held_by")).is_empty() and player.get("riding") == null and ride_of(int(player.owner_peer_id)).is_empty()


func ride_up(player: Node3D, data: Dictionary) -> bool:
	if data.is_empty() or not _may_ride(player):
		return false
	var from := station_near(player.global_position)
	if from == null:
		return false
	var spot := _book(from, player.global_position, Clock.now() + Path.SEAL_SEC)
	_begin(player, data, {"up": true, "site": Galaxy.site_at(player.global_position), "station": from.key, "tube": spot.tube, "at": from.bay(spot.tube), "exit": from.exit_of(spot.tube), "yaw": from.yaw(), "start": spot.time, "open": false})
	return true


func ride_down(player: Node3D, data: Dictionary) -> bool:
	if data.is_empty() or not _may_ride(player):
		return false
	var site := str(data.site)
	if not fleet.wilds.open(site):
		fleet.tell(int(player.owner_peer_id), "Four other expeditions hold every landing beacon. Wait in orbit until one leaves.")
		return false
	var start := Clock.now() + Path.SEAL_SEC
	var ride := {"up": false, "site": site, "start": start, "station": "", "tube": 0, "at": Transform3D.IDENTITY, "exit": Vector3.INF, "yaw": 0.0, "open": false}
	var to := station(site)
	if to != null:
		_aim(ride, to, start)
	_begin(player, data, ride)
	return true


func _aim(ride: Dictionary, to: Node3D, start: float) -> void:
	var spot := _book(to, Vector3.INF, start + Path.DOWN_SEC)
	ride.merge({"station": to.key, "tube": spot.tube, "at": to.bay(spot.tube), "exit": to.exit_of(spot.tube), "yaw": to.yaw(), "start": float(spot.time) - Path.DOWN_SEC}, true)


## The tube that is free first, the nearest one when several are, and from when.
func _book(at: Node3D, from: Vector3, earliest: float) -> Dictionary:
	var best := {"tube": 0, "time": INF, "far": INF}
	for tube: int in at.tubes.size():
		var time := maxf(earliest, float(_busy.get("%s:%d" % [at.key, tube], 0.0)))
		var far: float = at.exit_of(tube).distance_to(from) if from.is_finite() else float((tube * 5 + _next * 7) % 11)
		if time < float(best.time) - 0.01 or absf(time - float(best.time)) <= 0.01 and far < float(best.far):
			best = {"tube": tube, "time": time, "far": far}
	_busy["%s:%d" % [at.key, best.tube]] = float(best.time) + Path.GAP_SEC
	return best


func _begin(player: Node3D, data: Dictionary, ride: Dictionary) -> void:
	var peer_id := int(player.owner_peer_id)
	ride.merge({"id": _next, "peer": peer_id, "cid": str(player.character_id), "slot": int(data.slot)})
	_next += 1
	rides[int(ride.id)] = ride
	player.set("held_by", "pod")
	fleet.move_player(player, cabin(int(ride.id)), 0.0)
	_tell_all()


@rpc("any_peer", "reliable", "call_remote")
func request_skip() -> void:
	if multiplayer.is_server():
		skip(multiplayer.get_remote_sender_id())


## Who has seen it before may close their eyes. The pod outside flies on, so nothing changes for the others.
func skip(peer_id: int) -> void:
	var ride := ride_of(peer_id)
	if not ride.is_empty() and _rode.has(str(ride.cid)) and _can_end(ride):
		_arrive(ride)
		_tell_all()


func _can_end(ride: Dictionary) -> bool:
	return bool(ride.up) or (ride.exit as Vector3).is_finite() and fleet.wilds.has_built(int(ride.peer), str(ride.site))


func step(_delta: float) -> void:
	if rides.is_empty():
		return
	var now := Clock.now()
	var news := false
	for id: int in rides.keys():
		var ride: Dictionary = rides[id]
		var over: bool = now >= float(ride.start) + Path.seconds(bool(ride.up))
		if int(ride.peer) > 0 and not bool(ride.up) and not _can_end(ride):
			# The world below is still being built. The pod waits beside the ship and then takes a new place in the row.
			if now > float(ride.start) - 0.5:
				ride.start = now + 1.0
				var to := station(str(ride.site))
				if to != null and fleet.wilds.has_built(int(ride.peer), str(ride.site)):
					_aim(ride, to, now + 0.5)
				news = true
			continue
		if not over:
			continue
		if int(ride.peer) > 0:
			_arrive(ride)
			_rode[str(ride.cid)] = true
		rides.erase(id)
		news = true
	if news:
		_tell_all()


## Puts the rider where the pod goes and leaves the pod to itself.
func _arrive(ride: Dictionary) -> void:
	var player: Node3D = fleet.player_of(int(ride.peer))
	ride.peer = 0
	if player == null:
		return
	player.set("held_by", "")
	var data: Dictionary = fleet.ship(int(ride.slot))
	if bool(ride.up) and not data.is_empty():
		fleet.board_at_airlock(player, data)
	else:
		fleet.move_player(player, _room(player, ride.exit), float(ride.yaw))


## The spot in front of the tube, or one beside it when somebody stands there.
func _room(player: Node3D, at: Vector3) -> Vector3:
	var body := CapsuleShape3D.new()
	body.radius = 0.34
	body.height = 1.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = 3
	query.exclude = [player.get_rid()] if player is CollisionObject3D else []
	var space := player.get_world_3d().direct_space_state
	for ring in 6:
		for side in (1 if ring == 0 else ring * 6):
			var spot := at + (Vector3(0, 0, 0.85 * ring)).rotated(Vector3.UP, TAU * side / maxf(1.0, ring * 6.0))
			var eye := at + Vector3(0, 1.4, 0)
			if ring > 0 and not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, spot + Vector3(0, 1.4, 0), 1)).is_empty():
				continue
			query.transform = Transform3D(Basis.IDENTITY, spot + Vector3(0, 0.95, 0))
			if not space.intersect_shape(query, 1).is_empty():
				continue
			if ring > 0 and space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3(0, 1.0, 0), spot + Vector3(0, -2.5, 0), 1)).is_empty():
				continue
			return spot
	return at


## Whoever leaves the game during a ride wakes up aboard; see welcome() in net/fleet.gd.
func peer_left(peer_id: int) -> void:
	var ride := ride_of(peer_id)
	if not ride.is_empty():
		ride.peer = 0
		_tell_all()


# --- telling clients ---------------------------------------------------------------------------

func sync_peer(peer_id: int) -> void:
	if fleet._remote(peer_id):
		_show.rpc_id(peer_id, rides.values())


func _tell_all() -> void:
	changed.emit()
	if fleet._online():
		_show.rpc(rides.values())


@rpc("authority", "reliable", "call_remote")
func _show(list: Array) -> void:
	if not fleet.active:
		return
	rides.clear()
	for ride: Dictionary in list:
		rides[int(ride.id)] = ride
	changed.emit()
