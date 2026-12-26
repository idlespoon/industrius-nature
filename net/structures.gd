extends Node

## Structures that players put on open ground: houses, shops, workshops and company halls. A structure is a
## deed in the bag until it is placed. Its outside stands on the ground, its rooms lie high above the site, and
## the door joins them. The server decides everything here; clients get what they need to draw and to preview.

const Trees = preload("res://scenes/look/trees.gd")
const Galaxy = preload("res://game/galaxy.gd")
const Market = preload("res://game/market.gd")
const Furnishings = preload("res://game/furnishings.gd")
const Catalog = preload("res://game/structure_catalog.gd")
const Console = preload("res://scenes/space/ship_console.gd")
const Water = preload("res://game/water.gd")
const Art = preload("res://game/art.gd")
const Clock = preload("res://game/clock.gd")
const Tenants = preload("res://game/tenants.gd")
const Tenant = preload("res://scenes/structures/tenant.gd")
const OpenGround = preload("res://scenes/world/open_ground.gd")
const Exterior = preload("res://scenes/structures/structure_exterior.gd")
const WorksExterior = preload("res://scenes/structures/works_exterior.gd")
const ModelsAhead = preload("res://scenes/structures/models_ahead.gd")
const SignPost = preload("res://scenes/space/sign_post.gd")
const BareGround = preload("res://scenes/structures/bare_ground.gd")
const TownExterior = preload("res://scenes/structures/town_exterior.gd")
const Interior = preload("res://scenes/structures/structure_interior.gd")

signal changed

const LIMIT := 96
const OWNER_LIMIT := 6
const ALTITUDE := 1000.0
## Doors and controls of a structure use this plus its index as their slot.
const SLOT_BASE := 3000
## Seconds between two looks at who could live where.
const ROUNDS := 15.0
## How deep a hill may bury the back wall.
const BURIED := 3.5
## How high the floor may be above the ground at the door.
const STEP_UP := 1.5
## How high the floor may be when stairs lead up to it.
const STAIRS_UP := 6.0
const STOCK_LIMIT := 24
const PRICE_LIMIT := 100000
## The road between the outpost and the research station, as tools/world/build_valley.gd lays it.
const VALLEY_ROAD: Array[Vector2] = [
	Vector2(-7, 6), Vector2(-9.5, -6), Vector2(-13, -18), Vector2(-16, -32), Vector2(-14, -45), Vector2(-7, -57), Vector2(-1.5, -69), Vector2(0, -80), Vector2(0, -88),
]
## The home valley between its mountains, x and z, a little inside its bounds.
const VALLEY := Rect2(-55, -184, 110, 304)
const WALK_STEP := 2.0
## Towns and stations that were here first: x, z and radius, from the middle of their world.
const DOOR_WAIT_MS := 60000 # a slow computer needs half a minute to build a world

const SETTLEMENTS := {
	"industria": [Vector3(-3, 82, 45), Vector3(0, -150, 45)],
	"cinder": [Vector3(0, -22, 42)],
	"rustfall": [Vector3(0, -29, 40)],
	"frosthollow": [Vector3(0, -28, 40)],
	"glowmire": [Vector3(0, -32, 38)],
	"nocturne": [Vector3(0, -30, 75), Vector3(86, 26, 28), Vector3(-88, -42, 34), Vector3(0, 82, 36), Vector3(76, 82, 20)],
	"zephyr": [Vector3(0, -20, 42), Vector3(-4, -112, 16), Vector3(62, -88, 16), Vector3(-98, -38, 16), Vector3(106, -8, 14), Vector3(-78, -106, 18), Vector3(98, 70, 12), Vector3(-100, 58, 14)],
}
## Small spots that others need: metres to stay away, and what to tell the player.
const GAPS := {
	"passage": [3.5, "An entrance needs this spot. Move a little."],
	"encounter": [8.0, "Too close to an enemy camp. Move a little."],
	"quest_anchor": [2.5, "Something important is here. Move a little."],
	"quest_spot": [2.5, "Something important is here. Move a little."],
	"vehicle_pad": [4.0, "Vehicles arrive here. Move a little."],
	"vehicle": [1.0, "Move the vehicle first."],
	"building": [1.5, "Something is built there already."],
	"resource_node": [0.3, "An ore deposit or a tree to harvest is here. Move a little."],
	"interactable": [1.2, "Something people use is in the way. Move a little."],
}

## What somebody may do in a structure.
const NOBODY := 0
const GUEST := 1 # come in and use the machines
const HELPER := 2 # furnish the rooms and open the vault
const OWNER := 3
const STEEP := "The ground is too steep here. Try turning the door uphill."
const LEVEL_NAMES := ["Not allowed", "May come in", "May decorate and use the vault", "Owner"]

var fleet: Node
var structures := {} # index -> Dictionary, see _blank()
var _root: Node3D
var _walk := {} # squares of the home valley a player can walk to
var _lost: Array[Dictionary] = [] # saved structures this build has no world or type for, kept as they are
var _standing := {} # uncharted worlds with structures that are open now
var _edge := {} # site -> metres from its middle
var _round := {} # sites whose edge is a circle
var _loose := {} # site -> rocks and trees that may be cleared away
var _made_of := {} # site -> the node its rocks belong to: an uncharted world is made anew each time
var _drawn := preload("res://scenes/structures/drawn_trees.gd").new()
var _cleared := {} # what is cleared away -> its collision layer
var _art_count := 0
var _keep_at := {} # site -> where its middle was
var _keep := {} # site -> Array[Vector3] of x, z, radius
var _next_good := 1
var _ready_since := {} # index of a house -> when it was ready for somebody to move in
var _rounds: Timer
var _eyes: Timer
var works := preload("res://net/works.gd").new()
var towns := preload("res://net/towns.gd").new()


func setup(owner_fleet: Node) -> void:
	fleet = owner_fleet
	name = "Structures"
	works.land = self
	towns.land = self
	set_process(false)
	_rounds = Timer.new()
	_rounds.wait_time = ROUNDS
	_rounds.timeout.connect(func() -> void:
		if fleet.active and fleet._online() and multiplayer.is_server():
			visit(Clock.now())
			works.turn(Clock.now())
			towns.turn(Clock.now())
			_show_signs())
	add_child(_rounds)
	_eyes = Timer.new()
	_eyes.wait_time = 0.5
	_eyes.timeout.connect(_watch)
	add_child(_eyes)


## Called while the world loads, before anything saved comes back.
func start(world: Node3D) -> void:
	structures.clear()
	_keep.clear()
	_root = Node3D.new()
	_root.name = "Structures"
	world.add_child(_root)
	_ready_since.clear()
	_rounds.start()
	_eyes.start()
	_standing.clear()
	_loose.clear()
	_walk.clear()
	_edge.clear()
	_cleared.clear()
	_add_offices(world)
	var company := _company()
	if company != null and company.has_signal("crew_ended") and not company.crew_ended.is_connected(_on_crew_ended):
		company.crew_ended.connect(_on_crew_ended)
		company.crew_changed.connect(_on_crew_changed)
	set_process(DisplayServer.get_name() != "headless")


func stop() -> void:
	structures.clear()
	_keep.clear()
	_rounds.stop()
	_eyes.stop()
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
		"x": 0.0, "y": 0.0, "z": 0.0, "yaw": 0, "ground": 0.0, "steps": 0.0, "paint": 0, "trim": 0, "deck": 0, "open": false,
		"people": {}, "crew": "", "note": "", "stock": [], "till": 0, "sold": 0, "tenant": {}, "work": {}, "rich": 0.0, "ore": "", "town": {},
	}


func spec(data: Dictionary) -> Dictionary:
	return Catalog.spec(str(data.get("type", "cabin")))


func at(data: Dictionary) -> Vector3:
	var spot := Vector3(data.x, data.y, data.z)
	return Galaxy.SITES[str(data.site)].at + spot if _wild(str(data.site)) else spot


static func _wild(site: String) -> bool:
	return str((Galaxy.SITES.get(site, {}) as Dictionary).get("kind", "")) == "wild"


## True while the world of a structure is there. Uncharted worlds open and close; the rooms never do.
func standing(data: Dictionary) -> bool:
	return not _wild(str(data.site)) or _world_ready(str(data.site))


