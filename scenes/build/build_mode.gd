extends Node

## Local construction preview. Placement requests go to the server; this node never consumes materials.

const ConstructionRules = preload("res://game/construction_rules.gd")
const Furnishings = preload("res://game/furnishings.gd")
const FurnitureModels = preload("res://game/furniture_models.gd")
const Galaxy = preload("res://game/galaxy.gd")
const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const SharpView = preload("res://scenes/ui/sharp_view.gd")

var active := false
var category_index := 0
var piece_index := 0
var finish := 0
var yaw_deg := 0.0
var _player: Node3D
var _preview: MeshInstance3D
var _material: StandardMaterial3D
var _snap_mark: MeshInstance3D
var _tabs: HFlowContainer
var _name_line: Label
var _count: Label
var _costs: HBoxContainer
var _finish_line: Label
var _problem: Label
var _picture: TextureRect
var _model: Node3D
var _shown_id := ""
var _shown_costs := []
var _shown_tabs := []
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
		problem = "Buy the deed at the land office first" if def.has("structure") and _player.inventory.count_def("deed_" + str(def.structure)) < 1 else "Missing construction materials."
	last_valid = problem.is_empty()
	last_error = problem
	_preview.global_position = last_position
	_preview.rotation_degrees.y = yaw
	var size: Vector3 = def.get("size", Vector3.ONE)
	_steps = float(plan.get("steps", 0.0))
	_show_preview_model(def, size)
	_snap_mark.global_position = last_position + Vector3(0.0, size.y * 0.5 + 0.15, 0.0)
	_snap_mark.visible = str(def.get("role", "")) != "structure"
	_show_bar(def)
	# Mines and wells: how rich the ground is. Players choose the spot by it.
	if def.has("structure") and _finish_line != null:
		var says: String = Fleet.structures.works.says(str(def.structure), last_position)
		if not says.is_empty():
			_finish_line.text += "     " + says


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


## [words, enough] for every material.
func _cost_parts(def: Dictionary) -> Array:
	var kit_id := str(def.get("kit_id", ""))
	if not kit_id.is_empty() and _player != null and _player.get("inventory") != null and _player.inventory.count_def(kit_id) > 0:
		var kit: ItemDef = Items.catalog().get_def(kit_id)
		return [["%s from your bag" % (kit.display_name if kit else kit_id), true]]
	var parts := []
	for cost in Furnishings.costs(def, finish):
		var def_id := str(cost.get("def_id", ""))
		var need := int(cost.get("qty", 0))
		var have := 0
		if _player != null and _player.get("inventory") != null:
			have = _player.inventory.count_def(def_id)
		var item: ItemDef = Items.catalog().get_def(def_id)
		parts.append(["%s  %d / %d" % [item.display_name if item else def_id, have, need], have >= need or _free_build()])
	return parts if not parts.is_empty() else [["Free", true]]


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


## A strip along the bottom: kinds on top, then the piece with its picture and what it costs, then the keys.
func _build_hud() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 18
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -330
	panel.offset_right = 330
	panel.offset_bottom = -12
	panel.offset_top = -12
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UiTheme.glass_panel_style(0.86))
	_layer.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	panel.add_child(column)
	_tabs = HFlowContainer.new()
	_tabs.add_theme_constant_override("h_separation", 4)
	_tabs.add_theme_constant_override("v_separation", 4)
	column.add_child(_tabs)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	_picture = SharpView.new()
	_picture.custom_minimum_size = Vector2(84, 70)
	row.add_child(_picture)
	_light_picture()
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 2)
	row.add_child(words)
	var head := HBoxContainer.new()
	words.add_child(head)
	_name_line = _line(head, 17, UiTheme.TEXT)
	_name_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count = _line(head, 12, UiTheme.MUTED)
	_costs = HBoxContainer.new()
	_costs.add_theme_constant_override("separation", 14)
	words.add_child(_costs)
	_finish_line = _line(words, 12, UiTheme.MUTED)
	_problem = _line(words, 13, UiTheme.OK)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 5)
	column.add_child(keys)
	for pair: Array in [["{attack}", "place"], ["Wheel", "piece"], ["{inventory_drop} {interact}", "kind"], ["{reload}", "turn"], ["{pickup_object}", "finish"], ["{build}", "leave"]]:
		var cap := _line(keys, 11, UiTheme.CYAN)
		cap.text = pair[0]
		var plate := UiTheme.button_style()
		plate.set_border_width_all(1)
		plate.set_content_margin_all(2)
		plate.content_margin_left = 6
		plate.content_margin_right = 6
		cap.add_theme_stylebox_override("normal", plate)
		var word := _line(keys, 12, UiTheme.TEXT)
		word.text = pair[1]
		word.custom_minimum_size.x = word.get_minimum_size().x + 8.0
	_layer.visible = false
	add_child(_layer)


