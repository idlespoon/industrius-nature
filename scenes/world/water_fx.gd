extends Node3D

## Everything that happens on and under water, drawn by each computer for itself: rings, splashes, bubbles, wakes,
## sounds and the muffled world below. It watches where players, creatures and vehicles are against the surface,
## so nothing is sent over the network. Water starts it; without water in the world it does not exist.

const Water = preload("res://game/water.gd")
const Waves = preload("res://scenes/world/water_waves.gd")
const REACH := 90.0 # nothing is drawn farther away than this
const STAMPS := 384
const SPLASHES := 14
const BUBBLES := 6
const VOICES := 8
const RATE := 22050
const SWIMMERS := 8 # the sea knows this many, see water.gdshader

static var one: Node3D
## A test without a window sets this.
static var force := false
static var _paints: Array[ShaderMaterial] = []
static var _ripples: Texture2D

var _marks: MultiMesh
var _mark := 0
var _ends := PackedFloat32Array()
var _sweep := 0
var _splashes: Array[CPUParticles3D] = []
var _bubbles: Array[CPUParticles3D] = []
var _voices: Array[AudioStreamPlayer3D] = []
var _next := {"splash": 0, "bubble": 0, "voice": 0}
var _sounds := {}
var _seen := {} # instance id -> what it was doing
var _look := 0.0
var _cleared := false
var _under := false
var _veil: MeshInstance3D
var _motes: CPUParticles3D
var _hum: AudioStreamPlayer
var _surf: AudioStreamPlayer
var _muffle: AudioEffectLowPassFilter
## For tests: how often each thing happened.
var count := {"stamp": 0, "splash": 0, "bubble": 0, "sound": 0}


static func start(tree: SceneTree) -> void:
	if is_instance_valid(one) or (DisplayServer.get_name() == "headless" and not force):
		return
	one = new()
	one.name = "WaterFx"
	tree.root.add_child.call_deferred(one)


## Keeps the clock of a water material running. All water shares one texture of ripples.
static func follow(paint: ShaderMaterial, ripples: Texture2D = null) -> void:
	if ripples != null:
		_ripples = ripples
	elif _ripples == null:
		var waves := NoiseTexture2D.new()
		waves.seamless = true
		waves.as_normal_map = true
		waves.bump_strength = 5.0
		var swell := FastNoiseLite.new()
		swell.frequency = 0.018
		load("res://game/late_noise.gd").fill(waves, swell)
		_ripples = waves
	paint.set_shader_parameter("ripples", _ripples)
	_paints.append(paint)


## A round sheet, fine in the middle and coarse at the edge.
static func sheet(reach: float) -> ArrayMesh:
	var points := PackedVector3Array([Vector3.ZERO])
	var faces := PackedInt32Array()
	var spokes := 72
	var r := 0.9
	var step := 0.9
	var ring := 0
	while true:
		for i in spokes:
			var way := Vector2.from_angle(TAU * i / spokes) * r
			points.append(Vector3(way.x, 0, way.y))
		for i in spokes:
			var a := 1 + ring * spokes + i
			var b := 1 + ring * spokes + (i + 1) % spokes
			if ring == 0:
				faces.append_array([0, a, b])
			else:
				faces.append_array([a - spokes, a, b, a - spokes, b, b - spokes])
		ring += 1
		if r >= reach:
			break
		step *= 1.11
		r = minf(reach, r + step)
	var up := PackedVector3Array()
	up.resize(points.size())
	up.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = up
	arrays[Mesh.ARRAY_INDEX] = faces
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.custom_aabb = AABB(Vector3(-reach, -1, -reach), Vector3(reach * 2.0, 2, reach * 2.0))
	return out


# --- for others to call --------------------------------------------------------------------------