func _world_ready(site: String) -> bool:
	if fleet.world == null or not fleet.world.sites.has(site) or not (Galaxy.SITES[site].at as Vector3).is_finite():
		return false
	var wilds: Node = fleet.get("wilds")
	if wilds != null and wilds.has_method("is_ready"):
		return wilds.is_ready(site)
	return bool(fleet.world.sites[site].get("built"))


## The world a position belongs to, seen from the rooms as well. Uncharted worlds stay open for people in a house there.
func site_for(point: Vector3) -> String:
	var index := index_at(point)
	return str(structures[index].site) if index >= 0 else Galaxy.site_at(point)


func origin(index: int) -> Vector3:
	# An uncharted world lies somewhere else each time it opens, so its rooms stay above the home valley.
	var site := str((structures.get(index, {}) as Dictionary).get("site", Galaxy.HOME_SITE))
	var middle: Vector3 = Galaxy.SITES[site if not _wild(site) else Galaxy.HOME_SITE].at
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
	var height := float(data.ground)
	var ramp := Exterior.ramp(height)
	if ramp.y > 0.0 and not bare(str(data.type)): # where the ramp is there
		height = maxf(height, -ramp.x * 1.5 / ramp.y)
	return at(data) + Vector3(0, height + 0.2, Catalog.half(str(data.type)).y + 1.5).rotated(Vector3.UP, deg_to_rad(float(data.yaw)))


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
	if not towns.owed.is_empty():
		out.append({"index": works.BASE + works.LIMIT - 1, "type": "owed", "owed": towns.owed.duplicate(true)})
	return out + _lost.duplicate(true)


func restore(saved: Variant) -> void:
	structures.clear()
	_lost.clear()
	towns.owed.clear()
	for entry in saved if saved is Array else []:
		if entry is Dictionary and str(entry.get("type", "")) == "owed":
			towns.take_back(entry.get("owed"))
			continue
		if not entry is Dictionary or not typeof(entry.get("index")) in [TYPE_INT, TYPE_FLOAT]:
			continue
		var index := int(entry.index)
		var type := str(entry.get("type", ""))
		if index < 0 or index >= works.BASE + works.LIMIT or structures.has(index) or type.is_empty() or (index >= LIMIT) != bare(type) and Catalog.TYPES.has(type):
			continue
		if not Catalog.TYPES.has(type) or not Galaxy.SITES.has(str(entry.get("site", ""))):
			_lost.append(entry.duplicate(true))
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
		data.tenant = Tenants.clean(data.tenant, Market.SUPPLIES)
		for good: Dictionary in data.stock:
			good.id = int(good.id)
			good.price = int(good.price)
			_next_good = maxi(_next_good, int(good.id) + 1)
		if works.is_work(type):
			data.work = works.Works.clean(data.work, Clock.now(), func(id: String) -> bool: return Items.catalog().get_def(id) != null)
			data.rich = clampf(float(data.rich), 0.05, 1.0)
		if towns.is_town(type):
			data.town = towns.Towns.clean(data.town, Clock.now(), func(id: String) -> bool: return Items.catalog().get_def(id) != null)
		structures[index] = data
	refresh()


# --- the world ---------------------------------------------------------------------------------

## Makes and removes what stands in the world, so it matches the list.
func refresh() -> void:
	if _root != null:
		for index: int in structures:
			var data: Dictionary = structures[index]
			var outside := outside_of(index)
			if outside != null and (str(outside.type) != str(data.type) or outside.steps != float(data.steps)):
				_drop(index)
				outside = null
			if outside != null and not standing(data):
				_root.remove_child(outside)
				outside.queue_free()
				outside = null
			if outside == null and standing(data):
				outside = (TownExterior if towns.is_town(str(data.type)) else (Exterior if not works.is_work(str(data.type)) else WorksExterior)).new()
				outside.setup(index, str(data.type), SLOT_BASE + index, float(data.ground), float(data.steps))
				outside.position = at(data)
				outside.rotation_degrees.y = float(data.yaw)
				_root.add_child(outside)
			if inside_of(index) == null and not bare(str(data.type)):
				var rooms := Interior.new()
				rooms.setup(index, str(data.type), SLOT_BASE + index)
				rooms.position = origin(index)
				_root.add_child(rooms)
			if outside != null:
				outside.position = at(data)
				outside.get_node("Door").prompt_text = ("Enter %s" if not bare(str(data.type)) else "Look at %s") % data.name
				outside.dress(int(data.paint), str(data.name))
				if towns.is_town(str(data.type)):
					outside.show_town(data.town)
			if inside_of(index) != null:
				inside_of(index).set_finish(int(data.trim), int(data.deck))
				_show_tenant(index)
		for child in _root.get_children():
			if (str(child.name).begins_with("Out_") or str(child.name).begins_with("In_")) and not structures.has(int(child.index)):
				_root.remove_child(child)
				child.queue_free()
		_tidy()
	changed.emit()


func _show_tenant(index: int) -> void:
	var data: Dictionary = structures[index]
	var rooms := inside_of(index)
	var there := rooms.get_node_or_null("Tenant")
	if there != null and ((data.tenant as Dictionary).is_empty() or there.display_name != str(data.tenant.name)):
		rooms.remove_child(there)
		there.queue_free()
		there = null
	if there == null and not (data.tenant as Dictionary).is_empty():
		there = Tenant.new()
		there.setup(index, str(data.type), data.tenant)
		rooms.add_child(there)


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
	if Engine.get_process_frames() % 6 == 0 and not ModelsAhead.ready():
		ModelsAhead.step(Exterior.models, Exterior.prepare)
	var here := index_at(me.global_position)
	var site := Galaxy.site_at(me.global_position)
	# Models of rocks and plants are made when a player first comes to a world.
	var art: Node = fleet.world.sites[site].get("_art") if fleet.world != null and fleet.world.sites.has(site) else null
	if art != null and art.get_child_count() != _art_count:
		_art_count = art.get_child_count()
		_tidy()
	if _drawn.look_for(fleet.world):
		_tidy()
	for index: int in structures:
		var rooms := inside_of(index)
		if rooms != null:
			rooms.set_art_visible(index == here)
			rooms.visible = index == here
		if outside_of(index) != null:
			outside_of(index).visible = here < 0 and str(structures[index].site) == site


## A land office beside the second landing pad of every world with ground to build on.
func _add_offices(world: Node3D) -> void:
	if not world.has_method("pad_position"):
		return
	for site: String in Galaxy.SITES:
		if str(Galaxy.SITES[site].kind) in ["station", "wild"]:
			continue
		var side: float = world._hatch_side(site)
		var desk: Node3D = Console.make("LandOffice_" + site, -1, "land_office", "Land office", Vector3(1.2, 1.8, 1.0), office_point(world, site) + Vector3(0, 0.9, 0))
		_root.add_child(desk)
		if DisplayServer.get_name() == "headless":
			continue
		Art.place(desk, Art.ESSENTIALS + "Prop_Computer.gltf", Art.at(Vector3(0, -0.9, 0), 0.0 if side > 0.0 else 180.0))
		SignPost.add(desk, "LAND OFFICE", Vector3(-0.95, -0.9, 0), Color(0.4, 0.9, 0.5))


func office_point(world: Node3D, site: String) -> Vector3:
	if fleet.PodPath.on: # beside the trade terminal, because there is only one deck left
		return world.pad_position(site, 0) + Vector3(-6.4, 0, 2.6 * world._hatch_side(site))
	return world.pad_position(site, 1) + Vector3(-6.4, 0, 5.6 * world._hatch_side(site))


# --- where a structure may stand ---------------------------------------------------------------

var _seen := {} # what the preview was told last


