extends "res://scenes/world/valley.gd"

## The whole playable galaxy in one scene: the home valley, landing sites on other worlds, a station
## and the interior of every starship. See game/galaxy.gd for how they are laid out.

const Galaxy = preload("res://game/galaxy.gd")
const PlanetSite = preload("res://scenes/space/planet_site.gd")
const StationSite = preload("res://scenes/space/station_site.gd")
const OceanSite = preload("res://scenes/space/ocean_site.gd")
const VehiclePad = preload("res://scenes/vehicles/vehicle_pad.gd")
const LandingPad = preload("res://scenes/space/landing_pad.gd")
const PodStation = preload("res://scenes/space/pod_station.gd")
const PodPath = preload("res://game/pod_path.gd")
const LandingSites = preload("res://game/landing_sites.gd")
const ShipInterior = preload("res://scenes/space/ship_interior.gd")
const ShipHull = preload("res://scenes/space/ship_hull.gd")
const HomeInterior = preload("res://scenes/homes/home_interior.gd")
const Console = preload("res://scenes/space/ship_console.gd")
const Art = preload("res://game/art.gd")
const SignPost = preload("res://scenes/space/sign_post.gd")

## Landing pads north of the outpost gate: middle of the deck.
const VALLEY_PADS: Array[Vector3] = [Vector3(-15, 1.5, 34), Vector3(17, 1.7, 34), Vector3(-37, 1.5, 38), Vector3(37, 2.0, 40)]
const GONE := Vector3(0, -4000, 0)
const BEACON_PAD := 1 ## Uncharted worlds have their pod beacon where this pad used to be.

var sites := {} # site id -> Node3D
var _ships: Node3D
var _homes: Node3D
var _valley: Array[Node3D] = [] # what belongs to the home valley only
var _view: Node
var _note: CanvasLayer ## Covers the screen while a player's game builds the worlds.
var _step_began := 0


func _ready() -> void:
	play_bounds = Galaxy.PLAY_BOUNDS
	if _shows_building():
		# Nothing from the server is read before everything it speaks about is there. Session opens a new connection afterwards.
		_note = load("res://scenes/boot/building_note.gd").new()
		add_child(_note)
		Session.building = true
		get_tree().multiplayer_poll = false
		get_viewport().disable_3d = true
	for child in get_children():
		if child is Node3D and not child is Light3D and not child is Camera3D and not str(child.name) in ["Players", "WorldItems", "Buildings", "Vehicles"]:
			_valley.append(child)
	_ships = Node3D.new()
	_ships.name = "Ships"
	add_child(_ships)
	_homes = Node3D.new()
	_homes.name = "Homes"
	add_child(_homes)
	_clear_pads()
	_add_plot()
	for i in (1 if PodPath.on else VALLEY_PADS.size()):
		add_child(LandingPad.make("ValleyPad_%d" % i, VALLEY_PADS[i], 1.3))
	var settled := Galaxy.SITES.keys().filter(func(id: String) -> bool: return not str(Galaxy.SITES[id].kind) in ["valley", "wild"])
	for i in settled.size():
		if _note != null and not await _breathe(0.75 * i / settled.size(), str(Galaxy.SITES[settled[i]].name)):
			return
		add_site(settled[i])
		while not Session.later.is_empty():
			if not await _breathe(0.75 * (i + 0.5) / settled.size(), str(Galaxy.SITES[settled[i]].name)):
				return
			Session.later.pop_front().call()
	if _note != null and not await _breathe(0.75, str(Galaxy.SITES[Galaxy.HOME_SITE].name)):
		return
	if PodPath.on:
		add_child(PodStation.make(Galaxy.HOME_SITE, true, pad_pose(Galaxy.HOME_SITE, 0), str(Galaxy.SITES[Galaxy.HOME_SITE].name)))
	_add_terminals()
	_add_residences()
	Fleet.start(self)
	Fleet.ships_changed.connect(_refresh_ships)
	Fleet.homes.changed.connect(_refresh_homes)
	super()
	if _note != null and not await _breathe(0.82, "Outposts"):
		return
	load("res://scenes/world/colony.gd").solidify(self)
	var shown := DisplayServer.get_name() != "headless"
	if shown and Session.mode != "server":
		load("res://scenes/world/colony.gd").dress(self)
	if _note != null and not await _breathe(0.92, "Stars and planets"):
		return
	if (shown or OS.has_environment("PLAY_WITHOUT_WINDOW")) and Session.mode != "server":
		_view = load("res://scenes/space/space_view.gd").new()
		_view.name = "SpaceView"
		add_child(_view)
		_view.setup(self)
		_view.name = "SpaceView"
	if _note != null:
		if not await _breathe(1.0, ""):
			return
		_open_up()


