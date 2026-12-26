extends Node3D

## A console that sells vehicles and calls the ones a player owns to the bay beside it.

const Look = preload("res://scenes/vehicles/vehicle_look.gd")

var prompt_text := "Vehicle terminal"
var max_range := 3.4
var key := ""
var domains := []
var bay := Vector3.ZERO
var bay_yaw := 0.0


func setup(spec: Dictionary) -> void:
	key = str(spec.key)
	name = "terminal_" + key
	domains = spec.domains
	bay = spec.bay
	bay_yaw = float(spec.yaw)
	position = spec.at
	rotation.y = float(spec.turn)


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("vehicle_terminal")
	var body := StaticBody3D.new()
	body.collision_layer = 5
	body.collision_mask = 0
	var part := CollisionShape3D.new()
	part.shape = BoxShape3D.new()
	(part.shape as BoxShape3D).size = Vector3(1.3, 1.7, 0.7)
	part.position.y = 0.85
	body.add_child(part)
	add_child(body)
	if DisplayServer.get_name() == "headless":
		return
	var glow: Color = Look.GLOW[str(domains[0])]
	_box(Vector3(0.9, 1.0, 0.45), Vector3(0, 0.5, 0), Color(0.16, 0.19, 0.24), 0.0)
	_box(Vector3(1.3, 0.12, 0.7), Vector3(0, 0.06, 0), Color(0.24, 0.28, 0.34), 0.0)
	var screen := _box(Vector3(1.2, 0.72, 0.06), Vector3(0, 1.35, 0.0), glow, 1.3)
	screen.rotation.x = -0.35
	var frame := _box(Vector3(1.32, 0.84, 0.05), Vector3(0, 1.34, -0.04), Color(0.12, 0.14, 0.18), 0.0)
	frame.rotation.x = -0.35
	var label := Label3D.new()
	label.text = "VEHICLES"
	label.font_size = 40
	label.pixel_size = 0.008
	label.outline_size = 10
	label.modulate = glow
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 2.2
	label.visibility_range_end = 60.0
	add_child(label)
	if domains.has("water"):
		return
	# Corner marks around the bay.
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			for long_way in [true, false]:
				var mark := _box(Vector3(1.6, 0.05, 0.16) if long_way else Vector3(0.16, 0.05, 1.6), Vector3.ZERO, glow, 1.6)
				var corner := Vector3(x * (4.2 if long_way else 4.9), 0, z * (5.4 if long_way else 4.7))
				mark.top_level = true
				mark.global_transform = Transform3D(Basis(Vector3.UP, bay_yaw), to_global(Vector3.ZERO) * Vector3(0, 1, 0) + Vector3(bay.x - position.x + global_position.x, 0.04, bay.z - position.z + global_position.z) + Basis(Vector3.UP, bay_yaw) * corner)


func can_reach(from_position: Vector3) -> bool:
	return global_position.distance_to(from_position) <= max_range


func focus_point() -> Vector3:
	return global_position + Vector3(0, 1.1, 0)


@rpc("any_peer", "reliable", "call_remote")
func request_interact() -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var player := Vehicles.player_of(peer_id)
	if player and can_reach(player.global_position):
		Vehicles.open_terminal(key, peer_id)


func _box(size: Vector3, at: Vector3, color: Color, glow: float) -> MeshInstance3D:
	var drawn := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.metallic = 0.4
	paint.roughness = 0.5
	if glow > 0.0:
		paint.emission_enabled = true
		paint.emission = color
		paint.emission_energy_multiplier = glow
	mesh.material = paint
	drawn.mesh = mesh
	drawn.position = at
	add_child(drawn)
	return drawn
