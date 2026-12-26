extends Node

## Player starships. The server owns every ship and simulates its flight; clients send requests and
## stick input, and draw what the server reports. Only active in the galaxy world.

const Galaxy = preload("res://game/galaxy.gd")
const LandingSites = preload("res://game/landing_sites.gd")
const Layout = preload("res://game/ship_layout.gd")
const SpaceCombat = preload("res://net/space_combat.gd")
const SpaceSignals = preload("res://net/space_signals.gd")
const Market = preload("res://game/market.gd")
const Crew = preload("res://game/crew.gd")
const Homes = preload("res://net/homes.gd")
const Wilds = preload("res://net/wilds.gd")
const Teleporters = preload("res://net/teleporters.gd")
const Pods = preload("res://net/pods.gd")
const PodPath = preload("res://game/pod_path.gd")
const Clock = preload("res://game/clock.gd")
const Structures = preload("res://net/structures.gd")
const Furnishings = preload("res://game/furnishings.gd")

## Metres a second. Slower falls are jumps and steps; beyond the second one there was nothing to land on.
const FALLING := 15.0
const FALLING_FAR := 90.0

signal ships_changed
signal goods_sold(character_id: String, site: String, good: String, qty: int)
## Short messages for the pilot display and sound: kind is "launch", "warp", "arrive", "hold", "land", "docked", "alert".
signal ship_event(slot: int, kind: String, text: String)

const CRUISE := 170.0
const BOOST := 3.4
const TURN := Vector3(1.15, 0.95, 1.9)
const FlightPath = preload("res://game/flight_path.gd")
const LAUNCH_SEC := FlightPath.LAUNCH_SEC
const LAND_SEC := FlightPath.LAND_SEC
const WARP_SEC := 6.0
const LAND_RANGE := 750.0
const LONG_CRUISE := 3600.0 ## Metres per second far from everything, for a ship of ordinary speed.
const CRUISE_NEAR := 0.7 ## The cruise drive allows this much speed for every metre to the nearest body.
const SYNC_SEC := 0.05
const INPUT_TIMEOUT_MSEC := 700
const DOCKED_FUEL_FLOOR := 45.0

const DOCKED := "docked"
const LAUNCHING := "launching"
const FLYING := "flying"
const WARPING := "warping"
const LANDING := "landing"
const ORBIT := "orbit" ## Waiting above the place in site. People come and go by pod, see net/pods.gd.

var active := false
var world: Node3D
var ships := {} # slot -> Dictionary
var combat: Node
var signals: Node
var homes: Node
var wilds: Node
var teleporters: Node
var structures: Node
var pods: Node
var _next_name := 0
var _sync_left := 0.0
var _fall_check := 0.0
var _seen := {} # request keys


func _ready() -> void:
	combat = SpaceCombat.new()
	combat.name = "Combat"
	add_child(combat)
	combat.setup(self)
	signals = SpaceSignals.new()
	signals.name = "Signals"
	add_child(signals)
	signals.setup(self)
	homes = Homes.new()
	homes.name = "Homes"
	add_child(homes)
	homes.setup(self)
	wilds = Wilds.new()
	wilds.name = "Wilds"
	add_child(wilds)
	wilds.setup(self)
	teleporters = Teleporters.new()
	teleporters.name = "Teleporters"
	add_child(teleporters)
	teleporters.setup(self)
	pods = Pods.new()
	pods.name = "Pods"
	add_child(pods)
	pods.setup(self)
	structures = Structures.new()
	structures.setup(self)
	add_child(structures)
	set_physics_process(false)


func start(galaxy_world: Node3D) -> void:
	active = true
	world = galaxy_world
	ships.clear()
	combat.reset()
	signals.reset()
	homes.reset()
	wilds.reset()
	teleporters.reset()
	pods.reset()
	structures.start(world)
	set_physics_process(true)
	if not multiplayer.peer_disconnected.is_connected(_on_peer_left):
		multiplayer.peer_disconnected.connect(_on_peer_left)


func stop() -> void:
	active = false
	world = null
	ships.clear()
	combat.reset()
	structures.stop()
	set_physics_process(false)


# --- lookups -----------------------------------------------------------------------------------

func ship(slot: int) -> Dictionary:
	return ships.get(slot, {})


func ship_of(character_id: String) -> Dictionary:
	for slot: int in ships:
		if str(ships[slot].owner) == character_id:
			return ships[slot]
	return {}


func ship_at(point: Vector3) -> Dictionary:
	return ship(Galaxy.ship_slot_at(point)) if active else {}


func piloted_by(peer_id: int) -> Dictionary:
	for slot: int in ships:
		if int(ships[slot].pilot) == peer_id:
			return ships[slot]
	return {}


func origin(data: Dictionary) -> Vector3:
	return Galaxy.ship_origin(int(data.slot))


func in_space(data: Dictionary) -> bool:
	return str(data.get("mode", DOCKED)) in [FLYING, WARPING, LAUNCHING, LANDING]


## Docked at a place, or waiting in orbit above it.
func is_at(data: Dictionary, site: String) -> bool:
	return not data.is_empty() and str(data.site) == site and str(data.mode) in [DOCKED, ORBIT]


## Whether ships of this place wait in orbit, because there is no room for them on the ground.
func waits_above(site: String) -> bool:
	return PodPath.on and not Galaxy.is_wild(site)


## Moves a ship to a place at once: above it, or onto a pad where ships still have those. False when there is no room.
func bring_to(data: Dictionary, site: String) -> bool:
	if data.is_empty() or not Galaxy.SITES.has(site):
		return false
	var pad := 0
	if not PodPath.on:
		if not wilds.open(site):
			return false
		pad = _free_pad(site, int(data.slot))
		if pad < 0:
			return false
	if int(data.pilot) > 0:
		_leave_seat(data)
	if PodPath.on:
		pods.hold(data, site, true)
	else:
		data.merge({"site": site, "last_site": site, "system": str(Galaxy.SITES[site].system), "pad": pad, "mode": DOCKED, "timer": 0.0, "target": "", "course": "", "speed": 0.0, "throttle": 0.0}, true)
	Persist.mark_world_dirty()
	_broadcast()
	return true


func hull_spec(data: Dictionary) -> Dictionary:
	var spec: Dictionary = Galaxy.HULLS.get(str(data.get("hull_id", "wayfarer")), Galaxy.HULLS.wayfarer)
	var level := upgrade(data, "decks")
	return spec if level == 0 else spec.merged({"decks": level})


func max_hp(data: Dictionary) -> float:
	return float(hull_spec(data).hull) * (1.0 + 0.25 * upgrade(data, "plating"))


func max_shield(data: Dictionary) -> float:
	return float(hull_spec(data).shield) * (1.0 + 0.3 * upgrade(data, "shield") + Crew.adds(data, "shield"))


func upgrade(data: Dictionary, id: String) -> int:
	return int((data.get("upgrades", {}) as Dictionary).get(id, 0))


func top_speed(data: Dictionary) -> float:
	return CRUISE * float(hull_spec(data).speed) * (1.0 + 0.15 * upgrade(data, "engine") + Crew.adds(data, "speed"))


func jump_cost(data: Dictionary, target: String) -> float:
	return ceilf(Galaxy.jump_cost(str(data.system), target) * (1.0 - Crew.adds(data, "fuel")))


## The nearest body with a landing site in reach, or "".
func landable(data: Dictionary) -> String:
	var bodies: Dictionary = Galaxy.SYSTEMS[str(data.system)].bodies
	var best := ""
	var best_d := INF
	for id: String in bodies:
		if str(bodies[id].get("site", "")).is_empty():
			continue
		var gap: float = (data.pos as Vector3).distance_to(bodies[id].at) - float(bodies[id].radius)
		if gap < best_d and gap < maxf(LAND_RANGE, float(bodies[id].radius) * 0.6):
			best_d = gap
			best = id
	return best


