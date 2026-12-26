extends SceneTree

## Draws an icon for every weapon, supply and armor piece from its own model.
## Run with a window: Godot --path . --position 40,40 --resolution 200x120 -s res://tools/arms/make_icons.gd

const OUT := "res://assets/scifi_runtime/icons/arms"
const CELL := 96

var _view: SubViewport
var _stage: Node3D
var _camera: Camera3D
var Arsenal: GDScript
var Gear: GDScript
var Visual: GDScript


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	Arsenal = load("res://game/combat/arsenal.gd")
	Gear = load("res://scenes/player/gear_visual.gd")
	Visual = load("res://scenes/player/character_visual.gd")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_8X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_stage = Node3D.new()
	_view.add_child(_stage)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_view.add_child(_camera)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.75, 0.82, 0.9)
	world.environment.ambient_light_energy = 0.75
	_view.add_child(world)
	for turn: Vector3 in [Vector3(-40, 35, 0), Vector3(-20, -140, 0)]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = turn
		sun.light_energy = 1.6 if turn.y > 0 else 0.9
		_view.add_child(sun)
	var count := 0
	var all: Array = Arsenal.item_dicts()
	for old: String in Arsenal.LOOKS:
		var def: ItemDef = load("res://items/items.gd").catalog().get_def(old)
		if def != null:
			all.append({"id": old, "width": def.width, "height": def.height})
	for data: Dictionary in all:
		var id := str(data.id)
		for child in _stage.get_children():
			child.free()
		_view.size = Vector2i(int(data.width), int(data.height)) * CELL
		var info: Dictionary = Arsenal.armor_info(id)
		if info.is_empty():
			_show_model(id, data)
		else:
			await _show_armor(info)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var image := _view.get_texture().get_image()
		image.save_png(ProjectSettings.globalize_path(OUT.path_join(id + ".png")))
		if image.get_used_rect().get_area() < 400:
			print("BLANK ICON ", id)
		else:
			count += 1
	print("ICONS with a picture: %d of %d" % [count, all.size()])
	quit()


func _frame(box: AABB, turn: Basis) -> void:
	var low := Vector3.INF
	var high := -Vector3.INF
	for i in 8:
		var p := turn.inverse() * box.get_endpoint(i)
		low = low.min(p)
		high = high.max(p)
	var size := high - low
	var aspect := float(_view.size.x) / _view.size.y
	_camera.size = maxf(size.y, size.x / aspect) * 1.12
	_camera.near = 0.01
	_camera.far = 60.0
	_camera.transform = Transform3D(turn, turn * ((low + high) * 0.5) + turn.z * 20.0)


func _show_model(id: String, data: Dictionary) -> void:
	var model: Node3D = load(Arsenal.model_path(id)).instantiate()
	_stage.add_child(model)
	if str(Arsenal.look(id).get("kind", "")) == "blade" and int(data.width) == 1:
		# Blades are so thin that they vanish at icon size.
		model.scale = Vector3(2.4, 1.0, 2.4)
	var box := AABB()
	var first := true
	for node in model.find_children("*", "MeshInstance3D", true, false) + ([model] if model is MeshInstance3D else []):
		var inst := node as MeshInstance3D
		if inst.mesh == null or not inst.visible:
			continue
		var part: AABB = inst.global_transform * inst.get_aabb()
		box = part if first else box.merge(part)
		first = false
	var kind := str(Arsenal.look(id).get("kind", ""))
	var turn := Basis.IDENTITY
	if kind == "gun":
		turn = Basis.from_euler(Vector3(deg_to_rad(-8), deg_to_rad(-12), 0))
	elif kind == "blade":
		turn = Basis.from_euler(Vector3(0, deg_to_rad(90 if int(data.width) > 1 else 0), 0))
	else:
		turn = Basis.from_euler(Vector3(deg_to_rad(-22), deg_to_rad(35), 0))
	_frame(box, turn)


func _show_armor(info: Dictionary) -> void:
	var host := Node3D.new()
	var visual := Node3D.new()
	visual.name = "Visual"
	host.add_child(visual)
	_stage.add_child(host)
	Visual.rebuild(host, "regular_male", "dark", "none", "player")
	var look := PackedStringArray()
	for slot: String in Arsenal.SLOTS:
		look.append(str(info.set) if slot == info.slot else "")
	Gear.apply(host, ",".join(look))
	var skeleton: Skeleton3D = host.find_child("Skeleton3D", true, false)
	await create_timer(0.15).timeout
	for player in host.find_children("*", "AnimationPlayer", true, false):
		player.active = false
	await process_frame
	await process_frame
	for node in host.find_children("*", "VisualInstance3D", true, false):
		var path := str(skeleton.get_path_to(node))
		var keep: bool = path.contains("GearHelmet") if info.slot == "head" else path.begins_with("Gear_" + str(info.slot)) or (info.slot == "chest" and path.begins_with("Gear_upperarm"))
		(node as VisualInstance3D).visible = keep
	var at := func(bone: String) -> Vector3: return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
	var box := AABB()
	match str(info.slot):
		"head":
			box = AABB(at.call("Head"), Vector3.ZERO).grow(0.17)
			box.position.y += 0.09
		"chest":
			box = AABB(at.call("spine_01"), Vector3.ZERO).expand(at.call("neck_01")).grow(0.06)
			box = box.expand(at.call("upperarm_l") + Vector3(signf(at.call("upperarm_l").x) * 0.17, 0, 0)).expand(at.call("upperarm_r") + Vector3(signf(at.call("upperarm_r").x) * 0.17, 0, 0))
		"arms":
			box = AABB(at.call("lowerarm_l"), Vector3.ZERO).expand(at.call("hand_l") + (at.call("hand_l") - at.call("lowerarm_l")).normalized() * 0.16).grow(0.05)
		"legs":
			box = AABB(at.call("thigh_l"), Vector3.ZERO).expand(at.call("foot_r")).grow(0.1)
			box.position.y += 0.02

	_frame(box, Basis.from_euler(Vector3(deg_to_rad(-6), deg_to_rad(204 if info.slot != "arms" else 180), 0)))
