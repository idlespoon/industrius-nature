extends SceneTree

## Films a real player in a small window and lays the frames side by side, to look for sliding feet, pops and odd poses.
##   godot --path . --resolution 640x640 --fixed-fps 60 -s tests/film.gd -- <folder> [part of a shot's name ...]
## Each shot becomes one picture. VIEW=front or VIEW=back looks from there, EVERY=2 takes every second step of the game.

const Movement = preload("res://net/movement.gd")
const BodyMotion = preload("res://scenes/player/body_motion.gd")
const Climbing = preload("res://scenes/player/climbing.gd")
const CharacterVisual = preload("res://scenes/player/character_visual.gd")
const CELL := 300
const COLUMNS := 7

var _world: Node3D
var _p: CharacterBody3D
var _camera := Camera3D.new()
var _view := OS.get_environment("VIEW")

## Name, start, frames before the first picture, frames between pictures, pictures, and what the player does:
## each entry holds from its frame on. Keys: wish, gait, pace, jump, hold, guard, held, act.
var SHOTS := [
	["stand", Vector3(0, 0, 0), 60, 20, 7, [{"at": 0}]],
	["stroll", Vector3(0, 0, 0), 90, 5, 14, [{"at": 0, "wish": Vector2(0, -0.6), "gait": 0}]],
	["walk_fastest", Vector3(0, 0, 0), 90, 4, 14, [{"at": 0, "wish": Vector2(0, -1), "gait": 0}]],
	["jog", Vector3(0, 0, 0), 90, 4, 14, [{"at": 0, "wish": Vector2(0, -1), "gait": 1}]],
	["sprint", Vector3(0, 0, 0), 90, 3, 14, [{"at": 0, "wish": Vector2(0, -1), "gait": 2}]],
	["start", Vector3(0, 0, 0), 30, 4, 14, [{"at": 0}, {"at": 32, "wish": Vector2(0, -1), "gait": 1}]],
	["stop", Vector3(0, 0, 0), 90, 4, 21, [{"at": 0, "wish": Vector2(0, -1), "gait": 2}, {"at": 94}]],
	["turn", Vector3(0, 0, 0), 90, 4, 21, [{"at": 0, "wish": Vector2(0, -1), "gait": 1}, {"at": 94, "wish": Vector2(0, 1), "gait": 1}]],
	["slope_up", Vector3(40, 0, -6), 100, 5, 14, [{"at": 0, "wish": Vector2(0, -0.7), "gait": 0}]],
	["slope_down", Vector3(40, 6.0, -25), 60, 5, 14, [{"at": 0, "wish": Vector2(0, 0.7), "gait": 0}]],
	["stairs_up", Vector3(60, 0, 0), 95, 4, 21, [{"at": 0, "wish": Vector2(0, -0.7), "gait": 0}]],
	["blade_stand", Vector3(0, 0, 0), 80, 14, 7, [{"at": 0, "guard": true, "held": "iron_blade"}]],
	["blade_strafe", Vector3(0, 0, 0), 90, 4, 14, [{"at": 0, "guard": true, "held": "iron_blade", "wish": Vector2(1, 0), "gait": 1}]],
	["blade_strafe_front", Vector3(0, 0, 0), 20, 4, 14, [{"at": 0, "guard": true, "held": "iron_blade", "wish": Vector2(1, 0), "gait": 1}]],
	["blade_slow", Vector3(0, 0, 0), 20, 5, 14, [{"at": 0, "guard": true, "held": "iron_blade", "wish": Vector2(0.5, 0), "gait": 0}]],
	["rifle_back", Vector3(0, 0, 0), 90, 5, 14, [{"at": 0, "guard": true, "held": "hunting_rifle", "wish": Vector2(0, 1), "gait": 1}]],
	["roll", Vector3(0, 0, 0), 60, 4, 21, [{"at": 0, "wish": Vector2(0, -1), "gait": 1}, {"at": 64, "act": 2, "wish": Vector2(0, -1), "gait": 1}]],
	["step", Vector3(0, 0, 0), 60, 3, 14, [{"at": 0, "guard": true, "held": "iron_blade"}, {"at": 62, "act": 1, "guard": true, "held": "iron_blade"}]],
	["step_front", Vector3(0, 0, 0), 60, 3, 14, [{"at": 0, "guard": true, "held": "iron_blade"}, {"at": 62, "act": 1, "guard": true, "held": "iron_blade"}]],
	["jump", Vector3(0, 0, 0), 60, 4, 21, [{"at": 0, "wish": Vector2(0, -1), "gait": 1}, {"at": 64, "wish": Vector2(0, -1), "gait": 1, "jump": true, "hold": true}]],
	["hard_land", Vector3(0, 7, 0), 40, 4, 21, [{"at": 0}]],
	["mantle", Vector3(-20, 0, 3), 24, 4, 28, [{"at": 0, "wish": Vector2(0, -1), "gait": 1}, {"at": 26, "wish": Vector2(0, -1), "gait": 1, "jump": true}, {"at": 90}]],
	["mantle_low", Vector3(-30, 0, 3), 10, 4, 21, [{"at": 0, "wish": Vector2(0, -0.6), "gait": 0}, {"at": 44, "wish": Vector2(0, -0.6), "gait": 0, "jump": true}, {"at": 90}]],
	["vault", Vector3(-40, 0, 5), 40, 4, 21, [{"at": 0, "wish": Vector2(0, -1), "gait": 1}, {"at": 48, "wish": Vector2(0, -1), "gait": 1, "jump": true}]],
	["ladder_up", Vector3(-50, 0, 1.6), 5, 7, 35, [{"at": 0, "wish": Vector2(0, -0.6), "gait": 0}]],
	["ladder_down", Vector3(-50, 3.6, -0.6), 5, 7, 28, [{"at": 0, "wish": Vector2(0, 0.6), "gait": 0}]],
]


