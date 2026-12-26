extends RefCounted

## Short-lived combat visuals and sounds. Clients only; every node here frees itself.

const SOUNDS := "res://assets/scifi_runtime/sounds/"
const WaterFx = preload("res://scenes/world/water_fx.gd")

static var _box: BoxMesh
static var _ball: SphereMesh


static func shown() -> bool:
	return DisplayServer.get_name() != "headless"


static func sound(file: String, at: Vector3, loud: float = 0.0, reach: float = 90.0) -> void:
	var audio := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("AudioManager")
	if audio == null or not shown() or file.is_empty():
		return
	audio._play_spatial_id(SOUNDS + file + ".ogg", at, audio.spatial_volume_db + loud, reach)


## What to play where tools/arms/make_sounds.pl has not been run, by the first word of the name.
const OLDER := {
	"shot": "laserSmall_000", "reload": "impactMetal_001", "empty": "impactMetal_004", "hit": "impactMetal_002", "blade": "forceField_001", "swing": "laserRetro_001",
	"power": "forceField_000", "throw": "laserRetro_001", "blast": "explosionCrunch_000", "mine": "computerNoise_000", "shield": "forceField_002", "dome": "forceField_001",
	"sentry": "laserSmall_002", "rig": "thrusterFire_000",
}
static var _takes := {} # how many takes each sound has
static var _last_take := {}


## Plays one of the takes of a combat sound, never the same one twice in a row.
static func cue(name: String, at: Vector3, loud: float = 0.0, reach: float = 60.0) -> void:
	if not shown():
		return
	var count := takes(name)
	if count == 0:
		sound(str(OLDER.get(name.get_slice("_", 0), "")), at, loud, reach)
		return
	var pick := randi_range(1, count)
	if count > 1 and pick == int(_last_take.get(name, 0)):
		pick = pick % count + 1
	_last_take[name] = pick
	sound("arms/%s_%d" % [name, pick], at, loud, reach)


static func takes(name: String) -> int:
	if not _takes.has(name):
		var count := 0
		while ResourceLoader.exists(SOUNDS + "arms/%s_%d.ogg" % [name, count + 1]):
			count += 1
		_takes[name] = count
	return _takes[name]


static func glow(color: Color, energy: float = 3.0, alpha: float = 1.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy, alpha)
	material.disable_receive_shadows = true
	return material


static func _place(world: Node, mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	world.add_child(node)
	return node


static func _unit_box() -> BoxMesh:
	if _box == null:
		_box = BoxMesh.new()
	return _box


static func _unit_ball() -> SphereMesh:
	if _ball == null:
		_ball = SphereMesh.new()
		_ball.radius = 1.0
		_ball.height = 2.0
		_ball.radial_segments = 24
		_ball.rings = 12
	return _ball


static func _fade(node: MeshInstance3D, time: float) -> Tween:
	var tween := node.create_tween()
	tween.tween_property(node.material_override, "albedo_color:a", 0.0, time)
	tween.tween_callback(node.queue_free)
	return tween


static var _quad: QuadMesh
static var _art := {}


static func _texture(file: String) -> Texture2D:
	if not _art.has(file):
		var path := "res://assets/scifi_runtime/arms/fx/%s.png" % file
		_art[file] = load(path) if ResourceLoader.exists(path) else null
	return _art[file]


## A painted flash, spark or puff that faces the camera, turned at random, and grows as it fades.
static func sprite(world: Node, file: String, at: Vector3, color: Color, size: float, time: float, grow: float = 1.35, smoke := false) -> void:
	var camera := world.get_viewport().get_camera_3d()
	var texture := _texture(file)
	if camera == null or texture == null:
		return
	if _quad == null:
		_quad = QuadMesh.new()
	var material := glow(color, 1.0 if smoke else 2.4, 0.5 if smoke else 1.0)
	material.albedo_texture = texture
	if smoke:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	var node := _place(world, _quad, material)
	var turned := Basis(camera.global_basis.z.normalized(), randf_range(0, TAU)) * camera.global_basis.orthonormalized()
	node.global_transform = Transform3D(turned.scaled_local(Vector3.ONE * size), at)
	node.create_tween().tween_property(node, "scale", Vector3.ONE * size * grow, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_fade(node, time)


## A burn on the ground under an explosion.
static func scorch(world: Node, at: Vector3, color: Color, size: float) -> void:
	var texture := _texture("scorch_02")
	var space := world.get_viewport().world_3d.direct_space_state
	if texture == null or space == null:
		return
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 1.6, 1))
	if hit.is_empty():
		return
	if _quad == null:
		_quad = QuadMesh.new()
	var up: Vector3 = hit.normal
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	for layer: Array in [[Color(0.02, 0.02, 0.025, 0.85), false, 5.0], [color, true, 0.9]]:
		var material := glow(layer[0], 1.6 if layer[1] else 1.0, (layer[0] as Color).a)
		material.albedo_texture = texture
		if not layer[1]:
			material.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		var node := _place(world, _quad, material)
		var flat := Basis(side, up.cross(side), up) * Basis(Vector3.BACK, randf_range(0, TAU))
		node.global_transform = Transform3D(flat.scaled_local(Vector3.ONE * size), hit.position + up * (0.03 if layer[1] else 0.02))
		_fade(node, layer[2])


