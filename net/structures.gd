extends Node

## Structures that players put on open ground: houses, shops, workshops and company halls. A structure is a
## deed in the bag until it is placed. Its outside stands on the ground, its rooms lie high above the site, and
## the door joins them. The server decides everything here; clients get what they need to draw and to preview.

const Galaxy = preload("res://game/galaxy.gd")
const Market = preload("res://game/market.gd")
const Furnishings = preload("res://game/furnishings.gd")
const Catalog = preload("res://game/structure_catalog.gd")
const Console = preload("res://scenes/space/ship_console.gd")
const Water = preload("res://game/water.gd")
const Art = preload("res://game/art.gd")
const Courses = preload("res://scenes/world/planet_courses.gd")
const TidewaterPlaces = preload("res://scenes/world/tidewater/tidewater_places.gd")
const Exterior = preload("res://scenes/structures/structure_exterior.gd")
const Interior = preload("res://scenes/structures/structure_interior.gd")

signal changed

const LIMIT := 96
const OWNER_LIMIT := 6
const ALTITUDE := 1000.0
## Doors and controls of a structure use this plus its index as their slot.
const SLOT_BASE := 3000
## The most a floor may stand above the lowest ground under it.
const RELIEF := 5.5
const STOCK_LIMIT := 24
const PRICE_LIMIT := 100000
## Places in the home valley that stay open: x, z, radius.
## The road between the outpost and the research station, as tools/world/build_valley.gd lays it.
const VALLEY_ROAD: Array[Vector2] = [
	Vector2(-7, 6), Vector2(-9.5, -6), Vector2(-13, -18), Vector2(-16, -32), Vector2(-14, -45), Vector2(-7, -57), Vector2(-1.5, -69), Vector2(0, -80), Vector2(0, -88),
]
const VALLEY_KEEP: Array[Vector3] = [Vector3(-3, 82, 52), Vector3(0, -150, 62)]

## What somebody may do in a structure.
const NOBODY := 0
const GUEST := 1 # come in and use the machines
const HELPER := 2 # furnish the rooms and open the vault
const OWNER := 3
const HALL_AWAY := "A company hall is too big for this valley. Every other world has room for one."
const STEEP := "The ground is too steep here. Try turning the door uphill."
const LEVEL_NAMES := ["Not allowed", "May come in", "May decorate and use the vault", "Owner"]

var fleet: Node
var structures := {} # index -> Dictionary, see _blank()
var _root: Node3D
var _keep := {} # site -> Array[Vector3] of x, z, radius
var _next_good := 1


func setup(owner_fleet: Node) -> void:
	fleet = owner_fleet
	name = "Structures"
	set_process(false)


## Called while the world loads, before anything saved comes back.
func start(world: Node3D) -> void:
	structures.clear()
	_keep.clear()
	_root = Node3D.new()
	_root.name = "Structures"
	world.add_child(_root)
	_add_offices(world)
	var company := _company()
	if company != null and company.has_signal("crew_ended") and not company.crew_ended.is_connected(_on_crew_ended):
		company.crew_ended.connect(_on_crew_ended)
		company.crew_changed.connect(_on_crew_changed)
	set_process(DisplayServer.get_name() != "headless")


func stop() -> void:
	structures.clear()
	_keep.clear()
	_root = null
	set_process(false)


## A company that is gone gives its halls back. Everything in them stays, and stays with the hall's owner.
func _on_crew_ended(crew_id: String) -> void:
	if not fleet.active:
		return
	for index: int in structures:
		var data: Dictionary = structures[index]
		if str(data.crew) == crew_id:
			data.crew = ""
			var peer: int = Persist.peer_of_character(str(data.owner))
			if peer > 1:
				fleet.tell(peer, "Your company is no more, so %s is your own hall again. Everything in it is still there." % data.name)
	Persist.mark_world_dirty()
	broadcast()


func _on_crew_changed(_crew_id: String) -> void:
	if fleet._online() and multiplayer.is_server():
		broadcast()


# --- lookups -----------------------------------------------------------------------------------

static func _blank(index: int, type: String) -> Dictionary:
	return {
		"index": index, "type": type, "owner": "", "owner_name": "Nomad", "name": Catalog.spec(type).name, "site": Galaxy.HOME_SITE,
		"x": 0.0, "y": 0.0, "z": 0.0, "yaw": 0, "ground": 0.0, "paint": 0, "trim": 0, "deck": 0, "open": false,
		"people": {}, "crew": "", "note": "", "stock": [], "till": 0, "sold": 0,
	}


func spec(data: Dictionary) -> Dictionary:
	return Catalog.spec(str(data.get("type", "cabin")))


func at(data: Dictionary) -> Vector3:
	return Vector3(float(data.x), float(data.y), float(data.z))


func origin(index: int) -> Vector3:
	var middle: Vector3 = Galaxy.SITES[str((structures.get(index, {}) as Dictionary).get("site", Galaxy.HOME_SITE))].at
	return middle + Vector3((index % 8) * 48.0 - 168.0, ALTITUDE, (index / 8) * 48.0 - 264.0)


func up_here(point: Vector3) -> bool:
	return absf(point.y - ALTITUDE) < 20.0


## Index of the structure whose rooms hold this point, or -1.
func index_at(point: Vector3) -> int:
	if not up_here(point):
		return -1
	for index: int in structures:
		if Catalog.in_room(str(structures[index].type), point - origin(index), 0.9):
			return index
	return -1


