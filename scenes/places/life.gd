extends Node3D

## What moves on a site without being part of the game: people crossing the street, small animals, flocks, weather
## and the sound of the air. It exists only on clients and touches nothing that the server knows about.
## A place fills in the lists below in its _build(); see walker(), critters(), flock() and weather() in place.gd.

const SoundBox = preload("res://scenes/places/sound_box.gd")
const Day = preload("res://scenes/places/day.gd")
const Ambience = preload("res://scenes/places/ambience.gd")
const NEAR := 85.0 ## People and animals further from the camera than this do not move and are not drawn.
const WALK := 1.35
const RUN := 3.3

var place: Node3D
var storm := 0.0 ## 0 is calm, 1 the worst of it.
var _people: Array[Dictionary] = []
var _animals: Array[Dictionary] = []
var _birds: Array[Dictionary] = []
var _flights: Array[Dictionary] = []
var _vents: Array[Dictionary] = []
var _beasts: Array[Dictionary] = []
var _grit: GPUParticles3D
var _bed: AudioStreamPlayer
var _gale: AudioStreamPlayer
var _bed_wanted := {}
var _ambience: Ambience
var _sheltered := 0.0
var _shelter_check := 0.0
var _call_wait := 6.0
var _air: Environment
var _air_color := Color.WHITE
var _light: DirectionalLight3D
var _base := {}
var _lamps_at := -1.0
var _lamps_known := 0
var _bolt := -1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_priority = 50 # after the space view, which sets the haze of the site every frame
	for spec: Dictionary in place.walkers:
		var node := Node3D.new()
		node.visible = false
		add_child(node)
		_people.append({"node": node, "spec": spec, "leg": 0, "wait": _rng.randf_range(0.0, 4.0), "body": null, "doing": "", "held": 0.0, "late": Day.is_night(), "home": _people.size() % 2 == 1, "wanted": {place.WORLDS + "people/" + spec.look + ".gltf": false}})
		var points: Array = spec.points
		var start: int = _rng.randi() % points.size()
		_people[-1].leg = (start + 1) % points.size()
		node.position = _ground(points[start][0], points[start][1])
	for spec: Dictionary in place.herds:
		for i in int(spec.count):
			var node := _animal(spec)
			node.visible = false
			add_child(node)
			var way := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * float(spec.roam)
			node.position = _ground(spec.at.x + way.x, spec.at.y + way.y)
			node.rotation.y = _rng.randf() * TAU
			_animals.append({"node": node, "spec": spec, "goal": node.position, "wait": _rng.randf_range(0.5, 7.0), "speed": 0.0, "step": _rng.randf() * 9.0})
	for spec: Dictionary in place.flights:
		_flights.append({"spec": spec, "node": null, "wanted": {place.path_of(spec.model): false}})
	for spec: Dictionary in place.beasts:
		_beasts.append(_make_beast(spec))
	for spec: Dictionary in place.geysers:
		_vents.append({"spec": spec, "node": _make_vent(spec), "on": false})
	for spec: Dictionary in place.flocks:
		_birds.append({"spec": spec, "many": _flock_mesh(spec)})


func _process(delta: float) -> void:
	var began := Time.get_ticks_msec()
	_live(delta)
	place._slow("life", "", began)


func _live(delta: float) -> void:
	var camera: Camera3D = load("res://game/art.gd").eye(self)
	# Only over its own land: before anybody has arrived all sites count as visible, and each would leave its sky
	# and its storm on the first one.
	var off := to_local(camera.global_position) if camera != null else Vector3.INF
	var here := camera != null and is_visible_in_tree() and Vector2(off.x, off.z).length() < maxf(740.0, float(place.site.size) * 0.8 if "size" in place.site else 0.0)
	_sound(here, delta)
	if not here:
		return
	var eye := to_local(camera.global_position)
	_daylight(camera, eye)
	_weather(camera, eye, delta)
	_under(camera, eye)
	for one in _beasts: # these go through the rooms below as well
		_breach(one)
	if eye.y < -20.0: # in one of the rooms below the ground
		return
	for one in _people:
		_walk(one, eye, delta)
	for one in _animals:
		_wander(one, eye, delta)
	var now := Time.get_ticks_msec() * 0.001
	for one in _birds:
		_fly(one, now)
	for one in _flights:
		_pass(one)
	for one in _vents:
		_vent(one)


## The ground, or a floor laid on it.
func _ground(x: float, z: float, from := 1000.0) -> Vector3:
	var base: float = place.site.height(x, z)
	var top := base + 1.4 if from > 900.0 else from + 1.0
	if not is_inside_tree() or get_world_3d() == null or from > 900.0:
		return Vector3(x, base, z)
	var ask := PhysicsRayQueryParameters3D.create(to_global(Vector3(x, top, z)), to_global(Vector3(x, minf(base, top - 1.0) - 1.0, z)), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ask)
	return Vector3(x, base if hit.is_empty() else to_local(hit.position).y, z)


# --- day and night -------------------------------------------------------------------------------

