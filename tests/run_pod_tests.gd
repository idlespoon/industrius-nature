extends SceneTree

## Pods and ships in orbit in the whole galaxy, without a network: crowds at a terminal, open country, old saves.
## PARTS picks some of: paths, orbit, trip, crowd, places, saves, open, sites, town. The clock is pushed ahead, so rides take no time.

const Galaxy = preload("res://game/galaxy.gd")
const Path = preload("res://game/pod_path.gd")
const Clock = preload("res://game/clock.gd")

var fleet: Node
var pods: Node
var world: Node3D
var failed := 0
var _next_peer := 100


func ok(good: bool, text: String) -> void:
	failed += 0 if good else 1
	print(("PASS " if good else "FAIL ") + text)


func ticks(count: int) -> void:
	for _i in count:
		await physics_frame


## Lets seconds of the game's clock go by in few frames.
func pass_time(seconds: float) -> void:
	for _i in ceili(seconds / 0.25):
		Clock._ahead += 0.25
		await physics_frame


func somebody(id: String, at: Vector3) -> CharacterBody3D:
	var player: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	_next_peer += 1
	player.name = str(_next_peer)
	player.owner_peer_id = _next_peer
	player.character_id = id
	player.display_name = id.capitalize()
	player.position = at
	world.get_node("Players").add_child(player)
	return player


func _initialize() -> void:
	await process_frame
	fleet = root.get_node("Fleet")
	world = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await ticks(30)
	pods = fleet.pods
	var parts := OS.get_environment("PARTS")
	for part: String in (parts if not parts.is_empty() else "paths,orbit,trade,trip,crowd,places,saves,open,sites,town").split(","):
		print("-- " + part)
		await call("_" + part)
	print("OK" if failed == 0 else "FAIL %d checks" % failed)
	quit(1 if failed else 0)


func _paths() -> void:
	for up in [true, false]:
		var last := {}
		var smooth := true
		var hidden := true
		for step in range(-100, 1401):
			var now: Dictionary = Path.pose(up, step * 0.01)
			if not last.is_empty():
				if bool(now.site) == bool(last.site):
					smooth = smooth and absf(float(now.haze) - float(last.haze)) < 0.04 and absf(float(now.power) - float(last.power)) < 0.05 and absf(float(now.lift) - float(last.lift)) < 1.6
				else:
					hidden = hidden and float(now.haze) > 0.97 and float(last.haze) > 0.97
			last = now
		ok(smooth and hidden, "%s: nothing jumps, and only haze is seen between ground and space" % ("up" if up else "down"))
	ok(Path.pose(true, 0.0).lift == 0.0 and Path.pose(false, Path.DOWN_SEC).lift == 0.0 and Path.pose(false, Path.DOWN_SEC).power == 0.0, "rides begin and end at rest in the tube")
	ok(Path.pose(true, Path.UP_SEC).space == 1.0 and Path.pose(false, 0.0).space == 1.0, "and at the ship")


## A ship that waits in orbit is as good as one on a pad: trade, supplies, crew, fuel, repairs and the shipyard.
func _trade() -> void:
	const Crew = preload("res://game/crew.gd")
	for site: String in Galaxy.SITES:
		if Galaxy.is_wild(site):
			continue
		var buyer := somebody("buyer", (Galaxy.SITES[site].at as Vector3) + Vector3(0, 60, 0))
		buyer.set_physics_process(false)
		var data: Dictionary = fleet.create_ship("buyer", "Buyer")
		fleet.bring_to(data, site)
		var peer: int = buyer.owner_peer_id
		root.get_node("Economy").add_credits(peer, 90000)
		var orders := [["buy_good", "rations", 2], ["sell_good", "rations", 1], ["buy_item", "fastener", 3], ["sell_item", "fastener", 1], ["buy_ammo", "energy_cell", 5]]
		for id: String in Crew.PEOPLE:
			if str(Crew.PEOPLE[id].site) == site:
				orders.append(["crew_hire", id, 1])
		if site == "meridian":
			orders.append_array([["upgrade", "engine", 1], ["paint", "2", 1], ["trim", "2", 1], ["hull", "drover", 1]])
		var refused := []
		for order: Array in orders:
			var before: int = root.get_node("Economy").credits_of(peer)
			var said: String = fleet.trade(peer, order[0], order[1], order[2])
			if root.get_node("Economy").credits_of(peer) == before:
				refused.append("%s %s: %s" % [order[0], order[1], said])
		data.merge({"fuel": 50.0, "hp": 10.0}, true)
		fleet.use_console(-1, "refuel", peer)
		if float(data.fuel) < 99.0 or float(data.hp) < fleet.max_hp(data):
			refused.append("refuel %s %s" % [data.fuel, data.hp])
		ok(data.mode == "orbit" and refused.is_empty(), "%s: %d orders with the ship in orbit %s" % [site, orders.size() + 1, ", ".join(refused)])
		buyer.free()
		fleet.ships.clear()