func inside_point(index: int) -> Vector3:
	return origin(index) + Vector3(0, 0.1, -3.0)


## On the ground in front of the door.
func door_point(data: Dictionary) -> Vector3:
	return at(data) + Vector3(0, float(data.ground) + 0.2, Catalog.half(str(data.type)).y + 1.5).rotated(Vector3.UP, deg_to_rad(float(data.yaw)))


func owned_by(character_id: String) -> Array[int]:
	var out: Array[int] = []
	for index: int in structures:
		if str(structures[index].owner) == character_id:
			out.append(index)
	return out


func _company() -> Node:
	var journal := get_node_or_null("/root/Journal")
	var company: Variant = journal.get("company") if journal != null else null
	return company if company is Node and company.has_method("rank_in") else null


## What a character may do here. On clients the answer is known only for themselves.
func level(index: int, character_id: String) -> int:
	var data: Dictionary = structures.get(index, {})
	if data.is_empty() or character_id.is_empty():
		return NOBODY
	if str(data.owner) == character_id:
		return OWNER
	if data.has("mine"):
		return int(data.mine)
	var best := GUEST if bool(data.open) else NOBODY
	best = maxi(best, int((data.people.get(character_id, {}) as Dictionary).get("level", 0)))
	var company := _company()
	if not str(data.crew).is_empty() and company != null:
		var rank: int = company.rank_in(character_id, str(data.crew))
		best = maxi(best, HELPER if rank <= 2 else (GUEST if rank <= 3 else NOBODY))
	return best


# --- saving ------------------------------------------------------------------------------------

func snapshots() -> Array:
	var out := []
	for index: int in structures:
		out.append((structures[index] as Dictionary).duplicate(true))
	return out


func restore(saved: Variant) -> void:
	structures.clear()
	for entry in saved if saved is Array else []:
		if not entry is Dictionary or not typeof(entry.get("index")) in [TYPE_INT, TYPE_FLOAT]:
			continue
		var index := int(entry.index)
		var type := str(entry.get("type", ""))
		if index < 0 or index >= LIMIT or structures.has(index) or not Catalog.TYPES.has(type) or not Galaxy.SITES.has(str(entry.get("site", ""))):
			continue
		var data := _blank(index, type)
		for key: String in data:
			if not entry.has(key):
				continue
			match typeof(data[key]):
				TYPE_INT:
					data[key] = int(entry[key])
				TYPE_FLOAT:
					data[key] = float(entry[key])
				TYPE_BOOL:
					data[key] = bool(entry[key])
				TYPE_STRING:
					data[key] = str(entry[key])
				_:
					if typeof(entry[key]) == typeof(data[key]):
						data[key] = entry[key].duplicate(true)
		for key: String in ["paint", "trim", "deck"]:
			data[key] = clampi(int(data[key]), 0, Furnishings.FINISHES.size() - 1)
		for good: Dictionary in data.stock:
			good.id = int(good.id)
			good.price = int(good.price)
			_next_good = maxi(_next_good, int(good.id) + 1)
		structures[index] = data
	refresh()


# --- the world ---------------------------------------------------------------------------------

## Makes and removes what stands in the world, so it matches the list.
func refresh() -> void:
	if _root != null:
		for index: int in structures:
			var data: Dictionary = structures[index]
			var outside := outside_of(index)
			if outside != null and str(outside.type) != str(data.type):
				_drop(index)
				outside = null
			if outside == null:
				outside = Exterior.new()
				outside.setup(index, str(data.type), SLOT_BASE + index, float(data.ground))
				outside.position = at(data)
				outside.rotation_degrees.y = float(data.yaw)
				_root.add_child(outside)
				var rooms := Interior.new()
				rooms.setup(index, str(data.type), SLOT_BASE + index)
				rooms.position = origin(index)
				_root.add_child(rooms)
			outside.get_node("Door").prompt_text = "Enter %s" % data.name
			outside.dress(int(data.paint), str(data.name))
			inside_of(index).set_finish(int(data.trim), int(data.deck))
		for child in _root.get_children():
			if (str(child.name).begins_with("Out_") or str(child.name).begins_with("In_")) and not structures.has(int(child.index)):
				_root.remove_child(child)
				child.queue_free()
	changed.emit()


func _drop(index: int) -> void:
	for node: Node in [outside_of(index), inside_of(index)]:
		if node != null:
			_root.remove_child(node)
			node.queue_free()


func outside_of(index: int) -> Node3D:
	return _root.get_node_or_null("Out_%d" % index) if _root != null else null


func inside_of(index: int) -> Node3D:
	return _root.get_node_or_null("In_%d" % index) if _root != null else null


## Clients draw only the rooms they stand in, and only the buildings of the world they are on.
func _process(_delta: float) -> void:
	var me: Node3D = fleet.player_of(multiplayer.get_unique_id()) if _root != null else null
	if me == null:
		return
	var here := index_at(me.global_position)
	var site := Galaxy.site_at(me.global_position)
	for index: int in structures:
		var rooms := inside_of(index)
		if rooms != null:
			rooms.set_art_visible(index == here)
			rooms.visible = index == here
			outside_of(index).visible = here < 0 and str(structures[index].site) == site