func _initialize() -> void:
	_run.call_deferred()


func _box(at: Vector3, size: Vector3, turn := Vector3.ZERO, color := Color(0.42, 0.45, 0.5)) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	(mesh.mesh as BoxMesh).size = size
	var paint := ShaderMaterial.new()
	paint.shader = _grid
	paint.set_shader_parameter("base", color)
	mesh.material_override = paint
	body.add_child(mesh)
	body.position = at
	body.rotation = turn
	_world.add_child(body)


var _grid := Shader.new()


func _build() -> void:
	_grid.code = "shader_type spatial; uniform vec3 base; varying vec3 w; void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; } void fragment(){ vec3 f = abs(fract(w * 2.0 + 0.001) - 0.5); float l = step(0.485, max(max(f.x, f.z), 0.0)); ALBEDO = mix(base, base * 0.55, l); ROUGHNESS = 0.9; }"
	_box(Vector3(0, -0.5, 0), Vector3(400, 1, 400))
	_box(Vector3(40, 0, -10), Vector3(6, 1, 40), Vector3(deg_to_rad(20), 0, 0))
	for i in 14:
		_box(Vector3(60, 0.1 + i * 0.2 - 2.5, -3 - i * 0.4), Vector3(3, 5, 0.4), Vector3.ZERO, Color(0.5, 0.47, 0.42))
	_box(Vector3(-20, 0.9, -2), Vector3(3, 1.8, 4))
	_box(Vector3(-30, 0.45, -2), Vector3(3, 0.9, 4))
	_box(Vector3(-40, 0.45, 0), Vector3(3, 0.9, 0.5))
	_box(Vector3(-50, 1.8, -1.8), Vector3(3, 3.6, 3.4))
	Climbing.add_ladder(_world, "Ladder", Vector3(-50, 0, -0.03), 0.0, 3.6)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.7, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.4
	_world.add_child(sun)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color(0.72, 0.78, 0.85)
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.7, 0.75, 0.85)
	air.environment.ambient_light_energy = 0.7
	_world.add_child(air)


func _run() -> void:
	BodyMotion.force = true
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	_build()
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	for shot: Array in SHOTS:
		var wanted := args.size() < 2
		for i in range(1, args.size()):
			wanted = wanted or args[i] == shot[0] or (args[i].ends_with("*") and str(shot[0]).begins_with(args[i].trim_suffix("*")))
		if wanted:
			await _film(shot, args[0])
	quit()


