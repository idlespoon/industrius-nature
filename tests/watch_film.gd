extends SceneTree

## FILM=<folder> WATCH=1 CLIENT=climb_client tools/arms/steps.sh: a second player with a small window follows the first one
## and films each roll and each climb the way another player sees them. One picture per movement, about 20 frames a second.

const Motion = preload("res://scenes/player/motion.gd")
const Look = preload("res://scenes/player/character_visual.gd")
const CELL := 300
const COLUMNS := 7
const AIR := 100
const NAMES := {AIR: "jump", Motion.STEP: "step", Motion.HARD_LAND: "hard_land", Motion.ROLL: "roll", Motion.MANTLE: "mantle", Motion.VAULT: "vault"}


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	_run()


func _run() -> void:
	var other: CharacterBody3D = null
	while other == null:
		await create_timer(0.2).timeout
		for node in get_nodes_in_group("player"):
			if not node.is_local_owner():
				other = node
	var camera := Camera3D.new()
	camera.fov = 26.0
	current_scene.add_child(camera)
	var folder := OS.get_environment("FILM")
	DirAccess.make_dir_recursive_absolute(folder)
	# Set right before the picture is drawn: only then the player stands where this computer shows them.
	RenderingServer.frame_pre_draw.connect(func() -> void:
		if is_instance_valid(other) and is_instance_valid(camera):
			var at := other.global_position + Vector3.UP * 0.95
			camera.look_at_from_position(at + (other.get_node("Visual") as Node3D).global_basis.x.normalized() * 5.2 + Vector3.UP * 0.35, at))
	var soles := [INF]
	var skeleton: Skeleton3D = null
	var shots: Array[Image] = []
	var kind := 0
	var count := 0
	var after := 0
	var last := 0
	var high := 0.0
	while is_instance_valid(other):
		await process_frame
		if not is_instance_valid(other):
			break
		if skeleton == null or not is_instance_valid(skeleton):
			skeleton = other.find_child("Skeleton3D", true, false)
			if skeleton != null:
				skeleton.skeleton_updated.connect(func() -> void: soles[0] = Look.mesh_min_y(other) - other.global_position.y)
		camera.make_current()
		# The class page and everything else on the screen is in the way.
		for page: Node in root.find_children("*", "CanvasLayer", true, false):
			(page as CanvasLayer).visible = false
		for page: Node in root.find_children("*", "Control", true, false):
			if not page.get_parent() is Control:
				(page as Control).modulate.a = 0.0
		var act := int(other._motion.shown()[0])
		if act == Motion.NONE and int(other._motion.posture()) == 2 and absf(other.global_position.y - high) < 30.0:
			act = AIR
		high = other.global_position.y
		if NAMES.has(act) and act != kind and kind == 0:
			kind = act
			after = 0
		if kind == 0:
			continue
		var now := Time.get_ticks_msec()
		if now - last >= 45:
			last = now
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			var edge := mini(picture.get_width(), picture.get_height())
			picture = picture.get_region(Rect2i((picture.get_width() - edge) / 2, (picture.get_height() - edge) / 2, edge, edge))
			picture.resize(CELL, CELL, Image.INTERPOLATE_BILINEAR)
			shots.append(picture)
			if OS.has_environment("TRACE"):
				var body := other.get_node("Visual") as Node3D
				print("WATCH   %d ms act %d place %s body %s soles %.2f frame %.0f ms share %.2f high %.2f knees %.2f" % [now, act, other.global_position.snappedf(0.01), body.global_position.snappedf(0.01), soles[0], root.get_process_delta_time() * 1000.0, other._motion.climbed(), float(other._motion.plan.get("high", -1.0)), _knees(skeleton)])
			after += int(act != kind)
		if after >= 12 or shots.size() >= 35:
			var sheet := Image.create(CELL * COLUMNS, CELL * ceili(shots.size() / float(COLUMNS)), false, Image.FORMAT_RGB8)
			for i in shots.size():
				sheet.blit_rect(shots[i], Rect2i(0, 0, CELL, CELL), Vector2i(i % COLUMNS, i / COLUMNS) * CELL)
			count += 1
			sheet.save_png("%s/%02d_%s.png" % [folder, count, NAMES[kind]])
			print("WATCH filmed %s, %d frames" % [NAMES[kind], shots.size()])
			shots.clear()
			kind = 0
	quit()


func _knees(skeleton: Skeleton3D) -> float:
	var layer := skeleton.find_child("BodyMotion", false, false) if skeleton != null else null
	return layer._knees if layer != null else 0.0