## Where a structure would stand and what stops it. The preview and the server work it out the same way.
func plan(def: Dictionary, aim: Vector3, yaw_deg: float, from: Vector3) -> Dictionary:
	var type := str(def.get("structure", ""))
	var yaw := posmod(roundi(yaw_deg / 15.0) * 15, 360)
	var spot := Vector3(snappedf(aim.x, 0.5), aim.y, snappedf(aim.z, 0.5))
	var out := {"position": spot, "yaw": yaw, "problem": "", "ground": 0.0, "steps": 0.0}
	if fleet == null or not fleet.active or fleet.world == null:
		out.problem = "There is no open land here."
		return out
	if Vector2(spot.x - from.x, spot.z - from.z).length() > float(def.get("range", 34.0)):
		out.problem = "That spot is out of range."
		return out
	if multiplayer.is_server():
		out.merge(survey(type, spot, yaw), true)
		return out
	# The preview asks in every frame: roughly while it moves, exactly once it is held still, then four times a second.
	var key := [type, spot.x, snappedf(spot.y, 0.5), spot.z, yaw]
	var now := Time.get_ticks_msec()
	var still: bool = _seen.get("key", []) == key
	if not still or not _seen.fine or now - int(_seen.at) > 250:
		out.merge(survey(type, spot, yaw, still), true)
		if str(out.problem).is_empty():
			out.problem = towns.problem(own_character(), type, out.position) # the server asks again with the real name
		_seen = {"key": key, "at": now, "fine": still, "out": out}
	return (_seen.out as Dictionary).duplicate()


## Why a rectangle on the ground would spoil something for others, or "". Used for a building and for its stairs.
func _spoils(site: String, spot: Vector3, half: Vector2, yaw: int) -> String:
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	var flat := _flat(spot)
	for keep: Array in keep_clear(site):
		if _gap(turn, half, spot, keep[0]) < float(keep[1]):
			return str(keep[2])
	for pad in range(Galaxy.pads(site)) if not fleet.PodPath.on else [fleet.world.BEACON_PAD if _wild(site) else 0]:
		if _touch(flat, half, yaw, _flat(fleet.world.pad_position(site, pad)), Vector2(12, 17), 0.0):
			return "Keep the pod station clear." if fleet.PodPath.on else "Keep the landing pads clear."
	if fleet.PodPath.on:
		var stands: String = fleet.pods.in_the_way(spot, half.length())
		if not stands.is_empty():
			return stands
	var room := Vector2(1.25, 1.25)
	for index: int in structures:
		var other: Dictionary = structures[index]
		if str(other.site) != site:
			continue
		if _touch(flat, half + room, yaw, _flat(at(other)), Catalog.half(str(other.type)) + room, float(other.yaw)):
			return "Too close to %s." % other.name
		if float(other.steps) > 0.0:
			var stairs := _stairs(str(other.type), at(other), Basis(Vector3.UP, deg_to_rad(float(other.yaw))), float(other.steps))
			if _touch(flat, half + room, yaw, _flat(stairs[0]), stairs[1], float(other.yaw)):
				return "Too close to the stairs of %s." % other.name
	for group: String in GAPS:
		for node: Node in get_tree().get_nodes_in_group(group):
			if not node is Node3D or not node.is_inside_tree() or (group == "interactable" and node.is_in_group("resource_node")) or (_root != null and _root.is_ancestor_of(node)):
				continue
			var there := (node as Node3D).global_position
			if absf(there.y - spot.y) < 30.0 and _flat(there).distance_to(flat) < half.length() + 12.0 and _gap(turn, half, spot, there) < float(GAPS[group][0]):
				return str(GAPS[group][1])
	for player: Node in get_tree().get_nodes_in_group("player"):
		var there := (player as Node3D).global_position
		if absf(there.y - spot.y) < 20.0 and _gap(turn, half, spot, there) < 0.6:
			return "Somebody is standing there. Step back a little."
	return ""


## Middle and half size of the ground that the porch and stairs of a structure cover.
static func _stairs(type: String, spot: Vector3, turn: Basis, steps: float) -> Array:
	var long := (Exterior.PORCH + steps) * 0.5
	return [spot + turn.z * (Catalog.half(type).y + long), Vector2(Exterior.STAIRS_WIDE * 0.5, long)]


## Length of the stairs from a porch at this height down to ground somebody can walk on, or 0 when none fit.
func _find_stairs(space: PhysicsDirectSpaceState3D, skip: Array[RID], site: String, type: String, porch: Vector3, turn: Basis, yaw: int) -> float:
	var edge := Catalog.half(type).y + Exterior.PORCH
	var wide := Exterior.STAIRS_WIDE * 0.5
	var length := 0.0
	while length <= Exterior.STAIRS_LONG:
		var height := porch.y - length * Exterior.STAIRS_FALL
		var low := INF
		var high := -INF
		for x: float in [-wide, 0.0, wide]:
			var point := porch + turn * Vector3(x, 0, edge + length)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(point.x + 0.013, porch.y + 6.0, point.z + 0.017), Vector3(point.x + 0.013, porch.y - 24.0, point.z + 0.017), 1, skip))
			if hit.is_empty() or not _is_ground(hit.collider) or Water.depth(get_tree(), hit.position) > -0.1:
				return 0.0
			low = minf(low, hit.position.y)
			high = maxf(high, hit.position.y)
		if high > height + 1.0:
			return 0.0 # a bank stands in the way
		if low >= height - 0.25 and length >= 1.0:
			var foot := porch + turn * Vector3(0, 0, edge + length + 0.8)
			if not _way_in(space, skip, foot, turn, height):
				return 0.0
			if site == Galaxy.HOME_SITE and not _walkable().has(Vector2i((_flat(foot) / WALK_STEP).round())):
				return 0.0
			var ground := _stairs(type, porch, turn, length + 1.0)
			if not _inside_box(site, ground[0], ground[1], turn) or not _spoils(site, ground[0], ground[1], yaw).is_empty():
				return 0.0
			# Hand-built walls beside the flight, ground excepted.
			var room := BoxShape3D.new()
			room.size = Vector3(ground[1].x * 2.0, 2.2, 0.8)
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = room
			query.collision_mask = 1
			query.exclude = skip
			for step in int(length) + 1:
				query.transform = Transform3D(turn, porch + turn * Vector3(0, 1.5 - step * Exterior.STAIRS_FALL, edge + step))
				for hit: Dictionary in space.intersect_shape(query, 4):
					if not _is_ground(hit.collider):
						return 0.0
			return length
		length += 0.5
	return 0.0