## The fastest a ship may go here. Between the planets the cruise drive takes over; near a body or a raider it lets go.
func speed_limit(data: Dictionary) -> float:
	var top := top_speed(data) * BOOST
	if combat != null and combat.raider_near(str(data.system), data.pos):
		return top
	var gap: float = Galaxy.nearest_body(str(data.system), data.pos)[1]
	return clampf(gap * CRUISE_NEAR, top, maxf(top, LONG_CRUISE * top_speed(data) / CRUISE))


func blocks_input() -> bool:
	return active and world != null and world.has_method("blocks_input") and bool(world.blocks_input())


func handle_cancel() -> bool:
	return active and world != null and world.has_method("handle_cancel") and bool(world.handle_cancel())


# --- creating and saving -----------------------------------------------------------------------

func create_ship(owner_id: String, ship_name: String, hull_id := "wayfarer", site := Galaxy.HOME_SITE) -> Dictionary:
	var slot := -1
	for i in Galaxy.SHIP_SLOTS:
		if not ships.has(i):
			slot = i
			break
	if slot < 0:
		return {}
	var data := {
		"slot": slot, "owner": owner_id, "name": ship_name, "hull_id": hull_id,
		"system": str(Galaxy.SITES[site].system), "site": site, "pad": 0, "last_site": site,
		"mode": DOCKED, "timer": 0.0, "target": "", "course": "",
		"pos": Vector3.ZERO, "rot": Quaternion.IDENTITY, "speed": 0.0, "throttle": 0.0,
		"stick": Vector3.ZERO, "spin": Vector3.ZERO, "boost": false, "firing": false, "input_msec": 0,
		"pilot": 0, "fuel": Galaxy.MAX_FUEL, "locked": false, "flown": false, "upgrades": {},
		"cargo": {}, "hulls": ["wayfarer"], "paint": 0, "trim": 0, "logs": [], "crew": {},
	}
	data["hp"] = max_hp(data)
	data["shield"] = max_shield(data)
	ships[slot] = data
	if PodPath.on:
		pods.hold(data, site, true)
		return data
	var pad := _free_pad(site, slot)
	if pad >= 0:
		data.pad = pad
	else:
		_put_in_orbit(data)
	return data


func snapshots() -> Array:
	var out := []
	for slot: int in ships:
		var data: Dictionary = ships[slot]
		# Whoever quits during a launch or a landing finds the ship on its pad.
		var flying := str(data.mode) in [FLYING, WARPING, ORBIT]
		var rot: Quaternion = data.rot
		out.append({
			"slot": slot, "owner": data.owner, "name": data.name, "hull_id": data.hull_id, "system": data.system, "wide": Galaxy.WIDE,
			"site": "" if flying else data.site, "above": data.site if str(data.mode) == ORBIT else "", "pad": data.pad,
			"spot": [data.spot.x, data.spot.y, data.spot.z, data.turn] if data.has("spot") else [],
			"last_site": data.last_site,
			"pos": [data.pos.x, data.pos.y, data.pos.z], "rot": [rot.x, rot.y, rot.z, rot.w],
			"fuel": data.fuel, "hp": data.hp, "shield": data.shield, "locked": data.locked, "flown": bool(data.get("flown", false)),
			"upgrades": (data.upgrades as Dictionary).duplicate(),
			"cargo": (data.cargo as Dictionary).duplicate(), "hulls": (data.hulls as Array).duplicate(), "paint": data.paint, "trim": data.trim, "crew": (data.get("crew", {}) as Dictionary).duplicate(), "logs": (data.get("logs", []) as Array).duplicate(),
		})
	return out


func restore(saved: Array) -> void:
	ships.clear()
	for entry in saved:
		if typeof(entry) != TYPE_DICTIONARY or not typeof(entry.get("slot")) in [TYPE_INT, TYPE_FLOAT]:
			continue
		var slot := int(entry.get("slot", -1))
		var system := str(entry.get("system", Galaxy.HOME_SYSTEM))
		if slot < 0 or slot >= Galaxy.SHIP_SLOTS or ships.has(slot):
			continue
		if not Galaxy.SYSTEMS.has(system):
			system = Galaxy.HOME_SYSTEM
		var hull_id := str(entry.get("hull_id", "wayfarer"))
		var site := str(entry.get("site", ""))
		var last := str(entry.get("last_site", Galaxy.HOME_SITE))
		var data := {
			"slot": slot, "owner": str(entry.get("owner", "")), "name": str(entry.get("name", "Starship")),
			"hull_id": hull_id if Galaxy.HULLS.has(hull_id) else "wayfarer", "system": system,
			"site": site if Galaxy.SITES.has(site) else "", "pad": int(entry.get("pad", 0)),
			"last_site": last if Galaxy.SITES.has(last) else Galaxy.HOME_SITE,
			"mode": DOCKED, "timer": 0.0, "target": "", "course": "", "speed": 0.0, "throttle": 0.0,
			"stick": Vector3.ZERO, "spin": Vector3.ZERO, "boost": false, "firing": false, "input_msec": 0,
			"pilot": 0, "fuel": clampf(float(entry.get("fuel", 100.0)), 0.0, 200.0), "locked": bool(entry.get("locked", false)), "flown": bool(entry.get("flown", false)),
			"upgrades": (entry.get("upgrades", {}) as Dictionary).duplicate(),
			"cargo": {}, "hulls": ["wayfarer"], "paint": clampi(int(entry.get("paint", 0)), 0, Furnishings.FINISHES.size() - 1),
			"trim": clampi(int(entry.get("trim", 0)), 0, Furnishings.FINISHES.size() - 1),
			"logs": (entry.get("logs", []) as Array).filter(func(id: Variant) -> bool: return Galaxy.SYSTEMS.has(str(id))) if entry.get("logs") is Array else [],
			"crew": Crew.clean(entry.get("crew")),
			"pos": _vector(entry.get("pos", [])), "rot": _quaternion(entry.get("rot", [])),
		}
		var goods: Dictionary = entry.get("cargo", {}) if entry.get("cargo") is Dictionary else {}
		for id: String in goods:
			if Market.GOODS.has(id) and int(goods[id]) > 0:
				data.cargo[id] = int(goods[id])
		for id in entry.get("hulls", []) if entry.get("hulls") is Array else []:
			if Galaxy.HULLS.has(str(id)) and not data.hulls.has(str(id)):
				data.hulls.append(str(id))
		if not data.hulls.has(data.hull_id):
			data.hulls.append(data.hull_id)
		data["hp"] = clampf(float(entry.get("hp", 100.0)), 1.0, max_hp(data))
		data["shield"] = clampf(float(entry.get("shield", 0.0)), 0.0, max_shield(data))
		var spot: Variant = entry.get("spot")
		if spot is Array and spot.size() == 4 and Galaxy.is_wild(str(data.site)):
			data["spot"] = Vector3(float(spot[0]), float(spot[1]), float(spot[2]))
			data["turn"] = float(spot[3])
		var above := str(entry.get("above", ""))
		if above.is_empty() and not str(data.site).is_empty() and waits_above(str(data.site)):
			above = str(data.site) # it stood on a pad when there still were some
		if PodPath.on and Galaxy.SITES.has(above):
			pods.hold(data, above, true)
		elif str(data.site).is_empty():
			data.mode = FLYING
			if not is_equal_approx(float(entry.get("wide", 1.0)), Galaxy.WIDE):
				# Saved when space had another size. It waits above the body it was closest to.
				var near := str(Galaxy.nearest_body(system, (data.pos as Vector3) * Galaxy.WIDE / maxf(0.1, float(entry.get("wide", 1.0))))[0])
				data.pos = Galaxy.orbit_point(system, near, slot)
		elif not wilds.open(str(data.site)):
			_put_in_orbit(data)
		ships[slot] = data
	ships_changed.emit()


func _vector(raw: Variant) -> Vector3:
	return Vector3(float(raw[0]), float(raw[1]), float(raw[2])) if raw is Array and raw.size() == 3 else Vector3.ZERO


