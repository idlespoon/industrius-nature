extends Node3D

const PropColors = preload("res://scenes/world/prop_colors.gd")

static var _kept := {} # path -> scene

@export var resource_id := "tree"
@export var prompt_text := "Harvest"
@export var max_range := 3.0
@export var entity_id := ""

var durability := 100.0
var depleted := false
var _busy := false
var _mesh: MeshInstance3D
var _material: StandardMaterial3D
var _respawn_left := 0.0


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("resource_node")
	if entity_id.is_empty():
		entity_id = str(name)
	_mesh = get_node_or_null("Mesh") as MeshInstance3D
	if _mesh != null:
		_material = StandardMaterial3D.new()
		_mesh.material_override = _material
		_mesh.visible = false
	_spawn_model()
	_reset_from_def()


func to_persist_blob() -> Dictionary:
	return {
		"entity_id": entity_id,
		"resource_id": resource_id,
		"durability": durability,
		"depleted": depleted,
		"respawn_left": _respawn_left,
		"visible": visible,
	}


func apply_persist_blob(data: Dictionary) -> void:
	durability = float(data.get("durability", durability))
	depleted = bool(data.get("depleted", depleted))
	_respawn_left = float(data.get("respawn_left", _respawn_left))
	visible = bool(data.get("visible", not depleted))
	if has_node("Body"):
		$Body.collision_layer = 0 if depleted else 5
	_sync_state()


func _process(delta: float) -> void:
	if not multiplayer.is_server() or not depleted:
		return
	_respawn_left -= delta
	if _respawn_left <= 0.0:
		_respawn()


func can_reach(from_position: Vector3) -> bool:
	# Along the ground: on a slope the node can sit a good way under the rock that shows.
	var way := from_position - global_position
	return absf(way.y) < 4.0 and Vector2(way.x, way.z).length() <= max_range


func focus_point() -> Vector3:
	return global_position + Vector3(0.0, 1.0, 0.0)


@rpc("any_peer", "reliable", "call_remote")
func request_interact() -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	var player := _player_for(sender)
	if player != null and player.has_method("server_begin_harvest"):
		player.server_begin_harvest(self)
		return
	_try_harvest(sender)


func apply_interact_for_test(peer_id: int, from_position: Vector3) -> bool:
	if peer_id <= 1 or not can_reach(from_position):
		return false
	return _try_harvest(peer_id)


func harvest_block_reason(peer_id: int) -> String:
	if depleted:
		return "Resource Depleted"
	if _busy:
		return "Resource Depleted"
	var player := _player_for(peer_id)
	if player == null:
		return "Out of Range"
	if not can_reach(player.global_position):
		return "Out of Range"
	var def: ResourceDef = GameData.get_resource(resource_id)
	if def == null:
		return "Wrong Tool"
	if not def.required_tool.is_empty():
		var tool := str(player.equipped_tool_type()) if player.has_method("equipped_tool_type") else ""
		if tool != def.required_tool:
			if def.required_tool == "pickaxe":
				return "Requires Pickaxe"
			if def.required_tool == "axe":
				return "Requires Axe"
			return "Wrong Tool"
	return ""


func _try_harvest(peer_id: int) -> bool:
	if not harvest_block_reason(peer_id).is_empty():
		return false
	var player := _player_for(peer_id)
	var def: ResourceDef = GameData.get_resource(resource_id)
	_busy = true
	durability = maxf(0.0, durability - def.hit_damage)
	AudioHooks.play("item_pickup", global_position)
	_sync_state()
	var qty := randi_range(def.yield_min, def.yield_max) + Journal.harvest_bonus(player, str(def.yield_def_id))
	var granted := false
	if player.has_method("server_grant_item"):
		granted = player.server_grant_item(def.yield_def_id, qty)
	if not granted:
		_spawn_drop(def.yield_def_id, qty)
	if player.has_method("server_add_xp"):
		player.server_add_xp(def.xp_reward)
	Journal.note_harvest(player, def.yield_def_id, qty)
	if durability <= 0.0:
		_deplete(def)
	_busy = false
	if Persist:
		Persist.mark_world_dirty()
	return true


func _deplete(def: ResourceDef) -> void:
	depleted = true
	_respawn_left = def.respawn_sec
	visible = false
	if has_node("Body"):
		$Body.collision_layer = 0
	if not def.loot_table_id.is_empty():
		var table: LootTable = GameData.get_loot(def.loot_table_id)
		if table:
			for drop in table.roll():
				_spawn_drop(str(drop.def_id), int(drop.quantity))
	_sync_state()
	if Persist:
		Persist.mark_world_dirty()


func _respawn() -> void:
	_reset_from_def()
	visible = true
	if has_node("Body"):
		$Body.collision_layer = 5
	_sync_state()
	if Persist:
		Persist.mark_world_dirty()