## Everything but the distance. Open ground is free by default. What is refused: settlements, landing pads,
## water, cliffs, and small spots that would spoil the game for others, such as doors and quest objects.
func survey(type: String, spot: Vector3, yaw: int, fine := true) -> Dictionary:
	var out := {"position": spot, "ground": 0.0, "steps": 0.0, "problem": ""}
	var site := Galaxy.site_at(spot)
	if site.is_empty() or up_here(spot) or absf(spot.y) > 400.0:
		out.problem = "Structures stand on open ground."
		return out
	if _wild(site) and not _world_ready(site):
		out.problem = "This world is still taking shape. Wait a moment."
		return out
	if str(Galaxy.SITES[site].kind) == "station":
		out.problem = "Meridian security does not allow building here."
		return out
	if structures.keys().filter(func(index: int) -> bool: return (index >= LIMIT) == bare(type)).size() >= (LIMIT if not bare(type) else works.LIMIT):
		out.problem = "All the land is taken."
		return out
	var half := Catalog.half(type)
	var reach := half.length()
	var flat := Vector2(spot.x, spot.z)
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	# The cheap checks come first, because the preview asks every frame.
	if not _inside_world(site, type, spot, turn):
		out.problem = "Too close to the edge of the map."
		return out
	out.problem = _spoils(site, spot, half, yaw)
	if not str(out.problem).is_empty():
		return out
	# Rocks and plants do not count: they make room, see _tidy().
	var skip: Array[RID] = []
	for body: Node3D in _scenery(site):
		if _flat(body.global_position).distance_to(flat) < reach + 8.0:
			skip.append((body as StaticBody3D).get_rid())
	var space: PhysicsDirectSpaceState3D = fleet.world.get_world_3d().direct_space_state
	var low := INF
	var high := -INF
	var front := 0.0
	var ahead := -INF
	var sill := -INF # the highest ground along the front wall
	# A square or a machine has an open floor, so no hump may be missed. The ground has a point every metre.
	var last := ceili(maxf(half.x, half.y)) * 2 if bare(type) and fine else 4
	for ix in last + 1:
		for iz in last + 2:
			# The last row is the ground in front of the door.
			var corner := Vector3((ix * 2.0 / last - 1.0) * half.x, 0, (iz * 2.0 / last - 1.0) * half.y if iz <= last else half.y + 1.4)
			if iz > last:
				corner.x = (ix * 4.0 / last - 2.0) * 0.8
			var point := spot + turn * corner
			var query := PhysicsRayQueryParameters3D.create(point + Vector3(0.013, 24.0, 0.017), point + Vector3(0.013, -24.0, 0.017), 1, skip)
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				out.problem = STEEP
				return out
			if not _is_ground(hit.collider):
				out.problem = "Something is in the way."
				return out
			if Water.depth(get_tree(), hit.position) > -0.6:
				out.problem = "The ground is too wet here."
				return out
			var height: float = hit.position.y
			if iz > last:
				front = height if ix * 2 == last else front
				ahead = maxf(ahead, height)
				continue
			low = minf(low, height)
			high = maxf(high, height)
	# The front has windows down to the floor, so the ground may not climb up there. It has a point every metre.
	if not bare(type):
		var across := ceili(half.x) * (2 if fine else 1)
		for ix in across + 1:
			var point := spot + turn * Vector3((ix * 2.0 / across - 1.0) * half.x, 0, half.y + 0.4)
			var query := PhysicsRayQueryParameters3D.create(point + Vector3(0.013, 24.0, 0.017), point + Vector3(0.013, -24.0, 0.017), 1, skip)
			var hit := space.intersect_ray(query)
			if not hit.is_empty() and _is_ground(hit.collider):
				sill = maxf(sill, hit.position.y)
	# The floor is level with the ground at the door. A hill behind it may bury the back wall a little,
	# and the foundation reaches down wherever the ground falls away.
	var buried := -0.1 if bare(type) else BURIED
	var deck := clampf(high - buried if bare(type) else maxf(high - buried, maxf(sill, ahead) - 0.1), front, front + STAIRS_UP) + 0.05
	if high - deck > buried or deck - low > Exterior.DEPTH - 1.0 or ahead > deck + 1.0:
		out.problem = STEEP
		return out
	# Stairs lead up where the floor is high or the ground at the door too steep to stand on.
	var steady := _door_walkable(site, type, spot, turn) and _way_in(space, skip, spot + turn * Vector3(0, 0, half.y + 1.4), turn, front)
	if not steady or deck - front > 0.5:
		out.steps = _find_stairs(space, skip, site, type, Vector3(spot.x, deck, spot.z), turn, yaw)
		if float(out.steps) <= 0.0 and (not steady or deck - front > (0.55 if towns.is_town(type) else STEP_UP + 0.05)): # people walk about on a square
			out.problem = "The ground at the door is too steep, and stairs do not fit either. Turn it with R or move a little."
			return out
	out.position = Vector3(spot.x, deck, spot.z)
	out.ground = front - deck if float(out.steps) <= 0.0 else 0.0
	out.drop = deck - low
	out.buried = high - deck
	var room := BoxShape3D.new()
	room.size = Vector3(half.x * 2.0, 6.0, half.y * 2.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = room
	query.transform = Transform3D(turn, out.position + Vector3(0, 3.4, 0))
	query.collision_mask = 1
	query.exclude = skip
	for hit: Dictionary in space.intersect_shape(query, 8):
		if not _is_ground(hit.collider):
			out.problem = "Something is in the way."
	return out


## True when somebody can walk to the door from the front or from one side: no cliff, wall or deep water.
func _way_in(space: PhysicsDirectSpaceState3D, skip: Array[RID], door: Vector3, turn: Basis, height: float) -> bool:
	# Somebody who comes out has to stand here without sliding down.
	for side: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)]:
		var point := door + turn * side
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(point.x + 0.013, height + 3.0, point.z + 0.017), Vector3(point.x + 0.013, height - 3.0, point.z + 0.017), 1, skip))
		if hit.is_empty() or absf(hit.position.y - height) > 0.85 or hit.normal.y < 0.75:
			return false
	for way: Vector3 in [Vector3(0, 0, 1), Vector3(0.7, 0, 0.7), Vector3(-0.7, 0, 0.7), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
		var last := height
		var free := true
		for step in 5:
			var point := door + turn * way * (step + 1.0)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(point.x + 0.013, last + 3.0, point.z + 0.017), Vector3(point.x + 0.013, last - 3.0, point.z + 0.017), 1, skip))
			if hit.is_empty() or absf(hit.position.y - last) > 0.85 or Water.depth(get_tree(), hit.position) > 0.6:
				free = false
				break
			last = hit.position.y
		if free:
			return true
	return false


## Squares of the home valley a player can walk to from the landing pads. Its mountains have no wall behind them,
## so a door may only stand where people could get to anyway. The other worlds end at walls.
func _walkable() -> Dictionary:
	if not _walk.is_empty():
		return _walk
	var space: PhysicsDirectSpaceState3D = fleet.world.get_world_3d().direct_space_state
	var first := Vector2i((_flat(fleet.world.pad_position(Galaxy.HOME_SITE, 0)) / WALK_STEP).round())
	var heights := {first: _soil(space, Vector2(first) * WALK_STEP)}
	var open: Array[Vector2i] = [first]
	_walk[first] = true
	while not open.is_empty():
		var here: Vector2i = open.pop_back()
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := here + way
			if _walk.has(next):
				continue
			if not heights.has(next):
				heights[next] = _soil(space, Vector2(next) * WALK_STEP)
			if absf(float(heights[next]) - float(heights[here])) < WALK_STEP * 0.95:
				_walk[next] = true
				open.append(next)
	return _walk


## Height of the bare ground, below trees and roofs. Far down where there is none.
func _soil(space: PhysicsDirectSpaceState3D, at_point: Vector2) -> float:
	var skip: Array[RID] = []
	for _try in 6:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at_point.x + 0.013, 120, at_point.y + 0.017), Vector3(at_point.x + 0.013, -60, at_point.y + 0.017), 1, skip))
		if hit.is_empty():
			break
		if _is_ground(hit.collider):
			return hit.position.y
		skip.append(hit.rid)
	return -1.0e6


## Metres from the middle of a world to the last ground a building may touch, a little before its walls.
func edge_of(site: String) -> float:
	if _edge.has(site):
		return _edge[site]
	var size := 0.0
	var zone: Node = fleet.world.sites.get(site)
	for part: Node in ([zone] + zone.get_children() if zone != null else []):
		var square := float(part.get_script().get_script_constant_map().get("SIZE", 0.0)) if part.get_script() != null else 0.0
		var wide: Variant = part.get("size")
		if part.has_method("rim") and (square <= 0.0 or typeof(wide) == TYPE_FLOAT and wide > square): # a round world
			_edge[site] = float(part.call("rim")) - 40.0
			_round[site] = true
			return _edge[site]
		if part.get_script() != null:
			size = maxf(size, float(part.get_script().get_script_constant_map().get("SIZE", 0.0)))
	if size <= 0.0:
		return 0.0 # not built yet
	_edge[site] = maxf(0.0, size * 0.5 - 17.0)
	return _edge[site]


## True when the building and the ground in front of its door lie where a player can be.
func _inside_world(site: String, type: String, spot: Vector3, turn: Basis) -> bool:
	var half := Catalog.half(type) + Vector2(0, 1.5)
	return _inside_box(site, spot + turn.z * 1.5, half, turn)


func _inside_box(site: String, spot: Vector3, half: Vector2, turn: Basis) -> bool:
	var middle: Vector3 = Galaxy.SITES[site].at
	var edge := edge_of(site)
	for corner: Vector3 in [Vector3(-half.x, 0, -half.y), Vector3(half.x, 0, -half.y), Vector3(-half.x, 0, half.y), Vector3(half.x, 0, half.y)]:
		var point := spot + turn * corner
		var away := _flat(point - middle)
		if site != Galaxy.HOME_SITE and (away.length() if _round.has(site) else maxf(absf(away.x), absf(away.y))) > edge:
			return false
		if site == Galaxy.HOME_SITE and not VALLEY.has_point(_flat(point)):
			return false
	return true


## True when a player could already walk to the ground in front of a door.
func _door_walkable(site: String, type: String, spot: Vector3, turn: Basis) -> bool:
	if site != Galaxy.HOME_SITE:
		return true
	for side: float in [-1.0, 0.0, 1.0]:
		var door := spot + turn * Vector3(side * 1.5, 0, Catalog.half(type).y + 1.5)
		if not _walkable().has(Vector2i((_flat(door) / WALK_STEP).round())):
			return false
	return true


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


