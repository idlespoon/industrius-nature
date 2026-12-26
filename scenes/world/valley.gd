extends "res://scenes/world/outpost.gd"

## The outpost, the hill and the research facility joined by a road.

const FACILITY = preload("res://scenes/world/facility.gd")
## Rooms and furniture that nobody can make out from further away than this are not drawn.
const DETAIL_RANGE := 95.0
const DETAILS: Array[NodePath] = [
	^"Outpost/Interiors", ^"Facility/ResearchFacility/Lab", ^"Facility/ResearchFacility/Reception",
	^"Facility/ResearchFacility/Control", ^"Facility/ResearchFacility/Service",
]
const OUTPOST_AT := Vector3(-3, 0, 82)
const FACILITY_AT := Vector3(0, 0, -150)


func _ready() -> void:
	if multiplayer.multiplayer_peer == null or multiplayer.is_server():
		$ResearchLocker.seed_item("ration_pack", 1, 0, 0)
		$ResearchLocker.seed_item("scrap_metal", 4, 1, 0)
	super()
	if DisplayServer.get_name() != "headless":
		var timer := Timer.new()
		timer.wait_time = 0.25
		timer.timeout.connect(_hide_far_details)
		add_child(timer)
		timer.start()


func _loot() -> Array[Dictionary]:
	return LOOT + FACILITY.LOOT


func _hide_far_details() -> void:
	var camera: Camera3D = load("res://game/art.gd").eye(self)
	if camera == null:
		return
	for path in DETAILS:
		var middle := OUTPOST_AT if path == DETAILS[0] else FACILITY_AT
		(get_node(path) as Node3D).visible = camera.global_position.distance_to(middle) < DETAIL_RANGE
