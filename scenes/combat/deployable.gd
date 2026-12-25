extends Node3D

## A sentry turret or a shield dome. The server fires the turret; clients only turn and draw it.

const CombatRays = preload("res://game/combat_rays.gd")
const Fx = preload("res://scenes/combat/combat_fx.gd")
const TURRET_RANGE := 24.0
const DOME_RADIUS := 4.5

var kit: Node
var kind := "sentry"
var time_left := 30.0
var color := Color.ORANGE
var _head: Node3D
var _fire := 0.6


func _ready() -> void:
	add_to_group("deployable")
	if kind == "dome":
		add_to_group("shield_dome")
	_head = Node3D.new()
	_head.position.y = 0.95
	add_child(_head)
	if Fx.shown():
		_draw_sentry() if kind == "sentry" else _draw_dome()


func _physics_process(delta: float) -> void:
	time_left -= delta
	if time_left <= 0.0 or kit == null or not is_instance_valid(kit):
		if Fx.shown():
			Fx.sparks(get_parent(), global_position + Vector3.UP * 0.6, color, 12, 1.0)
		queue_free()
		return
	if kind != "sentry":
		return
	var target := nearest_target()
	if target == null:
		_head.rotation.y += delta * 0.7
		return
	var body := CombatRays.body_of(target)
	var aim: Vector3 = (body.low + body.high) * 0.5
	var flat := aim - _head.global_position
	_head.rotation.y = lerp_angle(_head.rotation.y, atan2(-flat.x, -flat.z) - global_rotation.y, 1.0 - exp(-12.0 * delta))
	_fire -= delta
	if _fire <= 0.0 and kit.multiplayer.is_server():
		_fire = 0.28
		kit.turret_fire(self, _head.global_position + flat.normalized() * 0.5, target, aim)


func nearest_target() -> Node3D:
	var best: Node3D = null
	var best_dist := TURRET_RANGE
	for node in get_tree().get_nodes_in_group("enemy"):
		if not CombatRays.is_living(node):
			continue
		var dist := global_position.distance_to((node as Node3D).global_position)
		if dist < best_dist and CombatRays.clear_line(get_world_3d().direct_space_state, _head.global_position, (node as Node3D).global_position + Vector3.UP * 0.8):
			best_dist = dist
			best = node
	return best


func _draw_sentry() -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.3, 0.32, 0.36)
	metal.metallic = 0.7
	metal.roughness = 0.4
	for i in 3:
		var leg := _box(self, Vector3(0.07, 0.07, 0.75), Vector3.ZERO, metal)
		leg.rotation = Vector3(0.75, i * TAU / 3.0, 0)
		leg.position = Basis(Vector3.UP, i * TAU / 3.0) * Vector3(0, 0.35, 0.28)
	_box(self, Vector3(0.14, 0.5, 0.14), Vector3(0, 0.62, 0), metal)
	_box(_head, Vector3(0.36, 0.28, 0.42), Vector3.ZERO, metal)
	for side: float in [-0.11, 0.11]:
		_box(_head, Vector3(0.06, 0.06, 0.5), Vector3(side, -0.02, -0.42), metal)
		_box(_head, Vector3(0.035, 0.035, 0.04), Vector3(side, -0.02, -0.68), Fx.glow(color, 3.0))
	_box(_head, Vector3(0.22, 0.05, 0.02), Vector3(0, 0.07, -0.215), Fx.glow(color, 3.0))


func _draw_dome() -> void:
	var ball := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = DOME_RADIUS
	mesh.height = DOME_RADIUS * 2.0
	mesh.radial_segments = 48
	mesh.rings = 24
	ball.mesh = mesh
	ball.material_override = shield_material(color)
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	_box(self, Vector3(0.3, 0.3, 0.3), Vector3(0, 0.15, 0), Fx.glow(color, 1.5))


static func shield_material(tint: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://scenes/combat/shield.gdshader")
	material.set_shader_parameter("tint", tint)
	return material


func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node