## Metres on the ground between a point and the footprint, 0 inside it.
static func _gap(turn: Basis, half: Vector2, spot: Vector3, point: Vector3) -> float:
	var near := (point - spot) * turn
	return Vector2(maxf(absf(near.x) - half.x, 0.0), maxf(absf(near.z) - half.y, 0.0)).length()


## True when two turned rectangles on the ground overlap.
static func _touch(a: Vector2, a_half: Vector2, a_yaw: float, b: Vector2, b_half: Vector2, b_yaw: float) -> bool:
	var ways: Array[Vector2] = []
	for yaw: float in [a_yaw, b_yaw]:
		var turn := Basis(Vector3.UP, deg_to_rad(yaw))
		ways.append_array([_flat(turn.x), _flat(turn.z)])
	for axis: Vector2 in ways:
		var reach := absf(axis.dot(ways[0])) * a_half.x + absf(axis.dot(ways[1])) * a_half.y + absf(axis.dot(ways[2])) * b_half.x + absf(axis.dot(ways[3])) * b_half.y
		if absf(axis.dot(b - a)) > reach:
			return false
	return true


func _is_ground(body: Object) -> bool:
	return body != null and (str(body.get("name")).begins_with("Ground") or str(body.get("name")).contains("Terrain") or body.get_class().begins_with("Terrain"))


## Rocks and trees that chance put on a world. Hand-made places are not among them.
func _scenery(site: String) -> Array:
	if _loose.has(site) and _made_of.get(site) == fleet.world.sites.get(site):
		return _loose[site]
	if fleet.world.sites.has(site) and fleet.world.sites[site].has_method("obstacles"):
		return [] # a wide world makes way by itself, as its rocks come and go with the ground
	var out := []
	var hosts: Array[Node] = []
	if site == Galaxy.HOME_SITE:
		for title: String in ["Trees", "NorthTrees", "Rocks"]:
			hosts.append(fleet.world.find_child(title, true, false))
	elif fleet.world.sites.has(site):
		hosts.append(fleet.world.sites[site])
	for host: Node in hosts:
		if host != null:
			for child: Node in host.get_children():
				if child is StaticBody3D and not _is_ground(child) and (site == Galaxy.HOME_SITE or child.has_meta("wide") or child.get_child_count() == 1):
					out.append(child)
	_loose[site] = out
	_made_of[site] = fleet.world.sites.get(site)
	return out


## Rocks and plants under a structure go away, and come back once it is packed up.
func _tidy() -> void:
	if fleet == null or fleet.world == null or not "sites" in fleet.world:
		return
	var covered := {}
	for index: int in structures:
		var data: Dictionary = structures[index]
		var site := str(data.site)
		if not standing(data):
			continue
		var turn := Basis(Vector3.UP, deg_to_rad(float(data.yaw)))
		var half := Catalog.half(str(data.type)) + Vector2(0.3, 0.3)
		# A little more in front, so nothing grows in the doorway.
		var spot := at(data) + turn.z * 1.5
		half.y += 1.5
		var crown := 0.0 if bare(str(data.type)) else 2.8 # branches reach further than the trunk
		var stairs := _stairs(str(data.type), at(data), turn, float(data.steps) + 2.5) if float(data.steps) > 0.0 else []
		var gone: Array[Vector2] = []
		for body: Node3D in _scenery(site):
			var wide: float = body.get_meta("wide", 0.5)
			for child: Node in body.get_children():
				if child is CollisionShape3D and child.shape is CylinderShape3D:
					wide = child.shape.radius + (0.0 if body.has_meta("wide") else crown)
			if absf(body.global_position.y - spot.y) < 30.0 and (_gap(turn, half, spot, body.global_position) < wide or not stairs.is_empty() and _gap(turn, stairs[1], stairs[0], body.global_position) < wide):
				covered[body] = true
				gone.append(_flat(body.global_position))
		var art: Node = fleet.world.sites[site].get("_art") if fleet.world.sites.has(site) else null
		if art != null:
			for model: Node in art.get_children():
				if model is Node3D and (_gap(turn, half, spot, model.global_position) < 0.5 or not stairs.is_empty() and _gap(turn, stairs[1], stairs[0], model.global_position) < 0.5 or gone.any(func(p: Vector2) -> bool: return p.distance_to(_flat(model.global_position)) < 0.2)):
					covered[model] = true
	var trunks := {}
	for node: Node3D in covered:
		if _batched(node):
			trunks[node] = true
		if not _cleared.has(node):
			_cleared[node] = node.get("collision_layer") if node is StaticBody3D else 0
			if not _batched(node): # or it would be left out when the valley plants its trees
				node.visible = false
			if node is StaticBody3D:
				node.collision_layer = 0
	for node: Variant in _cleared.keys():
		if not is_instance_valid(node):
			_cleared.erase(node)
		elif not covered.has(node):
			node.visible = true
			if node is StaticBody3D:
				node.collision_layer = int(_cleared[node])
			_cleared.erase(node)
	_drawn.clear_only(trunks)


## A trunk of the home valley whose picture is drawn apart from it.
static func _batched(node: Node) -> bool:
	return str(node.get_parent().name) in ["Trees", "NorthTrees"] and Trees.here()


## What stays open at a site: [middle, radius, why].
func keep_clear(site: String) -> Array:
	var middle: Vector3 = Galaxy.SITES[site].at
	if _keep.has(site) and _keep_at[site] == middle:
		return _keep[site]
	var out := []
	for town: Vector3 in SETTLEMENTS.get(site, []):
		out.append([middle + Vector3(town.x, 0, town.y), town.z, "Too close to a settlement. Go a little further out."])
	if Galaxy.SITES[site].get("wide", false):
		out.append_array(load("res://game/wide_worlds.gd").kept_clear(site))
	for yard: Array in load("res://game/quests/origins.gd").kept_free(site):
		out.append([middle + yard[0], yard[1], "A class trains here. Go a little further out."])
	if fleet.world != null:
		for stop: Vector3 in OpenGround.stops(fleet.world, site):
			out.append([stop, 6.0, "Vehicle deliveries stop here. Move a little."])
	if site == Galaxy.HOME_SITE:
		var road := Curve2D.new()
		for i in VALLEY_ROAD.size():
			var tangent := (VALLEY_ROAD[mini(i + 1, VALLEY_ROAD.size() - 1)] - VALLEY_ROAD[maxi(i - 1, 0)]) / 6.0
			road.add_point(VALLEY_ROAD[i], -tangent, tangent)
		for step in int(road.get_baked_length() / 3.0) + 1:
			var spot := road.sample_baked(step * 3.0)
			out.append([Vector3(spot.x, 0, spot.y), 3.0, "That would block the only road through the valley."])
	_keep[site] = out
	_keep_at[site] = middle
	return out


func _height(point: Vector3) -> float:
	var hit: Dictionary = fleet.world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point + Vector3(0, 5, 0), point - Vector3(0, 120, 0), 1))
	return hit.position.y if not hit.is_empty() else -INF


func world_root() -> Node3D:
	return fleet.world if fleet != null else null


## True where a structure stands, so nothing else is built into it.
func covers(point: Vector3, gap := 0.5) -> bool:
	if up_here(point):
		return false
	for index: int in structures:
		var data: Dictionary = structures[index]
		if not standing(data):
			continue
		var near := (point - at(data)).rotated(Vector3.UP, -deg_to_rad(float(data.yaw)))
		var half := Catalog.half(str(data.type))
		if absf(near.y) < 14.0 and absf(near.x) < half.x + gap and absf(near.z) < half.y + gap + (2.0 if near.z > 0.0 else 0.0):
			return true
		var front := near.z - half.y
		if float(data.steps) > 0.0 and absf(near.y) < 14.0 and absf(near.x) < Exterior.STAIRS_WIDE * 0.5 + gap and front > 0.0 and front < Exterior.PORCH + float(data.steps) + gap:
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
				if not str(found.problem).contains("too steep"):
					break
	return {}


# --- placing, on the server --------------------------------------------------------------------