func _line(parent: Node, size: int, color: Color) -> Label:
	var label := Label.new()
	UiTheme.apply_label(label, size, color)
	parent.add_child(label)
	return label


func _light_picture() -> void:
	var view: SubViewport = _picture.view
	_model = Node3D.new()
	view.add_child(_model)
	var camera := Camera3D.new()
	camera.fov = 30.0
	view.add_child(camera)
	camera.position = Vector3(0, 1.15, 2.6)
	camera.basis = Basis.looking_at(-camera.position)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.light_energy = 1.4
	view.add_child(sun)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.6, 0.72, 0.82)
	air.environment.ambient_light_energy = 0.7
	view.add_child(air)


func _show_bar(def: Dictionary) -> void:
	if _name_line == null:
		return
	var cats := categories()
	var at := clampi(category_index, 0, cats.size() - 1)
	var tabs := [cats, at]
	if tabs != _shown_tabs:
		_shown_tabs = tabs
		for child in _tabs.get_children():
			child.free()
		for i in cats.size():
			var tab := _line(_tabs, 12, Color.WHITE if i == at else UiTheme.MUTED)
			tab.text = str(Furnishings.LABELS.get(cats[i], str(cats[i]).capitalize()))
			tab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var plate := UiTheme.primary_style() if i == at else UiTheme.disabled_style()
			plate.set_content_margin_all(3)
			plate.content_margin_left = 8
			plate.content_margin_right = 8
			tab.add_theme_stylebox_override("normal", plate)
	_name_line.text = str(def.get("display_name", "Nothing to build here"))
	_count.text = "%d of %d" % [piece_index + 1, _ids().size()]
	var look := Furnishings.finish(finish)
	_finish_line.text = "Finish: %s, tier %d" % [look.name, look.tier]
	var costs := _cost_parts(def)
	if costs != _shown_costs:
		_shown_costs = costs
		for child in _costs.get_children():
			child.free()
		for part: Array in costs:
			_line(_costs, 13, UiTheme.OK if part[1] else UiTheme.DANGER.lightened(0.25)).text = part[0]
	_problem.text = "Fits here" if last_valid else last_error
	_problem.add_theme_color_override("font_color", UiTheme.OK if last_valid else UiTheme.DANGER.lightened(0.25))
	_show_picture(def)


## The piece itself in the chosen finish, turning slowly.
func _show_picture(def: Dictionary) -> void:
	_model.rotation.y = Time.get_ticks_msec() * 0.0006
	var now := "%s %d" % [str(def.get("id", "")), finish]
	if now == _shown_id or DisplayServer.get_name() == "headless":
		return
	_shown_id = now
	for child in _model.get_children():
		child.free()
	if def.is_empty():
		return
	var size: Vector3 = def.get("size", Vector3.ONE)
	if def.has("structure"):
		var art: Node3D = load("res://scenes/structures/structure_exterior.gd").make_art(_model, str(def.structure))
		art.position.y = -size.y * 0.5
		# The block that goes into the ground.
		(art.get_child(0) as Node3D).visible = false
		FurnitureModels.paint(art, finish)
	elif str(def.get("role", "")) == "decor":
		FurnitureModels.paint(FurnitureModels.show_piece(_model, def), finish)
	else:
		var WorldModels = load("res://game/world_models.gd")
		WorldModels.show_fitted(_model, WorldModels.piece_path(str(def.id)), size, Vector3(0.0, -size.y * 0.5, 0.0), WorldModels.piece_yaw(str(def.id)))
	_model.scale = Vector3.ONE * 1.15 / maxf(0.1, size.length())


func _set_visible(show_preview: bool) -> void:
	if _preview:
		_preview.visible = show_preview
	if _snap_mark:
		_snap_mark.visible = show_preview
	if _layer:
		_layer.visible = show_preview
		_picture.pause(not show_preview)
