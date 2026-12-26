extends "res://scenes/space/pod_station.gd"

## A pod that came down in open country. It stands where it landed and takes its rider back up.

var id := 0
var rider := "" ## The character it waits for.
var _site := ""


static func put_up(stand: Dictionary) -> Node3D:
	var node: Node3D = load("res://scenes/space/pod_stand.gd").new()
	node.id = int(stand.id)
	node.name = "PodStand_%d" % node.id
	node.key = "stand:%d" % node.id
	node.rider = str(stand.cid)
	node.title = str(stand.name)
	node.tubes = [0.0] as Array[float]
	node.transform = stand.at
	node._site = str(stand.site)
	return node


func _ready() -> void:
	add_to_group("pod_station")
	add_to_group("pod_stand")
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	_solid(body, Vector3(0, 1.25, 0), 0.86, 2.5)
	add_child(Console.make("Pod", -1, "pod", "Step into the pod", Vector3(1.4, 2.2, 1.4), Vector3(0, 1.2, 0.3)))
	if DisplayServer.get_name() == "headless":
		return
	add_child(load("res://scenes/space/pod_look.gd").pod())
	var plate := Label3D.new()
	plate.text = title
	plate.position = Vector3(0, 2.95, 0)
	plate.pixel_size = 0.005
	plate.font_size = 48
	plate.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	plate.modulate = Color(0.65, 0.92, 1.0)
	add_child(plate)


func bay(_index: int) -> Transform3D:
	return global_transform


func exit_of(_index: int) -> Vector3:
	return global_transform * Vector3(0, 0.2, 2.2)


func near(point: Vector3) -> bool:
	return global_position.distance_to(point) < 4.0
