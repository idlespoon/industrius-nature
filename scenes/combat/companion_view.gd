extends Node3D

## A companion as players see it. The enemy scene already knows how to draw, glide and animate every kind, so it is
## used as a puppet here: it is not an enemy, nothing hits it and it decides nothing.

const Robot = preload("res://scenes/enemies/robot.gd")
const Fx = preload("res://scenes/combat/combat_fx.gd")

const QUIET_SEC := 1.5

var kind_id := ""
var _puppet: Node3D
var _tag: Label3D
var _quiet := 0.0


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_puppet = Robot.new()
	_puppet.kind_id = kind_id
	add_child(_puppet)
	_puppet.remove_from_group("enemy")
	_puppet.collision_layer = 0
	_puppet.collision_mask = 0
	_tag = Label3D.new()
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.font_size = 40
	_tag.outline_size = 10
	_tag.pixel_size = 0.004
	_tag.position.y = float(_puppet._def.height) + float(_puppet._def.get("hover", 0.0)) + 0.35
	_puppet.add_child(_tag)


func _process(delta: float) -> void:
	_quiet += delta
	if _quiet > QUIET_SEC:
		leave()


func leave() -> void:
	if Fx.shown():
		Fx.burst(get_parent(), _puppet.global_position + Vector3.UP * 0.5, _puppet._def.color, 0.6)
	queue_free()


## state: [kind, name, level, position, yaw, what it does, health share, events]
func show_state(state: Array) -> void:
	var first: bool = _quiet == 0.0 and not _puppet._net_ready
	_quiet = 0.001
	var loco: int = {"run": 3, "walk": 1}.get(state[5], 0)
	_puppet.sync_enemy(state[3], "chase", _puppet.health.max_health * float(state[6]), true, loco, state[4])
	_tag.text = "%s  %d" % [state[1], state[2]]
	_tag.modulate = Color(0.55, 0.95, 1.0) if float(state[6]) > 0.35 else Color(1.0, 0.6, 0.3)
	if first and Fx.shown():
		Fx.burst(get_parent(), (state[3] as Vector3) + Vector3.UP * 0.5, _puppet._def.color, 0.6)
	for event: Array in state[7]:
		if event[0] == "windup":
			_puppet.show_windup()
		else:
			_puppet.show_shot(PackedVector3Array([state[3], event[1]]), str(_puppet._def.style))
