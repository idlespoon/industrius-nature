extends Node3D

## Where pods leave for ships in orbit and come down from them: a row of closed launch tubes behind a terminal.
## Its origin is the middle of the floor it stands on, and people come to it from +Z. Nobody can stand in a tube,
## so nobody is ever under a pod. Works the same on the server and on clients.

const Art = preload("res://game/art.gd")
const Console = preload("res://scenes/space/ship_console.gd")


const RADIUS := 1.0
const TALL := 4.6
## The middle stays open as a way through.
const BIG: Array[float] = [-6.85, -4.75, -2.65, 2.65, 4.75, 6.85]
const SMALL: Array[float] = [-1.15, 1.15]
const SLIM: Array[float] = [-2.4, 2.4] ## With the terminal between them, for a strip of ground 3 m deep.

var key := "" ## Which station this is: a site id for the public ones.
var tubes: Array[float] = BIG
var tube_z := -4.6
var desk_z := 1.2
var title := ""
var looks: Array[Dictionary] = [] ## Client: the moving parts of each tube, see pod_look.gd.


static func make(id: String, big: bool, at: Transform3D, name_on_it: String) -> Node3D:
	var node: Node3D = load("res://scenes/space/pod_station.gd").new()
	node.name = "PodStation_" + id.replace(":", "_")
	node.key = id
	node.tubes = BIG if big else SMALL
	node.title = name_on_it
	node.transform = at
	return node


## The beacon of a settlement of players. It is a child of its marker and comes and goes with it.
static func slim(id: String, at: Vector3) -> Node3D:
	var node := make(id, false, Transform3D(Basis.IDENTITY, at), "")
	node.name = "PodBeacon"
	node.tubes = SLIM
	node.tube_z = 0.0
	node.desk_z = 0.0
	return node


func _ready() -> void:
	add_to_group("pod_station")
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for x in tubes:
		_solid(body, Vector3(x, TALL * 0.5, tube_z), RADIUS + 0.12, TALL)
		add_child(Console.make("PodTube_%d" % tubes.find(x), -1, "pod", "Step into the pod", Vector3(1.5, 2.2, 0.4), Vector3(x, 1.2, tube_z + 1.2)))
	for x in desks():
		var desk: Node3D = Console.make("PodTerminal_%d" % desks().find(x), -1, "pod", "Call a pod", Vector3(1.3, 2.0, 1.0), Vector3(x, 1.0, desk_z))
		add_child(desk)
		_solid(body, Vector3(x, 0.55, desk_z), 0.42, 1.1)
	if DisplayServer.get_name() != "headless":
		load("res://scenes/space/pod_look.gd").dress_station(self)


func desks() -> Array[float]:
	return [-2.6, 2.6] if tubes.size() > 2 else [0.0]


func _solid(body: Node, at: Vector3, radius: float, tall: float) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = CylinderShape3D.new()
	shape.shape.radius = radius
	shape.shape.height = tall
	shape.position = at
	body.add_child(shape)


## Where a pod stands in one of the tubes, its door towards the people.
func bay(index: int) -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, Vector3(tubes[posmod(index, tubes.size())], 0.12, tube_z))


## Where its rider steps out.
func exit_of(index: int) -> Vector3:
	return global_transform * Vector3(tubes[posmod(index, tubes.size())], 0.15, tube_z + 2.1)


func yaw() -> float:
	return global_transform.basis.get_euler().y + PI


func near(point: Vector3) -> bool:
	return desks().any(func(x: float) -> bool: return (global_transform * Vector3(x, 0.0, desk_z)).distance_to(point) < 5.0) or tubes.any(func(x: float) -> bool: return (global_transform * Vector3(x, 0.0, tube_z + 1.2)).distance_to(point) < 4.0)
