extends Node3D

## What a vehicle looks and sounds like. Not made on a dedicated server.

const Catalog = preload("res://game/vehicle_catalog.gd")
const PAINT = preload("res://scenes/vehicles/vehicle_paint.gdshader")
const GLOW := {"ground": Color(0.35, 0.85, 1.0), "sky": Color(0.45, 0.7, 1.0), "water": Color(0.3, 1.0, 0.85)}

var _vehicle: Node3D
var _model: Node3D
var _wheels: Array[Node3D] = []
var _engine: AudioStreamPlayer3D
var _once: AudioStreamPlayer3D
var _lamps: Array[SpotLight3D] = []
var _jets: Array[MeshInstance3D] = []
var _spray: CPUParticles3D
var _smoke: CPUParticles3D
var _roll := 0.0
var _bob := randf() * 10.0
var _was_occupied := false


func build(vehicle: Node3D) -> void:
	_vehicle = vehicle
	var def: Dictionary = vehicle.def
	var path := Catalog.model_path(vehicle.kind)
	var body: Vector3 = def.body
	if path.is_empty():
		var stand_in := MeshInstance3D.new()
		stand_in.mesh = BoxMesh.new()
		(stand_in.mesh as BoxMesh).size = body
		stand_in.position.y = body.y * 0.5
		_model = stand_in
		add_child(_model)
	else:
		_model = Node3D.new()
		add_child(_model)
		var art := (load(path) as PackedScene).instantiate() as Node3D
		_model.add_child(art)
		art.rotation_degrees.y = float(def.turn_model)
		var box := bounds(art, _model)
		var scale_by := float(def.length) / maxf(0.01, box.size.z)
		art.scale = Vector3.ONE * scale_by
		var center := box.get_center() * scale_by
		art.position = Vector3(-center.x, -box.position.y * scale_by, -center.z) + art.position * 0.0
		for part in art.find_children("*heel*", "Node3D", true, false):
			if str(def.drive) == "wheels":
				_wheels.append(part)
	_model.position.y = -float(def.ride)
	var glow: Color = GLOW[str(def.domain)]
	for side: float in [-1.0, 1.0]:
		var lamp := SpotLight3D.new()
		lamp.position = Vector3(side * body.x * 0.3, body.y * 0.45, -body.z * 0.5)
		lamp.rotation_degrees.x = -8.0
		lamp.light_color = Color(0.85, 0.95, 1.0)
		lamp.light_energy = 5.0
		lamp.spot_range = 38.0
		lamp.spot_angle = 32.0
		lamp.visible = false
		add_child(lamp)
		_lamps.append(lamp)
		if not str(def.drive) in ["wheels", "legs"]:
			_jets.append(_jet(Vector3(side * body.x * 0.22, body.y * 0.45, body.z * 0.5), glow, body.x * 0.1))
	_spray = _particles(Color(0.85, 0.95, 1.0, 0.5) if str(def.domain) != Catalog.GROUND else Color(0.62, 0.54, 0.44, 0.35), 40)
	_spray.position = Vector3(0, 0.15, body.z * 0.45)
	_smoke = _particles(Color(0.12, 0.12, 0.13, 0.75), 24)
	_smoke.direction = Vector3.UP
	_smoke.gravity = Vector3(0, 1.5, 0)
	_smoke.position.y = body.y * 0.7
	_engine = _voice(str(def.sound), true)
	_once = _voice("", false)


func repaint(finish: Dictionary) -> void:
	paint(_model, finish)


## Gives a model a finish, see PAINTS in game/vehicle_tuning.gd. The first finish is the model's own.
static func paint(model: Node, finish: Dictionary) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var plain := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if plain == null or plain.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			if int(finish.price) == 0:
				mesh.set_surface_override_material(i, null)
				continue
			var coat := ShaderMaterial.new()
			coat.shader = PAINT
			coat.set_shader_parameter("color_map", plain.albedo_texture)
			coat.set_shader_parameter("color", plain.albedo_color)
			coat.set_shader_parameter("use_vertex_color", plain.vertex_color_use_as_albedo)
			if plain.emission_enabled:
				var dark := plain.emission_texture != null and plain.emission.get_luminance() < 0.01
				coat.set_shader_parameter("glow_map", plain.emission_texture)
				coat.set_shader_parameter("glow", Color.WHITE if dark else plain.emission)
				coat.set_shader_parameter("glow_energy", plain.emission_energy_multiplier)
			coat.set_shader_parameter("paint", finish.tint)
			coat.set_shader_parameter("metal", finish.shine[0] if finish.has("shine") else 0.1)
			coat.set_shader_parameter("rough", finish.shine[1] if finish.has("shine") else 0.5)
			mesh.set_surface_override_material(i, coat)


