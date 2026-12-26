extends CanvasLayer

## The player's own computer: turns keys into dodges, and keeps the view on one enemy.

const CombatRays = preload("res://game/combat_rays.gd")
const Movement = preload("res://net/movement.gd")
const UiTheme = preload("res://scenes/ui/ui_theme.gd")

## A press of the sprint key shorter than this is a dodge. Whoever sprints holds it longer.
const TAP_SEC := 0.17
## And only when no sprint ended just before.
const TAP_REST := 0.6
## A dodge that is asked for a little too early happens as soon as it can.
const EARLY_SEC := 0.25
const LOCK_REACH := 26.0
const LOCK_LOSE := 34.0
const HIDDEN_SEC := 2.5
## This much mouse movement goes on to the next enemy on that side.
const FLICK := 190.0

var player: CharacterBody3D
var _asked := 0.0
var _held := 1.0 # how long the sprint key is down; 1 when it can no longer be a tap
var _rest := 10.0
var _down := {}
var _hidden := 0.0
var _look := 0.0
var _flick_wait := 0.0
var _mark: Control
var _at := Vector3.ZERO
var _shown := 0.0


func _ready() -> void:
	layer = 13
	player = get_parent() as CharacterBody3D
	_mark = Control.new()
	_mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark.draw.connect(_draw_mark)
	add_child(_mark)


## True in the one step in which a key goes down.
func _now(action: String) -> bool:
	var down := Input.is_action_pressed(action)
	var fresh: bool = down and not _down.get(action, false)
	_down[action] = down
	return fresh


## Before every step of movement, with the keys of this step already read.
func step(delta: float) -> void:
	if not Movement.weighty:
		return
	var free: bool = not player._ui_blocks() and player.riding == null and not (player._build != null and bool(player._build.get("active")))
	_asked = maxf(0.0, _asked - delta)
	_rest += delta
	if _now("sprint"):
		_held = 0.0 if _rest > TAP_REST else 1.0
	if Input.is_action_pressed("sprint"):
		_held += delta
		_rest = 0.0
	elif _held < 0.9 and _held <= TAP_SEC and Session.tap_dodge and free:
		_asked = EARLY_SEC
		_held = 1.0
	else:
		_held = 1.0
	if _now("dodge") and free:
		_asked = EARLY_SEC
	if _asked > 0.0 and free and player._motion.want_dodge():
		_asked = 0.0
	if _now("lock_on") and free:
		lock(null if player._motion.lock_target() != null else _best(0.0))


func lock(enemy: Node3D) -> void:
	player._motion.choose_target(enemy)
	_hidden = 0.0
	var rig := player.get_node("CameraRig")
	rig.locked = enemy != null
	rig.lock_drag = 0.0


func _process(delta: float) -> void:
	var rig := player.get_node("CameraRig")
	var enemy: Node3D = player._motion.lock_target()
	_shown = move_toward(_shown, 1.0 if enemy != null else 0.0, delta * 6.0)
	_flick_wait = maxf(0.0, _flick_wait - delta)
	if enemy == null and bool(rig.locked):
		# It fell. Go on with the next one, if another is close and in view.
		lock(_best(0.0, 14.0) if player.is_alive() else null)
		enemy = player._motion.lock_target()
	if enemy != null:
		_at = _middle(enemy)
		if not player.is_alive() or player.riding != null or _at.distance_to(player.global_position) > LOCK_LOSE:
			lock(null)
		else:
			_look -= delta
			if _look <= 0.0:
				_look = 0.2
				_hidden = 0.0 if _sees(_at) else _hidden + 0.2
			if _hidden > HIDDEN_SEC:
				lock(null)
			else:
				if absf(rig.lock_drag) > FLICK and _flick_wait <= 0.0:
					var other := _best(signf(rig.lock_drag))
					if other != null:
						lock(other)
					_flick_wait = 0.35
				rig.lock_drag = move_toward(rig.lock_drag, 0.0, delta * 500.0)
				rig.look_towards(_at, delta)
	_mark.queue_redraw()


func _middle(enemy: Node3D) -> Vector3:
	var body := CombatRays.body_of(enemy)
	return (body.low as Vector3).lerp(body.high, 0.62)


func _sees(at: Vector3) -> bool:
	return CombatRays.clear_line(player.get_world_3d().direct_space_state, player.global_position + Vector3.UP * 1.5, at)


## The enemy closest to the middle of the view. With a side, the next one on that side of the present one.
func _best(side: float, reach: float = LOCK_REACH) -> Node3D:
	var camera := player.get_node("CameraRig/SpringArm3D/Camera3D") as Camera3D
	var ahead := -camera.global_basis.z
	var now: Node3D = player._motion.lock_target()
	var from := player.global_position + Vector3.UP * 1.5
	var found: Node3D = null
	var least := INF
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Node3D
		if enemy == null or enemy == now or not CombatRays.is_living(enemy):
			continue
		var at := _middle(enemy)
		var far := at.distance_to(from)
		if far > reach:
			continue
		var way := at - camera.global_position
		var angle := ahead.angle_to(way)
		if side != 0.0:
			var across := Vector2(ahead.x, ahead.z).angle_to(Vector2(way.x, way.z))
			if signf(across) != side or absf(across) > 1.4:
				continue
			angle = absf(across)
		elif angle > 0.85 and far > 5.0:
			continue
		var cost := angle * 1.6 + far / LOCK_REACH
		if cost < least and _sees(at):
			least = cost
			found = enemy
	return found


func _draw_mark() -> void:
	if _shown <= 0.01:
		return
	var camera := _mark.get_viewport().get_camera_3d()
	if camera == null or camera.is_position_behind(_at):
		return
	var spot := camera.unproject_position(_at)
	var size := lerpf(26.0, 9.0, _shown)
	var color := Color(UiTheme.ACCENT, _shown * (0.45 if _hidden > 0.0 else 0.95))
	for i in 4:
		var way := Vector2.from_angle(PI * 0.5 * i)
		var side := way.orthogonal() * size * 0.38
		var tip := spot + way * size * 0.55
		var out := spot + way * size
		_mark.draw_colored_polygon(PackedVector2Array([tip, out - side, out + side]), color)