## Every berth has a place of its own above every world, clear of the planet and in reach of it.
func _orbit() -> void:
	for site: String in Galaxy.SITES:
		var body := Galaxy.site_body(site)
		var nearest := INF
		var low := INF
		var far := 0.0
		for a in Galaxy.SHIP_SLOTS:
			var at: Vector3 = pods.hold_point(site, a)
			low = minf(low, at.distance_to(body.at) - float(body.radius))
			far = maxf(far, at.distance_to(body.at) - float(body.radius))
			for b in a:
				nearest = minf(nearest, at.distance_to(pods.hold_point(site, b)))
		if nearest < 40.0 or low < 60.0 or far > maxf(fleet.LAND_RANGE, float(body.radius) * 0.6):
			ok(false, "%s: ships are %.0f apart, %.0f to %.0f above it" % [site, nearest, low, far])
	ok(true, "looked at %d ships above each of %d places" % [Galaxy.SHIP_SLOTS, Galaxy.SITES.size()])


func _trip() -> void:
	var deck: Dictionary = world.pad_exit(Galaxy.HOME_SITE, 0)
	var ann := somebody("ann", deck.position)
	var mine: Dictionary = fleet.create_ship("ann", "Dawn")
	ok(mine.mode == "orbit" and mine.site == Galaxy.HOME_SITE, "a new ship waits in orbit above home")
	await ticks(20)
	fleet.use_console(-1, "pod", ann.owner_peer_id)
	ok(pods.rides.size() == 0, "too far from the terminal nothing happens")
	var station: Node3D = pods.station(Galaxy.HOME_SITE)
	ann.global_position = station.global_transform * Vector3(-2.6, 0.2, 2.6)
	await ticks(10)
	var desk: Node3D = station.get_node("PodTerminal_0")
	ok(desk.apply_interact_for_test(ann.owner_peer_id, Vector3.INF), "the terminal is in reach")
	ok(pods.rides.size() == 1 and pods.in_cabin(ann.global_position) and ann.held_by == "pod", "she is in a pod at once")
	fleet.use_console(-1, "pod", ann.owner_peer_id)
	ok(pods.rides.size() == 1, "one pod for each rider")
	await ticks(30)
	ok(pods.in_cabin(ann.global_position) and ann.is_on_floor(), "the cabin has a floor")
	await pass_time(Path.UP_SEC + Path.SEAL_SEC + 0.5)
	ok(Galaxy.ship_slot_at(ann.global_position) == int(mine.slot) and ann.held_by == "" and pods.rides.is_empty(), "and steps out aboard her ship")
	mine.fuel = 3.0
	for _i in 60:
		fleet.step_ship(mine, 0.5)
	ok(float(mine.fuel) >= 40.0, "the tank fills in orbit: %.0f" % mine.fuel)
	fleet.use_console(int(mine.slot), "airlock", ann.owner_peer_id)
	await pass_time(Path.DOWN_SEC + Path.SEAL_SEC + 0.5)
	await ticks(20)
	ok(ann.global_position.distance_to(station.global_position) < 9.0 and ann.is_on_floor(), "the airlock sends her down to the station: %s" % (ann.global_position - station.global_position))
	# In flight, far away: the terminal still gets her there.
	fleet._order(mine, "launch", "")
	ok(mine.mode == "flying", "the ship leaves orbit at once")
	mine.system = "kestrel"
	ann.global_position = station.global_transform * Vector3(-2.6, 0.2, 2.6)
	await ticks(5)
	fleet.use_console(-1, "pod", ann.owner_peer_id)
	await pass_time(Path.UP_SEC + Path.SEAL_SEC + 0.5)
	ok(Galaxy.ship_slot_at(ann.global_position) == int(mine.slot), "a ship in flight in another system is reached too")
	mine.system = "halcyon"
	mine.pos = Galaxy.orbit_point("halcyon", "industria", 0)
	ok(fleet._order(mine, "land", "").is_empty() and mine.mode == "orbit", "beside the planet it goes back into orbit")
	for _i in 900:
		fleet.step_ship(mine, 1.0 / 60.0)
	ok((mine.pos as Vector3).distance_to(pods.hold_point(Galaxy.HOME_SITE, int(mine.slot))) < 3.0, "and glides to its place")
	# From the other side of the planet, and from exactly opposite.
	var planet := Galaxy.site_body(Galaxy.HOME_SITE)
	var goal: Vector3 = pods.hold_point(Galaxy.HOME_SITE, int(mine.slot))
	for tilt: float in [0.0, 0.3]:
		mine.pos = (planet.at as Vector3) - ((goal - planet.at) as Vector3).rotated(Vector3.UP, tilt)
		var low := INF
		var leap := 0.0
		for _i in 900:
			var was: Vector3 = mine.pos
			fleet.step_ship(mine, 1.0 / 60.0)
			leap = maxf(leap, was.distance_to(mine.pos))
			low = minf(low, (mine.pos as Vector3).distance_to(planet.at) - float(planet.radius))
		ok(low > 100.0 and (mine.pos as Vector3).distance_to(goal) < 3.0, "from the far side it goes round the planet, never lower than %.0f m, at most %.0f m a step" % [low, leap])
	# Leaving the game on the way: the pod flies on empty, and coming back means waking up aboard.
	for way: String in ["up", "down"]:
		var other: Node3D = ann
		if way == "up":
			ann.global_position = station.global_transform * Vector3(-2.6, 0.2, 2.6)
			await ticks(5)
			fleet.use_console(-1, "pod", ann.owner_peer_id)
		else:
			ann = somebody("ann", fleet.origin(mine) + Vector3(0, 1, 0))
			fleet.move_player(ann, fleet.origin(mine) + Vector3(0, 1, 0), 0.0)
			fleet.use_console(int(mine.slot), "airlock", ann.owner_peer_id)
			other = ann
		await pass_time(4.0)
		var left_at := other.global_position
		ok(pods.in_cabin(left_at) and pods.rides.size() == 1, "%s: on the way when the game is left" % way)
		pods.peer_left(int(other.owner_peer_id))
		other.free()
		await pass_time(Path.UP_SEC + Path.DOWN_SEC)
		ok(pods.rides.is_empty() and pods.stands.is_empty(), "%s: the empty pod is gone" % way)
		var back := somebody("ann", left_at)
		await ticks(2)
		fleet.welcome(int(back.owner_peer_id), true)
		ok(Galaxy.ship_slot_at(back.global_position) == int(mine.slot) and str(back.held_by) == "", "%s: back in the game she is aboard and free to move" % way)
		back.free()