func _quaternion(raw: Variant) -> Quaternion:
	if raw is Array and raw.size() == 4:
		var rot := Quaternion(float(raw[0]), float(raw[1]), float(raw[2]), float(raw[3]))
		if rot.length() > 0.5:
			return rot.normalized()
	return Quaternion.IDENTITY


## Called by the spawner once a character is in the world. New characters wake up aboard their own ship.
func welcome(peer_id: int, has_save: bool) -> void:
	if not active or not multiplayer.is_server():
		return
	var player := player_of(peer_id)
	if player == null:
		return
	if _remote(peer_id):
		_receive_clock.rpc_id(peer_id, Clock.now())
	var cid := str(player.character_id)
	wilds.sync_peer(peer_id)
	var mine := ship_of(cid)
	if mine.is_empty():
		var label := str(player.display_name).get_slice("#", 0).strip_edges()
		mine = create_ship(cid, "%s's Wayfarer" % (label if not label.is_empty() else "Nomad"))
		_welcome_furniture(mine)
		Persist.mark_world_dirty()
	_broadcast()
	combat.sync_peer(peer_id)
	signals.sync_peer(peer_id)
	homes.sync_peer(peer_id)
	structures.sync_peer(peer_id)
	pods.sync_peer(peer_id)
	if mine.is_empty():
		tell(peer_id, "Every ship berth is taken.")
		return
	if not has_save:
		board(player, mine)
		player.set("_respawn_at", origin(mine) + Layout.spawn_point(hull_spec(mine)))
	else:
		# A save inside a ship that no longer exists would drop the player through the sky.
		var slot := Galaxy.ship_slot_at(player.global_position)
		var no_home: bool = absf(player.global_position.y - Homes.ALTITUDE) < 20.0 and homes.index_at(player.global_position) < 0 or structures.up_here(player.global_position) and structures.index_at(player.global_position) < 0
		if (slot >= 0 and not ships.has(slot)) or no_home or Galaxy.Frontier.holds(player.global_position) or Pods.in_cabin(player.global_position): # an uncharted world is another one by now
			board(player, mine)
		elif PodPath.on:
			pods.free_from_wall(player)
		player.set("_respawn_at", origin(mine) + Layout.spawn_point(hull_spec(mine)))


## A new ship comes with a few things to sleep in, store in and move around.
func _welcome_furniture(data: Dictionary) -> void:
	if data.is_empty():
		return
	for row: Array in [
		["bunk", Vector3(-4.75, 0, 6.25), 0, 0], ["locker", Vector3(-5.25, 0, 4.0), 90, 0], ["rug", Vector3(-2.0, 0, 5.75), 90, 1],
		["planter", Vector3(5.25, 0, 5.5), 270, 0], ["supply_chest", Vector3(5.0, 0, 2.75), 270, 0], ["lamp_ceiling_warm", Vector3(0, Layout.HEIGHT, 4.5), 0, 0],
	]:
		Construction.furnish(str(data.owner), row[0], origin(data) + row[1], row[2], row[3])


# --- moving people -----------------------------------------------------------------------------

func player_of(peer_id: int) -> Node3D:
	for node in get_tree().get_nodes_in_group("player"):
		if int(node.get("owner_peer_id")) == peer_id:
			return node
	return null


func board(player: Node3D, data: Dictionary) -> void:
	move_player(player, origin(data) + Layout.spawn_point(hull_spec(data)), 0.0)


func move_player(player: Node3D, to: Vector3, yaw: float) -> void:
	player.global_position = to
	player.set("velocity", Vector3.ZERO)
	player.reset_physics_interpolation()
	if player.has_method("_mark_persist_dirty"):
		player._mark_persist_dirty()
	var peer_id := int(player.owner_peer_id)
	if _remote(peer_id):
		_face.rpc_id(peer_id, to, yaw)


@rpc("authority", "reliable", "call_remote")
func _face(to: Vector3, yaw: float) -> void:
	var player := player_of(multiplayer.get_unique_id())
	if player == null:
		return
	player.global_position = to
	player.set("velocity", Vector3.ZERO)
	player.set("_predicted", to)
	if player.has_node("CameraRig"):
		player.get_node("CameraRig").rotation.y = yaw


func tell(peer_id: int, text: String) -> void:
	var player := player_of(peer_id)
	if player == null:
		return
	if _remote(peer_id):
		player.client_build_message.rpc_id(peer_id, text)
	else:
		player.show_build_message(text)


func _remote(peer_id: int) -> bool:
	return peer_id > 1 and multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) and multiplayer.get_peers().has(peer_id)


# --- consoles ----------------------------------------------------------------------------------

## Every fixed control in a ship or on its hull ends up here, on the server.
func use_console(slot: int, action: String, peer_id: int) -> void:
	var player := player_of(peer_id)
	if player != null and (action == "land_office" or slot >= Structures.SLOT_BASE):
		structures.use(player, slot, action)
		return
	if player != null and (action == "home" or slot >= Homes.SLOT_BASE):
		homes.use(player, slot, action)
		return
	if player != null and action == "pod":
		pods.use_terminal(player)
		return
	if player != null and slot < 0:
		station_service(player, action)
		return
	var data := ship(slot)
	if data.is_empty() or player == null:
		return
	match action:
		"pilot":
			_take_seat(data, player)
		"airlock":
			if str(data.mode) == ORBIT:
				pods.ride_down(player, data)
				return
			if str(data.mode) != DOCKED:
				tell(peer_id, "The airlock is sealed while the ship is in flight.")
				return
			leave(player, data)
		"hatch":
			if bool(data.locked) and str(player.character_id) != str(data.owner):
				tell(peer_id, "%s is locked." % data.name)
				return
			board_at_airlock(player, data)
		"lift":
			var spec := hull_spec(data)
			var stop := Layout.lift_stop(spec, player.global_position.y - origin(data).y)
			if float(stop.y) == 0.0:
				move_player(player, origin(data) + Layout.lift_point(spec) + Vector3(1.9, 0.1, 0), -PI * 0.5)
			else:
				move_player(player, origin(data) + Layout.DECK_LIFT + Vector3(0, float(stop.y) + 0.1, 1.9), PI)
		"map":
			if _remote(peer_id):
				_open_map.rpc_id(peer_id, slot)
		"repair":
			_repair(data, player)
		"lock":
			if str(player.character_id) != str(data.owner):
				tell(peer_id, "Only the owner can lock this ship.")
				return
			data.locked = not bool(data.locked)
			tell(peer_id, "Hatch locked." if data.locked else "Hatch unlocked. Anyone may board.")
			_broadcast()


## Services on Meridian. They work on the player's own ship while it is docked there.
func station_service(player: Node3D, action: String) -> void:
	var peer_id := int(player.owner_peer_id)
	var data := ship_of(str(player.character_id))
	var here := Galaxy.site_at(player.global_position)
	if not is_at(data, here):
		tell(peer_id, "Your ship must be here first, on the ground or in orbit.")
		return
	if action == "refuel":
		var need := ceili(Galaxy.MAX_FUEL - float(data.fuel))
		var pay := mini(need, Economy.credits_of(peer_id))
		if need <= 0 and float(data.hp) >= max_hp(data):
			tell(peer_id, "Your ship is fuelled and in good repair.")
			return
		Economy.add_credits(peer_id, -pay)
		data.fuel = float(data.fuel) + pay
		data.hp = max_hp(data)
		player._push_credits()
		player._mark_persist_dirty()
		Persist.mark_world_dirty()
		tell(peer_id, "Hull repaired, %d fuel taken on for %d credits." % [pay, pay])
		_broadcast()
		return
	_show_service(player, action)


@rpc("authority", "reliable", "call_remote")
func _open_service(action: String, state: Dictionary) -> void:
	if world != null and world.has_method("open_service"):
		world.open_service(action, state)


func board_at_airlock(player: Node3D, data: Dictionary) -> void:
	# Two steps in and a little to one side, so the view has room and visitors do not stand in each other.
	var aside := (int(player.owner_peer_id) % 3 - 1) * 1.1
	move_player(player, origin(data) + Layout.airlock_point(hull_spec(data)) + Vector3(aside, 0, -2.0), 0.0)


