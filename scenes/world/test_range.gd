extends Node3D

var _elapsed := 0.0
var _ever := {}
var _origin := {}
var _travel := {}
var _after_origin := {}
var _after_travel := {}
var _max_present := 0
var _stopped_z := 1000.0
var _reported := false


const WORLD_LAYER := 1
const LANE_WALL_AT := Vector3(2, 1.1, 0.6)
const LANE_WALL_SIZE := Vector3(12, 2.2, 0.4)
const SWITCH_AT := Vector3(-2.2, 0.0, 2.2)
const SWITCH_SCENE := preload("res://scenes/interact/test_switch.tscn")
const _CRATES: Array[Dictionary] = [
	{"at": Vector3(-6.2, 0.55, -8.2), "size": Vector3(1.1, 1.1, 1.1)},
	{"at": Vector3(-4.8, 0.45, -8.6), "size": Vector3(0.9, 0.9, 0.9)},
	{"at": Vector3(8.4, 0.6, 5.5), "size": Vector3(1.2, 1.2, 1.2)},
]

const _PROPS: Array[Dictionary] = [
	{"path": "res://art/props/tree_default.glb", "at": Vector3(12, 0, 4), "scale": 2.2},
	{"path": "res://art/props/tree_pine.glb", "at": Vector3(14, 0, -3), "scale": 2.4},
	{"path": "res://art/props/tree_oak.glb", "at": Vector3(-11, 0, 2), "scale": 2.2},
	{"path": "res://art/props/tree_default.glb", "at": Vector3(-13, 0, -8), "scale": 2.0},
	{"path": "res://art/props/tree_pine.glb", "at": Vector3(11, 0, -12), "scale": 2.6},
	{"path": "res://art/props/rock_large.glb", "at": Vector3(9, 0, 7), "scale": 1.6},
	{"path": "res://art/props/rock_small.glb", "at": Vector3(-8, 0, 8), "scale": 1.4},
	{"path": "res://art/props/survival/tent.glb", "at": Vector3(-9, 0, -9), "scale": 4.0},
	{"path": "res://art/props/survival/campfire.glb", "at": Vector3(-7, 0, -7.5), "scale": 4.0},
	{"path": "res://art/props/survival/chest.glb", "at": Vector3(-8.2, 0, -6.4), "scale": 4.0},
	{"path": "res://art/props/survival/barrel.glb", "at": Vector3(-6.2, 0, -8.4), "scale": 4.0},
	{"path": "res://art/props/survival/box.glb", "at": Vector3(-6.0, 0, -6.6), "scale": 4.0},
	{"path": "res://art/props/survival/fence.glb", "at": Vector3(-11, 0, -6), "scale": 4.0},
	{"path": "res://art/props/factory/machine.glb", "at": Vector3(13, 0, -9), "scale": 3.0},
]


func _ready() -> void:
	_dress_range()
	_build_solids()
	_build_switch()
	$OverviewCamera.look_at(Vector3.ZERO)
	if Session.mode == "server":
		var err := Session.start_server()
		if err != OK:
			Session.write_report("FAIL listen %s" % error_string(err))
			get_tree().quit(1)
			return
		Session.write_report("LISTENING")
		return
	if multiplayer.multiplayer_peer != null and not multiplayer.is_server():
		$Spawner.request_spawn.rpc_id(1)


func _process(delta: float) -> void:
	if Session.mode != "server" or Session.report_path.is_empty() or _reported:
		return
	_elapsed += delta
	var players: Dictionary = $Spawner.players
	_max_present = maxi(_max_present, players.size())
	for peer_id in players.keys():
		_ever[peer_id] = true
		var body := players[peer_id] as Node3D
		if body == null:
			continue
		if not _origin.has(peer_id):
			_origin[peer_id] = body.global_position
		_travel[peer_id] = maxf(float(_travel.get(peer_id, 0.0)), body.global_position.distance_to(_origin[peer_id]))
		_stopped_z = minf(_stopped_z, body.global_position.z)
	var gone := 0
	var moved_gone := 0.0
	for peer_id in _ever.keys():
		if players.has(peer_id):
			continue
		gone += 1
		moved_gone = maxf(moved_gone, float(_travel.get(peer_id, 0.0)))
	var moved_remaining := 0.0
	if gone > 0:
		for peer_id in players.keys():
			var body := players[peer_id] as Node3D
			if body == null:
				continue
			if not _after_origin.has(peer_id):
				_after_origin[peer_id] = body.global_position
			_after_travel[peer_id] = body.global_position.distance_to(_after_origin[peer_id])
			moved_remaining = maxf(moved_remaining, float(_after_travel[peer_id]))
	var summary := "seen=%d max_present=%d disconnects=%d present=%d moved_gone=%.2f moved_remaining=%.2f stopped_z=%.2f" % [
		_ever.size(), _max_present, gone, players.size(), moved_gone, moved_remaining, _stopped_z
	]
	var passed := (
		_ever.size() >= 2
		and _max_present >= 2
		and gone >= 1
		and players.size() == 1
		and moved_gone > 0.8
		and moved_remaining > 0.6
	)
	if passed:
		_reported = true
		Session.write_report("OK " + summary)
	elif _elapsed > 22.0:
		_reported = true
		Session.write_report("FAIL " + summary)


func _dress_range() -> void:
	var dressing := Node3D.new()
	dressing.name = "Dressing"
	add_child(dressing)
	for spec: Dictionary in _PROPS:
		var packed := load(str(spec.path)) as PackedScene
		if packed == null:
			push_error("Missing prop %s" % str(spec.path))
			continue
		var prop := packed.instantiate()
		prop.position = spec.at
		var prop_scale := float(spec.scale)
		prop.scale = Vector3.ONE * prop_scale
		dressing.add_child(prop)


func _build_solids() -> void:
	var solids := Node3D.new()
	solids.name = "Solids"
	add_child(solids)
	solids.add_child(_solid_box("LaneWall", LANE_WALL_AT, LANE_WALL_SIZE, Color(0.42, 0.3, 0.18)))
	var crate_index := 0
	for spec: Dictionary in _CRATES:
		crate_index += 1
		solids.add_child(_solid_box("Crate%d" % crate_index, spec.at, spec.size, Color(0.5, 0.34, 0.16)))


func _build_switch() -> void:
	var switch := SWITCH_SCENE.instantiate()
	switch.name = "TestSwitch"
	switch.position = SWITCH_AT
	add_child(switch)


func _solid_box(node_name: String, at: Vector3, box_size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	body.position = at
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = box_size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = box_size
	mesh.mesh = box_mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material_override = material
	body.add_child(mesh)
	return body
