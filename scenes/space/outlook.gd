extends Node3D

## What lies outside a ship that stands on its pad, lifts off or comes in to land: the real landing site, with
## whoever and whatever is there. Ship interiors are far above the worlds, so a second camera stands where the
## ship is and its picture hangs behind the windows. It also moves the ships that people beside the pads see.

const Path = preload("res://game/flight_path.gd")
const Galaxy = preload("res://game/galaxy.gd")
const Art = preload("res://game/art.gd")

const OWN_LAYER := 1 << 18 ## The own hull is drawn on this layer, which the camera outside does not see.
const PICTURE_AT := 380.0
const HAZE_AT := 34.0
const SMALLER := 0.55 ## Hulls on the pads are smaller than the rooms inside them.

var view: Node3D
var site := "" ## The landing site that can be seen from aboard, or nothing.
var pose := {} ## The own ship's pose while it launches or lands.
var veil := 0.0
var veil_color := Color.BLACK

var _port: SubViewport
var _eye: Camera3D
var _picture: MeshInstance3D
var _paint: ShaderMaterial
var _clocks := {} # slot -> [mode, seconds since it began]
var _flights := {} # slot -> effects around a ship that is on its way
var _airs := {} # environment -> [density, how much fog covers the sky]
var _flat := {} # environment -> the same without tone mapping, for the picture
var _terrain: Node
var _far := {} # camera -> how far it saw before


func _ready() -> void:
	process_priority = 100 # after every camera has moved
	_port = SubViewport.new()
	_port.use_hdr_2d = true
	_port.msaa_3d = Viewport.MSAA_4X
	_port.positional_shadow_atlas_size = 1024
	_port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_port)
	_eye = Camera3D.new()
	_eye.near = 0.2
	_eye.far = 3000.0
	_eye.cull_mask = 0xFFFFF & ~OWN_LAYER
	_port.add_child(_eye)
	_eye.current = true
	_picture = MeshInstance3D.new()
	_picture.mesh = QuadMesh.new()
	_picture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_picture.extra_cull_margin = 16000.0
	_paint = ShaderMaterial.new()
	_paint.shader = load("res://scenes/space/shaders/outlook.gdshader")
	_picture.material_override = _paint
	_picture.visible = false
	add_child(_picture)


## Before the view decides what to draw. data is the ship the player is aboard, or empty.
func step(data: Dictionary, delta: float) -> void:
	for slot: int in _clocks.keys():
		if not Fleet.ships.has(slot) or not str(Fleet.ships[slot].mode) in [Fleet.LAUNCHING, Fleet.LANDING]:
			_clocks.erase(slot)
			_end(slot)
	for slot: int in Fleet.ships:
		var other: Dictionary = Fleet.ships[slot]
		if str(other.mode) in [Fleet.LAUNCHING, Fleet.LANDING] and Galaxy.SITES.has(str(other.site)):
			_fly(slot, other, delta)
	pose = {}
	var next := ""
	veil = 0.0
	if not data.is_empty() and Galaxy.SITES.has(str(data.site)):
		if str(data.mode) == Fleet.DOCKED:
			next = str(data.site)
		elif _clocks.has(int(data.slot)):
			pose = Path.pose(str(data.mode), _clocks[int(data.slot)][1])
			veil = pose.haze
			if bool(pose.site):
				next = str(data.site)
	if not data.is_empty() and veil > 0.0:
		veil_color = _haze_color(str(data.site))
		if next.is_empty() and veil_color.v < 0.05:
			veil = pow(veil, 10.0)
	site = next


func _since(slot: int, data: Dictionary, delta: float) -> float:
	var whole := Path.LAUNCH_SEC if str(data.mode) == Fleet.LAUNCHING else Path.LAND_SEC
	var goal := clampf(whole - float(data.timer), 0.0, whole)
	if not _clocks.has(slot) or str(_clocks[slot][0]) != str(data.mode):
		_clocks[slot] = [str(data.mode), goal]
	var now: float = _clocks[slot][1] + delta
	now = goal if absf(goal - now) > 0.8 else lerpf(now, goal, 1.0 - exp(-3.0 * delta))
	_clocks[slot][1] = now
	return now


