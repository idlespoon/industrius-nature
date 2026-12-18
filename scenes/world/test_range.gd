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
var _inv_phase := "wait_players"
var _inv_detail := ""
var _inv_crate_planks := 0
var _inv_peer_a := 0
var _inv_wait_until := 0.0


const WORLD_LAYER := 1
const LANE_WALL_AT := Vector3(2, 1.1, 0.6)
const LANE_WALL_SIZE := Vector3(12, 2.2, 0.4)
const SWITCH_AT := Vector3(-2.2, 0.0, 2.2)
const SWITCH_SCENE := preload("res://scenes/interact/test_switch.tscn")
const STORAGE_SCENE := preload("res://scenes/interact/storage_container.tscn")
const STORAGE_AT := Vector3(2.4, 0.0, 2.4)
const RESOURCE_SCENE := preload("res://scenes/world/resource_node.tscn")
const ENEMY_SCRIPT := preload("res://scenes/enemies/enemy.gd")
const _RESOURCES: Array[Dictionary] = [
	{"id": "tree", "at": Vector3(-5, 0, 6)},
	{"id": "tree", "at": Vector3(6, 0, 8)},
	{"id": "rock", "at": Vector3(7, 0, 2)},
	{"id": "iron_deposit", "at": Vector3(-8, 0, 4)},
	{"id": "copper_deposit", "at": Vector3(9, 0, -2)},
	{"id": "scrap_pile", "at": Vector3(3, 0, 6)},
]
const _LOOT: Array[Dictionary] = [
	{"def_id": "wood_plank", "qty": 2, "at": Vector3(-1.2, 0.0, 4.2)},
	{"def_id": "wrench", "qty": 1, "at": Vector3(1.5, 0.0, 4.0)},
	{"def_id": "scrap_metal", "qty": 4, "at": Vector3(5.2, 0.0, 2.8)},
]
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
	_build_storage()
	_build_resources()
	_build_enemies()
	$OverviewCamera.look_at(Vector3.ZERO)
	if Session.mode == "server":
		var err := Session.start_server()
		if err != OK:
			Session.write_report("FAIL listen %s" % error_string(err))
			get_tree().quit(1)
			return
		var perr := Persist.boot_server()
		if perr != OK:
			Session.write_report("FAIL persist %s" % error_string(perr))
			get_tree().quit(1)
			return
		_seed_loot()
		# Restore world after default seeds so saved storages/resources/drops win.
		# Inventory probe needs deterministic seeds — skip stale user persist blobs.
		if not Session.inv_probe:
			Persist.load_world_into_scene(self)
		get_tree().set_auto_accept_quit(true)
		Session.write_report("LISTENING")
		return
	if multiplayer.multiplayer_peer != null and not multiplayer.is_server():
		var cid := Session.character_id if not Session.character_id.is_empty() else ""
		var token := Session.dev_token if not Session.dev_token.is_empty() else ""
		$Spawner.request_spawn.rpc_id(1, cid, token)


func _process(delta: float) -> void:
	if Session.mode != "server" or Session.report_path.is_empty() or _reported:
		return
	_elapsed += delta
	if Session.inv_probe:
		_process_inv_probe()
		return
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


func _process_inv_probe() -> void:
	var players: Dictionary = $Spawner.players
	match _inv_phase:
		"wait_players":
			if players.size() < 2 or get_tree().get_nodes_in_group("world_item").is_empty():
				if _elapsed > 12.0:
					_finish_inv_probe(
						false,
						"timeout waiting players=%d world_items=%d"
						% [players.size(), get_tree().get_nodes_in_group("world_item").size()]
					)
				return
			_inv_phase = "running"
			_run_inv_probe_steps(players)
		"await_disconnect":
			if _elapsed < _inv_wait_until:
				return
			if $Spawner.players.has(_inv_peer_a):
				$Spawner._on_peer_disconnected(_inv_peer_a)
			if $Spawner.players.has(_inv_peer_a):
				_finish_inv_probe(false, "disconnect did not remove player A")
				return
			var crate := get_node("SupplyCrate")
			if crate.inventory.count_def("wood_plank") != _inv_crate_planks:
				_finish_inv_probe(false, "crate changed after disconnect")
				return
			_inv_detail = "peers=2 pickup=1 deposit=1 withdraw=1 race=ok disconnect=1 crate_plank=%d" % _inv_crate_planks
			_finish_inv_probe(true, _inv_detail)
		"running", "done":
			pass


