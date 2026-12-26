extends RefCounted

## What everybody around sees of somebody prospecting: a scanner on the left forearm that opens a small map of
## light, and a drill on three legs beside the feet while a sample is taken. Only looks; nothing here decides anything.

const Fx = preload("res://scenes/combat/combat_fx.gd")
const STEEL := Color(0.5, 0.53, 0.57)
const DARK := Color(0.13, 0.15, 0.18)
const YELLOW := Color(0.78, 0.56, 0.18)
const SCREEN_CODE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec3 color : source_color = vec3(0.3, 0.9, 1.0);
uniform float shown = 0.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float rings = 1.0 - smoothstep(0.02, 0.06, abs(fract(r * 3.0) - 0.5) / 3.0);
	float sweep = pow(fract((atan(p.y, p.x) / TAU) + TIME * 0.8), 5.0);
	float edge = 1.0 - smoothstep(0.93, 1.0, r);
	ALBEDO = color * (0.25 + rings * 0.7 + sweep * 1.3);
	ALPHA = edge * shown * 0.8;
}
"""


static func scan(player: Node3D, color: Color) -> void:
	var skeleton := _skeleton(player)
	if skeleton == null:
		return
	var arm := skeleton.find_bone("lowerarm_l")
	var hand := skeleton.find_bone("hand_l")
	if arm < 0 or hand < 0:
		return
	var old := skeleton.get_node_or_null("ScanGear")
	if old != null:
		old.free()
	var hold := BoneAttachment3D.new()
	hold.name = "ScanGear"
	hold.bone_name = "lowerarm_l"
	skeleton.add_child(hold)
	var along: Vector3 = skeleton.get_bone_rest(hand).origin
	var axis := along.normalized()
	var side := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.8 else Vector3.UP).normalized()
	var root := Node3D.new()
	root.transform = Transform3D(Basis(side, axis, side.cross(axis)), along * 0.68)
	hold.add_child(root)
	var cuff := CylinderMesh.new()
	cuff.top_radius = 0.052
	cuff.bottom_radius = 0.06
	cuff.height = 0.11
	_add(root, cuff, _paint(DARK), Vector3.ZERO)
	for y: float in [-0.05, 0.05]:
		var band := CylinderMesh.new()
		band.top_radius = 0.063
		band.bottom_radius = 0.063
		band.height = 0.014
		_add(root, band, Fx.glow(color, 2.2), Vector3(0, y, 0))
	var picture := QuadMesh.new()
	picture.size = Vector2.ONE * 0.34
	var look := ShaderMaterial.new()
	look.shader = Shader.new()
	look.shader.code = SCREEN_CODE
	look.set_shader_parameter("color", color)
	var screen := _add(root, picture, look, Vector3.ZERO)
	screen.top_level = true # stays above the arm, whichever way that points
	var visual := player.get_node("Visual") as Node3D
	var follow := func(shown: float) -> void:
		look.set_shader_parameter("shown", shown)
		screen.global_position = root.global_position + Vector3.UP * 0.1 - visual.global_basis.x.normalized() * 0.36 # clear of the head
	follow.call(0.0)
	var tween := hold.create_tween()
	tween.tween_method(follow, 0.0, 1.0, 0.25)
	tween.tween_method(follow, 1.0, 1.0, 2.6)
	tween.tween_method(follow, 1.0, 0.0, 0.35)
	tween.tween_callback(hold.queue_free)


## Returns the drill, so that whoever asked can stop it early with stop().
static func drill(player: Node3D, color: Color, seconds: float) -> Node3D:
	var visual := player.get_node_or_null("Visual") as Node3D
	var world := player.get_parent()
	if visual == null or world == null:
		return null
	var at := player.global_position + visual.global_basis * Vector3(0.75, 0, 0)
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.2, at + Vector3.DOWN * 1.5, 1)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		at = hit.position
	var root := Node3D.new()
	root.name = "SampleDrill"
	world.add_child(root)
	root.global_position = at
	for i in 3:
		var turn := TAU * i / 3.0
		var foot := Vector3(sin(turn) * 0.34, 0.0, cos(turn) * 0.34)
		var top := Vector3(sin(turn) * 0.07, 0.78, cos(turn) * 0.07)
		var leg := BoxMesh.new()
		leg.size = Vector3(0.035, foot.distance_to(top), 0.035)
		var node := _add(root, leg, _paint(YELLOW), (foot + top) * 0.5)
		node.quaternion = Quaternion(Vector3.UP, (top - foot).normalized())
	var body := CylinderMesh.new()
	body.top_radius = 0.09
	body.bottom_radius = 0.11
	body.height = 0.24
	_add(root, body, _paint(STEEL), Vector3(0, 0.86, 0))
	var lamp := CylinderMesh.new()
	lamp.top_radius = 0.112
	lamp.bottom_radius = 0.112
	lamp.height = 0.03
	_add(root, lamp, Fx.glow(color, 2.6), Vector3(0, 0.9, 0))
	var bit := Node3D.new()
	root.add_child(bit)
	var rod := CylinderMesh.new()
	rod.top_radius = 0.028
	rod.bottom_radius = 0.02
	rod.height = 0.95
	_add(bit, rod, _paint(STEEL), Vector3(0, 0.36, 0))
	for i in 6: # the thread, which shows that it turns
		var fin := BoxMesh.new()
		fin.size = Vector3(0.13, 0.012, 0.035)
		_add(bit, fin, _paint(DARK), Vector3(0, 0.06 + i * 0.1, 0)).rotation = Vector3(0.35, i * 1.1, 0)
	var dust := CPUParticles3D.new()
	dust.amount = 40
	dust.lifetime = 0.8
	dust.direction = Vector3.UP
	dust.spread = 48.0
	dust.initial_velocity_min = 0.7
	dust.initial_velocity_max = 2.4
	dust.gravity = Vector3(0, -4.0, 0)
	dust.scale_amount_min = 0.5
	var crumb := BoxMesh.new()
	crumb.size = Vector3.ONE * 0.06
	crumb.material = _paint(Color(0.36, 0.29, 0.22))
	dust.mesh = crumb
	root.add_child(dust)
	root.scale = Vector3.ONE * 0.05
	var tween := root.create_tween()
	tween.tween_property(root, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_method(func(time: float) -> void:
		bit.rotation.y = -time * 16.0
		bit.position.y = -0.28 * time / seconds + 0.012 * sin(time * 40.0), 0.0, seconds, seconds)
	tween.tween_callback(stop.bind(root))
	return root


static func stop(root: Node3D) -> void:
	if not is_instance_valid(root) or root.has_meta("ending"):
		return
	root.set_meta("ending", true)
	var tween := root.create_tween()
	tween.tween_property(root, "scale", Vector3.ONE * 0.05, 0.2)
	tween.tween_callback(root.queue_free)


static func _skeleton(player: Node3D) -> Skeleton3D:
	var visual := player.get_node_or_null("Visual")
	for one: Skeleton3D in visual.find_children("*", "Skeleton3D", true, false) if visual != null else []:
		if one.find_bone("lowerarm_l") >= 0:
			return one
	return null


static func _paint(color: Color) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = color
	out.metallic = 0.5
	out.roughness = 0.5
	return out


static func _add(root: Node3D, mesh: Mesh, look: Material, at: Vector3) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = mesh
	out.material_override = look
	out.position = at
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(out)
	return out