## Something fast went from one point to another. It splashes where it breaks the surface.
static func shot(from: Vector3, to: Vector3) -> void:
	if not is_instance_valid(one) or not one.is_inside_tree() or not one._near(to, 160.0):
		return
	var wet := Water.seen(one.get_tree(), to)
	if is_nan(wet) or (from.y - wet) * (to.y - wet) >= 0.0:
		return
	var at := from.lerp(to, (wet - from.y) / (to.y - from.y))
	one.splash(at, 0.55)


static func blast(at: Vector3, radius: float) -> void:
	if not is_instance_valid(one) or not one.is_inside_tree() or not one._near(at, 160.0):
		return
	var wet := Water.seen(one.get_tree(), at)
	if not is_nan(wet) and absf(at.y - wet) < radius:
		one.splash(Vector3(at.x, wet, at.z), clampf(radius * 0.6, 1.0, 2.6))


## A blade that is swung low over water, or in it.
static func swing(player: Node3D) -> void:
	if not is_instance_valid(one) or not one.is_inside_tree() or not one._near(player.global_position, REACH):
		return
	var visual := player.get_node_or_null("Visual") as Node3D
	var way := -(visual if visual else player).global_basis.z
	var at := player.global_position + Vector3(way.x, 0.0, way.z).normalized() * 1.2
	var wet := Water.seen(one.get_tree(), at)
	if not is_nan(wet) and wet - at.y > 0.3 and wet - at.y < 1.6:
		one.splash(Vector3(at.x, wet, at.z), 0.6)


## The camera went below the surface or came up again.
static func dip(under: bool, surface: float) -> void:
	if is_instance_valid(one) and one.is_inside_tree():
		one._dip(under, surface)


# --- setting up ----------------------------------------------------------------------------------

func _ready() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://scenes/world/water_ring.gdshader")
	paint.render_priority = 1
	follow(paint)
	var quad := PlaneMesh.new()
	quad.size = Vector2(2, 2)
	quad.subdivide_width = 3
	quad.subdivide_depth = 3
	quad.material = paint
	_marks = MultiMesh.new()
	_marks.transform_format = MultiMesh.TRANSFORM_3D
	_marks.use_colors = true
	_marks.use_custom_data = true
	_marks.mesh = quad
	_marks.instance_count = STAMPS
	_ends.resize(STAMPS)
	for i in STAMPS:
		_marks.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO))
		_marks.set_instance_custom_data(i, Color(0, 0.01, 0, 0))
	var drawn := MultiMeshInstance3D.new()
	drawn.multimesh = _marks
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drawn.custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)
	add_child(drawn)
	for i in SPLASHES:
		_splashes.append(_drops())
	for i in BUBBLES:
		_bubbles.append(_air())
	_motes = _air()
	_motes.one_shot = false
	_motes.amount = 40
	_motes.explosiveness = 0.0
	_motes.lifetime = 5.0
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.emission_box_extents = Vector3(9, 5, 9)
	_motes.gravity = Vector3(0, 0.05, 0)
	_motes.initial_velocity_max = 0.15
	_motes.scale_amount_min = 0.15
	_motes.scale_amount_max = 0.4
	_veil = MeshInstance3D.new()
	var whole := QuadMesh.new()
	whole.size = Vector2(2, 2)
	var light := ShaderMaterial.new()
	light.shader = load("res://scenes/world/underwater.gdshader")
	light.render_priority = 2
	follow(light)
	whole.material = light
	_veil.mesh = whole
	_veil.custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)
	_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_veil.visible = false
	add_child(_veil)
	_make_sounds()


func _exit_tree() -> void:
	_dip(false, 0.0)
	if one == self:
		one = null


static func _dot() -> GradientTexture2D:
	var soft := GradientTexture2D.new()
	soft.width = 32
	soft.height = 32
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color.WHITE)
	soft.gradient.set_color(1, Color(1, 1, 1, 0))
	return soft