## A land office beside the second landing pad of every world with ground to build on.
func _add_offices(world: Node3D) -> void:
	if not world.has_method("pad_position"):
		return
	for site: String in Galaxy.SITES:
		if str(Galaxy.SITES[site].kind) == "station":
			continue
		var side: float = world._hatch_side(site)
		var desk: Node3D = Console.make("LandOffice_" + site, -1, "land_office", "Land office", Vector3(1.2, 1.8, 1.0), office_point(world, site) + Vector3(0, 0.9, 0))
		_root.add_child(desk)
		if DisplayServer.get_name() == "headless":
			continue
		Art.place(desk, Art.ESSENTIALS + "Prop_Computer.gltf", Art.at(Vector3(0, -0.9, 0), 0.0 if side > 0.0 else 180.0))
		var sign := Label3D.new()
		sign.text = "LAND OFFICE"
		sign.position = Vector3(0, 1.25, 0)
		sign.pixel_size = 0.006
		sign.font_size = 56
		sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sign.modulate = Color(0.55, 1.0, 0.6)
		desk.add_child(sign)


func office_point(world: Node3D, site: String) -> Vector3:
	return world.pad_position(site, 1) + Vector3(-6.4, 0, 5.6 * world._hatch_side(site))


# --- where a structure may stand ---------------------------------------------------------------

## Where a structure would stand and what stops it. The preview and the server work it out the same way.
func plan(def: Dictionary, aim: Vector3, yaw_deg: float, from: Vector3) -> Dictionary:
	var type := str(def.get("structure", ""))
	var yaw := posmod(roundi(yaw_deg / 15.0) * 15, 360)
	var spot := Vector3(snappedf(aim.x, 0.5), aim.y, snappedf(aim.z, 0.5))
	var out := {"position": spot, "yaw": yaw, "problem": "", "ground": 0.0}
	if fleet == null or not fleet.active or fleet.world == null:
		out.problem = "There is no open land here."
		return out
	if Vector2(spot.x - from.x, spot.z - from.z).length() > float(def.get("range", 34.0)):
		out.problem = "That spot is out of range."
		return out
	var found := survey(type, spot, yaw)
	out.merge(found, true)
	return out


