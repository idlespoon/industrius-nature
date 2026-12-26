extends SceneTree

## Pictures of Saffra as a player sees it, in one process without a server. Needs a window, and a fixed frame rate:
## godot --path . --fixed-fps 30 --resolution 1600x900 -s res://tests/saffra_film.gd -- <folder> <part...>
## Parts: views (stills from the places), drive_<vehicle> (every third frame of a fast drive along a track),
## side_<vehicle> (every second frame seen from beside it, starting, turning and stopping: feet, wheels, the driver).

const VIEWS := {
	"pads": [Vector3(30, 7, 66), Vector3(-10, 3, -30)],
	"halfway": [Vector3(2, 2.2, -8), Vector3(0, 3, -40)],
	"eye_road": [Vector3(90, 1.8, -230), Vector3(330, 6, -420)],
	"windbreak": [Vector3(505, 6, -590), Vector3(560, 14, -640)],
	"saltglass": [Vector3(-770, 5, -490), Vector3(-822, 6, -552)],
	"longshadow": [Vector3(-1095, 5, 690), Vector3(-1130, 9, 640)],
	"ferrys_end": [Vector3(215, 6, 1440), Vector3(180, 5, 1380)],
	"red_antenna": [Vector3(1260, 6, 570), Vector3(1310, 32, 520)],
	"far_gate": [Vector3(330, 5, -1485), Vector3(330, 14, -1556)],
	"high": [Vector3(0, 380, 200), Vector3(-700, 0, -900)],
	"low_air": [Vector3(400, 60, 300), Vector3(1310, 40, 520)],
	"ground": [Vector3(-450, 1.7, -250), Vector3(-520, 0.5, -300)],
	"to_rim": [Vector3(-1500, 30, 600), Vector3(-1900, 40, 700)],
}

var _out := ""
var _world: Node3D
var _site: Node3D
var _player: Node3D


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_world = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(_world)
	current_scene = _world
	_site = _world.sites.saffra
	_player = load("res://scenes/player/player.tscn").instantiate()
	_player.name = "1"
	_player.owner_peer_id = 1
	_player.character_id = "film"
	_player.position = _on(0, 50, 0.3)
	_world.get_node("Players").add_child(_player)
	for _i in 60:
		await process_frame
	for node in _player.find_children("*", "", true, false):
		if "_asked_class" in node:
			node._asked_class = true
			if node.panel:
				node.panel.visible = false
	for part in args.slice(1):
		if part == "views":
			await _views()
		elif part.begins_with("drive_"):
			await _drive(part.trim_prefix("drive_"))
		elif part.begins_with("side_"):
			await _side(part.trim_prefix("side_"))
	quit()


func _on(x: float, z: float, up: float) -> Vector3:
	return _site.position + Vector3(x, _site.height(x, z) + up, z)


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_out.path_join(label + ".jpg"), 0.9)


