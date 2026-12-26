extends Node3D

## A grenade, launcher shot, missile or mine. Every computer flies its own copy along the same path;
## only the server decides when it goes off, through the kit that fired it.

const CombatRays = preload("res://game/combat_rays.gd")
const Fx = preload("res://scenes/combat/combat_fx.gd")
const Arsenal = preload("res://game/combat/arsenal.gd")

var kit: Node
var shot_id := 0
var data := {}
var velocity := Vector3.ZERO
var _age := 0.0
var _resting := false
var _trail := 0.0


func _ready() -> void:
	top_level = true
	global_position = data.from
	velocity = data.velocity
	if not Fx.shown():
		return
	var color: Color = data.color
	if str(data.kind) in ["orb", "missile"]:
		var ball := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.16 if data.kind == "orb" else 0.06
		mesh.height = mesh.radius * 2.0
		ball.mesh = mesh
		ball.material_override = Fx.glow(color.lerp(Color.WHITE, 0.5), 3.0)
		add_child(ball)
	else:
		var packed := load(Arsenal.model_path(str(data.item))) as PackedScene if ResourceLoader.exists(Arsenal.model_path(str(data.item))) else null
		if packed:
			var model := packed.instantiate() as Node3D
			model.scale = Vector3.ONE * (0.8 if not data.has("mine") else 0.5)
			add_child(model)
	var glow := OmniLight3D.new()
	glow.light_color = color
	glow.light_energy = 1.5
	glow.omni_range = 4.0
	add_child(glow)


func _physics_process(delta: float) -> void:
	_age += delta
	var server: bool = kit != null and is_instance_valid(kit) and kit.multiplayer.is_server()
	if kit == null or not is_instance_valid(kit):
		queue_free()
		return
	if _age > float(data.get("life", 6.0)):
		if server:
			kit.detonate(self)
		elif _age > float(data.get("life", 6.0)) + 2.0:
			queue_free()
		return
	if _resting:
		if server and _age > 1.0 and _enemy_near(2.6) != null:
			kit.detonate(self)
		return
	var target := get_node_or_null(data.get("target", NodePath())) as Node3D
	if target != null and _age > 0.25:
		var wanted := (target.global_position + Vector3.UP * 0.8 - global_position).normalized() * 24.0
		velocity = velocity.lerp(wanted, 1.0 - exp(-7.0 * delta))
	velocity.y -= float(data.get("gravity", 0.0)) * delta
	var next := global_position + velocity * delta
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, next, CombatRays.WORLD_MASK))
	if not hit.is_empty():
		if data.has("mine"):
			global_position = hit.position
			_resting = true
			return
		if data.kind == "grenade":
			velocity = velocity.bounce(hit.normal) * 0.45
			next = hit.position + hit.normal * 0.06
		else:
			global_position = hit.position + hit.normal * 0.1
			if server:
				kit.detonate(self)
			else:
				_resting = true
			return
	if velocity.length() > 0.5 and data.kind == "grenade":
		rotate_object_local(Vector3.RIGHT, delta * 9.0)
	global_position = next
	if server and data.kind != "grenade" and not data.has("mine") and _enemy_near(0.75) != null:
		kit.detonate(self)
		return
	Fx.WaterFx.shot(next - velocity * delta, next)
	_trail -= delta
	if Fx.shown() and _trail <= 0.0 and data.kind != "grenade":
		_trail = 0.02
		Fx.line(get_parent(), global_position - velocity * delta, global_position, data.color, 0.05 if data.kind == "orb" else 0.025, 0.25)


func _enemy_near(reach: float) -> Node3D:
	for node in get_tree().get_nodes_in_group("enemy"):
		if CombatRays.is_living(node):
			var body := CombatRays.body_of(node)
			if Geometry3D.get_closest_point_to_segment(global_position, body.low, body.high).distance_to(global_position) < reach + float(body.radius) - 0.35:
				return node
	return null