func _cloud(amount: int, size: float, color: Color) -> CPUParticles3D:
	var dots := CPUParticles3D.new()
	dots.amount = amount
	dots.emitting = false
	dots.one_shot = true
	dots.local_coords = false
	dots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE * size
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.vertex_color_use_as_albedo = true
	paint.albedo_texture = _dot()
	paint.render_priority = 1
	puff.material = paint
	dots.mesh = puff
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color, 0.0))
	dots.color_ramp = fade
	add_child(dots)
	return dots


func _drops() -> CPUParticles3D:
	var dots := _cloud(26, 0.16, Color(0.88, 0.97, 1.0, 0.85))
	dots.explosiveness = 0.92
	dots.lifetime = 0.8
	dots.direction = Vector3.UP
	dots.spread = 38.0
	dots.gravity = Vector3(0, -9.8, 0)
	dots.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	return dots


func _air() -> CPUParticles3D:
	var dots := _cloud(9, 0.09, Color(0.8, 1.0, 1.0, 0.6))
	dots.explosiveness = 0.5
	dots.lifetime = 1.5
	dots.direction = Vector3.UP
	dots.spread = 60.0
	dots.gravity = Vector3(0, 1.1, 0)
	dots.initial_velocity_min = 0.1
	dots.initial_velocity_max = 0.5
	dots.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dots.emission_sphere_radius = 0.18
	return dots


# --- drawing -------------------------------------------------------------------------------------

func _near(at: Vector3, reach: float) -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera != null and camera.global_position.distance_squared_to(at) < reach * reach


## A ring, or a patch of foam, that grows from one size to another and fades.
func stamp(at: Vector3, from: float, to: float, life: float, strength: float, foam := false, sea := true) -> void:
	count.stamp += 1
	_marks.set_instance_transform(_mark, Transform3D(Basis(Vector3.UP, randf() * TAU), at))
	_marks.set_instance_custom_data(_mark, Color(fmod(Waves.clock, 64.0), life, strength, 1.0 if foam else 0.0))
	_marks.set_instance_color(_mark, Color(from, to, 1.0 if sea else 0.0, randf()))
	_ends[_mark] = Waves.clock + life
	_mark = (_mark + 1) % STAMPS


## size: 0.3 is a step, 1 a body, 2.5 a vehicle.
func splash(at: Vector3, size: float, sea := true) -> void:
	count.splash += 1
	var dots := _splashes[_next.splash]
	_next.splash = (int(_next.splash) + 1) % SPLASHES
	dots.global_position = at
	dots.emission_sphere_radius = 0.15 * size
	dots.initial_velocity_min = 1.2 * sqrt(size)
	dots.initial_velocity_max = 4.6 * sqrt(size)
	dots.scale_amount_min = 0.5 * sqrt(size)
	dots.scale_amount_max = 1.7 * sqrt(size)
	dots.restart()
	stamp(at, 0.15 * size, 1.9 * size, 0.9 + 0.5 * size, 0.8, false, sea)
	if size > 0.5:
		stamp(at, 0.3 * size, 1.2 * size, 1.4 + size * 0.5, 0.9, true, sea)
	sound("big" if size > 0.8 else "small", at, clampf(-16.0 + size * 7.0, -14.0, 0.0))


func bubbles(at: Vector3, room: float) -> void:
	count.bubble += 1
	var dots := _bubbles[_next.bubble]
	_next.bubble = (int(_next.bubble) + 1) % BUBBLES
	dots.global_position = at
	# They are gone before they reach the surface.
	dots.lifetime = clampf(sqrt(maxf(room, 0.1) * 1.6), 0.4, 2.4)
	dots.restart()


