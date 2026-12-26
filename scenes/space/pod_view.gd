extends Node3D

## Pods on this player's screen: the ones that come and go outside, and the ride itself. The rider's body waits in a
## cabin far away, but the camera travels with the pod through the real place, so everything out there is as it is.

const Galaxy = preload("res://game/galaxy.gd")
const Path = preload("res://game/pod_path.gd")
const Clock = preload("res://game/clock.gd")
const Look = preload("res://scenes/space/pod_look.gd")
const Art = preload("res://game/art.gd")
const Keys = preload("res://game/keys.gd")
const PodPanel = preload("res://scenes/space/pod_panel.gd")

const EYE := Vector3(19250, 2250, -500) ## Where the cabin is while only space is outside.

var view: Node3D
var ride := {} ## Our own ride, or empty.
var place := "" ## What is outside: a site, or "pod" for space.
var haze := 0.0

var _pods := {} # ride id -> Node3D
var _cabin: Node3D
var _camera: Camera3D
var _veil: MeshInstance3D
var _panel: Control
var _turn := Vector2.ZERO # yaw and pitch of the head
var _lean := 0.0
var _hum: AudioStreamPlayer
var _said := {} # sounds of this ride that were played
var _since := -INF
var _hint: Label
var _rode := false
var _shade: ColorRect
var _air: ShaderMaterial
var _air_quad: MeshInstance3D
var _flow := 0.0
var _kick := 0.0 ## A jolt that dies away.
var _dock: Node3D


func _ready() -> void:
	_cabin = Look.cabin()
	_cabin.visible = false
	add_child(_cabin)
	_camera = Camera3D.new()
	_camera.near = 0.05
	_camera.far = 9000.0
	_camera.fov = 78.0
	_cabin.add_child(_camera)
	_veil = MeshInstance3D.new()
	_veil.mesh = QuadMesh.new()
	(_veil.mesh as QuadMesh).size = Vector2(60, 40)
	var paint := ShaderMaterial.new()
	paint.shader = load("res://scenes/space/shaders/outlook.gdshader")
	_veil.material_override = paint
	_veil.position = Vector3(0, 0, -9.0)
	_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_veil.visible = false
	_camera.add_child(_veil)
	_air_quad = MeshInstance3D.new()
	_air_quad.mesh = _veil.mesh
	_air = ShaderMaterial.new()
	_air.shader = load("res://scenes/space/shaders/pod_air.gdshader")
	_air.render_priority = 1
	_air_quad.material_override = _air
	_air_quad.position = Vector3(0, 0, -8.0)
	_air_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_air_quad.visible = false
	_camera.add_child(_air_quad)
	_hum = view._player_for("spaceEngineLow_002", true, -60.0)
	var layer := CanvasLayer.new()
	layer.layer = 13
	add_child(layer)
	_shade = ColorRect.new()
	_shade.color = Color(0, 0, 0, 0)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_shade)
	_hint = Label.new()
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -52
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 14)
	_hint.add_theme_color_override("font_color", Color(0.8, 0.95, 1.0, 0.85))
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_hint.add_theme_constant_override("outline_size", 4)
	_hint.visible = false
	layer.add_child(_hint)
	var top := CanvasLayer.new()
	top.layer = 30
	add_child(top)
	_panel = PodPanel.new()
	_panel.view = view
	_panel.visible = false
	top.add_child(_panel)
	Fleet.pods.offered.connect(_panel.show_ships)


func riding() -> bool:
	return not ride.is_empty()


func panel_open() -> bool:
	return _panel != null and _panel.visible


func close_panel() -> void:
	_panel.close()


func ship() -> Dictionary:
	return Fleet.ship(int(ride.get("slot", -1)))


## Before the view decides what to draw.
func step(delta: float) -> void:
	var mine: Dictionary = Fleet.pods.ride_of(multiplayer.get_unique_id())
	if not mine.is_empty() and (ride.is_empty() or int(ride.id) != int(mine.id)):
		_board(mine)
	elif mine.is_empty() and riding():
		_step_out()
	if riding():
		ride = mine
		_ride(delta)
	_shade.color.a = move_toward(_shade.color.a, 0.0, delta * 2.2)
	_outside(delta)


# --- our own ride ------------------------------------------------------------------------------

func _board(mine: Dictionary) -> void:
	ride = mine
	_turn = Vector2.ZERO
	_lean = 0.0
	_said.clear()
	_since = -INF
	_kick = 0.0
	_flow = 0.0
	_cabin.visible = true
	_camera.current = true
	_shade.color.a = 1.0
	var me: Node3D = Fleet.player_of(multiplayer.get_unique_id())
	if me != null:
		me.set("held_by", "pod")
		if me.has_node("Visual"):
			me.get_node("Visual").visible = false
	(_cabin.get_meta("title") as Label3D).text = ("TO  %s" % str(ship().get("name", "YOUR SHIP"))) if bool(ride.up) else ("TO  %s" % str(Galaxy.SITES[str(ride.site)].name))
	view.play("doorClose_001", -10.0, 0.35)
	view.play("computerNoise_001", -18.0, 0.9)


