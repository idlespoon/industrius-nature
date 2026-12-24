extends SubViewportContainer

const CharacterVisual = preload("res://scenes/player/character_visual.gd")

var _host: Node3D


func _ready() -> void:
	stretch = true
	custom_minimum_size = Vector2(140, 160)
	var viewport := SubViewport.new()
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
	camera.position = Vector3(0, 1.15, 2.6)
	viewport.add_child(camera)
	camera.look_at(Vector3(0, 0.95, 0))
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 30, 0)
	viewport.add_child(light)


func show_appearance(model_id: String, tone_id: String, hair_id: String) -> void:
	if _host == null:
		return
	var anim := CharacterVisual.rebuild(_host, model_id, tone_id, hair_id)
	if anim:
		CharacterVisual.play_locomotion(anim, 0)