## The sky, the sun and the haze of the hour. The space view sets a site up once, when somebody arrives, and only
## the haze after that, so what is set here stays.
func _daylight(camera: Camera3D, eye: Vector3) -> void:
	var id: String = place.site_name()
	var fixed: Dictionary = place.sky.get("fixed", {}) # worlds that do not turn
	if not Day.LOOKS.has(id) and not Day.more.has(id) and fixed.is_empty():
		return
	var air := camera.environment if camera.environment != null else get_world_3d().environment
	if air != null and air.has_meta("source"): # the picture behind a ship's windows copies the real one
		air = air.get_meta("source")
	if air == null or air.sky == null or not air.sky.sky_material is ShaderMaterial:
		return
	if _light == null:
		var above: Node = place
		while above != null and _light == null:
			_light = above.get_node_or_null("Sun") as DirectionalLight3D
			above = above.get_parent()
		if _light == null:
			return
	var sky: ShaderMaterial = air.sky.sky_material
	if _base.is_empty():
		var biome: Dictionary = place.site.biome
		var star: Variant = sky.get_shader_parameter("star_color")
		_base = {"top": biome.top, "horizon": biome.horizon, "fog": biome.fog_color, "air": float(biome.air), "stars": float(biome.stars), "sun": float(biome.sun), "ambient": float(biome.ambient),
			"ambient_color": (biome.horizon as Color).lerp(Color(0.7, 0.75, 0.85), 0.6), "sun_color": star if star is Color else Color(1.0, 0.9, 0.72)}
	var now := Day.look(id, _base) if fixed.is_empty() else _base.merged(fixed, true)
	if eye.y < -20.0 and fixed.is_empty(): # below the ground it is always the same
		now = _base.merged({"dir": Vector3(0.45, 0.32, 0.6).normalized(), "disc": 1.0})
	sky.set_shader_parameter("sky_top", now.top)
	sky.set_shader_parameter("sky_horizon", now.horizon)
	sky.set_shader_parameter("air", now.air)
	sky.set_shader_parameter("stars", now.stars)
	sky.set_shader_parameter("star_dir", now.dir)
	sky.set_shader_parameter("star_color", (now.sun_color as Color) * float(now.disc))
	air.ambient_light_color = now.ambient_color
	air.ambient_light_energy = now.ambient
	air.fog_light_color = now.fog
	_air_color = now.fog
	_light.look_at_from_position(Vector3.ZERO, -(now.dir as Vector3))
	_light.light_color = now.sun_color
	_light.light_energy = float(now.sun) * (1.0 - 0.45 * storm)
	var dark := 1.0 - Day.light() if fixed.is_empty() else 1.0
	if absf(dark - _lamps_at) > 0.01 or place.by_night.size() != _lamps_known:
		_lamps_at = dark
		_lamps_known = place.by_night.size()
		for one: Array in place.by_night:
			if is_instance_valid(one[0]):
				one[0].set(one[1], lerpf(one[2], one[3], dark))


## A sea of clouds and the dark land beneath it: place.sky.under holds y, fog, thick, light and ambient.
func _under(camera: Camera3D, eye: Vector3) -> void:
	var spec: Dictionary = place.sky.get("under", {})
	var air := camera.environment if camera.environment != null else get_world_3d().environment
	if spec.is_empty() or air == null or _light == null:
		return
	var y: float = spec.y
	var part := 1.0 - smoothstep(y - 1.5, y + 1.0, eye.y) if eye.y > -20.0 else 0.0
	var inside := exp(-absf(eye.y - y) * 1.1) * 0.22 if eye.y > -20.0 else 0.0
	if part <= 0.0 and inside < 0.002:
		air.fog_sky_affect = 0.0
		return
	var bolt := 0.0
	var t := Time.get_ticks_msec() * 0.001
	var round := floorf(t / 6.5)
	var into := fmod(t, 6.5)
	if into < 0.5 and fmod(round * 7.31, 1.0) > 0.35:
		bolt = exp(-into * 9.0) + 0.6 * exp(-absf(into - 0.22) * 22.0)
	if bolt > 0.5 and _bolt != round and part > 0.5:
		_bolt = round
		_voice("rumble", eye + Vector3(fmod(round * 37.0, 90.0) - 45.0, 20.0, -50.0), 4.0, 400.0, 1.3)
	var tint: Color = (spec.fog as Color).lerp(Color(0.6, 0.7, 1.0), bolt * 0.5)
	air.fog_light_color = air.fog_light_color.lerp(tint, part)
	air.fog_density = lerpf(air.fog_density, float(spec.thick), part) + inside
	air.fog_sky_affect = maxf(part, clampf(inside * 6.0, 0.0, 1.0))
	air.ambient_light_color = air.ambient_light_color.lerp(spec.ambient_color, part)
	air.ambient_light_energy = lerpf(air.ambient_light_energy, float(spec.ambient) + bolt * 2.5, part)
	_light.light_energy *= 1.0 - part * (1.0 - float(spec.light))

# --- people ------------------------------------------------------------------------------------

