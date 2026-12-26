extends Node

## Homes on the planets. Every world has a residence tower: its door stands on the first landing pad, and
## the rooms are high above the site, one set for each home. An owner furnishes a home like a ship's bay.
## The server decides everything here; clients only get the list of homes.

const Galaxy = preload("res://game/galaxy.gd")
const Market = preload("res://game/market.gd")
const Furnishings = preload("res://game/furnishings.gd")

signal changed

## Rooms grow to the back and to both sides of the door, so furniture keeps its place in a bigger one.
const SIZES: Array[Dictionary] = [
	{"name": "Studio", "rows": 3, "cols": 3, "price": 150, "note": "One bright room above the clouds."},
	{"name": "Suite", "rows": 5, "cols": 3, "price": 500, "note": "Room for a workshop behind the lounge."},
	{"name": "Penthouse", "rows": 7, "cols": 5, "price": 1400, "note": "A hall with the whole horizon at the end."},
]
const LIMIT := 128
const ALTITUDE := 600.0
const HEIGHT := 5.0
const CELL := 4.0
## Consoles inside a home use this plus the home's index as their slot.
const SLOT_BASE := 1000

var fleet: Node
var homes := {} # index -> {index, owner, owner_name, site, size, trim, open}


func setup(owner_fleet: Node) -> void:
	fleet = owner_fleet


func reset() -> void:
	homes.clear()


# --- lookups -----------------------------------------------------------------------------------

func origin(index: int) -> Vector3:
	var home: Dictionary = homes.get(index, {})
	var at: Vector3 = Galaxy.SITES[str(home.get("site", Galaxy.HOME_SITE))].at
	return at + Vector3((index % 8) * 48.0 - 168.0, ALTITUDE, (index / 8) * 40.0 - 280.0)


func spec(home: Dictionary) -> Dictionary:
	return SIZES[clampi(int(home.get("size", 0)), 0, SIZES.size() - 1)]


## True when a point, measured from the middle of the door sill, is in a room of this size.
static func in_room(size: Dictionary, local: Vector3, margin := 0.0) -> bool:
	return absf(local.x) <= int(size.cols) * CELL * 0.5 - 0.4 + margin and local.z <= -0.4 + margin and local.z >= -int(size.rows) * CELL + 0.4 - margin and local.y > -1.0 and local.y < HEIGHT


## Index of the home whose rooms hold this point, or -1.
func index_at(point: Vector3) -> int:
	if absf(point.y - ALTITUDE) > 20.0:
		return -1
	for index: int in homes:
		if in_room(spec(homes[index]), point - origin(index), 0.9):
			return index
	return -1


func home_of(character_id: String, site: String) -> Dictionary:
	for index: int in homes:
		if str(homes[index].owner) == character_id and str(homes[index].site) == site:
			return homes[index]
	return {}


## Where people stand after coming in, facing the window.
func inside_point(index: int) -> Vector3:
	return origin(index) + Vector3(0, 0.1, -4.6)


# --- saving ------------------------------------------------------------------------------------

func snapshots() -> Array:
	var out := []
	for index: int in homes:
		out.append((homes[index] as Dictionary).duplicate())
	return out


func restore(saved: Variant) -> void:
	homes.clear()
	for entry in saved if saved is Array else []:
		if not entry is Dictionary or not typeof(entry.get("index")) in [TYPE_INT, TYPE_FLOAT]:
			continue
		var index := int(entry.index)
		if index < 0 or index >= LIMIT or homes.has(index) or not Galaxy.SITES.has(str(entry.get("site", ""))):
			continue
		homes[index] = {
			"index": index, "owner": str(entry.get("owner", "")), "owner_name": str(entry.get("owner_name", "Nomad")), "site": str(entry.site),
			"size": clampi(int(entry.get("size", 0)), 0, SIZES.size() - 1), "trim": clampi(int(entry.get("trim", 0)), 0, Furnishings.FINISHES.size() - 1),
			"open": bool(entry.get("open", false)),
		}
	changed.emit()


