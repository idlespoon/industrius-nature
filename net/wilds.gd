extends Node

## Opens uncharted worlds when a ship comes in to land and closes them when everybody has left. There are a few
## places for them in the galaxy, and the same places are used again. The server decides; clients build the same
## world from its number. Also runs the hazards of every world: a warning, then slow harm.

const Galaxy = preload("res://game/galaxy.gd")
const Hazards = preload("res://game/hazards.gd")
const Wild = preload("res://scenes/places/wild.tscn") ## Ready before the first landing.
const LET_GO_SEC := 20.0 ## A client keeps a world this long after its player has left it.
const KEEP_SEC := 45.0 ## An empty world stays this long, for somebody who turns round at once.

## The server or this client has all of an uncharted world now.
signal ready_now(site: String)

var fleet: Node
var versions := {} # site id -> how the worlds that somebody built on are made, see VERSIONS in game/frontier.gd
var open_worlds := {} # place -> site id
var found := {} # site id -> {"by": name, "unix": time}: who set foot there first
var strain := {} # peer -> 0 to 1: how much a suit has taken
var _kept := {} # entity id -> what was left in it
var _empty := {} # place -> seconds without anybody
var _check := 0.0
var _has := {} # server: peer -> {site id: true}, the uncharted worlds that a player's game has built
var _left := {} # client: site id -> seconds since its player was last there
var _known := {} # client: site id -> true once the server has answered that it knows this game has the world
var _asked := 0.0 # client: seconds since it last said so
var _look := 0.0
var _hud: CanvasLayer


func setup(owner_fleet: Node) -> void:
	fleet = owner_fleet


func reset() -> void:
	for place: int in open_worlds.keys():
		Galaxy.put(open_worlds[place], Vector3.INF)
	open_worlds.clear()
	found.clear()
	strain.clear()
	versions.clear()
	_has.clear()
	_left.clear()
	_known.clear()
	_kept.clear()
	_empty.clear()
	if _hud != null:
		_hud.queue_free()
		_hud = null


## True once the ground, the camps and everything else of a site are there.
func is_ready(site: String) -> bool:
	var root: Node = fleet.world.sites.get(site) if fleet.world != null else null
	return not Galaxy.is_wild(site) or root != null and root.built


## Somebody builds here: from now on this world is always made the way it is made today.
func keep_version(site: String) -> void:
	if Galaxy.is_wild(site) and not versions.has(site):
		versions[site] = int(Galaxy.SITES[site].gen)
		Persist.mark_world_dirty()


## Makes sure a site can be landed on. False when every place is taken by other expeditions.
func open(site: String) -> bool:
	if not Galaxy.is_wild(site) or open_worlds.values().has(site):
		return true
	for place in Galaxy.Frontier.SPOTS.size():
		if not open_worlds.has(place):
			_raise(place, site)
			return true
	for place: int in open_worlds.keys():
		if _deserted(place):
			for slot: int in fleet.ships: # the owner finds it in orbit, with everything aboard
				var data: Dictionary = fleet.ships[slot]
				if str(data.site) == str(open_worlds[place]) and str(data.mode) == fleet.DOCKED:
					if fleet.PodPath.on:
						fleet.pods.hold(data, str(data.site), true)
						continue
					fleet._put_in_orbit(data)
					data.speed = 0.0
					data.throttle = 0.0
			_close(place)
			_raise(place, site)
			fleet._broadcast()
			return true
	return false


## Only ships stand there whose owners are away, and nobody is on the ground or aboard.
func _deserted(place: int) -> bool:
	var site := str(open_worlds[place])
	var here := {}
	if fleet.pods.busy(site):
		return false
	for player: Node3D in get_tree().get_nodes_in_group("player"):
		if player.is_queued_for_deletion():
			continue
		if _where(player) == site:
			return false
		here[str(player.get("character_id"))] = true
		here[Galaxy.ship_slot_at(player.global_position)] = true
	for slot: int in fleet.ships:
		var data: Dictionary = fleet.ships[slot]
		if str(data.site) == site and str(data.mode) != fleet.ORBIT and (str(data.mode) != fleet.DOCKED or here.has(str(data.owner)) or here.has(slot)):
			return false
	return true


## The world somebody is on, also when they are inside a house that stands there.
func _where(player: Node3D) -> String:
	return fleet.structures.site_for(player.global_position) if fleet.structures != null else Galaxy.site_at(player.global_position)


func _raise(place: int, site: String) -> void:
	open_worlds[place] = site
	_empty[place] = 0.0
	Galaxy.put(site, Galaxy.Frontier.SPOTS[place])
	if multiplayer.is_server():
		_build(site)


func _build(site: String) -> void:
	if fleet.world != null and fleet.world.has_method("add_site"):
		var began := Time.get_ticks_msec()
		fleet.world.add_site(site)
		var node: Node3D = fleet.world.sites[site]
		node.finished.connect(func() -> void:
			if multiplayer.is_server():
				_put_back(site)
				_tell_all()
			else:
				_known.erase(site)
				_i_have.rpc_id(1, site)
				fleet.ships_changed.emit() # a ship may have been waiting for its pad
			ready_now.emit(site)
			print("Opened %s (%s) in %d ms" % [site, Galaxy.SITES[site].name, Time.get_ticks_msec() - began]))