static func line(world: Node, from: Vector3, to: Vector3, color: Color, width: float, time: float) -> void:
	var length := from.distance_to(to)
	if length < 0.02:
		return
	for layer: Array in [[width, color.lerp(Color.WHITE, 0.6), 2.5, 1.0], [width * 3.2, color, 1.2, 0.35]]:
		var node := _place(world, _unit_box(), glow(layer[1], layer[2], layer[3]))
		var dir := (to - from) / length
		var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
		node.global_transform = Transform3D(Basis.looking_at(dir, up).scaled_local(Vector3(layer[0], layer[0], length)), (from + to) * 0.5)
		_fade(node, time)


## A bolt that visibly crosses the distance instead of appearing all at once.
static func bolt(world: Node, from: Vector3, to: Vector3, color: Color, width: float = 0.035) -> void:
	WaterFx.shot(from, to)
	var length := from.distance_to(to)
	if length < 0.3:
		return
	var dir := (to - from) / length
	var streak := minf(2.6, length * 0.6)
	var node := _place(world, _unit_box(), glow(color.lerp(Color.WHITE, 0.45), 3.0))
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	node.global_transform = Transform3D(Basis.looking_at(dir, up).scaled_local(Vector3(width, width, streak)), from + dir * streak * 0.5)
	var tween := node.create_tween()
	tween.tween_property(node, "global_position", to - dir * streak * 0.5, clampf(length / 220.0, 0.03, 0.25))
	tween.tween_callback(node.queue_free)
	line(world, from, to, color, width * 0.25, 0.09)


static func light(world: Node, at: Vector3, color: Color, energy: float, reach: float, time: float) -> void:
	var node := OmniLight3D.new()
	node.light_color = color
	node.light_energy = energy
	node.omni_range = reach
	node.top_level = true
	world.add_child(node)
	node.global_position = at
	var tween := node.create_tween()
	tween.tween_property(node, "light_energy", 0.0, time)
	tween.tween_callback(node.queue_free)


static func flash(world: Node, at: Vector3, color: Color, size: float = 0.12) -> void:
	var node := _place(world, _unit_ball(), glow(color.lerp(Color.WHITE, 0.5), 3.0))
	node.global_position = at
	node.scale = Vector3.ONE * size
	node.create_tween().tween_property(node, "scale", Vector3.ONE * size * 0.2, 0.07)
	_fade(node, 0.07)
	light(world, at, color, 2.5, 5.0, 0.09)
	sprite(world, ["muzzle_01", "muzzle_04", "star_08"].pick_random(), at, color, size * 5.0, 0.08)


