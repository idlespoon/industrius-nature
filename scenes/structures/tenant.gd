extends "res://scenes/places/resident.gd"

## The person who lives in a furnished house. Walks from spot to spot between the furniture. Where they are follows
## from the shared clock and the furniture alone, so everybody sees them in the same place and nothing is sent.

const Catalog = preload("res://game/structure_catalog.gd")
const Tenants = preload("res://game/tenants.gd")
const Clock = preload("res://game/clock.gd")
const LOOKS := ["F_Worker", "F_Casual", "M_Casual_Hoodie", "F_SciFi", "M_Worker"]
const PACE := 1.1
const REST := 14.0
const ROOM_FOR_ONE := 0.55

var index := -1
var type := "cabin"
var route: Array[Vector3] = [] # in the rooms, walked to the end and back
var _known := -1 # the furniture the route was made for
var _check := 0.0
var _walking := false


func setup(structure_index: int, structure_type: String, tenant: Dictionary) -> void:
	index = structure_index
	type = structure_type
	name = "Tenant"
	npc_id = "tenant_%d" % index
	display_name = str(tenant.name)
	var kind: Dictionary = Tenants.KINDS[str(tenant.kind)]
	role = str(kind.title)
	look = "res://assets/scifi_runtime/worlds/people/" + LOOKS[int(kind.look)] + ".gltf"
	talk = {"lines": kind.lines}


func _ready() -> void:
	super()
	# People walk past a tenant, so nobody is shut in behind one.
	$Body.collision_layer = 4


func _physics_process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 1.5
		_plan()
	if route.is_empty():
		return
	var now := where(Clock.now())
	position = now.at
	if now.walking:
		rotation.y = atan2(-now.way.x, -now.way.z)
	if now.walking != _walking and DisplayServer.get_name() != "headless" and $Visual.get_child_count() > 0:
		_walking = now.walking
		load("res://scenes/places/place.gd").animate($Visual, ["Walk", "Idle"] if _walking else ["Idle_Neutral", "Idle"])


## Where on the route somebody is at a time, on the way out or back.
func where(time: float) -> Dictionary:
	if route.size() < 2:
		return {"at": route[0], "way": Vector3.FORWARD, "walking": false}
	var stops: Array[Vector3] = route.duplicate()
	for i in range(route.size() - 2, 0, -1):
		stops.append(route[i])
	var whole := 0.0
	for i in stops.size():
		whole += REST + stops[i].distance_to(stops[(i + 1) % stops.size()]) / PACE
	var left := fmod(time + index * 7.0, whole)
	for i in stops.size():
		var next := stops[(i + 1) % stops.size()]
		if left < REST:
			return {"at": stops[i], "way": next - stops[i], "walking": false}
		left -= REST
		var takes := stops[i].distance_to(next) / PACE
		if left < takes:
			return {"at": stops[i].lerp(next, left / takes), "way": next - stops[i], "walking": true}
		left -= takes
	return {"at": stops[0], "way": Vector3.FORWARD, "walking": false}


## Makes the route again when furniture came, went or moved.
func _plan() -> void:
	var boxes: Array = []
	for piece: Node3D in Fleet.structures.pieces_in(index):
		var def: Dictionary = BuildingRegistry.get_def(str(piece.def_id))
		var at: Vector3 = piece.global_position - Fleet.structures.origin(index)
		# Rugs lie flat, and lamps hang above everybody's head.
		if def.is_empty() or def.size.y < 0.15 or at.y - def.size.y * 0.5 > 2.1:
			continue
		boxes.append([Vector2(at.x, at.z).snappedf(0.05), Vector2(def.size.x, def.size.z) * 0.5, piece.global_rotation.y])
	boxes.sort()
	var now := hash(var_to_str(boxes))
	if now == _known:
		return
	_known = now
	route = make_route(type, boxes, index)


## boxes: [middle, half size, yaw] of what stands in the way.
static func make_route(room_type: String, boxes: Array, dice: int) -> Array[Vector3]:
	var inner: Vector2i = Catalog.spec(room_type).inner
	var wide := inner.x * Catalog.CELL * 0.5 - 1.2
	var deep := inner.y * Catalog.CELL - 1.2
	var spots: Array[Vector3] = []
	var z := 3.0
	while z <= deep:
		for x: float in [-wide, -wide * 0.5, 0.0, wide * 0.5, wide]:
			if _free(Vector2(x, -z), boxes):
				spots.append(Vector3(x, 0, -z))
		z += 1.5
	var out: Array[Vector3] = []
	if spots.is_empty():
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + dice
	out.append(spots.pop_at(rng.randi() % spots.size()))
	while out.size() < 6:
		var next := spots.filter(func(spot: Vector3) -> bool: return spot.distance_to(out[-1]) > 2.0 and _clear(out[-1], spot, boxes))
		if next.is_empty():
			break
		var chosen: Vector3 = next[rng.randi() % next.size()]
		spots.erase(chosen)
		out.append(chosen)
	return out


static func _clear(from: Vector3, to: Vector3, boxes: Array) -> bool:
	var steps := ceili(from.distance_to(to) / 0.25)
	for i in steps + 1:
		var point := from.lerp(to, float(i) / steps)
		if not _free(Vector2(point.x, point.z), boxes):
			return false
	return true


static func _free(point: Vector2, boxes: Array) -> bool:
	for box: Array in boxes:
		var away: Vector2 = (point - box[0]).rotated(box[2]).abs() - (box[1] as Vector2)
		if away.x < ROOM_FOR_ONE and away.y < ROOM_FOR_ONE:
			return false
	return true


## A guest hears a line. The owner also sees the rent box and the job.
func _open_for(peer_id: int) -> void:
	var player := _player_for(peer_id)
	if player != null and can_reach(player.global_position):
		Fleet.structures.show_panel(player, "tenant", index)