# --- doors and orders, on the server -----------------------------------------------------------

func use(player: Node3D, slot: int, action: String) -> void:
	var index := slot - SLOT_BASE
	match action:
		"home":
			show_panel(player)
		"home_exit":
			if homes.has(index):
				_leave(player, str(homes[index].site))
		"home_panel":
			if not homes.has(index):
				return
			if str(homes[index].owner) != str(player.character_id):
				fleet.tell(int(player.owner_peer_id), "This is %s's home." % homes[index].owner_name)
				return
			show_panel(player)


func _leave(player: Node3D, site: String) -> void:
	if fleet.world == null or not fleet.world.has_method("residence_exit"):
		return
	var way: Dictionary = fleet.world.residence_exit(site)
	fleet.move_player(player, way.position, float(way.yaw))


func _enter(player: Node3D, index: int) -> void:
	# A little to one side, so visitors do not stand in each other.
	var aside := (int(player.owner_peer_id) % 3 - 1) * 0.9
	fleet.move_player(player, inside_point(index) + Vector3(aside, 0, 0), 0.0)


func show_panel(player: Node3D, said := "") -> void:
	var peer_id := int(player.owner_peer_id)
	if not fleet._remote(peer_id):
		return
	var site := Galaxy.site_at(player.global_position)
	var mine := home_of(str(player.character_id), site)
	var others := []
	for index: int in homes:
		var home: Dictionary = homes[index]
		if str(home.site) == site and bool(home.open) and str(home.owner) != str(player.character_id):
			others.append({"index": index, "owner_name": home.owner_name, "size": home.size})
	fleet._open_service.rpc_id(peer_id, "home", {
		"slot": -1, "site": site, "credits": Economy.credits_of(peer_id), "said": said, "mine": mine, "others": others,
		"inside": index_at(player.global_position) >= 0,
	})


@rpc("any_peer", "reliable", "call_remote")
func request_home(kind: String, value: int) -> void:
	if multiplayer.is_server():
		order(multiplayer.get_remote_sender_id(), kind, value)


## Every choice made in the panel. Returns what to tell the player.
func order(peer_id: int, kind: String, value: int) -> String:
	var player: Node3D = fleet.player_of(peer_id)
	if player == null or not fleet.active:
		return ""
	var site := Galaxy.site_at(player.global_position)
	var cid := str(player.character_id)
	var mine := home_of(cid, site)
	var here := index_at(player.global_position)
	var at_home: bool = not mine.is_empty() and here == int(mine.index)
	if site.is_empty() or not (at_home or _at_door(player, site)):
		fleet.tell(peer_id, "Use the residence door.")
		return "not here"
	if kind == "enter" and not mine.is_empty():
		_enter(player, int(mine.index))
		return "entered"
	if kind == "visit":
		if not homes.has(value) or str(homes[value].site) != site or not (bool(homes[value].open) or str(homes[value].owner) == cid):
			show_panel(player, "Nobody opened that door.")
			return "closed"
		_enter(player, value)
		return "entered"
	var said := _change(player, peer_id, cid, site, mine, kind, value)
	player._push_credits()
	player._mark_persist_dirty()
	Persist.mark_world_dirty()
	broadcast()
	show_panel(player, said)
	return said