func _film(shot: Array, folder: String) -> void:
	if _p != null:
		_p.queue_free()
		await process_frame
	_p = load("res://scenes/player/player.tscn").instantiate()
	_p.owner_peer_id = 4
	if OS.has_environment("BODY"):
		_p.model_id = OS.get_environment("BODY")
		_p.hair_id = "female_ponytail" if "female" in _p.model_id else "male_buzzed"
	_p.gear_look = OS.get_environment("GEAR")
	_p.combat_flags = 512 if OS.has_environment("HELD") else 0 # an energy blade is lit
	_world.add_child(_p)
	_world.add_child(_camera) if _camera.get_parent() == null else null
	_p.global_position = shot[1] + Vector3.UP * 0.05
	_p._yaw = 0.0
	_p.get_node("Visual").rotation.y = 0.0
	_p._motion.acted.connect(func(kind: int) -> void: print("  act %d at %s" % [kind, _p.global_position.snappedf(0.01)]))
	_camera.fov = 22.0
	_camera.make_current()
	var every: int = int(OS.get_environment("EVERY")) if OS.has_environment("EVERY") else shot[3]
	var count: int = shot[4]
	var rows := ceili(float(count) / COLUMNS)
	var sheet := Image.create(CELL * COLUMNS, CELL * rows, false, Image.FORMAT_RGB8)
	var frame := 0
	var taken := 0
	var next := 0
	var now := {}
	while taken < count:
		while next < shot[5].size() and int(shot[5][next].at) <= frame:
			now = shot[5][next]
			next += 1
			if now.has("act"):
				var way := Vector3(now.get("wish", Vector2(1, 0)).x, 0, now.get("wish", Vector2.ZERO).y)
				_p._motion._begin(now.act, way.normalized(), float(_p._motion.DODGES[now.act].time))
			if now.get("jump", false):
				_p._jump = true
		var item := OS.get_environment("HELD") if OS.has_environment("HELD") else str(now.get("held", ""))
		# The server part of the player keeps putting its own equipment back.
		if not item.is_empty() and (_p._shown_held != item or _p.held_def != item):
			_p.held_def = item
			_p._refresh_held_visual()
		if not OS.get_environment("GEAR").is_empty(): # the server part keeps putting its own back
			_p.gear_look = OS.get_environment("GEAR")
			_p.combat_flags |= 512 if OS.has_environment("HELD") else 0
		_p._health.current = _p._health.max_health
		if OS.has_environment("GEAR") and _p.gear_look != OS.get_environment("GEAR"):
			_p.gear_look = OS.get_environment("GEAR")
			load("res://scenes/player/gear_visual.gd").apply(_p, _p.gear_look)
		_p._wish = now.get("wish", Vector2.ZERO)
		_p._gait = now.get("gait", 1)
		_p._sprint = _p._gait == 2
		_p._jump_held = now.get("hold", false)
		_p._motion._ready_left = 99.0 if now.get("guard", false) else 0.0
		_p._motion.reach(0.0)
		await process_frame
		if OS.has_environment("TRACE") and frame >= int(shot[2]):
			_trace(frame)
		var at := _p.global_position + Vector3.UP * 0.95
		var from := Vector3(-6.2, 0.35, 0.0)
		if _view == "front":
			from = Vector3(-1.0, 0.5, -6.1)
		elif _view == "back":
			from = Vector3(-1.6, 0.8, 6.0)
		_camera.look_at_from_position(at + from, at)
		if frame >= int(shot[2]) and (frame - int(shot[2])) % every == 0:
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			var side := mini(picture.get_width(), picture.get_height())
			picture = picture.get_region(Rect2i((picture.get_width() - side) / 2, (picture.get_height() - side) / 2, side, side))
			picture.resize(CELL, CELL, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(picture, Rect2i(0, 0, CELL, CELL), Vector2i(taken % COLUMNS * CELL, taken / COLUMNS * CELL))
			taken += 1
		frame += 1
	sheet.save_png("%s/%s%s%s.png" % [folder, OS.get_environment("BODY").left(9) + OS.get_environment("HELD"), shot[0], "_" + _view if not _view.is_empty() else ""])
	print("filmed %s" % shot[0])


## TRACE=1 prints how high the feet end up above the ground in every step, and what put them there.
func _trace(frame: int) -> void:
	var skeleton := _p.find_child("Skeleton3D", true, false) as Skeleton3D
	var body: Node = null
	for one in skeleton.get_children():
		if one.get_script() == BodyMotion:
			body = one
	var tree := CharacterVisual._tree(_p._anim) as AnimationTree
	var lows: Array = tree.get_meta("lows", []) if tree != null else []
	var feet: Array = body.get_meta("final", [Vector3.ZERO, Vector3.ZERO]) if body != null else [Vector3.ZERO, Vector3.ZERO]
	var ground := _p.global_position.y
	print("  trace %3d y %.2f feet %.3f %.3f shift %.3f low %.3f of %d (%.3f) on %.2f drop %.3f knees %.3f speed %.1f busy %s act %.2f loco %s" % [
		frame, ground, feet[0].y - ground, feet[1].y - ground, _p.get_node("Visual").position.y, lows.min() if not lows.is_empty() else 0.0, lows.size(),
		lows[0] if not lows.is_empty() else 0.0, body._on, body._drop, body._knees, body.speed, body.busy, _p._motion.rolled(), "%s whole %s ankle %s" % [_p.get("locomotion"), CharacterVisual._whole_body(tree), tree.get_meta("gait", -1)]])
