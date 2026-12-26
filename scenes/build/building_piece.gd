extends Node3D

const STORAGE_SCENE := preload("res://scenes/interact/storage_container.tscn")
const STATION_SCENE := preload("res://scenes/interact/production_station.tscn")

var entity_id := ""
var def_id := ""
var owner_character_id := ""
var permission_mode := "PRIVATE"
var health := 100.0
var max_health := 100.0
var yaw_deg := 0
var door_open := false
var door_locked := false
var built_unix := 0
var role := ""
var finish := 0
## Up to when the piece has been emptied, for planters, solar panels, drills and med kits.
var worked_unix := 0

var _body: StaticBody3D
var _shape: CollisionShape3D
var _mesh: MeshInstance3D
var _material: StandardMaterial3D
var _facility: Node3D
var _door_hinge: Node3D
var _door_tween: Tween
var _door_visual_open := false
var _door_visual_ready := false


func _ready() -> void:
	add_to_group("building")
	add_to_group("interactable")
	_ensure_visual()
	_apply_pose()
	_ensure_facility()
	_refresh_door()


func apply_spawn(data: Dictionary) -> void:
	entity_id = str(data.get("entity_id", entity_id))
	def_id = str(data.get("def_id", def_id))
	owner_character_id = str(data.get("owner_character_id", owner_character_id))
	permission_mode = str(data.get("permission_mode", permission_mode))
	health = float(data.get("health", health))
	max_health = float(data.get("max_health", max_health))
	yaw_deg = int(data.get("yaw", yaw_deg))
	door_open = bool(data.get("door_open", door_open))
	door_locked = bool(data.get("door_locked", door_locked))
	built_unix = int(data.get("built_unix", built_unix))
	finish = int(data.get("finish", finish))
	worked_unix = int(data.get("worked_unix", worked_unix))
	position = Vector3(float(data.get("x", position.x)), float(data.get("y", position.y)), float(data.get("z", position.z)))
	var def: Dictionary = BuildingRegistry.get_def(def_id)
	role = str(def.get("role", ""))
	prompt_text = _prompt()
	if is_inside_tree():
		_ensure_visual()
		_apply_pose()
		_ensure_facility()
		_refresh_door()


func snapshot() -> Dictionary:
	return {
		"entity_id": entity_id,
		"def_id": def_id,
		"owner_character_id": owner_character_id,
		"permission_mode": permission_mode,
		"health": health,
		"max_health": max_health,
		"yaw": yaw_deg,
		"door_open": door_open,
		"door_locked": door_locked,
		"built_unix": built_unix,
		"finish": finish,
		"worked_unix": worked_unix,
		"x": global_position.x,
		"y": global_position.y,
		"z": global_position.z,
	}


func piece_record() -> Dictionary:
	var def: Dictionary = BuildingRegistry.get_def(def_id)
	return {
		"entity_id": entity_id,
		"def_id": def_id,
		"role": role if not role.is_empty() else str(def.get("role", "")),
		"position": global_position,
		"yaw": yaw_deg,
		"size": def.get("size", Vector3.ONE),
		"owner_character_id": owner_character_id,
		"permission_mode": permission_mode,
	}


var prompt_text := "Inspect structure"


func can_reach(from_position: Vector3) -> bool:
	var delta := global_position - from_position
	delta.y = 0.0
	var reach := 3.4
	if role == "decor":
		var size: Vector3 = BuildingRegistry.get_def(def_id).get("size", Vector3.ONE)
		reach = maxf(3.4, 2.6 + maxf(size.x, size.z) * 0.6)
	return delta.length() <= reach and absf(global_position.y - from_position.y) <= 5.5 if role == "decor" else delta.length() <= reach and absf(global_position.y - from_position.y) <= 3.2


func focus_point() -> Vector3:
	return global_position + Vector3(0.0, 0.6, 0.0)


func can_use(character_id: String) -> bool:
	if Fleet and Fleet.active and Fleet.structures.index_at(global_position) >= 0:
		var stores: bool = role == "storage" or not (BuildingRegistry.get_def(def_id).get("holds", []) as Array).is_empty()
		return character_id == owner_character_id or Fleet.structures.may_use(global_position, character_id, stores)
	if character_id == owner_character_id:
		return true
	return permission_mode == "SHARED" or permission_mode == "PUBLIC"


