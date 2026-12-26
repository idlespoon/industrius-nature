extends "res://scenes/ui/sharp_view.gd"

## What lies behind the main menu: a ship on its way home over a planet at night, small traffic and a few rocks.
## The stars and the planet are drawn by space_backdrop.gdshader, inside the same picture, so that the glow of
## the engines and of the sun behind the planet falls on everything alike.

const Art = preload("res://game/art.gd")
const TRAFFIC := ["Spitfire", "Bob", "Challenger"]
## Where each ship's engines end, as a share of its length: across, up, back, and how wide the fire is.
const NOZZLES := {
	"Pancake": [Vector4(-0.075, 0.10, 0.36, 0.05), Vector4(0.075, 0.10, 0.36, 0.05)],
	"Insurgent": [Vector4(-0.075, 0.10, 0.44, 0.05), Vector4(0.075, 0.10, 0.44, 0.05)],
}

## Settable, so that tests/menu_picture.gd can compare poses.
static var hero := "Insurgent"
static var turn := Vector3(-6, -48, 9)
static var spot := Vector3(6.6, 1.9, 4.0)
static var long := 14.0

var _space: Node3D
var _ship: Node3D
var _fires: Array[Node3D] = []
var _small: Array[Node3D] = []
var _rocks: Array[Node3D] = []
var _camera: Camera3D
var _sky: ColorRect
var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.transparent_bg = false
	var under := CanvasLayer.new()
	under.layer = -1
	view.add_child(under)
	_sky = ColorRect.new()
	_sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sky.material = ShaderMaterial.new()
	_sky.material.shader = load("res://scenes/boot/space_backdrop.gdshader")
	under.add_child(_sky)
	_space = Node3D.new()
	view.add_child(_space)
	_camera = Camera3D.new()
	_camera.fov = 32.0
	view.add_child(_camera)
	# The sun stands behind the planet's right edge, the planet throws a little blue light up from below.
	_sun(Vector3(-14, 142, 0), Color(1.0, 0.86, 0.70), 3.2, true)
	_sun(Vector3(38, -20, 0), Color(0.25, 0.55, 0.85), 0.55, false)
	_sun(Vector3(-35, -30, 0), Color(0.62, 0.74, 0.95), 0.35, false)
	var air := WorldEnvironment.new()
	var look := Environment.new()
	look.background_mode = Environment.BG_CANVAS
	look.background_canvas_max_layer = -1
	look.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	look.ambient_light_color = Color(0.20, 0.30, 0.42)
	look.ambient_light_energy = 0.45
	look.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	look.tonemap_white = 4.0
	look.glow_enabled = true
	look.glow_intensity = 0.55
	look.glow_bloom = 0.02
	look.glow_hdr_threshold = 1.0
	look.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	air.environment = look
	view.add_child(air)
	# Without the art packs there are only stars.
	if ResourceLoader.exists(Art.SHIPS + hero + ".gltf"):
		_ship = _craft(hero, long)
		for at: Vector4 in NOZZLES.get(hero, NOZZLES.Insurgent):
			_fires.append(_fire(_ship, Vector3(at.x, at.y, at.z) * long, at.w * long, Color(0.35, 0.80, 1.0)))
		for i in TRAFFIC.size():
			_small.append(_craft(TRAFFIC[i], 2.0))
			_fire(_small[i], Vector3(0, 0.25, 0.9), 0.22, Color(1.0, 0.62, 0.3))
	for i in 4:
		var path := Art.NATURE + "Rock_Large_%d.gltf" % (i % 3 + 1)
		if ResourceLoader.exists(path):
			_rocks.append(Art.place_sized(_space, path, 0.7 + i % 3 * 0.5))
	resized.connect(_shape)
	_shape()
	_move()


func _shape() -> void:
	(_sky.material as ShaderMaterial).set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))


func _sun(degrees: Vector3, color: Color, energy: float, shadow: bool) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = degrees
	sun.light_color = color
	sun.light_energy = energy
	sun.shadow_enabled = shadow
	sun.directional_shadow_max_distance = 60.0
	view.add_child(sun)


func _craft(model: String, longest: float) -> Node3D:
	var craft := Node3D.new()
	_space.add_child(craft)
	Art.place_sized(craft, Art.SHIPS + model + ".gltf", longest, Vector3.ZERO, 180.0)
	return craft


## A bright core with a long soft tail, seen from any side.
func _fire(craft: Node3D, at: Vector3, wide: float, color: Color) -> Node3D:
	var fire := Node3D.new()
	fire.position = at
	craft.add_child(fire)
	for part: Array in [[0.55, 2.2, 5.0, 0.95], [1.0, 6.5, 1.3, 0.55]]:
		for turned: float in [0.0, 90.0]:
			var flame := MeshInstance3D.new()
			var sheet := QuadMesh.new()
			sheet.size = Vector2(wide * 2.0 * part[0], wide * 2.0 * part[1])
			flame.mesh = sheet
			var paint := ShaderMaterial.new()
			paint.shader = load("res://scenes/boot/engine_glow.gdshader")
			paint.set_shader_parameter("color", color)
			paint.set_shader_parameter("power", part[2])
			paint.set_shader_parameter("alpha", part[3])
			flame.material_override = paint
			flame.basis = Basis(Vector3.BACK, deg_to_rad(turned)) * Basis(Vector3.RIGHT, PI * 0.5)
			flame.position.z = wide * part[1]
			flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fire.add_child(flame)
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.light_energy = 2.5
	lamp.omni_range = wide * 8.0
	lamp.position.z = wide * 0.8
	fire.add_child(lamp)
	return fire


func _process(delta: float) -> void:
	if view.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		return
	_time += delta
	_move()


func _move() -> void:
	_camera.position = Vector3(sin(_time * 0.05) * 1.2, 1.5 + sin(_time * 0.037) * 0.5, 34)
	_camera.look_at(Vector3(0, 0, 0))
	if _ship != null:
		_ship.position = spot + Vector3(sin(_time * 0.07) * 0.5, sin(_time * 0.23) * 0.22, 0)
		_ship.rotation = Vector3(deg_to_rad(turn.x) + sin(_time * 0.19) * 0.015, deg_to_rad(turn.y) + sin(_time * 0.05) * 0.05, deg_to_rad(turn.z) + sin(_time * 0.13) * 0.04)
	for i in _fires.size():
		_fires[i].scale = Vector3(1, 1, 0.94 + 0.06 * sin(_time * 31.0 + i * 2.0) + 0.05 * sin(_time * 7.3 + i))
	for i in _small.size():
		# Each crosses the picture far behind the ship, one after the other.
		var way := fposmod(_time * (0.9 + i * 0.25) + i * 47.0 + 30.0, 140.0) - 70.0
		var turned := 1.0 if i % 2 else -1.0
		_small[i].position = Vector3(way * turned, 11.0 - i * 5.0 + way * 0.04, -34.0 - i * 9.0)
		_small[i].rotation = Vector3(0, -PI * 0.5 * turned, 0.1 * turned)
	for i in _rocks.size():
		_rocks[i].position = Vector3(3.0 + i * 6.5 + sin(_time * 0.03 + i) * 1.5, 9.0 - (i * 37 % 7) * 1.1, -16.0 - i * 6.0)
		_rocks[i].rotation = Vector3(_time * 0.05 + i, _time * 0.04 * (1 + i % 2), i)