## Why this character may not place another one, or "".
func owner_problem(character_id: String, type := "cabin", spot := Vector3.INF) -> String:
	if spot.is_finite():
		var why: String = towns.problem(character_id, type, spot)
		if not why.is_empty():
			return why
	if towns.is_town(type):
		return ""
	if works.is_work(type):
		return works.owner_problem(character_id, type)
	var mine := owned_by(character_id).filter(func(index: int) -> bool: return index < LIMIT)
	return "You own %d buildings already. Pack one up first." % OWNER_LIMIT if mine.size() >= OWNER_LIMIT else ""


func raise(character_id: String, display_name: String, type: String, found: Dictionary, paint: int) -> int:
	var index: int = works.BASE if bare(type) else 0
	while structures.has(index) or _lost.any(func(entry: Dictionary) -> bool: return int(entry.index) == index):
		index += 1
	if index >= (works.BASE + works.LIMIT if bare(type) else LIMIT):
		return -1
	var data := _blank(index, type)
	var label := display_name.get_slice("#", 0).strip_edges()
	data.owner = character_id
	data.owner_name = label if not label.is_empty() else "Nomad"
	data.name = ("%s's %s" % [data.owner_name, spec(data).name]).left(40)
	var spot: Vector3 = found.position
	data.site = Galaxy.site_at(spot)
	_put_at(data, found)
	if _wild(str(data.site)):
		_standing[str(data.site)] = true
	if _wild(str(data.site)) and fleet.get("wilds") != null and fleet.wilds.has_method("keep_version"):
		fleet.wilds.keep_version(str(data.site))
	data.paint = clampi(paint, 0, Furnishings.FINISHES.size() - 1)
	if works.is_work(type):
		works.begin(data, spot)
	if towns.is_town(type):
		towns.begin(data)
	structures[index] = data
	refresh()
	broadcast()
	Persist.mark_world_dirty()
	if towns.is_town(type):
		var founder: Node3D = fleet.player_of(Persist.peer_of_character(character_id))
		if founder != null:
			show_panel(founder, "town", index, "This is your settlement now. Give it a name.")
	return index


## Takes over where a survey says a structure stands. On uncharted worlds places are kept from the middle.
func _put_at(data: Dictionary, found: Dictionary) -> void:
	var spot: Vector3 = found.position
	if _wild(str(data.site)):
		spot -= Galaxy.SITES[str(data.site)].at
	data.x = spot.x
	data.y = spot.y
	data.z = spot.z
	data.yaw = int(found.yaw)
	data.ground = float(found.get("ground", 0.0))
	data.steps = float(found.get("steps", 0.0))


## The settlements on a world, see towns.on(): for maps and for choosing where to land.
func settlements(site: String) -> Array:
	return towns.on(site)


## Whether the player of this game has anything standing on a world, for the star map.
func owns_on(site: String) -> bool:
	var cid := own_character()
	return not cid.is_empty() and structures.values().any(func(data: Dictionary) -> bool: return str(data.site) == site and str(data.owner) == cid)


## On a client: who plays here. On a server: nobody.
func own_character() -> String:
	if multiplayer.is_server() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		return ""
	var player: Node3D = fleet.player_of(multiplayer.get_unique_id())
	return str(player.character_id) if player != null else ""


## Whether a type has no rooms: machines and settlements.
func bare(type: String) -> bool:
	return works.is_work(type) or towns.is_town(type)


## Looks twice a second whether an uncharted world with structures on it opened or closed.
func _watch() -> void:
	if fleet == null or not fleet.active or _root == null:
		return
	if multiplayer.is_server():
		towns.watch(_eyes.wait_time)
	else:
		var me: Node3D = fleet.player_of(multiplayer.get_unique_id())
		if me != null:
			towns.notice(me)
			BareGround.update(self, me.global_position)
			if DisplayServer.get_name() != "headless":
				Exterior.set_dark(_darkness())
	var now := {}
	for index: int in structures:
		if _wild(str(structures[index].site)) and standing(structures[index]):
			now[str(structures[index].site)] = true
	if now.hash() == _standing.hash():
		return
	var opened := now.keys().filter(func(site: String) -> bool: return not _standing.has(site))
	_standing = now
	for site: String in opened:
		_loose.erase(site)
		_keep.erase(site)
		_edge.erase(site)
		if multiplayer.is_server():
			_settle(site)
	refresh()


## How dark it is around this player, from 0 to 1, by the light that falls there.
func _darkness() -> float:
	var sun := fleet.world.get_node_or_null("Sun") as DirectionalLight3D
	return clampf((1.05 - sun.light_energy * sun.light_color.get_luminance()) / 0.6, 0.0, 1.0) if sun != null else 0.0


## An uncharted world is made again each time, by rules that may change in a later build. A structure whose ground
## is not where it was gets a new height, or moves to the nearest good place.
func _settle(site: String) -> void:
	var moved := false
	for index: int in structures.keys():
		var data: Dictionary = structures[index]
		if str(data.site) != site or outside_of(index) != null: # that one was just built
			continue
		var spot := at(data)
		structures.erase(index) # not in its own way
		var found := survey(str(data.type), spot, int(data.yaw))
		if str(found.problem).is_empty():
			found.yaw = data.yaw
			if absf(found.position.y - spot.y) > 0.25 or absf(float(found.steps) - float(data.steps)) > 0.6:
				_put_at(data, found)
				moved = true
		elif not str(found.problem).begins_with("Somebody"):
			found = find_spot(str(data.type), spot)
			if not found.is_empty():
				_put_at(data, found)
				moved = true
				_tell_owner(data, "The land under %s has changed. It stands %d m further on now." % [data.name, spot.distance_to(at(data))])
		structures[index] = data
	if moved:
		Persist.mark_world_dirty()
		broadcast()


## What still has to leave a structure before it can be packed up, or "".
func pack_problem(index: int) -> String:
	var data: Dictionary = structures[index]
	if works.is_work(str(data.type)):
		return works.pack_problem(data)
	if towns.is_town(str(data.type)):
		return towns.pack_problem(data)
	var pieces := pieces_in(index).size()
	if pieces > 0:
		return "Pick up the furniture first. %d pieces are left." % pieces
	if not (data.stock as Array).is_empty() or int(data.till) > 0:
		return "Empty the counter and the till first." if str(spec(data).kind) == "shop" else "Take the rent out of the box first."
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
		"works_panel":
			if level(index, str(player.character_id)) == OWNER or works.helps(str(player.character_id), data):
				works.turn(Clock.now())
				show_panel(player, "works", index)
			else:
				fleet.tell(peer_id, "%s belongs to %s." % [data.name, data.owner_name])
		"town_panel", "town_stall":
			towns.turn(Clock.now())
			show_panel(player, "town" if action == "town_panel" else "stall", index)
		"town_bank":
			if (data.town.staff as Dictionary).has("banker"):
				player.server_open_bank(peer_id)
			else:
				fleet.tell(peer_id, "Nobody works at the bank. The founder can hire a banker at the marker.")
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
	go_to_door(player, index, PI)


## Moves somebody to a front door. An uncharted world that is closed opens first; when there is no room for it,
## they wake up aboard their ship.
func go_to_door(player: Node3D, index: int, turned := 0.0) -> void:
	var data: Dictionary = structures[index]
	var peer_id := int(player.owner_peer_id)
	var wilds: Node = fleet.get("wilds")
	# Players build only the world they are at, so theirs may still be missing when the server has it.
	var there := func() -> bool:
		return standing(structures[index]) and (not _wild(str(structures[index].site)) or not wilds.has_method("has_built") or wilds.has_built(peer_id, str(structures[index].site)))
	if not there.call():
		if wilds == null or not wilds.open(str(data.site)):
			_to_ship(player, "There is no way down to %s right now. You are back aboard your ship." % Galaxy.SITES[str(data.site)].name)
			return
		fleet.tell(peer_id, "The door opens in a moment.")
		var until := Time.get_ticks_msec() + DOOR_WAIT_MS
		var next := Time.get_ticks_msec() + 8000
		while is_instance_valid(player) and structures.has(index) and not there.call():
			if Time.get_ticks_msec() > next:
				next += 8000
				fleet.tell(peer_id, "The world outside is still taking shape. The door opens as soon as it can.")
			if Time.get_ticks_msec() > until:
				_to_ship(player, "The door is stuck. You are back aboard your ship.")
				return
			await get_tree().create_timer(0.2).timeout
		if not is_instance_valid(player) or player.is_queued_for_deletion() or not structures.has(index):
			return
		_watch()
		await get_tree().physics_frame
		data = structures[index]
	if fleet.world.has_method("ready_ground"):
		fleet.world.ready_ground(str(data.site), door_point(data))
	fleet.move_player(player, door_point(data), deg_to_rad(float(data.yaw)) + turned)