static func sparks(world: Node, at: Vector3, color: Color, count: int = 7, reach: float = 0.7) -> void:
	for i in count:
		var dir := Vector3(randf_range(-1, 1), randf_range(-0.2, 1), randf_range(-1, 1)).normalized()
		var node := _place(world, _unit_box(), glow(color.lerp(Color.WHITE, 0.3), 3.0))
		var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
		node.global_transform = Transform3D(Basis.looking_at(dir, up).scaled_local(Vector3(0.018, 0.018, 0.16)), at)
		node.create_tween().tween_property(node, "global_position", at + dir * randf_range(0.3, 1.0) * reach, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		_fade(node, 0.24)


static func impact(world: Node, at: Vector3, color: Color) -> void:
	flash(world, at, color, 0.1)
	sparks(world, at, color)
	sprite(world, ["spark_04", "spark_05", "spark_06"].pick_random(), at, color, 0.7, 0.16, 1.6)
	sprite(world, "smoke_04", at, Color(0.35, 0.36, 0.4), 0.35, 0.5, 2.4, true)


static func burst(world: Node, at: Vector3, color: Color, radius: float) -> void:
	WaterFx.blast(at, radius)
	var hot := color.lerp(Color(1.0, 0.95, 0.85), 0.45)
	sprite(world, "flare_01", at, hot, radius * 2.6, 0.16, 1.3)
	sprite(world, "light_01", at, hot, radius * 1.1, 0.12, 1.5)
	for i in 6:
		var off := Vector3(randf_range(-1, 1), randf_range(-0.1, 1), randf_range(-1, 1)) * radius * 0.35
		sprite(world, ["flame_03", "muzzle_01", "flame_03"][i % 3], at + off, color.lerp(hot, randf() * 0.5), radius * randf_range(0.7, 1.1), randf_range(0.25, 0.5), 1.8)
	for i in 6:
		var off := Vector3(randf_range(-1, 1), randf_range(0.1, 1.1), randf_range(-1, 1)) * radius * 0.45
		sprite(world, "smoke_07" if i % 2 else "smoke_04", at + off, Color(0.13, 0.13, 0.15), radius * randf_range(0.8, 1.2), randf_range(1.0, 1.9), 1.9, true)
	var shell := _place(world, _unit_ball(), glow(color, 0.6, 0.14))
	shell.global_position = at
	shell.scale = Vector3.ONE * radius * 0.2
	shell.create_tween().tween_property(shell, "scale", Vector3.ONE * radius, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_fade(shell, 0.24)
	ring(world, at, color, radius * 1.15, 0.35)
	sparks(world, at, color, 18, radius * 1.2)
	light(world, at, color, 8.0, radius * 3.0, 0.4)
	scorch(world, at, color, radius * 2.0)


static func ring(world: Node, at: Vector3, color: Color, radius: float, time: float) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.93
	mesh.outer_radius = 1.0
	mesh.rings = 48
	mesh.ring_segments = 6
	var node := _place(world, mesh, glow(color.lerp(Color.WHITE, 0.25), 2.2, 0.9))
	node.global_position = at
	node.scale = Vector3.ONE * 0.2
	node.create_tween().tween_property(node, "scale", Vector3.ONE * radius, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_fade(node, time)


## A wave that travels outward in one direction, for push and pull.
static func cone(world: Node, at: Vector3, dir: Vector3, color: Color, reach: float, inward: bool) -> void:
	for i in 4:
		var mesh := TorusMesh.new()
		mesh.inner_radius = 0.9
		mesh.outer_radius = 1.0
		mesh.rings = 40
		mesh.ring_segments = 6
		var node := _place(world, mesh, glow(color.lerp(Color.WHITE, 0.3), 1.5, 0.0))
		var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
		var aim := Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, PI * 0.5)
		var near := Transform3D(aim.scaled_local(Vector3.ONE * 0.3), at + dir * 0.6)
		var far := Transform3D(aim.scaled_local(Vector3.ONE * reach * 0.26), at + dir * reach * 0.8)
		node.global_transform = far if inward else near
		var tween := node.create_tween()
		tween.tween_interval(i * 0.06)
		tween.tween_callback(func() -> void: (node.material_override as StandardMaterial3D).albedo_color.a = 0.6)
		tween.tween_property(node, "global_transform", near if inward else far, 0.32).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.parallel().tween_property(node.material_override, "albedo_color:a", 0.0, 0.32)
		tween.tween_callback(node.queue_free)
	light(world, at + dir, color, 4.0, 9.0, 0.3)


static func lightning(world: Node, from: Vector3, to: Vector3, color: Color, time: float = 0.22) -> void:
	for strand in 3:
		var last := from
		var steps := maxi(4, int(from.distance_to(to) * 1.6))
		for i in range(1, steps + 1):
			var next := from.lerp(to, float(i) / steps)
			if i < steps:
				next += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.26
			line(world, last, next, color, 0.016 if strand > 0 else 0.03, time * randf_range(0.6, 1.1))
			last = next
	flash(world, to, color, 0.16)


static func number(world: Node, at: Vector3, amount: float, crit: bool, color: Color = Color.WHITE) -> void:
	var label := Label3D.new()
	label.text = str(maxi(1, roundi(amount))) + ("!" if crit else "")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = 0.0011
	label.font_size = 44 if crit else 30
	label.outline_size = 10
	label.modulate = Color(1.0, 0.8, 0.25) if crit else color
	label.top_level = true
	world.add_child(label)
	label.global_position = at + Vector3(randf_range(-0.25, 0.25), 0.3, randf_range(-0.25, 0.25))
	var tween := label.create_tween()
	tween.tween_property(label, "global_position:y", label.global_position.y + 0.8, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.35).set_delay(0.35)
	tween.parallel().tween_property(label, "outline_modulate:a", 0.0, 0.35).set_delay(0.35)
	tween.tween_callback(label.queue_free)


## A word that rises from a hit and fades.
static func word(world: Node, at: Vector3, text: String, color: Color) -> void:
	if not shown():
		return
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = 0.0011
	label.font_size = 34
	label.outline_size = 10
	label.modulate = color
	label.position = at
	world.get_tree().current_scene.add_child(label)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", at.y + 1.1, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.6)
	tween.parallel().tween_property(label, "outline_modulate:a", 0.0, 0.4).set_delay(0.6)
	tween.tween_callback(label.queue_free)


static func motes(world: Node, at: Vector3, color: Color, radius: float, count: int = 24) -> void:
	for i in count:
		var spot := at + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).limit_length(1.0) * radius
		var node := _place(world, _unit_ball(), glow(color, 2.4))
		node.global_position = spot + Vector3.UP * randf_range(0.0, 0.6)
		node.scale = Vector3.ONE * randf_range(0.02, 0.05)
		var time := randf_range(0.6, 1.2)
		node.create_tween().tween_property(node, "global_position:y", node.global_position.y + randf_range(0.8, 2.0), time)
		_fade(node, time)