func _walk(one: Dictionary, eye: Vector3, delta: float) -> void:
	var node: Node3D = one.node
	var late: bool = Day.is_night() and not place.sky.has("fixed")
	if one.late != late and _unseen(node, eye):
		one.late = not one.late # people come and go only where nobody is looking
	if one.late and one.home:
		node.visible = false
		return
	node.visible = node.position.distance_to(eye) < NEAR
	if not node.visible:
		return
	if one.body == null:
		load("res://scenes/places/place.gd")._fetch(one.wanted)
		if not one.wanted.is_empty():
			return
		one.body = place.Art.place(node, place.WORLDS + "people/" + one.spec.look + ".gltf", Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
		one.player = one.body.find_children("*", "AnimationPlayer", true, false).front()
	var goal: Array = one.spec.points[one.leg]
	if one.wait > 0.0:
		one.wait -= delta
		# Standing about, people look up when somebody comes close.
		var near := _player_near(node)
		if near != null:
			var way := (node.get_parent() as Node3D).to_local(near.global_position) - node.position
			node.rotation.y = lerp_angle(node.rotation.y, atan2(-way.x, -way.z), 1.0 - exp(-3.5 * delta))
			one["met"] = true
		elif bool(one.get("met", false)) and goal.size() > 4:
			node.rotation.y = lerp_angle(node.rotation.y, deg_to_rad(float(goal[4])), 1.0 - exp(-3.5 * delta))
		return
	one["met"] = false
	var away := Vector3(goal[0], node.position.y, goal[1]) - node.position
	var to_eye := eye - node.position
	to_eye.y = 0.0
	if to_eye.length() < 1.5 and to_eye.normalized().dot(away.normalized()) > 0.3:
		_do(one, "Idle_Neutral") # somebody is in the way
		one.held += delta
		if one.held > 4.0: # and does not move, so they turn back
			one.held = 0.0
			one.leg = posmod(int(one.leg) - 1, one.spec.points.size())
		return
	if away.length() < 0.15:
		one.leg = (int(one.leg) + 1) % one.spec.points.size()
		if goal.size() > 2 and storm < 0.4:
			one.wait = float(goal[2]) * _rng.randf_range(0.7, 1.4)
			_do(one, str(goal[3]) if goal.size() > 3 else "Idle_Neutral")
			if goal.size() > 4:
				node.rotation.y = deg_to_rad(float(goal[4]))
		return
	var hurry := storm > 0.4
	_do(one, "Run" if hurry else "Walk")
	node.rotation.y = lerp_angle(node.rotation.y, atan2(-away.x, -away.z), 1.0 - exp(-7.0 * delta))
	var next := node.position + away.normalized() * minf(away.length(), (RUN if hurry else WALK * float(one.spec.pace)) * delta)
	var floor_at := _ground(next.x, next.z, node.position.y)
	node.position = Vector3(next.x, lerpf(node.position.y, floor_at.y, 1.0 - exp(-14.0 * delta)), next.z)


func _unseen(node: Node3D, eye: Vector3) -> bool:
	var camera := get_viewport().get_camera_3d()
	var far := node.position.distance_to(eye)
	return far > 60.0 or (far > 8.0 and not camera.is_position_in_frustum(node.global_position + Vector3.UP))


func _player_near(node: Node3D) -> Node3D:
	var best: Node3D = null
	var nearest := 4.0
	for player in get_tree().get_nodes_in_group("player"):
		var far: float = player.global_position.distance_to(node.global_position)
		if far < nearest:
			nearest = far
			best = player
	return best


func _do(one: Dictionary, what: String) -> void:
	if one.doing == what or one.player == null:
		return
	one.doing = what
	for label: String in one.player.get_animation_list():
		if label == what or label.ends_with("|" + what) or label.ends_with("/" + what):
			one.player.get_animation(label).loop_mode = Animation.LOOP_LINEAR
			one.player.play(label, 0.25, float(one.spec.pace) if what == "Walk" else 1.0)
			return


# --- animals -----------------------------------------------------------------------------------

func _wander(one: Dictionary, eye: Vector3, delta: float) -> void:
	var node: Node3D = one.node
	var far := node.position.distance_to(eye)
	node.visible = far < NEAR * 0.7
	if not node.visible:
		return
	var spec: Dictionary = one.spec
	if spec.has("model") and not one.has("player"):
		var wanted: Dictionary = one.get_or_add("wanted", {spec.model: false})
		load("res://scenes/places/place.gd")._fetch(wanted)
		if not wanted.is_empty():
			return
		var body: Node3D = place.Art.place(node.get_node("Body"), spec.model, Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
		one["player"] = body.find_children("*", "AnimationPlayer", true, false).front()
		one["doing"] = ""
		one["rest"] = "Idle"
	var scared: bool = far < 6.5 and float(spec.shy) > 0.0
	if scared and one.speed < float(spec.shy):
		var off := node.position - eye
		off.y = 0.0
		for i in 6:
			var goal := node.position + off.normalized().rotated(Vector3.UP, [0.0, 0.6, -0.6, 1.2, -1.2, 2.0][i] + _rng.randf_range(-0.2, 0.2)) * 11.0
			if _open_way(node.position, goal):
				one.goal = _ground(goal.x, goal.z)
				one.speed = spec.shy
				one.wait = 0.0
				break
	one.wait -= delta
	if one.wait > 0.0:
		_pose(one, false, delta)
		return
	var away: Vector3 = one.goal - node.position
	away.y = 0.0
	if one.speed == 0.0 or away.length() < 0.2:
		one.speed = 0.0
		one.wait = _rng.randf_range(1.5, 8.0)
		var way := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * float(spec.roam)
		var goal := _ground(spec.at.x + way.x, spec.at.y + way.y)
		if _open_way(node.position, goal):
			one.goal = goal
			one.speed = spec.pace
		return
	node.rotation.y = lerp_angle(node.rotation.y, atan2(-away.x, -away.z), 1.0 - exp(-8.0 * delta))
	var next := node.position + away.normalized() * minf(away.length(), float(one.speed) * delta)
	node.position = Vector3(next.x, _ground(next.x, next.z, node.position.y + 0.6).y, next.z)
	_pose(one, true, delta)


func _open_way(from: Vector3, to: Vector3) -> bool:
	if absf(to.x) > 138.0 or absf(to.z) > 138.0 or absf(place.site.height(to.x, to.z) - from.y) > 6.0:
		return false
	var end := Vector3(to.x, place.site.height(to.x, to.z) + 0.5, to.z)
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(to_global(from + Vector3.UP * 0.5), to_global(end), 1)).is_empty()


## Hops, scurries or creeps, by moving the parts that _animal() named.
func _pose(one: Dictionary, moving: bool, delta: float) -> void:
	var body: Node3D = one.node.get_node("Body")
	if one.spec.has("model"):
		if moving:
			one.rest = ["Idle", "Idle_2", "Eating", "Eating"][_rng.randi() % 4] # for the next stop
			_do(one, "Gallop" if float(one.speed) > 2.5 else "Walk")
		else:
			_do(one, one.rest)
		return
	one.step += delta * (float(one.speed) * float(one.spec.steps) if moving else 1.3)
	var beat: float = one.step
	match str(one.spec.kind):
		"puff":
			body.position.y = absf(sin(beat)) * (0.32 if moving else 0.03)
			body.scale = Vector3(1.0, 0.86 + 0.2 * absf(sin(beat)), 1.0)
		"snail":
			body.scale = Vector3(1.0, 1.0, 1.0 + 0.08 * sin(beat * 2.0))
			body.get_node("Bulb").rotation.z = 0.12 * sin(beat)
		_:
			body.position.y = absf(sin(beat * 2.0)) * (0.05 if moving else 0.0)
			for leg in body.get_children():
				if leg.has_meta("leg"):
					leg.rotation.x = sin(beat * 2.0 + float(leg.get_meta("leg")) * 2.1) * (0.55 if moving else 0.03)


func _piece(to: Node3D, mesh: Mesh, material: Material, at: Vector3, size := Vector3.ONE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.scale = size
	to.add_child(node)
	return node


func _animal(spec: Dictionary) -> Node3D:
	var node := Node3D.new()
	var body := Node3D.new()
	body.name = "Body"
	node.add_child(body)
	var big := _rng.randf_range(0.75, 1.25) * float(spec.size)
	node.scale = Vector3.ONE * big
	var skin: Material = place.paint(spec.color, 0.0, 0.0, 0.9)
	var second: Material = place.paint(spec.second, float(spec.glow), 0.0, 0.5)
	var black: Material = place.paint(Color(0.02, 0.02, 0.03), 0.0, 0.0, 0.15)
	var round_one := SphereMesh.new()
	round_one.radius = 0.5
	round_one.height = 1.0
	round_one.radial_segments = 14
	round_one.rings = 8
	var leg := CylinderMesh.new()
	leg.top_radius = 0.035
	leg.bottom_radius = 0.018
	leg.height = 0.34
	leg.radial_segments = 6
	if spec.has("model"):
		node.scale = Vector3.ONE * float(spec.size) * _rng.randf_range(0.9, 1.08) # the model comes with the first look
		return node
	match str(spec.kind):
		"puff": # a ball of down with ears and two feet
			_piece(body, round_one, skin, Vector3(0, 0.3, 0), Vector3(0.56, 0.52, 0.56))
			for side in [-1.0, 1.0]:
				_piece(body, round_one, second, Vector3(side * 0.12, 0.58, -0.05), Vector3(0.08, 0.26, 0.05)).rotation.z = -side * 0.35
				_piece(body, round_one, black, Vector3(side * 0.11, 0.36, -0.25), Vector3(0.055, 0.07, 0.04))
				_piece(body, round_one, second, Vector3(side * 0.12, 0.04, -0.08), Vector3(0.13, 0.08, 0.22))
		"snail": # a slow foot under a lantern
			_piece(body, round_one, skin, Vector3(0, 0.1, 0.05), Vector3(0.36, 0.24, 1.05))
			var bulb := Node3D.new()
			bulb.name = "Bulb"
			body.add_child(bulb)
			_piece(bulb, round_one, second, Vector3(0, 0.42, 0.12), Vector3(0.55, 0.6, 0.55))
			_piece(bulb, round_one, skin, Vector3(0, 0.66, 0.12), Vector3(0.36, 0.2, 0.36))
			for side in [-1.0, 1.0]:
				_piece(body, leg, skin, Vector3(side * 0.08, 0.3, -0.42)).rotation = Vector3(-0.4, 0, -side * 0.3)
				_piece(body, round_one, second, Vector3(side * 0.13, 0.47, -0.5), Vector3.ONE * 0.09)
		"bot": # a sweeper that nobody has told to stop
			var hull := CylinderMesh.new()
			hull.top_radius = 0.3
			hull.bottom_radius = 0.36
			hull.height = 0.16
			_piece(body, hull, skin, Vector3(0, 0.13, 0))
			_piece(body, round_one, skin, Vector3(0, 0.21, 0), Vector3(0.44, 0.22, 0.44))
			_piece(body, round_one, second, Vector3(0, 0.27, -0.17), Vector3(0.2, 0.09, 0.1))
			_piece(body, leg, black, Vector3(0.12, 0.42, 0.1), Vector3(0.6, 0.9, 0.6))
			_piece(body, round_one, second, Vector3(0.12, 0.58, 0.1), Vector3.ONE * 0.06)
		_: # a shell on six legs
			_piece(body, round_one, skin, Vector3(0, 0.3, 0.05), Vector3(0.56, 0.34, 0.74))
			_piece(body, round_one, second, Vector3(0, 0.4, 0.1), Vector3(0.3, 0.2, 0.62))
			_piece(body, round_one, skin, Vector3(0, 0.24, -0.38), Vector3(0.26, 0.2, 0.26))
			for side in [-1.0, 1.0]:
				_piece(body, round_one, black, Vector3(side * 0.08, 0.3, -0.47), Vector3.ONE * 0.06)
				for i in 3:
					var one := _piece(body, leg, second, Vector3(side * 0.28, 0.16, -0.2 + i * 0.24))
					one.rotation.z = side * 0.5
					one.set_meta("leg", i + (1.5 if side > 0.0 else 0.0))
	return node


# --- flocks ------------------------------------------------------------------------------------

func _flock_mesh(spec: Dictionary) -> MultiMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide: float = spec.wide
	for side in [-1.0, 1.0]: # an inner and an outer half for each wing
		for corner: Vector3 in [Vector3(0, 0, -0.16), Vector3(side * 0.5, 0, -0.2), Vector3(0, 0, 0.18), Vector3(side * 0.5, 0, -0.2), Vector3(side * 0.42, 0, 0.12), Vector3(0, 0, 0.18),
				Vector3(side * 0.5, 0, -0.2), Vector3(side, 0, 0.02), Vector3(side * 0.42, 0, 0.12)]:
			tool.set_color(spec.color)
			tool.add_vertex(corner * wide)
	for corner: Vector3 in [Vector3(-0.07, 0.01, 0), Vector3(0, 0.02, -0.42), Vector3(0.07, 0.01, 0), Vector3(-0.07, 0.01, 0), Vector3(0.07, 0.01, 0), Vector3(0, 0.0, 0.5)]:
		tool.set_color(spec.color)
		tool.add_vertex(corner * wide)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = tool.commit()
	many.instance_count = spec.count
	for i in int(spec.count):
		many.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), 0, 0))
	var shader := Shader.new()
	shader.code = "shader_type spatial;\nrender_mode cull_disabled, unshaded, shadows_disabled;\nuniform float beat = 7.0; uniform float glow = 1.0; uniform float wide = 1.0;\nvoid vertex() { float far = abs(VERTEX.x) / wide; float phase = TIME * beat * (0.85 + 0.3 * INSTANCE_CUSTOM.y) + INSTANCE_CUSTOM.x * 6.28; float rest = smoothstep(-0.3, 0.5, sin(TIME * 0.37 + INSTANCE_CUSTOM.x * 17.0)); VERTEX.y += (sin(phase - far * 1.2) * 0.6 * rest + 0.12) * far * wide; }\nvoid fragment() { ALBEDO = COLOR.rgb * glow; }"
	var look := ShaderMaterial.new()
	look.shader = shader
	look.set_shader_parameter("beat", spec.beat)
	look.set_shader_parameter("wide", wide)
	look.set_shader_parameter("glow", spec.glow)
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(spec.at - Vector3.ONE * (float(spec.reach) + 30.0), Vector3.ONE * (float(spec.reach) + 30.0) * 2.0)
	add_child(node)
	return many