func _close(place: int) -> void:
	var site := str(open_worlds[place])
	if multiplayer.is_server():
		_keep(site)
		if fleet.world != null and fleet.world.sites.has(site):
			Vehicles.clear_site(fleet.world.sites[site], Galaxy.SITES[site].at, 700.0)
	open_worlds.erase(place)
	_empty.erase(place)
	_left.erase(site)
	_known.erase(site)
	for peer: int in _has:
		_has[peer].erase(site)
	if fleet.world != null and fleet.world.has_method("remove_site"):
		fleet.world.remove_site(site)
	Galaxy.put(site, Vector3.INF)
	print("Closed %s" % site)


func sync_peer(peer_id: int) -> void:
	_show.rpc_id(peer_id, _standing(), found)


func _tell_all() -> void:
	if fleet._online():
		_show.rpc(_standing(), found)


## Clients only hear of a world once the server has all of it: its camps answer nobody before that.
func _standing() -> Dictionary:
	var out := {}
	for place: int in open_worlds:
		var root: Node = fleet.world.sites.get(open_worlds[place]) if fleet.world != null else null
		if root != null and root.built:
			out[place] = open_worlds[place]
	return out


@rpc("authority", "reliable", "call_remote")
func _show(worlds: Dictionary, finders: Dictionary) -> void:
	if not fleet.active:
		return
	found = finders
	for place: int in open_worlds.keys():
		if str(worlds.get(place, "")) != str(open_worlds[place]):
			_close(place)
	for place: int in worlds:
		if not open_worlds.has(place):
			_raise(place, str(worlds[place]))
	fleet.ships_changed.emit() # a ship may have been waiting for its pad


# --- each player's game builds only the world its player is at -------------------------------------

func _process(delta: float) -> void:
	_look += delta
	if _look < 0.2 or fleet == null or not fleet.active or fleet.world == null or open_worlds.is_empty() or not multiplayer.has_multiplayer_peer() or multiplayer.is_server():
		return
	var gone := _look
	_look = 0.0
	var wanted := _wanted()
	for site: String in open_worlds.values():
		if wanted.has(site):
			_left[site] = 0.0
			if not fleet.world.sites.has(site):
				_build(site)
			elif fleet.world.sites[site].built and not _known.has(site):
				_asked += gone
				if _asked >= 2.0: # the airlock stays shut until the server knows
					_asked = 0.0
					_i_have.rpc_id(1, site)
		elif fleet.world.sites.has(site) and fleet.world.sites[site].built:
			var before := float(_left.get(site, 0.0))
			_left[site] = before + gone
			if before < LET_GO_SEC and before + gone >= LET_GO_SEC:
				_i_leave.rpc_id(1, site) # nothing more is sent about it, and then it can go


## Where this player is, and where the ship they are in stands or is about to.
func _wanted() -> Dictionary:
	var out := {}
	var player: Node3D = fleet.player_of(multiplayer.get_unique_id())
	if player == null:
		return out
	out[_where(player)] = true
	var data: Dictionary = fleet.ships.get(Galaxy.ship_slot_at(player.global_position), {})
	var ride: Dictionary = fleet.pods.ride_of(multiplayer.get_unique_id())
	if not ride.is_empty():
		out[str(ride.site)] = true
	if str(data.get("mode", "")) in [fleet.DOCKED, fleet.LANDING]:
		out[str(data.site)] = true
	return out


## Whether a player's game has built a world, so that the player can be put there.
func has_built(peer: int, site: String) -> bool:
	return not Galaxy.is_wild(site) or (is_ready(site) if peer <= 1 or not multiplayer.get_peers().has(peer) else _has.get(peer, {}).has(site))


## Everybody who needs to hear about something that stands at a point.
func peers_at(at: Vector3) -> Array:
	var site := Galaxy.site_at(at)
	return Array(multiplayer.get_peers()).filter(func(peer: int) -> bool: return has_built(peer, site))


@rpc("any_peer", "reliable", "call_remote")
func _i_have(site: String) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not open_worlds.values().has(site) or not is_ready(site):
		return
	if not _has.has(peer):
		_has[peer] = {}
	_you_have.rpc_id(peer, site)
	if _has[peer].has(site):
		return
	_has[peer][site] = true
	var root: Node = fleet.world.sites[site]
	for node in get_tree().get_nodes_in_group("resource_node"): # what has been dug since
		if root.is_ancestor_of(node):
			node.sync_to(peer)


@rpc("authority", "reliable", "call_remote")
func _you_have(site: String) -> void:
	_known[site] = true


@rpc("any_peer", "reliable", "call_remote")
func _i_leave(site: String) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server():
		return
	if _has.has(peer):
		_has[peer].erase(site)
	var root: Node = fleet.world.sites.get(site) if fleet.world != null else null
	if root != null:
		for camp in get_tree().get_nodes_in_group("encounter"):
			if root.is_ancestor_of(camp):
				camp.forget(peer)
	_let_go.rpc_id(peer, site)


