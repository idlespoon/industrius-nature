extends Node

## Local construction preview. Placement requests go to the server; this node never consumes materials.

const ConstructionRules = preload("res://game/construction_rules.gd")
const Furnishings = preload("res://game/furnishings.gd")
const FurnitureModels = preload("res://game/furniture_models.gd")
const Galaxy = preload("res://game/galaxy.gd")

var active := false
var category_index := 0
var piece_index := 0
var finish := 0
var yaw_deg := 0.0
var _player: Node3D
var _preview: MeshInstance3D
var _material: StandardMaterial3D
var _snap_mark: MeshInstance3D
var _label: Label
var _icon: TextureRect
var _layer: CanvasLayer
var _request_seq := 0
var last_error := ""
var last_valid := false
var last_position := Vector3.ZERO
var last_aim := Vector3.ZERO


func setup(player: Node3D) -> void:
	_player = player
	_build_preview()
	_build_hud()
	set_process(false)


func toggle() -> void:
	if active:
		exit_mode()
	else:
		enter_mode()


func enter_mode() -> void:
	active = true
	set_process(true)
	_set_visible(true)
	_refresh_label("Construction mode")


func exit_mode() -> void:
	active = false
	set_process(false)
	_set_visible(false)


func cancel() -> bool:
	if not active:
		return false
	exit_mode()
	return true


func rotate_piece() -> void:
	if not active:
		return
	var step := 90.0
	if str(BuildingRegistry.get_def(current_id()).get("role", "")) in ["decor", "structure"]:
		step = 15.0 if Input.is_action_pressed("sprint") else 45.0
	yaw_deg = fmod(snappedf(yaw_deg, step) + step, 360.0)


func cycle(step: int) -> void:
	if not active:
		return
	var ids := _ids()
	if ids.is_empty():
		return
	piece_index = posmod(piece_index + step, ids.size())


func select_category(index: int) -> void:
	if not active:
		return
	var cats := categories()
	if index < 0 or index >= cats.size():
		return
	category_index = index
	piece_index = 0


func step_category(step: int) -> void:
	if active:
		select_category(posmod(category_index + step, categories().size()))


func cycle_finish() -> void:
	if active:
		finish = (finish + 1) % Furnishings.FINISHES.size()


## A ship or a home already has walls and floors, so only furniture and equipment are offered inside.
func categories() -> PackedStringArray:
	if _player != null and _player.is_inside_tree() and Fleet and Fleet.active and (Galaxy.ship_slot_at(_player.global_position) >= 0 or Fleet.homes.index_at(_player.global_position) >= 0 or Fleet.structures.index_at(_player.global_position) >= 0):
		return PackedStringArray(Furnishings.CATEGORIES.filter(func(c: String) -> bool: return c != "outpost") + ["utility", "industrial"])
	return BuildingRegistry.categories()


func request_place() -> void:
	if not active or _player == null:
		return
	_update_preview()
	if not last_valid:
		_refresh_label(last_error if not last_error.is_empty() else "Invalid placement.")
		return
	_request_seq += 1
	var request_id := "place-%d-%d" % [Time.get_ticks_msec(), _request_seq]
	var def_id := current_id()
	var peer := _player.multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		Construction.request_place_local(int(_player.owner_peer_id), def_id, last_aim, yaw_deg, request_id, finish)
		return
	Construction.request_place.rpc_id(1, def_id, last_aim.x, last_aim.y, last_aim.z, yaw_deg, request_id, finish)


func current_id() -> String:
	var ids := _ids()
	if ids.is_empty():
		return ""
	return ids[clampi(piece_index, 0, ids.size() - 1)]


var _steps := 0.0 # length of the stairs of a structure in the preview


func _process(_delta: float) -> void:
	if active:
		_update_preview()