func _haze_color(at: String) -> Color:
	var air: Environment = view.environment_of(at)
	if _airs.has(air):
		return _airs[air][3] * air.fog_light_energy if _airs[air][2] else Color(0.004, 0.005, 0.011)
	return (air.fog_light_color * air.fog_light_energy) if air.fog_enabled else Color(0.004, 0.005, 0.011)


# --- ships on their way ------------------------------------------------------------------------

func _fly(slot: int, data: Dictionary, delta: float) -> void:
	var now := Path.pose(str(data.mode), _since(slot, data, delta))
	var hull: Node3D = view.world.hull(slot)
	if hull == null:
		return
	var base: Transform3D = view.world.ship_pose(data)
	var lift: float = now.lift
	hull.global_transform = base * Transform3D(Basis(Vector3.RIGHT, now.pitch), Vector3(0, lift, -float(now.ahead)))
	hull.visible = bool(now.site) or not view.place == "ship"
	hull.fold(lift > 5.0)
	if not _flights.has(slot):
		_flights[slot] = _dress(hull, base)
	var flight: Dictionary = _flights[slot]
	if not is_instance_valid(flight.fire):
		_flights.erase(slot)
		return
	var power: float = now.power
	view._burn(flight.fire, power)
	flight.lamp.light_energy = power * 7.0 * randf_range(0.9, 1.05)
	(flight.dust as GPUParticles3D).emitting = power > 0.35 and lift < 22.0
	flight.sound.volume_db = lerpf(-50.0, 4.0, sqrt(clampf(power / 1.5, 0.0, 1.0))) + AudioManager.sfx_volume_db + 6.0
	flight.sound.pitch_scale = 0.75 + 0.35 * power


## Flames, a glow, blown dust and the roar of the engines.
func _dress(hull: Node3D, base: Transform3D) -> Dictionary:
	var fire := Node3D.new()
	fire.position = Vector3(0, 1.8, -2.0)
	hull.add_child(fire)
	view._add_thrusters(fire, float(hull.LENGTHS.get(hull.hull_id, 13.0)), Color(0.4, 0.75, 1.0))
	for spot: Vector3 in [Vector3(-1.7, -0.6, -2.4), Vector3(1.7, -0.6, -2.4), Vector3(-1.7, -0.6, 2.6), Vector3(1.7, -0.6, 2.6)]:
		var flame := MeshInstance3D.new()
		flame.mesh = CylinderMesh.new()
		flame.mesh.top_radius = 0.34
		flame.mesh.bottom_radius = 0.08
		flame.mesh.height = 2.6
		flame.mesh.cap_top = false
		flame.mesh.cap_bottom = false
		flame.material_override = view.flame_paint(Color(0.45, 0.78, 1.0), 2.6, -1.0)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.position = spot + Vector3(0, -1.3, 0)
		fire.add_child(flame)
		fire.set_meta("lifters", fire.get_meta("lifters", []) + [flame])
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 0.2, 0)
	lamp.light_color = Color(0.55, 0.78, 1.0)
	lamp.omni_range = 26.0
	lamp.light_energy = 0.0
	fire.add_child(lamp)
	var dust := GPUParticles3D.new()
	dust.amount = 90
	dust.lifetime = 2.6
	dust.randomness = 0.5
	dust.emitting = false
	dust.visibility_aabb = AABB(Vector3(-40, -4, -40), Vector3(80, 30, 80))
	var how := ParticleProcessMaterial.new()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	how.emission_ring_axis = Vector3.UP
	how.emission_ring_radius = 5.0
	how.emission_ring_inner_radius = 2.0
	how.emission_ring_height = 0.2
	how.direction = Vector3.UP
	how.spread = 65.0
	how.initial_velocity_min = 1.0
	how.initial_velocity_max = 3.0
	how.radial_velocity_min = 7.0
	how.radial_velocity_max = 15.0
	how.damping_min = 2.0
	how.damping_max = 5.0
	how.gravity = Vector3(0, 0.6, 0)
	how.scale_min = 1.6
	how.scale_max = 4.5
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.25))
	grow.add_point(Vector2(1, 1))
	how.scale_curve = CurveTexture.new()
	how.scale_curve.curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	fade.add_point(0.15, Color(1, 1, 1, 0.5))
	how.color_ramp = GradientTexture1D.new()
	how.color_ramp.gradient = fade
	dust.process_material = how
	var puff := StandardMaterial3D.new()
	puff.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	puff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff.vertex_color_use_as_albedo = true
	puff.albedo_color = _dust_color(base.origin)
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color.WHITE)
	soft.gradient.set_color(1, Color(1, 1, 1, 0))
	puff.albedo_texture = soft
	dust.draw_pass_1 = QuadMesh.new()
	dust.draw_pass_1.material = puff
	add_child(dust)
	dust.global_position = base.origin + Vector3(0, 0.2, 0)
	var sound := AudioStreamPlayer3D.new()
	sound.stream = Art.sound("spaceEngineLow_001")
	if sound.stream != null:
		sound.stream = sound.stream.duplicate()
		sound.stream.set("loop", true)
	sound.unit_size = 26.0
	sound.max_distance = 420.0
	sound.volume_db = -50.0
	fire.add_child(sound)
	sound.play()
	return {"fire": fire, "lamp": lamp, "dust": dust, "sound": sound, "hull": hull}


