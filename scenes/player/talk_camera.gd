extends Camera3D

## During a talk the view moves in front of the person who is speaking, a little to the side, with the text below
## them. It goes back over the player's shoulder when the talk ends.

const CombatRays = preload("res://game/combat_rays.gd")
const FACE := 1.52
const AWAY := 1.75
const ASIDE := 0.42
const TIME := 0.55

var _player: Node3D
var _share := 0.0
var _goal := Transform3D.IDENTITY
var _name_plate: Node3D
var _plate_was := true


func setup(player: Node3D) -> void:
	_player = player


func _ready() -> void:
	top_level = true
	name = "TalkCamera"


func _process(delta: float) -> void:
	var usual := _player.get_node_or_null("CameraRig/SpringArm3D/Camera3D") as Camera3D
	if usual == null:
		return
	var dialogue: Node = _player.get("_dialogue")
	var partner := _find(str(dialogue.partner())) if dialogue != null and dialogue.visible else null
	if partner != null:
		_goal = _in_front_of(partner)
		_hide_plate(partner)
	elif _name_plate != null:
		_show_plate()
	_share = move_toward(_share, 1.0 if partner != null else 0.0, delta / TIME)
	if _share <= 0.0:
		if current:
			usual.make_current()
		return
	if not current and not usual.current:
		return
	var eased := smoothstep(0.0, 1.0, _share)
	var from := usual.get_camera_transform()
	global_transform = Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(_goal.basis.get_rotation_quaternion(), eased)), from.origin.lerp(_goal.origin, eased))
	fov = lerpf(usual.fov, 42.0, eased)
	near = usual.near
	far = usual.far
	if not current:
		make_current()


func _find(npc_id: String) -> Node3D:
	if npc_id.is_empty():
		return null
	var best: Node3D
	for npc: Node3D in get_tree().get_nodes_in_group("town_npc"):
		if str(npc.get("npc_id")) == npc_id and npc.global_position.distance_to(_player.global_position) < 8.0 and (best == null or npc.global_position.distance_to(_player.global_position) < best.global_position.distance_to(_player.global_position)):
			best = npc
	return best


func _in_front_of(npc: Node3D) -> Transform3D:
	var face := npc.global_position + Vector3.UP * FACE
	var way := _player.global_position - npc.global_position
	way.y = 0.0
	way = way.normalized() if way.length() > 0.1 else -npc.global_basis.z
	var side := way.cross(Vector3.UP).normalized()
	var eye := face + way * AWAY + side * ASIDE + Vector3.UP * 0.06
	var query := PhysicsRayQueryParameters3D.create(face, eye, CombatRays.WORLD_MASK)
	if npc is CollisionObject3D:
		query.exclude = [(npc as CollisionObject3D).get_rid()]
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and face.distance_to(hit.position) > 0.9:
		eye = face + (eye - face).normalized() * (face.distance_to(hit.position) - 0.2)
	# The face belongs in the upper part of the picture, because the words stand below it.
	return Transform3D(Basis.IDENTITY, eye).looking_at(face + Vector3.DOWN * 0.30 - side * 0.05, Vector3.UP)


func _hide_plate(npc: Node3D) -> void:
	var plate := npc.get_node_or_null("Nameplate") as Node3D
	if plate == null or plate == _name_plate:
		return
	_show_plate()
	_name_plate = plate
	_plate_was = plate.visible
	plate.visible = false


func _show_plate() -> void:
	if is_instance_valid(_name_plate):
		_name_plate.visible = _plate_was
	_name_plate = null


## The player's own body would stand in the picture once the view has left their shoulder.
func hides_player() -> bool:
	return current and _share > 0.35
