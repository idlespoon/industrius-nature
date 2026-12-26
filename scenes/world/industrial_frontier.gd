extends "res://scenes/world/test_range.gd"

## 0.1.1b default play world. Preserves test_range systems with zoned layout.
## Automated geometry probes that hardcode test_range positions still use test_range.tscn.

const FrontierLayout = preload("res://scenes/world/frontier_layout.gd")

const FRONTIER_STORAGE_AT := Vector3(2.0, 0.0, 5.0)
const FRONTIER_SHIPPING_AT := Vector3(16.0, 0.0, 3.5)
const FRONTIER_VAULT_AT := Vector3(4.5, 0.0, 6.5)
const FRONTIER_SWITCH_AT := Vector3(-2.0, 0.0, 4.0)

const FRONTIER_RESOURCES: Array[Dictionary] = [
	{"id": "tree", "at": Vector3(-19, 0, 17)},
	{"id": "tree", "at": Vector3(-25, 0, 21)},
	{"id": "rock", "at": Vector3(-15, 0, 19)},
	{"id": "iron_deposit", "at": Vector3(-27, 0, 15)},
	{"id": "copper_deposit", "at": Vector3(-17, 0, 25)},
	{"id": "scrap_pile", "at": Vector3(12.0, 0, -5.5)},
	{"id": "tree", "at": Vector3(-30, 0, 24)},
	{"id": "rock", "at": Vector3(22, 0, -12)},
	{"id": "iron_deposit", "at": Vector3(-12, 0, 28)},
	{"id": "copper_deposit", "at": Vector3(24, 0, 8)},
	{"id": "scrap_pile", "at": Vector3(15.5, 0, -7.0)},
	{"id": "tree", "at": Vector3(-8, 0, 26)},
]

const FRONTIER_LOOT: Array[Dictionary] = [
	{"def_id": "wood_plank", "qty": 2, "at": Vector3(-1.0, 0.0, 6.5)},
	{"def_id": "wrench", "qty": 1, "at": Vector3(1.2, 0.0, 6.2)},
	{"def_id": "scrap_metal", "qty": 4, "at": Vector3(13.0, 0.0, -3.0)},
]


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
	_label_zones()
	if has_node("OverviewCamera"):
		$OverviewCamera.look_at(Vector3(0, 0, 4))
	if Session.mode == "server":
		# The first frames build every collision shape and can take many seconds. Someone who joins during
		# that time gets a connection that resends lost messages far too late, and is dropped.
		for i in 3:
			await get_tree().process_frame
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
		if not Session.inv_probe:
			Persist.load_world_into_scene(self)
		get_tree().set_auto_accept_quit(true)
		Session.write_report("LISTENING")
		return
	if multiplayer.multiplayer_peer != null and not multiplayer.is_server():
		if not await Session.freshen_connection() or not is_inside_tree():
			return
		$Spawner.warm_link()
		if Session.playtest_join:
			$Spawner.request_join.rpc_id(1, Session.protocol, Session.display_name, Session.credential, Session.discriminator)
		else:
			var cid := Session.character_id if not Session.character_id.is_empty() else ""
			var token := Session.dev_token if not Session.dev_token.is_empty() else ""
			$Spawner.request_spawn.rpc_id(1, cid, token)


func _dress_range() -> void:
	FrontierLayout.dress(self)


func _build_solids() -> void:
	# Zone dressing owns industrial clutter; keep a clear pedestrian lane marker near the plaza.
	var solids := Node3D.new()
	solids.name = "Solids"
	add_child(solids)
	var crates := [
		{"at": Vector3(10.5, 0.55, -5.5), "size": Vector3(1.1, 1.1, 1.1)},
		{"at": Vector3(11.6, 0.45, -5.8), "size": Vector3(0.9, 0.9, 0.9)},
		{"at": Vector3(-6.0, 0.5, 5.0), "size": Vector3(1.0, 1.0, 1.0)},
	]
	var crate_index := 0
	for spec: Dictionary in crates:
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
	switch.position = FRONTIER_SWITCH_AT
	add_child(switch)


func _build_storage() -> void:
	var crate := STORAGE_SCENE.instantiate()
	crate.name = "SupplyCrate"
	crate.position = FRONTIER_STORAGE_AT
	add_child(crate)
	if multiplayer.multiplayer_peer == null or multiplayer.is_server():
		crate.seed_item("ration_pack", 2, 0, 0)
		crate.seed_item("scrap_metal", 5, 1, 0)
	var shipping := SHIPPING_SCENE.instantiate()
	shipping.name = "ShippingContainer"
	shipping.position = FRONTIER_SHIPPING_AT
	add_child(shipping)
	if multiplayer.multiplayer_peer == null or multiplayer.is_server():
		shipping.seed_catalog()
	var vault := VAULT_SCENE.instantiate()
	vault.name = "BankVault"
	vault.position = FRONTIER_VAULT_AT
	add_child(vault)