## Everything but the distance: ground, neighbours and places that stay open.
func survey(type: String, spot: Vector3, yaw: int) -> Dictionary:
	var out := {"position": spot, "ground": 0.0, "problem": ""}
	var site := Galaxy.site_at(spot)
	if site.is_empty() or up_here(spot) or absf(spot.y) > 400.0:
		out.problem = "Structures stand on open ground."
		return out
	if str(Galaxy.SITES[site].kind) == "station":
		out.problem = "Meridian security does not allow building here."
		return out
	if structures.size() >= LIMIT:
		out.problem = "All the land is taken."
		return out
	var half := Catalog.half(type)
	var reach := half.length()
	var flat := Vector2(spot.x, spot.z)
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	# The cheap checks come first, because the preview asks every frame.
	var middle: Vector3 = Galaxy.SITES[site].at
	var local := flat - Vector2(middle.x, middle.z)
	if str(Galaxy.SITES[site].kind) == "planet" and maxf(absf(local.x), absf(local.y)) + half.x > 138.0:
		out.problem = "Too close to the edge of the map."
		return out
	if site == Galaxy.HOME_SITE and type == "hall":
		out.problem = HALL_AWAY
		return out
	if site == Galaxy.HOME_SITE and spot.y > 10.0:
		out.problem = "That is too far up the mountain."
		return out
	for keep: Vector3 in keep_clear(site):
		var away := (Vector3(keep.x, 0, keep.y) - Vector3(spot.x, 0, spot.z)) * turn
		if Vector2(maxf(absf(away.x) - half.x, 0.0), maxf(absf(away.z) - half.y, 0.0)).length() < keep.z:
			out.problem = "Too close to a settlement, a road or a place that must stay open."
			return out
	if site == "tidewater" and TidewaterPlaces.near_course(local, reach + 5.0):
		out.problem = "Keep the race courses clear."
		return out
	for pad in Galaxy.pads(site):
		var deck: Vector3 = fleet.world.pad_position(site, pad)
		if absf(deck.x - spot.x) < reach + 13.0 and absf(deck.z - spot.z) < reach + 18.0:
			out.problem = "Keep the landing pads clear."
			return out
	for index: int in structures:
		var other: Dictionary = structures[index]
		if str(other.site) == site and flat.distance_to(Vector2(other.x, other.z)) < reach + Catalog.half(str(other.type)).length() * 0.9 + 1.0:
			out.problem = "Too close to %s." % other.name
			return out
	for group: String in ["interactable", "building", "quest_anchor", "encounter", "vehicle"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			if not node is Node3D or not node.is_inside_tree() or (_root != null and _root.is_ancestor_of(node)):
				continue
			var way := (node as Node3D).global_position - spot
			if absf(way.y) > 40.0 or Vector2(way.x, way.z).length() > reach + 16.0:
				continue
			var near := way * turn
			var gap: float = {"encounter": 15.0, "quest_anchor": 5.0, "building": 1.5}.get(group, 1.2)
			if absf(near.x) < half.x + gap and absf(near.z) < half.y + gap:
				out.problem = {"encounter": "Too close to an enemy camp.", "building": "Something is built there already.", "vehicle": "Move the vehicle first."}.get(group, "Something people use is in the way.")
				return out
	for player: Node in get_tree().get_nodes_in_group("player"):
		var near := ((player as Node3D).global_position - spot) * turn
		if absf(near.y) < 12.0 and absf(near.x) < half.x + 0.6 and absf(near.z) < half.y + 0.6:
			out.problem = "Somebody is standing there. Step back a little."
			return out
	var space: PhysicsDirectSpaceState3D = fleet.world.get_world_3d().direct_space_state
	var low := INF
	var high := -INF
	var front := 0.0
	for ix in 5:
		for iz in 6:
			# The last row is the ground in front of the door.
			var corner := Vector3((ix * 0.5 - 1.0) * half.x, 0, (iz * 0.5 - 1.0) * half.y if iz < 5 else half.y + 1.4)
			if iz == 5 and absf(corner.x) > 3.0:
				continue
			var point := spot + turn * corner
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(point + Vector3(0.013, 9.0, 0.017), point + Vector3(0.013, -14.0, 0.017), 1))
			if hit.is_empty():
				out.problem = STEEP
				return out
			var height: float = hit.position.y
			if iz == 5:
				front = height if ix == 2 else front
				continue
			low = minf(low, height)
			high = maxf(high, height)
			if Water.depth(get_tree(), hit.position) > -0.6:
				out.problem = "The ground is too wet here."
				return out
	if high - low > RELIEF or front < high - 1.6 or front > high + 0.5:
		out.problem = STEEP
		return out
	out.position = Vector3(spot.x, high + 0.05, spot.z)
	out.ground = front - high - 0.05
	var room := BoxShape3D.new()
	room.size = Vector3(half.x * 2.0, 6.0, half.y * 2.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = room
	query.transform = Transform3D(turn, out.position + Vector3(0, 3.4, 0))
	query.collision_mask = 1
	if not space.intersect_shape(query, 1).is_empty():
		out.problem = "Something is in the way."
	return out


## Circles at a site that hand-made places and race tracks need: x, z, radius.
func keep_clear(site: String) -> Array:
	if _keep.has(site):
		return _keep[site]
	var out: Array[Vector3] = []
	var middle: Vector3 = Galaxy.SITES[site].at
	for mark: Node in get_tree().get_nodes_in_group("keep_clear"):
		if mark is Node3D and Galaxy.site_at((mark as Node3D).global_position) == site:
			var spot: Vector3 = (mark as Node3D).global_position
			out.append(Vector3(spot.x, spot.z, float(mark.get_meta("radius", 10.0))))
	for spot: Vector3 in Courses.clear_spots(site):
		out.append(Vector3(spot.x + middle.x, spot.y + middle.z, spot.z))
	if site == Galaxy.HOME_SITE:
		out.append_array(VALLEY_KEEP)
		var road := Curve2D.new()
		for i in VALLEY_ROAD.size():
			var tangent := (VALLEY_ROAD[mini(i + 1, VALLEY_ROAD.size() - 1)] - VALLEY_ROAD[maxi(i - 1, 0)]) / 6.0
			road.add_point(VALLEY_ROAD[i], -tangent, tangent)
		for step in int(road.get_baked_length() / 4.0) + 1:
			var spot := road.sample_baked(step * 4.0)
			out.append(Vector3(spot.x, spot.y, 5.0))
	_keep[site] = out
	return out


## True where a structure stands, so nothing else is built into it.
func covers(point: Vector3, gap := 0.5) -> bool:
	if up_here(point):
		return false
	for index: int in structures:
		var data: Dictionary = structures[index]
		var near := (point - at(data)).rotated(Vector3.UP, -deg_to_rad(float(data.yaw)))
		var half := Catalog.half(str(data.type))
		if absf(near.y) < 14.0 and absf(near.x) < half.x + gap and absf(near.z) < half.y + gap + (2.0 if near.z > 0.0 else 0.0):
			return true
	return false


## The nearest place that suits a structure, searched in rings. Its door looks back at the starting point.
func find_spot(type: String, near: Vector3) -> Dictionary:
	var start := Catalog.half(type).length() + 4.0
	for ring in 34:
		var far := start + ring * 5.0
		var steps := clampi(int(far * 0.4), 12, 40)
		for i in steps:
			var way := Vector2.from_angle(TAU * i / steps + ring * 0.37) * far
			var yaw := posmod(roundi(rad_to_deg(atan2(-way.x, -way.y)) / 15.0) * 15, 360)
			# From above, because hills and hollows are not at the height of the player.
			var spot := Vector3(near.x + way.x, near.y, near.z + way.y)
			var hit: Dictionary = fleet.world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3(0, 60, 0), spot - Vector3(0, 60, 0), 1))
			if hit.is_empty():
				continue
			for turn: int in [0, 90, 270, 180]:
				var found := survey(type, hit.position, (yaw + turn) % 360)
				if str(found.problem).is_empty():
					found.yaw = (yaw + turn) % 360
					return found
				if str(found.problem) != STEEP:
					break
	return {}


# --- placing, on the server --------------------------------------------------------------------

## Why this character may not place another one, or "".
func owner_problem(character_id: String) -> String:
	return "You own %d structures already. Pack one up first." % OWNER_LIMIT if owned_by(character_id).size() >= OWNER_LIMIT else ""


func raise(character_id: String, display_name: String, type: String, found: Dictionary, paint: int) -> int:
	var index := 0
	while structures.has(index):
		index += 1
	if index >= LIMIT:
		return -1
	var data := _blank(index, type)
	var label := display_name.get_slice("#", 0).strip_edges()
	data.owner = character_id
	data.owner_name = label if not label.is_empty() else "Nomad"
	data.name = ("%s's %s" % [data.owner_name, spec(data).name]).left(40)
	var spot: Vector3 = found.position
	data.site = Galaxy.site_at(spot)
	data.x = spot.x
	data.y = spot.y
	data.z = spot.z
	data.yaw = int(found.yaw)
	data.ground = float(found.get("ground", 0.0))
	data.paint = clampi(paint, 0, Furnishings.FINISHES.size() - 1)
	structures[index] = data
	refresh()
	broadcast()
	Persist.mark_world_dirty()
	return index


