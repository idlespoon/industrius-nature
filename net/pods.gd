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
const TOWN_BEACON := Vector3(0, 0.05, -5.5) ## Behind the mast of a settlement marker, see BEACON in game/structure_catalog.gd.

signal changed
## For the panel of the player at this computer.
signal offered(state: Dictionary)

var fleet: Node
var rides := {} # id -> {id, peer, cid, up, slot, site, at: Transform3D, exit: Vector3, yaw, start, station, open}
var _next := 1
var stands := {} # id -> {id, cid, name, site, at: Transform3D}: pods that landed in open country and wait for their rider
var _away := {} # stand id -> seconds its rider has been gone
var _look_round := 0.0
var _tell_time := 0.0
var _busy := {} # "station:tube" -> the moment the last pod booked there is out of the way
var _rode := {} # character id -> true once they have seen a whole ride
var _floor: StaticBody3D


func setup(owner_fleet: Node) -> void:
	fleet = owner_fleet
	if not fleet.wilds.ready_now.is_connected(_on_world_ready):
		fleet.wilds.ready_now.connect(_on_world_ready)


func reset() -> void:
	rides.clear()
	stands.clear()
	_away.clear()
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
	if not fleet.structures.changed.is_connected(_dress_towns):
		fleet.structures.changed.connect(_dress_towns)
	_dress_towns()


## Every settlement of players has a pod beacon behind its mast, on the server and on every client.
func _dress_towns() -> void:
	if not Path.on:
		return
	for index: int in fleet.structures.structures:
		if str(fleet.structures.structures[index].type) != "settlement":
			continue
		var marker: Node3D = fleet.structures.outside_of(index)
		if marker != null and not marker.has_node("PodBeacon"):
			marker.add_child(Station.slim("town:%d" % index, TOWN_BEACON))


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
	# From the far side it goes round the world, not through it.
	var middle: Vector3 = Galaxy.body(str(data.system), str(Galaxy.SITES[str(data.site)].body)).at
	var from: Vector3 = (data.pos as Vector3) - middle
	var to := goal - middle
	var angle := from.angle_to(to)
	if angle > 0.4:
		var axis := from.cross(to)
		if axis.length() < 0.001 * from.length() * to.length():
			axis = from.cross(Vector3.UP if absf(from.normalized().y) < 0.9 else Vector3.RIGHT)
		data.pos = middle + from.normalized().rotated(axis.normalized(), minf(angle * step, 0.7 * delta)) * lerpf(from.length(), to.length(), step)
	else:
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
	if from.get("rider") != null and str(from.rider) != str(player.character_id):
		fleet.tell(int(player.owner_peer_id), "This pod waits for %s. The beacon near the middle of this world calls one for you." % from.title)
		return false
	if from.get("rider") != null:
		stands.erase(int(from.id))
	var spot := _book(from, player.global_position, Clock.now() + Path.SEAL_SEC)
	_begin(player, data, {"up": true, "site": Galaxy.site_at(player.global_position), "station": from.key, "tube": spot.tube, "at": from.bay(spot.tube), "exit": from.exit_of(spot.tube), "yaw": from.yaw(), "start": spot.time, "open": false})
	return true


func ride_down(player: Node3D, data: Dictionary) -> bool:
	if not Path.on:
		fleet.leave(player, data)
		return true
	if data.is_empty() or not _may_ride(player):
		return false
	var site := str(data.site)
	if not fleet.wilds.open(site):
		fleet.tell(int(player.owner_peer_id), "Four other expeditions hold every landing beacon. Wait in orbit until one leaves.")
		return false
	var start := Clock.now() + Path.SEAL_SEC
	var ride := {"up": false, "site": site, "start": start, "station": "", "tube": 0, "at": Transform3D.IDENTITY, "exit": Vector3.INF, "yaw": 0.0, "open": false}
	if fleet.wilds.has_built(int(player.owner_peer_id), site):
		_aim(ride, data, start)
	else:
		ride.waiting = true
	_begin(player, data, ride)
	return true


## Where a pod on its way down will arrive: beside the place that was chosen on an open world, or in a tube.
func _aim(ride: Dictionary, data: Dictionary, start: float) -> void:
	var to := station(str(ride.site))
	var near: Vector3 = data.get("near", Vector3.INF)
	if near.is_finite() and Galaxy.is_wild(str(ride.site)):
		var middle: Vector3 = Galaxy.SITES[str(ride.site)].at
		for other: Node3D in stations(): # a settlement with a beacon of its own
			if other.get("rider") == null and Vector2(other.global_position.x - middle.x - near.x, other.global_position.z - middle.z - near.z).length() < 70.0:
				to = other
				near = Vector3.INF
				break
		if near.is_finite():
			var found := find_spot(str(ride.site), near, POD_ROOM)
			if not found.is_empty():
				var stood := Transform3D(Basis(Vector3.UP, float(found.turn)), middle + found.spot)
				ride.merge({"station": "", "at": stood, "exit": stood * Vector3(0, 0.2, 2.2), "yaw": float(found.turn) + PI, "start": start, "open": true}, true)
				return
	if to == null:
		return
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