func _step_out() -> void:
	var up := bool(ride.up)
	var data := ship()
	ride = {}
	place = ""
	haze = 0.0
	_rode = true
	_cabin.visible = false
	_veil.visible = false
	_air_quad.visible = false
	if is_instance_valid(_dock):
		_dock.queue_free()
	_dock = null
	_hint.visible = false
	_hum.stop()
	_shade.color.a = 1.0
	var me: Node3D = Fleet.player_of(multiplayer.get_unique_id())
	if me != null:
		if str(me.held_by) == "pod":
			me.set("held_by", "")
		if me.has_node("Visual"):
			me.get_node("Visual").visible = true
		if me.has_node("CameraRig/SpringArm3D/Camera3D"):
			me.get_node("CameraRig/SpringArm3D/Camera3D").current = true
	if up and not data.is_empty():
		view.pos = data.pos
		view.rot = data.rot
	view.play("doorOpen_000", -9.0)


func _ride(delta: float) -> void:
	var up := bool(ride.up)
	var goal := Clock.now() - float(ride.start)
	# The clock runs on by itself and only leans towards the server's, so the ride never stutters.
	_since = goal if absf(goal - _since) > 0.6 else lerpf(_since + delta, goal, 1.0 - exp(-2.0 * delta))
	var now := Path.pose(up, _since)
	haze = now.haze
	var me: Node3D = Fleet.player_of(multiplayer.get_unique_id())
	if me != null and me.has_node("Visual"):
		me.get_node("Visual").visible = false
	if not _camera.current:
		_camera.current = true
	place = str(ride.site) if bool(now.site) else "pod"
	# What the body feels: a push when it leaves, a shiver through the air, a thump at the end.
	var wait := bool(ride.get("waiting", false))
	var into := _since if up else Path.DOWN_SEC - _since
	var push := smoothstep(0.0, 0.25, into) * (1.0 - smoothstep(0.6, 3.0, into)) * (1.0 if up else 0.55) if not wait else 0.0
	var airless := str(Galaxy.SITES[str(ride.site)].kind) == "station" or str(Galaxy.SITES[str(ride.site)].get("biome", "")) == "moon" or str(Galaxy.SITES[str(ride.site)].get("wild", "")) == "husk"
	var rush := smoothstep(2.0, 4.0, into) * (1.0 - smoothstep(6.6, 8.2, into)) if not wait and not airless else 0.0
	var heat := 0.0 if up or wait or airless else smoothstep(4.6, 7.4, _since) * (1.0 - smoothstep(8.2, 10.4, _since))
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-7.0 * delta))
	if up and into >= 0.0 and not _said.has("kick") or not up and not wait and into <= 0.12 and not _said.has("kick"):
		_said["kick"] = true
		_kick = 1.0
	var shake := float(now.power) * 0.0015 + push * 0.011 + rush * 0.006 + heat * 0.009
	var fov := 78.0 + push * 6.0 + rush * 2.0
	_camera.fov = lerpf(_camera.fov, fov, 1.0 - exp(-9.0 * delta))
	_flow += delta * (90.0 if up else -120.0)
	_air_quad.visible = rush > 0.01 or heat > 0.01
	_air.set_shader_parameter("cloud", rush)
	_air.set_shader_parameter("heat", heat)
	_air.set_shader_parameter("flow", _flow)
	_air.set_shader_parameter("tint", (view._outlook._haze_color(str(ride.site)) as Color).lightened(0.45))
	if bool(now.site):
		var base: Transform3D = ride.at
		# Out of the tube the pod leans over, so that the land it leaves or comes to lies in front of the window.
		_lean = lerpf(_lean, -0.62 * smoothstep(7.0, 34.0, float(now.lift)), 1.0 - exp(-4.0 * delta))
		_cabin.global_transform = Transform3D(base.basis * Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, _lean), base.origin + Vector3(0, float(now.lift), 0))
	else:
		_cabin.global_transform = Transform3D(Basis.IDENTITY, EYE)
		_lean = 0.0 if up else -0.62 # behind the haze nobody sees it change
		_fly(float(now.space), up)
	_camera.transform = Transform3D(Basis(Vector3.UP, _turn.x) * Basis(Vector3.RIGHT, _turn.y) * Basis(Vector3.BACK, randf_range(-1, 1) * shake * 0.5), Vector3(randf_range(-1, 1) * shake, 1.45 + randf_range(-1, 1) * shake - _kick * 0.045, 0.3))
	_colors(up, wait)
	_veil.visible = not bool(now.site) and haze > 0.0
	var paint := _veil.material_override as ShaderMaterial
	paint.set_shader_parameter("veil", haze)
	# The air is bright near the ground and dark where it ends.
	var thin := smoothstep(0.0, 1.0, (_since if up else Path.DOWN_SEC - _since) - Path.SITE_SEC)
	paint.set_shader_parameter("veil_color", (view._outlook._haze_color(str(ride.site)) as Color).lerp(Color(0.02, 0.05, 0.13), thin))
	_instruments(now, up)
	_noises(now, up, delta)
	_hint.visible = _rode and _since < Path.seconds(up) - 2.0
	_hint.text = Keys.say("[{jump}]  Skip the ride")
	if _rode and Input.is_action_just_pressed("jump") and not view.map.visible and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Fleet.pods.request_skip.rpc_id(1)