## The whole reason for pods: many at the same moment.
func _crowd() -> void:
	var station: Node3D = pods.station(Galaxy.HOME_SITE)
	var riders := []
	for i in 24:
		var at: Vector3 = station.global_transform * Vector3(-5.0 + (i % 8) * 1.4, 0.2, 2.6 + (i / 8) * 1.0)
		riders.append(somebody("crowd%d" % i, at))
		fleet.create_ship("crowd%d" % i, "Ship %d" % i)
	await ticks(5)
	var began := Clock.now()
	for one: CharacterBody3D in riders:
		one.global_position = station.global_transform * Vector3(-2.6, 0.2, 3.0)
		fleet.use_console(-1, "pod", one.owner_peer_id)
	ok(pods.rides.size() == 24, "24 people call a pod in the same moment and all %d are in one" % pods.rides.size())
	ok(_apart(true), "no two pods are in the same tube within %.1f s" % Path.GAP_SEC)
	var last := 0.0
	for ride: Dictionary in pods.rides.values():
		last = maxf(last, float(ride.start) - began)
	ok(last < 12.0, "the last one leaves after %.1f s" % last)
	await ticks(3)
	var spots := riders.map(func(one: Node3D) -> Vector3: return one.global_position)
	ok(_nearest(spots) > 2.0, "each has a cabin of their own")
	await pass_time(last + Path.UP_SEC + 1.0)
	var home := 0
	for i in 24:
		home += 1 if Galaxy.ship_slot_at(riders[i].global_position) == int(fleet.ship_of("crowd%d" % i).slot) else 0
	ok(home == 24 and pods.rides.is_empty(), "%d of 24 are aboard their own ship" % home)
	# Down again, all at once, onto a deck where somebody already stands in front of a tube.
	var idler := somebody("idler", station.exit_of(2))
	began = Clock.now()
	for i in 24:
		fleet.use_console(int(fleet.ship_of("crowd%d" % i).slot), "airlock", riders[i].owner_peer_id)
	ok(pods.rides.size() == 24 and _apart(false), "all 24 ride down together, one after another in each tube")
	last = 0.0
	for ride: Dictionary in pods.rides.values():
		last = maxf(last, float(ride.start) - began)
	await pass_time(last + Path.DOWN_SEC + 1.0)
	await ticks(30)
	var down := 0
	for one: CharacterBody3D in riders:
		var here := station.global_transform.affine_inverse() * one.global_position
		down += 1 if one.is_on_floor() and here.length() < 14.0 and here.z > station.tube_z + 0.9 else 0
	spots = riders.map(func(one: Node3D) -> Vector3: return one.global_position) + [idler.global_position]
	ok(down == 24 and _nearest(spots) > 0.5, "%d of 24 stand on the deck, nobody in anybody else: %.2f m" % [down, _nearest(spots)])
	# Both ways at the same time.
	for i in 24:
		if i % 2 == 0:
			fleet.board(riders[i], fleet.ship_of("crowd%d" % i))
			fleet.use_console(int(fleet.ship_of("crowd%d" % i).slot), "airlock", riders[i].owner_peer_id)
		else:
			riders[i].global_position = station.global_transform * Vector3(2.6, 0.2, 3.0)
			fleet.use_console(-1, "pod", riders[i].owner_peer_id)
	ok(pods.rides.size() == 24 and _clear_tubes(), "12 up and 12 down at once never share a tube")
	await pass_time(40.0)
	ok(pods.rides.is_empty(), "and all arrive")
	for one in riders + [idler]:
		one.free()
	fleet.ships.clear()
	fleet.ships_changed.emit()


