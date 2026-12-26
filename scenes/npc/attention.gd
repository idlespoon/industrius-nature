extends Node

## Makes a character look at the player who talks to it, or at the nearest one who is close or walks by, and lets
## it go back to what it was doing afterwards. The head goes first and the body follows, if it may.
## Every computer does this for itself. A conversation is only known on the computer of the player who has it.

const CLOSE := 4.5
const PASSING := 8.0
const LINGER := 2.5
const HEAD_YAW := 1.15
const HEAD_PITCH := 0.45
const BODY_RATE := 3.5
const HEAD_RATE := 6.0
## A body turns once the head would have to turn this far.
const EASY := 0.45

## A test without a window sets this.
static var force := false

## False for somebody who sits or leans: then only the head turns.
var turns_body := true
var host: Node3D
var visual: Node3D
var target: Node3D
var _rest := 0.0
var _look := 0.0
var _left := 0.0
var _turning := false
var _was := {}
var _neck: SkeletonModifier3D


static func attach(npc: Node3D, body: Node3D) -> void:
	if npc.get_node_or_null("Attention") != null or (DisplayServer.get_name() == "headless" and not force):
		return
	var made: Node = load("res://scenes/npc/attention.gd").new()
	made.name = "Attention"
	made.host = npc
	made.visual = body
	npc.add_child(made)


func _ready() -> void:
	_rest = visual.rotation.y
	_look = randf() * 0.2


func _process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.2
		_choose(0.2)
		if target == null and _neck == null and not _turning:
			_look = 0.35
	_turn(delta)


func _choose(step: float) -> void:
	var here := host.global_position
	var best: Node3D = null
	var nearest := INF
	var seen := {}
	for player in host.get_tree().get_nodes_in_group("player"):
		if not player is Node3D:
			continue
		var at: Vector3 = player.global_position
		var far := at.distance_to(here)
		if far > PASSING + 4.0 or absf(at.y - here.y) > 3.0:
			continue
		var id: int = player.get_instance_id()
		var moved: bool = _was.has(id) and at.distance_to(_was[id]) > 0.6 * step
		seen[id] = at
		if player.has_method("talks_to") and player.talks_to(host):
			best = player
			break
		# Whoever is looked at already is let go a little later than others are noticed.
		var reach := (PASSING if moved else CLOSE) + (1.0 if player == target else 0.0)
		if far < reach and far < nearest:
			nearest = far
			best = player
	_was = seen
	if best != null:
		target = best
		_left = LINGER
	else:
		_left -= step
		if _left <= 0.0:
			target = null


func _turn(delta: float) -> void:
	if target != null and not is_instance_valid(target):
		target = null
	var wanted := _rest
	var pitch := 0.0
	if target != null:
		# In the space of the host, because a ship may turn with everybody in it.
		var way := host.to_local(target.global_position) - visual.position
		pitch = clampf(atan2(way.y, Vector2(way.x, way.z).length()), -HEAD_PITCH, HEAD_PITCH)
		wanted = atan2(-way.x, -way.z)
	var off := wrapf(wanted - visual.rotation.y, -PI, PI)
	if target == null or absf(off) > EASY:
		_turning = true
	if _turning and (turns_body or target == null):
		visual.rotation.y += off * (1.0 - exp(-BODY_RATE * delta))
		_turning = absf(off) > 0.04
	if _neck == null and target != null:
		_neck = _make_neck()
	if _neck != null:
		off = wrapf(wanted - visual.rotation.y, -PI, PI)
		var weight := 1.0 - exp(-HEAD_RATE * delta)
		# Nobody can look at their own back.
		var yaw := clampf(off, -HEAD_YAW, HEAD_YAW) if target != null and absf(off) < 2.4 else 0.0
		_neck.yaw = lerpf(_neck.yaw, yaw, weight)
		_neck.pitch = lerpf(_neck.pitch, pitch, weight)
		if target == null and absf(_neck.yaw) + absf(_neck.pitch) < 0.01:
			_neck.queue_free()
			_neck = null


func _make_neck() -> SkeletonModifier3D:
	for skeleton: Skeleton3D in visual.find_children("*", "Skeleton3D", true, false):
		var bone := skeleton.find_bone("Head")
		if bone < 0:
			bone = skeleton.find_bone("head")
		if bone >= 0:
			var neck: SkeletonModifier3D = load("res://scenes/npc/neck.gd").new()
			neck.bone = bone
			neck.visual = visual
			skeleton.add_child(neck)
			return neck
	return null