@rpc("authority", "reliable", "call_remote")
func _let_go(site: String) -> void:
	_known.erase(site) # whoever came back meanwhile says so again
	if not fleet.active or fleet.world == null or not fleet.world.sites.has(site):
		return
	fleet.world.remove_site(site) # if its player has come back meanwhile, it is built anew
	_left.erase(site)


# --- what stays when a world closes ----------------------------------------------------------------

## Chests stay as they were left, so that nobody can empty the same one twice.
func _keep(site: String) -> void:
	var root: Node = fleet.world.sites.get(site) if fleet.world != null else null
	if root == null or not root.built:
		return
	for node in get_tree().get_nodes_in_group("storage_container"):
		if root.is_ancestor_of(node):
			_kept[str(node.entity_id)] = node.snapshot()
	for item in get_tree().get_nodes_in_group("world_item"):
		if item is Node3D and Galaxy.site_at(item.global_position) == site:
			item.queue_free()


func _put_back(site: String) -> void:
	var root: Node = fleet.world.sites.get(site) if fleet.world != null else null
	if root == null or not root.built:
		return
	for node in get_tree().get_nodes_in_group("storage_container"):
		if root.is_ancestor_of(node) and _kept.has(str(node.entity_id)):
			node.apply_snapshot(_kept[str(node.entity_id)])


func snapshot() -> Dictionary:
	for place: int in open_worlds:
		var root: Node = fleet.world.sites.get(open_worlds[place]) if fleet.world != null else null
		if root != null and root.built:
			for node in get_tree().get_nodes_in_group("storage_container"):
				if root.is_ancestor_of(node):
					_kept[str(node.entity_id)] = node.snapshot()
	return {"kept": _kept.duplicate(), "found": found.duplicate(true), "versions": versions.duplicate()}


func restore(saved: Variant) -> void:
	if not saved is Dictionary:
		return
	_kept = (saved.get("kept", {}) as Dictionary).duplicate()
	for site: String in saved.get("versions", {}):
		versions[site] = int(saved.versions[site])
	for site: String in saved.get("found", {}):
		if Galaxy.is_wild(site):
			found[site] = saved.found[site]


# --- every second --------------------------------------------------------------------------------

func step(delta: float) -> void:
	_check += delta
	if _check < 1.0:
		return
	var gone := _check
	_check = 0.0
	var busy := {}
	for slot: int in fleet.ships:
		var data: Dictionary = fleet.ships[slot]
		if str(data.mode) in [fleet.DOCKED, fleet.LANDING, fleet.LAUNCHING]:
			busy[str(data.site)] = true
	for ride: Dictionary in fleet.pods.rides.values():
		busy[str(ride.site)] = true
	for player: Node3D in get_tree().get_nodes_in_group("player"):
		if player.is_queued_for_deletion():
			continue
		var site := _where(player)
		if not site.is_empty():
			busy[site] = true
			if Galaxy.is_wild(site) and not found.has(site):
				_claim(site, player)
		_expose(player, gone)
	for place: int in open_worlds.keys():
		_empty[place] = 0.0 if busy.has(open_worlds[place]) else float(_empty.get(place, 0.0)) + gone
		if float(_empty[place]) > KEEP_SEC:
			_close(place)
			Persist.mark_world_dirty()
			_tell_all()


func _claim(site: String, player: Node) -> void:
	var name := str(player.display_name).get_slice("#", 0)
	found[site] = {"by": name, "unix": int(Time.get_unix_time_from_system())}
	fleet.tell(int(player.owner_peer_id), "You are the first to set foot on %s. The star map now carries your name." % Galaxy.SITES[site].name)
	Persist.mark_world_dirty()
	_tell_all()


## A suit takes strain where the air is bad and recovers where it is not. Only a full measure hurts.
func _expose(player: Node3D, seconds: float) -> void:
	var peer := int(player.owner_peer_id)
	var before := float(strain.get(peer, 0.0))
	var there := Hazards.at(get_tree(), player.global_position) if player.is_alive() else {}
	var now := before
	var kind := str(there.get("kind", ""))
	if there.is_empty():
		now = maxf(0.0, before - seconds / 12.0)
	else:
		var power := float(there.power) * (1.0 - Hazards.guard(player, kind))
		now = minf(1.0, before + seconds * power / Hazards.SECONDS) if power > 0.02 else maxf(0.0, before - seconds / 30.0)
		if now >= 1.0:
			player.server_suffer(Hazards.HURT * seconds)
	strain[peer] = now
	if (now > 0.0 or before > 0.0) and fleet._online() and multiplayer.get_peers().has(peer):
		_feel.rpc_id(peer, now, kind)


@rpc("authority", "reliable", "call_remote")
func _feel(amount: float, kind: String) -> void:
	strain[multiplayer.get_unique_id()] = amount
	if DisplayServer.get_name() == "headless":
		return
	if _hud == null:
		_hud = load("res://scenes/places/hazard_hud.gd").new()
		add_child(_hud)
	_hud.show_strain(amount, kind)