func _nearest(spots: Array) -> float:
	var out := INF
	for a in spots.size():
		for b in a:
			out = minf(out, (spots[a] as Vector3).distance_to(spots[b]))
	return out


func _apart(up: bool) -> bool:
	var seen := {}
	for ride: Dictionary in pods.rides.values():
		if bool(ride.up) == up:
			for other: float in seen.get(int(ride.tube), []):
				if absf(other - float(ride.start)) < Path.GAP_SEC - 0.01:
					return false
			seen[int(ride.tube)] = seen.get(int(ride.tube), []) + [float(ride.start)]
	return true


## When each pod is in the last metres of its tube, no other one is.
func _clear_tubes() -> bool:
	var seen := {}
	for ride: Dictionary in pods.rides.values():
		var moment := float(ride.start) if bool(ride.up) else float(ride.start) + Path.DOWN_SEC
		for other: float in seen.get(int(ride.tube), []):
			if absf(other - moment) < Path.GAP_SEC - 0.01:
				return false
		seen[int(ride.tube)] = seen.get(int(ride.tube), []) + [moment]
	return true


## A terminal at every place people live, with nothing above its tubes and room in front of them.
func _places() -> void:
	var space := world.get_world_3d().direct_space_state
	for site: String in Galaxy.SITES:
		if Galaxy.is_wild(site):
			continue
		var station: Node3D = pods.station(site)
		if station == null:
			ok(false, "%s has a pod station" % site)
			continue
		var blocked := []
		for tube: int in station.tubes.size():
			var bay: Transform3D = station.bay(tube)
			var sky := PhysicsRayQueryParameters3D.create(bay.origin + Vector3(0, 5.2, 0), bay.origin + Vector3(0, 380.0, 0), 5)
			if not space.intersect_ray(sky).is_empty():
				blocked.append("above tube %d: %s" % [tube, space.intersect_ray(sky).collider.get_path()])
			var door := station.exit_of(tube) as Vector3
			var room := PhysicsShapeQueryParameters3D.new()
			room.shape = CapsuleShape3D.new()
			room.shape.radius = 0.34
			room.shape.height = 1.6
			room.collision_mask = 1
			room.transform = Transform3D(Basis.IDENTITY, door + Vector3(0, 0.95, 0))
			for hit in space.intersect_shape(room, 2):
				blocked.append("before tube %d: %s" % [tube, hit.collider.get_path()])
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(door + Vector3(0, 1, 0), door - Vector3(0, 1, 0), 1)).is_empty():
				blocked.append("no floor before tube %d" % tube)
		ok(blocked.is_empty(), "%s: tubes and doors are clear %s" % [site, ", ".join(blocked)])
		var visitor := somebody("visitor", station.global_transform * Vector3(2.6, 0.2, 2.6))
		fleet.create_ship("visitor", "Guest")
		await ticks(15)
		ok(visitor.is_on_floor(), "%s: people stand at the terminal" % site)
		fleet.use_console(-1, "pod", visitor.owner_peer_id)
		ok(pods.rides.size() == 1 and str(pods.rides.values()[0].site) == site, "%s: it calls a pod" % site)
		await pass_time(18.0)
		fleet.bring_to(fleet.ship_of("visitor"), site)
		ok(fleet.is_at(fleet.ship_of("visitor"), site), "%s: a ship can be brought here" % site)
		fleet.use_console(int(fleet.ship_of("visitor").slot), "airlock", visitor.owner_peer_id)
		await pass_time(18.0)
		await ticks(20)
		ok(Galaxy.site_at(visitor.global_position) == site and visitor.is_on_floor(), "%s: and a pod comes down here" % site)
		visitor.free()
		fleet.ships.clear()