func _process(delta: float) -> void:
	Waves.clock = fmod(Waves.clock + delta, 6400.0)
	for paint in _paints:
		paint.set_shader_parameter("clock", Waves.clock)
	for i in 12:
		_sweep = (_sweep + 1) % STAMPS
		if _ends[_sweep] > 0.0 and _ends[_sweep] < Waves.clock:
			_ends[_sweep] = 0.0
			_marks.set_instance_custom_data(_sweep, Color(0, 0.01, 0, 0))
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	if _under:
		_motes.global_position = camera.global_position
	_hear(camera, delta)
	_look -= delta
	if _look > 0.0:
		return
	var step := 0.05 - _look
	_look = 0.05
	var here := {}
	var bodies: Array[Vector4] = []
	for group: String in ["player", "enemy", "vehicle"]:
		for body in get_tree().get_nodes_in_group(group):
			if body is Node3D and camera.global_position.distance_squared_to(body.global_position) < REACH * REACH:
				here[body.get_instance_id()] = _watch(body, group, step)
				if group != "vehicle" and bodies.size() < SWIMMERS and float(here[body.get_instance_id()].depth) > 0.4:
					bodies.append(Vector4(body.global_position.x, body.global_position.y + 0.9, body.global_position.z, 1.7))
	_seen = here
	_clear(bodies)


## Tells the sea who is in it.
func _clear(bodies: Array[Vector4]) -> void:
	if bodies.is_empty() and not _cleared:
		return
	_cleared = not bodies.is_empty()
	while bodies.size() < SWIMMERS:
		bodies.append(Vector4.ZERO)
	for paint in _paints:
		paint.set_shader_parameter("swimmers", PackedVector4Array(bodies))


func _watch(body: Node3D, group: String, step: float) -> Dictionary:
	var at := body.global_position
	var was: Dictionary = _seen.get(body.get_instance_id(), {})
	var now := {"at": at, "gone": float(was.get("gone", 0.0)), "wait": float(was.get("wait", 0.0)) - step, "stroke": int(was.get("stroke", 0)), "depth": -INF}
	var move: Vector3 = at - was.at if was.has("at") else Vector3.ZERO
	if group == "player" and is_instance_valid(body.get("riding")):
		return now
	var sea := Water.surface(get_tree(), at)
	var wet := sea if not is_nan(sea) else Water.seen(get_tree(), at)
	if is_nan(wet):
		return now
	now.depth = wet - at.y
	# Somebody who was moved by the server did not swim here.
	if was.is_empty() or move.length() > 8.0:
		return now
	var line := Vector3(at.x, wet, at.z)
	if not is_nan(sea):
		line.y += Waves.height(at)
	now.gone = float(now.gone) + Vector2(move.x, move.z).length()
	if group == "vehicle":
		_wake(body, now, was, line, move / step, not is_nan(sea))
	else:
		_paddle(now, was, line, move / step, not is_nan(sea))
	return now


func _paddle(now: Dictionary, was: Dictionary, line: Vector3, speed: Vector3, sea: bool) -> void:
	var depth: float = now.depth
	var before: float = was.depth
	var flat := Vector2(speed.x, speed.z).length()
	if depth <= 0.03:
		return
	if before < 0.35 and depth >= 0.35 and speed.y < -3.0:
		splash(line, clampf(-speed.y * 0.13, 0.6, 1.8), sea)
		if depth > 0.8:
			bubbles(now.at + Vector3.UP * 0.6, depth)
		now.gone = 0.0
	elif before > 0.9 and depth <= 0.9 and speed.y > 2.0:
		splash(line, 0.8, sea)
	elif depth < 1.0:
		if float(now.gone) > 0.85:
			now.gone = 0.0
			if depth > 0.12 or not sea:
				splash(line, 0.18 + minf(depth, 0.6) * 0.45 + flat * 0.02, sea)
	elif depth < 1.75:
		# Arms and legs at the surface.
		if float(now.gone) > 0.5:
			now.gone = 0.0
			now.stroke = int(was.get("stroke", 0)) + 1
			var ahead := Vector3(speed.x, 0, speed.z).normalized() * 0.6
			stamp(line - ahead, 0.35, 1.1, 1.8, 0.3, true, sea)
			if int(now.stroke) % 3 == 0:
				splash(line + ahead, 0.4, sea)
		elif float(now.wait) <= 0.0:
			now.wait = 1.1
			stamp(line, 0.35, 1.7, 1.9, 0.5, false, sea)
	elif float(now.wait) <= 0.0:
		now.wait = randf_range(1.4, 2.6)
		bubbles(now.at + Vector3.UP * 1.3, depth - 1.3)
		sound("bubble", now.at + Vector3.UP, -14.0)


