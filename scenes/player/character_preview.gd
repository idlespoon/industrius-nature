extends SubViewportContainer

const CharacterVisual = preload("res://scenes/player/character_visual.gd")

var _viewport: SubViewport
var _host: Node3D


func _ready() -> void:
	stretch = true
	custom_minimum_size = Vector2(140, 160)
	var viewport := SubViewport.new()
	_viewport = viewport
	viewport.name = "PreviewViewport"
	viewport.size = Vector2i(180, 220)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.own_world_3d = true
	add_child(viewport)
	_host = Node3D.new()
	_host.name = "PreviewHost"
	# Characters face away from this camera by default.
	_host.rotation.y = PI
	var visual := Node3D.new()
	visual.name = "Visual"
	_host.add_child(visual)
	viewport.add_child(_host)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 1.15, 3.6)
	camera.fov = 33.0
	viewport.add_child(camera)
	camera.look_at(Vector3(0, 0.94, 0))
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


func show_appearance(model_id: String, tone_id: String, hair_id: String) -> void:
	if _host == null:
		return
	var anim := CharacterVisual.rebuild(_host, model_id, tone_id, hair_id)
	if anim:
		CharacterVisual.play_locomotion(anim, 0)


## Dragging turns the character around.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_host.rotation.y += event.relative.x * 0.012


## Keeps showing the last picture, without drawing new ones.
func pause(stopped: bool) -> void:
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED if stopped else SubViewport.UPDATE_ALWAYS