@rpc("authority", "unreliable", "call_remote")
func _time_is(server_time: float) -> void:
	Clock.hear(server_time)


func step(delta: float) -> void:
	_look_round += delta
	_tell_time += delta
	if _tell_time > 3.0 and fleet._online():
		_tell_time = 0.0
		_time_is.rpc(Clock.now())
	if _look_round > 0.5:
		_wait_for_worlds()
		_tidy(_look_round)
		_look_round = 0.0
	for slot: int in fleet.ships:
		var data: Dictionary = fleet.ships[slot]
		if str(data.mode) == fleet.LANDING and data.has("spot") and float(data.timer) < 2.4:
			_clear_below(fleet.world.ship_pose(data), room_of(data))
	if rides.is_empty():
		return
	var now := Clock.now()
	var news := false
	for id: int in rides.keys():
		var ride: Dictionary = rides[id]
		var over: bool = now >= float(ride.start) + Path.seconds(bool(ride.up))
		if int(ride.peer) > 0 and not bool(ride.up) and not _can_end(ride):
			# The world below is still being built. The pod waits beside the ship and then takes a new place in the row.
			if now > float(ride.start) - 0.5 or bool(ride.get("waiting", false)) and not ride.has("tried") and fleet.wilds.has_built(int(ride.peer), str(ride.site)):
				ride.start = now + 3.0
				if fleet.wilds.has_built(int(ride.peer), str(ride.site)):
					ride.tried = true
					_aim(ride, fleet.ship(int(ride.slot)), now + 1.5)
					ride.waiting = not (ride.exit as Vector3).is_finite()
				news = true
			continue
		if not over:
			if bool(ride.open) and now > float(ride.start) + Path.DOWN_SEC - 1.6:
				_clear_below(ride.at, POD_ROOM)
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
	if bool(ride.open):
		stands[int(ride.id)] = {"id": int(ride.id), "cid": str(ride.cid), "name": str(player.display_name).get_slice("#", 0), "site": str(ride.site), "at": ride.at}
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


## An old save can put somebody where a tube stands now. They wake up in front of it.
func free_from_wall(player: Node3D) -> void:
	var at := station_near(player.global_position)
	if at == null:
		return
	var here := at.global_transform.affine_inverse() * player.global_position
	for tube: int in at.tubes.size():
		if Vector2(here.x - at.tubes[tube], here.z - at.tube_z).length() < at.RADIUS + 0.55 and absf(here.y) < at.TALL:
			fleet.move_player(player, _room(player, at.exit_of(tube)), at.yaw())


## Whoever leaves the game during a ride wakes up aboard; see welcome() in net/fleet.gd.
func peer_left(peer_id: int) -> void:
	var ride := ride_of(peer_id)
	if not ride.is_empty():
		ride.peer = 0
		_tell_all()


# --- room on open ground -----------------------------------------------------------------------

## Half the width, how far it reaches forward and back from its middle, and how uneven the ground may be.
const POD_ROOM := {"wide": 1.6, "ahead": 1.6, "back": 3.0, "rough": 0.35, "tall": 9.0}


static func room_of(data: Dictionary) -> Dictionary:
	var long: float = {"wayfarer": 13.0, "drover": 14.5, "corsair": 14.5, "leviathan": 19.0}.get(str(data.get("hull_id", "")), 14.5)
	return {"wide": long * 0.42, "ahead": long * 0.5 + 2.5, "back": maxf(long * 0.5 - 1.5, 7.5), "rough": 1.1, "tall": 14.0}


static func _round(room: Dictionary) -> float:
	return Vector2(float(room.wide), maxf(float(room.ahead), float(room.back))).length()


## Every ship and pod that stands on a world, or is about to: [point, radius].
func standing(site: String, but := -1) -> Array:
	var out := []
	for slot: int in fleet.ships:
		var data: Dictionary = fleet.ships[slot]
		if slot != but and str(data.site) == site and data.has("spot") and str(data.mode) in [fleet.DOCKED, fleet.LANDING, fleet.LAUNCHING]:
			out.append([Galaxy.SITES[site].at + data.spot, _round(room_of(data))])
	for ride: Dictionary in rides.values():
		if str(ride.site) == site and bool(ride.open):
			out.append([(ride.at as Transform3D).origin, 3.0])
	for stand: Dictionary in stands.values():
		if str(stand.site) == site:
			out.append([(stand.at as Transform3D).origin, 3.0])
	return out