func _saves() -> void:
	fleet.ships.clear()
	# As today's game writes them: on a pad, in flight, and on a pad of an uncharted world.
	var wild: String = Galaxy.SITES.keys().filter(func(id: String) -> bool: return Galaxy.is_wild(id))[0]
	var old := []
	var wide: float = Galaxy.WIDE # places in space only count at the size they were saved at
	for row: Array in [[0, "ann", "rustfall", 2], [1, "ben", "", 0], [2, "cat", wild, 1]]:
		old.append({"slot": row[0], "owner": row[1], "name": "Old %s" % row[1], "hull_id": "drover", "wide": wide, "system": str(Galaxy.SITES[row[2] if row[2] != "" else "cinder"].system), "site": row[2], "pad": row[3], "last_site": row[2] if row[2] != "" else "cinder",
			"pos": [10.0, 20.0, 30.0], "rot": [0, 0, 0, 1], "fuel": 61.0, "hp": 77.0, "shield": 5.0, "locked": true, "flown": true, "upgrades": {"engine": 1}, "cargo": {fleet.Market.GOODS.keys()[0]: 3}, "hulls": ["wayfarer", "drover"], "paint": 2, "trim": 1, "logs": ["halcyon"], "crew": {}})
	fleet.restore(JSON.parse_string(JSON.stringify(old)))
	var ann: Dictionary = fleet.ship_of("ann")
	ok(ann.mode == "orbit" and ann.site == "rustfall" and ann.system == "kestrel", "a ship on an old pad waits above that place")
	ok(ann.cargo.values() == [3] and ann.fuel == 61.0 and ann.hp == 77.0 and ann.locked and ann.upgrades.engine == 1 and ann.hulls.size() == 2 and ann.paint == 2, "with everything aboard")
	ok(fleet.ship_of("ben").mode == "flying" and (fleet.ship_of("ben").pos as Vector3).is_equal_approx(Vector3(10, 20, 30)), "a ship in flight is where it was")
	var cat: Dictionary = fleet.ship_of("cat")
	for _i in 1500:
		if cat.has("spot") or cat.mode != "docked":
			break
		await physics_frame
	ok(cat.mode == "docked" and cat.has("spot"), "a ship on an old uncharted pad gets a spot on the ground")
	for round_trip in 2:
		var saved: Array = JSON.parse_string(JSON.stringify(fleet.snapshots()))
		if round_trip == 0:
			ok(str(saved[0].site) == "" and str(saved[0].last_site) == "rustfall" and str(saved[0].above) == "rustfall", "an older game reads a ship in orbit as one in flight")
		fleet.restore(saved)
	ann = fleet.ship_of("ann")
	ok(ann.mode == "orbit" and ann.site == "rustfall" and ann.cargo.values() == [3], "a ship in orbit stays there through a save")
	ok(cat.spot.distance_to(fleet.ship_of("cat").spot) < 0.01 and fleet.ship_of("cat").mode == "docked", "and one on the ground stands on the same spot")
	fleet.ships.clear()
	for place: int in fleet.wilds.open_worlds.keys():
		fleet.wilds._close(place)
	await ticks(3)