func _run_inv_probe_steps(players: Dictionary) -> void:
	var ids: Array = players.keys()
	ids.sort()
	var peer_a: int = int(ids[0])
	var peer_b: int = int(ids[1])
	var player_a: Node = players[peer_a]
	var player_b: Node = players[peer_b]
	var crate := get_node("SupplyCrate")
	var world_items := get_tree().get_nodes_in_group("world_item")
	if world_items.is_empty():
		_finish_inv_probe(false, "no world items seeded")
		return
	var loot: Node = world_items[0]
	player_a.global_position = loot.global_position + Vector3(0.0, 0.15, 1.0)
	player_b.global_position = crate.global_position + Vector3(0.0, 0.15, 1.2)
	if not loot._try_pickup(peer_a):
		_finish_inv_probe(false, "player A failed world pickup")
		return
	var plank_uid := ""
	for uid in player_a.inventory.items.keys():
		var item: ItemInstance = player_a.inventory.items[uid].item
		if item.def_id == "wood_plank" or item.def_id == str(loot.item_data.get("def_id", "")):
			plank_uid = uid
			break
	if plank_uid.is_empty():
		# Fall back to any carried item for transfer tests.
		if player_a.inventory.items.is_empty():
			_finish_inv_probe(false, "player A bag empty after pickup")
			return
		plank_uid = str(player_a.inventory.items.keys()[0])
	var carried: ItemInstance = player_a.inventory.get_item(plank_uid)
	if carried != null and carried.footprint(Items.catalog()).x != carried.footprint(Items.catalog()).y:
		player_a.inventory.set_rotated(plank_uid, not carried.rotated)
	player_a.global_position = crate.global_position + Vector3(-0.8, 0.15, 1.2)
	if not player_a.server_transfer_to_container(crate, plank_uid, 2, 2):
		_finish_inv_probe(false, "deposit into shared crate failed")
		return
	var crate_uid := ""
	for uid in crate.inventory.items.keys():
		var citem: ItemInstance = crate.inventory.items[uid].item
		if citem.def_id == "ration_pack":
			crate_uid = uid
			break
	if crate_uid.is_empty():
		_finish_inv_probe(false, "crate missing ration pack")
		return
	var qty_before: int = (
		crate.inventory.count_def("ration_pack")
		+ player_a.inventory.count_def("ration_pack")
		+ player_b.inventory.count_def("ration_pack")
	)
	var first: bool = player_b.server_transfer_from_container(crate, crate_uid, 0, 1)
	var second: bool = player_a.server_transfer_from_container(crate, crate_uid, 0, 1)
	if not first or second:
		_finish_inv_probe(false, "competing withdrawal race failed first=%s second=%s" % [first, second])
		return
	var qty_after: int = (
		crate.inventory.count_def("ration_pack")
		+ player_a.inventory.count_def("ration_pack")
		+ player_b.inventory.count_def("ration_pack")
	)
	if qty_after != qty_before:
		_finish_inv_probe(false, "ration quantity drift before=%d after=%d" % [qty_before, qty_after])
		return
	_inv_crate_planks = crate.inventory.count_def("wood_plank")
	_inv_peer_a = peer_a
	multiplayer.disconnect_peer(peer_a)
	_inv_wait_until = _elapsed + 0.5
	_inv_phase = "await_disconnect"


func _finish_inv_probe(ok: bool, detail: String) -> void:
	_reported = true
	_inv_phase = "done"
	Session.write_report(("%s %s" % ["OK" if ok else "FAIL", detail]).strip_edges())
	get_tree().quit(0 if ok else 1)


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


func _build_storage() -> void:
	var crate := STORAGE_SCENE.instantiate()
	crate.name = "SupplyCrate"
	crate.position = STORAGE_AT
	add_child(crate)
	if multiplayer.multiplayer_peer == null or multiplayer.is_server():
		crate.seed_item("ration_pack", 2, 0, 0)
		crate.seed_item("scrap_metal", 5, 1, 0)


func _seed_loot() -> void:
	if not multiplayer.is_server():
		return
	var spawner := get_node_or_null("ItemSpawner")
	if spawner == null:
		return
	for spec: Dictionary in _LOOT:
		spawner.spawn_item(str(spec.def_id), int(spec.qty), spec.at)


func _build_resources() -> void:
	var host := Node3D.new()
	host.name = "Resources"
	add_child(host)
	var index := 0
	for spec: Dictionary in _RESOURCES:
		var node := RESOURCE_SCENE.instantiate()
		node.name = "Resource_%s_%d" % [str(spec.id), index]
		node.resource_id = str(spec.id)
		node.position = spec.at
		host.add_child(node)
		index += 1


func _build_enemies() -> void:
	var host := Node3D.new()
	host.name = "Enemies"
	add_child(host)
	var wildlife := CharacterBody3D.new()
	wildlife.set_script(ENEMY_SCRIPT)
	wildlife.kind = 0
	wildlife.position = Vector3(-3, 0.15, 8)
	wildlife.name = "Wildlife"
	host.add_child(wildlife)
	var scav := CharacterBody3D.new()
	scav.set_script(ENEMY_SCRIPT)
	scav.kind = 1
	scav.position = Vector3(8, 0.15, -6)
	scav.name = "Scavenger"
	host.add_child(scav)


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