## What still has to leave a structure before it can be packed up, or "".
func pack_problem(index: int) -> String:
	var data: Dictionary = structures[index]
	var pieces := pieces_in(index).size()
	if pieces > 0:
		return "Pick up the furniture first. %d pieces are left." % pieces
	if not (data.stock as Array).is_empty() or int(data.till) > 0:
		return "Empty the counter and the till first."
	var rooms := inside_of(index)
	if rooms != null:
		if not rooms.vault.inventory.items.is_empty():
			return "Empty the vault first."
		for station: Node in rooms.stations:
			if not station.queue.is_empty() or not station.input_inventory.items.is_empty() or not station.output_inventory.items.is_empty():
				return "Empty the machines first."
	for player: Node in get_tree().get_nodes_in_group("player"):
		if index_at(player.global_position) == index and str(player.character_id) != str(data.owner):
			return "Somebody is still inside."
	return ""


func pieces_in(index: int) -> Array:
	return get_tree().get_nodes_in_group("building").filter(func(piece: Node) -> bool: return index_at(piece.global_position) == index)


# --- doors and orders, on the server -----------------------------------------------------------

func use(player: Node3D, slot: int, action: String) -> void:
	var peer_id := int(player.owner_peer_id)
	if action == "land_office":
		show_panel(player, "land", -1)
		return
	var index := slot - SLOT_BASE
	if not structures.has(index):
		return
	var data: Dictionary = structures[index]
	match action:
		"structure_door":
			if level(index, str(player.character_id)) < GUEST:
				fleet.tell(peer_id, "%s is locked. Only people on its list may come in." % data.name)
				return
			enter(player, index)
		"structure_exit":
			leave(player, index)
		"structure_panel":
			if level(index, str(player.character_id)) == OWNER:
				show_panel(player, "structure", index)
			else:
				fleet.tell(peer_id, "%s belongs to %s." % [data.name, data.owner_name])
		"structure_counter":
			show_panel(player, "counter", index)
		"structure_board":
			show_panel(player, "board", index)


func enter(player: Node3D, index: int) -> void:
	# A little to one side, so visitors do not stand in each other.
	var aside := (int(player.owner_peer_id) % 3 - 1) * 0.9
	fleet.move_player(player, inside_point(index) + Vector3(aside, 0, 0), 0.0)


func leave(player: Node3D, index: int) -> void:
	var data: Dictionary = structures[index]
	fleet.move_player(player, door_point(data), deg_to_rad(float(data.yaw)) + PI)


func show_panel(player: Node3D, what: String, index: int, said := "") -> void:
	var peer_id := int(player.owner_peer_id)
	if not fleet._remote(peer_id):
		return
	var cid := str(player.character_id)
	var state := {"slot": -1, "index": index, "credits": Economy.credits_of(peer_id), "said": said, "site": Galaxy.site_at(player.global_position)}
	if index >= 0:
		var data: Dictionary = structures[index]
		state.level = level(index, cid)
		state.note = data.note
		if str(spec(data).kind) == "shop":
			state.stock = data.stock
			state.till = data.till if int(state.level) == OWNER else 0
			state.sold = data.sold
		if int(state.level) == OWNER:
			state.people = data.people
			state.crew = _crew_label(data)
			state.near = _others_around(cid, data)
	fleet._open_service.rpc_id(peer_id, what, state)


func _crew_label(data: Dictionary) -> String:
	var company := _company()
	return company.crew_name(str(data.crew)) if company != null and not str(data.crew).is_empty() else ""


## Players in the game who are not on the list yet.
func _others_around(cid: String, data: Dictionary) -> Dictionary:
	var out := {}
	for player: Node in get_tree().get_nodes_in_group("player"):
		var other := str(player.character_id)
		if not other.is_empty() and other != cid and not data.people.has(other):
			out[other] = str(player.display_name)
	return out


@rpc("any_peer", "reliable", "call_remote")
func request_order(index: int, kind: String, id: String, value: int) -> void:
	if multiplayer.is_server():
		order(multiplayer.get_remote_sender_id(), index, kind, id, value)


## Every choice made in a panel. Returns what to tell the player.
func order(peer_id: int, index: int, kind: String, id := "", value := 0) -> String:
	var player: Node3D = fleet.player_of(peer_id)
	if player == null or not fleet.active:
		return ""
	if kind == "deed":
		return _buy_deed(player, peer_id, id)
	if kind.begins_with("test_"):
		return _test(player, peer_id, kind.trim_prefix("test_"), id)
	if not structures.has(index) or index_at(player.global_position) != index:
		fleet.tell(peer_id, "You have to be inside for that.")
		return "not here"
	var data: Dictionary = structures[index]
	var mine := level(index, str(player.character_id))
	var panel := "structure"
	var said := ""
	if kind == "buy":
		panel = "counter"
		said = _buy(player, peer_id, data, int(id) if id.is_valid_int() else 0, value)
	elif mine < OWNER and not (kind == "note" and mine == HELPER):
		said = "Only %s can do that." % data.owner_name
	elif kind in ["stock", "unstock", "price", "till"]:
		panel = "counter"
		said = _keep_shop(player, peer_id, data, kind, id, value)
	elif kind == "note":
		panel = "board"
		data.note = _clean(id, 240)
		said = "The notice is up."
	elif kind == "pack":
		said = _pack(player, index)
		if not structures.has(index):
			fleet.tell(peer_id, said)
			return said
	else:
		said = _change(player, peer_id, data, kind, id, value)
	player._push_credits()
	player._mark_persist_dirty()
	Persist.mark_world_dirty()
	refresh()
	broadcast()
	show_panel(player, panel, index, said)
	return said