func leave(player: Node3D, data: Dictionary) -> void:
	if world == null or not world.has_method("pad_exit"):
		return
	if not wilds.has_built(int(player.owner_peer_id), str(data.site)):
		tell(int(player.owner_peer_id), "Preparing the landing site. The airlock opens in a moment, try again.")
		print("The airlock waits: peer %d has not built %s yet" % [int(player.owner_peer_id), data.site])
		return
	var way: Dictionary = world.ship_exit(data) if world.has_method("ship_exit") else world.pad_exit(str(data.site), int(data.pad))
	move_player(player, way.position, float(way.yaw))


func _repair(data: Dictionary, player: Node3D) -> void:
	var peer_id := int(player.owner_peer_id)
	if float(data.hp) >= max_hp(data) - 0.5:
		tell(peer_id, "Hull integrity is already full.")
		return
	if not player.inventory.consume_def("scrap_metal", 2):
		tell(peer_id, "Hull patching needs 2 scrap metal.")
		return
	data.hp = minf(max_hp(data), float(data.hp) + 35.0)
	player._push_inventory()
	player._mark_persist_dirty()
	Persist.mark_world_dirty()
	tell(peer_id, "Hull patched to %d%%." % int(100.0 * float(data.hp) / max_hp(data)))
	_broadcast()


@rpc("authority", "reliable", "call_remote")
func _open_map(slot: int) -> void:
	if world != null and world.has_method("open_star_map"):
		world.open_star_map(slot)


# --- trade and shipyard ------------------------------------------------------------------------

## Opens a trade or shipyard panel for a player whose ship is parked where they stand.
func _show_service(player: Node3D, action: String, said := "") -> void:
	var peer_id := int(player.owner_peer_id)
	if not _remote(peer_id):
		return
	var data := ship_of(str(player.character_id))
	var bag := {}
	for id: String in Market.SUPPLIES.keys() + Market.AMMO.keys():
		bag[id] = player.inventory.count_def(id)
	_open_service.rpc_id(peer_id, action, {
		"slot": data.slot, "site": data.site, "credits": Economy.credits_of(peer_id), "bucket": Market.bucket_now(), "bag": bag, "said": said,
	})


@rpc("any_peer", "reliable", "call_remote")
func request_trade(kind: String, id: String, qty: int) -> void:
	if multiplayer.is_server():
		trade(multiplayer.get_remote_sender_id(), kind, id, qty)


## Every purchase and sale. Returns what to tell the player.
func trade(peer_id: int, kind: String, id: String, qty: int) -> String:
	var player := player_of(peer_id)
	if player == null:
		return ""
	var data := ship_of(str(player.character_id))
	var site := Galaxy.site_at(player.global_position)
	if site.is_empty() or not is_at(data, site):
		tell(peer_id, "Your ship must be here, on the ground or in orbit.")
		return "not docked"
	var yard := kind in ["hull", "upgrade", "paint", "trim"]
	if yard and site != "meridian":
		tell(peer_id, "Only Meridian has a shipyard.")
		return "no yard"
	qty = clampi(qty, 1, 500)
	var said := _yard_order(peer_id, data, kind, id) if yard else _market_order(player, data, site, kind, id, qty)
	player._push_credits()
	player._mark_persist_dirty()
	Persist.mark_world_dirty()
	_broadcast()
	_show_service(player, "shipyard" if yard else "market", said)
	return said


func _pay(peer_id: int, price: int) -> bool:
	if Economy.credits_of(peer_id) < price:
		return false
	Economy.add_credits(peer_id, -price)
	return true


func _market_order(player: Node3D, data: Dictionary, site: String, kind: String, id: String, qty: int) -> String:
	var peer_id := int(player.owner_peer_id)
	var cargo: Dictionary = data.cargo
	match kind:
		"crew_hire":
			if not Crew.PEOPLE.has(id) or str(Crew.PEOPLE[id].site) != site:
				return "They are not here."
			if data.crew.has(id):
				return "They already work for you."
			if not _pay(peer_id, int(Crew.PEOPLE[id].price)):
				return "Not enough credits."
			data.crew[id] = false
			# Straight aboard if there is a berth and nobody has the job yet.
			var taken := Crew.aboard(data).any(func(other: String) -> bool: return Crew.PEOPLE[other].role == Crew.PEOPLE[id].role)
			return "Hired. " + ("They wait ashore, because the job is taken." if taken else Crew.move(data, id))
		"crew_move":
			var was: Dictionary = data.crew.duplicate()
			var said := Crew.move(data, id)
			if Market.freight_used(cargo) > freight_room(data):
				data.crew = was
				return "Your freight would not fit without the quartermaster."
			data.shield = minf(float(data.shield), max_shield(data))
			return said
		"buy_good":
			if not Market.GOODS.has(id):
				return "Unknown goods."
			var price := Market.price(site, id, Market.bucket_now())
			qty = mini(qty, mini(freight_room(data) - Market.freight_used(cargo), Economy.credits_of(peer_id) / price))
			if qty <= 0:
				return "The freight bay is full." if freight_room(data) <= Market.freight_used(cargo) else "Not enough credits."
			_pay(peer_id, price * qty)
			cargo[id] = int(cargo.get(id, 0)) + qty
			return "Bought %d %s for %d credits." % [qty, Market.GOODS[id].name, price * qty]
		"sell_good":
			qty = mini(qty, int(cargo.get(id, 0)))
			if qty <= 0 or not Market.GOODS.has(id):
				return "There is none aboard."
			var worth := Market.sell_price(Market.price(site, id, Market.bucket_now()), Crew.adds(data, "sell")) * qty
			cargo[id] = int(cargo[id]) - qty
			if int(cargo[id]) <= 0:
				cargo.erase(id)
			Economy.add_credits(peer_id, worth)
			goods_sold.emit(str(player.character_id), site, id, qty)
			return "Sold %d %s for %d credits." % [qty, Market.GOODS[id].name, worth]
		"buy_item":
			if not Market.SUPPLIES.has(id):
				return "Unknown goods."
			var each := int(Market.SUPPLIES[id])
			qty = mini(qty, Economy.credits_of(peer_id) / each)
			if qty <= 0:
				return "Not enough credits."
			var stack: int = Items.catalog().get_def(id).max_stack
			var got := 0
			while got < qty:
				var part := mini(stack, qty - got)
				var left: ItemInstance = player.inventory.add_or_stack(Items.catalog().make_instance(id, part))
				got += part - (left.quantity if left != null else 0)
				if left != null:
					break
			_pay(peer_id, each * got)
			player._push_inventory()
			return "Bought %d for %d credits." % [got, each * got] if got > 0 else "No room in the bag."
		"buy_ammo":
			if not Market.AMMO.has(id):
				return "Unknown goods."
			var box: Array = Market.AMMO[id]
			qty = mini(qty, Economy.credits_of(peer_id) / int(box[1]))
			if qty <= 0:
				return "Not enough credits."
			var boxes := 0
			while boxes < qty:
				var before: Dictionary = player.inventory.to_dict()
				if player.inventory.add_or_stack(Items.catalog().make_instance(id, int(box[0]))) != null:
					player.inventory.from_dict(before) # half a box is not sold
					break
				boxes += 1
			_pay(peer_id, int(box[1]) * boxes)
			player._push_inventory()
			return "Bought %d rounds for %d credits." % [int(box[0]) * boxes, int(box[1]) * boxes] if boxes > 0 else "No room in the bag."
		"sell_item":
			qty = mini(qty, player.inventory.count_def(id))
			if qty <= 0 or not Market.SUPPLIES.has(id) or not player.inventory.consume_def(id, qty):
				return "You have none to sell."
			Economy.add_credits(peer_id, Market.supply_sell_price(id) * qty)
			player._push_inventory()
			return "Sold %d for %d credits." % [qty, Market.supply_sell_price(id) * qty]
	return "Unknown order."