## Only a player's own game with a picture builds step by step. A server and the tests have everything at once.
func _shows_building() -> bool:
	return DisplayServer.get_name() != "headless" and Session.mode != "server" and multiplayer.multiplayer_peer is ENetMultiplayerPeer and not multiplayer.is_server()


## Lets the screen show how far it is. False when the world was closed meanwhile. LOAD_TIMES=1 prints what took long.
func _breathe(done: float, next: String) -> bool:
	if _step_began > 0 and OS.has_environment("LOAD_TIMES"):
		print("at building: %d ms before %s" % [Time.get_ticks_msec() - _step_began, next])
	_note.tell(done, next)
	await get_tree().process_frame
	if not is_inside_tree():
		return false
	await get_tree().process_frame
	_step_began = Time.get_ticks_msec()
	return is_inside_tree()


func _open_up() -> void:
	Session.building = false
	Session.later.clear()
	get_tree().multiplayer_poll = true
	get_viewport().disable_3d = false
	_note.queue_free()
	_note = null


func _exit_tree() -> void:
	if _note != null:
		_open_up()
	if Fleet.world == self:
		Fleet.ships_changed.disconnect(_refresh_ships)
		Fleet.homes.changed.disconnect(_refresh_homes)
		Fleet.stop()


## Builds a landing site. The uncharted ones come and go while the game runs; see net/wilds.gd.
func add_site(id: String) -> void:
	var kind := str(Galaxy.SITES[id].kind)
	var site: Node3D = {"planet": PlanetSite, "wild": PlanetSite, "station": StationSite, "ocean": OceanSite}[kind].new()
	if Galaxy.SITES[id].get("wide", false):
		site.free()
		site = load("res://scenes/space/wide_site.gd").new()
	site.setup(id)
	site.visible = kind != "wild" # shown when somebody arrives
	sites[id] = site
	add_child(site)
	if PodPath.on:
		if kind == "wild":
			site.finished.connect(_add_beacon.bind(site))
		else:
			site.add_child(PodStation.make(id, true, site.transform.affine_inverse() * pad_pose(id, 0), str(Galaxy.SITES[id].name)))
	for pad in (LandingSites.BEACON_PADS if kind == "wild" else Galaxy.pads(id)) if not PodPath.on else (0 if kind == "wild" else 1): # scenes/places/wild.gd makes the others
		site.add_child(LandingPad.make("Pad_%d" % pad, site.pad_spot(pad) + Vector3(0, PlanetSite.PAD_HEIGHT, 0), PlanetSite.PAD_HEIGHT))
	if kind == "planet":
		_add_vehicles(site)
	elif kind == "wild":
		site.finished.connect(_add_vehicles.bind(site))


## The way up for whoever is on an uncharted world and has no pod of their own standing there.
func _add_beacon(site: Node3D) -> void:
	var spot: Vector3 = site.pad_spot(BEACON_PAD)
	spot.y = site.height(spot.x, spot.z)
	site.add_child(PodStation.make(site.site_id, false, Transform3D(Basis(Vector3.UP, PI), spot), str(Galaxy.SITES[site.site_id].name)))


func remove_site(id: String) -> void:
	if sites.has(id):
		var site: Node3D = sites[id]
		sites.erase(id)
		remove_child(site)
		if site.has_method("let_go"):
			site.let_go()
		else:
			site.queue_free()


## Something to ride at every planet, next to the landing pads.
func _add_vehicles(site: Node3D) -> void:
	var kinds := ["scout_rover", "hover_bike", "hover_jet" if site.site_id in ["rustfall", "glowmire", "nocturne", "zephyr"] or Galaxy.is_wild(site.site_id) else "hauler"]
	for i in kinds.size():
		var pad := Node3D.new()
		pad.set_script(VehiclePad)
		pad.name = "VehiclePad_%d" % i
		pad.set_meta("kind", kinds[i])
		pad.position = Vector3(-63.0, 0.05, 14.0 + i * 11.0)
		pad.rotation.y = -PI * 0.5
		pad.position.y = site.height(pad.position.x, pad.position.z) + 0.1
		site.add_child(pad)


## The yard where Engineers train, in the valley.
func _add_plot() -> void:
	var PlotSite := load("res://scenes/origins/plot_site.gd")
	PlotSite.add_to(self, "industria", get_node("Terrain3D"))
	var plot: Node3D = get_node("Plot_industria")
	_valley.append(plot)
	PlotSite.make_room(self, plot)


## Trees and rocks give way to the pads. Runs the same on the server and on clients.
func _clear_pads() -> void:
	for host in ["Trees", "NorthTrees", "Rocks", "Resources"]:
		var parent := get_node_or_null(host)
		if parent == null:
			continue
		for child in parent.get_children():
			if not child is Node3D:
				continue
			for pad in VALLEY_PADS:
				if Vector2(child.position.x - pad.x, child.position.z - pad.z).length() < 15.0:
					child.free()
					break