static func _clean(text: String, most: int) -> String:
	var out := ""
	for letter in text.strip_edges().left(most):
		out += letter if letter.unicode_at(0) >= 32 else " "
	return out


func _change(player: Node3D, peer_id: int, data: Dictionary, kind: String, id: String, value: int) -> String:
	match kind:
		"paint", "trim", "deck":
			if value < 0 or value >= Furnishings.FINISHES.size():
				return "Unknown finish."
			if value == int(data[kind]):
				return "That finish is already on."
			var price := 0 if value == 0 else int(Market.PAINT_PRICE[int(Furnishings.finish(value).tier)])
			if not fleet._pay(peer_id, price):
				return "Not enough credits."
			data[kind] = value
			return "%s: %s." % [{"paint": "Outside", "trim": "Walls", "deck": "Floor"}[kind], Furnishings.finish(value).name]
		"name":
			var wanted := _clean(id, 40)
			if wanted.length() < 2:
				return "A name needs at least 2 letters."
			data.name = wanted
			return "The sign reads %s now." % wanted
		"open":
			data.open = value == 1
			return "Anybody may come in now. Your vault stays closed to them." if data.open else "Only people on the list may come in now."
		"add":
			if data.people.size() >= int(spec(data).limit):
				return "The list is full."
			var near := _others_around(str(player.character_id), data)
			if not near.has(id):
				return "They are not in the game right now."
			data.people[id] = {"name": near[id], "level": GUEST}
			return "%s may come in now." % near[id]
		"rights":
			if not data.people.has(id) or not value in [GUEST, HELPER]:
				return "They are not on the list."
			data.people[id].level = value
			return "%s: %s." % [data.people[id].name, LEVEL_NAMES[value].to_lower()]
		"remove":
			if not data.people.has(id):
				return "They are not on the list."
			var gone := str(data.people[id].name)
			data.people.erase(id)
			return "%s is off the list." % gone
		"crew":
			return _lend_to_company(str(player.character_id), data, value == 1)
	return "Unknown order."


## A hall opens to the owner's company. Its captain and officers have to agree by being the ones who do it.
func _lend_to_company(cid: String, data: Dictionary, lend: bool) -> String:
	var company := _company()
	if str(spec(data).kind) != "hall" or company == null:
		return "Only a company hall can be opened to a company."
	if not lend:
		data.crew = ""
		return "The hall is your own again."
	var id: String = company.crew_of(cid)
	if id.is_empty():
		return "You are not in a company yet."
	if company.rank_in(cid, id) > 1:
		return "Only a captain or an officer can choose the hall."
	data.crew = id
	return "The hall belongs to %s now. Everybody in it may come in." % company.crew_name(id)


func _pack(player: Node3D, index: int) -> String:
	var data: Dictionary = structures[index]
	var problem := pack_problem(index)
	if not problem.is_empty():
		return problem
	var deed: ItemInstance = Items.catalog().make_instance(Catalog.DEED + str(data.type), 1)
	if player.inventory.find_fit(deed).x < 0:
		return "The deed needs room in your bag."
	leave(player, index)
	player.inventory.add_or_stack(deed)
	structures.erase(index)
	refresh()
	broadcast()
	player._push_inventory()
	Persist.commit_related([str(player.character_id)], true)
	return "%s is packed up. The deed is in your bag." % data.name


func _buy_deed(player: Node3D, peer_id: int, type: String) -> String:
	var site := Galaxy.site_at(player.global_position)
	if site.is_empty() or fleet.world == null or office_point(fleet.world, site).distance_to(player.global_position) > 5.0:
		fleet.tell(peer_id, "Use the land office.")
		return "not here"
	var said := ""
	if not Catalog.TYPES.has(type):
		said = "They do not sell that."
	else:
		var deed: ItemInstance = Items.catalog().make_instance(Catalog.DEED + type, 1)
		if player.inventory.find_fit(deed).x < 0:
			said = "The deed needs room in your bag."
		elif not fleet._pay(peer_id, int(Catalog.TYPES[type].price)):
			said = "Not enough credits."
		else:
			player.inventory.add_or_stack(deed)
			said = "The deed is in your bag. Find open ground, press B and pick Structures."
			player._push_inventory()
			player._push_credits()
			Persist.commit_related([str(player.character_id)], false)
	show_panel(player, "land", -1, said)
	return said


# --- the counter of a shop ---------------------------------------------------------------------

func _good(data: Dictionary, id: int) -> Dictionary:
	for good: Dictionary in data.stock:
		if int(good.id) == id:
			return good
	return {}