func _update_preview() -> void:
	if _player == null or _preview == null:
		return
	var def_id := current_id()
	var def: Dictionary = BuildingRegistry.get_def(def_id)
	var aim := _aim_point()
	if not str(def.get("role", "")) in ["decor", "structure"]:
		yaw_deg = snappedf(yaw_deg, 90.0)
	var plan: Dictionary = Construction.plan_place(def, aim, yaw_deg, _player.global_position)
	last_aim = aim
	last_position = plan.position
	var yaw := float(plan.yaw)
	var problem := str(plan.problem)
	if problem.is_empty():
		problem = Fleet.guest_problem(str(Session.character_id), plan.position)
	if problem.is_empty() and str(def.get("role", "")) == "decor" and not Construction._is_supported(plan.position, def, float(plan.yaw)):
		problem = Construction.support_text(def)
	if problem.is_empty() and not _free_build() and not _has_materials(def):
		problem = "Missing construction materials."
	last_valid = problem.is_empty()
	last_error = problem
	_preview.global_position = last_position
	_preview.rotation_degrees.y = yaw
	var size: Vector3 = def.get("size", Vector3.ONE)
	_steps = float(plan.get("steps", 0.0))
	_show_preview_model(def, size)
	_snap_mark.global_position = last_position + Vector3(0.0, size.y * 0.5 + 0.15, 0.0)
	_snap_mark.visible = str(def.get("role", "")) != "structure"
	var costs := _cost_text(def)
	var status := "Valid" if last_valid else problem
	if str(def.get("role", "")) == "structure":
		var says: String = Fleet.structures.works.says(str(def.structure), last_position)
		if not says.is_empty():
			status += ". " + says
	_set_icon(str(def.get("icon_id", "")))
	var cats := categories()
	var category := cats[clampi(category_index, 0, cats.size() - 1)]
	var look := Furnishings.finish(finish)
	_refresh_label("%s  (%d of %d)\n%s  %d/%d\nFinish: %s, tier %d\nMaterials: %s\nPlacement: %s\n[{inventory_drop}/{interact}] Category   [Wheel] Piece   [{pickup_object}] Finish   [{reload}] Rotate   [{attack}] Place   [Esc] Exit" % [
		str(Furnishings.LABELS.get(category, category)), clampi(category_index, 0, cats.size() - 1) + 1, cats.size(),
		str(def.get("display_name", def_id)), piece_index + 1, _ids().size(),
		look.name, look.tier, costs, status,
	])


func _aim_point() -> Vector3:
	if _player == null or not _player.has_node("CameraRig/SpringArm3D/Camera3D"):
		return _player.global_position + Vector3(0.0, 0.0, -2.0)
	var camera := _player.get_node("CameraRig/SpringArm3D/Camera3D") as Camera3D
	var space := _player.get_world_3d().direct_space_state
	var from := camera.get_camera_transform().origin
	var structure := str(BuildingRegistry.get_def(current_id()).get("role", "")) == "structure"
	var to := from - camera.global_transform.basis.z * (45.0 if structure else 8.0)
	if space != null:
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.collision_mask = 1
		query.exclude = [_player.get_rid()]
		var hit := space.intersect_ray(query)
		if str(BuildingRegistry.get_def(current_id()).get("mount", "")) == "ceiling":
			# Point at the floor or at the ceiling: the piece hangs above that spot.
			var under: Vector3 = hit.position if not hit.is_empty() else to
			if hit.is_empty() or hit.normal.y > -0.5:
				under += (hit.normal as Vector3) * 0.3 if not hit.is_empty() else Vector3.ZERO
				hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(under, under + Vector3.UP * 9.0, 1))
			return hit.position if not hit.is_empty() else under
		if not hit.is_empty():
			var flat_normal := Vector2(hit.normal.x, hit.normal.z)
			if flat_normal.length() > 0.7 and str(BuildingRegistry.get_def(current_id()).get("mount", "")) == "wall":
				yaw_deg = fposmod(snappedf(rad_to_deg(atan2(flat_normal.x, flat_normal.y)), 15.0), 360.0)
			return hit.position
	var flat := -camera.global_transform.basis.z
	flat.y = 0.0
	if flat.length() < 0.05:
		flat = Vector3(0.0, 0.0, -1.0)
	return _player.global_position + flat.normalized() * (20.0 if structure else 3.0)


func _ids() -> PackedStringArray:
	var cats := categories()
	if cats.is_empty():
		return PackedStringArray()
	return BuildingRegistry.ids_in_category(cats[clampi(category_index, 0, cats.size() - 1)])


func _free_build() -> bool:
	return _player != null and _player.has_method("free_actions_active") and bool(_player.free_actions_active())