func can_modify(character_id: String) -> bool:
	if character_id == owner_character_id:
		return true
	return permission_mode == "SHARED"


func facility() -> Node:
	return _facility


func contents_block_dismantle() -> String:
	if _facility == null:
		return ""
	if _facility.has_method("snapshot") and _facility.get("inventory") != null:
		var bag: InventoryGrid = _facility.inventory
		if bag != null and not bag.items.is_empty():
			return "Empty the container before dismantling."
	if _facility.get("input_inventory") != null:
		var inputs: InventoryGrid = _facility.input_inventory
		var outputs: InventoryGrid = _facility.output_inventory
		var queue: Array = _facility.queue
		if (inputs != null and not inputs.items.is_empty()) or (outputs != null and not outputs.items.is_empty()) or not queue.is_empty():
			return "Empty the station before dismantling."
	return ""


@rpc("any_peer", "reliable", "call_remote")
func request_interact() -> void:
	if not multiplayer.is_server():
		return
	Construction.handle_interact(self, multiplayer.get_remote_sender_id(), false)


func apply_interact_for_test(peer_id: int, from_position: Vector3) -> bool:
	if peer_id <= 1 or not can_reach(from_position):
		return false
	Construction.handle_interact(self, peer_id, false)
	return true


@rpc("authority", "reliable", "call_remote")
func sync_state(data: Dictionary) -> void:
	apply_spawn(data)


func _ensure_visual() -> void:
	var def: Dictionary = BuildingRegistry.get_def(def_id)
	var size: Vector3 = def.get("size", Vector3.ONE)
	var color: Color = def.get("color", Color(0.5, 0.4, 0.3))
	if _body == null:
		_body = StaticBody3D.new()
		_body.name = "Body"
		_body.collision_layer = 1
		_body.collision_mask = 0
		add_child(_body)
		_shape = CollisionShape3D.new()
		_shape.name = "Shape"
		_body.add_child(_shape)
		var hit := StaticBody3D.new()
		hit.name = "InteractBody"
		hit.collision_layer = 4
		hit.collision_mask = 0
		add_child(hit)
		var hit_shape := CollisionShape3D.new()
		hit_shape.name = "Shape"
		hit.add_child(hit_shape)
		_mesh = MeshInstance3D.new()
		_mesh.name = "Mesh"
		add_child(_mesh)
		_material = StandardMaterial3D.new()
		_mesh.material_override = _material
	var box := BoxShape3D.new()
	box.size = size
	_shape.shape = box
	var hit_body := get_node_or_null("InteractBody/Shape") as CollisionShape3D
	if hit_body:
		var hit_box := BoxShape3D.new()
		hit_box.size = size
		hit_body.shape = hit_box
	var mesh := BoxMesh.new()
	mesh.size = size
	_mesh.mesh = mesh
	_material.albedo_color = color
	_mesh.visible = false
	if role == "decor":
		_show_furniture(def)
	elif role == "doorway":
		_build_doorway(size, color)
	elif role == "stairs":
		_build_stairs(size)
	elif role != "storage" and role != "station" and role != "door":
		_show_piece_model(size)
	prompt_text = _prompt()


func _show_furniture(def: Dictionary) -> void:
	_shape.disabled = bool(def.get("soft", false))
	if bool(def.get("hollow", false)) and ResourceLoader.exists(str(def.model)):
		_shape.disabled = true
		if not _body.has_node("Walls"):
			_add_walls(def.size)
	if DisplayServer.get_name() == "headless":
		return
	var Models = load("res://game/furniture_models.gd")
	Models.paint(Models.show_piece(self, def), finish)
	Models.add_light(self, def)


## An open module can be walked into: floor, roof and three sides.
func _add_walls(size: Vector3) -> void:
	var holder := Node3D.new()
	holder.name = "Walls"
	_body.add_child(holder)
	for part: Array in [
		[Vector3(0, -size.y * 0.5 + 0.3, 0), Vector3(size.x, 0.6, size.z)], [Vector3(0, size.y * 0.5 - 0.2, 0), Vector3(size.x, 0.4, size.z)],
		[Vector3(-size.x * 0.5 + 0.2, 0, 0), Vector3(0.4, size.y, size.z)], [Vector3(size.x * 0.5 - 0.2, 0, 0), Vector3(0.4, size.y, size.z)],
	]:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = part[1]
		shape.position = part[0]
		_body.add_child(shape)