## Why nothing can be built at a point because a ship or a pod is there, or nothing.
func in_the_way(at: Vector3, reach := 1.0) -> String:
	for one: Array in standing(Galaxy.site_at(at)):
		var gap: Vector3 = at - one[0]
		if Vector2(gap.x, gap.z).length() < float(one[1]) + reach and absf(gap.y) < 20.0:
			return "A ship or a pod stands there."
	return ""


## Level, dry and empty ground for something of this size, as close to a point as there is. Both are measured from
## the middle of the world. turn points the door at what there is to go to. Nothing when there is no room at all.
func find_spot(site: String, near: Vector3, room: Dictionary, but := -1) -> Dictionary:
	var ground: Node3D = fleet.world.sites.get(site) if fleet.world != null else null
	if ground == null:
		return {}
	var middle: Vector3 = Galaxy.SITES[site].at
	var taken := standing(site, but)
	var sea := float(ground.biome.get("sea", -INF)) if ground.get("biome") != null else -INF
	var space := ground.get_world_3d().direct_space_state
	var wide := _round(room)
	var step := maxf(3.0, wide * 0.55)
	for ring in 22:
		var many := 1 if ring == 0 else maxi(6, ceili(TAU * ring * step / (step * 1.3)))
		for side in many:
			var way := TAU * (side + 0.37 * ring) / many
			var at := Vector3(near.x + sin(way) * ring * step, 0, near.z + cos(way) * ring * step)
			if taken.any(func(one: Array) -> bool: return Vector2(one[0].x - middle.x - at.x, one[0].z - middle.z - at.z).length() < float(one[1]) + wide + 1.0):
				continue
			var goal := near if ring > 0 else Vector3.ZERO
			var turn := atan2(goal.x - at.x, goal.z - at.z) if Vector2(goal.x - at.x, goal.z - at.z).length() > 0.5 else 0.0
			var basis := Basis(Vector3.UP, turn)
			var low := INF
			var high := -INF
			for ix in 5:
				for iz in 7:
					var spot := at + basis * Vector3((ix * 0.5 - 1.0) * float(room.wide), 0, lerpf(-float(room.ahead), float(room.back), iz / 6.0))
					var height: float = ground.height(spot.x, spot.z)
					low = minf(low, height)
					high = maxf(high, height)
			if high - low > float(room.rough) or low < sea + 0.4 or absf(high) > 300.0:
				continue
			var box := BoxShape3D.new()
			box.size = Vector3(float(room.wide) * 2.0, float(room.tall), float(room.ahead) + float(room.back))
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = box
			query.collision_mask = 1 | 2 | 4
			query.transform = Transform3D(basis, middle + at + Vector3(0, high + 0.3 + float(room.tall) * 0.5, 0) + basis * Vector3(0, 0, (float(room.back) - float(room.ahead)) * 0.5))
			if space.intersect_shape(query, 1).is_empty():
				at.y = high - minf(0.25, (high - low) * 0.5)
				return {"spot": at, "turn": turn}
	return {}


## A ship comes down in open country. near is a point from the middle of the world, or INF for no wish.
func land(data: Dictionary, site: String, near: Vector3) -> void:
	data.near = near
	data.landing = site
	if fleet.wilds.is_ready(site):
		_descend(data)
	else:
		fleet._event(data, "scan", "Scanning the ground of %s" % Galaxy.SITES[site].name)


func _descend(data: Dictionary) -> void:
	var site := str(data.landing)
	data.erase("landing")
	var near: Vector3 = data.near if (data.near as Vector3).is_finite() else Vector3(0, 0, 40)
	var found := find_spot(site, near, room_of(data), int(data.slot))
	if found.is_empty():
		hold(data, site)
		fleet._event(data, "docked", "No level ground for a ship there. In orbit above %s, a pod from the airlock takes you to the landing site." % Galaxy.SITES[site].name)
	else:
		data.merge({"site": site, "pad": 0, "course": "", "spot": found.spot, "turn": found.turn}, true)
		fleet._set_mode(data, fleet.LANDING, fleet.LAND_SEC)
		fleet._event(data, "land", "Descending to %s" % Galaxy.SITES[site].name)
	Persist.mark_world_dirty()
	fleet._broadcast()