# --- ships -------------------------------------------------------------------------------------

func _refresh_ships() -> void:
	for slot: int in Fleet.ships:
		var data: Dictionary = Fleet.ships[slot]
		var hull_id := str(data.hull_id)
		var inside := _ships.get_node_or_null("Ship_%d" % slot)
		if inside == null or str(inside.hull_id) != hull_id:
			var cargo := {}
			if inside != null:
				cargo = inside.hold.snapshot()
				_ships.remove_child(inside)
				inside.queue_free()
			inside = ShipInterior.new()
			inside.setup(slot, hull_id, Fleet.hull_spec(data))
			inside.position = Galaxy.ship_origin(slot)
			_ships.add_child(inside)
			if not cargo.is_empty():
				inside.hold.apply_snapshot(cargo)
		inside.set_decks(Fleet.upgrade(data, "decks"))
		var hull := _ships.get_node_or_null("Hull_%d" % slot)
		if hull == null or str(hull.hull_id) != hull_id:
			if hull != null:
				_ships.remove_child(hull)
				hull.queue_free()
			hull = ShipHull.new()
			hull.setup(slot, hull_id)
			_ships.add_child(hull)
		var parked := str(data.mode) == Fleet.DOCKED and Galaxy.SITES.has(str(data.site))
		hull.set_solid(parked)
		# On its way up or down only players see it, and the outlook moves it.
		if _view == null or parked or not str(data.mode) in [Fleet.LAUNCHING, Fleet.LANDING] or not Galaxy.SITES.has(str(data.site)):
			hull.transform = ship_pose(data) if parked else Transform3D(Basis.IDENTITY, GONE)
			hull.visible = parked
		hull.set_title(str(data.name))
		hull.set_finish(int(data.get("paint", 0)))
		inside.set_finish(int(data.get("trim", 0)))
		inside.set_crew(Fleet.Crew.aboard(data))
	for child in _ships.get_children():
		if not Fleet.ships.has(int(child.slot)):
			child.queue_free()


func hull(slot: int) -> Node3D:
	return _ships.get_node_or_null("Hull_%d" % slot)


## How a ship stands on a pad: the middle of the deck, and the nose away from what there is to see.
func pad_pose(site: String, pad: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.0 if _hatch_side(site) > 0.0 else PI), pad_position(site, pad))


## How a ship stands on the ground: on its pad, or in open country on the spot the server found for it.
func ship_pose(data: Dictionary) -> Transform3D:
	if not data.has("spot"):
		return pad_pose(str(data.site), int(data.pad))
	var middle: Vector3 = Galaxy.SITES[str(data.site)].at
	return Transform3D(Basis(Vector3.UP, float(data.turn)), middle + data.spot) if middle.is_finite() else Transform3D(Basis.IDENTITY, GONE)


## Where someone who walks out of a ship on the ground ends up, facing away from it.
func ship_exit(data: Dictionary) -> Dictionary:
	if not data.has("spot"):
		return pad_exit(str(data.site), int(data.pad))
	var pose := ship_pose(data)
	return {"position": pose * Vector3(0, 0.3, 6.4), "yaw": pose.basis.get_euler().y + PI}


func interior(slot: int) -> Node3D:
	return _ships.get_node_or_null("Ship_%d" % slot)


func cargo_hold(slot: int) -> Node3D:
	var inside := interior(slot)
	return inside.hold if inside != null else null


func pad_position(site: String, pad: int) -> Vector3:
	if sites.has(site) and not Galaxy.is_wild(site):
		return sites[site].position + sites[site].pad_spot(pad) + Vector3(0, PlanetSite.PAD_HEIGHT, 0)
	if Galaxy.is_wild(site): # nobody here has built it, but it is where it is
		return (Galaxy.SITES[site].at as Vector3) + LandingSites.pad_spot(site, pad) + Vector3(0, PlanetSite.PAD_HEIGHT, 0) if (Galaxy.SITES[site].at as Vector3).is_finite() else GONE
	return VALLEY_PADS[clampi(pad, 0, VALLEY_PADS.size() - 1)]


## Where someone who walks out of a parked ship ends up, facing away from it.
func pad_exit(site: String, pad: int) -> Dictionary:
	var way := _hatch_side(site)
	return {"position": pad_position(site, pad) + Vector3(0, 0.15, 6.4 * way), "yaw": PI if way > 0.0 else 0.0}


## Ships face away from what there is to see: the outpost lies south of its pads, settlements north.
func _hatch_side(site: String) -> float:
	return -1.0 if sites.has(site) or Galaxy.is_wild(site) else 1.0