func _show_piece_model(size: Vector3) -> void:
	var WorldModels = load("res://game/world_models.gd")
	var yaw: float = WorldModels.piece_yaw(def_id) + (90.0 if role == "door" and door_open else 0.0)
	var model: Node3D = WorldModels.show_fitted(self, WorldModels.piece_path(def_id), size, Vector3(0.0, -size.y * 0.5, 0.0), yaw)
	load("res://game/furniture_models.gd").paint(model, finish)


func _build_stairs(size: Vector3) -> void:
	if _shape:
		_shape.disabled = true
	var CollisionShapes = load("res://game/collision_shapes.gd")
	var existing := _body.get_node_or_null("Ramp")
	if existing:
		existing.free()
	var ramp: CollisionShape3D = CollisionShapes.add_wedge(_body, size, -size.y * 0.5)
	ramp.name = "Ramp"
	_show_piece_model(size)


func _build_doorway(size: Vector3, color: Color) -> void:
	_mesh.visible = false
	if _shape:
		_shape.disabled = true
	var frame := get_node_or_null("DoorFrame") as Node3D
	if frame == null:
		frame = Node3D.new()
		frame.name = "DoorFrame"
		add_child(frame)
	for child in frame.get_children():
		child.free()
	var post_w := 0.18
	var lintel_h := 0.28
	var opening_h := size.y - lintel_h
	_add_frame_collision(frame, "LeftHit", Vector3(-(size.x - post_w) * 0.5, 0.0, 0.0), Vector3(post_w, size.y, size.z))
	var WorldModels = load("res://game/world_models.gd")
	WorldModels.show_fitted(self, "res://art/world/building/wall-doorway-square.glb", size, Vector3(0.0, -size.y * 0.5, 0.0), 90.0)
	_add_frame_collision(frame, "RightHit", Vector3((size.x - post_w) * 0.5, 0.0, 0.0), Vector3(post_w, size.y, size.z))
	_add_frame_collision(frame, "LintelHit", Vector3(0.0, (size.y - lintel_h) * 0.5, 0.0), Vector3(size.x - post_w * 2.0, lintel_h, size.z))
	# Keep the opening tall enough for a player capsule.
	if opening_h < 1.8:
		push_warning("Doorway opening is short")