func _yard_order(peer_id: int, data: Dictionary, kind: String, id: String) -> String:
	match kind:
		"upgrade":
			if not Market.UPGRADES.has(id):
				return "Unknown upgrade."
			var level := upgrade(data, id) + 1
			if level > Market.UPGRADE_LEVELS:
				return "That is already the best there is."
			if not _pay(peer_id, Market.upgrade_price(id, level)):
				return "Not enough credits."
			data.upgrades[id] = level
			data.hp = max_hp(data)
			data.shield = max_shield(data)
			return "%s is now level %d." % [Market.UPGRADES[id].name, level]
		"paint", "trim":
			var index := int(id) if id.is_valid_int() else -1
			if index < 0 or index >= Furnishings.FINISHES.size():
				return "Unknown finish."
			if int(data[kind]) == index:
				return "Your ship already has that finish."
			if index > 0 and not _pay(peer_id, int(Market.PAINT_PRICE[int(Furnishings.finish(index).tier)])):
				return "Not enough credits."
			data[kind] = index
			return "%s finish applied." % Furnishings.finish(index).name
		"hull":
			return _change_hull(peer_id, data, id)
	return "Unknown order."


## Hulls stay yours once bought. The bay keeps everything built in it, so a smaller one must still hold it all.
func _change_hull(peer_id: int, data: Dictionary, id: String) -> String:
	if not Galaxy.HULLS.has(id) or str(data.hull_id) == id:
		return "That is the ship you fly."
	var spec := hull_spec(data.merged({"hull_id": id}, true))
	for node in get_tree().get_nodes_in_group("building"):
		if Galaxy.ship_slot_at(node.global_position) == int(data.slot) and not Layout.in_bay(spec, node.global_position - origin(data), 0.4):
			return "Some of what you built would not fit in the %s. Pick it up first." % spec.name
	if Market.freight_used(data.cargo) > freight_room(data.merged({"hull_id": id}, true)):
		return "Your freight would not fit in the %s." % spec.name
	if not data.hulls.has(id):
		if not _pay(peer_id, int(spec.price)):
			return "Not enough credits."
		data.hulls.append(id)
	data.hull_id = id
	data.hp = max_hp(data)
	data.shield = max_shield(data)
	for player in get_tree().get_nodes_in_group("player"):
		if Galaxy.ship_slot_at(player.global_position) == int(data.slot):
			move_player(player, origin(data) + Layout.spawn_point(spec), 0.0)
	return "The %s is yours. Everything aboard was moved over." % spec.name


func freight_room(data: Dictionary) -> int:
	return int(Market.freight_room(str(data.hull_id), upgrade(data, "cargo")) * (1.0 + Crew.adds(data, "freight")))


# --- building ----------------------------------------------------------------------------------

## The height to build at, and for a ship its deck as ready-made foundations.
func build_zone(aim: Vector3, pieces: Array) -> Dictionary:
	var slot := Galaxy.ship_slot_at(aim)
	if slot >= 0:
		var data := ship(slot)
		if data.is_empty():
			return {"problem": "There is nothing to build on here."}
		var deck := Galaxy.ship_origin(slot)
		var stage := Layout.deck_at(hull_spec(data), aim.y - deck.y - 0.1)
		deck.y += float(stage.get("y", 0.0))
		if stage.is_empty() or not Layout.in_bay(hull_spec(data), aim - Galaxy.ship_origin(slot) - Vector3(0, 0.1, 0), 0.5):
			return {"base_y": deck.y - 0.25, "problem": "Build in the ship's bay."}
		var pads := []
		for cell in Layout.build_cells(stage):
			var at := deck + Vector3(cell.x, -0.125, cell.y)
			if at.distance_to(aim) < 9.0:
				pads.append({"entity_id": "", "def_id": "deck", "role": "foundation", "position": at, "yaw": 0, "size": Vector3(2, 0.25, 2)})
		return {"base_y": deck.y - 0.25, "pads": pads}
	if structures.up_here(aim):
		return structures.build_zone(aim)
	if absf(aim.y - Homes.ALTITUDE) < 20.0:
		return homes.build_zone(aim)
	if Journal.rifts.up_here(aim):
		return {"problem": "Nothing you build in a rift would stay."}
	var site := Galaxy.site_at(aim)
	if site.is_empty():
		return {"problem": "There is nothing to build on here."}
	if Galaxy.is_wild(site):
		return {"problem": "This world has no land office. You can't build on uncharted worlds."}
	if str(Galaxy.SITES[site].kind) == "station":
		return {"problem": "Meridian security does not allow building here."}
	if str(Galaxy.SITES[site].kind) == "valley" or world == null:
		return {}
	# A base takes its height from its first foundation, so it stays level on rolling ground.
	var best := 14.0
	var base_y := INF
	for piece: Dictionary in pieces:
		if str(piece.role) == "foundation":
			var d := Vector2(piece.position.x - aim.x, piece.position.z - aim.z).length()
			if d < best:
				best = d
				base_y = piece.position.y - 0.125
	if base_y == INF:
		base_y = world.ground_height(site, aim.x, aim.z)
	return {"base_y": base_y}


## Keeps bays walkable and landing pads clear.
## Character that owns the ship or home around this point, or nothing outside of them.
func place_owner(at: Vector3) -> String:
	if not active:
		return ""
	var rooms: int = structures.index_at(at)
	if rooms >= 0:
		return str(structures.structures[rooms].owner)
	var home: int = homes.index_at(at)
	return str(homes.homes[home].owner) if home >= 0 else str(ship_at(at).get("owner", ""))


## A crew may furnish a ship together. Homes are open to strangers, so only their owner furnishes them.
func guest_problem(character_id: String, at: Vector3) -> String:
	if active and structures.index_at(at) >= 0:
		return "" if structures.level(structures.index_at(at), character_id) >= Structures.HELPER else "Only the owner and trusted helpers can furnish this place."
	if active and homes.index_at(at) >= 0 and place_owner(at) != character_id:
		return "Only the owner can furnish this home."
	return structures.towns.problem(character_id, "", at) if active else "" # a settlement decides who builds on its ground


func build_problem(def: Dictionary, at: Vector3) -> String:
	if str(def.get("does", "")) == "teleport" and at.y < Teleporters.INDOORS:
		return "A teleporter belongs indoors, aboard a ship or in a home."
	var slot := Galaxy.ship_slot_at(at)
	if slot >= 0:
		var data := ship(slot)
		var size: Vector3 = def.get("size", Vector3.ONE)
		if not str(def.get("role", "")) in ["decor", "storage", "station"]:
			return "A ship already has walls and floors. Place furniture and equipment instead."
		if data.is_empty() or not Layout.in_bay(hull_spec(data), at - Galaxy.ship_origin(slot), 0.4 if def.get("mount", "floor") == "wall" else 0.0):
			return "Build in the ship's bay."
		if bool(def.get("ground", false)):
			return "That belongs on the ground."
		var spot := at - Galaxy.ship_origin(slot)
		var stage := Layout.deck_at(hull_spec(data), spot.y)
		spot.y -= float(stage.y)
		if spot.y + size.y * 0.5 > Layout.HEIGHT + 0.05:
			return "That is too tall for the bay."
		# Both doors of the bay stay walkable. Rugs and things on walls and ceilings are never in the way.
		if float(stage.y) != 0.0:
			if def.get("mount", "floor") == "floor" and size.y > 0.2 and absf(spot.x) < 1.5 + size.x * 0.5 and spot.z - size.z * 0.5 < -3.6:
				return "Keep the lift clear."
		elif def.get("mount", "floor") == "floor" and size.y > 0.2 and absf(spot.x) < 0.9 + size.x * 0.5:
			for door: float in [Layout.BAY_FRONT, Layout.bay_back(hull_spec(data))]:
				if absf(spot.z - door) < 1.5 + size.z * 0.5:
					return "Keep the doorway clear."
		return ""
	if structures.up_here(at):
		return structures.build_problem(def, at)
	if absf(at.y - Homes.ALTITUDE) < 20.0:
		return homes.build_problem(def, at)
	if structures.covers(at):
		return "A structure stands there."
	if world != null and world.has_method("near_pad") and world.near_pad(at):
		return "Keep the pod station clear." if PodPath.on else "Keep the landing pads clear."
	if PodPath.on and at.y < 400.0:
		return pods.in_the_way(at)
	return ""