func _views() -> void:
	var camera := Camera3D.new()
	camera.far = 9000.0
	camera.fov = 65.0
	_world.add_child(camera)
	for layer in root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	for label: String in VIEWS:
		var from: Vector3 = VIEWS[label][0]
		var to: Vector3 = VIEWS[label][1]
		_player.global_position = _on(from.x, from.z, 0.3)
		_player.visible = false
		camera.look_at_from_position(_on(from.x, from.z, from.y), _on(to.x, to.z, to.y))
		camera.make_current()
		for _i in 150:
			await process_frame
			OS.delay_msec(12) # worker threads need real time, not frames
		camera.make_current()
		await process_frame
		await _shot("view_" + label)
		print("%s: %d draws, %d triangles, %.1f ms" % [label, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	camera.queue_free()
	_player.visible = true


## Seen from beside, on open ground near Halfway: two seconds still, walking on, a turn, jets or boost, a stop.
func _side(kind: String) -> void:
	var vehicles := root.get_node("Vehicles")
	var from := Vector2(120, 90)
	_player.global_position = _on(from.x, from.y, 1.0)
	for _i in 60:
		await process_frame
		OS.delay_msec(20)
	var craft: Node3D = vehicles.spawn_vehicle(kind, _on(from.x, from.y, 0.8), -PI * 0.5)
	_player.global_position = craft.global_position
	if not vehicles.server_enter(craft, 1):
		print("nobody at the wheel")
	var camera := Camera3D.new()
	camera.far = 9000.0
	camera.fov = 45.0
	_world.add_child(camera)
	var body: Vector3 = craft.def.body
	var away := maxf(body.length() * 1.7, 6.0)
	for i in 300:
		var ahead := 0.0 if i < 40 or i > 235 else 1.0
		_steer(craft, Vector4(1.0 if i > 120 and i < 160 else 0.0, ahead, 1.0 if i > 185 and i < 215 else 0.0, 1.0 if i > 90 and i < 120 else 0.0))
		camera.look_at_from_position(_over(craft.global_position + Vector3(away * 0.35, body.y * 0.55, away)), craft.global_position + Vector3(0, body.y * 0.45, 0))
		camera.make_current()
		await process_frame
		if i % 2 == 0:
			await _shot("side_%s_%03d" % [kind, i])
	vehicles.server_leave(1, true)
	vehicles.remove_vehicle(craft)
	camera.queue_free()


## The camera never goes under a hill.
func _over(eye: Vector3) -> Vector3:
	eye.y = maxf(eye.y, _site.position.y + _site.height(eye.x - _site.position.x, eye.z - _site.position.z) + 0.8)
	return eye


## Without a server nobody sends the keys, so they go straight in.
func _steer(craft: Node3D, keys: Vector4) -> void:
	craft.server_input(craft._seq, Vector3(keys.x, keys.y, keys.z), keys.w > 0.5)


## Follows a track, as fast as the vehicle goes, by looking 25 m along it.
func _drive(kind: String) -> void:
	var vehicles := root.get_node("Vehicles")
	var road: Array = _site._plan.tracks[0]
	var from: Vector2 = road[1]
	var yaw := atan2(-(road[2].x - from.x), -(road[2].y - from.y))
	_player.global_position = _on(from.x, from.y, 1.0)
	for _i in 60:
		await process_frame
		OS.delay_msec(20)
	var craft: Node3D = vehicles.spawn_vehicle(kind, _on(from.x, from.y, 0.8), yaw)
	_player.global_position = craft.global_position
	if not vehicles.server_enter(craft, 1):
		print("nobody at the wheel")
	_player.visible = true
	# The player's own camera only follows a vehicle in a game with a server, so this one takes its place.
	var camera := Camera3D.new()
	camera.far = 9000.0
	camera.fov = 70.0
	_world.add_child(camera)
	var behind := yaw
	var flies: bool = craft.def.drive == "flyer"
	var goal := 2
	for i in 540:
		var here := Vector2(craft.global_position.x - _site.position.x, craft.global_position.z - _site.position.z)
		if here.distance_to(road[goal]) < 30.0 and goal < road.size() - 1:
			goal += 1
		var way: Vector2 = road[goal] - here
		var off := wrapf(craft.yaw - atan2(-way.x, -way.y), -PI, PI)
		_steer(craft, Vector4(clampf(off * 2.2, -1, 1), 1.0, clampf((_site.position.y + _site.height(here.x, here.y) + 28.0 - craft.global_position.y) * 0.1, -1, 1) if flies else 0.0, 1.0 if i > 120 else 0.0))
		behind = lerp_angle(behind, craft.yaw, 0.12)
		var length := float(craft.def.camera)
		var eye: Vector3 = craft.global_position + Vector3(sin(behind) * length, length * 0.38, cos(behind) * length)
		camera.look_at_from_position(_over(eye), craft.global_position + Vector3.UP * float((craft.def.body as Vector3).y) * 0.8)
		camera.make_current()
		await process_frame
		if i % 3 == 0:
			await _shot("%s_%03d" % [kind, i])
	print("%s: %.0f m/s at the end, %d late tiles" % [kind, craft.velocity.length(), _site.waits.size()])
	vehicles.server_leave(1, true)
	vehicles.remove_vehicle(craft)
