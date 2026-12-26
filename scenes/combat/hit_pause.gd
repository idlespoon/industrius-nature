extends RefCounted

## The very short freeze when a blow lands. Only the bodies stop, on the screen; the fight itself goes on by the server's clock.

const LIGHT_SEC := 0.05
const HEAVY_SEC := 0.11


static func hold(who: Node, seconds: float) -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(who) or not who.is_inside_tree():
		return
	var body: Node = who.find_child("LocomotionTree", true, false)
	if body == null:
		body = who.find_child("AnimationPlayer", true, false)
	if body == null:
		return
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	if until <= int(body.get_meta("held_until", 0)):
		return
	body.set_meta("held_until", until)
	body.process_mode = Node.PROCESS_MODE_DISABLED
	who.get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if is_instance_valid(body) and Time.get_ticks_msec() >= int(body.get_meta("held_until", 0)) - 4:
			body.process_mode = Node.PROCESS_MODE_INHERIT)


## An enemy that is struck lights up and rocks back from the blow, small ones farther than big ones.
static func jolt(enemy: Node3D, from: Vector3, heavy: bool) -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(enemy) or not enemy.is_inside_tree():
		return
	var model := enemy.find_child("Model", true, false) as Node3D
	if model == null:
		return
	_light_up(model)
	var way := enemy.global_position - from
	way.y = 0.0
	var parent := model.get_parent() as Node3D
	way = (parent.global_basis.inverse() * way).normalized()
	var size := 1.8
	if enemy.has_method("combat_body"):
		var body: Dictionary = enemy.combat_body()
		size = (body.high as Vector3).distance_to(body.low) + 2.0 * float(body.radius)
	var share := clampf(1.8 / maxf(size, 0.5), 0.35, 1.2) * (2.0 if heavy else 1.0)
	var old := model.get_meta("jolt") as Tween if model.has_meta("jolt") else null
	if old != null and old.is_valid():
		old.kill()
		model.transform = model.get_meta("rest")
	model.set_meta("rest", model.transform)
	var rest := model.transform
	var axis := Vector3.UP.cross(way)
	if axis.length() < 0.5:
		return
	var lean := func(amount: float) -> void:
		model.transform = Transform3D(Basis(axis.normalized(), 0.13 * share * amount), way * 0.1 * share * amount) * rest
	var tween := model.create_tween()
	tween.tween_method(lean, 0.0, 1.0, 0.04)
	tween.tween_interval(HEAVY_SEC if heavy else LIGHT_SEC)
	tween.tween_method(lean, 1.0, 0.0, 0.3 if heavy else 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	model.set_meta("jolt", tween)


static func _light_up(model: Node3D) -> void:
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shine.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shine.albedo_color = Color(1.0, 0.92, 0.8, 0.32)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.material_overlay == null:
			mesh.material_overlay = shine
	var tween := model.create_tween()
	tween.tween_property(shine, "albedo_color:a", 0.0, 0.14)
	tween.tween_callback(func() -> void:
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if mesh.material_overlay == shine:
				mesh.material_overlay = null)
