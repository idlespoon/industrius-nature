extends SceneTree

## Draws the real character, with everything that bends it, as a stick figure: from its right side and from the front.
##   godot --headless --path . -s tests/pose_lab.gd -- <picture.png> [part of a case name]
## The green line is what the right hand holds.

const BodyMotion = preload("res://scenes/player/body_motion.gd")
const Movement = preload("res://net/movement.gd")
const Motion = preload("res://scenes/player/motion.gd")
const SHOTS := 7
const CELL := Vector2i(150, 176)
const SCALE := 76.0

## Title, thing in the hand, wish, gait, flags, dodge kind and the way of it.
const CASES := [
	["rest", "", Vector2.ZERO, 1, 0],
	["wounded rest", "", Vector2.ZERO, 1, 4],
	["tired rest", "", Vector2.ZERO, 1, 2],
	["blade ready", "iron_blade", Vector2.ZERO, 1, 1],
	["maul ready", "gravity_maul", Vector2.ZERO, 1, 1],
	["staff ready", "arc_staff", Vector2.ZERO, 1, 1],
	["rifle ready", "pulse_rifle", Vector2.ZERO, 1, 1],
	["walk", "", Vector2(0, -0.6), 0, 0],
	["wounded walk", "", Vector2(0, -0.6), 0, 4],
	["loaded walk", "", Vector2(0, -0.6), 0, 8],
	["jog", "iron_blade", Vector2(0, -1), 1, 0],
	["sprint", "iron_blade", Vector2(0, -1), 2, 0],
	["blade ahead", "iron_blade", Vector2(0, -1), 1, 1],
	["blade right", "iron_blade", Vector2(1, 0), 1, 1],
	["blade back", "iron_blade", Vector2(0, 1), 1, 1],
	["maul ahead", "gravity_maul", Vector2(0, -0.6), 0, 1],
	["staff left", "arc_staff", Vector2(-1, 0), 1, 1],
	["rifle ahead", "pulse_rifle", Vector2(0, -1), 1, 1],
	["rifle back", "pulse_rifle", Vector2(0, 1), 1, 1],
	["roll ahead", "iron_blade", Vector2(0, -1), 1, 0, 2, Vector3(0, 0, -1)],
	["step right", "iron_blade", Vector2(1, 0), 1, 1, 1, Vector3(1, 0, 0)],
	["step back", "iron_blade", Vector2.ZERO, 1, 1, 1, Vector3(0, 0, 1)],
]

var _p: CharacterBody3D
var _bones: Array[Vector3] = []
var _pole: Array[Vector3] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	BodyMotion.force = true
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(600, 1, 600)
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	world.add_child(floor_body)
	var args := OS.get_cmdline_user_args()
	var cases := CASES.filter(func(one: Array) -> bool: return args.size() < 2 or args[1] in one[0])
	_p = load("res://scenes/player/player.tscn").instantiate()
	_p.owner_peer_id = 4
	world.add_child(_p)
	for _i in 6:
		await physics_frame
	var skeleton := _p.find_child("Skeleton3D", true, false) as Skeleton3D
	skeleton.skeleton_updated.connect(_keep.bind(skeleton))
	var picture := Image.create(CELL.x * SHOTS * 2, CELL.y * cases.size(), false, Image.FORMAT_RGB8)
	picture.fill(Color(0.1, 0.11, 0.13))
	for row in cases.size():
		var one: Array = cases[row]
		_p.global_position = Vector3(0, 0.02, 0)
		_p.velocity = Vector3.ZERO
		_p._yaw = 0.0
		_p.get_node("Visual").rotation.y = 0.0
		_p.held_def = one[1]
		_p._refresh_held_visual()
		_p._wish = one[2]
		_p._gait = one[3]
		_p._sprint = one[3] == 2
		await _hold(int(one[4]), 70)
		if one.size() > 5:
			_p._motion._begin(int(one[5]), one[6], float(Motion.DODGES[int(one[5])].time))
		for shot in SHOTS:
			await _hold(int(one[4]), 6 if one.size() < 6 else 5)
			for view in 2:
				_draw(picture, skeleton, Vector2(CELL.x * (shot + view * SHOTS) + CELL.x * 0.5, CELL.y * (row + 1) - 12), view)
		print("%2d %-14s %.2f m/s, stance %.2f" % [row, one[0], Vector2(_p.velocity.x, _p.velocity.z).length(), float(_p._anim.get_parent().get_node("LocomotionTree").get_meta("stance", 0.0))])
	picture.save_png(args[0] if not args.is_empty() else "res://tests/results/poses.png")
	quit()


## Lets time pass with the flags held as the case wants them.
func _hold(flags: int, steps: int) -> void:
	for _i in steps:
		_p._motion._sense = 1.0
		_p._motion._ready_left = 9.0 if flags & 1 else 0.0
		_p.motion_flags = flags
		await physics_frame
	await process_frame


func _keep(skeleton: Skeleton3D) -> void:
	_bones.clear()
	for i in skeleton.get_bone_count():
		_bones.append(skeleton.global_transform * skeleton.get_bone_global_pose(i).origin)
	_pole.clear()
	var hand := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("hand_r"))
	if not str(_p.held_def).is_empty():
		var axis: Vector3 = Vector3(-0.005, 0.2565, 0.9665) if not _p.held_def.contains("rifle") else Vector3(0, 0.97, -0.24)
		var fist := hand * Vector3(-0.032, 0.09, 0.006)
		_pole.assign([fist - hand.basis.orthonormalized() * axis * 0.15, fist + hand.basis.orthonormalized() * axis * 0.8])


func _draw(picture: Image, skeleton: Skeleton3D, corner: Vector2, view: int) -> void:
	if _bones.is_empty():
		return
	_line(picture, corner + Vector2(-60, 0), corner + Vector2(60, 0), Color(0.3, 0.3, 0.3))
	var facing := (_p.get_node("Visual") as Node3D).global_basis.orthonormalized()
	var flat := func(at: Vector3) -> Vector2:
		var local := facing.inverse() * (at - _p.global_position)
		return corner + Vector2(-local.z if view == 0 else -local.x, -local.y - 0.02) * SCALE
	for i in skeleton.get_bone_count():
		var up := skeleton.get_bone_parent(i)
		if up < 1:
			continue
		var title := skeleton.get_bone_name(i)
		var color := Color(0.4, 0.75, 1.0) if title.ends_with("_l") else (Color(1.0, 0.6, 0.3) if title.ends_with("_r") else Color.WHITE)
		_line(picture, flat.call(_bones[up]), flat.call(_bones[i]), color)
	if _pole.size() == 2:
		_line(picture, flat.call(_pole[0]), flat.call(_pole[1]), Color(0.4, 1.0, 0.4))


func _line(picture: Image, from: Vector2, to: Vector2, color: Color) -> void:
	var count := maxi(1, ceili(from.distance_to(to)))
	for i in count + 1:
		var at := Vector2i(from.lerp(to, float(i) / count))
		if at.x >= 0 and at.y >= 0 and at.x < picture.get_width() and at.y < picture.get_height():
			picture.set_pixelv(at, color)