func _add_frame_part(frame: Node3D, part_name: String, at: Vector3, part_size: Vector3, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = part_name
	var box := BoxMesh.new()
	box.size = part_size
	mesh.mesh = box
	mesh.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color.darkened(0.08)
	mesh.material_override = material
	frame.add_child(mesh)


func _add_frame_collision(frame: Node3D, part_name: String, at: Vector3, part_size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = part_name
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = part_size
	shape.shape = box
	body.add_child(shape)
	frame.add_child(body)


func _apply_pose() -> void:
	rotation_degrees.y = float(yaw_deg)


func _ensure_facility() -> void:
	if _facility != null or entity_id.is_empty():
		return
	if role == "decor":
		_ensure_equipment()
		return
	if role == "storage":
		_facility = STORAGE_SCENE.instantiate()
		_facility.name = "Facility"
		_facility.entity_id = entity_id
		_facility.prompt_text = "Open storage"
		if def_id == "storage_container":
			_facility.grid_width = 12
			_facility.grid_height = 12
		var storage_size: Vector3 = BuildingRegistry.get_def(def_id).get("size", Vector3(1.1, 1.1, 1.1))
		_facility.position = Vector3(0.0, -storage_size.y * 0.5, 0.0)
		add_child(_facility)
		if _mesh:
			_mesh.visible = false
		var facility_mesh := _facility.get_node_or_null("Mesh") as MeshInstance3D
		if facility_mesh:
			facility_mesh.visible = false
		if def_id == "storage_container":
			var WorldModels = load("res://game/world_models.gd")
			var crate_model := _facility.get_node_or_null("AssetModel")
			if crate_model:
				crate_model.free()
			var piece_size: Vector3 = BuildingRegistry.get_def(def_id).get("size", Vector3(2.4, 1.6, 1.4))
			WorldModels.show_fitted(self, WorldModels.piece_path(def_id), piece_size, Vector3(0.0, -piece_size.y * 0.5, 0.0), WorldModels.piece_yaw(def_id))
	elif role == "station":
		_facility = STATION_SCENE.instantiate()
		_facility.name = "Facility"
		_facility.entity_id = entity_id
		_facility.station_type = str(BuildingRegistry.get_def(def_id).get("station_type", "workbench"))
		_facility.prompt_text = str(BuildingRegistry.get_def(def_id).get("display_name", "Station"))
		var station_size: Vector3 = BuildingRegistry.get_def(def_id).get("size", Vector3(1.4, 1.4, 1.4))
		_facility.position = Vector3(0.0, -station_size.y * 0.5, 0.0)
		add_child(_facility)
		if _mesh:
			_mesh.visible = false


## Lockers, crates and machines that stand anywhere. They reuse the storage and station scenes for their contents.
func _ensure_equipment() -> void:
	var def: Dictionary = BuildingRegistry.get_def(def_id)
	var holds: Array = def.get("holds", [])
	var station := str(def.get("station_type", ""))
	if holds.is_empty() and station.is_empty():
		return
	_facility = (STATION_SCENE if holds.is_empty() else STORAGE_SCENE).instantiate()
	_facility.name = "Facility"
	_facility.entity_id = entity_id
	_facility.prompt_text = str(def.display_name)
	if holds.is_empty():
		_facility.station_type = station
	else:
		_facility.grid_width = int(holds[0])
		_facility.grid_height = int(holds[1])
	_facility.position = Vector3(0.0, -(def.size as Vector3).y * 0.5, 0.0)
	add_child(_facility)
	for child in _facility.find_children("*", "VisualInstance3D", true, false):
		child.visible = false
	for child in _facility.find_children("*", "CollisionShape3D", true, false):
		child.disabled = true


func _refresh_door() -> void:
	if role != "door":
		return
	if _body:
		_body.collision_layer = 0 if door_open else 1
	var size: Vector3 = BuildingRegistry.get_def(def_id).get("size", Vector3(0.9, 2.1, 0.1))
	_ensure_door_visual(size)
	var target := 100.0 if door_open else 0.0
	if _door_hinge:
		if _door_visual_ready and _door_visual_open != door_open and is_inside_tree():
			if _door_tween != null and _door_tween.is_valid():
				_door_tween.kill()
			_door_tween = create_tween()
			_door_tween.tween_property(_door_hinge, "rotation_degrees:y", target, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		else:
			_door_hinge.rotation_degrees.y = target
	_door_visual_open = door_open
	_door_visual_ready = true
	if _mesh:
		if _material:
			_material.albedo_color = Color(0.25, 0.45, 0.28) if door_locked else BuildingRegistry.get_def(def_id).get("color", Color(0.48, 0.3, 0.16))
	prompt_text = _prompt()


func _ensure_door_visual(size: Vector3) -> void:
	if _door_hinge == null:
		_door_hinge = Node3D.new()
		_door_hinge.name = "DoorHinge"
		add_child(_door_hinge)
	_door_hinge.position = Vector3(-size.x * 0.5, -size.y * 0.5, 0.0)
	if _door_hinge.get_node_or_null("AssetModel") != null:
		return
	var WorldModels = load("res://game/world_models.gd")
	WorldModels.show_fitted(_door_hinge, WorldModels.piece_path(def_id), size, Vector3(size.x * 0.5, 0.0, 0.0), WorldModels.piece_yaw(def_id))


func _prompt() -> String:
	var def: Dictionary = BuildingRegistry.get_def(def_id)
	var title := str(def.get("display_name", "Structure"))
	if role == "door":
		var state := "Open" if door_open else "Close"
		if door_open:
			state = "Close"
		else:
			state = "Open"
		var lock := "locked" if door_locked else "unlocked"
		return "%s door (%s)" % [state, lock]
	if role == "storage" or role == "station":
		return "Use %s" % title
	if role == "decor":
		if def_id == "planter":
			return "Tend %s" % title
		if not (def.get("makes", []) as Array).is_empty():
			return "Collect from %s" % title
		match str(def.get("does", "")):
			"rest":
				return "Rest in %s" % title
			"cook":
				return "Cook on %s" % title
			"heal", "teleport":
				return "Use %s" % title
		return "Use %s" % title if BuildingRegistry.is_equipment(def_id) else title
	return "Inspect %s  %d/%d" % [title, int(health), int(max_health)]