# --- pilot -------------------------------------------------------------------------------------

func _take_seat(data: Dictionary, player: Node3D) -> void:
	var peer_id := int(player.owner_peer_id)
	if int(data.pilot) == peer_id:
		_leave_seat(data)
		return
	if int(data.pilot) > 0 and player_of(int(data.pilot)) != null:
		tell(peer_id, "Someone is already in the pilot seat.")
		return
	if bool(data.locked) and str(player.character_id) != str(data.owner):
		tell(peer_id, "The owner has locked the controls.")
		return
	data.pilot = peer_id
	player.set("held_by", "ship")
	if player.has_node("Visual"):
		player.get_node("Visual").rotation.y = 0.0
	move_player(player, origin(data) + Layout.SEAT, 0.0)
	_broadcast()


func _leave_seat(data: Dictionary) -> void:
	var player := player_of(int(data.pilot))
	data.pilot = 0
	data.stick = Vector3.ZERO
	data.firing = false
	data.boost = false
	if player != null:
		player.set("held_by", "")
		move_player(player, origin(data) + Layout.SEAT_EXIT, 0.0)
	_broadcast()


@rpc("any_peer", "reliable", "call_remote")
func request_leave_seat() -> void:
	if multiplayer.is_server():
		var data := piloted_by(multiplayer.get_remote_sender_id())
		if not data.is_empty():
			_leave_seat(data)


## stick is pitch, yaw, roll in -1..1.
@rpc("any_peer", "unreliable_ordered", "call_remote")
func pilot_input(stick: Vector3, throttle: float, boost: bool, firing: bool) -> void:
	if not multiplayer.is_server():
		return
	apply_pilot_input(multiplayer.get_remote_sender_id(), stick, throttle, boost, firing)


func apply_pilot_input(peer_id: int, stick: Vector3, throttle: float, boost: bool, firing: bool) -> void:
	var data := piloted_by(peer_id)
	if data.is_empty() or not stick.is_finite() or not is_finite(throttle):
		return
	# Standing on a pad the controls are dead until the launch.
	if str(data.mode) in [DOCKED, LAUNCHING, LANDING, ORBIT]:
		data.merge({"stick": Vector3.ZERO, "throttle": 0.0, "boost": false, "firing": false}, true)
		return
	data.stick = stick.clamp(-Vector3.ONE, Vector3.ONE)
	data.input_msec = Time.get_ticks_msec()
	data.boost = boost
	data.firing = firing
	if str(data.course).is_empty():
		data.throttle = clampf(throttle, 0.0, 1.0)
	elif stick.length() > 0.35:
		data.course = ""
		tell(peer_id, "Autopilot off.")
		_broadcast()


@rpc("any_peer", "reliable", "call_remote")
func request_flight(order: String, target: String) -> void:
	if not multiplayer.is_server():
		return
	flight_order(multiplayer.get_remote_sender_id(), order, target)


## Orders from the pilot, or from a crew member at the star map.
func flight_order(peer_id: int, order: String, target: String = "") -> String:
	var player := player_of(peer_id)
	if player == null:
		return "missing"
	var data := ship_at(player.global_position)
	if data.is_empty():
		return "missing"
	if bool(data.locked) and str(player.character_id) != str(data.owner):
		tell(peer_id, "The owner has locked the controls.")
		return "locked"
	var problem := _order(data, order, target)
	if not problem.is_empty():
		tell(peer_id, problem)
		_event(data, "alert", problem)
	else:
		Persist.mark_world_dirty()
		_broadcast()
	return problem


func _order(data: Dictionary, order: String, target: String) -> String:
	var mode := str(data.mode)
	match order:
		"launch":
			if mode == ORBIT:
				data.site = ""
				data.mode = FLYING
				data.flown = true
				_event(data, "arrive", "Leaving orbit. Helm is yours.")
				return ""
			if mode != DOCKED:
				return "The ship is already in flight."
			data.last_site = data.site
			_set_mode(data, LAUNCHING, LAUNCH_SEC)
			_event(data, "launch", "Launching from %s" % Galaxy.SITES[str(data.site)].name)
		"land":
			if mode != FLYING:
				return "The ship is not in open space."
			var body_id := landable(data)
			if body_id.is_empty():
				return "Nothing to land on nearby. Fly closer to a planet or station."
			var site := str(Galaxy.body(str(data.system), body_id).site)
			if waits_above(site):
				pods.hold(data, site)
				_event(data, "docked", "In orbit above %s. Pods leave from the airlock." % Galaxy.SITES[site].name)
				return ""
			if PodPath.on and wilds.open(site):
				if data.has("landing"):
					return "The ship is still looking for a place to land."
				pods.land(data, site, landing_point(site, target))
				return ""
			if not wilds.open(site):
				return "Four other expeditions hold every landing beacon. Wait in orbit until one leaves."
			# On an uncharted world the order names one of its landing sites, see game/landing_sites.gd.
			var pick := int(target) if target.is_valid_int() and Galaxy.is_wild(site) else -1
			var pad := _free_pad(site, int(data.slot), pick)
			if pad < 0 and pick >= 0:
				return "Both landing pads there are taken. Choose another landing site." if pick > 0 else "The pads by the beacon are taken. Choose another landing site."
			if pad < 0:
				return "Every landing pad at %s is taken." % Galaxy.SITES[site].name
			data.site = site
			data.pad = pad
			data.course = ""
			_set_mode(data, LANDING, LAND_SEC)
			_event(data, "land", "Descending to %s" % Galaxy.SITES[site].name)
		"course":
			if mode != FLYING:
				return "Launch before setting a course."
			if Galaxy.body(str(data.system), target).is_empty():
				return "That is not in this system."
			data.course = target
			_event(data, "course", "Autopilot set for %s" % Galaxy.body(str(data.system), target).name)
		"salvage":
			if mode != FLYING:
				return "Launch before you send the drone."
			return signals.start(data)
		"skip":
			if not mode in [LAUNCHING, LANDING]:
				return ""
			if not bool(data.get("flown", false)):
				return "Enjoy the view. You can skip this from the next launch on."
			data.timer = minf(float(data.timer), FlightPath.SKIP_TO)
		"stop":
			if mode != FLYING:
				return ""
			data.course = ""
			data.throttle = 0.0
		"jump":
			if mode in [DOCKED, ORBIT]:
				return "Launch before you jump." if mode == DOCKED else "Leave orbit before you jump."
			if mode != FLYING:
				return "The jump drive is busy."
			if not Galaxy.SYSTEMS.has(target) or target == str(data.system):
				return "Choose another star system."
			var cost := jump_cost(data, target)
			if float(data.fuel) < cost:
				return "That jump needs %d fuel. You have %d." % [int(cost), int(data.fuel)]
			data.fuel = float(data.fuel) - cost
			data.target = target
			data.course = ""
			_set_mode(data, WARPING, WARP_SEC)
			_event(data, "warp", "Jumping to %s" % Galaxy.SYSTEMS[target].name)
		_:
			return "Unknown order."
	return ""


## The landing site a pilot picked on an uncharted world, from its middle. Without a pick, nothing.
func landing_point(site: String, target: String) -> Vector3:
	if not target.is_valid_int() or not ResourceLoader.exists("res://game/landing_sites.gd"):
		return Vector3.INF
	var sites: Array = load("res://game/landing_sites.gd").of(site)
	return sites[int(target)].at if int(target) >= 0 and int(target) < sites.size() else Vector3.INF


func _set_mode(data: Dictionary, mode: String, seconds := 0.0) -> void:
	data.mode = mode
	data.timer = seconds


