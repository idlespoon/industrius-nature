extends SubViewportContainer

## What drifts behind the main menu: a ship on its way, small traffic and a few rocks. The stars and the
## planet behind it are drawn by space_backdrop.gdshader.

const Art = preload("res://game/art.gd")
const TRAFFIC := ["Spitfire", "Bob", "Pancake"]

var _viewport: SubViewport
var _space: Node3D
var _ship: Node3D
var _small: Array[Node3D] = []
var _rocks: Array[Node3D] = []
var _camera: Camera3D
var _time := 0.0


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_space = Node3D.new()
	_viewport.add_child(_space)
	_camera = Camera3D.new()
	_camera.fov = 40.0
	_camera.position = Vector3(0, 1.5, 30)
	_viewport.add_child(_camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-28, 62, 0)
	sun.light_color = Color(1.0, 0.94, 0.86)
	sun.light_energy = 1.7
	_viewport.add_child(sun)
	var glow := DirectionalLight3D.new()
	glow.rotation_degrees = Vector3(55, -40, 0)
	glow.light_color = Color(0.35, 0.75, 1.0)
	glow.light_energy = 0.7
	_viewport.add_child(glow)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.30, 0.42, 0.55)
	air.environment.ambient_light_energy = 0.55
	_viewport.add_child(air)
	# Without the art packs there are only stars.
	if ResourceLoader.exists(Art.SHIPS + "Dispatcher.gltf"):
		_ship = _craft("Dispatcher", 13.0)
		_ship.rotation_degrees = Vector3(4, 118, 0)
		for i in TRAFFIC.size():
			_small.append(_craft(TRAFFIC[i], 2.2))
	for i in 5:
		var path := Art.NATURE + "Rock_Large_%d.gltf" % (i % 3 + 1)
		if ResourceLoader.exists(path):
			_rocks.append(Art.place_sized(_space, path, 1.0 + i % 3 * 0.8))
	_move()


func _craft(model: String, longest: float) -> Node3D:
	var craft := Node3D.new()
	_space.add_child(craft)
	Art.place_sized(craft, Art.SHIPS + model + ".gltf", longest, Vector3.ZERO, 180.0)
	return craft


func _process(delta: float) -> void:
	if _viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		return
	_time += delta
	_move()


func _move() -> void:
	_camera.position = Vector3(sin(_time * 0.05) * 1.6, 1.5 + sin(_time * 0.037) * 0.6, 30)
	_camera.look_at(Vector3(0, 0, 0))
	if _ship != null:
		_ship.position = Vector3(8.0 + sin(_time * 0.07) * 0.8, 0.6 + sin(_time * 0.23) * 0.35, 0)
		_ship.rotation = Vector3(deg_to_rad(4.0) + sin(_time * 0.19) * 0.02, deg_to_rad(118.0) + sin(_time * 0.05) * 0.08, sin(_time * 0.13) * 0.05)
	for i in _small.size():
		# Each crosses the picture far behind the ship, one after the other.
		var way := fposmod(_time * (0.9 + i * 0.25) + i * 47.0, 140.0) - 70.0
		var turned := 1.0 if i % 2 else -1.0
		_small[i].position = Vector3(way * turned, 9.0 - i * 4.5 + way * 0.04, -34.0 - i * 9.0)
		_small[i].rotation = Vector3(0, -PI * 0.5 * turned, 0.1 * turned)
	for i in _rocks.size():
		_rocks[i].position = Vector3(-15.0 + i * 9.5 + sin(_time * 0.03 + i) * 1.5, -6.0 + (i * 37 % 7) * 1.9, -12.0 - i * 4.0)
		_rocks[i].rotation = Vector3(_time * 0.05 + i, _time * 0.04 * (1 + i % 2), i)


## Keeps showing the last picture, without drawing new ones.
func pause(stopped: bool) -> void:
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED if stopped else SubViewport.UPDATE_ALWAYS
