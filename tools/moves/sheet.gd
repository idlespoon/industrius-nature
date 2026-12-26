extends SceneTree

## Draws clips as stick figures, from the side and from the front, without a window.
##   godot --headless --path . -s tools/moves/sheet.gd -- <picture.png> <clip> <clip> ...

const Catalog = preload("res://game/character_catalog.gd")
const Registry = preload("res://game/animation_registry.gd")
const STEPS := 7
const CELL := Vector2i(150, 170)
const SCALE := 78.0


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var body: Node = load(Catalog.model_path("regular_male")).instantiate()
	root.add_child(body)
	var skeleton := body.find_child("Skeleton3D", true, false) as Skeleton3D
	var player := AnimationPlayer.new()
	body.add_child(player)
	var library := AnimationLibrary.new()
	player.add_animation_library("", library)
	var picture := Image.create(CELL.x * STEPS * 2, CELL.y * (args.size() - 1), false, Image.FORMAT_RGB8)
	picture.fill(Color(0.1, 0.11, 0.13))
	for row in args.size() - 1:
		var clip := _clip(args[row + 1])
		for track in clip.get_track_count():
			clip.track_set_path(track, NodePath("%s:%s" % [body.get_path_to(skeleton), str(clip.track_get_path(track)).get_slice(":", 1)]))
		library.add_animation("c%d" % row, clip)
		player.play("c%d" % row)
		var lowest := INF
		for step in STEPS:
			player.seek(clip.length * step / STEPS, true)
			for view in 2:
				var corner := Vector2(CELL.x * (step + view * STEPS) + CELL.x * 0.5, CELL.y * (row + 1) - 14)
				_line(picture, corner + Vector2(-60, 0), corner + Vector2(60, 0), Color(0.3, 0.3, 0.3))
				for i in skeleton.get_bone_count():
					var up := skeleton.get_bone_parent(i)
					if up < 1:
						continue
					var title := skeleton.get_bone_name(i)
					var ends := [skeleton.get_bone_global_pose(up).origin, skeleton.get_bone_global_pose(i).origin]
					lowest = minf(lowest, ends[1].y)
					var flat := ends.map(func(p: Vector3) -> Vector2: return corner + Vector2(p.z if view == 0 else -p.x, -p.y) * SCALE)
					var color := Color(0.4, 0.75, 1.0) if title.ends_with("_l") else (Color(1.0, 0.6, 0.3) if title.ends_with("_r") else Color.WHITE)
					_line(picture, flat[0], flat[1], color)
		if "Ladder" in args[row + 1]:
			for share in [0.0, 0.999]:
				player.seek(clip.length * share, true)
				var out := ""
				for bone in ["pelvis", "hand_l", "hand_r", "middle_01_l", "middle_01_r", "ball_l", "ball_r"]:
					var at := skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
					out += "%s %.2f %.2f  " % [bone, at.y, at.z]
				print("   ", out)
		print("%d %s %.2f s, lowest point %.2f" % [row, args[row + 1], clip.length, lowest])
	picture.save_png(args[0])
	quit()


## A baked clip, or one of the older ones.
func _clip(title: String) -> Animation:
	var at := "res://assets/scifi_runtime/moves/%s.res" % title
	if ResourceLoader.exists(at):
		return load(at).duplicate()
	for id in Registry.ENTRIES:
		if Registry.ENTRIES[id].clip == title:
			var from: Node = load(Registry.PATHS[Registry.ENTRIES[id].source]).instantiate()
			var found: Animation = (from.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer).get_animation(title).duplicate()
			from.free()
			return found
	return null


func _line(picture: Image, from: Vector2, to: Vector2, color: Color) -> void:
	var count := maxi(1, ceili(from.distance_to(to)))
	for i in count + 1:
		var at := Vector2i(from.lerp(to, float(i) / count))
		if at.x >= 0 and at.y >= 0 and at.x < picture.get_width() and at.y < picture.get_height():
			picture.set_pixelv(at, color)