func _dust_color(at: Vector3) -> Color:
	match str(Galaxy.SITES.get(Galaxy.site_at(at), {}).get("biome", "")):
		"moon":
			return Color(0.55, 0.55, 0.58)
		"desert":
			return Color(0.75, 0.45, 0.28)
		"ice":
			return Color(0.88, 0.94, 1.0)
		"alien":
			return Color(0.42, 0.36, 0.5)
	return Color(0.72, 0.7, 0.66)


func _end(slot: int) -> void:
	if not _flights.has(slot):
		return
	var flight: Dictionary = _flights[slot]
	_flights.erase(slot)
	if is_instance_valid(flight.fire):
		flight.fire.queue_free()
	if is_instance_valid(flight.hull):
		flight.hull.fold(false)
	if is_instance_valid(flight.dust):
		flight.dust.emitting = false
		get_tree().create_timer(3.0).timeout.connect(flight.dust.queue_free)


# --- the picture behind the windows ------------------------------------------------------------

func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var inside: bool = view.place == "ship" and camera != null
	var outside: bool = inside and view.chase and view.piloting()
	if view.pod.riding():
		site = view.pod.place if view.pod.place != "pod" else ""
		veil = view.pod.haze
		veil_color = _haze_color(str(view.pod.ride.site))
		_look_from(camera if not site.is_empty() else null)
		_thicken(not site.is_empty())
		_picture.visible = false
		_port.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var here := inside and not site.is_empty()
	for seen: Camera3D in _far.keys():
		if not is_instance_valid(seen) or seen != camera or not here or outside:
			if is_instance_valid(seen):
				seen.far = _far[seen]
			_far.erase(seen)
	_look_from(camera if here and outside else (_eye if here else null))
	_thicken(here)
	_picture.visible = inside and not outside and (here or veil > 0.0)
	_port.render_target_update_mode = SubViewport.UPDATE_ALWAYS if here and not outside else SubViewport.UPDATE_DISABLED
	if not inside:
		return
	_mark_hull()
	if not _picture.visible:
		return
	var size := get_viewport().get_visible_rect().size
	# Haze lies just outside the ship, before the planet. The picture of a site hangs far behind everything.
	var out: float = PICTURE_AT if here else HAZE_AT
	var tall := 2.0 * tan(deg_to_rad(camera.fov) * 0.5) * out
	(_picture.mesh as QuadMesh).size = Vector2(tall * size.x / maxf(1.0, size.y), tall) * 1.05
	_picture.global_transform = camera.get_camera_transform() * Transform3D(Basis.IDENTITY, Vector3(0, 0, -out))
	_paint.set_shader_parameter("veil", veil if not here else 0.0)
	_paint.set_shader_parameter("veil_color", veil_color)
	_paint.set_shader_parameter("live", 1.0 if here else 0.0)
	if not here:
		return
	# The rooms are above the worlds, which must not show below the picture.
	if not _far.has(camera):
		_far[camera] = camera.far
	camera.far = PICTURE_AT + 40.0
	var wanted := Vector2i(Vector2(get_viewport().size) * 0.8)
	if _port.size != wanted:
		_port.size = wanted
	_paint.set_shader_parameter("picture", _port.get_texture())
	var hull: Node3D = view.world.hull(view.slot)
	if hull == null:
		return
	var aboard: Transform3D = Transform3D(Basis.IDENTITY, Galaxy.ship_origin(view.slot)).affine_inverse() * camera.get_camera_transform()
	aboard.origin = aboard.origin * SMALLER + Vector3(0, 2.2, 0)
	aboard.origin.y = maxf(aboard.origin.y, 1.4)
	_eye.global_transform = hull.global_transform * aboard
	_eye.fov = camera.fov
	var air: Environment = view.environment_of(site)
	if not _flat.has(air):
		var plain := air.duplicate() as Environment
		plain.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		plain.tonemap_exposure = 1.0
		plain.glow_enabled = false
		plain.adjustment_enabled = false
		plain.set_meta("source", air)
		_flat[air] = plain
	var flat: Environment = _flat[air]
	flat.fog_density = air.fog_density
	flat.fog_sky_affect = air.fog_sky_affect
	flat.fog_enabled = air.fog_enabled
	flat.fog_light_color = air.fog_light_color
	flat.ambient_light_color = air.ambient_light_color
	flat.ambient_light_energy = air.ambient_light_energy
	_eye.environment = flat