func _spot(spec: Dictionary, i: int, now: float) -> Vector3:
	var way := now * float(spec.speed) / float(spec.reach) + i * 0.13
	var out: float = spec.reach * (0.72 + 0.28 * sin(way * 0.61 + 1.0)) + 2.6 * sin(i * 4.7 + now * 0.31)
	return spec.at + Vector3(cos(way) * out, 3.5 * sin(way * 1.7) + 2.2 * sin(i * 2.9 + now * 0.43), sin(way) * out * 0.8 + 3.0 * cos(i * 3.3 + now * 0.27))


func _fly(one: Dictionary, now: float) -> void:
	var spec: Dictionary = one.spec
	for i in int(spec.count):
		var at := _spot(spec, i, now)
		var ahead := _spot(spec, i, now + 0.25) - at
		var turn := _spot(spec, i, now + 0.5) - at - ahead * 2.0
		var up := (Vector3.UP * 0.6 + turn).normalized()
		one.many.set_instance_transform(i, Transform3D(Basis.looking_at(ahead, up), at))


# --- weather -----------------------------------------------------------------------------------

## The worst of it follows the clock, so that everybody on a world has the same storm.
func _strength() -> float:
	var spec: Dictionary = place.sky
	if spec.is_empty() or not spec.has("every"):
		return 0.0
	if OS.has_environment("LIFE_STORM"):
		return float(OS.get_environment("LIFE_STORM"))
	var into := fmod(preload("res://game/clock.gd").now() + float(spec.get("offset", 0.0)), float(spec.every))
	return smoothstep(0.0, 25.0, into) * (1.0 - smoothstep(float(spec.lasts) - 25.0, float(spec.lasts), into))