func _to_ship(player: Node3D, why: String) -> void:
	var home: Dictionary = fleet.ship_of(str(player.character_id))
	if home.is_empty():
		fleet.move_player(player, fleet.world.pad_position(Galaxy.HOME_SITE, 0) + Vector3(0, 1, 0), 0.0)
	else:
		fleet.board_at_airlock(player, home)
	fleet.tell(int(player.owner_peer_id), why)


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
		if works.is_work(str(data.type)):
			state.works = works.show(player, data)
		if towns.is_town(str(data.type)):
			state.town = towns.show(player, data)
		if str(spec(data).kind) == "home":
			state.home = _home(player, data, what == "tenant" and int(state.level) == OWNER)
		if str(spec(data).kind) == "shop":
			state.stock = data.stock
			state.till = data.till if int(state.level) == OWNER else 0
			state.sold = data.sold
		if int(state.level) == OWNER:
			state.people = data.people
			state.crew = _crew_label(data)
			state.near = _others_around(cid, data)
	fleet._open_service.rpc_id(peer_id, what, state)


# --- tenants -----------------------------------------------------------------------------------

## The furniture of every home, by the index of the home: Array of piece ids.
func _furniture() -> Dictionary:
	var out := {}
	var homes := []
	for index: int in structures:
		if str(spec(structures[index]).kind) == "home":
			homes.append([index, origin(index), str(structures[index].type)])
			out[index] = []
	for piece: Node3D in get_tree().get_nodes_in_group("building"):
		var at_point := piece.global_position
		if not up_here(at_point):
			continue
		for home: Array in homes:
			var away: Vector3 = at_point - home[1]
			if absf(away.x) < 24.0 and absf(away.z) < 48.0 and Catalog.in_room(home[2], away, 0.9):
				out[home[0]].append(str(piece.def_id))
				break
	return out


## Somebody moves into every house that has been ready for a while, and out of every house that was let go.
func visit(now: float) -> void:
	var furniture := _furniture()
	var moved := false
	for index: int in furniture:
		var data: Dictionary = structures[index]
		var verdict := Tenants.judge(furniture[index])
		var fits := not str(verdict.kind).is_empty()
		if (data.tenant as Dictionary).is_empty():
			if not fits:
				_ready_since.erase(index)
			elif not _ready_since.has(index):
				_ready_since[index] = now
			elif now - float(_ready_since[index]) >= Tenants.SETTLE_SECONDS:
				_ready_since.erase(index)
				data.tenant = Tenants.move_in(str(verdict.kind), now, randi())
				_tell_owner(data, "%s, a %s, has moved into %s." % [data.tenant.name, str(Tenants.KINDS[verdict.kind].title).to_lower(), data.name])
				moved = true
		elif fits:
			data.tenant.bad = 0.0
		elif float(data.tenant.bad) <= 0.0:
			data.tenant.bad = now
			_tell_owner(data, "%s misses %s in %s and will leave soon." % [data.tenant.name, ", ".join(verdict.missing), data.name])
		elif now - float(data.tenant.bad) >= Tenants.NOTICE_SECONDS:
			# What they owe stays in the rent box.
			data.till = int(data.till) + Tenants.rent(data.tenant, now)
			_tell_owner(data, "%s has moved out of %s." % [data.tenant.name, data.name])
			data.tenant = {}
			moved = true
	if moved:
		refresh()
		broadcast()
		Persist.mark_world_dirty()


func _tell_owner(data: Dictionary, text: String) -> void:
	var peer: int = Persist.peer_of_character(str(data.owner))
	if peer > 1:
		fleet.tell(peer, text)


## What the panel says about who lives here. Meeting the tenant is what brings up a new job.
func _home(player: Node3D, data: Dictionary, meets: bool) -> Dictionary:
	var out := {"missing": PackedStringArray(), "rent": 0, "job": {}, "have": 0}
	if int(level(int(data.index), str(player.character_id))) < OWNER:
		return out
	out.rent = int(data.till)
	if (data.tenant as Dictionary).is_empty():
		out.missing = Tenants.judge(_furniture().get(int(data.index), [])).missing
		return out
	var now := Clock.now()
	out.rent = int(data.till) + Tenants.rent(data.tenant, now)
	if meets:
		data.tenant.job = Tenants.job(data.tenant, now, Market.SUPPLIES, randi())
		Persist.mark_world_dirty()
	out.job = data.tenant.job
	if not (out.job as Dictionary).is_empty():
		out.have = player.inventory.count_def(str(out.job.item))
	return out


func _keep_home(player: Node3D, peer_id: int, data: Dictionary, kind: String) -> String:
	if str(spec(data).kind) != "home":
		return "Nobody rents rooms here."
	var now := Clock.now()
	var tenant: Dictionary = data.tenant
	if kind == "rent":
		var due := Tenants.rent(tenant, now) if not tenant.is_empty() else 0
		var money := int(data.till) + due
		if money <= 0:
			return "The rent box is empty."
		if not tenant.is_empty():
			# The part of a credit that is not due yet keeps counting, but never more than the box holds.
			tenant.paid = maxf(float(tenant.paid), now - Tenants.RENT_HOURS * 3600.0) + due * 3600.0 / Tenants.RENT_PER_HOUR
		data.till = 0
		Economy.add_credits(peer_id, money)
		Persist.commit_related([str(player.character_id)], true)
		return "You took %d credits of rent." % money
	if tenant.is_empty() or (tenant.job as Dictionary).is_empty():
		return "There is nothing to do right now."
	var task: Dictionary = tenant.job
	if not player.inventory.consume_def(str(task.item), int(task.qty)):
		return "You need %d %s for that." % [int(task.qty), Items.catalog().get_def(str(task.item)).display_name]
	tenant.job = {}
	tenant.job_at = now + Tenants.JOB_SECONDS
	Economy.add_credits(peer_id, int(task.pay))
	_bag_changed(player)
	Persist.commit_related([str(player.character_id)], true)
	return "%s thanks you and pays %d credits." % [tenant.name, int(task.pay)]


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
	if structures.has(index) and works.is_work(str(structures[index].type)):
		return _order_work(player, peer_id, index, kind, id, value)
	if structures.has(index) and towns.is_town(str(structures[index].type)):
		return _order_town(player, peer_id, index, kind, id, value)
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
	elif kind in ["rent", "job"]:
		panel = "tenant" if value == 1 and not (data.tenant as Dictionary).is_empty() else "structure"
		said = _keep_home(player, peer_id, data, kind)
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


## Orders at the marker or the stall of a settlement: from anybody, and towns.order says who may do what.
func _order_town(player: Node3D, peer_id: int, index: int, kind: String, id: String, value: int) -> String:
	var data: Dictionary = structures[index]
	if not standing(data) or player.global_position.distance_to(at(data)) > towns.REACH or not player.is_alive():
		fleet.tell(peer_id, "You are too far away from the marker.")
		return "not here"
	towns.turn(Clock.now())
	var said := ""
	if kind == "pack" or kind == "paint":
		if str(data.owner) != str(player.character_id):
			said = "Only %s can do that." % data.owner_name
		else:
			said = _pack(player, index) if kind == "pack" else _change(player, peer_id, data, kind, id, value)
		if not structures.has(index):
			fleet.tell(peer_id, said)
			return said
	else:
		said = towns.order(player, peer_id, data, kind, id, value)
	player._push_credits()
	player._mark_persist_dirty()
	Persist.mark_world_dirty()
	refresh()
	broadcast()
	show_panel(player, "stall" if kind.begins_with("stall_") or kind == "earnings" else "town", index, said)
	return said