## Along the edge of the world to the ship, or away from it and down. way: 0 at the edge of the air, 1 at the airlock.
func _fly(way: float, up: bool) -> void:
	var data := ship()
	if data.is_empty():
		return
	var spec: Dictionary = Galaxy.SITES[str(ride.site)]
	var end: Vector3 = data.pos
	var tail := (data.rot as Quaternion) * Vector3(0, -0.4, 13.0) # the airlock is at the stern
	var body: Dictionary = Galaxy.body(str(spec.system), str(spec.body))
	var hatch := end + tail
	var dock := hatch + tail.normalized() * 4.2
	if not is_instance_valid(_dock):
		_dock = Look.hatch()
		view._space.add_child(_dock)
	_dock.visible = str(data.system) == str(spec.system) or way > 0.0
	view._set_out(_dock, hatch, 1.0, data.rot)
	Look.blink(_dock, _since)
	var out := (end - (body.at as Vector3)).normalized() if str(data.system) == str(spec.system) else Vector3.UP
	var side := out.cross((data.rot as Quaternion) * Vector3.RIGHT).normalized()
	if side.dot(tail) < 0.0:
		side = -side
	# From close above the world, however high the ship is, so that the world grows on the way down.
	var high := clampf(end.distance_to(body.at) - float(body.radius), 120.0, 900.0) if str(data.system) == str(spec.system) else 160.0
	var from := dock + side * (180.0 + high * 0.5) - out * high * 0.72
	var bend := dock + tail.normalized() * 90.0
	var t := 1.0 - pow(1.0 - way, 2.2) if up else 1.0 - pow(1.0 - way, 1.7)
	var at := from.lerp(bend, t).lerp(bend.lerp(dock, t), t)
	view.pos = at
	if bool(ride.get("waiting", false)):
		way = 1.0
	var ahead := (hatch + (data.rot as Quaternion) * Vector3(0, -0.15 - 0.75 * smoothstep(0.7, 1.0, way), 0) - at).normalized()
	if not up:
		# Away from the ship and over to the world below.
		# The edge of that world stays a little above the middle of the window and swells as the pod falls towards it.
		var below := (side * 0.62 - out * 0.8).normalized()
		if str(data.system) == str(spec.system):
			var middle := (body.at as Vector3) - at
			var edge := asin(clampf(float(body.radius) / maxf(middle.length(), 1.0), 0.0, 0.98))
			var along := (side - middle.normalized() * side.dot(middle.normalized())).normalized()
			var angle := edge - 0.16
			below = middle.normalized() * cos(angle) + along * sin(angle)
		ahead = ((data.rot as Quaternion) * Vector3(0.25, -0.1, 1.0)).normalized().slerp(below, smoothstep(1.0, 0.7, way))
	var top := out.slerp(((data.rot as Quaternion) * Vector3.UP).normalized(), smoothstep(0.15, 0.8, way)) if up else out
	view.rot = Quaternion(Basis.looking_at(ahead, top))


func _instruments(now: Dictionary, up: bool) -> void:
	var big: Label3D = _cabin.get_meta("big")
	var small: Label3D = _cabin.get_meta("small")
	var left := Path.seconds(up) - _since
	# How high it is, on a scale that suits a world: slowly at first, a hundred kilometres where the air ends.
	var share := clampf((_since if up else left) / Path.seconds(up), 0.0, 1.0)
	var metres := float(now.lift) * (1.0 + pow(float(now.lift) / 60.0, 3.0)) if bool(now.site) else lerpf(95000.0, 420000.0, float(now.space))
	if bool(ride.get("waiting", false)):
		big.text = "ALIGNING" + ".".repeat(int(_since * -3.0 + Time.get_ticks_msec() * 0.003) % 4)
		small.text = "WAITING FOR A CLEAR WAY DOWN"
		share = 1.0
	elif _since < 0.0:
		big.text = "DEPARTURE  %d" % ceili(-_since)
		small.text = "DOOR SEALED"
	else:
		big.text = "%d m" % roundi(metres) if metres < 1000.0 else "%d km" % roundi(metres / 1000.0)
		small.text = ("CLIMBING" if up else "BRAKING") if bool(now.site) else ("DOCKING" if up and float(now.space) > 0.6 else ("ON COURSE" if up else "DESCENDING"))
	(_cabin.get_meta("dot") as Node3D).position.x = lerpf(-0.21, 0.21, share)


