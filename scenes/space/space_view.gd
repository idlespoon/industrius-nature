extends Node3D

## What one client sees around it: which sky and light apply where the player stands, and everything
## outside the windows of the ship they are in. Ships never really move, so the stars move instead.

const Galaxy = preload("res://game/galaxy.gd")
const Layout = preload("res://game/ship_layout.gd")
const Art = preload("res://game/art.gd")
const ShipHull = preload("res://scenes/space/ship_hull.gd")
const PlanetSite = preload("res://scenes/space/planet_site.gd")
const PilotHud = preload("res://scenes/space/pilot_hud.gd")
const StarMap = preload("res://scenes/space/star_map.gd")
const LandingPicker = preload("res://scenes/space/landing_picker.gd")
const ServicePanel = preload("res://scenes/space/service_panel.gd")
const Outlook = preload("res://scenes/space/outlook.gd")
const SpeedDust = preload("res://scenes/space/speed_dust.gd")
const Look = preload("res://scenes/look/look.gd")
const FlightPath = preload("res://game/flight_path.gd")
const PodView = preload("res://scenes/space/pod_view.gd")
const StructurePanel = preload("res://scenes/structures/structure_panel.gd")

## Things further than this are drawn closer and smaller, so they stay inside the camera's range.
const NEAR_SHELL := 2200.0
const FAR_SHELL := 1650.0 ## Everything beyond is drawn within this much more, whatever its distance.
const STAR_DIR := Vector3(0.45, 0.32, 0.6)
const SHIP_SIZE := 26.0

var world: Node3D
var place := "" # site id, or "ship"
var slot := -1
var hud: Control
var map: Control
var picker: LandingPicker
var services: Control
var land: Control
var pos := Vector3.ZERO
var rot := Quaternion.IDENTITY
var chase := false
var _shown := ""

var _environment: WorldEnvironment
var _sun: DirectionalLight3D
var _home_environment: Environment
var _home_sun := {}
var _space_environment: Environment
var _site_environments := {}
var _haze := {} # environment -> its fog at ground level
var _sky: ShaderMaterial
var _space: Node3D
var _drawn := {} # key -> Node3D
var _drawn_system := ""
var _camera: Camera3D
var _own_hull: Node3D
var _own_hull_id := ""
var _boosting := false
var _warp := 0.0
var _shake := 0.0
var _fade: ColorRect
var _was_pilot := false
var _engine: AudioStreamPlayer
var _effects: Array[AudioStreamPlayer] = []
var _next_effect := 0
var _stood := Vector3.INF ## Where the player was a moment ago.
var _music_name := "none yet"
var _danger_until := 0
var _music_check := 0.0
var _dust: MultiMeshInstance3D
var _stick := Vector2.ZERO
var _throttle := 0.0
var _send_left := 0.0
var _bolts := []
var _outlook: Node3D
var pod: Node3D
var _seat_from := Transform3D()
var _seat_blend := 1.0 ## 0 where the player stood, 1 in the seat
var _leaving := 0.0

const SEAT_SEC := 1.3


func setup(galaxy_world: Node3D) -> void:
	world = galaxy_world
	_environment = world.get_node("WorldEnvironment")
	_sun = world.get_node("Sun")
	_home_environment = Look.home()
	_environment.environment = _home_environment
	Look.sunlight(_sun)
	_home_sun = {"basis": _sun.basis, "color": _sun.light_color, "energy": _sun.light_energy * 1.5}
	_space_environment = _make_environment("moon")
	_space_environment.ambient_light_color = Color(0.66, 0.76, 0.9)
	_space_environment.ambient_light_energy = 0.95
	_space_environment.ambient_light_sky_contribution = 0.0
	_sky = _space_environment.sky.sky_material
	_space = Node3D.new()
	_space.name = "Outside"
	add_child(_space)
	_camera = Camera3D.new()
	_camera.far = 9000.0
	_camera.near = 0.08
	_camera.fov = 72.0
	add_child(_camera)
	_outlook = Outlook.new()
	_outlook.view = self
	_outlook.name = "Outlook"
	add_child(_outlook)
	var layer := CanvasLayer.new()
	layer.layer = 12
	add_child(layer)
	hud = PilotHud.new()
	hud.view = self
	hud.visible = false
	layer.add_child(hud)
	var top := CanvasLayer.new()
	top.layer = 30
	add_child(top)
	map = StarMap.new()
	map.view = self
	map.visible = false
	top.add_child(map)
	picker = LandingPicker.new()
	picker.visible = false
	picker.chosen.connect(func(_site: String, index: int, _at: Vector3) -> void: order("land", str(index)))
	top.add_child(picker)
	services = ServicePanel.new()
	services.view = self
	services.visible = false
	top.add_child(services)
	land = StructurePanel.new()
	land.view = self
	land.visible = false
	top.add_child(land)
	pod = PodView.new()
	pod.view = self
	pod.name = "PodView"
	add_child(pod)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)
	_engine = _player_for("spaceEngineLow_001", true, -60.0)
	for _i in 6:
		_effects.append(AudioStreamPlayer.new())
		add_child(_effects[-1])
	Fleet.ship_event.connect(_on_ship_event)
	Fleet.signals.log_found.connect(func(system: String, count: int) -> void: hud.show_log(system, count))
	Fleet.combat.shot_fired.connect(_on_shot)
	Fleet.combat.burst.connect(_on_burst)