func _change(player: Node3D, peer_id: int, cid: String, site: String, mine: Dictionary, kind: String, value: int) -> String:
	if kind == "buy":
		if not mine.is_empty():
			return "You already have a home here."
		var index := 0
		while homes.has(index):
			index += 1
		if index >= LIMIT:
			return "Every home is taken."
		if not fleet._pay(peer_id, int(SIZES[0].price)):
			return "Not enough credits."
		var label := str(player.display_name).get_slice("#", 0).strip_edges()
		homes[index] = {"index": index, "owner": cid, "owner_name": label if not label.is_empty() else "Nomad", "site": site, "size": 0, "trim": 0, "open": false}
		changed.emit()
		for row: Array in [["bunk", Vector3(-4.75, 0, -9.75), 0, 0], ["rug", Vector3(0, 0, -6.5), 90, 1], ["lamp_ceiling_warm", Vector3(0, HEIGHT, -6.0), 0, 0], ["planter", Vector3(5.25, 0, -9.5), 270, 0]]:
			Construction.furnish(cid, row[0], origin(index) + row[1], row[2], row[3])
		return "Welcome home. Step inside and press {build} to furnish it."
	if mine.is_empty():
		return "You have no home here yet."
	match kind:
		"size":
			if value != int(mine.size) + 1 or value >= SIZES.size():
				return "That is not the next size."
			if not fleet._pay(peer_id, int(SIZES[value].price)):
				return "Not enough credits."
			mine.size = value
			return "Your home is a %s now. Everything stayed in its place." % str(SIZES[value].name).to_lower()
		"trim":
			if value < 0 or value >= Furnishings.FINISHES.size():
				return "Unknown finish."
			if value == int(mine.trim):
				return "That finish is already on."
			var price := 0 if value == 0 else int(Market.PAINT_PRICE[int(Furnishings.finish(value).tier)])
			if not fleet._pay(peer_id, price):
				return "Not enough credits."
			mine.trim = value
			return "The walls are %s now." % str(Furnishings.finish(value).name).to_lower()
		"open":
			mine.open = value == 1
			return "Anyone may visit now. Your vault stays yours." if mine.open else "Your door is locked."
	return "Unknown order."


func _at_door(player: Node3D, site: String) -> bool:
	if fleet.world == null or not fleet.world.has_method("residence_door"):
		return false
	return (fleet.world.residence_door(site) as Vector3).distance_to(player.global_position) < 5.0


# --- building ----------------------------------------------------------------------------------

func build_zone(aim: Vector3) -> Dictionary:
	var index := index_at(aim)
	if index < 0:
		return {"problem": "There is nothing to build on here."}
	var deck := origin(index)
	var size := spec(homes[index])
	var pads := []
	var half := int(size.cols) * 2 - 2
	for x in range(-half, half + 1, 2):
		for z in range(-int(size.rows) * 4 + 2, 0, 2):
			var at := deck + Vector3(x, -0.125, z)
			if at.distance_to(aim) < 9.0:
				pads.append({"entity_id": "", "def_id": "deck", "role": "foundation", "position": at, "yaw": 0, "size": Vector3(2, 0.25, 2)})
	return {"base_y": deck.y - 0.25, "pads": pads}


func build_problem(def: Dictionary, at: Vector3) -> String:
	if not str(def.get("role", "")) in ["decor", "storage", "station"]:
		return "A home already has walls and floors. Place furniture and equipment instead."
	if bool(def.get("ground", false)):
		return "That belongs on the ground."
	var index := index_at(at)
	if index < 0 or not in_room(spec(homes[index]), at - origin(index), 0.4 if def.get("mount", "floor") != "floor" else 0.0):
		return "Build inside your home."
	var size: Vector3 = def.get("size", Vector3.ONE)
	var spot := at - origin(index)
	if spot.y + size.y * 0.5 > HEIGHT + 0.05:
		return "That is too tall for this room."
	if def.get("mount", "floor") == "floor" and size.y > 0.2 and spot.z + size.z * 0.5 > -3.2 and absf(spot.x) < 3.6 + size.x * 0.5:
		return "Keep the entrance clear."
	return ""


# --- telling clients ---------------------------------------------------------------------------

func broadcast() -> void:
	changed.emit()
	if fleet._online():
		_receive_homes.rpc(homes.values())


func sync_peer(peer_id: int) -> void:
	if fleet._remote(peer_id):
		_receive_homes.rpc_id(peer_id, homes.values())


@rpc("authority", "reliable", "call_remote")
func _receive_homes(list: Array) -> void:
	if not fleet.active:
		return
	homes.clear()
	for home: Dictionary in list:
		homes[int(home.index)] = home
	changed.emit()
