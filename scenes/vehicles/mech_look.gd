extends "res://scenes/vehicles/vehicle_look.gd"

## A walking machine: its legs follow its speed, jets light under it when it jumps, and the ground shakes
## where it lands. The model comes with a pilot, who makes room for the player.

const Fx = preload("res://scenes/combat/combat_fx.gd")
const PILOT := ["Head", "Neck", "Chest"]
const SITS_AT := 1.79 ## How high the chest is, in the model's own size, when the seat is where the catalog says.
const LOOPED := ["Idle", "Walk", "Run", "Jump_NoHeight"]

var _anim: AnimationPlayer
var _lift: Array[MeshInstance3D] = []
var _fired := 0.0
var _airborne := 0.0
var _fastest_fall := 0.0
var _stride := 0.0
var _bones: Skeleton3D


func build(vehicle: Node3D) -> void:
	super.build(vehicle)
	_anim = empty_seat(_model)
	var found := _model.find_children("*", "Skeleton3D", true, false)
	_bones = null if found.is_empty() else found[0]
	if _bones != null:
		_bones.skeleton_updated.connect(_carry_driver) # after the clip has moved the cockpit, not before
	var body: Vector3 = vehicle.def.body
	for side: float in [-1.0, 1.0]:
		var jet := _jet(Vector3(side * body.x * 0.24, body.y * 0.55, body.z * 0.3), Color(1.0, 0.62, 0.25), 0.3)
		jet.rotation_degrees.x = 180.0
		_lift.append(jet)


## Takes the model's own pilot out. Returns what moves the model, or null for one without bones.
static func empty_seat(model: Node) -> AnimationPlayer:
	var bones := model.find_children("*", "Skeleton3D", true, false)
	if bones.is_empty():
		return null
	var skeleton := bones[0] as Skeleton3D
	var players := model.find_children("*", "AnimationPlayer", true, false)
	var anim: AnimationPlayer = null if players.is_empty() else players[0]
	if anim:
		for clip in anim.get_animation_list():
			var moves := anim.get_animation(clip)
			if clip in LOOPED:
				moves.loop_mode = Animation.LOOP_LINEAR
			for track in range(moves.get_track_count() - 1, -1, -1):
				if str(moves.track_get_path(track).get_concatenated_subnames()) in PILOT:
					moves.remove_track(track)
	for bone: String in PILOT:
		var index := skeleton.find_bone(bone)
		if index >= 0:
			skeleton.set_bone_pose_scale(index, Vector3.ONE * 0.001)
	return anim


## The driver goes up and down with the cockpit. Only the picture moves, never the player.
func _carry_driver() -> void:
	if _vehicle == null or _vehicle.driver() == 0:
		return
	var driver := Vehicles.player_of(_vehicle.driver())
	var chest := _bones.find_bone("Chest")
	if driver == null or chest < 0 or driver.get("riding") != _vehicle:
		return
	var art := _model.get_child(0) as Node3D
	var at: Vector3 = art.global_transform.affine_inverse() * (_bones.global_transform * _bones.get_bone_global_pose(chest).origin)
	var visual := driver.get_node_or_null("Visual") as Node3D
	if visual:
		visual.global_position = _vehicle.seat_transform(0).origin + art.global_basis * Vector3(at.x, at.y - SITS_AT, 0.0)


## Called for every shot this machine fires.
func fired() -> void:
	_fired = 0.25


func _show(clip: String, pace: float = 1.0) -> void:
	if _anim == null or not _anim.has_animation(clip):
		return
	if _anim.current_animation != clip and _anim.assigned_animation != clip or (clip in LOOPED and not _anim.is_playing()):
		_anim.play(clip, 0.15)
	_anim.speed_scale = pace


func _process(delta: float) -> void:
	super._process(delta)
	if _vehicle == null:
		return
	_fired = maxf(0.0, _fired - delta)
	var pace: float = _vehicle.speed()
	var world := get_tree().current_scene
	if _vehicle.grounded:
		if _airborne > 0.25:
			var hard := clampf(_fastest_fall / 20.0, 0.0, 1.0)
			sounds.play("step_heavy", -8.0 + 6.0 * hard, 0.8)
			if hard > 0.4:
				sounds.play("crash_heavy", -14.0 + 8.0 * hard, 0.8)
			if _fastest_fall > _vehicle.STOMP_SPEED and Fx.shown():
				Fx.ring(world, _vehicle.global_position + Vector3.UP * 0.2, Color(1.0, 0.7, 0.35), _vehicle.STOMP_REACH, 0.45)
				Fx.sprite(world, "smoke_04", _vehicle.global_position + Vector3.UP * 0.6, Color(0.7, 0.62, 0.52, 0.6), 5.0, 0.8, 1.6, true)
		_airborne = 0.0
		_fastest_fall = 0.0
	else:
		_airborne += delta
		_fastest_fall = maxf(_fastest_fall, -float(_vehicle.velocity.y))
	if _vehicle.is_wrecked():
		_show("Death")
	elif _airborne > 0.12:
		_show("Jump_NoHeight")
	elif absf(pace) > 0.6:
		# Always a walk. The clip for running leaps clear off the ground and leaves the driver under the seat.
		_show("Walk", pace / float(_vehicle.def.stride))
		# A step for every half turn of the legs.
		_stride += absf(pace) * delta
		if _stride > float(_vehicle.def.stride) * 0.42:
			_stride = 0.0
			sounds.play("step_heavy", -14.0, clampf(1.5 - float((_vehicle.def.body as Vector3).y) * 0.12, 0.8, 1.2))
	elif _fired > 0.0:
		_show("Shoot_Small")
	elif absf(_vehicle.input.x) > 0.3 and _vehicle.driver() != 0:
		_show("Walk", 0.8)
	else:
		_show("Idle")
	var lifting: bool = not _vehicle.grounded and _vehicle.input.z > 0.0 and _vehicle.velocity.y > -1.0
	for jet in _lift:
		jet.visible = lifting
		var reach := randf_range(1.6, 2.2)
		jet.scale = Vector3(1.0, reach, 1.0)
		jet.position.y = float((_vehicle.def.body as Vector3).y) * 0.55 - reach * 0.5
