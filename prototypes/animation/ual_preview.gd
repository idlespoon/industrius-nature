extends Node3D

## Isolated AnimationTree preview for the Kenney medium body.
## This scene does not drive the production player controller.

const UalBoneMap := preload("res://prototypes/animation/ual_bone_map.gd")
const Retarget := preload("res://prototypes/animation/ual_retarget.gd")
const SCREEN_DIR := "res://docs/pre_0_1_0a/screenshots"

@onready var _label: Label = $Ui/Label

var _model: Node3D
var _tree: AnimationTree
var _playback: AnimationNodeStateMachinePlayback
var _steps: Array[Dictionary] = []
var _step_index := 0
var _step_left := 0.0
var _blend := 0.0


func _ready() -> void:
	_build_stage()
	_steps = [
		{"name": "rest", "state": "", "blend": 0.0, "crouch": 0.0, "hold": 0.4},
		{"name": "idle", "state": "Locomotion", "blend": 0.0, "crouch": 0.0, "hold": 0.6},
		{"name": "walk", "state": "Locomotion", "blend": 0.34, "crouch": 0.0, "hold": 0.6},
		{"name": "jog", "state": "Locomotion", "blend": 0.67, "crouch": 0.0, "hold": 0.6},
		{"name": "sprint", "state": "Locomotion", "blend": 1.0, "crouch": 0.0, "hold": 0.6},
		{"name": "jump", "state": "Jump", "blend": 0.0, "crouch": 0.0, "hold": 0.7},
		{"name": "crouch_idle", "state": "Crouch", "blend": 0.0, "crouch": 0.0, "hold": 0.6},
		{"name": "crouch_fwd", "state": "Crouch", "blend": 0.0, "crouch": 1.0, "hold": 0.6},
		{"name": "blend_walk_jog", "state": "Locomotion", "blend": 0.5, "crouch": 0.0, "hold": 0.6},
	]
	_run_preview()


func _run_preview() -> void:
	await get_tree().process_frame
	_log_pose("after_bake")
	for step in _steps:
		_begin_step_data(step)
		var held := 0.0
		while held < float(step.hold):
			await get_tree().process_frame
			held += get_process_delta_time()
			if str(step.name) == "blend_walk_jog":
				_blend = move_toward(_blend, 0.67, get_process_delta_time() * 0.4)
				_tree.set("parameters/Locomotion/blend_position", _blend)
		_log_pose(str(step.name))
		await _capture(str(step.name))
	print("PREVIEW_DONE")
	get_tree().quit()


func _log_pose(step_name: String) -> void:
	var skeleton := Retarget.find_skeleton(_model)
	if skeleton == null:
		print("POSE ", step_name, " missing skeleton")
		return
	skeleton.force_update_all_bone_transforms()
	var names := ["Hips", "Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot"]
	var parts := PackedStringArray()
	for bone_name in names:
		var index := skeleton.find_bone(bone_name)
		if index < 0:
			continue
		var origin := skeleton.get_bone_global_pose(index).origin
		parts.append("%s=(%.3f,%.3f,%.3f)" % [bone_name, origin.x, origin.y, origin.z])
	var current := ""
	if _tree and _tree.active and _playback:
		current = str(_playback.get_current_node())
	print("POSE ", step_name, " state=", current, " ", " ".join(parts))