## The ground and the people of a site are drawn finer near whoever looks, so they must know who that is.
func _look_from(camera: Camera3D) -> void:
	if Art.outlook == camera:
		return
	Art.outlook = camera
	if _terrain == null:
		_terrain = view.world.get_node_or_null("Terrain3D")
	if _terrain != null and _terrain.has_method("set_camera"):
		_terrain.set_camera(camera if camera != null else get_viewport().get_camera_3d())


## Climbing, the air closes in until nothing is left but haze. That is where the site gives way to space.
func _thicken(here: bool) -> void:
	for air: Environment in _airs.keys():
		if not here or veil <= 0.0 or air != view.environment_of(site):
			air.fog_density = _airs[air][0]
			air.fog_sky_affect = _airs[air][1]
			air.fog_enabled = _airs[air][2]
			air.fog_light_color = _airs[air][3]
			_airs.erase(air)
	if not here or veil <= 0.0:
		return
	var air: Environment = view.environment_of(site)
	if not _airs.has(air):
		_airs[air] = [air.fog_density, air.fog_sky_affect, air.fog_enabled, air.fog_light_color]
	air.fog_enabled = true
	air.fog_light_color = veil_color / maxf(0.01, air.fog_light_energy)
	# Where there is no air everything stays clear until the very end, planets like stars, and then goes dark together.
	var thick := veil if _airs[air][2] else smoothstep(0.85, 1.0, veil)
	air.fog_density = lerpf(_airs[air][0] if _airs[air][2] else 0.0, 0.06, thick * thick * thick)
	air.fog_sky_affect = lerpf(_airs[air][1], 1.0, veil) if _airs[air][2] else thick


## The camera outside stands inside the ship's own hull, so it must not see that.
func _mark_hull() -> void:
	var hull: Node3D = view.world.hull(view.slot)
	if hull == null:
		return
	var count := hull.find_children("*", "VisualInstance3D", true, false)
	if int(hull.get_meta("marked", -1)) == count.size():
		return
	hull.set_meta("marked", count.size())
	for part: VisualInstance3D in count:
		if not part is Light3D:
			part.layers = OWN_LAYER


func _exit_tree() -> void:
	Art.outlook = null