## Ships that came to a world before its ground was there.
func _wait_for_worlds() -> void:
	for slot: int in fleet.ships:
		var data: Dictionary = fleet.ships[slot]
		if not data.has("landing"):
			continue
		if str(data.mode) != fleet.FLYING:
			data.erase("landing")
		elif not fleet.wilds.open(str(data.landing)):
			data.erase("landing")
		elif fleet.wilds.is_ready(str(data.landing)):
			_descend(data)


## A ship from an old save stood on a pad that is gone. It gets a spot close by.
func _on_world_ready(site: String) -> void:
	if not Path.on or not multiplayer.is_server():
		return
	await get_tree().physics_frame # what was just built can be bumped into only now
	await get_tree().physics_frame
	var news := false
	for slot: int in fleet.ships:
		var data: Dictionary = fleet.ships[slot]
		if str(data.site) == site and str(data.mode) == fleet.DOCKED and not data.has("spot"):
			var found := find_spot(site, fleet.world.sites[site].pad_spot(int(data.pad)), room_of(data), slot)
			if found.is_empty():
				hold(data, site, true)
			else:
				data.merge({"spot": found.spot, "turn": found.turn}, true)
			news = true
	if news:
		Persist.mark_world_dirty()
		fleet._broadcast()


## Whoever walks or parks where something is about to touch down is moved out of the way first.
func _clear_below(at: Transform3D, room: Dictionary) -> void:
	var back := at.affine_inverse()
	for player: Node3D in get_tree().get_nodes_in_group("player"):
		var here := back * player.global_position
		if absf(here.y) > 12.0 or not _inside(here, room) or player.get("riding") != null:
			continue
		var out := Vector3((float(room.wide) + 1.2) * (1.0 if here.x >= 0.0 else -1.0), 0, here.z)
		fleet.move_player(player, _on_ground(at * out), player.rotation.y)
		fleet.tell(int(player.owner_peer_id), "Stand clear, something is landing here.")
	for vehicle: Node3D in Vehicles.all():
		var here := back * vehicle.global_position
		if absf(here.y) < 12.0 and _inside(here, room, 2.0):
			var out := Vector3((float(room.wide) + 4.5) * (1.0 if here.x >= 0.0 else -1.0), 0, here.z)
			vehicle.place(_on_ground(at * out) + Vector3(0, 0.8, 0), vehicle.rotation.y)


static func _inside(here: Vector3, room: Dictionary, more := 0.4) -> bool:
	return absf(here.x) < float(room.wide) + more and here.z > -float(room.ahead) - more and here.z < float(room.back) + more


func _on_ground(at: Vector3) -> Vector3:
	var hit: Dictionary = (fleet.world as Node3D).get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 6, 0), at - Vector3(0, 12, 0), 1))
	return (hit.position if not hit.is_empty() else at) + Vector3(0, 0.15, 0)


## A pod in open country leaves when its rider has left that world some other way.
func _tidy(seconds: float) -> void:
	var gone := false
	for id: int in stands.keys():
		var stand: Dictionary = stands[id]
		var there := false
		for player: Node3D in get_tree().get_nodes_in_group("player"):
			there = there or str(player.character_id) == str(stand.cid) and fleet.wilds._where(player) == str(stand.site)
		_away[id] = 0.0 if there else float(_away.get(id, 0.0)) + seconds
		if float(_away[id]) > 20.0 or not Galaxy.placed.has(str(stand.site)):
			stands.erase(id)
			_away.erase(id)
			gone = true
	if gone:
		_tell_all()


## Puts up and takes away the pods that wait in open country, on the server and on every client.
func _show_stands() -> void:
	if fleet.world == null:
		return
	for node: Node in get_tree().get_nodes_in_group("pod_stand"):
		if not stands.has(int(node.id)):
			node.name = "Gone_%d" % int(node.id)
			node.queue_free()
	for id: int in stands:
		if fleet.world.get_node_or_null("PodStand_%d" % id) == null:
			fleet.world.add_child(preload("res://scenes/space/pod_stand.gd").put_up(stands[id]))


# --- telling clients ---------------------------------------------------------------------------

func sync_peer(peer_id: int) -> void:
	if fleet._remote(peer_id):
		_show.rpc_id(peer_id, rides.values(), stands.values())


func _tell_all() -> void:
	_show_stands()
	changed.emit()
	if fleet._online():
		_show.rpc(rides.values(), stands.values())


@rpc("authority", "reliable", "call_remote")
func _show(list: Array, waiting: Array) -> void:
	if not fleet.active:
		return
	stands.clear()
	for stand: Dictionary in waiting:
		stands[int(stand.id)] = stand
	_show_stands()
	rides.clear()
	for ride: Dictionary in list:
		rides[int(ride.id)] = ride
	changed.emit()