## Orders at a machine: from its owner, standing beside it.
func _order_work(player: Node3D, peer_id: int, index: int, kind: String, id: String, value: int) -> String:
	var data: Dictionary = structures[index]
	if not standing(data) or player.global_position.distance_to(at(data)) > Catalog.half(str(data.type)).length() + 6.0 or not player.is_alive():
		fleet.tell(peer_id, "You have to stand beside it.")
		return "not here"
	if level(index, str(player.character_id)) < OWNER and not (kind in works.SHARED and works.helps(str(player.character_id), data)):
		fleet.tell(peer_id, "%s belongs to %s." % [data.name, data.owner_name])
		return "not yours"
	var said := ""
	if kind == "pack":
		said = _pack(player, index)
		if not structures.has(index):
			fleet.tell(peer_id, said)
			return said
	elif kind == "paint" or kind == "name":
		said = _change(player, peer_id, data, kind, id, value)
		player._push_credits()
		refresh()
		broadcast()
	else:
		said = works.order(player, data, kind, id, value)
		if player.has_method("_push_inventory"):
			player._push_inventory()
		works.turn(Clock.now())
	_show_signs()
	# The bag and the machine are saved together, so nothing is there twice after a crash.
	Persist.commit_related([str(player.character_id)], true)
	show_panel(player, "works", index, said)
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
	if not standing(data):
		return "Its world is out of reach right now. Go there first."
	var problem := pack_problem(index)
	if not problem.is_empty():
		return problem
	if not (data.tenant as Dictionary).is_empty() and Tenants.rent(data.tenant, Clock.now()) > 0:
		return "Take the rent out of the box first."
	var deed: ItemInstance = Items.catalog().make_instance(Catalog.DEED + str(data.type), 1)
	if player.inventory.find_fit(deed).x < 0:
		return "The deed needs room in your bag."
	if not bare(str(data.type)):
		leave(player, index)
	player.inventory.add_or_stack(deed)
	if towns.is_town(str(data.type)):
		towns.send_home(data)
	structures.erase(index)
	refresh()
	broadcast()
	player._push_inventory()
	Persist.commit_related([str(player.character_id)], true)
	return "%s is packed up. The deed is in your bag." % data.name


func _buy_deed(player: Node3D, peer_id: int, type: String) -> String:
	var site := Galaxy.site_at(player.global_position)
	if site.is_empty() or str(Galaxy.SITES[site].kind) == "wild" or fleet.world == null or office_point(fleet.world, site).distance_to(player.global_position) > 5.0:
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
			said = "The deed is in your bag. Find open ground, press {build} and pick Structures."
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
			if near.y > 300.0 or site.is_empty() or str(Galaxy.SITES[site].kind) == "station" or _wild(site) and not _world_ready(site):
				# From a ship or a room: beside the landing pads of the same world.
				site = site if not site.is_empty() and str(Galaxy.SITES[site].kind) != "station" and (not _wild(site) or _world_ready(site)) else Galaxy.HOME_SITE
				near = fleet.world.pad_position(site, 0)
			if towns.is_town(id):
				for index: int in towns.all():
					if str(structures[index].owner) == cid:
						go_to_door(player, index)
						fleet.tell(peer_id, "You have a settlement already. This is it.")
						return "moved"
			var found := find_spot(id, near)
			for other: String in Galaxy.SITES:
				# This world is full, so another one has to do.
				if found.is_empty() and other != site and not str(Galaxy.SITES[other].kind) in ["station", "wild"]:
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
						why = "There is no free ground left on %s. " % Galaxy.SITES[site].name
					fleet.tell(peer_id, why + "%s is ready on %s. Walk up to the door and press {interact}." % [structures[index].name, Galaxy.SITES[str(structures[index].site)].name])
					return "spawned"
		"deed":
			if not Catalog.TYPES.has(id):
				return "unknown"
			var leftover: ItemInstance = player.inventory.add_or_stack(Items.catalog().make_instance(Catalog.DEED + id, 1))
			player._push_inventory()
			said = "Your bag is full." if leftover != null else "The deed is in your bag. Press {build} and pick Structures."
		"goto":
			var index := int(id) if id.is_valid_int() else -1
			if not structures.has(index):
				return "unknown"
			go_to_door(player, index)
			return "moved"
		"ship":
			var home: Dictionary = fleet.ship_of(cid)
			if home.is_empty():
				said = "You have no ship here."
			else:
				fleet.board_at_airlock(player, home)
				return "moved"
		"works":
			var ran := 0
			for index: int in structures:
				if str(structures[index].owner) == cid and works.is_work(str(structures[index].type)):
					ran += 1
					if str(structures[index].type) == "generator":
						structures[index].work.fuel = works.Works.FUEL_ROOM
			works.turn(Clock.now())
			for index: int in structures:
				if str(structures[index].owner) == cid and works.is_work(str(structures[index].type)):
					structures[index].work.at = float(structures[index].work.at) - 7200.0
			works.turn(Clock.now())
			_show_signs()
			said = "%d machines ran for two hours." % ran if ran > 0 else "You have no machines yet."
		"towns": # a day passes for everybody who works in a settlement of this player
			said = "You have not founded a settlement yet."
			for index: int in towns.all():
				if str(structures[index].owner) == cid:
					for role: String in structures[index].town.staff:
						structures[index].town.staff[role].until = float(structures[index].town.staff[role].until) - 86400.0
					structures[index].town.sold_at = float(structures[index].town.sold_at) - 86400.0
					towns.turn(Clock.now())
					said = "A day has passed in %s." % structures[index].name
		"tenant":
			var index := index_at(player.global_position)
			if index < 0 or not _furniture().has(index):
				said = "Stand inside a cabin, homestead or manor first."
			else:
				var missing: PackedStringArray = Tenants.judge(_furniture()[index]).missing
				_ready_since[index] = 0.0
				visit(Clock.now())
				said = "Somebody lives here now." if missing.is_empty() else "Nobody moves in yet. Missing: %s." % ", ".join(missing)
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
				said = "Furnished. Press {build} to move things around."
	show_panel(player, "structure_test", -1, said)
	return said


# --- telling clients ---------------------------------------------------------------------------

## What everybody may know, and what this one character may do.
func _public(data: Dictionary, character_id: String) -> Dictionary:
	var out := {"mine": level(int(data.index), character_id)}
	var tenant: Dictionary = data.tenant
	out.tenant = {} if tenant.is_empty() else {"kind": tenant.kind, "name": tenant.name}
	if towns.is_town(str(data.type)):
		var staff := {}
		for role: String in data.town.staff:
			staff[role] = {"name": data.town.staff[role].name, "look": data.town.staff[role].look, "down": towns.is_down(int(data.index), role)}
		# Of the members players see only how many there are, and whether they are one.
		out.town = {"rule": data.town.rule, "join": data.town.join, "staff": staff, "members": {}, "count": data.town.members.size(), "old": [character_id] if (data.town.old as Array).has(character_id) else []}
		if data.town.members.has(character_id):
			out.town.members[character_id] = data.town.members[character_id]
	for key: String in ["index", "type", "owner", "owner_name", "name", "site", "x", "y", "z", "yaw", "ground", "steps", "paint", "trim", "deck", "open", "crew"]:
		out[key] = data[key]
	return out


## Something short-lived in a settlement, for players whose game shows it.
func tell_near(data: Dictionary, what: String, words: Array) -> void:
	for player: Node in get_tree().get_nodes_in_group("player"):
		if fleet._remote(int(player.owner_peer_id)) and player.global_position.distance_to(at(data)) < 150.0:
			_in_town.rpc_id(int(player.owner_peer_id), what, words)


@rpc("authority", "reliable", "call_remote")
func _in_town(what: String, words: Array) -> void:
	var outside := outside_of(int(words[0]))
	if outside != null and what in ["guard_shot", "guard_state"] and outside.has_method(what):
		outside.call(what, words[1], words[2])


## What machines are doing changes all the time, so it goes to players apart from the rest.
func _show_signs() -> void:
	var now: Dictionary = works.signs()
	if now.hash() == works.seen.hash() or not fleet._online():
		return
	works.seen = now
	_read_signs.rpc(now)


@rpc("authority", "reliable", "call_remote")
func _read_signs(now: Dictionary) -> void:
	works.seen = now
	for index: int in now:
		if structures.has(index) and outside_of(index) != null and outside_of(index).has_method("show_sign"):
			outside_of(index).show_sign(now[index])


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
	if not works.signs().is_empty():
		_read_signs.rpc_id(peer_id, works.signs())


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