func _built(site: String) -> bool:
	for _i in 3000:
		if fleet.wilds.is_ready(site):
			return true
		await physics_frame
	return false


## Ships and pods in open country.
## A landing site picked on the map is where the ship comes down, and the pod when the ship stays in orbit.
func _sites() -> void:
	var Sites: GDScript = load("res://game/landing_sites.gd")
	var wilds: Array = Galaxy.SITES.keys().filter(func(id: String) -> bool: return Galaxy.is_wild(id))
	var picked := OS.get_environment("WILDS")
	for site: String in (Array(picked.split(",")) if not picked.is_empty() else [wilds[3], wilds[wilds.size() / 3]]):
		fleet.ships.clear()
		ok(fleet.wilds.open(site) and await _built(site), "%s opens" % site)
		await ticks(3)
		var middle: Vector3 = Galaxy.SITES[site].at
		var all: Array = Sites.of(site)
		var body: String = str(Galaxy.SITES[site].body)
		var system: String = str(Galaxy.SITES[site].system)
		var far := []
		for i in all.size():
			for k in 3: # more ships than there used to be pads
				var data: Dictionary = fleet.create_ship("pick%d_%d" % [i, k], "Pick", ["wayfarer", "leviathan", "drover"][k], "cinder")
				data.merge({"mode": "flying", "site": "", "system": system, "pos": Galaxy.orbit_point(system, body, i)}, true)
				var said: String = fleet._order(data, "land", str(i))
				if data.mode != "landing":
					ok(false, "%s site %d: ship %d comes down: %s %s" % [site, i, k, data.mode, said])
					continue
				if Sites.nearest(site, data.spot) != i:
					ok(false, "%s site %d: ship %d lands nearer to site %d" % [site, i, k, Sites.nearest(site, data.spot)])
				far.append(roundi(Vector2(data.spot.x - all[i].at.x, data.spot.z - all[i].at.z).length()))
				await physics_frame
		ok(far.size() == all.size() * 3 and far.max() < 85, "%s: three ships land at each of %d sites, %s m from its middle" % [site, all.size(), far])
		for data: Dictionary in fleet.ships.values():
			pods.hold(data, site, true)
		var gone := []
		for i in all.size():
			var data: Dictionary = fleet.ship_of("pick%d_0" % i)
			data.near = all[i].at
			var rider := somebody("pick%d_0" % i, fleet.origin(data) + Vector3(0, 0.2, 2))
			await ticks(3)
			fleet.use_console(int(data.slot), "airlock", rider.owner_peer_id)
			await pass_time(18.0)
			await ticks(20)
			gone.append(roundi(Vector2(rider.global_position.x - middle.x - all[i].at.x, rider.global_position.z - middle.z - all[i].at.z).length()))
			ok(rider.is_on_floor() and Sites.nearest(site, rider.global_position - middle) == i, "%s site %d: the pod brings its rider there" % [site, i])
			rider.free()
		ok(gone.max() < 60, "%s: pods land %s m from the middle of their sites" % [site, gone])
		fleet.ships.clear()
		pods.stands.clear()