func near_pad(at: Vector3) -> bool:
	for id: String in Galaxy.SITES:
		if Galaxy.is_wild(id) and not sites.has(id):
			continue
		for pad in ([BEACON_PAD] if Galaxy.is_wild(id) else [0]) if PodPath.on else range(Galaxy.pads(id)):
			var spot := pad_position(id, pad)
			if absf(at.x - spot.x) < 10.0 and absf(at.z - spot.z) < 15.0 and absf(at.y - spot.y) < 20.0:
				return true
	return false


## Makes the ground at a place at once, on a world whose ground comes in pieces. Call it before moving anybody there.
func ready_ground(site: String, at: Vector3) -> void:
	if sites.has(site) and sites[site].has_method("ready_ground"):
		sites[site].ready_ground(at - sites[site].position)


func ground_height(site: String, x: float, z: float) -> float:
	if not sites.has(site):
		return 0.0
	var node: Node3D = sites[site]
	return node.position.y + node.height(x - node.position.x, z - node.position.z)


## A trade terminal beside the first pad of every world. Meridian has its own market hall.
func _add_terminals() -> void:
	for site: String in Galaxy.SITES:
		if str(Galaxy.SITES[site].kind) in ["station", "wild"]:
			continue
		var at := pad_position(site, 0) + Vector3(-6.4, 0, 5.6 * _hatch_side(site))
		var desk: Node3D = Console.make("Terminal_" + site, -1, "market", "Trade terminal", Vector3(1.2, 1.8, 1.0), at + Vector3(0, 0.9, 0))
		add_child(desk)
		if DisplayServer.get_name() == "headless":
			continue
		Art.place(desk, Art.ESSENTIALS + "Prop_Computer.gltf", Art.at(Vector3(0, -0.9, 0), 0.0 if _hatch_side(site) > 0.0 else 180.0))
		SignPost.add(desk, "TRADE", Vector3(-0.95, -0.9, 0), Color(1.0, 0.8, 0.4))


# --- homes -------------------------------------------------------------------------------------

## The way up to the residence tower, across the deck from the trade terminal of every world.
func residence_door(site: String) -> Vector3:
	return pad_position(site, 0) + Vector3(6.4, 0, 5.6 * _hatch_side(site))


func residence_exit(site: String) -> Dictionary:
	var way := _hatch_side(site)
	return {"position": pad_position(site, 0) + Vector3(4.4, 0.15, 5.6 * way), "yaw": PI if way > 0.0 else 0.0}


func _add_residences() -> void:
	for site: String in Galaxy.SITES:
		if Galaxy.is_wild(site):
			continue
		var lift: Node3D = Console.make("Residences_" + site, -1, "home", "Residence tower", Vector3(1.8, 2.4, 1.8), residence_door(site) + Vector3(0, 1.2, 0))
		add_child(lift)
		if DisplayServer.get_name() == "headless":
			continue
		var plate := Art.place(lift, Art.KIT + "Prop_Teleporter.gltf", Art.at(Vector3(0, -1.2, 0)))
		if plate != null:
			plate.scale = Vector3.ONE * 0.62
		SignPost.add(lift, "HOMES", Vector3(-1.2, -1.2, 0), Color(0.5, 0.9, 1.0))


func _refresh_homes() -> void:
	for index: int in Fleet.homes.homes:
		var home: Dictionary = Fleet.homes.homes[index]
		var rooms := home_rooms(index)
		if rooms == null or int(rooms.size_id) != int(home.size):
			var kept := {}
			if rooms != null:
				kept = rooms.vault.snapshot()
				_homes.remove_child(rooms)
				rooms.queue_free()
			rooms = HomeInterior.new()
			rooms.setup(index, int(home.size))
			rooms.position = Fleet.homes.origin(index)
			_homes.add_child(rooms)
			if not kept.is_empty():
				rooms.vault.apply_snapshot(kept)
		rooms.set_finish(int(home.trim))
	for child in _homes.get_children():
		if not Fleet.homes.homes.has(int(child.index)):
			child.queue_free()


func home_rooms(index: int) -> Node3D:
	return _homes.get_node_or_null("Home_%d" % index)


# --- client view -------------------------------------------------------------------------------

func open_service(action: String, state: Dictionary) -> void:
	if _view != null:
		(_view.land if action in _view.StructurePanel.PANELS else _view.services).open(action, state)


func open_star_map(slot: int) -> void:
	if _view != null:
		_view.open_map(slot)


## True while a full-screen panel of ours needs the mouse and keyboard.
func blocks_input() -> bool:
	return _view != null and _view.blocks_input()


func handle_cancel() -> bool:
	return _view != null and _view.handle_cancel()


## The valley is hidden while the player is on another world, together with its terrain.
func set_valley_visible(shown: bool) -> void:
	for node in _valley:
		if is_instance_valid(node):
			node.visible = shown