func _player_for(sound: String, loop: bool, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	var stream := Art.sound(sound)
	if stream != null and loop:
		stream = stream.duplicate()
		stream.set("loop", true)
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	return player


## These sounds were set by ear at the usual effects volume, half way up the slider.
func _loudness() -> float:
	return AudioManager.sfx_volume_db + 6.0


## Several can sound at once, so a door does not cut off the guns.
func play(sound: String, volume := -8.0, wait := 0.0) -> void:
	if wait > 0.0:
		get_tree().create_timer(wait).timeout.connect(play.bind(sound, volume))
		return
	var player := _effects[_next_effect]
	_next_effect = (_next_effect + 1) % _effects.size()
	player.stream = Art.sound(sound)
	player.volume_db = volume + _loudness()
	if player.stream != null:
		player.play()


## Doors and lifts put the player somewhere else at once. That is when they are heard.
func _doors(at: Vector3) -> void:
	var before := _stood
	_stood = at
	if not before.is_finite() or at.distance_to(before) < 5.0:
		return
	var from_ship := Galaxy.ship_slot_at(before)
	if slot >= 0 and from_ship == slot:
		play("forceField_001", -20.0)
		play("doorOpen_002", -12.0, 0.25)
	elif slot >= 0 or from_ship >= 0: # the airlock
		play("doorOpen_000", -8.0)
		play("thrusterFire_004", -26.0, 0.12)
		play("doorClose_000", -9.0, 0.75)
	elif (at.y > 300.0) != (before.y > 300.0): # the front door of a home or a building
		play("doorOpen_001", -11.0)
		play("doorClose_002", -12.0, 0.6)


func ship() -> Dictionary:
	return Fleet.ship(slot)


func piloting() -> bool:
	return not ship().is_empty() and int(ship().pilot) == multiplayer.get_unique_id()


func blocks_input() -> bool:
	return map != null and (pod.panel_open() or map.visible or services.visible or land.visible or picker.visible)


func handle_cancel() -> bool:
	if pod.panel_open():
		pod.close_panel()
		return true
	if services.visible:
		services.close()
		return true
	if land.visible:
		land.close()
		return true
	if picker.visible:
		picker.close()
		return true
	if map.visible:
		map.close()
		return true
	return false


func open_map(ship_slot: int) -> void:
	map.open(ship_slot)


# --- places ------------------------------------------------------------------------------------

func _make_environment(biome_id: String) -> Environment:
	var biome: Dictionary = PlanetSite.BIOMES[biome_id]
	var env := Environment.new()
	var sky := Sky.new()
	var material := ShaderMaterial.new()
	material.shader = load("res://scenes/space/shaders/sky.gdshader")
	material.set_shader_parameter("sky_top", biome.top)
	material.set_shader_parameter("sky_horizon", biome.horizon)
	material.set_shader_parameter("air", biome.air)
	material.set_shader_parameter("stars", biome.stars)
	material.set_shader_parameter("star_dir", STAR_DIR.normalized())
	sky.sky_material = material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = (biome.horizon as Color).lerp(Color(0.7, 0.75, 0.85), 0.6)
	env.ambient_light_energy = float(biome.ambient)
	env.fog_enabled = float(biome.fog) > 0.001
	if env.fog_enabled:
		env.fog_light_color = biome.fog_color
		env.fog_density = float(biome.fog)
		env.fog_sky_affect = 0.0
	Look.breathe(env, material, biome_id, biome.flat, float(biome.fog))
	return env


func _enter(next: String) -> void:
	place = next
	var in_ship := place in ["ship", "pod"]
	_show_site(place)
	_space.visible = in_ship
	if in_ship:
		_environment.environment = _space_environment
	elif place == "industria" or place.is_empty():
		_environment.environment = _home_environment
		_light(Galaxy.HOME_SITE)
	else:
		_environment.environment = environment_of(place)
		_light(place)
	_choose_music()


## The sky and the air of a landing site.
func environment_of(site: String) -> Environment:
	if site == Galaxy.HOME_SITE or not Galaxy.SITES.has(site):
		return _home_environment
	if not _site_environments.has(site):
		var spec: Dictionary = Galaxy.SITES[site]
		_site_environments[site] = _make_environment(str(spec.get("biome", "moon")))
		var material: ShaderMaterial = _site_environments[site].sky.sky_material
		material.set_shader_parameter("nebula", Galaxy.SYSTEMS[str(spec.system)].nebula)
		material.set_shader_parameter("star_color", Galaxy.SYSTEMS[str(spec.system)].star_color)
	return _site_environments[site]


func _light(site: String) -> void:
	if site == Galaxy.HOME_SITE:
		_sun.basis = _home_sun.basis
		_sun.light_color = _home_sun.color
		_sun.light_energy = _home_sun.energy
		_home_environment.sky.sky_material.set_shader_parameter("star_dir", _sun.basis.z.normalized())
		return
	var spec: Dictionary = Galaxy.SITES[site]
	_sun.look_at_from_position(Vector3.ZERO, -STAR_DIR)
	_sun.light_color = Galaxy.SYSTEMS[str(spec.system)].star_color
	_sun.light_energy = float(PlanetSite.BIOMES[str(spec.get("biome", "moon"))].sun)


## Only the world the player is on is drawn, or the one outside the windows of their ship.
func _show_site(site: String) -> void:
	_shown = site
	world.set_valley_visible(site == Galaxy.HOME_SITE)
	for id: String in world.sites:
		world.sites[id].visible = id == site
		if id == site:
			world.sites[id].show_art()


## Stays true a little after the last raider is gone, so the music does not flip back and forth.
func _raider_near() -> bool:
	for id: int in Fleet.combat.raiders:
		var raider: Dictionary = Fleet.combat.raiders[id]
		if str(raider.system) == str(ship().system) and (raider.pos as Vector3).distance_to(ship().pos) < 1300.0:
			_danger_until = Time.get_ticks_msec() + 12000
	return Time.get_ticks_msec() < _danger_until


func _choose_music() -> void:
	var wanted := ""
	if place == "pod" or pod != null and pod.riding():
		wanted = "Airy"
	elif place == "ship":
		wanted = "Airy" if not Fleet.in_space(ship()) else ("Urgent" if _raider_near() else "Pulse")
	elif place == "meridian":
		wanted = "Sector"
	elif place != "industria" and not place.is_empty():
		wanted = "Transmission"
	if wanted == _music_name:
		return
	_music_name = wanted
	AudioManager.set_scene_music(wanted)


func _process(delta: float) -> void:
	var me: Node3D = Fleet.player_of(multiplayer.get_unique_id())
	if me == null:
		return
	slot = Galaxy.ship_slot_at(me.global_position)
	var next := "ship" if slot >= 0 else Galaxy.site_at(me.global_position)
	pod.step(delta)
	if pod.riding():
		next = pod.place
	if next != place:
		_enter(next)
	_outlook.step(ship() if place == "ship" else {}, delta)
	if place == "ship" and _shown != _outlook.site:
		_show_site(_outlook.site)
	for other: int in Fleet.ships:
		var inside: Node3D = world.interior(other)
		if inside != null:
			inside.set_art_visible(other == slot)
			inside.visible = other == slot and not (chase and piloting())
	var home: int = Fleet.homes.index_at(me.global_position)
	for index: int in Fleet.homes.homes:
		var rooms: Node3D = world.home_rooms(index)
		if rooms != null:
			rooms.set_art_visible(index == home)
			rooms.visible = index == home
	# High up in a home the air is clear, so the window shows the land below instead of mist. No mist gets into the rooms of a building.
	var air := _environment.environment
	if not _haze.has(air):
		_haze[air] = air.fog_density
	air.fog_density = float(_haze[air]) * (0.12 if home >= 0 else (0.0 if place != "ship" and me.global_position.y > 300.0 else 1.0))
	if not pod.riding():
		_doors(me.global_position)
	var data := ship()
	if place == "pod":
		_warp = 0.0
		_draw_space(pod.ship())
	if place == "ship" and not data.is_empty():
		_follow(data, delta)
		_draw_space(data)
	_pilot(me, data, delta)
	_sounds(data, delta)
	_music_check -= delta
	if _music_check <= 0.0:
		_music_check = 1.0
		_choose_music()
	_step_bolts(delta)
	if map.visible:
		map.queue_redraw()


## Smooths the ship's pose between server updates.
func _follow(data: Dictionary, delta: float) -> void:
	var goal: Vector3 = data.pos
	var turn: Quaternion = data.rot
	if goal.distance_to(pos) > (4000.0 if str(data.mode) == Fleet.ORBIT and bool(data.get("gliding", false)) else 400.0) and _outlook.pose.is_empty():
		pos = goal
		rot = turn
	pos += rot * Vector3.FORWARD * float(data.speed) * delta
	pos = pos.lerp(goal, 1.0 - exp(-6.0 * delta))
	rot = rot.slerp(turn, 1.0 - exp(-14.0 * delta)).normalized()
	var mode := str(data.mode)
	_warp = move_toward(_warp, 1.0 if mode == Fleet.WARPING and float(data.timer) < Fleet.WARP_SEC - 0.8 else 0.0, delta * 1.6)
	_shake = maxf(0.0, _shake - delta * 1.4)
	if mode in [Fleet.LAUNCHING, Fleet.LANDING]:
		_shake = maxf(_shake, 0.35)
	_fade.color.a = move_toward(_fade.color.a, 0.0, delta * 2.5)
	# Out of the air and up to the orbit, or down from it to the edge of the air.
	if not _outlook.pose.is_empty() and Galaxy.SITES.has(str(data.site)):
		var spec: Dictionary = Galaxy.SITES[str(data.site)]
		var body: Dictionary = Galaxy.body(str(spec.system), str(spec.body))
		var orbit: Vector3 = Galaxy.orbit_point(str(spec.system), str(spec.body), int(data.slot))
		var down := ((body.at as Vector3) - orbit).normalized()
		var edge: Vector3 = (body.at as Vector3) - down * (float(body.radius) * (1.12 if float(body.radius) > 2.0 else 1.0) + 60.0)
		if mode == Fleet.LAUNCHING:
			pos = edge.lerp(orbit, float(_outlook.pose.space))
			rot = Quaternion(Basis.looking_at(-down + Vector3(0, 0.15, 0), Vector3.UP))
		else:
			# Nose to the place first, then towards it, faster and faster.
			var done := 1.0 - float(_outlook.pose.space)
			pos = goal.lerp(edge, pow(done, 1.7))
			rot = turn.slerp(Quaternion(Basis.looking_at(down + Vector3(0, 0.05, 0.001), Vector3.UP)), smoothstep(0.0, 0.55, done)).normalized()


# --- outside the windows -----------------------------------------------------------------------

func _draw_space(data: Dictionary) -> void:
	_space.global_position = _eye()
	var system := str(data.system)
	if _drawn_system != system:
		_clear_drawn()
		_drawn_system = system
		_sky.set_shader_parameter("nebula", Galaxy.SYSTEMS[system].nebula)
		_sky.set_shader_parameter("star_color", Galaxy.SYSTEMS[system].star_color)
	var view := rot
	_sky.set_shader_parameter("turn", Basis(view))
	_sky.set_shader_parameter("warp", _warp)
	if _dust == null:
		_dust = SpeedDust.new()
		_space.add_child(_dust)
	_dust.step(float(data.speed), rot, 1.0 if place == "ship" and _warp < 0.05 else 0.0, get_process_delta_time())
	_space.visible = place == "pod" or place == "ship" and _outlook.site.is_empty()
	if not _outlook.site.is_empty():
		_light(_outlook.site)
		return
	_sky.set_shader_parameter("air", 0.0)
	_sky.set_shader_parameter("stars", 1.0)
	_sun.basis = Basis(view.inverse()) * Basis.looking_at(-STAR_DIR)
	_sun.light_color = Galaxy.SYSTEMS[system].star_color
	_sun.light_energy = 1.6
	if _warp > 0.0: # the light at the end of the tunnel, not the star that was left behind
		_sun.basis = Basis(_sun.basis.get_rotation_quaternion().slerp(Quaternion(Basis.looking_at(Vector3(0, -0.35, 1.0))), _warp))
		_sun.light_color = _sun.light_color.lerp(Color(0.45, 0.68, 1.0), _warp)
	var seen := {}
	if _warp < 0.6:
		var bodies: Dictionary = Galaxy.SYSTEMS[system].bodies
		for id: String in bodies:
			if str(bodies[id].kind) == "belt":
				continue
			var node := _body(id, bodies[id])
			_set_out(node, bodies[id].at, float(bodies[id].radius) if str(bodies[id].kind) != "station" else 1.0, Quaternion.IDENTITY)
			seen["body " + id] = true
		var rocks: Array = Fleet.combat.rocks(system)
		for i in rocks.size():
			if not Fleet.combat.rock_there(system, i):
				continue
			seen["rock %d" % i] = true
			_set_out(_rock(i, rocks[i]), rocks[i].at, 1.0, Quaternion(Vector3(0.3, 1, 0.2).normalized(), i * 1.7 + Time.get_ticks_msec() * 0.00002 * (1 + i % 4)))
		for id: String in Fleet.signals.found:
			var entry: Dictionary = Fleet.signals.found[id]
			if str(entry.system) == system:
				var key := "signal " + id
				seen[key] = true
				var turn: Quaternion = entry.turn
				_set_out(_derelict(key, entry), entry.pos, 1.0, turn * Quaternion(Vector3.UP, Time.get_ticks_msec() * 0.00003))
		for id: int in Fleet.combat.raiders:
			var raider: Dictionary = Fleet.combat.raiders[id]
			if str(raider.system) == system:
				var key := "raider %d" % id
				seen[key] = true
				_glide(_vessel(key, str(raider.model), SHIP_SIZE * 0.8), raider)
		for other: int in Fleet.ships:
			var ship_data: Dictionary = Fleet.ships[other]
			if other != slot and str(ship_data.system) == system and str(ship_data.mode) in [Fleet.FLYING, Fleet.ORBIT]:
				var key := "ship %d %s" % [other, ship_data.hull_id]
				seen[key] = true
				_glide(_vessel(key, str(ship_data.hull_id), SHIP_SIZE), ship_data)
	for key: String in _drawn.keys():
		if not seen.has(key):
			_drawn[key].queue_free()
			_drawn.erase(key)


## Puts something at its place in space as seen from this ship.
func _set_out(node: Node3D, at: Vector3, size: float, turn: Quaternion) -> void:
	var away := rot.inverse() * (at - pos)
	var shrink := _shrink(away.length())
	node.transform = Transform3D(Basis(rot.inverse() * turn).scaled(Vector3.ONE * size * shrink), away * shrink)


## Distant things are drawn nearer and smaller. Keeps their order: further ones stay further.
func _shrink(far: float) -> float:
	if far <= NEAR_SHELL:
		return 1.0
	var past := far - NEAR_SHELL
	return (NEAR_SHELL + past * FAR_SHELL / (past + FAR_SHELL)) / far


## Where something in space is on the screen, and how wide around if it is a ball: for the marks over the view.
func on_screen(camera: Camera3D, at: Vector3, radius := 0.0) -> Dictionary:
	var away: Vector3 = rot.inverse() * (at - pos)
	var shrink := _shrink(away.length())
	var point := _eye() + away * shrink
	var at_screen := camera.unproject_position(point)
	var wide := 0.0
	if radius > 0.0:
		# Towards the edge of the picture a ball is drawn wider and farther out than its middle.
		var area := camera.get_viewport().get_visible_rect().size
		var focus := area.y * 0.5 / tan(deg_to_rad(camera.fov) * 0.5)
		var half := asin(minf(radius * shrink / maxf(camera.global_position.distance_to(point), 0.01), 0.99))
		var off := (-camera.global_basis.z).angle_to(point - camera.global_position)
		if off + half < 1.3:
			var outer := tan(off + half) * focus
			var inner := tan(off - half) * focus
			wide = (outer - inner) * 0.5
			at_screen = area * 0.5 + (at_screen - area * 0.5).normalized() * (outer + inner) * 0.5
		else:
			wide = area.y
	return {"seen": not camera.is_position_behind(point), "at": at_screen, "far": away.length(), "wide": wide}


func _glide(node: Node3D, data: Dictionary) -> void:
	var goal: Vector3 = data.pos
	var at: Vector3 = node.get_meta("at", goal)
	var turn: Quaternion = node.get_meta("turn", data.rot)
	var delta := get_process_delta_time()
	at += turn * Vector3.FORWARD * float(data.speed) * delta
	at = goal if at.distance_to(goal) > 300.0 else at.lerp(goal, 1.0 - exp(-6.0 * delta))
	turn = turn.slerp(data.rot, 1.0 - exp(-8.0 * delta)).normalized()
	node.set_meta("at", at)
	node.set_meta("turn", turn)
	_burn(node, _power(data))
	_set_out(node, at, 1.0, turn)


func _keep(key: String, node: Node3D) -> Node3D:
	_drawn[key] = node
	if node.get_parent() == null:
		_space.add_child(node)
	return node


func _body(id: String, spec: Dictionary) -> Node3D:
	var key := "body " + id
	if _drawn.has(key):
		return _drawn[key]
	if str(spec.kind) == "station":
		var holder := Node3D.new()
		_space.add_child(holder)
		var wheel: Node3D = load("res://scenes/space/station_model.gd").new()
		holder.add_child(wheel)
		return _keep(key, holder)
	var ball := MeshInstance3D.new()
	ball.mesh = SphereMesh.new()
	ball.mesh.radial_segments = 256
	ball.mesh.rings = 128
	ball.mesh.radius = 1.0
	ball.mesh.height = 2.0
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = load("res://scenes/space/shaders/planet.gdshader")
	var site := str(spec.get("site", ""))
	var biome: Dictionary = load("res://game/frontier.gd").biome(Galaxy.SITES[site]) if Galaxy.is_wild(site) else {}
	if biome.is_empty() and Galaxy.SITES.has(site):
		biome = PlanetSite.BIOMES.get(str(Galaxy.SITES[site].biome) if Galaxy.SITES[site].has("biome") else "", {})
	Look.planet(material, id, spec, biome)
	material.set_shader_parameter("star_color", Galaxy.SYSTEMS[_drawn_system].star_color)
	ball.material_override = material
	ball.set_meta("lit", true)
	var air: Color = spec.get("air", Color.BLACK)
	if air.get_luminance() > 0.05: # its glow reaches a little beyond the edge
		var halo := MeshInstance3D.new()
		halo.mesh = ball.mesh
		halo.scale = Vector3.ONE * 1.05
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shine := ShaderMaterial.new()
		shine.shader = load("res://scenes/space/shaders/halo.gdshader")
		shine.set_shader_parameter("air", air)
		shine.set_shader_parameter("rim", 1.05)
		halo.material_override = shine
		halo.set_meta("lit", true)
		ball.add_child(halo)
	if bool(spec.get("rings", false)) and ResourceLoader.exists(Art.ESSENTIALS + "Prop_PlanetRings.gltf"):
		Art.place(ball, Art.ESSENTIALS + "Prop_PlanetRings.gltf", Transform3D(Basis(Vector3.RIGHT, 0.35).scaled(Vector3.ONE * 0.0125), Vector3.ZERO))
	return _keep(key, ball)


func _rock(index: int, spec: Dictionary) -> Node3D:
	var key := "rock %d" % index
	if _drawn.has(key):
		return _drawn[key]
	var node := Art.place_sized(_space, Art.NATURE + "Rock_%d.gltf" % (index % 4 + 1), float(spec.radius) * 2.2)
	for child in node.get_children():
		child.position.y -= float(spec.radius)
	PlanetSite._tinted(node, {"iron_ore": Color(0.42, 0.36, 0.34), "copper_ore": Color(0.58, 0.36, 0.22), "stone": Color(0.5, 0.62, 0.72), "scrap_metal": Color(0.34, 0.32, 0.4)}.get(str(spec.ore), Color(0.4, 0.4, 0.4)))
	return _keep(key, node)


func _vessel(key: String, model: String, size: float) -> Node3D:
	if _drawn.has(key):
		return _drawn[key]
	var holder := Node3D.new()
	_space.add_child(holder)
	ShipHull.model(holder, model, size, Vector3(0, -2, 0))
	_add_thrusters(holder, size, Color(1.0, 0.35, 0.2) if key.begins_with("raider") else Color(0.4, 0.75, 1.0))
	return _keep(key, holder)


## A dead ship: scorched, dark and with one lamp still blinking.
func _derelict(key: String, entry: Dictionary) -> Node3D:
	if _drawn.has(key):
		return _drawn[key]
	var kind: Dictionary = Fleet.signals.KINDS[str(entry.kind)]
	var holder := Node3D.new()
	_space.add_child(holder)
	var hull: Node3D = ShipHull.model(holder, str(entry.model), float(kind.size))
	if hull != null and str(entry.kind) != "distress":
		for mesh: MeshInstance3D in hull.find_children("*", "MeshInstance3D", true, false):
			for i in mesh.mesh.get_surface_count():
				var base := mesh.get_active_material(i) as BaseMaterial3D
				if base != null:
					var burnt := base.duplicate() as BaseMaterial3D
					burnt.albedo_color = Color(0.42, 0.44, 0.5) if str(entry.kind) == "lost" else Color(0.34, 0.27, 0.23)
					burnt.emission_enabled = false
					mesh.set_surface_override_material(i, burnt)
	var color: Color = {"wreck": Color(1.0, 0.6, 0.3), "cache": Color(0.4, 1.0, 0.7), "distress": Color(1.0, 0.25, 0.2), "lost": Color(0.8, 0.6, 1.0)}[str(entry.kind)]
	var lamp := MeshInstance3D.new()
	lamp.mesh = SphereMesh.new()
	lamp.mesh.radius = float(kind.size) * 0.035
	lamp.mesh.height = float(kind.size) * 0.07
	lamp.position.y = float(kind.size) * 0.2
	lamp.material_override = Art.tint(color, 6.0)
	holder.add_child(lamp)
	var blink := lamp.create_tween().set_loops()
	blink.tween_property(lamp, "scale", Vector3.ONE * 0.05, 0.7).set_delay(0.5)
	blink.tween_property(lamp, "scale", Vector3.ONE, 0.12)
	return _keep(key, holder)


## How hard a ship's engines burn: 0 at rest, 1 at full throttle, more with boost or while the jump drive runs.
func _power(data: Dictionary) -> float:
	match str(data.get("mode", Fleet.FLYING)):
		Fleet.DOCKED, Fleet.ORBIT:
			return 0.0
		Fleet.WARPING:
			return 1.5
		Fleet.LAUNCHING, Fleet.LANDING:
			return float(_outlook.pose.get("power", 0.4)) if int(data.get("slot", -1)) == slot else 0.6
	if int(data.get("slot", -1)) == slot and piloting():
		return _throttle * (1.6 if _boosting else 1.0)
	if data.has("throttle"):
		return float(data.throttle) * (1.6 if bool(data.get("boost", false)) else 1.0)
	return clampf(float(data.get("speed", 0.0)) / 110.0, 0.0, 1.2)


## Flames grow and shrink with the engines and are gone when those are off.
func _burn(holder: Node3D, power: float) -> void:
	var now := lerpf(float(holder.get_meta("burn", 0.0)), power, 1.0 - exp(-7.0 * get_process_delta_time()))
	holder.set_meta("burn", now)
	for flame: Node3D in holder.get_meta("lifters", []):
		flame.visible = now > 0.03
		flame.scale = Vector3(1, maxf(0.02, minf(now, 1.2) * randf_range(0.8, 1.1)), 1)
	for flame: Node3D in holder.get_meta("flames", []):
		flame.visible = now > 0.03
		var long := maxf(0.02, now * randf_range(0.93, 1.07))
		flame.scale = Vector3(0.45 + 0.55 * minf(now, 1.3), long, 0.45 + 0.55 * minf(now, 1.3))
		flame.position.z = float(flame.get_meta("root")) + float(flame.get_meta("long")) * 0.5 * long


func _add_thrusters(holder: Node3D, size: float, color: Color) -> void:
	for x in [-0.075, 0.075]:
		var flame := MeshInstance3D.new()
		flame.mesh = CylinderMesh.new()
		flame.mesh.top_radius = size * 0.003
		flame.mesh.bottom_radius = size * 0.022
		flame.mesh.height = size * 0.3
		flame.mesh.radial_segments = 24
		flame.mesh.cap_top = false
		flame.mesh.cap_bottom = false
		flame.rotation.x = PI * 0.5
		flame.position = Vector3(x * size, 0.4, size * 0.48)
		flame.material_override = flame_paint(color, size * 0.3)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.set_meta("long", size * 0.3)
		flame.set_meta("root", size * 0.33)
		flame.visible = false
		holder.add_child(flame)
		holder.set_meta("flames", holder.get_meta("flames", []) + [flame])


static func flame_paint(color: Color, long: float, way := 1.0) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://scenes/space/shaders/flame.gdshader")
	paint.set_shader_parameter("tone", color)
	paint.set_shader_parameter("long", long)
	paint.set_shader_parameter("way", way)
	return paint


func _clear_drawn() -> void:
	for key: String in _drawn:
		_drawn[key].queue_free()
	_drawn.clear()


# --- pilot -------------------------------------------------------------------------------------

func _pilot(me: Node3D, data: Dictionary, delta: float) -> void:
	var flying := piloting() and place == "ship"
	if flying:
		me.set("held_by", "ship")
		# Every frame, because new gear shows the body again.
		if me.has_node("Visual"):
			me.get_node("Visual").visible = false
	elif str(me.held_by) == "ship":
		me.set("held_by", "")
	if flying != _was_pilot:
		_was_pilot = flying
		hud.visible = flying
		_stick = Vector2.ZERO
		_throttle = float(data.get("throttle", 0.0))
		if me.has_node("Visual"):
			me.get_node("Visual").visible = not flying
		if flying:
			var stood := get_viewport().get_camera_3d()
			_seat_from = _aboard(stood.get_camera_transform()) if stood != null and place == "ship" else Transform3D(Basis.IDENTITY, Layout.SEAT_EXIT + Vector3(0, 1.8, 0))
			_seat_blend = 0.0
			_camera.fov = stood.fov if stood != null else 76.0
			_camera.current = true
			play("doorClose_002", -20.0)
		elif me.has_node("CameraRig/SpringArm3D/Camera3D"):
			_leaving = 1.0 if place == "ship" and not chase else 0.0
			chase = false
			if _leaving <= 0.0:
				me.get_node("CameraRig/SpringArm3D/Camera3D").current = true
			_fade.color.a = 0.0
	if not flying:
		_camera.environment = null
		if _own_hull != null:
			_own_hull.visible = false
		if _leaving > 0.0 and me.has_node("CameraRig/SpringArm3D/Camera3D"):
			var home: Camera3D = me.get_node("CameraRig/SpringArm3D/Camera3D")
			_leaving = move_toward(_leaving, 0.0, delta / (SEAT_SEC * 0.7))
			var way := smoothstep(0.0, 1.0, 1.0 - _leaving)
			_camera.global_transform = _camera.global_transform.interpolate_with(home.get_camera_transform(), way)
			_camera.fov = lerpf(_camera.fov, home.fov, way)
			if _leaving <= 0.0 or place != "ship":
				_leaving = 0.0
				home.current = true
		return
	_seat_blend = move_toward(_seat_blend, 1.0, delta / SEAT_SEC)
	hud.modulate.a = smoothstep(0.6, 1.0, _seat_blend)
	_place_camera(data)
	if picker.visible and (str(data.mode) != Fleet.FLYING or Fleet.landable(data).is_empty()):
		picker.close() # the ship has been moved meanwhile
	var busy := map.visible or picker.visible or not Session.steering() or bool(me._ui != null and me._ui.is_blocking()) or bool(me._chat != null and me._chat.open)
	var roll := 0.0
	var boost := false
	var firing := false
	if busy:
		_stick = Vector2.ZERO
	else:
		_throttle = clampf(_throttle + (Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")) * delta * 0.8, 0.0, 1.0)
		roll = Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
		boost = Input.is_action_pressed("sprint")
		firing = Input.is_action_pressed("attack")
		if Input.is_action_just_pressed("jump"):
			order({Fleet.DOCKED: "launch", Fleet.ORBIT: "launch", Fleet.LAUNCHING: "skip", Fleet.LANDING: "skip"}.get(str(data.mode), "stop"))
			_throttle = 0.0
		if Input.is_action_just_pressed("build_lock"):
			_choose_landing(data)
		if Input.is_action_just_pressed("pickup_object"):
			order("salvage")
		if Input.is_action_just_pressed("crouch"):
			chase = not chase
		if Input.is_action_just_pressed("star_map"):
			open_map(slot)
		if Input.is_action_just_pressed("interact"):
			Fleet.request_leave_seat.rpc_id(1)
	if not str(data.course).is_empty():
		_throttle = 0.5
	if str(data.mode) in [Fleet.DOCKED, Fleet.LAUNCHING, Fleet.LANDING, Fleet.ORBIT]:
		_stick = Vector2.ZERO
		_throttle = 0.0
	_boosting = boost
	_stick = _stick.move_toward(Vector2.ZERO, delta * 0.35)
	_send_left -= delta
	if _send_left <= 0.0:
		_send_left = 0.033
		Fleet.pilot_input.rpc_id(1, Vector3(-_stick.y, -_stick.x, roll), _throttle, boost, firing)


## An uncharted world has several places to come down: the pilot picks one while the ship waits.
func _choose_landing(data: Dictionary) -> void:
	var near: String = Fleet.landable(data)
	var site := str(Galaxy.body(str(data.system), near).get("site", ""))
	if str(data.mode) != Fleet.FLYING or not Galaxy.is_wild(site):
		order("land")
		return
	order("stop")
	_throttle = 0.0
	picker.open(site)


func order(what: String, target := "") -> void:
	Fleet.request_flight.rpc_id(1, what, target)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and piloting() and not map.visible and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_stick = (_stick + event.relative * 0.0032 * Session.mouse_sensitivity).limit_length(1.0)


func stick() -> Vector2:
	return _stick


## Where this ship is drawn. The outside view stands well away from the deck, so nothing aboard shows.
func _eye() -> Vector3:
	if place == "pod":
		return pod.EYE
	return Galaxy.ship_origin(slot) - Vector3(0, 700.0 if chase and piloting() else 0.0, 0)


func _aboard(at: Transform3D) -> Transform3D:
	return Transform3D(Basis.IDENTITY, -Galaxy.ship_origin(slot)) * at


func _place_camera(data: Dictionary) -> void:
	var at := _eye()
	var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.05
	var on_site: bool = chase and not _outlook.site.is_empty()
	_camera.environment = environment_of(_outlook.site) if on_site else null
	if chase:
		var hull_id := str(data.hull_id)
		if _own_hull == null or _own_hull_id != hull_id:
			if _own_hull != null:
				_own_hull.queue_free()
			_own_hull_id = hull_id
			_own_hull = Node3D.new()
			add_child(_own_hull)
			ShipHull.model(_own_hull, hull_id, SHIP_SIZE, Vector3(0, -2, 0))
			_add_thrusters(_own_hull, SHIP_SIZE, Color(0.4, 0.75, 1.0))
		_own_hull.visible = not on_site
		if on_site:
			_watch_from_site(jitter)
			return
		_burn(_own_hull, _power(data))
		_own_hull.global_transform = Transform3D(Basis.from_euler(Vector3(-_stick.y * 0.18, -_stick.x * 0.18, -_stick.x * 0.4)), at)
		_camera.global_transform = Transform3D(Basis(Vector3.RIGHT, -0.13), at + Vector3(_stick.x * 1.5, 9.0, 34.0) + jitter * 8.0)
		_camera.fov = 68.0 + 10.0 * clampf(float(data.speed) / 700.0, 0.0, 1.0)
		return
	if _own_hull != null:
		_own_hull.visible = false
	# Just behind the glass, so the frame of the window stays in view.
	var seat := Transform3D(Basis.from_euler(Vector3(-0.075 - _stick.y * 0.05, -_stick.x * 0.06, 0)), Layout.SEAT + Vector3(0, 1.75, -0.35) + jitter)
	var wide := 76.0 + 6.0 * clampf(float(data.speed) / 700.0, 0.0, 1.0)
	if _seat_blend < 1.0:
		var way := smoothstep(0.0, 1.0, _seat_blend)
		seat = _seat_from.interpolate_with(seat, way)
		wide = lerpf(_camera.fov, wide, way)
	_camera.global_transform = Transform3D(Basis.IDENTITY, at) * seat
	_camera.fov = wide


## The outside view of a ship on its pad, or on its way up or down. Buildings and hills do not get in the way.
func _watch_from_site(jitter: Vector3) -> void:
	var hull: Node3D = world.hull(slot)
	if hull == null:
		return
	var long := float(ShipHull.LENGTHS.get(_own_hull_id, 13.0)) / SHIP_SIZE
	var yaw := Basis(Vector3.UP, world.ship_pose(ship()).basis.get_euler().y)
	var middle: Vector3 = hull.global_transform * Vector3(0, 3.0, -2.0)
	# The camera swings along with the nose, so the ship stays in the middle of the picture.
	var from := middle + yaw * Basis(Vector3.RIGHT, hull.rotation.x * 0.5) * (Vector3(0, 9.0, 34.0) * long)
	var ray := PhysicsRayQueryParameters3D.create(middle + Vector3.UP * 2.0, from, 1)
	ray.exclude = hull.find_children("*", "CollisionObject3D", true, false).map(func(body: CollisionObject3D) -> RID: return body.get_rid())
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		from = (hit.position as Vector3).move_toward(middle, 0.8)
	var look := yaw * Basis(Vector3.RIGHT, -0.13 + hull.rotation.x * 0.5)
	_camera.global_transform = Transform3D(look, from + jitter * 5.0)
	_camera.fov = 68.0


# --- effects -----------------------------------------------------------------------------------

func _on_ship_event(event_slot: int, kind: String, text: String) -> void:
	if event_slot != slot or place != "ship":
		return
	hud.say(text, kind == "alert" or kind == "wreck")
	if not piloting():
		var me: Node3D = Fleet.player_of(multiplayer.get_unique_id())
		if me != null and kind != "alert":
			me.show_build_message(text)
	match kind:
		"launch", "land":
			play("thrusterFire_002", -6.0)
		"warp":
			play("forceField_002", -4.0)
		"arrive":
			play("forceField_000", -8.0)
			_shake = 0.2
			_throttle = 0.25
		"hold": # the engines stay off, or the ship drifts past the place it was sent to
			play("forceField_000", -14.0)
			_throttle = 0.0
		"docked":
			play("impactMetal_002", -10.0)
			play("doorClose_001", -8.0, 0.35)
		"wreck":
			play("explosionCrunch_003", -2.0)
			_shake = 1.0
		"alert":
			play("computerNoise_002", -14.0)
	_choose_music()


func _on_shot(system: String, from: Vector3, to: Vector3, hostile: bool, hit: bool) -> void:
	if place != "ship" or system != str(ship().get("system", "")):
		return
	var bolt := MeshInstance3D.new()
	bolt.mesh = BoxMesh.new()
	bolt.mesh.size = Vector3(0.7, 0.7, 26.0)
	bolt.material_override = Art.tint(Color(1.0, 0.25, 0.15) if hostile else Color(0.3, 1.0, 0.75), 5.0)
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_space.add_child(bolt)
	var mine := not hostile and from.distance_to(pos) < 60.0
	_bolts.append({"node": bolt, "from": from, "to": to, "t": 0.0, "time": clampf(from.distance_to(to) / 3200.0, 0.05, 0.5), "hit": hit, "hostile": hostile, "side": randf_range(-4, 4) if mine else 0.0})
	if mine:
		play("laserSmall_002", -14.0)
	elif hostile and not hit and to.distance_to(pos) < 260.0:
		play("laserRetro_002", -22.0)
	elif hostile and hit and to.distance_to(pos) < 60.0:
		_shake = maxf(_shake, 0.5)
		play("forceField_004" if float(ship().shield) > 1.0 else "impactMetal_003", -8.0)
		hud.flash()


func _step_bolts(delta: float) -> void:
	for bolt: Dictionary in _bolts.duplicate():
		bolt.t = float(bolt.t) + delta / float(bolt.time)
		if float(bolt.t) >= 1.0:
			bolt.node.queue_free()
			_bolts.erase(bolt)
			if bool(bolt.hit):
				_spark(bolt.to, 7.0)
			continue
		var at: Vector3 = (bolt.from as Vector3).lerp(bolt.to, float(bolt.t))
		var way: Vector3 = (bolt.to as Vector3) - (bolt.from as Vector3)
		if way.length() < 1.0:
			continue
		var turn := Quaternion(Basis.looking_at(way.normalized(), Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT))
		_set_out(bolt.node, at + turn * Vector3(float(bolt.side) * (1.0 - float(bolt.t)), 0, 0), 1.0, turn)


func _on_burst(system: String, at: Vector3, size: float) -> void:
	if place != "ship" or system != str(ship().get("system", "")):
		return
	for _i in 7:
		_spark(at + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * size * 0.8, size * randf_range(0.6, 1.5))
	if at.distance_to(pos) < 1500.0:
		play("explosionCrunch_001", -10.0)


func _spark(at: Vector3, size: float) -> void:
	var ball := MeshInstance3D.new()
	ball.mesh = SphereMesh.new()
	ball.mesh.radial_segments = 16
	ball.mesh.rings = 8
	var material := Art.tint(Color(1.0, 0.6, 0.25, 0.9), 5.0)
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ball.material_override = material
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_space.add_child(ball)
	_set_out(ball, at, size * 0.3, Quaternion.IDENTITY)
	var tween := ball.create_tween()
	tween.set_parallel()
	tween.tween_property(ball, "scale", ball.scale * 4.0, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.5)
	tween.tween_property(material, "emission_energy_multiplier", 0.0, 0.5)
	tween.chain().tween_callback(ball.queue_free)


func _sounds(data: Dictionary, delta: float) -> void:
	var goal := -60.0
	var pitch := 0.7
	if place == "ship" and not data.is_empty() and Fleet.in_space(data):
		var power := clampf(_power(data) / 1.6, 0.0, 1.0)
		goal = lerpf(-42.0, -14.0, sqrt(power))
		pitch = 0.75 + power * 0.7
	_engine.volume_db = move_toward(_engine.volume_db, goal + _loudness(), delta * 40.0)
	_engine.pitch_scale = lerpf(_engine.pitch_scale, pitch, 1.0 - exp(-3.0 * delta))
	if _engine.stream != null and not _engine.playing and goal > -55.0:
		_engine.play()
