extends Node

## Time of day and weather for testing, set from the admin console. Worlds with a day and a night of their own get
## the hour through day.gd. Elsewhere, and for the weather, this only changes how the outside looks: it takes what
## the place set up and turns it darker, redder or wetter.

const Day = preload("res://scenes/places/day.gd")

const FOG := {"fog": 0.035, "rain": 0.008, "storm": 0.014, "snow": 0.012}
const DARK := {"fog": 0.8, "rain": 0.6, "storm": 0.35, "snow": 0.8}

var hour := -1.0 # below zero: leave it alone
var weather := ""
var _view: Node # the space view this was applied to
var _place := ""
var _air: Environment
var _was := {} # what the place itself set
var _put := {} # what was set here, to notice when the place changes its light
var _fall: CPUParticles3D


func _ready() -> void:
	process_priority = 100 # after the space view, which sets the light of each place
	multiplayer.connected_to_server.connect(_ask)
	set_process(DisplayServer.get_name() != "headless")


func _ask() -> void:
	ask_for_sky.rpc_id(1)


func change(next_hour: float, next_weather: String) -> void:
	_turn_to(next_hour, next_weather)
	show_sky.rpc(hour, weather)


@rpc("any_peer", "reliable", "call_remote")
func ask_for_sky() -> void:
	if multiplayer.is_server():
		show_sky.rpc_id(multiplayer.get_remote_sender_id(), hour, weather)


@rpc("authority", "reliable", "call_remote")
func show_sky(next_hour: float, next_weather: String) -> void:
	_turn_to(next_hour, next_weather)


func _turn_to(next_hour: float, next_weather: String) -> void:
	hour = next_hour
	weather = next_weather
	Day.forced = hour


func _process(_delta: float) -> void:
	var view: Node = Fleet.world.get_node_or_null("SpaceView") if is_instance_valid(Fleet.world) else null
	var on := view != null and (hour >= 0.0 or not weather.is_empty()) and not str(view.place).is_empty() and str(view.place) != "ship"
	if _was.is_empty() and not on:
		return
	# Another place, or nothing to do any more: give back what was changed before.
	if not on or view != _view or str(view.place) != _place:
		_give_back(view)
		if not on:
			return
		_view = view
		_place = str(view.place)
		_air = view._environment.environment
		_put = {}
	# Some worlds change their light all the time. Whatever is not as it was left here is theirs.
	var now := _read(view)
	for key: String in now:
		if not _put.has(key) or now[key] != _put[key]:
			_was[key] = now[key]
	_paint(view)
	_put = _read(view)


func _read(view: Node) -> Dictionary:
	var sun: DirectionalLight3D = view._sun
	return {
		"basis": sun.basis, "color": sun.light_color, "energy": sun.light_energy,
		"ambient": _air.ambient_light_energy, "sky": _air.background_energy_multiplier,
		"fog": _air.fog_enabled, "fog_color": _air.fog_light_color, "density": _air.fog_density, "fog_sky": _air.fog_sky_affect,
	}


func _give_back(view: Node) -> void:
	if _was.is_empty():
		return
	_air.ambient_light_energy = _was.ambient
	_air.background_energy_multiplier = _was.sky
	_air.fog_enabled = _was.fog
	_air.fog_light_color = _was.fog_color
	_air.fog_density = _was.density
	_air.fog_sky_affect = _was.fog_sky
	# After a change of place the sun already belongs to the new one.
	if view != null and view == _view and str(view.place) == _place:
		var sun: DirectionalLight3D = view._sun
		sun.basis = _was.basis
		sun.light_color = _was.color
		sun.light_energy = _was.energy
	_was = {}
	_put = {} # or the next change here would only remember a part of what was
	if is_instance_valid(_fall):
		_fall.queue_free()
	_fall = null


func _paint(view: Node) -> void:
	var sun: DirectionalLight3D = view._sun
	var light := 1.0
	var warm := 0.0
	if hour >= 0.0 and not Day.LOOKS.has(_place):
		# Up at six, highest at noon, down at eighteen, and a pale moon the other half.
		var height := sin((hour - 6.0) / 12.0 * PI)
		light = clampf(height * 2.5 + 0.35, 0.0, 1.0)
		warm = clampf(1.0 - absf(height) * 3.0, 0.0, 1.0)
		var turn := (hour - 6.0) / 12.0 * PI if height >= 0.0 else fposmod(hour - 18.0, 24.0) / 12.0 * PI
		var from := Vector3(cos(turn), maxf(0.12, sin(turn)), 0.35).normalized()
		sun.basis = Basis.looking_at(-from, Vector3.UP)
	var dim := float(DARK.get(weather, 1.0))
	sun.light_energy = maxf(0.35, float(_was.energy) * light) * dim
	sun.light_color = (_was.color as Color).lerp(Color(1.0, 0.55, 0.28), warm * 0.7).lerp(Color(0.6, 0.72, 1.0), (1.0 - light) * 0.8)
	_air.ambient_light_energy = float(_was.ambient) * lerpf(0.65, 1.0, light) * lerpf(1.0, dim, 0.5)
	_air.background_energy_multiplier = float(_was.sky) * lerpf(0.25, 1.0, light) * dim
	if FOG.has(weather):
		_air.fog_enabled = true
		_air.fog_light_color = Color(0.62, 0.67, 0.72) * lerpf(0.2, 1.0, light) * dim
		_air.fog_density = float(FOG[weather])
		_air.fog_sky_affect = 0.85
	else:
		_air.fog_enabled = _was.fog
		_air.fog_light_color = (_was.fog_color as Color) * lerpf(0.15, 1.0, light)
		_air.fog_sky_affect = _was.fog_sky
	_rain(view)


func _rain(view: Node) -> void:
	var camera := view.get_viewport().get_camera_3d()
	if not weather in ["rain", "storm", "snow"] or camera == null:
		if is_instance_valid(_fall):
			_fall.queue_free()
			_fall = null
		return
	if not is_instance_valid(_fall) or str(_fall.get_meta("weather")) != weather:
		if is_instance_valid(_fall):
			_fall.queue_free()
		_fall = _make_fall()
		view.add_child(_fall)
	_fall.global_position = camera.global_position + Vector3.UP * 9.0
	# None under a roof.
	var up := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position + Vector3.UP * 25.0, 1)
	_fall.visible = (view as Node3D).get_world_3d().direct_space_state.intersect_ray(up).is_empty()


func _make_fall() -> CPUParticles3D:
	var snow := weather == "snow"
	var out := CPUParticles3D.new()
	out.set_meta("weather", weather)
	out.amount = {"rain": 700, "storm": 1300, "snow": 700}[weather]
	out.lifetime = 6.0 if snow else 0.9
	out.preprocess = out.lifetime
	out.local_coords = false
	out.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	out.emission_box_extents = Vector3(16, 1, 16)
	out.direction = Vector3(0.35 if weather == "storm" else 0.08, -1, 0)
	out.spread = 12.0 if snow else 2.0
	out.gravity = Vector3.ZERO
	out.initial_velocity_min = 2.0 if snow else 18.0
	out.initial_velocity_max = 3.0 if snow else 23.0
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var drop := BoxMesh.new()
	drop.size = Vector3(0.035, 0.035, 0.035) if snow else Vector3(0.012, 0.5, 0.012)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = Color(0.95, 0.97, 1.0, 0.8) if snow else Color(0.7, 0.8, 0.9, 0.3)
	drop.material = paint
	out.mesh = drop
	return out