func _free_pad(site: String, slot: int, landing_site := -1) -> int:
	var taken := {}
	for other: int in ships:
		var data: Dictionary = ships[other]
		if other != slot and str(data.site) == site and str(data.mode) in [DOCKED, LANDING, LAUNCHING]:
			taken[int(data.pad)] = true
	for i: int in (LandingSites.pads_of(clampi(landing_site, 0, Galaxy.Frontier.PLOTS)) if landing_site >= 0 else range(Galaxy.pads(site))):
		if not taken.has(i):
			return i
	return -1


func _put_in_orbit(data: Dictionary) -> void:
	var site: Dictionary = Galaxy.SITES.get(str(data.site), Galaxy.SITES[str(data.last_site)])
	data.system = str(site.system)
	data.pos = Galaxy.orbit_point(str(site.system), str(site.body), int(data.slot))
	var to_body: Vector3 = Galaxy.body(str(site.system), str(site.body)).at - (data.pos as Vector3)
	# Leaves with the planet behind and below.
	data.rot = Quaternion(Basis.looking_at(-to_body.normalized() + Vector3(0, 0.15, 0), Vector3.UP))
	data.site = ""
	data.erase("spot")
	data.speed = 60.0
	data.throttle = 0.25
	data.mode = FLYING


# --- simulation --------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not active or not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	for slot: int in ships:
		step_ship(ships[slot], delta)
	pods.step(delta)
	combat.step(delta)
	signals.step(delta)
	wilds.step(delta)
	_fall_check -= delta
	if _fall_check <= 0.0:
		_fall_check = 0.25
		_catch_fallen()
	_sync_left -= delta
	if _sync_left <= 0.0:
		_sync_left = SYNC_SEC
		_send_motion()


## Nobody falls for ever. Whoever drops fast with no ground anywhere below them, or has left the world, is put
## back beside the landing pads of the world they were on, or aboard their ship when they fell out of a room.
func _catch_fallen() -> void:
	for player: Node in get_tree().get_nodes_in_group("player"):
		if not player is CharacterBody3D or not player.is_inside_tree():
			continue
		var peer_id := int(player.owner_peer_id)
		var ride: Node3D = Vehicles.vehicle_of(peer_id)
		var body: Node3D = ride if ride != null else player
		var at := body.global_position
		if at.is_finite() and Galaxy.PLAY_BOUNDS.has_point(at):
			# A pilot who dives past the edge of the map can still pull up.
			if float(body.velocity.y) > -FALLING or (ride != null and at.y > -20.0):
				continue
			var skip: Array[RID] = [player.get_rid()]
			if ride != null:
				skip.append(ride.get_rid())
			var ray := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 2600.0, 1, skip)
			if float(body.velocity.y) > -FALLING_FAR and not player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				continue
		if ride != null:
			Vehicles.server_leave(peer_id, true)
			Vehicles.server_wreck(ride)
		_bring_back(player, at)


func _bring_back(player: Node3D, at: Vector3) -> void:
	var peer_id := int(player.owner_peer_id)
	print("Peer %d fell out of the world at %s and was brought back" % [peer_id, at])
	var mine := ship_of(str(player.character_id))
	var site := Galaxy.site_at(at) if at.is_finite() else ""
	if (site.is_empty() or at.y > 300.0) and not mine.is_empty():
		board(player, mine)
	else:
		var way: Dictionary = world.pad_exit(site if not site.is_empty() else Galaxy.HOME_SITE, 0)
		move_player(player, way.position, float(way.yaw))
	tell(peer_id, "You fell out of the world and were brought back.")


## Free fuel for a ship that waits somewhere, up to what one long jump needs.
func refuel(data: Dictionary, delta: float) -> void:
	if float(data.fuel) < DOCKED_FUEL_FLOOR:
		data.fuel = minf(DOCKED_FUEL_FLOOR, float(data.fuel) + delta * 2.0)


func step_ship(data: Dictionary, delta: float) -> void:
	var mends := Crew.adds(data, "repair")
	if mends > 0.0 and float(data.hp) < max_hp(data):
		data.hp = minf(max_hp(data), float(data.hp) + max_hp(data) * mends * delta / 60.0)
	match str(data.mode):
		DOCKED, ORBIT:
			data.speed = 0.0
			if str(data.mode) == ORBIT:
				pods.drift(data, delta)
			refuel(data, delta)
			data.shield = minf(max_shield(data), float(data.shield) + delta * 12.0)
			return
		LAUNCHING:
			data.timer = float(data.timer) - delta
			if float(data.timer) <= 0.0:
				_put_in_orbit(data)
				data.flown = true
				_event(data, "arrive", "In orbit. Helm is yours.")
				_broadcast()
			return
		LANDING:
			data.timer = float(data.timer) - delta
			data.speed = move_toward(float(data.speed), 40.0, delta * 80.0)
			if float(data.timer) <= 0.0:
				data.mode = DOCKED
				data.last_site = data.site
				data.speed = 0.0
				data.throttle = 0.0
				_event(data, "docked", "Docked at %s" % Galaxy.SITES[str(data.site)].name)
				Persist.mark_world_dirty()
				_broadcast()
			return
		WARPING:
			data.timer = float(data.timer) - delta
			if float(data.timer) <= 0.0:
				data.system = data.target
				data.target = ""
				data.pos = Galaxy.arrival_point(str(data.system), int(data.slot))
				data.rot = Quaternion.IDENTITY
				data.speed = 90.0
				data.throttle = 0.4
				data.mode = FLYING
				_event(data, "arrive", "Arrived in %s" % Galaxy.SYSTEMS[str(data.system)].name)
				if str(Galaxy.SYSTEMS[str(data.system)].danger) == "Patrolled":
					patrol_scan(data, randf())
				Persist.mark_world_dirty()
				_broadcast()
			return
	_fly(data, delta)
	data.shield = minf(max_shield(data), float(data.shield) + delta * 2.5)


## A patrol looks into the freight bay. luck is 0 to 1; a low one is bad.
func patrol_scan(data: Dictionary, luck: float) -> void:
	var found := Market.contraband(data.cargo)
	if (found.goods as Dictionary).is_empty():
		return
	if luck >= Market.scan_chance(upgrade(data, "hidden")):
		_event(data, "alert", "A patrol passes by and notices nothing.")
		return
	for id: String in found.goods:
		data.cargo.erase(id)
	var fine := 0
	for player in get_tree().get_nodes_in_group("player"):
		if str(player.character_id) == str(data.owner):
			fine = mini(int(found.fine), Economy.credits_of(int(player.owner_peer_id)))
			Economy.add_credits(int(player.owner_peer_id), -fine)
			player._push_credits()
			player._mark_persist_dirty()
	_event(data, "alert", "Patrol scan. Illegal freight seized, fined %d credits." % fine)