func _spawn_model() -> void:
	if not has_node("Model") and preload("res://scenes/world/deposit_model.gd").build(self, resource_id):
		return
	if resource_id == "tree" and _birch():
		return
	var path := "res://art/world/tree_default.glb"
	match resource_id:
		"rock":
			path = "res://art/world/rock_largeA.glb"
		"iron_deposit", "copper_deposit", "lunite_deposit", "cobalt_deposit", "cryo_deposit":
			path = "res://art/world/rock_largeA.glb"
		"scrap_pile":
			path = "res://art/props/survival/barrel.glb"
		"lumen_growth":
			path = "res://assets/scifi_runtime/spacekit/env/Tree_Light_2.gltf" if ResourceLoader.exists("res://assets/scifi_runtime/spacekit/env/Tree_Light_2.gltf") else path
		_:
			path = "res://art/props/tree_default.glb" if ResourceLoader.exists("res://art/props/tree_default.glb") else path
	if not _kept.has(path):
		_kept[path] = load(path) # a handful of models; otherwise every single tree was read from the disk again
	var packed := _kept[path] as PackedScene
	if packed == null:
		if _mesh:
			_mesh.visible = true
		return
	var WorldModels = load("res://game/world_models.gd")
	var existing := get_node_or_null("Model")
	if existing:
		existing.free()
	var model := packed.instantiate() as Node3D
	model.name = "Model"
	add_child(model)
	PropColors.apply(model)
	if resource_id in ["lunite_deposit", "cobalt_deposit", "cryo_deposit"]:
		_tint_model(model)
	var box: AABB = WorldModels.parent_aabb(model)
	var target_height := 3.8
	match resource_id:
		"rock":
			target_height = 1.15
		"iron_deposit", "copper_deposit":
			target_height = 0.95
		"lunite_deposit", "cobalt_deposit", "cryo_deposit":
			target_height = 1.3
		"lumen_growth":
			target_height = 2.4
		"scrap_pile":
			target_height = 1.2
	if box.size.y > 0.001:
		model.scale *= target_height / box.size.y
	WorldModels.ground(model)


## Trees worth an axe are birches, so a white trunk always means wood. False without the nature pack.
func _birch() -> bool:
	var trees: Script = load("res://scenes/look/trees.gd")
	if DisplayServer.get_name() == "headless" or not trees.here():
		return false
	var pick := absi(hash(entity_id))
	var node := MeshInstance3D.new()
	node.name = "Model"
	node.mesh = trees.mesh("Birch_%d" % [1, 2, 3, 5][pick % 4], {"leaf": Color(0.24, 0.34, 0.06), "leaf_two": Color(0.42, 0.42, 0.09)})
	node.scale = Vector3.ONE * (5.2 + pick % 7 * 0.2) / node.mesh.get_aabb().end.y
	node.rotation.y = pick % 63 * 0.1
	node.position.y = -0.05
	var existing := get_node_or_null("Model")
	if existing:
		existing.free()
	add_child(node)
	return true


## Rare ores shine a little in their own colour, so they can be told from plain rock.
func _tint_model(model: Node3D) -> void:
	var def: ResourceDef = GameData.get_resource(resource_id)
	if def == null:
		return
	var look := StandardMaterial3D.new()
	look.albedo_color = def.color
	look.metallic = 0.5
	look.roughness = 0.35
	look.emission_enabled = true
	look.emission = def.color
	look.emission_energy_multiplier = 0.25
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = look


func _reset_from_def() -> void:
	var def: ResourceDef = GameData.get_resource(resource_id)
	if def == null:
		return
	durability = def.max_durability
	depleted = false
	prompt_text = "Harvest %s" % def.display_name
	if _material:
		_material.albedo_color = def.color


func _spawn_drop(def_id: String, qty: int) -> void:
	var spawner := get_tree().get_first_node_in_group("world_item_spawner")
	if spawner and spawner.has_method("spawn_item"):
		spawner.spawn_item(def_id, qty, global_position + Vector3(randf_range(-0.6, 0.6), 0.0, randf_range(-0.6, 0.6)))


func _sync_state() -> void:
	if not Fleet.active or not Fleet.Galaxy.is_wild(Fleet.Galaxy.site_at(global_position)):
		sync_resource.rpc(durability, depleted, visible)
		return
	sync_resource(durability, depleted, visible)
	for peer: int in Fleet.wilds.peers_at(global_position): # the others have not built this world
		sync_resource.rpc_id(peer, durability, depleted, visible)


## Tells one player who comes late.
func sync_to(peer: int) -> void:
	var def: ResourceDef = GameData.get_resource(resource_id)
	if depleted or def != null and durability < def.max_durability:
		sync_resource.rpc_id(peer, durability, depleted, visible)


@rpc("authority", "reliable", "call_local")
func sync_resource(current: float, is_depleted: bool, is_visible: bool) -> void:
	durability = current
	depleted = is_depleted
	visible = is_visible
	if has_node("Body"):
		$Body.collision_layer = 0 if depleted else 5


func _player_for(peer_id: int) -> Node:
	for node in get_tree().get_nodes_in_group("player"):
		if int(node.get("owner_peer_id")) == peer_id:
			return node
	return null
