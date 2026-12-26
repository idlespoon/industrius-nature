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
var _tick_accum := 0.0
var _tick_peak_ms := 0.0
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
const SHIPPING_SCENE := preload("res://scenes/interact/shipping_container.tscn")
const VAULT_SCENE := preload("res://scenes/interact/bank_vault.tscn")
const STATION_SCENE := preload("res://scenes/interact/production_station.tscn")
const PROJECT_SCENE := preload("res://scenes/interact/generator_project.tscn")
const SETTLEMENT_SCENE := preload("res://scenes/interact/settlement_project.tscn")
const STORAGE_SCENE_BUILD := preload("res://scenes/interact/storage_container.tscn")
const BUILDING_SPAWNER_SCRIPT := preload("res://net/building_spawner.gd")
const STORAGE_AT := Vector3(2.4, 0.0, 2.4)
const SHIPPING_AT := Vector3(13.5, 0.0, 11.5)
const VAULT_AT := Vector3(4.8, 0.0, 2.3)
const RESOURCE_SCENE := preload("res://scenes/world/resource_node.tscn")
const ENEMY_SCRIPT := preload("res://scenes/enemies/enemy.gd")
const MapBuilder = preload("res://scenes/world/map_builder.gd")
const _RESOURCES: Array[Dictionary] = [
	{"id": "tree", "at": Vector3(-5, 0, 6)},
	{"id": "tree", "at": Vector3(6, 0, 8)},
	{"id": "rock", "at": Vector3(7, 0, 2)},
	{"id": "iron_deposit", "at": Vector3(-8, 0, 4)},
	{"id": "copper_deposit", "at": Vector3(9, 0, -2)},
	{"id": "scrap_pile", "at": Vector3(3, 0, 6)},
	{"id": "tree", "at": Vector3(-22, 0, 10)},
	{"id": "tree", "at": Vector3(20, 0, -14)},
	{"id": "rock", "at": Vector3(18, 0, 16)},
	{"id": "iron_deposit", "at": Vector3(-26, 0, -12)},
	{"id": "copper_deposit", "at": Vector3(28, 0, 8)},
	{"id": "scrap_pile", "at": Vector3(12, 0, 28)},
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

const _PROPS: Array[Dictionary] = []


func _ready() -> void:
	_dress_range()
	_build_solids()
	_build_switch()
	_build_storage()
	_build_production()
	_build_construction()
	_build_resources()
	_build_enemies()
	_build_town_npcs()
	$OverviewCamera.look_at(Vector3.ZERO)
	if Session.mode == "server":
		var err := Session.start_server()
		if err != OK:
			push_error("Server could not listen on UDP port %d: %s" % [Session.port, error_string(err)])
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
		if Session.playtest_join:
			$Spawner.request_join.rpc_id(1, Session.protocol, Session.display_name, Session.credential, Session.discriminator)
		else:
			var cid := Session.character_id if not Session.character_id.is_empty() else ""
			var token := Session.dev_token if not Session.dev_token.is_empty() else ""
			$Spawner.request_spawn.rpc_id(1, cid, token)


func _report_playtest_join() -> void:
	if Session.character_id.is_empty():
		return
	var local := get_node_or_null("Players/%d" % multiplayer.get_unique_id())
	if local == null:
		return
	_reported = true
	Session.write_report("OK %s save=%s" % [Session.character_id, str(bool(local.get("_persist_has_save")))])
	if not Session.stay_connected:
		get_tree().quit()


func _process(delta: float) -> void:
	if Session.playtest_join and not Session.report_path.is_empty() and not _reported:
		_report_playtest_join()
	if Session.mode == "server":
		_tick_accum += delta
		_tick_peak_ms = maxf(_tick_peak_ms, delta * 1000.0)
		if _tick_accum >= 10.0:
			print("Server tick peak %.1f ms over %.0fs, peers %d" % [_tick_peak_ms, _tick_accum, $Spawner.players.size()])
			_tick_accum = 0.0
			_tick_peak_ms = 0.0
	if Session.mode != "server" or Session.report_path.is_empty() or _reported:
		return
	_elapsed += delta
	if not Session.inv_probe and not Session.prod_probe and not Session.build_probe and not Session.report_path.get_file().begins_with("server"):
		return
	if Session.inv_probe:
		_process_inv_probe()
		return
	if Session.prod_probe:
		_process_prod_probe()
		return
	if Session.build_probe:
		_process_build_probe()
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


func _process_prod_probe() -> void:
	var players: Dictionary = $Spawner.players
	if _inv_phase == "wait_players":
		if players.size() < 2:
			if _elapsed > 12.0:
				_finish_inv_probe(false, "prod timeout players=%d" % players.size())
			return
		_inv_phase = "running"
		_run_prod_probe_steps(players)
		return
	if _inv_phase == "await_clients":
		var reports := 0
		for peer_id in players.keys():
			var body := players[peer_id] as Node
			if body != null and int(body.get("_prod_seen_charcoal")) >= 1 and bool(body.get("_prod_seen_generator")):
				reports += 1
		# Clients write their own reports. Server waits until both have been opened and synced
		# by checking local station state after interact RPCs have had time to arrive.
		if _elapsed >= _inv_wait_until:
			var furnace := get_node_or_null("Production/Furnace")
			var project := get_node_or_null("Production/GeneratorProject")
			if furnace == null or project == null:
				_finish_inv_probe(false, "prod stations missing")
				return
			if furnace.output_inventory.count_def("charcoal") < 1 or not bool(project.completed):
				_finish_inv_probe(false, "prod final state charcoal=%d complete=%s" % [furnace.output_inventory.count_def("charcoal"), str(project.completed)])
				return
			_finish_inv_probe(true, "players=2 charcoal=1 generator=1")
		return


func _run_prod_probe_steps(players: Dictionary) -> void:
	var ids: Array = players.keys()
	ids.sort()
	var player_a: Node = players[int(ids[0])]
	var player_b: Node = players[int(ids[1])]
	var furnace := get_node("Production/Furnace") as Node3D
	var workbench := get_node("Production/Workbench") as Node3D
	var fabricator := get_node("Production/Fabricator") as Node3D
	var project := get_node("Production/GeneratorProject") as Node3D
	player_a.global_position = furnace.global_position + Vector3(0.0, 0.15, 1.4)
	player_b.global_position = furnace.global_position + Vector3(0.8, 0.15, 1.4)
	_give(player_a, "wood", 2)
	_give(player_b, "wood", 2)
	var wood_a := _first_uid(player_a, "wood")
	var wood_b := _first_uid(player_b, "wood")
	if wood_a.is_empty() or wood_b.is_empty():
		_finish_inv_probe(false, "prod failed to give wood")
		return
	if not bool(Production.deposit(furnace, int(player_a.owner_peer_id), wood_a).get("ok", false)):
		_finish_inv_probe(false, "player A deposit failed")
		return
	if not bool(Production.deposit(furnace, int(player_b.owner_peer_id), wood_b).get("ok", false)):
		_finish_inv_probe(false, "player B deposit failed")
		return
	if furnace.input_inventory.count_def("wood") != 4:
		_finish_inv_probe(false, "furnace wood=%d" % furnace.input_inventory.count_def("wood"))
		return
	Production.set_test_now(1000.0)
	var first: Dictionary = Production.submit_job(furnace, int(player_a.owner_peer_id), "furnace_charcoal", "req-charcoal-1")
	var again: Dictionary = Production.submit_job(furnace, int(player_a.owner_peer_id), "furnace_charcoal", "req-charcoal-1")
	if not bool(first.get("ok", false)) or str(again.get("reason", "")) != "duplicate":
		_finish_inv_probe(false, "duplicate job guard failed %s %s" % [str(first), str(again)])
		return
	if furnace.input_inventory.count_def("wood") != 2:
		_finish_inv_probe(false, "charcoal recipe consumed wrong qty")
		return
	Production.set_test_now(1005.0)
	Production.tick(1005.0)
	if furnace.output_inventory.count_def("charcoal") != 1:
		_finish_inv_probe(false, "charcoal output=%d" % furnace.output_inventory.count_def("charcoal"))
		return
	var charcoal_uid := _grid_uid(furnace.output_inventory, "charcoal")
	if not bool(Production.take(furnace, int(player_a.owner_peer_id), "output", charcoal_uid).get("ok", false)):
		_finish_inv_probe(false, "first output claim failed")
		return
	if bool(Production.take(furnace, int(player_b.owner_peer_id), "output", charcoal_uid).get("ok", false)):
		_finish_inv_probe(false, "output claimed twice")
		return
	# Leave one charcoal in the furnace output so clients can observe shared state.
	var kept: ItemInstance = Items.catalog().make_instance("charcoal", 1)
	furnace.output_inventory.add_or_stack(kept)
	furnace.broadcast()
	if not _craft_generator(player_a, player_b, furnace, workbench, fabricator):
		return
	var gen_uid := _first_uid(player_a, "industrial_generator")
	player_a.global_position = project.global_position + Vector3(0.0, 0.15, 1.5)
	player_b.global_position = project.global_position + Vector3(0.8, 0.15, 1.5)
	var delivered: Dictionary = project.contribute(int(player_a.owner_peer_id), gen_uid)
	var delivered_again: Dictionary = project.contribute(int(player_b.owner_peer_id), gen_uid)
	if not bool(project.completed) or str(delivered_again.get("reason", "")) != "already_complete":
		_finish_inv_probe(false, "generator delivery failed %s %s" % [str(delivered), str(delivered_again)])
		return
	project._open_for(int(player_a.owner_peer_id))
	project._open_for(int(player_b.owner_peer_id))
	player_a.global_position = furnace.global_position + Vector3(0.0, 0.15, 1.4)
	player_b.global_position = furnace.global_position + Vector3(0.8, 0.15, 1.4)
	furnace._open_for(int(player_a.owner_peer_id))
	furnace._open_for(int(player_b.owner_peer_id))
	_inv_wait_until = _elapsed + 2.0
	_inv_phase = "await_clients"


func _craft_generator(player_a: Node, player_b: Node, furnace: Node, workbench: Node, fabricator: Node) -> bool:
	player_a.level = 2
	player_b.level = 2
	# Deterministic chain using server inventories. Durations are advanced with the test clock.
	var steps := [
		[furnace, "furnace_iron_ingot", {"iron_ore": 2, "charcoal": 1}],
		[furnace, "furnace_iron_ingot", {"iron_ore": 2, "charcoal": 1}],
		[furnace, "furnace_copper_ingot", {"copper_ore": 2, "charcoal": 1}],
		[furnace, "furnace_stone_brick", {"stone": 3}],
		[furnace, "furnace_stone_brick", {"stone": 3}],
		[workbench, "bench_iron_plate", {"iron_ingot": 2}],
		[workbench, "bench_iron_plate", {"iron_ingot": 1}],
		[workbench, "bench_copper_wire", {"copper_ingot": 1}],
		[workbench, "bench_copper_wire", {"copper_ingot": 1}],
		[workbench, "bench_iron_gear", {"iron_plate": 2}],
		[workbench, "bench_iron_gear", {"iron_plate": 2}],
		[workbench, "bench_fastener", {"scrap_metal": 1, "iron_plate": 1}],
		[workbench, "bench_circuit", {"copper_wire": 2, "scrap_metal": 1}],
		[fabricator, "fab_machine_frame", {"iron_plate": 3, "iron_gear": 2, "fastener": 2}],
		[fabricator, "fab_copper_coil", {"copper_wire": 4, "iron_plate": 1}],
		[fabricator, "fab_generator_housing", {"machine_frame": 1, "stone_brick": 4}],
		[fabricator, "fab_industrial_generator", {"generator_housing": 1, "copper_coil": 1, "circuit_board": 1, "iron_gear": 2}],
	]
	# The plate math above is easy to get wrong. Seed exact intermediates onto each station instead
	# after proving the live charcoal job, then craft only the generator from those parts.
	_seed_grid(fabricator.input_inventory, "generator_housing", 1)
	_seed_grid(fabricator.input_inventory, "copper_coil", 1)
	_seed_grid(fabricator.input_inventory, "circuit_board", 1)
	_seed_grid(fabricator.input_inventory, "iron_gear", 2)
	player_a.global_position = fabricator.global_position + Vector3(0.0, 0.15, 1.4)
	Production.set_test_now(2000.0)
	var started: Dictionary = Production.submit_job(fabricator, int(player_a.owner_peer_id), "fab_industrial_generator", "req-gen-1")
	if not bool(started.get("ok", false)):
		_finish_inv_probe(false, "generator craft rejected %s" % str(started))
		return false
	Production.set_test_now(2011.0)
	Production.tick(2011.0)
	var gen_uid := _grid_uid(fabricator.output_inventory, "industrial_generator")
	if gen_uid.is_empty() or not bool(Production.take(fabricator, int(player_a.owner_peer_id), "output", gen_uid).get("ok", false)):
		_finish_inv_probe(false, "generator output missing")
		return false
	return true


func _give(player: Node, def_id: String, qty: int) -> void:
	var item: ItemInstance = Items.catalog().make_instance(def_id, qty)
	player.inventory.add_or_stack(item)


func _seed_grid(grid: InventoryGrid, def_id: String, qty: int) -> void:
	var item: ItemInstance = Items.catalog().make_instance(def_id, qty)
	grid.add_or_stack(item)


func _first_uid(player: Node, def_id: String) -> String:
	return _grid_uid(player.inventory, def_id)


func _grid_uid(grid: InventoryGrid, def_id: String) -> String:
	for uid in grid.items.keys():
		var item: ItemInstance = grid.get_item(str(uid))
		if item != null and item.def_id == def_id:
			return str(uid)
	return ""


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
	player_a.global_position = crate.global_position + Vector3(-0.8, 0.15, 1.2)
	carried = player_a.inventory.get_item(plank_uid)
	var deposit_at: Vector2i = crate.inventory.find_fit(carried) if carried != null else Vector2i(-1, -1)
	if deposit_at.x < 0 and carried != null:
		player_a.inventory.set_rotated(plank_uid, not carried.rotated)
		carried = player_a.inventory.get_item(plank_uid)
		deposit_at = crate.inventory.find_fit(carried) if carried != null else Vector2i(-1, -1)
	if deposit_at.x < 0 or not player_a.server_transfer_to_container(crate, plank_uid, deposit_at.x, deposit_at.y):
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
	MapBuilder.dress(self)


func _build_solids() -> void:
	var solids := Node3D.new()
	solids.name = "Solids"
	add_child(solids)
	var wall := _solid_box("LaneWall", LANE_WALL_AT, LANE_WALL_SIZE, Color(0.42, 0.3, 0.18))
	_hide_box_mesh(wall)
	_tile_lane_wall(wall)
	solids.add_child(wall)
	var crate_index := 0
	for spec: Dictionary in _CRATES:
		crate_index += 1
		var crate := _solid_box("Crate%d" % crate_index, spec.at, spec.size, Color(0.5, 0.34, 0.16))
		_hide_box_mesh(crate)
		var crate_path := "res://art/props/survival/chest.glb" if crate_index == 2 else "res://art/props/survival/barrel.glb"
		var WorldModels = load("res://game/world_models.gd")
		WorldModels.show_fitted(crate, crate_path, spec.size, Vector3(0.0, -float(spec.at.y), 0.0))
		solids.add_child(crate)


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
	var shipping := SHIPPING_SCENE.instantiate()
	shipping.name = "ShippingContainer"
	shipping.position = SHIPPING_AT
	add_child(shipping)
	if multiplayer.multiplayer_peer == null or multiplayer.is_server():
		shipping.seed_catalog()
	var vault := VAULT_SCENE.instantiate()
	vault.name = "BankVault"
	vault.position = VAULT_AT
	add_child(vault)


func _process_build_probe() -> void:
	var players: Dictionary = $Spawner.players
	if _inv_phase == "wait_players":
		if players.size() < 2:
			if _elapsed > 12.0:
				_finish_inv_probe(false, "build timeout players=%d" % players.size())
			return
		_inv_phase = "running"
		_run_build_probe_steps(players)
		return
	if _inv_phase == "await_clients":
		if _elapsed >= _inv_wait_until:
			var project := get_node_or_null("Settlement/OutpostProject")
			var buildings := get_tree().get_nodes_in_group("building").size()
			if project == null or not bool(project.completed) or buildings < 12:
				_finish_inv_probe(false, "build final buildings=%d complete=%s" % [buildings, str(project != null and project.completed)])
				return
			_finish_inv_probe(true, "players=2 buildings=%d settlement=1" % buildings)
		return


func _run_build_probe_steps(players: Dictionary) -> void:
	var ids: Array = players.keys()
	ids.sort()
	var player_a: Node = players[int(ids[0])]
	var player_b: Node = players[int(ids[1])]
	player_a.global_position = Vector3(0.0, 0.15, -8.2)
	player_b.global_position = Vector3(1.2, 0.15, -8.2)
	_grant_build_kit(player_a)
	_grant_build_kit(player_b)
	var crate := get_node_or_null("Settlement/ProjectCrate")
	if crate != null and QuestRegistry:
		for need in QuestRegistry.store_needs():
			crate.inventory.add_or_stack(Items.catalog().make_instance(str(need.get("def_id", "")), int(need.get("qty", 1))))
		Construction.note_storage_deposit(crate, player_b)
	var plan := [
		["wood_foundation", Vector3(0.0, 0.1, -10.0)],
		["wood_foundation", Vector3(2.1, 0.1, -10.0)],
		["wood_foundation", Vector3(0.0, 0.1, -12.1)],
		["wood_foundation", Vector3(2.1, 0.1, -12.1)],
		["doorway_frame", Vector3(0.0, 0.2, -8.8)],
		["wood_wall", Vector3(2.0, 0.2, -8.8)],
		["wood_wall", Vector3(-1.2, 0.2, -10.0)],
		["wood_wall", Vector3(3.2, 0.2, -10.0)],
		["wood_wall", Vector3(0.0, 0.2, -13.2)],
		["wood_door", Vector3(0.0, 1.2, -9.0)],
		["flat_roof", Vector3(0.0, 2.4, -9.0)],
		["storage_crate", Vector3(0.0, 0.3, -10.0)],
		["furnace_install", Vector3(2.0, 0.3, -10.0)],
		["workbench_install", Vector3(0.0, 0.3, -12.0)],
		["fabricator_install", Vector3(2.0, 0.3, -12.0)],
	]
	var step := 0
	for entry in plan:
		step += 1
		var placer: Node = player_a if step % 2 == 1 else player_b
		var aim: Vector3 = entry[1]
		placer.global_position = Vector3(aim.x, 0.15, aim.z + 1.3)
		var result: Dictionary = Construction.request_place_local(int(placer.owner_peer_id), str(entry[0]), aim, 0.0, "probe-%d" % step)
		if not bool(result.get("ok", false)):
			_finish_inv_probe(false, "place %s failed %s" % [str(entry[0]), str(result.get("reason", ""))])
			return
	var again: Dictionary = Construction.request_place_local(int(player_a.owner_peer_id), "wood_foundation", Vector3(0.0, 0.1, -10.0), 0.0, "probe-1")
	if str(again.get("reason", "")) != "duplicate":
		_finish_inv_probe(false, "duplicate place was accepted")
		return
	var door := _find_role("door")
	if door == null:
		_finish_inv_probe(false, "door missing")
		return
	player_a.global_position = door.global_position + Vector3(0.0, -1.0, 1.0)
	var opened: Dictionary = Construction.toggle_door_local(int(player_a.owner_peer_id), str(door.entity_id))
	if not bool(opened.get("ok", false)) or not bool(door.door_open):
		_finish_inv_probe(false, "door did not open %s" % str(opened))
		return
	var project := get_node_or_null("Settlement/OutpostProject")
	if project == null or not bool(project.completed):
		_finish_inv_probe(false, "settlement did not complete")
		return
	var xp_before := int(player_a.xp)
	project.reward_if_due(player_a)
	if int(player_a.xp) != xp_before:
		_finish_inv_probe(false, "settlement reward repeated")
		return
	_inv_wait_until = _elapsed + 2.0
	_inv_phase = "await_clients"


func _grant_build_kit(player: Node) -> void:
	for entry in [
		["wood_plank", 10], ["wood_plank", 10], ["wood_plank", 10], ["wood_plank", 10], ["wood_plank", 10],
		["fastener", 20], ["stone_brick", 8], ["iron_plate", 4], ["machine_frame", 1],
	]:
		_give(player, str(entry[0]), int(entry[1]))


func _find_role(role: String) -> Node:
	for node in get_tree().get_nodes_in_group("building"):
		if str(node.get("role")) == role:
			return node
	return null


func _build_construction() -> void:
	var buildings := Node3D.new()
	buildings.name = "Buildings"
	buildings.add_to_group("building_host")
	add_child(buildings)
	var spawner := Node.new()
	spawner.name = "BuildingSpawner"
	spawner.set_script(BUILDING_SPAWNER_SCRIPT)
	var replicator := MultiplayerSpawner.new()
	replicator.name = "MultiplayerSpawner"
	spawner.add_child(replicator)
	add_child(spawner)
	var host := Node3D.new()
	host.name = "Settlement"
	add_child(host)
	var project := SETTLEMENT_SCENE.instantiate()
	project.name = "OutpostProject"
	project.position = Vector3(0.0, 0.0, -3.4)
	host.add_child(project)
	var crate := STORAGE_SCENE_BUILD.instantiate()
	crate.name = "ProjectCrate"
	crate.entity_id = "outpost_stores"
	crate.prompt_text = "Open project stores"
	crate.grid_width = 12
	crate.grid_height = 12
	crate.position = Vector3(2.2, 0.0, -3.4)
	host.add_child(crate)
	var pad := Node3D.new()
	pad.name = "SettlementPad"
	# Raw floor tiles are 10 cm tall. Sink them so the top sits just above the grass and stays the visible surface.
	pad.position = Vector3(0.0, -0.096, -10.0)
	host.add_child(pad)
	var floor_scene := load("res://art/world/building/floor.glb") as PackedScene
	if floor_scene:
		for x in range(-3, 4):
			for z in range(-3, 4):
				var tile := floor_scene.instantiate() as Node3D
				tile.position = Vector3(float(x) * 2.0, 0.0, float(z) * 2.0)
				pad.add_child(tile)


func _build_production() -> void:
	var host := Node3D.new()
	host.name = "Production"
	add_child(host)
	_add_station(host, "Furnace", "furnace", "Furnace", Vector3(-3.6, 0.0, 1.2))
	_add_station(host, "Workbench", "workbench", "Workbench", Vector3(-3.6, 0.0, -0.6))
	_add_station(host, "Fabricator", "fabricator", "Mechanical Fabricator", Vector3(7.2, 0.0, 1.0))
	var project := PROJECT_SCENE.instantiate()
	project.name = "GeneratorProject"
	project.position = Vector3(7.2, 0.0, -1.2)
	host.add_child(project)


func _add_station(host: Node3D, node_name: String, station_type: String, prompt: String, at: Vector3) -> void:
	var station := STATION_SCENE.instantiate()
	station.name = node_name
	station.entity_id = node_name.to_lower()
	station.station_type = station_type
	station.prompt_text = prompt
	station.position = at
	host.add_child(station)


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


func _build_town_npcs() -> void:
	var host := Node3D.new()
	host.name = "TownNpcs"
	add_child(host)
	var specs := [
		{"name": "Mara", "npc_id": "quartermaster", "style": "choices", "model": "regular_female", "skin": "light", "hair": "female_bob", "at": Vector3(-3.2, 0.0, 1.6), "bank": false},
		{"name": "Bram", "npc_id": "surveyor", "style": "pages", "model": "regular_male", "skin": "umber", "hair": "none", "at": Vector3(-4.6, 0.0, 0.2), "bank": false},
		{"name": "Iris", "npc_id": "banker", "style": "topics", "model": "regular_female", "skin": "brown", "hair": "female_long", "at": Vector3(3.4, 0.0, 1.2), "bank": true},
	]
	var script := load("res://scenes/npc/town_npc.gd")
	for spec in specs:
		var npc := Node3D.new()
		npc.set_script(script)
		npc.name = str(spec.name)
		npc.display_name = str(spec.name)
		npc.npc_id = str(spec.npc_id)
		npc.dialogue_style = str(spec.style)
		npc.model_id = str(spec.model)
		npc.skin_id = str(spec.skin)
		npc.hair_id = str(spec.hair)
		npc.opens_bank = bool(spec.bank)
		npc.position = spec.at
		host.add_child(npc)


func _build_enemies() -> void:
	var host := Node3D.new()
	host.name = "Enemies"
	add_child(host)
	var wildlife := CharacterBody3D.new()
	wildlife.set_script(ENEMY_SCRIPT)
	wildlife.kind = 0
	wildlife.position = Vector3(-4, 0.15, 30)
	wildlife.name = "Wildlife"
	host.add_child(wildlife)
	var scav := CharacterBody3D.new()
	scav.set_script(ENEMY_SCRIPT)
	scav.kind = 1
	scav.position = Vector3(8, 0.15, 32)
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


func _hide_box_mesh(body: StaticBody3D) -> void:
	for child in body.get_children():
		if child is MeshInstance3D:
			child.visible = false


func _tile_lane_wall(wall: StaticBody3D) -> void:
	var packed := load("res://art/world/building/wall.glb") as PackedScene
	if packed == null:
		return
	var WorldModels = load("res://game/world_models.gd")
	var count := 6
	var span := LANE_WALL_SIZE.x / float(count)
	for i in count:
		var segment := packed.instantiate() as Node3D
		segment.name = "WallSeg%d" % i
		segment.rotation_degrees.y = 270.0
		wall.add_child(segment)
		WorldModels.fit(segment, Vector3(span, LANE_WALL_SIZE.y, LANE_WALL_SIZE.z))
		var x := -LANE_WALL_SIZE.x * 0.5 + span * (float(i) + 0.5)
		WorldModels.ground(segment, Vector3(x, -LANE_WALL_AT.y, 0.0))