func _fly(data: Dictionary, delta: float) -> void:
	var stick: Vector3 = data.stick
	if Time.get_ticks_msec() - int(data.input_msec) > INPUT_TIMEOUT_MSEC:
		stick = Vector3.ZERO
		data.boost = false
		data.firing = false
	var rot: Quaternion = data.rot
	var goal := top_speed(data) * float(data.throttle)
	if not str(data.course).is_empty():
		var target := Galaxy.orbit_point(str(data.system), str(data.course), int(data.slot))
		var way := target - (data.pos as Vector3)
		if way.length() < 60.0:
			var there := str(Galaxy.body(str(data.system), str(data.course)).name)
			var arrived := str(data.course)
			data.course = ""
			data.throttle = 0.0
			goal = 0.0
			data.facing = arrived
			data.arrived_msec = Time.get_ticks_msec()
			_event(data, "hold", "Holding at %s" % there)
			_broadcast()
		else:
			way = _way_around(str(data.system), data.pos, target) - (data.pos as Vector3)
			var wanted := Quaternion(Basis.looking_at(way.normalized(), Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT))
			var angle := rot.angle_to(wanted)
			if angle > 0.001:
				rot = rot.slerp(wanted, minf(1.0, 0.9 * delta / angle))
			goal = clampf(way.length() * 0.7, 40.0, speed_limit(data)) if angle < 0.4 else top_speed(data) * 0.3
			stick = Vector3.ZERO
	elif bool(data.boost) and float(data.throttle) > 0.05:
		goal = speed_limit(data)
	if data.has("facing"): # the autopilot is done: the nose swings round to the place, until the pilot steers
		var to := (Galaxy.body(str(data.system), str(data.facing)).get("at", data.pos) as Vector3) - (data.pos as Vector3)
		var look := Quaternion(Basis.looking_at(to.normalized(), Vector3.UP if absf(to.normalized().y) < 0.95 else Vector3.RIGHT)) if to.length() > 1.0 else rot
		var left := rot.angle_to(look)
		if left < 0.004 or stick.length() > 0.1 or not str(data.course).is_empty() \
				or (float(data.throttle) > 0.05 and Time.get_ticks_msec() - int(data.arrived_msec) > 1000): # what the pilot sent before hearing of it
			data.erase("facing")
		else:
			rot = rot.slerp(look, minf(1.0, minf(0.7, left * 1.6 + 0.05) * delta / left))
	data.spin = (data.spin as Vector3).lerp(stick * TURN, 1.0 - exp(-7.0 * delta))
	var spin: Vector3 = data.spin
	rot = (rot * Quaternion(Vector3.RIGHT, spin.x * delta) * Quaternion(Vector3.UP, spin.y * delta) * Quaternion(Vector3.BACK, spin.z * delta)).normalized()
	data.rot = rot
	# The autopilot slows down by 0.7 of its speed each second, so its brakes have to be stronger than that.
	var grip := 0.5 if str(data.course).is_empty() or goal > float(data.speed) else 0.9
	data.speed = move_toward(float(data.speed), goal, delta * maxf(260.0 if goal > float(data.speed) else 380.0, float(data.speed) * grip))
	var pos: Vector3 = (data.pos as Vector3) + rot * Vector3.FORWARD * float(data.speed) * delta
	data.pos = _keep_clear(data, pos)
	if float(data.speed) > top_speed(data) * BOOST * 1.05:
		combat.cruising(data, delta)


## Where to steer so that the line to the target does not run through a planet.
func _way_around(system: String, from: Vector3, target: Vector3) -> Vector3:
	var line := target - from
	var length := line.length()
	var ahead := line / maxf(length, 0.01)
	var goal := target
	var nearest := INF
	var bodies: Dictionary = Galaxy.SYSTEMS[system].bodies
	for id: String in bodies:
		if str(bodies[id].kind) == "belt":
			continue
		var at: Vector3 = bodies[id].at
		var radius := float(bodies[id].radius)
		var along := (at - from).dot(ahead)
		if along <= 0.0 or along >= length or along > nearest:
			continue
		var off := from + ahead * along - at
		if off.length() > radius * 1.05 + 90.0:
			continue
		nearest = along
		var side := off.normalized() if off.length() > 1.0 else ahead.cross(Vector3.RIGHT if absf(ahead.y) > 0.9 else Vector3.UP).normalized()
		goal = at + side * (radius * 1.3 + 220.0)
	return goal


## Pushes the ship out of planets and turns it back at the edge of a system.
func _keep_clear(data: Dictionary, pos: Vector3) -> Vector3:
	var bodies: Dictionary = Galaxy.SYSTEMS[str(data.system)].bodies
	for id: String in bodies:
		if str(bodies[id].kind) == "belt":
			continue
		var at: Vector3 = bodies[id].at
		var floor_r := float(bodies[id].radius) * 1.02 + 40.0
		var gap := pos - at
		if gap.length() < floor_r:
			pos = at + (gap.normalized() if gap.length() > 0.01 else Vector3.UP) * floor_r
			data.speed = minf(float(data.speed), 80.0)
	return pos.limit_length(12000.0 * Galaxy.WIDE)


## Damage from weapons and collisions. Ships are never lost: a wreck is towed back to its last port.
func damage_ship(data: Dictionary, amount: float) -> void:
	if str(data.mode) != FLYING:
		return
	var through := maxf(0.0, amount - float(data.shield))
	data.shield = maxf(0.0, float(data.shield) - amount)
	data.hp = float(data.hp) - through
	if float(data.hp) > 0.0:
		return
	data.hp = max_hp(data) * 0.35
	if PodPath.on:
		pods.hold(data, str(data.last_site), true)
		_event(data, "wreck", "Hull failure. Rescue tugs towed you to %s." % Galaxy.SITES[str(data.last_site)].name)
		Persist.mark_world_dirty()
		_broadcast()
		return
	if not wilds.open(str(data.last_site)):
		data.last_site = Galaxy.HOME_SITE
	data.site = data.last_site
	data.system = str(Galaxy.SITES[str(data.site)].system)
	data.course = ""
	data.speed = 0.0
	data.throttle = 0.0
	var pad := _free_pad(str(data.site), int(data.slot))
	if pad >= 0:
		data.pad = pad
		data.mode = DOCKED
	else:
		_put_in_orbit(data)
	_event(data, "wreck", "Hull failure. Rescue tugs towed you to %s." % Galaxy.SITES[str(data.last_site)].name)
	Persist.mark_world_dirty()
	_broadcast()


# --- telling clients ---------------------------------------------------------------------------

@rpc("authority", "reliable", "call_remote")
func _receive_clock(server_time: float) -> void:
	Clock.follow(server_time)


func _event(data: Dictionary, kind: String, text: String) -> void:
	ship_event.emit(int(data.slot), kind, text)
	if _online():
		_receive_event.rpc(int(data.slot), kind, text)


@rpc("authority", "reliable", "call_remote")
func _receive_event(slot: int, kind: String, text: String) -> void:
	ship_event.emit(slot, kind, text)


func _online() -> bool:
	return active and multiplayer.has_multiplayer_peer() and multiplayer.is_server() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)


func broadcast() -> void:
	_broadcast()


func _broadcast() -> void:
	ships_changed.emit()
	if _online():
		_receive_ships.rpc(ships.values())


@rpc("authority", "reliable", "call_remote")
func _receive_ships(list: Array) -> void:
	if not active:
		return
	var seen := {}
	for entry: Dictionary in list:
		var slot := int(entry.slot)
		seen[slot] = true
		if ships.has(slot):
			if not entry.has("work"):
				ships[slot].erase("work")
			ships[slot].merge(entry, true)
		else:
			ships[slot] = entry
	for slot: int in ships.keys():
		if not seen.has(slot):
			ships.erase(slot)
	ships_changed.emit()


var _docked_state := {} # slot -> what the players were last told about a ship that stands on its pad


func _send_motion() -> void:
	if not _online():
		return
	var packed := []
	for slot: int in ships:
		var data: Dictionary = ships[slot]
		if str(data.mode) == DOCKED or str(data.mode) == ORBIT and not bool(data.get("gliding", false)): # only when its tank or its shield has filled a little
			var state := Vector3i(int(data.fuel), int(data.shield), int(data.hp))
			if _docked_state.get(slot) == state:
				continue
			_docked_state[slot] = state
		else:
			_docked_state.erase(slot)
		packed.append([slot, data.pos, data.rot, data.speed, data.throttle, data.hp, data.shield, data.fuel, data.timer, data.boost])
	if not packed.is_empty():
		_receive_motion.rpc(packed)


@rpc("authority", "unreliable_ordered", "call_remote")
func _receive_motion(packed: Array) -> void:
	for row: Array in packed:
		if not ships.has(int(row[0])):
			continue
		var data: Dictionary = ships[int(row[0])]
		data.pos = row[1]
		data.rot = row[2]
		data.speed = row[3]
		data.throttle = row[4]
		data.hp = row[5]
		data.shield = row[6]
		data.fuel = row[7]
		data.timer = row[8]
		data.boost = row[9]


func _on_peer_left(peer_id: int) -> void:
	if not active or not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	pods.peer_left(peer_id)
	var data := piloted_by(peer_id)
	if data.is_empty():
		return
	data.pilot = 0
	data.stick = Vector3.ZERO
	data.throttle = 0.0
	data.firing = false
	_broadcast()
