extends SubViewportContainer

const CharacterVisual = preload("res://scenes/player/character_visual.gd")
const GearVisual = preload("res://scenes/player/gear_visual.gd")

const WHOLE := Vector3(0.0, 0.93, 3.35)
const FACE := Vector3(0.0, 1.55, 1.25)

## What the figure wears, as in player.gear_look, and whose coverall it is.
var wears := ",,,"
var who := ""

var _viewport: SubViewport
var _host: Node3D
var _camera: Camera3D
var _near := 0.0 # 0 the whole body, 1 the face
var _want := 0.0
var _shown := []
var _head := 1.6


func _init() -> void:
	custom_minimum_size = Vector2(140, 160)


func _ready() -> void:
	var viewport := SubViewport.new()
	_viewport = viewport
	viewport.name = "PreviewViewport"
	viewport.size = Vector2i(180, 220)
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.own_world_3d = true
	stretch = true
	add_child(viewport)
	_host = Node3D.new()
	_host.name = "PreviewHost"
	# Characters face away from this camera by default.
	_host.rotation.y = PI - 0.35
	var visual := Node3D.new()
	visual.name = "Visual"
	_host.add_child(visual)
	viewport.add_child(_host)
	_camera = Camera3D.new()
	_camera.fov = 33.0
	viewport.add_child(_camera)
	_frame()
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 30, 0)
	light.light_energy = 1.3
	viewport.add_child(light)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 205, 0)
	rim.light_color = Color(0.36, 0.86, 0.96)
	rim.light_energy = 2.2
	viewport.add_child(rim)
	var fill := WorldEnvironment.new()
	fill.environment = Environment.new()
	fill.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	fill.environment.ambient_light_color = Color(0.55, 0.65, 0.75)
	fill.environment.ambient_light_energy = 0.5
	viewport.add_child(fill)


func _process(delta: float) -> void:
	if absf(_near - _want) > 0.001:
		_near = lerpf(_near, _want, 1.0 - exp(-7.0 * delta))
		_frame()


func _frame() -> void:
	var face := Vector3(FACE.x, _head, FACE.z)
	_camera.position = WHOLE.lerp(face, _near)


## A new body is shown from head to toe, new hair or skin from close by.
func show_appearance(model_id: String, tone_id: String, hair_id: String) -> void:
	if _host == null:
		return
	if not _shown.is_empty() and _shown != [model_id, tone_id, hair_id]:
		_want = 0.0 if _shown[0] != model_id else 1.0
	_shown = [model_id, tone_id, hair_id]
	var anim := CharacterVisual.rebuild(_host, model_id, tone_id, hair_id)
	GearVisual.apply(_host, wears, who)
	var skeleton := _host.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton != null and skeleton.find_bone("Head") >= 0:
		_head = (_host.global_transform.affine_inverse() * skeleton.global_transform * skeleton.get_bone_global_rest(skeleton.find_bone("Head"))).origin.y + 0.05
		_frame()
	if anim:
		CharacterVisual.play_locomotion(anim, 0)


## Starts over with the whole body.
func whole() -> void:
	_shown = []
	_want = 0.0


## Dragging turns the character around, the wheel goes nearer.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_host.rotation.y += event.relative.x * 0.012
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_want = clampf(_want + (0.34 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.34), 0.0, 1.0)
		accept_event()


## Keeps showing the last picture, without drawing new ones.
func pause(stopped: bool) -> void:
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED if stopped else SubViewport.UPDATE_ALWAYS