## The keys at the rider's sides follow the ride: amber under power, cyan on course, green at the ship.
func _colors(up: bool, wait: bool) -> void:
	var color := Color(1.0, 0.6, 0.2)
	if wait or up and _since > Path.SITE_SEC + 1.0 or not up and _since < 4.5:
		color = Color(0.35, 0.9, 1.0)
	if up and _since > Path.UP_SEC - 2.0 or not up and _since > Path.DOWN_SEC - 1.2:
		color = Color(0.35, 1.0, 0.55)
	var keys := _cabin.get_meta("keys") as StandardMaterial3D
	keys.albedo_color = keys.albedo_color.lerp(color, 0.08)
	keys.emission = keys.albedo_color


func _noises(now: Dictionary, up: bool, delta: float) -> void:
	var power: float = now.power
	if not _hum.playing:
		_hum.volume_db = -60.0
		_hum.play()
	_hum.volume_db = move_toward(_hum.volume_db, lerpf(-44.0, -13.0, sqrt(clampf(power, 0.0, 1.0))) + view._loudness(), delta * 60.0)
	_hum.pitch_scale = 0.8 + power * 0.5
	for cue: Array in [[0.0, "thrusterFire_003", -10.0], [Path.seconds(up) - 0.25, "impactMetal_001", -14.0]]:
		if _since >= float(cue[0]) and not _said.has(cue[1]):
			_said[cue[1]] = true
			view.play(cue[1], cue[2])


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and riding() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_turn -= event.relative * 0.0022 * Session.mouse_sensitivity
		_turn = Vector2(clampf(_turn.x, -1.9, 1.9), clampf(_turn.y, -0.75, 0.7))


# --- pods that others see ----------------------------------------------------------------------

func _outside(delta: float) -> void:
	var now := Clock.now()
	var seen: String = view._shown
	var by_station := {}
	for id: int in Fleet.pods.rides:
		var one: Dictionary = Fleet.pods.rides[id]
		if str(one.site) != seen:
			continue
		if not by_station.has(str(one.station)):
			by_station[str(one.station)] = []
		by_station[str(one.station)].append(one)
		var pose := Path.pose(bool(one.up), now - float(one.start))
		var shown := bool(pose.site) and (one.exit as Vector3).is_finite() and not (riding() and int(ride.id) == id)
		if not _pods.has(id):
			if not shown:
				continue
			var fresh := Look.pod()
			Look.dress(fresh)
			add_child(fresh)
			var roar := AudioStreamPlayer3D.new()
			roar.stream = Art.sound("thrusterFire_002" if bool(one.up) else "thrusterFire_004")
			roar.unit_size = 9.0
			roar.max_distance = 160.0
			fresh.add_child(roar)
			fresh.set_meta("roar", roar)
			_pods[id] = fresh
		var node: Node3D = _pods[id]
		node.visible = shown
		var base: Transform3D = one.at
		node.global_transform = Transform3D(base.basis, base.origin + Vector3(0, float(pose.lift), 0))
		Look.burn(node, float(pose.power) if shown else 0.0)
		if shown and float(pose.power) > 0.05 and not node.has_meta("roared"):
			node.set_meta("roared", true)
			var roar: AudioStreamPlayer3D = node.get_meta("roar")
			roar.volume_db = AudioManager.sfx_volume_db
			roar.play()
	for id: int in _pods.keys():
		if not Fleet.pods.rides.has(id) or str(Fleet.pods.rides[id].site) != seen:
			_pods[id].queue_free()
			_pods.erase(id)
	for station: Node3D in Fleet.pods.stations():
		if station.is_visible_in_tree():
			Look.step_station(station, by_station.get(station.key, []), now, delta, Path)
			if riding() and str(ride.station) == str(station.key): # the shell round the rider would stand in the window
				var part: Dictionary = station.looks[int(ride.tube)]
				if bool(ride.up) and _since < 1.0 or not bool(ride.up) and _since > Path.DOWN_SEC - 1.0:
					(part.pod as Node3D).visible = false
	if riding() and place == str(ride.site):
		for id: int in _pods: # of others who leave through the same tube before
			if (_pods[id] as Node3D).global_position.distance_to(_cabin.global_position) < 2.2:
				_pods[id].visible = false