func _has_materials(def: Dictionary) -> bool:
	if _player == null or _player.get("inventory") == null:
		return false
	var kit_id := str(def.get("kit_id", ""))
	if not kit_id.is_empty() and _player.inventory.count_def(kit_id) > 0:
		return true
	for cost in Furnishings.costs(def, finish):
		if _player.inventory.count_def(str(cost.get("def_id", ""))) < int(cost.get("qty", 0)):
			return false
	return true


func _cost_text(def: Dictionary) -> String:
	var kit_id := str(def.get("kit_id", ""))
	if not kit_id.is_empty() and _player != null and _player.get("inventory") != null and _player.inventory.count_def(kit_id) > 0:
		var kit: ItemDef = Items.catalog().get_def(kit_id)
		return "%s kit ready" % (kit.display_name if kit else kit_id)
	var parts: PackedStringArray = []
	for cost in Furnishings.costs(def, finish):
		var def_id := str(cost.get("def_id", ""))
		var need := int(cost.get("qty", 0))
		var have := 0
		if _player != null and _player.get("inventory") != null:
			have = _player.inventory.count_def(def_id)
		var item: ItemDef = Items.catalog().get_def(def_id)
		var shown := item.display_name if item else def_id
		parts.append("%s have %d need %d" % [shown, have, need])
	return "; ".join(parts) if not parts.is_empty() else "none"


func _build_preview() -> void:
	_preview = MeshInstance3D.new()
	_preview.name = "BuildPreview"
	_material = StandardMaterial3D.new()
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_preview.material_override = _material
	_preview.visible = false
	add_child(_preview)
	_snap_mark = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.08
	sphere.height = 0.16
	_snap_mark.mesh = sphere
	var mark_mat := StandardMaterial3D.new()
	mark_mat.albedo_color = Color(0.95, 0.85, 0.3)
	mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_snap_mark.material_override = mark_mat
	_snap_mark.visible = false
	add_child(_snap_mark)


func _show_preview_model(def: Dictionary, size: Vector3) -> void:
	var WorldModels = load("res://game/world_models.gd")
	var def_id := str(def.get("id", ""))
	if str(def.get("role", "")) in ["decor", "structure"]:
		# The real look in the chosen finish, with a tint that says whether it fits.
		var piece: Node3D = FurnitureModels.show_piece(_preview, def)
		FurnitureModels.paint(piece, finish)
		if str(def.role) == "structure":
			load("res://scenes/structures/structure_exterior.gd").show_stairs(piece, str(def.structure), _steps)
		for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			mesh.material_overlay = _overlay()
		return
	var old := _preview.get_node_or_null("AssetModel")
	if old != null and old.has_meta("piece"):
		old.free()
	var model: Node3D = WorldModels.show_fitted(_preview, WorldModels.piece_path(def_id), size, Vector3(0.0, -size.y * 0.5, 0.0), WorldModels.piece_yaw(def_id))
	if model == null:
		return
	var tint := Color(0.2, 0.85, 0.3, 0.55) if last_valid else Color(0.9, 0.2, 0.18, 0.55)
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		if mesh == null:
			continue
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh.material_override = mat


func _overlay() -> StandardMaterial3D:
	_material.albedo_color = Color(0.2, 0.85, 0.3, 0.22) if last_valid else Color(0.95, 0.15, 0.12, 0.5)
	return _material


func _build_hud() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 18
	var UiTheme = load("res://scenes/ui/ui_theme.gd")
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 12
	panel.offset_right = 500
	panel.offset_top = -196
	panel.offset_bottom = -16
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style())
	_layer.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(48, 48)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(_icon)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_label(_label, 13)
	row.add_child(_label)
	_layer.visible = false
	add_child(_layer)


func _set_visible(show_preview: bool) -> void:
	if _preview:
		_preview.visible = show_preview
	if _snap_mark:
		_snap_mark.visible = show_preview
	if _layer:
		_layer.visible = show_preview


func _refresh_label(text: String) -> void:
	if _label:
		_label.text = text


func _set_icon(icon_id: String) -> void:
	if _icon == null:
		return
	var icons := get_node_or_null("/root/IconRegistry")
	if icons != null and icons.has_method("get_texture"):
		_icon.texture = icons.get_texture(icon_id)
	else:
		_icon.texture = null