## A settlement of players has a beacon: up from it, and down to it again.
func _town() -> void:
	var land: Node = fleet.structures
	var wilds: Array = Galaxy.SITES.keys().filter(func(id: String) -> bool: return Galaxy.is_wild(id))
	for site: String in ["industria", wilds[3]]:
		if Galaxy.is_wild(site):
			ok(fleet.wilds.open(site) and await _built(site), "%s opens" % site)
			await ticks(3)
		var near: Vector3 = world.pad_position(site, 0)
		var found: Dictionary = land.find_spot("settlement", near)
		ok(not found.is_empty(), "%s: there is room for a settlement" % site)
		if found.is_empty():
			continue
		var index: int = land.raise("founder_" + site, "Founder", "settlement", found, 0)
		await ticks(4)
		var beacon: Node3D = pods.station("town:%d" % index) if pods.station("town:%d" % index) != null else land.outside_of(index).get_node_or_null("PodBeacon")
		ok(beacon != null and beacon.is_in_group("pod_station"), "%s: the settlement has a beacon" % site)
		if beacon == null:
			continue
		var data: Dictionary = fleet.create_ship("founder_" + site, "Founder", "wayfarer", site)
		pods.hold(data, site, true)
		var one := somebody("founder_" + site, beacon.global_transform * Vector3(0, 0.6, 2.4))
		await ticks(30)
		ok(one.is_on_floor(), "%s: people can stand in front of it" % site)
		fleet.use_console(-1, "pod", one.owner_peer_id)
		ok(pods.rides.size() == 1 and str(pods.rides.values()[0].station) == str(beacon.key), "%s: it calls a pod to where they stand" % site)
		await pass_time(18.0)
		ok(Galaxy.ship_slot_at(one.global_position) == int(data.slot), "%s: they are aboard" % site)
		if Galaxy.is_wild(site):
			data.near = land.at(land.structures[index]) - Galaxy.SITES[site].at
			fleet.use_console(int(data.slot), "airlock", one.owner_peer_id)
			await pass_time(18.0)
			await ticks(20)
			ok(one.is_on_floor() and one.global_position.distance_to(beacon.global_position) < 8.0, "%s: and the way down ends at the settlement" % site)
		one.free()
		land.structures.erase(index)
		land.refresh()
		fleet.ships.clear()