func _weather(camera: Camera3D, eye: Vector3, delta: float) -> void:
	var spec: Dictionary = place.sky
	if spec.is_empty() or not spec.has("every"):
		return
	storm = _strength()
	_shelter_check -= delta
	if _shelter_check <= 0.0:
		_shelter_check = 0.3
		var ask := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position + Vector3.UP * 14.0, 1)
		_sheltered = 1.0 if eye.y < -20.0 or not get_world_3d().direct_space_state.intersect_ray(ask).is_empty() else 0.0
	var outside := 1.0 - _sheltered
	if _grit == null:
		_grit = _make_grit(spec)
	var force := storm + float(spec.get("always", 0.0)) * (1.0 - storm)
	_grit.emitting = force * outside > 0.02
	_grit.amount_ratio = clampf(force, 0.02, 1.0)
	_grit.position = eye - (spec.wind as Vector3) * 0.5 + Vector3(0, 2, 0)
	var air := camera.environment if camera.environment != null else get_world_3d().environment
	if air != null and air.fog_enabled and eye.y > -20.0:
		# Never so thick that somebody 25 m away is hard to see: fights go on in this.
		var thick := air.fog_density * (1.0 + float(spec.thick) * storm * (0.45 if _sheltered > 0.5 else 1.0))
		air.fog_density = maxf(air.fog_density, minf(thick, 0.011))
		if air.sky != null and air.sky.sky_material is ShaderMaterial:
			(air.sky.sky_material as ShaderMaterial).set_shader_parameter("storm", storm)
		air.fog_sky_affect = storm * 0.7
		if _air != air:
			_air = air
			if not Day.LOOKS.has(place.site_name()):
				_air_color = air.fog_light_color
		air.fog_light_color = _air_color.lerp(spec.get("haze", _air_color), storm)
	elif _air != null:
		_air.fog_sky_affect = 0.0
		_air.fog_light_color = _air_color
		_air = null