func _build_stage() -> void:
	var camera := get_node_or_null("Camera3D") as Camera3D
	if camera:
		camera.position = Vector3(1.7, 0.95, -2.6)
		camera.look_at(Vector3(0.0, 0.62, 0.0), Vector3.UP)
	var light := get_node_or_null("Light") as DirectionalLight3D
	if light:
		light.rotation_degrees = Vector3(-42.0, 150.0, 0.0)
		light.light_energy = 1.4
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.16, 0.18, 0.2)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.72, 0.74, 0.76)
	environment.ambient_light_energy = 0.7
	world.environment = environment
	add_child(world)
	var kenney_packed := load("res://art/characters/character-medium.glb") as PackedScene
	var ual_packed := load("res://prototypes/animation/local_assets/AnimationLibrary_Godot_Standard.glb") as PackedScene
	_model = kenney_packed.instantiate() as Node3D
	_model.name = "KenneyMedium"
	_model.scale = Vector3.ONE * 0.48
	_model.rotation.y = PI
	add_child(_model)
	var ual := ual_packed.instantiate()
	ual.name = "UALSource"
	add_child(ual)
	ual.visible = false
	var clip_names := PackedStringArray(UalBoneMap.PROTOTYPE_CLIPS.values())
	var floor_mesh := get_node_or_null("Floor") as MeshInstance3D
	if floor_mesh and floor_mesh.mesh == null:
		var plane := PlaneMesh.new()
		plane.size = Vector2(4, 4)
		floor_mesh.mesh = plane
	var library := Retarget.bake_library(ual, _model, clip_names)
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	_model.add_child(player)
	player.add_animation_library("ual", library)
	_tree = AnimationTree.new()
	_tree.name = "AnimationTree"
	_model.add_child(_tree)
	_tree.anim_player = _tree.get_path_to(player)
	_tree.tree_root = _build_tree()
	_tree.active = true
	_playback = _tree.get("parameters/playback")
	print("PREVIEW_LIBRARY ", ",".join(library.get_animation_list()))


func _build_tree() -> AnimationNodeStateMachine:
	var machine := AnimationNodeStateMachine.new()
	var locomotion := AnimationNodeBlendSpace1D.new()
	locomotion.min_space = 0.0
	locomotion.max_space = 1.0
	locomotion.add_blend_point(_clip("idle"), 0.0, -1, "idle")
	locomotion.add_blend_point(_clip("walk"), 0.34, -1, "walk")
	locomotion.add_blend_point(_clip("jog"), 0.67, -1, "jog")
	locomotion.add_blend_point(_clip("sprint"), 1.0, -1, "sprint")
	var crouch := AnimationNodeBlendSpace1D.new()
	crouch.min_space = 0.0
	crouch.max_space = 1.0
	crouch.add_blend_point(_clip("crouch_idle"), 0.0, -1, "crouch_idle")
	crouch.add_blend_point(_clip("crouch_fwd"), 1.0, -1, "crouch_fwd")
	var jump := _clip("jump")
	machine.add_node("Locomotion", locomotion)
	machine.add_node("Crouch", crouch)
	machine.add_node("Jump", jump)
	machine.add_transition("Locomotion", "Crouch", _transition())
	machine.add_transition("Crouch", "Locomotion", _transition())
	machine.add_transition("Locomotion", "Jump", _transition())
	machine.add_transition("Jump", "Locomotion", _transition())
	machine.add_transition("Crouch", "Jump", _transition())
	return machine


func _clip(prototype_name: String) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = "ual/" + str(UalBoneMap.PROTOTYPE_CLIPS[prototype_name])
	return node


func _transition() -> AnimationNodeStateMachineTransition:
	var transition := AnimationNodeStateMachineTransition.new()
	transition.xfade_time = 0.12
	transition.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_IMMEDIATE
	return transition


func _begin_step_data(step: Dictionary) -> void:
	_label.text = "UAL prototype: %s" % step.name
	if str(step.state).is_empty():
		_tree.active = false
		var skeleton := Retarget.find_skeleton(_model)
		if skeleton:
			for i in skeleton.get_bone_count():
				skeleton.reset_bone_pose(i)
		return
	_tree.active = true
	_playback.travel(str(step.state))
	if str(step.state) == "Locomotion":
		_blend = float(step.blend)
		_tree.set("parameters/Locomotion/blend_position", _blend)
	elif str(step.state) == "Crouch":
		_tree.set("parameters/Crouch/blend_position", float(step.crouch))


func _capture(step_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var absolute := ProjectSettings.globalize_path(SCREEN_DIR)
	DirAccess.make_dir_recursive_absolute(absolute)
	var path := absolute.path_join("%s.png" % step_name)
	var err := image.save_png(path)
	print("SCREENSHOT ", step_name, " err=", err, " path=", path)
