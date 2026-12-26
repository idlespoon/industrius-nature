extends Node3D

## Something burning its way down, the crater it leaves, and the crates around it. See net/skyfall.gd.

const Fx = preload("res://scenes/combat/combat_fx.gd")
const VehicleLook = preload("res://scenes/vehicles/vehicle_look.gd")
const KIT := "res://art/vehicles/tidewater/"
const MODELS := {
	"satellite": [KIT + "satelliteDish_large.glb", 5.0],
	"pod": ["res://art/vehicles/kenney/craft_cargoB.glb", 7.0],
	"meteor": ["res://assets/scifi_runtime/worlds/kenney/meteor_detailed.glb", 5.0],
}
const CRATE := "res://art/world/scifi/Prop_Crate3.gltf"
const FROM := Vector3(260, 420, 180)
## How long the last, visible part of the fall takes.
const SEEN_SECONDS := 14.0
const EMBER := Color(1.0, 0.55, 0.2)

var _lands := 0
var _down := false
var _fire: Node3D
var _trail: CPUParticles3D
var _wreck: Node3D
var _crates: Array[Node3D] = []


func build(fall: Dictionary) -> void:
	global_position = fall.at
	_lands = Time.get_ticks_msec() + roundi(float(fall.lands) * 1000.0)
	_fire = Node3D.new()
	add_child(_fire)
	var ball := MeshInstance3D.new()
	ball.mesh = SphereMesh.new()
	(ball.mesh as SphereMesh).radius = 2.2
	(ball.mesh as SphereMesh).height = 4.4
	ball.material_override = Fx.glow(Color(1.0, 0.75, 0.4), 6.0)
	_fire.add_child(ball)
	_trail = _smoke(Color(1.0, 0.6, 0.25, 0.8), Color(0.25, 0.23, 0.22, 0.0), 120, 3.5, 5.0)
	_trail.gravity = Vector3.ZERO
	_fire.add_child(_trail)
	_fire.position = FROM
	_fire.visible = false
	_wreck = Node3D.new()
	_wreck.visible = false
	add_child(_wreck)
	var spec: Array = MODELS[str(fall.kind)]
	var model := _model(str(spec[0]), float(spec[1]))
	# Half buried, nose down.
	model.rotation = Vector3(0.5, 1.1, 0.3)
	model.position.y = -0.6
	_wreck.add_child(model)
	for i in mini(8, int(fall.left)):
		var way := Vector2.from_angle(TAU * i / 8.0 + 0.3) * (4.4 + (i % 3) * 0.9)
		var crate := _model(CRATE, 1.1)
		crate.position = Vector3(way.x, 0.0, way.y)
		crate.rotation = Vector3(0.12 * (i % 2), i * 1.7, 0.1)
		_wreck.add_child(crate)
		_crates.append(crate)
	var smoke := _smoke(Color(0.3, 0.28, 0.27, 0.55), Color(0.3, 0.3, 0.3, 0.0), 46, 7.0, 4.5)
	smoke.direction = Vector3.UP
	smoke.initial_velocity_min = 5.0
	smoke.initial_velocity_max = 7.0
	_wreck.add_child(smoke)
	var beam := MeshInstance3D.new()
	var pole := CylinderMesh.new()
	pole.top_radius = 0.3
	pole.bottom_radius = 0.6
	pole.height = 90.0
	beam.mesh = pole
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	light.albedo_color = Color(EMBER, 0.3)
	beam.material_override = light
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position.y = 45.0
	_wreck.add_child(beam)
	if float(fall.lands) <= 0.0:
		_land(false)


func update(fall: Dictionary) -> void:
	for i in _crates.size():
		_crates[i].visible = i < int(fall.left)
	if float(fall.lands) <= 0.0 and not _down:
		_land(true)


func leave() -> void:
	var tween := create_tween()
	tween.tween_property(self, "position:y", position.y - 6.0, 3.0)
	tween.tween_callback(queue_free)


func _process(_delta: float) -> void:
	if _down:
		return
	var left := (_lands - Time.get_ticks_msec()) / 1000.0
	_fire.visible = left < SEEN_SECONDS
	_trail.emitting = _fire.visible
	_fire.position = FROM * clampf(left / SEEN_SECONDS, 0.0, 1.0)


func _land(loud: bool) -> void:
	_down = true
	_fire.visible = false
	_trail.emitting = false
	_wreck.visible = true
	if loud:
		var world := get_tree().current_scene
		Fx.burst(world, global_position + Vector3.UP, EMBER, 11.0)
		Fx.ring(world, global_position + Vector3.UP * 0.4, EMBER, 22.0, 0.9)
		Fx.sound("explosionCrunch_000", global_position, 8.0, 400.0)
	Fx.scorch(get_tree().current_scene, global_position + Vector3.UP * 0.05, Color(0.05, 0.04, 0.04), 12.0)


func _model(path: String, size: float) -> Node3D:
	var out := Node3D.new()
	if not ResourceLoader.exists(path):
		var rock := MeshInstance3D.new()
		rock.mesh = SphereMesh.new()
		rock.scale = Vector3.ONE * size * 0.5
		out.add_child(rock)
		return out
	var art := (load(path) as PackedScene).instantiate() as Node3D
	out.add_child(art)
	var box := VehicleLook.bounds(art, out)
	var by := size / maxf(0.01, maxf(box.size.x, maxf(box.size.y, box.size.z)))
	art.scale *= by
	var middle := box.get_center() * by
	art.position = Vector3(-middle.x, -box.position.y * by, -middle.z)
	return out


func _smoke(from: Color, to: Color, amount: int, life: float, size: float) -> CPUParticles3D:
	var dots := CPUParticles3D.new()
	dots.amount = amount
	dots.lifetime = life
	dots.local_coords = false
	dots.spread = 14.0
	dots.gravity = Vector3(0.6, 0.4, 0)
	dots.initial_velocity_min = 0.5
	dots.initial_velocity_max = 2.0
	dots.scale_amount_min = 0.6
	dots.scale_amount_max = 1.4
	var puff := QuadMesh.new()
	puff.size = Vector2(size, size)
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
	fade.set_color(0, from)
	fade.set_color(1, to)
	dots.color_ramp = fade
	dots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return dots