func _make_grit(spec: Dictionary) -> GPUParticles3D:
	var node := GPUParticles3D.new()
	node.amount = spec.grains
	node.lifetime = 2.0
	node.preprocess = 1.0
	node.local_coords = false
	node.visibility_aabb = AABB(Vector3(-40, -20, -40), Vector3(80, 40, 80))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var how := ParticleProcessMaterial.new()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	how.emission_box_extents = Vector3(18, 8, 18)
	var wind: Vector3 = spec.wind
	how.direction = wind.normalized()
	how.spread = 7.0
	how.initial_velocity_min = wind.length() * 0.75
	how.initial_velocity_max = wind.length() * 1.2
	how.gravity = Vector3.ZERO
	how.turbulence_enabled = true
	how.turbulence_noise_strength = 1.2
	how.turbulence_noise_scale = 4.0
	how.scale_min = 0.5
	how.scale_max = 1.5
	if wind.y < -8.0: # rain falls side by side, it does not swirl like dust
		how.turbulence_enabled = false
		how.spread = 1.2
		how.initial_velocity_min = wind.length() * 0.92
		how.scale_min = 0.7
		how.scale_max = 1.1
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	fade.colors = PackedColorArray([Color(spec.color, 0), spec.color, spec.color, Color(spec.color, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	how.color_ramp = ramp
	node.process_material = how
	var quad := QuadMesh.new()
	quad.size = spec.grain
	var look: StandardMaterial3D = load("res://scenes/places/place.gd")._mote_material(float(spec.get("glow", 0.0))).duplicate()
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA # none right in front of the eye, where a grain is a ball
	look.distance_fade_min_distance = 0.8
	look.distance_fade_max_distance = 3.0
	if spec.grain.y > spec.grain.x * 2.0: # streaks lie along the wind
		look.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
		look.cull_mode = BaseMaterial3D.CULL_DISABLED
		node.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	quad.material = look
	node.draw_pass_1 = quad
	add_child(node)
	return node


# --- sound -------------------------------------------------------------------------------------

func _sound(here: bool, delta: float) -> void:
	if not place.sky.has("sound"):
		return
	if _bed == null:
		if not here:
			return
		_bed = AudioStreamPlayer.new()
		_gale = AudioStreamPlayer.new()
		for one in [_bed, _gale]:
			one.volume_db = -60.0
			add_child(one)
	var loud: float = AudioManager.ambience_volume_db + 6.0
	var below: bool = here and (get_viewport().get_camera_3d().global_position.y > 1500.0 or to_local(get_viewport().get_camera_3d().global_position).y < -20.0) # or behind the windows of a ship
	for pair in [[_bed, str(place.sky.sound), 0.0 if not below else -9.0], [_gale, "gale", lerpf(-40.0, 3.0, sqrt(storm)) - 14.0 * _sheltered if storm > 0.01 and not below and (place.sky.wind as Vector3).length() > 5.0 else -60.0]]:
		var player: AudioStreamPlayer = pair[0]
		if player.stream == null:
			player.stream = SoundBox.fetch(pair[1])
			if player.stream == null:
				continue
		var goal: float = loud + float(pair[2]) if here else -60.0
		player.volume_db = move_toward(player.volume_db, goal, delta * 30.0)
		if player.volume_db > -55.0 and not player.playing:
			player.play()
		elif player.volume_db <= -58.0 and player.playing:
			player.stop()
	if _ambience == null:
		_ambience = Ambience.new()
		_ambience.setup(place.site_name(), place.site.spec if "spec" in place.site else {})
		add_child(_ambience)
	_ambience.play(here, 1.0 - Day.light(), storm, 1.0 if below else _sheltered, loud, delta)
	_call_wait -= delta
	if here and not below and _call_wait < 0.0 and not _birds.is_empty():
		_call_wait = _rng.randf_range(7.0, 20.0)
		var spec: Dictionary = _birds[_rng.randi() % _birds.size()].spec
		var stream := SoundBox.fetch(str(spec.call))
		if stream != null and storm < 0.5:
			var voice := AudioStreamPlayer3D.new()
			voice.stream = stream
			voice.pitch_scale = _rng.randf_range(0.85, 1.2)
			voice.unit_size = 14.0
			voice.max_distance = 140.0
			voice.volume_db = loud + 10.0
			voice.position = _spot(spec, 0, Time.get_ticks_msec() * 0.001)
			voice.finished.connect(voice.queue_free)
			add_child(voice)
			voice.play()


# --- things that come round by the clock ---------------------------------------------------------

static func _into(spec: Dictionary) -> float:
	if OS.has_environment("LIFE_PASS"): # for pictures
		return float(OS.get_environment("LIFE_PASS")) * float(spec.get("seconds", spec.get("lasts", 1.0)))
	return fmod(preload("res://game/clock.gd").now() + float(spec.offset), float(spec.every))


func _voice(label: String, at: Vector3, volume: float, reach: float, pitch := 1.0) -> void:
	var stream := SoundBox.fetch(label)
	if stream == null:
		return
	var voice := AudioStreamPlayer3D.new()
	voice.stream = stream
	voice.pitch_scale = pitch
	voice.unit_size = reach * 0.12
	voice.max_distance = reach
	voice.volume_db = AudioManager.ambience_volume_db + volume
	voice.position = at
	voice.finished.connect(voice.queue_free)
	add_child(voice)
	voice.play()


## A ship that crosses the sky, or a pod that is thrown along a rail and out of sight.
func _pass(one: Dictionary) -> void:
	var spec: Dictionary = one.spec
	var into := _into(spec)
	var going := into < float(spec.seconds)
	if one.node == null:
		load("res://scenes/places/place.gd")._fetch(one.wanted)
		if one.wanted.is_empty():
			one.node = Node3D.new()
			add_child(one.node)
			place.Art.place(one.node, place.path_of(spec.model), Transform3D(Basis(Vector3.UP, deg_to_rad(float(spec.turn))).scaled(Vector3.ONE * float(spec.size)), Vector3.ZERO))
			var glow := OmniLight3D.new()
			glow.light_color = spec.color
			glow.light_energy = 6.0
			glow.omni_range = 16.0 * float(spec.size)
			one.node.add_child(glow)
			one.node.visible = false
		return
	if going and not one.node.visible:
		_voice(spec.sound, spec.from, 16.0, 260.0)
	one.node.visible = going
	if not going:
		return
	var t := into / float(spec.seconds)
	if spec.thrown:
		t *= t
	var from: Vector3 = spec.from
	var to: Vector3 = spec.to
	one.node.position = from.lerp(to, t) + Vector3(0, 0.0 if spec.thrown else -14.0 * sin(PI * t), 0)
	one.node.basis = Basis.looking_at(to - from)


func _make_vent(spec: Dictionary, tint := Color.WHITE) -> GPUParticles3D:
	var node := GPUParticles3D.new()
	node.amount = 420
	node.lifetime = 2.6
	node.emitting = false
	node.position = spec.at
	node.visibility_aabb = AABB(Vector3(-10, -2, -10), Vector3(20, 34, 20))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var how := ParticleProcessMaterial.new()
	how.direction = Vector3.UP
	how.spread = 5.0
	how.initial_velocity_min = float(spec.tall) * 0.8
	how.initial_velocity_max = float(spec.tall) * 1.15
	how.gravity = Vector3(1.0, -8.0, 0.5)
	how.scale_min = 0.6
	how.scale_max = 1.6
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.25))
	grow.add_point(Vector2(1, 1.0))
	var grown := CurveTexture.new()
	grown.curve = grow
	how.scale_curve = grown
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.1, 0.6, 1.0])
	fade.colors = PackedColorArray([Color(tint, 0.0), Color(tint, 0.75), Color(tint, 0.4), Color(tint, 0.0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	how.color_ramp = ramp
	node.process_material = how
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 1.3
	quad.material = load("res://scenes/places/place.gd")._mote_material(0.0)
	node.draw_pass_1 = quad
	add_child(node)
	return node


func _vent(one: Dictionary) -> void:
	var on := _into(one.spec) < float(one.spec.lasts)
	if on and not one.on:
		_voice("hiss", one.spec.at, 12.0, 90.0, _rng.randf_range(0.85, 1.1))
	one.on = on
	one.node.emitting = on


# --- the great worm ------------------------------------------------------------------------------

const PARTS := 44


## A chain of armoured rings behind a mouth. Everything is made once and then only moved.
func _make_beast(spec: Dictionary) -> Dictionary:
	var hide: Material = place.weathered(Color(0.52, 0.3, 0.2), Color(0.78, 0.6, 0.42), 0.0, 0.9, 0.2)
	var plate: Material = place.weathered(Color(0.3, 0.17, 0.13), Color(0.5, 0.33, 0.22), 0.1, 0.7, 0.25)
	var bone: Material = place.paint(Color(0.9, 0.84, 0.7), 0.0, 0.0, 0.5)
	var throat: Material = place.paint(Color(1.0, 0.42, 0.12), 2.2)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 24
	ball.rings = 12
	var band := TorusMesh.new()
	band.inner_radius = 0.84
	band.outer_radius = 1.12
	band.rings = 24
	band.ring_segments = 8
	var spine := CylinderMesh.new()
	spine.top_radius = 0.02
	spine.bottom_radius = 0.16
	spine.height = 0.9
	spine.radial_segments = 6
	var parts: Array[Node3D] = []
	for i in PARTS:
		var part := Node3D.new()
		part.visible = false
		add_child(part)
		var t := float(i) / (PARTS - 1)
		var wide: float = float(spec.radius) * (0.86 + 0.2 * sin(minf(t * 5.0, 1.0) * PI * 0.5)) * (1.0 - pow(t, 3.0) * 0.86)
		part.scale = Vector3.ONE * wide
		_piece(part, ball, hide, Vector3.ZERO, Vector3(1.0, 1.0, 0.95))
		_piece(part, band, plate, Vector3.ZERO).rotation.x = PI * 0.5
		if i > 0:
			for side in [-0.5, 0.0, 0.5]:
				_piece(part, spine, bone, Vector3(sin(side) * 1.2, cos(side) * 1.2, 0.1)).rotation = Vector3(0.7, 0, -side)
		else: # the mouth, wide open along -Z
			_piece(part, ball, throat, Vector3(0, 0, -0.42), Vector3(0.68, 0.68, 0.62))
			for ring_of in [[14, 0.82, 0.8, 0.5], [10, 0.56, 0.98, 0.34]]:
				for k in int(ring_of[0]):
					var way := TAU * k / float(ring_of[0])
					var tooth := _piece(part, spine, bone, Vector3(cos(way) * float(ring_of[1]), sin(way) * float(ring_of[1]), -float(ring_of[2])), Vector3.ONE * float(ring_of[3]) * 1.5)
					tooth.basis = (Basis(Vector3.BACK, way + PI * 0.5) * Basis(Vector3.RIGHT, -PI * 0.5 - 0.45)).scaled(Vector3.ONE * float(ring_of[3]) * 1.5)
			var glow := OmniLight3D.new()
			glow.light_color = Color(1.0, 0.5, 0.2)
			glow.light_energy = 4.0
			glow.omni_range = float(spec.radius) * 4.0
			glow.position.z = -1.2
			part.add_child(glow)
		parts.append(part)
	var sand := Color(0.86, 0.52, 0.32)
	var plumes := []
	for at: Vector3 in [spec.from, spec.to]:
		var plume := _make_vent({"at": at, "tall": 13.0}, sand)
		plume.amount = 600
		(plume.process_material as ParticleProcessMaterial).spread = 32.0
		(plume.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		(plume.process_material as ParticleProcessMaterial).emission_sphere_radius = float(spec.radius) * 1.3
		(plume.draw_pass_1 as QuadMesh).size = Vector2.ONE * 3.2
		plume.visibility_aabb = AABB(Vector3(-30, -4, -30), Vector3(60, 40, 60))
		plumes.append(plume)
	return {"spec": spec, "parts": parts, "plumes": plumes, "up": false}


func _breach(one: Dictionary) -> void:
	var spec: Dictionary = one.spec
	var into := _into(spec)
	var up := into < float(spec.lasts)
	if up and not one.up:
		_voice("rumble", (spec.from + spec.to) * 0.5, 22.0, 220.0)
	one.up = up
	var from: Vector3 = spec.from
	var to: Vector3 = spec.to
	var span := from.distance_to(to)
	var long := 0.0 # of the whole body, as a part of the way
	for part: Node3D in one.parts:
		long += part.scale.x * 0.66 / span
	var head := into / float(spec.lasts) * (1.3 + long) - 0.15
	var s := head
	for i in PARTS:
		var part: Node3D = one.parts[i]
		part.visible = up and s > -0.15 and s < 1.15
		if part.visible:
			var at := _arc(from, to, float(spec.tall), s)
			var big := part.scale
			part.transform = Transform3D(Basis.looking_at(_arc(from, to, float(spec.tall), s + 0.02) - at), at)
			part.scale = big
		# The next ring sits just behind this one, measured along the bend.
		s -= part.scale.x * 0.66 / Vector2(span, float(spec.tall) * 4.0 * (1.0 - 2.0 * s)).length()
	one.plumes[0].emitting = up and head > -0.12 and s < 0.05
	one.plumes[1].emitting = up and head > 0.92 and s < 1.05


static func _arc(from: Vector3, to: Vector3, tall: float, s: float) -> Vector3:
	return from.lerp(to, s) + Vector3(0, tall * 4.0 * s * (1.0 - s), 0)