func _wake(vehicle: Node3D, now: Dictionary, was: Dictionary, line: Vector3, speed: Vector3, sea: bool) -> void:
	var def: Dictionary = vehicle.get("def") if vehicle.get("def") is Dictionary else {}
	var size: Vector3 = def.get("body", Vector3(2, 1, 4))
	var drive := str(def.get("drive", ""))
	var gap := -float(now.depth) # of its middle above the surface
	var flat := Vector2(speed.x, speed.z).length()
	if float(was.depth) < 0.0 and gap <= 0.0 and speed.y < -4.0:
		splash(line, 2.4, sea)
	if gap < -size.y - 0.8:
		if float(now.wait) <= 0.0 and (flat > 1.0 or absf(speed.y) > 0.5):
			now.wait = 0.35
			bubbles(vehicle.global_position + vehicle.global_basis.z * size.z * 0.5, -gap)
		return
	if gap > 1.8:
		# The wash of an aircraft low over the water.
		if drive == "flyer" and gap < 9.0 and vehicle.has_method("occupied") and vehicle.occupied() and float(now.wait) <= 0.0:
			now.wait = 0.4
			stamp(line, 1.5, 4.0 + gap * 0.6, 1.3, 0.75 - gap * 0.06, false, sea)
		return
	if flat < 1.5:
		if float(now.wait) <= 0.0 and drive in ["boat", "sub", "hover"]:
			now.wait = 1.6
			stamp(line, size.z * 0.35, size.z * 0.8, 2.6, 0.35, false, sea)
		return
	if float(now.gone) < maxf(0.5, size.x * 0.22) + flat * 0.025:
		return
	now.gone = 0.0
	var back := vehicle.global_basis.z.slide(Vector3.UP).normalized()
	var side := back.cross(Vector3.UP)
	var pace := clampf(flat / 18.0, 0.25, 1.0)
	for way: float in [-1.0, 1.0]:
		var foot := line + back * size.z * 0.45 + side * way * size.x * 0.4
		stamp(foot, size.x * 0.35, size.x * (0.8 + pace), 2.0 + pace * 1.4, 0.16 + 0.26 * pace, true, sea)
	if flat > 8.0 and float(now.wait) <= 0.0:
		now.wait = 0.3
		splash(line - back * size.z * 0.35 + side * (size.x * 0.45 if randf() < 0.5 else -size.x * 0.45), 0.5 + pace * 0.7, sea)


# --- under water, and sounds ---------------------------------------------------------------------