## id is the item in the owner's bag, or the number of something on the counter. value is a price for one.
func _keep_shop(player: Node3D, peer_id: int, data: Dictionary, kind: String, id: String, value: int) -> String:
	if str(spec(data).kind) != "shop":
		return "This is not a shop."
	if kind == "till":
		var money := int(data.till)
		if money <= 0:
			return "The till is empty."
		data.till = 0
		Economy.add_credits(peer_id, money)
		Persist.commit_related([str(player.character_id)], true)
		return "You took %d credits out of the till." % money
	if kind == "stock":
		if data.stock.size() >= STOCK_LIMIT:
			return "The counter is full."
		if value < 1 or value > PRICE_LIMIT:
			return "A price is between 1 and %d credits." % PRICE_LIMIT
		var item: ItemInstance = player.inventory.get_item(id)
		if item == null:
			return "That is not in your bag."
		player.inventory.remove(id)
		data.stock.append({"id": _next_good, "item": item.to_dict(), "price": value})
		_next_good += 1
		_bag_changed(player)
		return "%s is for sale at %d credits each." % [Items.catalog().get_def(item.def_id).display_name, value]
	var good := _good(data, int(id) if id.is_valid_int() else 0)
	if good.is_empty():
		return "That is not on the counter any more."
	if kind == "price":
		if value < 1 or value > PRICE_LIMIT:
			return "A price is between 1 and %d credits." % PRICE_LIMIT
		good.price = value
		return "The price is %d now." % value
	var back := ItemInstance.from_dict(good.item)
	var rest: ItemInstance = player.inventory.add_or_stack(back)
	if rest == null:
		data.stock.erase(good)
	else:
		good.item = rest.to_dict()
	_bag_changed(player)
	return "Back in your bag." if rest == null else "Your bag is full. The rest stays on the counter."


## value is how many to buy.
func _buy(player: Node3D, peer_id: int, data: Dictionary, id: int, value: int) -> String:
	if str(data.owner) == str(player.character_id):
		return "These are your own goods."
	var good := _good(data, id)
	if good.is_empty():
		return "Somebody else bought that."
	var many := clampi(value, 1, int(good.item.quantity))
	var price := int(good.price) * many
	if Economy.credits_of(peer_id) < price:
		return "Not enough credits."
	var part: Dictionary = good.item.duplicate(true)
	part.quantity = many
	part.uid = Items.catalog().next_uid()
	var backup: Dictionary = player.inventory.to_dict()
	if player.inventory.add_or_stack(ItemInstance.from_dict(part)) != null:
		player.inventory.from_dict(backup)
		return "There is no room in your bag."
	fleet._pay(peer_id, price)
	data.till = int(data.till) + price
	data.sold = int(data.sold) + many
	good.item.quantity = int(good.item.quantity) - many
	if int(good.item.quantity) <= 0:
		data.stock.erase(good)
	_bag_changed(player)
	var title: String = Items.catalog().get_def(str(good.item.def_id)).display_name
	var owner_peer: int = Persist.peer_of_character(str(data.owner))
	if owner_peer > 1:
		fleet.tell(owner_peer, "%s sold %d %s for %d credits." % [data.name, many, title, price])
	return "You bought %d %s for %d credits." % [many, title, price]


## The bag and the counter are saved together, so nothing is lost or doubled by a crash.
func _bag_changed(player: Node3D) -> void:
	player._push_inventory()
	Persist.commit_related([str(player.character_id)], true)


# --- building inside ---------------------------------------------------------------------------

func build_zone(aim: Vector3) -> Dictionary:
	var index := index_at(aim)
	if index < 0:
		return {"problem": "There is nothing to build on here."}
	var deck := origin(index)
	var cells: Vector2i = spec(structures[index]).inner
	var pads := []
	var half := cells.x * 2 - 2
	for x in range(-half, half + 1, 2):
		for z in range(-cells.y * 4 + 2, 0, 2):
			var spot := deck + Vector3(x, -0.125, z)
			if spot.distance_to(aim) < 9.0:
				pads.append({"entity_id": "", "def_id": "deck", "role": "foundation", "position": spot, "yaw": 0, "size": Vector3(2, 0.25, 2)})
	return {"base_y": deck.y - 0.25, "pads": pads}


func build_problem(def: Dictionary, point: Vector3) -> String:
	if not str(def.get("role", "")) in ["decor", "storage", "station"]:
		return "These rooms already have walls and floors. Place furniture and equipment instead."
	if bool(def.get("ground", false)):
		return "That belongs on the ground."
	var index := index_at(point)
	if index < 0:
		return "Build inside the rooms."
	var type := str(structures[index].type)
	var mounted: bool = def.get("mount", "floor") != "floor"
	if not Catalog.in_room(type, point - origin(index), 0.4 if mounted else 0.0):
		return "Build inside the rooms."
	var size: Vector3 = def.get("size", Vector3.ONE)
	var spot := point - origin(index)
	if spot.y + size.y * 0.5 > Catalog.HEIGHT + 0.05:
		return "That is too tall for this room."
	if not mounted and size.y > 0.2 and spot.z + size.z * 0.5 > -3.2 and absf(spot.x) < 3.6 + size.x * 0.5:
		return "Keep the entrance clear."
	if not mounted and type == "shop" and size.y > 0.2 and spot.y - size.y * 0.5 < 0.9 and absf(spot.x) < 3.1 + size.x * 0.5 and absf(spot.z + 7.9) < 1.3 + size.z * 0.5:
		return "Keep the counter clear."
	if not mounted and type == "workshop" and size.y > 0.2:
		for row: Array in Catalog.MACHINES:
			var gap: Vector3 = spot - row[2]
			if absf(gap.x) < 1.4 + size.x * 0.5 and absf(gap.z) < 1.2 + size.z * 0.5:
				return "Keep the machines clear."
	return ""