## The outline of everything drawn under a node, in the space of another node above it.
static func bounds(node: Node3D, space: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
		var step := Transform3D.IDENTITY
		var walk: Node = mesh
		while walk != space and walk is Node3D:
			step = (walk as Node3D).transform * step
			walk = walk.get_parent()
		var box := step * mesh.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


func _jet(at: Vector3, color: Color, radius: float) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = radius
	cone.height = 1.0
	mesh.mesh = cone
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.albedo_color = Color(color, 0.75)
	mesh.material_override = paint
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.rotation_degrees.x = 90.0
	mesh.position = at
	mesh.visible = false
	add_child(mesh)
	return mesh


func _particles(color: Color, amount: int) -> CPUParticles3D:
	var dots := CPUParticles3D.new()
	dots.amount = amount
	dots.lifetime = 0.9
	dots.local_coords = false
	dots.emitting = false
	dots.direction = Vector3(0, 0.6, 1)
	dots.spread = 35.0
	dots.initial_velocity_min = 1.5
	dots.initial_velocity_max = 4.0
	dots.gravity = Vector3(0, -5, 0)
	dots.scale_amount_min = 0.5
	dots.scale_amount_max = 1.3
	var puff := QuadMesh.new()
	puff.size = Vector2(0.5, 0.5)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.vertex_color_use_as_albedo = true
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color.WHITE)
	soft.gradient.set_color(1, Color(1, 1, 1, 0))
	paint.albedo_texture = soft
	puff.material = paint
	dots.mesh = puff
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color, 0.0))
	dots.color_ramp = fade
	dots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dots)
	return dots


func _voice(file: String, looping: bool) -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.unit_size = 7.0
	voice.max_distance = 120.0
	voice.volume_db = -16.0
	add_child(voice)
	if not file.is_empty():
		voice.stream = _sound(file, looping)
	return voice


func _sound(file: String, looping: bool) -> AudioStream:
	var path := Catalog.SOUND + file
	if not ResourceLoader.exists(path):
		return null
	var stream := (load(path) as AudioStream).duplicate()
	if stream is AudioStreamOggVorbis:
		stream.loop = looping
	return stream


func _level() -> float:
	return linear_to_db(maxf(0.0001, Session.sfx_volume))


func _play(file: String, gain: float) -> void:
	_once.stream = _sound(file, false)
	_once.volume_db = gain + _level()
	_once.play()


## Called after seats, hull or wreck state changed.
func state_changed(hurt: bool) -> void:
	var occupied: bool = _vehicle.occupied()
	if _vehicle.is_wrecked() and not _smoke.emitting:
		_play("lowFrequency_explosion_000.ogg", 0.0)
	elif hurt:
		_play("impactMetal_001.ogg", -6.0)
	elif occupied != _was_occupied:
		_play("doorClose_001.ogg" if occupied else "doorOpen_001.ogg", -10.0)
	_was_occupied = occupied
	_smoke.emitting = _vehicle.is_wrecked() or float(_vehicle.hull) < float(_vehicle.def.hull) * 0.3
	for lamp in _lamps:
		lamp.visible = occupied


func _process(delta: float) -> void:
	if _vehicle == null:
		return
	var def: Dictionary = _vehicle.def
	var drive := str(def.drive)
	var running: bool = _vehicle.driver() != 0
	var flat := Vector2(_vehicle.velocity.x, _vehicle.velocity.z).length()
	var pace := clampf(flat / float(def.top), 0.0, 1.5)
	_bob += delta
	if drive in ["hover", "boat"] or (drive == "flyer" and not _vehicle.grounded):
		_model.position.y = -float(def.ride) + sin(_bob * 1.7) * 0.06
		_model.rotation.x = sin(_bob * 1.3) * 0.012 + (0.05 * pace if drive == "boat" else 0.0)
	_roll += _vehicle.speed() * delta / 0.8
	for wheel in _wheels:
		wheel.rotation.x = -_roll if float(def.turn_model) < 90.0 else _roll
	if running and not _engine.playing and _engine.stream:
		_engine.play()
	elif not running and _engine.playing:
		_engine.stop()
	_engine.pitch_scale = lerpf(_engine.pitch_scale, 0.75 + pace * 0.75, 1.0 - exp(-5.0 * delta))
	_engine.volume_db = -17.0 + 7.0 * clampf(pace, 0.0, 1.0) + _level()
	var push := maxf(0.15, float(_vehicle.input.y)) * (1.6 if _vehicle.boost else 1.0)
	for jet in _jets:
		jet.visible = running
		var reach := lerpf(jet.scale.y, push * 2.2 * randf_range(0.85, 1.15), 1.0 - exp(-12.0 * delta))
		jet.scale = Vector3(1.0, reach, 1.0)
		jet.position.z = float((def.body as Vector3).z) * 0.5 + reach * 0.5
	var on_water: bool = drive == "boat" or (drive == "hover")
	_spray.emitting = flat > 5.0 and _vehicle.grounded and drive != "sub" and (drive != "flyer") and (on_water or drive == "wheels")