func _dip(under: bool, surface: float) -> void:
	if under and _veil:
		_veil.visible = true
		(_veil.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("surface", surface)
	if under == _under:
		return
	_under = under
	_veil.visible = under
	_motes.emitting = under
	if under:
		_muffle = AudioEffectLowPassFilter.new()
		_muffle.cutoff_hz = 650.0
		_muffle.resonance = 0.4
		AudioServer.add_bus_effect(0, _muffle, 0)
	elif _muffle != null:
		for i in range(AudioServer.get_bus_effect_count(0) - 1, -1, -1):
			if AudioServer.get_bus_effect(0, i) == _muffle:
				AudioServer.remove_bus_effect(0, i)
		_muffle = null


func _level() -> float:
	var settings := get_node_or_null("/root/Session")
	return linear_to_db(maxf(0.0001, float(settings.sfx_volume) if settings else 1.0))


func sound(kind: String, at: Vector3, loud: float) -> void:
	count.sound += 1
	if DisplayServer.get_name() == "headless":
		return
	var voice := _voices[_next.voice]
	_next.voice = (int(_next.voice) + 1) % VOICES
	voice.stream = _sounds[kind]
	voice.global_position = at
	voice.volume_db = loud + _level()
	voice.pitch_scale = randf_range(0.85, 1.2)
	voice.play()


func _hear(camera: Camera3D, delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var wet := Water.surface(get_tree(), camera.global_position)
	var above := camera.global_position.y - wet if not is_nan(wet) else INF
	_fade(_hum, -20.0 if _under else -80.0, delta)
	_fade(_surf, -24.0 - above * 0.7 if above > 0.0 and above < 40.0 else -80.0, delta)


func _fade(voice: AudioStreamPlayer, wanted: float, delta: float) -> void:
	voice.volume_db = lerpf(voice.volume_db, maxf(wanted + _level(), -80.0), 1.0 - exp(-4.0 * delta))
	if voice.volume_db > -60.0 and not voice.playing:
		voice.play()
	elif voice.volume_db < -70.0 and voice.playing:
		voice.stop()


## No water was recorded for this game, so it is made of filtered noise.
func _make_sounds() -> void:
	for i in VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.unit_size = 6.0
		voice.max_distance = 70.0
		add_child(voice)
		_voices.append(voice)
	_sounds["small"] = _noise(0.35, func(t: float) -> float: return minf(t * 60.0, 1.0) * exp(-t * 13.0), 0.35, 0.10)
	_sounds["big"] = _noise(1.1, func(t: float) -> float: return minf(t * 40.0, 1.0) * (exp(-t * 7.0) + 0.35 * exp(-t * 3.0)) * minf(1.0, (1.1 - t) * 8.0), 0.22, 0.03)
	_sounds["bubble"] = _bubble()
	_hum = _loop(_noise(3.0, func(t: float) -> float: return 0.55 + 0.25 * sin(TAU * t / 3.0), 0.02, 0.002))
	_surf = _loop(_noise(7.0, func(t: float) -> float: return 0.12 + 0.88 * pow(sin(PI * t / 7.0), 3.0), 0.16, 0.02))


func _loop(stream: AudioStreamWAV) -> AudioStreamPlayer:
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = int(stream.data.size() / 2.0)
	var voice := AudioStreamPlayer.new()
	voice.stream = stream
	voice.volume_db = -80.0
	add_child(voice)
	return voice


## high and low: how much of each new sample the two filters take. Between them lies what is heard.
static func _noise(length: float, shape: Callable, high: float, low: float) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(length * RATE))
	var a := 0.0
	var b := 0.0
	var peak := 0.001
	var gain := 0.0
	for i in samples.size():
		if i % 64 == 0:
			gain = shape.call(float(i) / RATE)
		a += (randf_range(-1.0, 1.0) - a) * high
		b += (a - b) * low
		samples[i] = (a - b) * gain
		peak = maxf(peak, absf(samples[i]))
	return _wav(samples, 0.8 / peak)


static func _bubble() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(0.7 * RATE))
	for blip in 6:
		var start := randi_range(0, int(0.5 * RATE))
		var tone := randf_range(260.0, 620.0)
		var turn := 0.0
		for i in int(0.1 * RATE):
			var t := float(i) / RATE
			turn += TAU * tone * (1.0 + t * 6.0) / RATE
			samples[start + i] += sin(turn) * exp(-t * 38.0) * minf(t * 400.0, 1.0) * 0.4
	return _wav(samples, 0.7)


static func _wav(samples: PackedFloat32Array, gain: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i] * gain, -1.0, 1.0) * 32000.0))
	var out := AudioStreamWAV.new()
	out.format = AudioStreamWAV.FORMAT_16_BITS
	out.mix_rate = RATE
	out.data = data
	return out