func _build_production() -> void:
	var host := Node3D.new()
	host.name = "Production"
	add_child(host)
	# Settlement edge (Zone A / B transition)
	_add_station(host, "Furnace", "furnace", "Furnace", Vector3(-2.5, 0.0, 2.5))
	_add_station(host, "Workbench", "workbench", "Workbench", Vector3(-2.5, 0.0, 0.8))
	# Industrial yard (Zone B)
	_add_station(host, "Fabricator", "fabricator", "Mechanical Fabricator", Vector3(14.0, 0.0, -1.5))
	var project := PROJECT_SCENE.instantiate()
	project.name = "GeneratorProject"
	project.position = Vector3(14.0, 0.0, -3.5)
	host.add_child(project)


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
	project.position = Vector3(0.0, 0.0, -1.5)
	host.add_child(project)
	var crate := STORAGE_SCENE_BUILD.instantiate()
	crate.name = "ProjectCrate"
	crate.entity_id = "outpost_stores"
	crate.prompt_text = "Open project stores"
	crate.grid_width = 12
	crate.grid_height = 12
	crate.position = Vector3(2.2, 0.0, -1.5)
	host.add_child(crate)
	var pad := Node3D.new()
	pad.name = "SettlementPad"
	pad.position = Vector3(0.0, -0.096, -8.0)
	host.add_child(pad)
	var floor_scene := load("res://art/world/building/floor.glb") as PackedScene
	if floor_scene:
		for x in range(-3, 4):
			for z in range(-3, 4):
				var tile := floor_scene.instantiate() as Node3D
				tile.position = Vector3(float(x) * 2.0, 0.0, float(z) * 2.0)
				pad.add_child(tile)


func _seed_loot() -> void:
	if not multiplayer.is_server():
		return
	var spawner := get_node_or_null("ItemSpawner")
	if spawner == null:
		return
	for spec: Dictionary in FRONTIER_LOOT:
		spawner.spawn_item(str(spec.def_id), int(spec.qty), spec.at)


func _build_resources() -> void:
	var host := Node3D.new()
	host.name = "Resources"
	add_child(host)
	var index := 0
	for spec: Dictionary in FRONTIER_RESOURCES:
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
		{"name": "Mara", "npc_id": "quartermaster", "style": "choices", "model": "regular_female", "skin": "light", "hair": "female_bob:auburn", "at": Vector3(-2.2, 0.0, 7.0), "bank": false},
		{"name": "Bram", "npc_id": "surveyor", "style": "pages", "model": "regular_male", "skin": "umber", "hair": "none", "at": Vector3(-3.6, 0.0, 5.5), "bank": false},
		{"name": "Iris", "npc_id": "banker", "style": "topics", "model": "regular_female", "skin": "brown", "hair": "female_long:black", "at": Vector3(3.2, 0.0, 6.8), "bank": true},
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
	wildlife.position = Vector3(-22, 0.15, 30)
	wildlife.name = "Wildlife"
	host.add_child(wildlife)
	var scav := CharacterBody3D.new()
	scav.set_script(ENEMY_SCRIPT)
	scav.kind = 1
	scav.position = Vector3(-14, 0.15, 32)
	scav.name = "Scavenger"
	host.add_child(scav)


func _run_build_probe_steps(players: Dictionary) -> void:
	# Same settlement pad geometry as test_range, shifted to frontier pad center.
	var ids: Array = players.keys()
	ids.sort()
	var player_a: Node = players[int(ids[0])]
	var player_b: Node = players[int(ids[1])]
	player_a.global_position = Vector3(0.0, 0.15, -6.2)
	player_b.global_position = Vector3(1.2, 0.15, -6.2)
	_grant_build_kit(player_a)
	_grant_build_kit(player_b)
	var crate := get_node_or_null("Settlement/ProjectCrate")
	if crate != null and QuestRegistry:
		for need in QuestRegistry.store_needs():
			crate.inventory.add_or_stack(Items.catalog().make_instance(str(need.get("def_id", "")), int(need.get("qty", 1))))
		Construction.note_storage_deposit(crate, player_b)
	var plan := [
		["wood_foundation", Vector3(0.0, 0.1, -8.0)],
		["wood_foundation", Vector3(2.1, 0.1, -8.0)],
		["wood_foundation", Vector3(0.0, 0.1, -10.1)],
		["wood_foundation", Vector3(2.1, 0.1, -10.1)],
		["doorway_frame", Vector3(0.0, 0.2, -6.8)],
		["wood_wall", Vector3(2.0, 0.2, -6.8)],
		["wood_wall", Vector3(-1.2, 0.2, -8.0)],
		["wood_wall", Vector3(3.2, 0.2, -8.0)],
		["wood_wall", Vector3(0.0, 0.2, -11.2)],
		["wood_door", Vector3(0.0, 1.2, -7.0)],
		["flat_roof", Vector3(0.0, 2.4, -7.0)],
		["storage_crate", Vector3(0.0, 0.3, -8.0)],
		["furnace_install", Vector3(2.0, 0.3, -8.0)],
		["workbench_install", Vector3(0.0, 0.3, -10.0)],
		["fabricator_install", Vector3(2.0, 0.3, -10.0)],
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
	var again: Dictionary = Construction.request_place_local(int(player_a.owner_peer_id), "wood_foundation", Vector3(0.0, 0.1, -8.0), 0.0, "probe-1")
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


func _label_zones() -> void:
	var zones := Node3D.new()
	zones.name = "Zones"
	add_child(zones)
	var labels := {
		"ZoneA_Settlement": Vector3(0, 0.2, 8),
		"ZoneB_Industrial": Vector3(14, 0.2, -2),
		"ZoneC_Wilderness": Vector3(-20, 0.2, 18),
		"ZoneD_Research": Vector3(-10, 0.2, -16),
		"ZoneE_Elevated": Vector3(20, 2.2, 18),
		"ZoneF_Boundary": Vector3(36, 0.2, 8),
	}
	for zone_name in labels.keys():
		var marker := Marker3D.new()
		marker.name = str(zone_name)
		marker.position = labels[zone_name]
		zones.add_child(marker)
