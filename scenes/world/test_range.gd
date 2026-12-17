extends Node3D

var _elapsed := 0.0
var _ever := {}
var _origin := {}
var _travel := {}
var _after_origin := {}
var _after_travel := {}
var _max_present := 0
var _reported := false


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
	$OverviewCamera.look_at(Vector3.ZERO)
	if Session.mode == "server":
		var err := Session.start_server()
		if err != OK:
			Session.write_report("FAIL listen %s" % error_string(err))
			get_tree().quit(1)
			return
		Session.write_report("LISTENING")
		return
	if not multiplayer.is_server():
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
	var summary := "seen=%d max_present=%d disconnects=%d present=%d moved_gone=%.2f moved_remaining=%.2f" % [
		_ever.size(), _max_present, gone, players.size(), moved_gone, moved_remaining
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