## What stands in a structure follows its list: people who may come in use machines, helpers open storage too.
func may_use(point: Vector3, character_id: String, stores: bool) -> bool:
	var index := index_at(point)
	return index < 0 or level(index, character_id) >= (HELPER if stores else GUEST)


# --- test tools, on the server -----------------------------------------------------------------

@rpc("any_peer", "reliable", "call_remote")
func request_test_menu() -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var player: Node3D = fleet.player_of(peer_id)
	if player == null or not fleet.active:
		return
	if not Session.cheat_sender_allowed(peer_id):
		fleet.tell(peer_id, "Test tools are off on this server.")
		return
	show_panel(player, "structure_test", -1)


func _test(player: Node3D, peer_id: int, what: String, id: String) -> String:
	if not Session.cheat_sender_allowed(peer_id):
		fleet.tell(peer_id, "Test tools are off on this server.")
		return "refused"
	var cid := str(player.character_id)
	var said := ""
	match what:
		"spawn":
			if not Catalog.TYPES.has(id):
				return "unknown"
			var near := player.global_position
			var site := Galaxy.site_at(near)
			if near.y > 300.0 or site.is_empty() or str(Galaxy.SITES[site].kind) == "station":
				# From a ship or a room: beside the landing pads of the same world.
				site = site if not site.is_empty() and str(Galaxy.SITES[site].kind) != "station" else Galaxy.HOME_SITE
				near = fleet.world.pad_position(site, 0)
			var found := find_spot(id, near)
			for other: String in Galaxy.SITES:
				# This world is full, so another one has to do.
				if found.is_empty() and other != site and str(Galaxy.SITES[other].kind) != "station":
					found = find_spot(id, fleet.world.pad_position(other, 0))
			if found.is_empty():
				said = "There is no free ground anywhere."
			else:
				var index := raise(cid, str(player.display_name), id, found, 0)
				if index < 0:
					said = "All the land is taken."
				else:
					fleet.move_player(player, door_point(structures[index]), deg_to_rad(float(structures[index].yaw)))
					Persist.commit_related([cid], true)
					var why := ""
					if str(structures[index].site) != site:
						why = (HALL_AWAY if id == "hall" and site == Galaxy.HOME_SITE else "There is no free ground left on %s." % Galaxy.SITES[site].name) + " "
					fleet.tell(peer_id, why + "%s is ready on %s. Walk up to the door and press E." % [structures[index].name, Galaxy.SITES[str(structures[index].site)].name])
					return "spawned"
		"deed":
			if not Catalog.TYPES.has(id):
				return "unknown"
			var leftover: ItemInstance = player.inventory.add_or_stack(Items.catalog().make_instance(Catalog.DEED + id, 1))
			player._push_inventory()
			said = "Your bag is full." if leftover != null else "The deed is in your bag. Press B and pick Structures."
		"goto":
			var index := int(id) if id.is_valid_int() else -1
			if not structures.has(index):
				return "unknown"
			fleet.move_player(player, door_point(structures[index]), deg_to_rad(float(structures[index].yaw)))
			return "moved"
		"ship":
			var home: Dictionary = fleet.ship_of(cid)
			if home.is_empty():
				said = "You have no ship here."
			else:
				fleet.board_at_airlock(player, home)
				return "moved"
		"credits":
			Economy.add_credits(peer_id, 5000)
			player._push_credits()
			said = "5000 credits added."
		"furnish":
			var index := index_at(player.global_position)
			if index < 0 or level(index, cid) < OWNER:
				said = "Stand inside a structure of your own first."
			elif not pieces_in(index).is_empty():
				said = "There is furniture here already."
			else:
				for row: Array in Catalog.SAMPLES[str(structures[index].type)]:
					Construction.furnish(cid, row[0], origin(index) + row[1], row[2], row[3])
				Persist.commit_related([cid], true)
				said = "Furnished. Press B to move things around."
	show_panel(player, "structure_test", -1, said)
	return said


# --- telling clients ---------------------------------------------------------------------------

## What everybody may know, and what this one character may do.
func _public(data: Dictionary, character_id: String) -> Dictionary:
	var out := {"mine": level(int(data.index), character_id)}
	for key: String in ["index", "type", "owner", "owner_name", "name", "site", "x", "y", "z", "yaw", "ground", "paint", "trim", "deck", "open", "crew"]:
		out[key] = data[key]
	return out


func broadcast() -> void:
	if fleet._online():
		for player: Node in get_tree().get_nodes_in_group("player"):
			sync_peer(int(player.owner_peer_id))


func sync_peer(peer_id: int) -> void:
	if not fleet._remote(peer_id):
		return
	var player: Node3D = fleet.player_of(peer_id)
	var cid := str(player.character_id) if player != null else ""
	_receive.rpc_id(peer_id, structures.values().map(func(data: Dictionary) -> Dictionary: return _public(data, cid)))


@rpc("authority", "reliable", "call_remote")
func _receive(list: Array) -> void:
	if not fleet.active:
		return
	structures.clear()
	for data: Dictionary in list:
		structures[int(data.index)] = data
	refresh()


# --- keys, on the client -----------------------------------------------------------------------

func _unhandled_key_input(event: InputEvent) -> void:
	if fleet == null or not fleet.active or multiplayer.is_server():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F10 and not fleet.blocks_input():
		request_test_menu.rpc_id(1)