func _open() -> void:
	var wilds: Array = Galaxy.SITES.keys().filter(func(id: String) -> bool: return Galaxy.is_wild(id))
	var picked := OS.get_environment("WILDS")
	var chosen: Array = Array(picked.split(",")) if not picked.is_empty() else [wilds[1], wilds[wilds.size() / 2], wilds[-1]]
	for site: String in chosen:
		fleet.ships.clear()
		ok(fleet.wilds.open(site) and await _built(site), "%s opens" % site)
		await ticks(3)
		var middle: Vector3 = Galaxy.SITES[site].at
		var hulls := ["wayfarer", "leviathan", "corsair", "drover"]
		var landed := 0
		var longest := 0
		for i in 12:
			var data: Dictionary = fleet.create_ship("wild%d" % i, "Wild %d" % i, hulls[i % 4], "cinder")
			data.merge({"mode": "flying", "site": "", "system": Galaxy.SITES[site].system, "pos": Galaxy.orbit_point(str(Galaxy.SITES[site].system), str(Galaxy.SITES[site].body), i)}, true)
			var began := Time.get_ticks_msec()
			fleet._order(data, "land", "")
			longest = maxi(longest, Time.get_ticks_msec() - began)
			landed += 1 if data.mode == "landing" else 0
			await physics_frame
		ok(landed == 12, "%s: %d of 12 ships find ground at the same time, the search takes up to %d ms" % [site, landed, longest])
		var bad := 0
		for a: Dictionary in fleet.ships.values():
			for b: Dictionary in fleet.ships.values():
				if a.slot < b.slot and a.has("spot") and b.has("spot"):
					bad += 1 if a.spot.distance_to(b.spot) < 14.0 else 0
		ok(bad == 0, "%s: none lands on another" % site)
		var first: Dictionary = fleet.ships.values()[0]
		var under := somebody("under", middle + first.spot + Vector3(1, 0.5, 0))
		var owner := somebody("wild0", fleet.origin(first) + Vector3(0, 0.2, 2))
		for _i in 200:
			for data: Dictionary in fleet.ships.values():
				fleet.step_ship(data, 0.06)
			pods.step(0.06)
			if fleet.ships.values().all(func(data: Dictionary) -> bool: return data.mode == "docked"):
				break
			await physics_frame
		await ticks(20)
		var local: Vector3 = world.ship_pose(first).affine_inverse() * under.global_position
		ok(absf(local.x) > 5.0 or absf(local.z + 2.0) > 6.0, "%s: whoever stood there was moved aside: %s" % [site, local])
		ok(first.mode == "docked" and absf(float(world.sites[site].height(first.spot.x, first.spot.z)) - first.spot.y) < 1.2, "%s: the ship stands on the ground" % site)
		fleet.use_console(int(first.slot), "airlock", owner.owner_peer_id)
		await ticks(40)
		ok(owner.is_on_floor() and Galaxy.site_at(owner.global_position) == site and owner.global_position.distance_to(middle + first.spot) < 9.0, "%s: its owner walks out beside it" % site)
		ok(not pods.in_the_way(middle + first.spot + Vector3(3, 0, 0)).is_empty(), "%s: nothing is built on it" % site)
		# From the ship in orbit to a chosen point, and back with the same pod.
		first.near = Vector3(60, 0, 60)
		pods.hold(first, site, true)
		first.near = Vector3(60, 0, 60)
		fleet.board(owner, first)
		await ticks(5)
		fleet.use_console(int(first.slot), "airlock", owner.owner_peer_id)
		await pass_time(18.0)
		await ticks(30)
		var far := Vector2(owner.global_position.x - middle.x - 60.0, owner.global_position.z - middle.z - 60.0).length()
		ok(pods.stands.size() == 1 and far < 60.0 and owner.is_on_floor(), "%s: a pod lands %d m from the chosen point and stays" % [site, far])
		under.global_position = owner.global_position + Vector3(0.6, 0.1, 0)
		await ticks(3)
		fleet.use_console(-1, "pod", under.owner_peer_id)
		ok(pods.rides.is_empty(), "%s: nobody else takes it" % site)
		fleet.use_console(-1, "pod", owner.owner_peer_id)
		ok(pods.stands.is_empty() and pods.rides.size() == 1, "%s: it takes its rider back up" % site)
		await pass_time(18.0)
		ok(Galaxy.ship_slot_at(owner.global_position) == int(first.slot), "%s: to the ship" % site)
		var beacon: Node3D = pods.station(site)
		ok(beacon != null, "%s: there is a beacon for everybody" % site)
		if beacon != null:
			owner.global_position = beacon.global_transform * Vector3(0, 0.3, 2.6)
			await ticks(20)
			ok(owner.is_on_floor(), "%s: people can stand at it" % site)
			fleet.use_console(-1, "pod", owner.owner_peer_id)
			ok(pods.rides.size() == 1, "%s: it calls a pod" % site)
			await pass_time(18.0)
		under.free()
		owner.free()
		fleet.ships.clear()
		for place: int in fleet.wilds.open_worlds.keys():
			fleet.wilds._close(place)
		await ticks(3)
