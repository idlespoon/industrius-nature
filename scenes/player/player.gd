extends CharacterBody3D

const Talents = preload("res://game/combat/talents.gd")
const CombatRays = preload("res://game/combat_rays.gd")
const Movement = preload("res://net/movement.gd")
const Water = preload("res://game/water.gd")
const Winds = preload("res://game/winds.gd")
const CharacterVisual = preload("res://scenes/player/character_visual.gd")
const CharacterCatalog = preload("res://game/character_catalog.gd")
const ChatOverlayScript = preload("res://scenes/player/chat_overlay.gd")
const InGameMenuScript = preload("res://scenes/player/in_game_menu.gd")
const CombatKit = preload("res://scenes/combat/combat_kit.gd")
const CombatControl = preload("res://scenes/combat/combat_control.gd")
const GearVisual = preload("res://scenes/player/gear_visual.gd")
const Motion = preload("res://scenes/player/motion.gd")

@export var locomotion := 0
@export var model_id := "regular_male"
@export var skin_id := "dark"
@export var hair_id := "none"
@export var display_name := ""
@export var stance := 0
@export var held_def := ""
@export var harvest_left := 0.0
@export var harvest_total := 0.0
## Worn armor sets, active effects and movement speed, set by the combat kit on the server.
@export var gear_look := ""
@export var combat_flags := 0
@export var move_scale := 1.0
## Bits of motion.gd: ready to fight, tired, wounded, loaded. Set on the server.
@export var motion_flags := 0
## What the body does besides walking, such as a dodge. See motion.gd.
@export var motion_act := 0

const HARVEST_SECONDS := 2.4
## Clip length and the moment the tool lands, measured from the Quaternius clips.
const STRIKE_TIMES := {
	"chop": {"every": 0.967, "at": 0.15},
	"mine": {"every": 0.9, "at": 0.125},
}
const SHOT_EVENTS := {
	"hunting_rifle": "shot_rifle",
	"pump_shotgun": "shot_shotgun",
	"hunting_bow": "shot_bow",
}
const BANK_WIDTH := 8
const BANK_HEIGHT := 48
const FOOT_SOLE_DROP := 0.06
## Local prediction is kept unless the delayed server pose exceeds these errors.
const IDLE_CORRECT_M := 0.06
const MOVE_CORRECT_M := 0.90
## Past this the server moved the player on purpose, such as a respawn, so snap.
const SNAP_CORRECT_M := 3.0
## Share of the remaining error removed by each late snapshot.
const CORRECT_BLEND := 0.2
## How far beside the way just travelled the server may place a moving player before anything is corrected.
const TRAIL_AGREE_M := 0.35
const MELT_BLEND := 0.1
## Inputs the server keeps waiting at most, in steps.
const INPUT_QUEUE := 12
const Playback = preload("res://scenes/player/playback.gd")

var owner_peer_id := 0
var character_id := ""
var _persist_has_save := false

var _wish := Vector2.ZERO
var _yaw := 0.0
var _jump := false
var _sprint := false
var _jump_held := false
var _gait := Movement.GAIT_JOG
## How fast the walking key walks, set with the mouse wheel.
var _walk_pace := Movement.WALK_SPEED if Movement.weighty else 3.2
var _moves: Node
var _stance := Movement.STANCE_STAND
var _applied_stance := Movement.STANCE_STAND
var _climb := false
var _jump_latch := 0.0
var _action_clip := ""
var _action_left := 0.0
var _predicted := Vector3.ZERO
var _predicted_yaw := 0.0
var _settle_until_msec := 0
var _strikes_played := 0
var _have_prediction := false
var _trail_speed := 0.0
var _trail := PackedVector3Array() # where this player was in the last moments, and when
var _trail_msec := PackedInt64Array()
var _trail_until_msec := 0
var _diag_corr_count := 0
var _climb_until_msec := 0
var _diag_corr_dist := 0.0
var _diag_pred_err := 0.0
var _diag_snap_interval := 0.0
var _diag_snap_jitter := 0.0
var _diag_last_snap_msec := 0
var _diag_last_server := Vector3.ZERO
var _diag_visual_disp := 0.0
## The physics step of the server in which the replicated place was true.
@export var net_step := 0
var _playback := Playback.new()
var _remote_have := false
var _shown_step := -1
var _shown_usec := 0
var _playback_running := false
var _soles_stance := -99
var _shown_model := ""
var _shown_skin := ""
var _shown_hair := ""
var _shown_held := ""
var _shown_gear := "-"
var _shown_name := ""
var _anim: AnimationPlayer
var _seen_players := 0
var _have_other_origin := false
var _other_origin := Vector3.ZERO
var _other_moved := 0.0
var _other_model := ""
var _other_hair := ""
var _other_name := ""
var _other_rig := 0
var _phase := "observe"
var _hold := 0.0
var _self_from := Vector3.ZERO
var _elapsed := 0.0
var _stopped_z := 1000.0
var _other_stopped_z := 1000.0
var _focus: Node3D
var _prompt: Label
var inventory := InventoryGrid.new()
var credits := 0
var hotbar: Array[String] = ["", "", "", "", ""]
var trade_offer: Array[String] = []
var equipped_uid := ""
var level := 1
var xp := 0
var class_id := "survivor"
var skill_ranks := {}
var bank := InventoryGrid.new()
var strength := 1
var endurance := 1
var magazine := 0
var _health: Health
var _kit: CombatKit
var _motion: Motion
const REST_AFTER_HURT_MS := 10000
var _hurt_at := -REST_AFTER_HURT_MS
var _inv_ui: CanvasLayer
var _trade_ui: CanvasLayer
var _prod_ui: CanvasLayer
var _hud: CanvasLayer
var _ui: Node
var _open_production_path := NodePath()
var _prod_opened := false
var _open_container_path := NodePath()
var _bank_open := false
var _trading := false
var _seen_tx := {}
var ui_capture_active := false
var _hint_layer: CanvasLayer
var _net_label: Label
var _net_accum := 0.0
var _attack_cd := 0.0
var _inputs: Array[Array] = [] # server only: what the player pressed, one entry for each step
var _inputs_owed := 0
var _inputs_calm := 0
var _respawn_at := Vector3.ZERO
const INTERACT_RAY := 10.0
const INTERACT_MASK := 5
const InventoryPanelScript = preload("res://scenes/ui/inventory_panel.gd")
const QuestRewardScript = preload("res://scenes/ui/quest_reward.gd")
const TradePanelScript = preload("res://scenes/ui/trade_panel.gd")
const HudScript = preload("res://scenes/ui/hud.gd")
const ProductionPanelScript = preload("res://scenes/ui/production_panel.gd")
const UiControllerScript = preload("res://scenes/ui/ui_controller.gd")
const BuildModeScript = preload("res://scenes/build/build_mode.gd")
const SystemsPanelScript = preload("res://scenes/ui/systems_panel.gd")
const DialoguePanelScript = preload("res://scenes/ui/dialogue_panel.gd")
const QuestTrackerScript = preload("res://scenes/ui/quest_tracker.gd")
const ConstructionRules = preload("res://game/construction_rules.gd")
var _build: Node
var _systems: CanvasLayer
var _dialogue: CanvasLayer
var _quest_tracker: CanvasLayer
var _quest_reward: CanvasLayer
var _quest_sig := ""
var _quest_seen_msec := 0
var _quest_next_msec := 0
## How far beside the crosshair something may be, in radians, and still answer to E.
const NEAR_CROSSHAIR := 0.38
var _near_found: Node3D
var _talk_spot := Vector3.INF
var _near_next_msec := 0
var _build_seq := 0
var _settlement_label: Label
var _chat: CanvasLayer
var _menu: CanvasLayer
var _nameplate: Label3D
var _stance_message_left := 0.0
var _debug_overlay := false
var _pending_harvest: Node
var _pending_container: Node
var dev_cheat := false
## Names the system that moves the player instead of walking, such as "vehicle". Empty while on foot.
var held_by := ""
## The vehicle this character sits in.
var riding: Node3D


func is_local_owner() -> bool:
	return owner_peer_id > 1 and owner_peer_id == multiplayer.get_unique_id()


func _ready() -> void:
	add_to_group("player")
	$Visual.position.y = 0.0
	process_priority = 100
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(45.0)
	_self_from = global_position
	_respawn_at = global_position
	if character_id.is_empty():
		character_id = "peer_%d" % owner_peer_id
	inventory.setup(8, 10, "player_%s" % character_id)
	bank.setup(BANK_WIDTH, BANK_HEIGHT, "bank_%s" % character_id)
	_health = Health.new()
	_health.name = "Health"
	add_child(_health)
	_health.setup(100.0)
	_health.died.connect(_on_player_died)
	_kit = CombatKit.new()
	_kit.name = "Kit"
	add_child(_kit)
	_motion = Motion.new()
	_motion.name = "Motion"
	add_child(_motion)
	if is_local_owner():
		_moves = load("res://scenes/player/move_control.gd").new()
		_moves.name = "MoveControl"
		add_child(_moves)
	_ensure_capsule()
	var saved: Dictionary = Persist.load_character_blob(character_id) if multiplayer.is_server() and _persist_has_save else {}
	if not saved.is_empty():
		# The body is built once, with the look it was saved with.
		_take_look(saved)
	_build_body()
	_build_animations()
	$CameraRig.position.y = 1.2
	_add_hint()
	_refresh_held_visual()
	if multiplayer.is_server():
		if _persist_has_save:
			apply_persist_blob(saved)
		else:
			_seed_starter_items()
			Economy.ensure_wallet(owner_peer_id)
			credits = Economy.credits_of(owner_peer_id)
			if Persist:
				Persist.mark_character_dirty(character_id)
				Persist.save_character_now(character_id, self)
		call_deferred("_push_inventory")
		call_deferred("_push_credits")
		call_deferred("_push_stats")
	if is_local_owner():
		_setup_inventory_ui()
		_setup_production_ui()
		_setup_hud()
		_setup_build_mode()
		_setup_social_ui()
		add_child(CombatControl.new())
		if model_id == "regular_male" and skin_id == "dark" and hair_id == "none":
			model_id = CharacterCatalog.sanitize_model(Session.model_id)
			skin_id = CharacterCatalog.sanitize_skin(Session.skin_id if not Session.skin_id.is_empty() else CharacterCatalog.default_skin_for_peer(owner_peer_id))
			hair_id = CharacterCatalog.sanitize_hair(model_id, Session.hair_id if not Session.hair_id.is_empty() else CharacterCatalog.default_hair_for_model(model_id))
			request_appearance.rpc_id(1, model_id, skin_id, hair_id)
		if not Session.ui_capture_dir.is_empty():
			call_deferred("_start_ui_capture")
		call_deferred("_request_outpost_reward")
	elif skin_id == "adventurer" or skin_id.is_empty():
		skin_id = CharacterCatalog.default_skin_for_peer(owner_peer_id)
		_rebuild_visual()


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		net_step = Engine.get_physics_frames()
	if riding != null:
		_held_step(delta)
		return
	_keep_local_pose()
	_elapsed += delta
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_action_left = maxf(0.0, _action_left - delta)
	_stance_message_left = maxf(0.0, _stance_message_left - delta)
	_play_tool_strikes()
	if multiplayer.is_server():
		_next_input()
	if harvest_left > 0.0:
		harvest_left = maxf(0.0, harvest_left - delta)
		_wish = Vector2.ZERO
		_jump = false
		if harvest_left <= 0.0 and multiplayer.is_server():
			_finish_pending_action()
			_action_clip = ""
			_action_left = 0.0
			harvest_total = 0.0
			sync_action.rpc("")
	if multiplayer.is_server() and harvest_left <= 0.0:
		_interrupt_ordinary_action()
	if harvest_left <= 0.0 and _action_clip in ["chop", "mine", "harvest"]:
		_action_clip = ""
		_action_left = 0.0
	if harvest_left <= 0.0 and _action_left <= 0.0:
		if multiplayer.is_server() and not _action_clip.is_empty():
			_finish_pending_action()
		_action_clip = ""
	if multiplayer.is_server():
		if _health and _health.alive:
			_climb = _detect_climb()
			_motion.sense(delta)
			_motion.tick(delta)
			_stance = _resolved_stance(_stance)
			var result: Dictionary = Movement.step(
				velocity, _wish, _yaw, _motion.may_jump(_jump), _motion.may_sprint(_sprint), is_on_floor(), delta, _gait, _stance, _jump_held, _climb, move_scale * _motion.speed_scale(), _motion.steady()
			)
			_swim(result, _jump, delta)
			velocity = _kit.steer(_motion.steer(result.velocity, delta), delta)
			_yaw = float(result.yaw)
			_jump = false
			stance = int(result.stance)
			# Diving is asked for with crouch, which must last until the next input arrives.
			if int(result.locomotion) != Movement.LOCO_SWIM:
				_stance = stance
			_applied_stance = _stance
			_apply_stance_shape()
			var before := velocity
			_mind_the_distance()
			move_and_slide()
			_try_step_up(before)
			_motion.turn(delta)
			locomotion = _motion.gait(int(result.locomotion))
		return
	if is_local_owner():
		_send_local_input(delta)
		_interrupt_inventory_motion()
		_predict_local(delta)
		if Session.drive:
			_drive_probe()
		elif Session.watch:
			_watch_probe()
		elif Session.stance_watch:
			_stance_watch_probe()
		elif Session.prod_watch:
			_prod_watch_probe()
		elif Session.build_watch:
			_build_watch_probe()


func _input(event: InputEvent) -> void:
	if not is_local_owner() or Session.drive or Session.watch or DevConsole.is_open():
		return
	if event.is_action_pressed("inventory") and not event.is_echo():
		_toggle_inventory()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and Input.is_action_pressed("walk") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var turn := int(event.button_index == MOUSE_BUTTON_WHEEL_UP) - int(event.button_index == MOUSE_BUTTON_WHEEL_DOWN)
		if turn != 0:
			_walk_pace = clampf(_walk_pace + turn * 0.3, Movement.WALK_SLOWEST, Movement.WALK_FASTEST)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		if handle_cancel():
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if riding == null:
		_keep_local_pose()
		_smooth_remote(_delta)
	elif is_instance_valid(riding):
		riding.seat_player(self)
	if is_local_owner():
		_net_accum += _delta
		var refresh := 0.25 if _debug_overlay else 1.0
		if _net_accum >= refresh:
			_net_accum = 0.0
			_refresh_net_label()
	if is_local_owner() and not Session.drive and not Session.watch:
		_update_focus()
		var ui_open := false
		if _ui != null:
			ui_open = bool(_ui.is_blocking())
		if _hud:
			var gathering := harvest_left > 0.0
			if ui_open and gathering and _hud.has_method("set_gather_overlay"):
				_hud.visible = true
				_hud.set_gather_overlay(true)
			else:
				if _hud.has_method("set_gather_overlay"):
					_hud.set_gather_overlay(false)
				_hud.visible = not ui_open and not held_by in ["ship", "pod"] and not _panel_open() and not (_dialogue != null and bool(_dialogue.visible))
				_hud.set_hotbar_shown(_build == null or not bool(_build.get("active")))
		var bag_open := _ui != null and int(_ui.get("state")) == 1 and _open_container_path.is_empty() and not _bank_open
		var gather_view := bag_open and harvest_left > 0.0
		if _inv_ui != null and _inv_ui.has_method("set_side_view"):
			_inv_ui.set_side_view(gather_view)
		if has_node("CameraRig") and $CameraRig.has_method("set_side_frame"):
			$CameraRig.set_side_frame(gather_view)
		if _hud and _hud.has_method("set_crosshair"):
			var placing := _build != null and bool(_build.get("active"))
			_hud.set_crosshair(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not placing and harvest_left <= 0.0)
		if _chat != null:
			# Half a chat line behind a window is only noise.
			_chat.visible = bool(_chat.get("open")) or not (ui_open or _panel_open() or (_dialogue != null and bool(_dialogue.visible)))
		if _hint_layer:
			_hint_layer.visible = not ui_open and not held_by in ["ship", "pod"]
		_set_nameplates_visible(not HudScript.covered(self))
		var chatting := _chat != null and bool(_chat.get("open"))
		var menu_open := _menu != null and bool(_menu.get("open"))
		var dialogue_open := _dialogue != null and bool(_dialogue.visible)
		if chatting or menu_open or (_systems != null and bool(_systems.visible)) or dialogue_open or (has_node("CombatControl") and $CombatControl.panel != null and $CombatControl.panel.visible) or (Fleet and Fleet.blocks_input()) or Vehicles.blocks_input():
			ui_open = true
		if dialogue_open:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if not ui_open and _chat != null and Input.is_action_just_pressed("chat"):
			_chat.toggle()
			ui_open = true
		if Input.is_action_just_pressed("debug_overlay"):
			_debug_overlay = not _debug_overlay
			_apply_debug_overlay()
		if not chatting and not menu_open and Input.is_action_just_pressed("free_cursor"):
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		if Social:
			Social.set_talking(not ui_open and Input.is_action_pressed("voice"))
		if riding != null and not ui_open and Input.is_action_just_pressed("interact"):
			Vehicles.request_leave.rpc_id(1)
		# Whatever holds the player also takes the movement, attack and building keys.
		if not held_by.is_empty():
			ui_open = true
		var building := _build != null and bool(_build.get("active"))
		if not ui_open and Input.is_action_just_pressed("build"):
			_build.toggle()
			building = _build != null and bool(_build.get("active"))
		if building and not ui_open:
			if Input.is_action_just_pressed("reload"):
				_build.rotate_piece()
			if Input.is_action_just_pressed("attack"):
				_build.request_place()
			if Input.is_action_just_pressed("pickup_object"):
				_build.cycle_finish()
			if Input.is_action_just_pressed("interact"):
				_build.step_category(1)
			elif Input.is_action_just_pressed("inventory_drop"):
				_build.step_category(-1)
			for i in 6:
				if Input.is_action_just_pressed("hotbar_%d" % (i + 1)):
					_build.select_category(i)
		if harvest_left <= 0.0 and not ui_open and not building and Input.is_action_just_pressed("interact"):
			_try_interact()
		if not ui_open and Input.is_action_just_pressed("trade"):
			_try_start_trade()
		var mouse_captured := Session.steering()
		if harvest_left <= 0.0 and not ui_open and not building and mouse_captured and Input.is_action_just_pressed("attack") and not _kit.handles(_equipped_def()):
			request_attack.rpc_id(1, _client_aim_point())
		if not ui_open and not building and Input.is_action_just_pressed("reload"):
			request_reload.rpc_id(1)
		if not ui_open and not building and Input.is_action_just_pressed("equip"):
			_equip_from_hotbar(0)
		if not ui_open and not building:
			for i in 5:
				if Input.is_action_just_pressed("hotbar_%d" % (i + 1)):
					_equip_from_hotbar(i)
		if not ui_open and not building:
			_handle_structure_keys()
			_handle_system_keys()
		_refresh_settlement_label()
		# Reading every quest and building piece is slow, so the list follows a few times a second.
		if Time.get_ticks_msec() >= _quest_next_msec:
			_quest_next_msec = Time.get_ticks_msec() + 250
			_refresh_quest_tracker()
		elif _quest_tracker != null and _panel_open():
			_quest_tracker.visible = false
	if _shown_model != model_id or _shown_skin != skin_id or _shown_hair != hair_id:
		_dress()
	elif _shown_gear != gear_look:
		_shown_gear = gear_look
		GearVisual.apply(self, gear_look)
	if _shown_name != display_name:
		_refresh_nameplate()
	if not multiplayer.is_server() and not is_local_owner():
		_stance = stance
		_applied_stance = stance
	_apply_stance_shape()
	if _anim == null:
		_refresh_held_visual()
		return
	var looping := harvest_left > 0.0 and _action_clip in ["chop", "mine", "harvest"]
	CharacterVisual.play_locomotion(_anim, _motion.posture() if _motion != null else locomotion, _action_clip, looping)
	if locomotion == Movement.LOCO_SEAT and riding == null:
		$Visual.position.y = 0.2 # the pilot of a ship sits higher than one in a rover
	if _soles_stance != _stance:
		CharacterVisual.align_soles(self)
		_soles_stance = _stance
	if is_local_owner() and _hud and _hud.has_method("set_harvest_progress"):
		var progress := 0.0
		if harvest_total > 0.0 and harvest_left > 0.0:
			progress = 1.0 - harvest_left / harvest_total
		_hud.set_harvest_progress(progress, harvest_left > 0.0)
	_refresh_held_visual()
	CharacterVisual.align_held(self)


@rpc("any_peer", "unreliable_ordered", "call_remote")
func submit_input(wish_x: float, wish_y: float, jump: bool, sprint: bool, yaw: float, gait: int = 1, stance_id: int = 0, jump_held: bool = false) -> void:
	if not multiplayer.is_server():
		return
	if not Movement.allows_sender(multiplayer.get_remote_sender_id(), owner_peer_id):
		return
	var input := [Movement.clamp_wish(wish_x, wish_y), jump, sprint, yaw, clampi(gait & 15, Movement.GAIT_WALK, Movement.GAIT_SPRINT), clampi(stance_id, Movement.STANCE_STAND, Movement.STANCE_PRONE), jump_held, gait >> 4]
	if riding != null:
		_inputs.clear()
		_use_input(input)
		return
	_inputs.append(input)
	# Nobody gets more steps than the server takes, however fast the packets come.
	if _inputs.size() > INPUT_QUEUE:
		_use_input(_inputs.pop_front())


## The server takes one input for each of its steps, as the player's own computer did, so that both walk the same way
## even when the network delivers several at once or keeps some back.
func _next_input() -> void:
	if _inputs.is_empty():
		# Late. Go on as before, and leave out as many of the late ones as were guessed.
		_inputs_owed = mini(_inputs_owed + 1, INPUT_QUEUE)
		return
	while _inputs_owed > 0 and _inputs.size() > 1 and _same_keys(_inputs[0]):
		_inputs.pop_front()
		_inputs_owed -= 1
	_use_input(_inputs.pop_front())
	if _inputs.is_empty():
		_inputs_calm += 1
		if _inputs_calm > 30:
			_inputs_calm = 0
			_inputs_owed = maxi(_inputs_owed - 1, 0)


func _same_keys(input: Array) -> bool:
	return input[0].is_equal_approx(_wish) and not input[1] and input[2] == _sprint and input[4] == _gait and input[5] == _stance and input[6] == _jump_held and input[7] == _motion.taken


func _use_input(input: Array) -> void:
	var busy := harvest_left > 0.0
	_wish = Vector2.ZERO if busy else input[0]
	_sprint = input[2]
	_yaw = input[3]
	_gait = input[4]
	_motion.take_wish(int(input[7]))
	_stance = input[5]
	_jump_held = input[6]
	if input[1] and not busy:
		_jump = true


func _send_local_input(delta: float) -> void:
	if multiplayer.multiplayer_peer == null or ui_capture_active:
		return
	if harvest_left > 0.0:
		_wish = Vector2.ZERO
		submit_input.rpc_id(1, 0.0, 0.0, false, false, _sample_yaw(), _gait, _stance, false)
		return
	if _chat != null and bool(_chat.get("open")):
		_let_go()
		submit_input.rpc_id(1, 0.0, 0.0, false, false, _sample_yaw(), _gait, _stance, false)
		return
	if _menu != null and bool(_menu.get("open")):
		_let_go()
		submit_input.rpc_id(1, 0.0, 0.0, false, false, _sample_yaw(), _gait, _stance, false)
		return
	var sample := _read_input(delta)
	_wish = Movement.clamp_wish(sample.x, sample.y)
	_jump = sample.z > 0.5
	if _moves != null:
		_moves.step(delta)
	_motion.reach(_sample_yaw())
	submit_input.rpc_id(1, sample.x, sample.y, sample.z > 0.5, sample.w > 0.5, _sample_yaw(), _gait | (_motion.wish_code() << 4), _stance, _jump_held)


## While typing or in the menu no key moves the player, neither here nor on the server.
## Without this the own screen keeps walking on with the last keys while something is being typed.
func _let_go() -> void:
	_wish = Vector2.ZERO
	_jump_latch = 0.0
	_jump = false
	_jump_held = false
	_sprint = false


func _sample_yaw() -> float:
	if Session.drive or Session.watch:
		return 0.0
	if has_node("CameraRig"):
		return $CameraRig.yaw()
	return 0.0


func _ui_blocks() -> bool:
	return _ui != null and bool(_ui.is_blocking())


func _read_input(delta: float) -> Vector4:
	if Session.drive or (Session.watch and _phase == "solo"):
		return Vector4(0.0, -1.0, 0.0, 0.0)
	if Session.watch or Session.stance_watch:
		return Vector4.ZERO
	if Session.stance_drive:
		_stance = Movement.STANCE_PRONE if _elapsed > 2.0 else Movement.STANCE_CROUCH
		_gait = Movement.GAIT_WALK
		return Vector4(0.35, 0.0, 0.0, 0.0)
	if Input.is_action_just_pressed("jump"):
		_jump_latch = 0.12
	var jump := _jump_latch > 0.0
	_jump_latch = maxf(_jump_latch - delta, 0.0)
	_jump_held = Input.is_action_pressed("jump")
	_sprint = Input.is_action_pressed("sprint")
	var ui_blocking := _ui != null and bool(_ui.is_blocking())
	if not ui_blocking and Input.is_action_just_pressed("crouch"):
		_request_stance(Movement.STANCE_STAND if _stance == Movement.STANCE_CROUCH else Movement.STANCE_CROUCH)
	elif not ui_blocking and Input.is_action_just_pressed("prone"):
		_request_stance(Movement.STANCE_STAND if _stance == Movement.STANCE_PRONE else Movement.STANCE_PRONE)
	if _sprint:
		_gait = Movement.GAIT_SPRINT
		if _stance != Movement.STANCE_STAND:
			_request_stance(Movement.STANCE_STAND)
	elif Input.is_action_pressed("walk"):
		_gait = Movement.GAIT_WALK
	else:
		_gait = Movement.GAIT_JOG
	var wish := Movement.clamp_wish(Input.get_axis("move_left", "move_right"), Input.get_axis("move_forward", "move_back"))
	if _gait == Movement.GAIT_WALK:
		wish *= _walk_pace / Movement.WALK_FASTEST
	return Vector4(
		wish.x,
		wish.y,
		1.0 if jump else 0.0,
		1.0 if _sprint else 0.0
	)


func _drive_probe() -> void:
	_seen_players = maxi(_seen_players, get_tree().get_nodes_in_group("player").size())
	if _seen_players < 2:
		_fail_probe_after(10.0, "drive waiting for both players, seen=%d" % _seen_players)
		return
	var moved := global_position.distance_to(_self_from)
	_stopped_z = minf(_stopped_z, global_position.z)
	if moved > 0.8:
		_hold += get_physics_process_delta_time()
	if _hold > 1.0:
		_finish_probe("OK seen=%d moved=%.2f stopped_z=%.2f" % [_seen_players, moved, _stopped_z])
		return
	_fail_probe_after(15.0, "drive seen=%d moved=%.2f" % [_seen_players, moved])


func _stance_watch_probe() -> void:
	var others: Array[Node] = []
	for node in get_tree().get_nodes_in_group("player"):
		if node != self and is_instance_valid(node) and node.is_inside_tree():
			others.append(node)
	if others.is_empty():
		_fail_probe_after(12.0, "stance watch waiting for the other player")
		return
	var other := others[0]
	var other_stance := int(other.get("stance"))
	var other_loco := int(other.get("locomotion"))
	if other_stance == Movement.STANCE_PRONE and other_loco == Movement.LOCO_PRONE:
		_finish_probe("OK stance=%d locomotion=%d" % [other_stance, other_loco])
		return
	_fail_probe_after(14.0, "stance watch stance=%d locomotion=%d" % [other_stance, other_loco])


func _watch_probe() -> void:
	var others: Array[Node] = []
	for node in get_tree().get_nodes_in_group("player"):
		if node != self and is_instance_valid(node) and node.is_inside_tree():
			others.append(node)
	_seen_players = maxi(_seen_players, others.size() + 1)
	if _phase == "observe":
		if not others.is_empty():
			var other := others[0] as Node3D
			if not _have_other_origin:
				_other_origin = other.global_position
				_have_other_origin = true
			_other_moved = maxf(_other_moved, other.global_position.distance_to(_other_origin))
			_other_stopped_z = minf(_other_stopped_z, other.global_position.z)
			_other_model = str(other.get("model_id"))
			_other_hair = str(other.get("hair_id"))
			_other_name = str(other.get("display_name"))
			_other_rig = 1 if other.find_child("Skeleton3D", true, false) != null else 0
		if _seen_players >= 2 and _other_moved > 0.8 and others.is_empty():
			_phase = "solo"
			_self_from = global_position
			_hold = 0.0
		else:
			_fail_probe_after(15.0, "watch seen=%d other_moved=%.2f others=%d" % [_seen_players, _other_moved, others.size()])
		return
	var self_moved := global_position.distance_to(_self_from)
	if self_moved > 1.0:
		_finish_probe(
			"OK seen=%d other_moved=%.2f remaining=%d self_moved=%.2f other_stopped_z=%.2f model=%s hair=%s name=%s rig=%d other_model=%s other_hair=%s other_name=%s other_rig=%d"
			% [_seen_players, _other_moved, get_tree().get_nodes_in_group("player").size(), self_moved, _other_stopped_z, model_id, hair_id, display_name, 1 if find_child("Skeleton3D", true, false) != null else 0, _other_model, _other_hair, _other_name, _other_rig]
		)
		return
	_fail_probe_after(20.0, "watch solo seen=%d self_moved=%.2f" % [_seen_players, self_moved])


func _prod_watch_probe() -> void:
	var furnace := get_tree().current_scene.get_node_or_null("Production/Furnace")
	if furnace == null:
		_fail_probe_after(12.0, "prod watch missing furnace")
		return
	if not _prod_opened and furnace.can_reach(global_position):
		furnace.request_interact.rpc_id(1)
		_prod_opened = true
	var seen := int(furnace.output_inventory.count_def("charcoal"))
	var project := get_tree().current_scene.get_node_or_null("Production/GeneratorProject")
	var done := project != null and bool(project.completed)
	if seen >= 1 and done:
		_finish_probe("OK charcoal=%d generator=1" % seen)
		return
	_fail_probe_after(18.0, "prod watch charcoal=%d generator=%s" % [seen, str(done)])


func _fail_probe_after(limit: float, detail: String) -> void:
	if Session.report_path.is_empty() or _elapsed < limit:
		return
	_finish_probe("FAIL " + detail)


func _finish_probe(line: String) -> void:
	if Session.report_path.is_empty():
		return
	Session.write_report(line)
	get_tree().quit(0 if line.begins_with("OK") else 1)


## Stands in for walking while a vehicle or another system moves the player.
func _held_step(delta: float) -> void:
	if _motion.act != Motion.NONE:
		# A seat ends every dodge and climb, so that nothing goes on from there after getting out.
		_motion._end()
	_motion._owed_climb = []
	_elapsed += delta
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_action_left = 0.0
	_action_clip = ""
	_stance_message_left = maxf(0.0, _stance_message_left - delta)
	_wish = Vector2.ZERO
	_jump = false
	velocity = Vector3.ZERO
	_have_prediction = false
	_remote_have = false


## True while a window or the chat has the keyboard.
func ui_blocks_driving() -> bool:
	for panel: Node in [_chat, _menu]:
		if panel != null and bool(panel.get("open")):
			return true
	return (_ui != null and bool(_ui.is_blocking())) or (_systems != null and _systems.visible) or (_dialogue != null and _dialogue.visible)


func _update_focus() -> void:
	# Walking off ends a conversation or puts a note away.
	if _dialogue != null and bool(_dialogue.visible):
		if _talk_spot == Vector3.INF:
			_talk_spot = global_position
		elif global_position.distance_to(_talk_spot) > 2.5:
			_dialogue.close()
			_talk_spot = Vector3.INF
	else:
		_talk_spot = Vector3.INF
	if riding != null or not held_by.is_empty() or (_dialogue != null and bool(_dialogue.visible)):
		_focus = null
		if _stance_message_left <= 0.0:
			_show_prompt("")
		return
	_focus = _ray_interactable()
	if _focus == null or not _focus.can_reach(global_position):
		_focus = _near_crosshair()
	if _stance_message_left > 0.0:
		return
	if _focus != null and _focus.can_reach(global_position):
		var prompt := "[{interact}] %s" % str(_focus.get("prompt_text"))
		if _pickup_piece() != null:
			prompt += "    [{pickup_object}] Pick up"
		_show_prompt(prompt)
	else:
		_show_prompt("")
		_focus = null


func _try_interact() -> void:
	if _focus == null:
		return
	if not _focus.can_reach(global_position):
		_show_stance_message("Out of Range")
		AudioHooks.play_ui("ui_error")
		return
	if _focus.has_method("harvest_block_reason"):
		var reason := str(_focus.harvest_block_reason(owner_peer_id))
		if not reason.is_empty():
			_show_stance_message(reason)
			AudioHooks.play_ui("ui_error")
		else:
			AudioHooks.play_ui("interact")
	else:
		AudioHooks.play_ui("interact")
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		_focus.apply_interact_for_test(maxi(owner_peer_id, 2), global_position)
		return
	_focus.request_interact.rpc_id(1)


func _ray_interactable() -> Node3D:
	if not has_node("CameraRig/SpringArm3D/Camera3D"):
		return null
	var camera := $CameraRig/SpringArm3D/Camera3D as Camera3D
	var space := get_world_3d().direct_space_state
	if space == null:
		return null
	var from := camera.get_camera_transform().origin
	var to := from - camera.global_transform.basis.z * INTERACT_RAY
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = INTERACT_MASK
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return null
	var node := hit.collider as Node
	while node != null:
		if node.is_in_group("interactable"):
			return _prefer_door(node as Node3D)
		node = node.get_parent()
	return null


## The view sits past the shoulder, so the crosshair easily misses someone standing right in front.
## Then the closest thing to the crosshair counts, if it is in reach and nothing is in the way.
func _near_crosshair() -> Node3D:
	if Time.get_ticks_msec() < _near_next_msec:
		return _near_found if is_instance_valid(_near_found) and _near_found.is_inside_tree() and _near_found.can_reach(global_position) else null
	_near_next_msec = Time.get_ticks_msec() + 100
	_near_found = null
	var camera := get_node_or_null("CameraRig/SpringArm3D/Camera3D") as Camera3D
	if camera == null:
		return null
	var from := camera.get_camera_transform().origin
	var ahead := -camera.global_transform.basis.z
	var best := NEAR_CROSSHAIR
	for node: Node3D in get_tree().get_nodes_in_group("interactable"):
		if not node.is_visible_in_tree() or node.global_position.distance_squared_to(global_position) > 36.0 or not node.has_method("can_reach") or not node.can_reach(global_position):
			continue
		var at: Vector3 = node.focus_point() if node.has_method("focus_point") else node.global_position + Vector3.UP
		var off := ahead.angle_to(at - from)
		if off >= best:
			continue
		var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.5, at)
		query.collision_mask = 1
		query.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and not node.is_ancestor_of(hit.collider) and hit.collider != node and (hit.position as Vector3).distance_to(at) > 0.6:
			continue
		best = off
		_near_found = node
	return _near_found


func _prefer_door(node: Node3D) -> Node3D:
	if node == null or str(node.get("role")) != "doorway":
		return node
	var best: Node3D = null
	var best_d := 0.8
	for piece in get_tree().get_nodes_in_group("building"):
		if str(piece.get("role")) != "door":
			continue
		var dist: float = piece.global_position.distance_to(node.global_position)
		if dist < best_d:
			best_d = dist
			best = piece
	return best if best != null else node


func _refresh_net_label() -> void:
	if _net_label == null:
		return
	var fps := Engine.get_frames_per_second()
	var rtt := -1.0
	var loss := -1.0
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer != null and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		var packet_peer := peer.get_peer(1)
		if packet_peer != null:
			rtt = packet_peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)
			loss = packet_peer.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS)
	var frame_ms := 1000.0 / maxf(1.0, float(fps))
	var lines := "FPS %d  frame %.1f ms" % [fps, frame_ms]
	if rtt >= 0.0:
		lines += "  RTT %.0f ms  loss %.1f%%" % [rtt, loss]
	lines += "\npred %.3f m  corr %d  last %.3f m" % [_diag_pred_err, _diag_corr_count, _diag_corr_dist]
	lines += "\nsnap %.0f ms  jitter %.0f ms  sole y %.3f" % [_diag_snap_interval * 1000.0, _diag_snap_jitter * 1000.0, _diag_visual_disp]
	if multiplayer.is_server():
		lines += "\nserver sim (authority)"
	_net_label.text = lines
	_net_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _apply_debug_overlay() -> void:
	if _hint_layer == null:
		return
	var hint := _hint_layer.get_node_or_null("DebugHint") as Label
	if hint:
		hint.visible = _debug_overlay
	if _net_label:
		_net_label.visible = _debug_overlay
	if _settlement_label:
		_settlement_label.visible = _debug_overlay


## Servers and most tests have no panels. A test that plays like a person without a window sets PLAY_WITHOUT_WINDOW.
func _no_screen() -> bool:
	return DisplayServer.get_name() == "headless" and (Session.mode == "server" or not (OS.has_environment("PLAY_WITHOUT_WINDOW") or OS.has_environment("HEADLESS_PLAY")))


func _add_hint() -> void:
	if not is_local_owner() or _no_screen():
		return
	var layer := CanvasLayer.new()
	layer.layer = 16
	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	label.offset_left = 12
	label.offset_top = 8
	label.offset_right = -12
	label.offset_bottom = 64
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.name = "DebugHint"
	label.text = "{walk} walk  {sprint} sprint  {crouch} crouch  {prone} prone  {jump} jump  {attack} attack  {chat} chat  {voice} voice  {trade} trade  {free_cursor} cursor  Esc menu  {debug_overlay} debug  %s" % (display_name if not display_name.is_empty() else "Player")
	_settlement_label = Label.new()
	_settlement_label.position = Vector2(12, 106)
	_settlement_label.text = "Outpost --"
	_settlement_label.visible = false
	label.visible = false
	layer.add_child(_settlement_label)
	layer.add_child(label)
	_net_label = Label.new()
	_net_label.position = Vector2(12, 72)
	_net_label.size = Vector2(640, 72)
	_net_label.text = "Net --"
	_net_label.visible = false
	layer.add_child(_net_label)
	add_child(layer)
	_hint_layer = layer


func _setup_inventory_ui() -> void:
	if _no_screen():
		return
	_inv_ui = InventoryPanelScript.new()
	_inv_ui.name = "InventoryUI"
	add_child(_inv_ui)
	_inv_ui.place_requested.connect(_on_place_requested)
	_inv_ui.take_requested.connect(_on_take_requested)
	_inv_ui.rotate_requested.connect(_on_rotate_requested)
	_inv_ui.drop_requested.connect(_on_drop_requested)
	_inv_ui.closed.connect(_on_inventory_closed)
	_inv_ui.split_requested.connect(_on_split_requested)
	_inv_ui.split_place_requested.connect(_on_split_place_requested)
	_inv_ui.split_amount_requested.connect(_on_split_amount_requested)
	_inv_ui.sort_requested.connect(_on_sort_requested)
	_inv_ui.transfer_requested.connect(_on_transfer_requested)
	_inv_ui.hotbar_bind_requested.connect(_on_hotbar_bind_requested)
	_trade_ui = TradePanelScript.new()
	_trade_ui.name = "TradeUI"
	add_child(_trade_ui)
	_trade_ui.offer_changed.connect(_on_trade_offer_changed)
	_trade_ui.credits_changed.connect(_on_trade_credits_changed)
	_trade_ui.ready_pressed.connect(_on_trade_ready_pressed)
	_trade_ui.cancel_pressed.connect(_on_trade_cancel_pressed)
	_trade_ui.accept_pressed.connect(_on_trade_accept_pressed)
	_trade_ui.decline_pressed.connect(_on_trade_decline_pressed)


func _toggle_inventory() -> void:
	if _ui == null:
		return
	_ui.toggle_tab()


func handle_cancel() -> bool:
	if _chat != null and bool(_chat.get("open")):
		_chat.close()
		return true
	if _dialogue != null and bool(_dialogue.visible):
		_dialogue.close()
		return true
	var scanner := get_tree().get_first_node_in_group("scanner_hud")
	if scanner != null and scanner.close_list():
		return true
	if Fleet and Fleet.handle_cancel():
		return true
	if Vehicles.handle_cancel():
		return true
	if _systems != null and bool(_systems.visible):
		_systems.close_panel()
		return true
	if _menu != null and bool(_menu.get("open")):
		_menu.back()
		return true
	if _build != null and _build.cancel():
		return true
	if _ui != null and _ui.handle_cancel():
		return true
	if _menu != null:
		_menu.show_menu(model_id, skin_id, hair_id, gear_look, character_id)
		return true
	return false


func _seed_starter_items() -> void:
	inventory.add_or_stack(Items.catalog().make_instance("ration_pack", 2))
	inventory.add_or_stack(Items.catalog().make_instance("scrap_metal", 15)) # enough for a first few pieces of furniture
	inventory.add_or_stack(Items.catalog().make_instance("primitive_axe", 1))
	inventory.add_or_stack(Items.catalog().make_instance("primitive_pickaxe", 1))
	inventory.add_or_stack(Items.catalog().make_instance("arc_blade_azure", 1))
	inventory.add_or_stack(Items.catalog().make_instance("pulse_pistol", 1))
	inventory.add_or_stack(Items.catalog().make_instance("energy_cell", 120))
	_kit.wear_starter()
	# Hotbar: 1 blade, 2 sidearm, 3 axe, 4 pickaxe. Start with blade equipped + mag loaded.
	var by_def := {}
	for uid in inventory.items.keys():
		var item: ItemInstance = inventory.items[uid].item
		by_def[item.def_id] = uid
	hotbar = [
		str(by_def.get("arc_blade_azure", "")),
		str(by_def.get("pulse_pistol", "")),
		str(by_def.get("primitive_axe", "")),
		str(by_def.get("primitive_pickaxe", "")),
		"",
	]
	equipped_uid = hotbar[0]
	_autoload_magazine()
	call_deferred("_sync_loadout_to_owner")


func _setup_production_ui() -> void:
	if _no_screen():
		return
	_prod_ui = ProductionPanelScript.new()
	_prod_ui.name = "ProductionPanel"
	add_child(_prod_ui)
	_ui = UiControllerScript.new()
	_ui.name = "UiController"
	add_child(_ui)
	_ui.setup(self, _inv_ui, _prod_ui, _trade_ui)


func _setup_build_mode() -> void:
	if _no_screen():
		return
	_build = BuildModeScript.new()
	_build.name = "BuildMode"
	add_child(_build)
	_build.setup(self)


func _unhandled_input(event: InputEvent) -> void:
	if not is_local_owner() or _build == null or not bool(_build.get("active")):
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_build.cycle(-1)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_build.cycle(1)
			get_viewport().set_input_as_handled()


func show_build_message(message: String) -> void:
	if _hud != null and _hud.has_method("toast"):
		_hud.toast(message)


@rpc("authority", "reliable", "call_remote")
func client_build_message(message: String) -> void:
	show_build_message(message)


@rpc("authority", "reliable", "call_remote")
func client_quest_reward(xp_amount: int) -> void:
	if _quest_reward != null and _quest_reward.has_method("show_reward"):
		_quest_reward.show_reward(xp_amount)
	show_build_message("Quest complete. Reward: %d XP." % xp_amount)


func _handle_structure_keys() -> void:
	if _focus == null or not _focus.is_in_group("building"):
		return
	var entity_id := str(_focus.get("entity_id"))
	if entity_id.is_empty():
		return
	_build_seq += 1
	var request_id := "struct-%d-%d" % [Time.get_ticks_msec(), _build_seq]
	if Input.is_action_just_pressed("build_repair"):
		Construction.request_repair.rpc_id(1, entity_id, request_id)
	elif Input.is_action_just_pressed("build_dismantle"):
		Construction.request_dismantle.rpc_id(1, entity_id, request_id)
	elif Input.is_action_just_pressed("build_permission"):
		Construction.request_toggle_settlement_access.rpc_id(1)
	elif Input.is_action_just_pressed("build_lock"):
		Construction.request_toggle_lock.rpc_id(1, entity_id)


func _refresh_settlement_label() -> void:
	if _settlement_label == null:
		return
	var project := get_tree().get_first_node_in_group("settlement_project")
	if project == null or not project.has_method("status_line"):
		_settlement_label.text = ""
		return
	_settlement_label.text = str(project.status_line(Construction.piece_records()))


func _build_watch_probe() -> void:
	var buildings := get_tree().get_nodes_in_group("building").size()
	var project := get_tree().get_first_node_in_group("settlement_project")
	var done := project != null and bool(project.get("completed"))
	if buildings >= 12 and done:
		_finish_probe("OK buildings=%d settlement=1" % buildings)
		return
	_fail_probe_after(20.0, "build watch buildings=%d settlement=%s" % [buildings, str(done)])


func _setup_hud() -> void:
	if _no_screen():
		return
	_hud = HudScript.new()
	_hud.name = "HUD"
	add_child(_hud)
	_refresh_hud()


## How much of a planet's "heat", "cold" or "toxic" air the suit keeps out, from 0 to 1.
func hazard_guard(kind: String) -> float:
	return _kit.Modules.guard(_kit.modules, _kit.modules_on, kind)


func is_alive() -> bool:
	return _health != null and _health.alive


func equipped_tool_type() -> String:
	var def := _equipped_def()
	return def.tool_type if def else ""


func _equipped_def() -> ItemDef:
	if equipped_uid.is_empty():
		return null
	var item := inventory.get_item(equipped_uid)
	if item == null:
		return null
	return Items.catalog().get_def(item.def_id)


func server_grant_item(def_id: String, qty: int) -> bool:
	if not multiplayer.is_server():
		return false
	var leftover: ItemInstance = inventory.add_or_stack(Items.catalog().make_instance(def_id, qty))
	_push_inventory()
	_mark_persist_dirty()
	return leftover == null


func server_push_stats() -> void:
	_push_stats()


func server_add_xp(amount: int) -> void:
	if not multiplayer.is_server() or amount <= 0:
		return
	xp += _kit.gain_xp(amount)
	_apply_level_ups(true)
	_push_stats()
	_mark_persist_dirty()


func _apply_level_ups(announce: bool) -> bool:
	var raised := false
	while level < GameData.MAX_LEVEL and xp >= GameData.xp_to_reach(level + 1):
		level += 1
		strength += 1
		endurance += 1
		if _health:
			_health.max_health = 100.0 + float(endurance) * 10.0 + (_kit.hp_bonus if _kit else 0.0)
			_health.current = _health.max_health
		raised = true
		if announce:
			AudioHooks.play_ui("level_up")
	return raised


## The ship's medic.
func server_treat() -> void:
	if is_alive() and _health.current < _health.max_health:
		_health.current = _health.max_health
		_push_stats()


func server_in_fight() -> bool:
	return Time.get_ticks_msec() - _hurt_at < REST_AFTER_HURT_MS


## A bunk: full health and flux, and more experience for a while. Not while somebody is shooting at you.
func server_rest() -> String:
	if Time.get_ticks_msec() - _hurt_at < REST_AFTER_HURT_MS:
		return "You are too tense to sleep. Wait until the fight is over."
	_health.current = _health.max_health
	_kit.flux = _kit.max_flux
	_kit.rested_until = Time.get_ticks_msec() + CombatKit.RESTED_MS
	_push_stats()
	return "You feel rested: 25% more experience for 20 minutes."


func server_receive_damage(amount: float, source_id: int) -> void:
	if not multiplayer.is_server() or not is_alive() or DevConsole.is_god(owner_peer_id):
		return
	if riding != null and riding.takes_hit(amount):
		return
	var mitigated := maxf(0.0, amount - float(endurance) * 0.5)
	_hurt_at = Time.get_ticks_msec()
	_health.apply_damage(_kit.absorb(mitigated), source_id)
	_kit.hear("player_hurt", global_position)
	_push_stats()


## Harm from within, such as heat or bad air: neither armour nor a shield keeps it out.
func server_suffer(amount: float) -> void:
	if not multiplayer.is_server() or not is_alive() or amount <= 0.0:
		return
	_hurt_at = Time.get_ticks_msec()
	_health.apply_damage(amount, 0)
	_push_stats()


func _on_player_died() -> void:
	if not multiplayer.is_server():
		return
	_kit.hear("player_die", global_position)
	Vehicles.server_leave(owner_peer_id, true)
	await get_tree().create_timer(2.0).timeout
	global_position = _respawn_at
	_health.setup(_health.max_health, _health.resistance)
	_push_stats()


@rpc("any_peer", "reliable", "call_remote")
func request_attack(aim_point: Vector3 = Vector3.INF) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	if not is_alive() or _attack_cd > 0.0 or harvest_left > 0.0:
		return
	var def := _equipped_def()
	if _kit.handles(def):
		_kit.use(def, aim_point)
		return
	if def == null or def.damage <= 0.0:
		return
	_attack_cd = def.attack_cooldown
	if def.equip_slot != "tool" and def.equip_slot != "firearm":
		_play_action("attack" if def.equip_slot == "melee" else "punch")
		_kit.hear("weapon_melee", global_position)
	if def.equip_slot == "firearm":
		if magazine <= 0:
			# Empty click — cue reload instead of silently failing.
			_kit.hear("dry_fire", _muzzle())
			_push_stats()
			return
		magazine -= 1
		_play_action("shoot")
		_kit.hear(str(SHOT_EVENTS.get(def.id, "shot_pistol")), _muzzle())
		_hitscan(def, aim_point)
		_push_stats()
		return
	if def.equip_slot == "tool":
		_try_tool_harvest(def)
		return
	_melee_hit(def)


@rpc("any_peer", "reliable", "call_remote")
func request_reload() -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	if _kit.handles(_equipped_def()):
		_kit.reload()
		return
	if not _autoload_magazine():
		return
	_kit.hear("reload", global_position)
	_play_action("reload")
	_push_inventory()
	_push_stats()


func _autoload_magazine() -> bool:
	var def := _equipped_def()
	if def == null or def.magazine_size <= 0 or def.ammo_def.is_empty():
		return false
	var need := def.magazine_size - magazine
	if need <= 0:
		return false
	var available := inventory.count_def(def.ammo_def)
	var take := mini(need, available)
	if take <= 0:
		return false
	_consume_ammo(def.ammo_def, take)
	magazine += take
	return true


func _sync_loadout_to_owner() -> void:
	if not multiplayer.is_server():
		return
	_push_stats()
	sync_equipment.rpc(equipped_uid)
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		return
	if owner_peer_id > 1 and multiplayer.get_peers().has(owner_peer_id):
		receive_hotbar.rpc_id(owner_peer_id, hotbar)


func _aim_forward() -> Vector3:
	return CombatRays.forward(_yaw)


func _muzzle() -> Vector3:
	return global_position + Vector3(0.0, CombatRays.MUZZLE_HEIGHT, 0.0)


## World point under the crosshair on this client. The server validates it.
func _client_aim_point() -> Vector3:
	if has_node("CameraRig") and $CameraRig.has_method("aim_point"):
		return $CameraRig.aim_point(_muzzle(), self)
	return Vector3.INF


func _melee_hit(def: ItemDef) -> void:
	var forward := _aim_forward()
	var best: Node3D = null
	var best_dot := 0.15
	for node in get_tree().get_nodes_in_group("enemy"):
		if not (node is Node3D) or not node.has_method("server_receive_damage"):
			continue
		if node.has_method("is_alive") and not node.is_alive():
			continue
		var enemy := node as Node3D
		var to_e: Vector3 = enemy.global_position - global_position
		to_e.y = 0.0
		var dist := to_e.length()
		if dist > def.range_m or dist < 0.05:
			continue
		var facing := forward.dot(to_e.normalized())
		if facing < best_dot:
			continue
		var chest := enemy.global_position + Vector3(0.0, CombatRays.ENEMY_CHEST, 0.0)
		if not CombatRays.clear_line(get_world_3d().direct_space_state, _muzzle(), chest):
			continue
		best_dot = facing
		best = enemy
	if best:
		best.server_receive_damage(def.damage + float(strength), owner_peer_id)
		_kit.hear("weapon_hit", best.global_position)
		return
	for node2 in get_tree().get_nodes_in_group("resource_node"):
		if node2.has_method("can_reach") and node2.can_reach(global_position):
			_begin_harvest(node2)
			return


func _try_tool_harvest(def: ItemDef) -> void:
	var best: Node = null
	var best_dist := def.range_m + 1.2
	for node in get_tree().get_nodes_in_group("resource_node"):
		if not node.has_method("can_reach") or not node.can_reach(global_position):
			continue
		var way: Vector3 = (node as Node3D).global_position - global_position
		var dist := Vector2(way.x, way.z).length()
		if dist < best_dist:
			best_dist = dist
			best = node
	if best == null:
		_play_action("punch")
		_kit.hear("weapon_melee", global_position)
		_melee_hit(def)
		return
	_begin_harvest(best)


func _begin_harvest(node: Node) -> void:
	if harvest_left > 0.0:
		return
	var reason := str(node.harvest_block_reason(owner_peer_id)) if node.has_method("harvest_block_reason") else ""
	if not reason.is_empty():
		_reject_harvest(reason)
		return
	_pending_harvest = node
	harvest_total = HARVEST_SECONDS
	harvest_left = HARVEST_SECONDS
	_wish = Vector2.ZERO
	_play_action(_gather_clip(node))
	_action_left = HARVEST_SECONDS
	if not STRIKE_TIMES.has(_action_clip):
		AudioHooks.play("harvest", global_position)


## Every client plays the strikes itself, so they line up with the swing it is showing.
func _play_tool_strikes() -> void:
	if harvest_left <= 0.0 or not STRIKE_TIMES.has(_action_clip):
		_strikes_played = 0
		return
	var timing: Dictionary = STRIKE_TIMES[_action_clip]
	var elapsed := harvest_total - harvest_left
	var landed := int(floor((elapsed - float(timing.at)) / float(timing.every))) + 1
	if landed > _strikes_played:
		_strikes_played = landed
		if not multiplayer.is_server():
			AudioHooks.play(_action_clip, global_position + CombatRays.forward($Visual.rotation.y) + Vector3.UP)


func _reject_harvest(reason: String) -> void:
	AudioHooks.play_ui("ui_error")
	if owner_peer_id > 1 and multiplayer.get_peers().has(owner_peer_id):
		client_harvest_message.rpc_id(owner_peer_id, reason)
	else:
		_show_prompt(reason)
		_stance_message_left = 1.6


@rpc("authority", "reliable", "call_remote")
func client_harvest_message(message: String) -> void:
	_show_prompt(message)
	_stance_message_left = 1.6


func _finish_pending_action() -> void:
	if _pending_harvest != null and is_instance_valid(_pending_harvest):
		var node := _pending_harvest
		_pending_harvest = null
		if node.has_method("_try_harvest"):
			node._try_harvest(owner_peer_id)
	if _pending_container != null and is_instance_valid(_pending_container):
		var container := _pending_container
		_pending_container = null
		if container.has_method("finish_open_for"):
			container.finish_open_for(owner_peer_id)


func _interrupt_ordinary_action() -> void:
	if harvest_left > 0.0:
		return
	if _action_clip != "interact" and _action_clip != "craft":
		return
	if _wish.length() < 0.2:
		return
	_pending_harvest = null
	_pending_container = null
	_action_clip = ""
	_action_left = 0.0
	sync_action.rpc("")


func _interrupt_inventory_motion() -> void:
	if _wish.length() < 0.2:
		return
	if _action_clip == "interact" or _action_clip == "craft":
		_action_clip = ""
		_action_left = 0.0
	var container_open := _ui != null and bool(_ui.is_blocking()) and (not _open_container_path.is_empty() or not _open_production_path.is_empty() or _bank_open)
	if container_open and _ui.has_method("close_active"):
		_ui.close_active()


func _hitscan(def: ItemDef, aim_point: Vector3) -> void:
	var from := _muzzle()
	var dir := CombatRays.direction(from, _yaw, aim_point)
	var enemy := CombatRays.shot_target(
		get_world_3d().direct_space_state, from, dir, def.range_m, get_tree().get_nodes_in_group("enemy")
	)
	if enemy == null:
		return
	enemy.server_receive_damage(def.damage + float(strength) * 0.5, owner_peer_id)
	_kit.hear("weapon_hit", enemy.global_position)


func _consume_ammo(def_id: String, amount: int) -> void:
	var left := amount
	for uid in inventory.items.keys():
		if left <= 0:
			break
		var item: ItemInstance = inventory.items[uid].item
		if item.def_id != def_id:
			continue
		var take := mini(left, item.quantity)
		item.quantity -= take
		left -= take
		if item.quantity <= 0:
			inventory.remove(uid)


func _equip_from_hotbar(slot: int) -> void:
	if slot < 0 or slot >= hotbar.size():
		return
	var uid := hotbar[slot]
	if uid.is_empty():
		return
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		equipped_uid = uid
		AudioHooks.play_ui("equip")
		_refresh_hud()
		return
	request_equip.rpc_id(1, uid)


@rpc("any_peer", "reliable", "call_remote")
func request_equip(uid: String) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	if inventory.get_item(uid) == null:
		return
	equipped_uid = uid
	magazine = 0
	_autoload_magazine()
	AudioHooks.play_ui("equip")
	_push_inventory()
	_push_stats()
	sync_equipment.rpc(equipped_uid)


@rpc("authority", "reliable", "call_local")
func sync_equipment(uid: String) -> void:
	equipped_uid = uid
	if not multiplayer.is_server() and not is_local_owner():
		# What somebody else carries is not known here. What they hold comes with held_def, and an empty hand between two
		# messages would make it blink.
		return
	var item := inventory.get_item(uid)
	held_def = item.def_id if item else ""
	_sync_inv_icon_state()
	_refresh_hud()
	_refresh_held_visual()


func _push_stats() -> void:
	if not multiplayer.is_server():
		return
	var need := GameData.xp_need_for_level(level)
	var def := _equipped_def()
	held_def = def.id if def else ""
	var payload := {
		"hp": _health.current if _health else 100.0,
		"max_hp": _health.max_health if _health else 100.0,
		"level": level,
		"xp": xp,
		"xp_need": need,
		"equip": def.display_name if def else "",
		"ammo": magazine,
		"mag": def.magazine_size if def else 0,
		"strength": strength,
		"endurance": endurance,
		"equipped_uid": equipped_uid,
		# A loaded character has a class and skills that its own screen does not know yet.
		"class_id": class_id,
		"skill_ranks": skill_ranks,
	}
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		return
	if owner_peer_id > 1:
		receive_stats.rpc_id(owner_peer_id, payload)
		receive_hotbar.rpc_id(owner_peer_id, hotbar)
	sync_equipment.rpc(equipped_uid)


@rpc("authority", "reliable", "call_remote")
func receive_stats(data: Dictionary) -> void:
	class_id = str(data.get("class_id", class_id))
	skill_ranks = (data.get("skill_ranks", skill_ranks) as Dictionary).duplicate(true)
	level = int(data.get("level", level))
	xp = int(data.get("xp", xp))
	strength = int(data.get("strength", strength))
	endurance = int(data.get("endurance", endurance))
	magazine = int(data.get("ammo", magazine))
	equipped_uid = str(data.get("equipped_uid", equipped_uid))
	if _health:
		_health.current = float(data.get("hp", _health.current))
		_health.max_health = float(data.get("max_hp", _health.max_health))
		_health.alive = _health.current > 0.0
	_refresh_hud_from(data)


func _refresh_hud() -> void:
	if _hud == null:
		return
	var def := _equipped_def()
	_hud.apply({
		"hp": _health.current if _health else 100.0,
		"max_hp": _health.max_health if _health else 100.0,
		"level": level,
		"xp": xp,
		"xp_need": GameData.xp_need_for_level(level),
		"equip": def.display_name if def else "",
		"ammo": magazine,
		"mag": def.magazine_size if def else 0,
		"reserve": _reserve_ammo(),
		"equipped_uid": equipped_uid,
		"hotbar": _hotbar_hud(),
	})


func _reserve_ammo() -> int:
	var def := _equipped_def()
	return inventory.count_def(def.ammo_def) if def != null and def.magazine_size > 0 and not def.ammo_def.is_empty() else -1


func _hotbar_hud() -> Array:
	var slots: Array = []
	for uid in hotbar:
		var item: ItemInstance = inventory.get_item(uid) if not uid.is_empty() else null
		if item == null:
			slots.append({})
		else:
			slots.append({"uid": uid, "def_id": item.def_id, "quantity": item.quantity})
	return slots


func _show_prompt(text: String) -> void:
	if _hud != null and _hud.has_method("set_prompt"):
		_hud.set_prompt(text, not text.is_empty())
	elif _prompt != null:
		_prompt.text = text
		_prompt.visible = not text.is_empty()


func _refresh_hud_from(data: Dictionary) -> void:
	if _hud:
		var merged := data.duplicate()
		merged["equipped_uid"] = equipped_uid
		merged["hotbar"] = _hotbar_hud()
		merged["reserve"] = _reserve_ammo()
		_hud.apply(merged)


func _push_inventory() -> void:
	if not multiplayer.is_server():
		return
	var data := inventory.to_dict()
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		return
	if owner_peer_id > 1 and multiplayer.get_peers().has(owner_peer_id):
		receive_inventory.rpc_id(owner_peer_id, data)


func _push_credits() -> void:
	if not multiplayer.is_server():
		return
	credits = Economy.credits_of(owner_peer_id)
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		return
	if owner_peer_id > 1 and multiplayer.get_peers().has(owner_peer_id):
		receive_credits.rpc_id(owner_peer_id, credits)


func _mark_persist_dirty() -> void:
	if not multiplayer.is_server() or character_id.is_empty():
		return
	if Persist == null:
		return
	Persist.mark_character_dirty(character_id)


func _mark_world_dirty() -> void:
	if Persist:
		Persist.mark_world_dirty()


func to_persist_blob() -> Dictionary:
	credits = Economy.credits_of(owner_peer_id)
	var hot: Array = []
	for slot in hotbar:
		hot.append(str(slot))
	return {
		"character_id": character_id,
		"level": level,
		"xp": xp,
		"strength": strength,
		"endurance": endurance,
		"magazine": magazine,
		"equipped_uid": equipped_uid,
		"hotbar": hot,
		"credits": credits,
		"inventory": inventory.to_dict(),
		"bank": bank.to_dict(),
		"class_id": class_id,
		"skill_ranks": skill_ranks.duplicate(true),
		"gear": _kit.to_dict() if _kit else {},
		"health": _health.to_dict() if _health else {},
		"position": {"x": global_position.x, "y": global_position.y, "z": global_position.z},
		"yaw": _yaw,
		"model_id": model_id,
		"skin_id": skin_id,
		"hair_id": hair_id,
		"journal": Journal.save_blob(character_id),
	}


func apply_persist_blob(blob: Dictionary) -> void:
	if blob.is_empty():
		return
	level = int(blob.get("level", level))
	xp = int(blob.get("xp", xp))
	strength = int(blob.get("strength", strength))
	endurance = int(blob.get("endurance", endurance))
	magazine = int(blob.get("magazine", magazine))
	equipped_uid = str(blob.get("equipped_uid", equipped_uid))
	hotbar.clear()
	var hot: Array = blob.get("hotbar", [])
	for i in 5:
		hotbar.append(str(hot[i]) if i < hot.size() else "")
	var inv_data: Dictionary = blob.get("inventory", {})
	if not inv_data.is_empty():
		inventory.from_dict(inv_data)
	inventory.resize_keep_items(8, 10)
	inventory.inventory_id = "player_%s" % character_id
	var bank_data: Dictionary = blob.get("bank", {})
	if not bank_data.is_empty():
		bank.from_dict(bank_data)
	bank.resize_keep_items(BANK_WIDTH, BANK_HEIGHT)
	bank.inventory_id = "bank_%s" % character_id
	class_id = str(blob.get("class_id", class_id))
	Journal.load_blob(character_id, blob.get("journal", {}))
	skill_ranks = (blob.get("skill_ranks", {}) as Dictionary).duplicate(true)
	# Points put into the first skill page, which never did anything, are free again.
	for id: String in skill_ranks.keys():
		if Talents.find(id).is_empty():
			skill_ranks.erase(id)
	var hp: Dictionary = blob.get("health", {})
	if _health and not hp.is_empty():
		_health.from_dict(hp)
		# Whoever left the game in the moment after a fall gets up again, or they would lie there for ever.
		if not _health.alive or _health.current <= 0.0:
			_health.setup(_health.max_health, _health.resistance)
	if _kit:
		_kit.from_dict(blob.get("gear", {}))
	if _apply_level_ups(false):
		_mark_persist_dirty()
	credits = int(blob.get("credits", Economy.STARTING_CREDITS))
	Economy.set_credits(owner_peer_id, credits)
	_yaw = float(blob.get("yaw", _yaw))
	_take_look(blob)
	_dress()
	if $Visual:
		$Visual.rotation.y = _yaw


@rpc("authority", "reliable", "call_remote")
func receive_inventory(data: Dictionary) -> void:
	inventory.from_dict(data)
	if _inv_ui != null and _inv_ui.visible:
		_inv_ui.apply_player_snapshot(data)
		_inv_ui.set_hotbar(hotbar)
		_sync_inv_icon_state()
	if _prod_ui != null and _prod_ui.visible:
		_prod_ui.refresh(inventory)
	# The ammunition left in the bag is on the display.
	if is_local_owner():
		_refresh_hud()


@rpc("authority", "reliable", "call_remote")
func receive_credits(amount: int) -> void:
	credits = amount
	if _inv_ui != null and _inv_ui.visible:
		_inv_ui.set_credits(credits)


@rpc("authority", "reliable", "call_remote")
func receive_hotbar(slots: Array) -> void:
	hotbar.clear()
	for i in 5:
		hotbar.append(str(slots[i]) if i < slots.size() else "")
	if _inv_ui != null:
		_inv_ui.set_hotbar(hotbar)


@rpc("authority", "reliable", "call_remote")
func client_open_production(station_path: NodePath) -> void:
	_open_production_path = station_path
	var station := get_node_or_null(station_path)
	if station == null or _prod_ui == null:
		return
	if station.has_signal("state_changed") and not station.state_changed.is_connected(_on_production_changed):
		station.state_changed.connect(_on_production_changed)
	if _ui:
		_ui.open_production(station_path, false)
	else:
		_prod_ui.open_station(station_path, inventory)


@rpc("authority", "reliable", "call_remote")
func client_open_project(project_path: NodePath) -> void:
	_open_production_path = project_path
	var project := get_node_or_null(project_path)
	if project == null or _prod_ui == null:
		return
	if project.has_signal("state_changed") and not project.state_changed.is_connected(_on_production_changed):
		project.state_changed.connect(_on_production_changed)
	if _ui:
		_ui.open_production(project_path, true)
	else:
		_prod_ui.open_project(project_path, inventory)


func _on_production_changed() -> void:
	if _prod_ui != null and _prod_ui.visible:
		_prod_ui.refresh(inventory)


@rpc("authority", "reliable", "call_remote")
func client_open_container(container_path: NodePath) -> void:
	_open_container_path = container_path
	var container := get_node_or_null(container_path)
	if container == null or _inv_ui == null:
		return
	if not container.inventory_changed.is_connected(_on_container_inventory_changed):
		container.inventory_changed.connect(_on_container_inventory_changed)
	if _ui:
		_ui.open_storage(container_path)
	else:
		_inv_ui.open_with_container(inventory, container.inventory)


func _on_container_inventory_changed() -> void:
	if _inv_ui == null or not _inv_ui.visible or _open_container_path.is_empty():
		return
	var container := get_node_or_null(_open_container_path)
	if container:
		_inv_ui.apply_container_snapshot(container.snapshot())
		_inv_ui.apply_player_snapshot(inventory.to_dict())


func server_try_pickup_item(item_data: Dictionary) -> bool:
	if not multiplayer.is_server():
		return false
	var item := ItemInstance.from_dict(item_data)
	var leftover := inventory.add_or_stack(item)
	if leftover != null:
		return false
	_push_inventory()
	_mark_persist_dirty()
	_mark_world_dirty()
	return true


func server_transfer_to_container(container: Node, item_uid: String, x: int, y: int, quantity: int = -1) -> bool:
	if not multiplayer.is_server() or container == null:
		return false
	if _transfer_with_fallback(inventory, container.inventory, item_uid, x, y, quantity):
		_push_inventory()
		_mark_persist_dirty()
		_mark_world_dirty()
		return true
	return false


func server_transfer_from_container(container: Node, item_uid: String, x: int, y: int, quantity: int = -1) -> bool:
	if not multiplayer.is_server() or container == null:
		return false
	if _transfer_with_fallback(container.inventory, inventory, item_uid, x, y, quantity):
		_push_inventory()
		_mark_persist_dirty()
		_mark_world_dirty()
		return true
	return false


func _transfer_with_fallback(source: InventoryGrid, dest: InventoryGrid, item_uid: String, x: int, y: int, quantity: int = -1) -> bool:
	if x >= 0 and y >= 0:
		var placed: Dictionary = source.transfer_at(dest, item_uid, x, y, quantity)
		if bool(placed.get("ok", false)):
			return true
		if str(placed.get("reason", "")) == "missing" or str(placed.get("reason", "")) == "bad_quantity":
			return false
	var moved: Dictionary = source.transfer_auto(dest, item_uid, quantity)
	if not bool(moved.get("ok", false)):
		_feedback(str(moved.get("reason", "full")))
		return false
	return true


func _feedback(reason: String) -> void:
	if is_local_owner():
		client_inventory_feedback(reason)
		return
	if owner_peer_id > 1 and multiplayer.get_peers().has(owner_peer_id):
		client_inventory_feedback.rpc_id(owner_peer_id, reason)


func _accept_tx(request_id: String) -> bool:
	var clean := request_id.strip_edges()
	if clean.is_empty():
		return true
	if clean.length() > 64:
		return false
	if _seen_tx.has(clean):
		return false
	_seen_tx[clean] = true
	if _seen_tx.size() > 256:
		_seen_tx.clear()
		_seen_tx[clean] = true
	return true


@rpc("authority", "reliable", "call_remote")
func client_inventory_feedback(reason: String) -> void:
	var message := "Cannot move item: %s" % reason
	if _hud != null and _hud.has_method("toast"):
		_hud.toast(message)
	if _inv_ui != null and _inv_ui.visible and _inv_ui.has_method("show_feedback"):
		_inv_ui.show_feedback(message)
	if _prod_ui != null and _prod_ui.visible and _prod_ui.has_method("show_feedback"):
		_prod_ui.show_feedback(message)


@rpc("any_peer", "reliable", "call_remote")
func request_move_item(uid: String, x: int, y: int, quantity: int = -1, request_id: String = "") -> void:
	if not multiplayer.is_server():
		return
	if multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	if not _accept_tx(request_id):
		return
	var result: Dictionary = inventory.move_or_merge(uid, x, y, quantity)
	if bool(result.get("ok", false)):
		_push_inventory()
		_mark_persist_dirty()
	else:
		_feedback(str(result.get("reason", "blocked")))


@rpc("any_peer", "reliable", "call_remote")
func request_rotate_item(uid: String) -> void:
	if not multiplayer.is_server():
		return
	if multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	var item := inventory.get_item(uid)
	if item == null:
		return
	if inventory.try_rotate(uid):
		_push_inventory()
	else:
		_feedback("That item cannot rotate here.")


@rpc("any_peer", "reliable", "call_remote")
func request_drop_item(uid: String, quantity: int = -1) -> void:
	if not multiplayer.is_server():
		return
	if multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	var held := inventory.get_item(uid)
	if held == null:
		return
	var item: ItemInstance = null
	if quantity > 0 and quantity < held.quantity:
		held.quantity -= quantity
		item = ItemInstance.make(Items.catalog().next_uid("drop"), held.def_id, quantity, held.rotated)
	else:
		item = inventory.remove(uid)
	if item == null:
		return
	_push_inventory()
	var world_items := get_tree().get_first_node_in_group("world_item_spawner")
	if world_items != null and world_items.has_method("spawn_instance"):
		var drop_at := global_position + Vector3(0.0, 0.1, 0.0) - global_transform.basis.z * 1.2
		drop_at.y = ConstructionRules.surface_height(Construction.piece_records() if Construction else [], drop_at) + 0.04
		world_items.spawn_instance(item, drop_at)


func _on_place_requested(inventory_id: String, uid: String, x: int, y: int, from_player: bool) -> void:
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		if inventory_id == inventory.inventory_id:
			inventory.move_or_merge(uid, x, y)
		elif _bank_open:
			if from_player:
				inventory.transfer_at(bank, uid, x, y)
			else:
				bank.move_or_merge(uid, x, y)
		elif not _open_container_path.is_empty():
			var container := get_node_or_null(_open_container_path)
			if container:
				if from_player:
					var moved: Dictionary = inventory.transfer_at(container.inventory, uid, x, y)
					if int(moved.get("moved", 0)) > 0 and Construction:
						Construction.note_storage_deposit(container, self)
				else:
					container.inventory.move_or_merge(uid, x, y)
		if _inv_ui:
			_inv_ui.apply_player_snapshot(inventory.to_dict())
			if _bank_open:
				_inv_ui.apply_container_snapshot(bank.to_dict())
		return
	if inventory_id == inventory.inventory_id:
		request_move_item.rpc_id(1, uid, x, y)
		return
	if _bank_open:
		request_bank_place.rpc_id(1, uid, x, y, from_player)
		return
	var container := get_node_or_null(_open_container_path)
	if container:
		container.request_place.rpc_id(1, uid, x, y, from_player)


func _on_take_requested(inventory_id: String, uid: String, x: int, y: int) -> void:
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		if _bank_open:
			_transfer_with_fallback(bank, inventory, uid, x, y)
			if _inv_ui:
				_inv_ui.apply_player_snapshot(inventory.to_dict())
				_inv_ui.apply_container_snapshot(bank.to_dict())
			return
		var container := get_node_or_null(_open_container_path)
		if container:
			_transfer_with_fallback(container.inventory, inventory, uid, x, y)
			if _inv_ui:
				_inv_ui.apply_player_snapshot(inventory.to_dict())
				_inv_ui.apply_container_snapshot(container.inventory.to_dict())
		return
	if _bank_open:
		request_bank_take.rpc_id(1, uid, x, y)
		return
	var container := get_node_or_null(_open_container_path)
	if container:
		container.request_take.rpc_id(1, uid, x, y)


func _on_rotate_requested(inventory_id: String, uid: String) -> void:
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		if inventory_id == inventory.inventory_id:
			var bag_item: ItemInstance = inventory.get_item(uid)
			if bag_item and not inventory.try_rotate(uid):
				client_inventory_feedback("That item cannot rotate here.")
		elif _bank_open:
			var bank_item: ItemInstance = bank.get_item(uid)
			if bank_item and not bank.try_rotate(uid):
				client_inventory_feedback("That item cannot rotate here.")
		elif not _open_container_path.is_empty():
			var container := get_node_or_null(_open_container_path)
			if container:
				var crate_item: ItemInstance = container.inventory.get_item(uid)
				if crate_item and not container.inventory.try_rotate(uid):
					client_inventory_feedback("That item cannot rotate here.")
		if _inv_ui:
			_inv_ui.apply_player_snapshot(inventory.to_dict())
		return
	if inventory_id == inventory.inventory_id:
		request_rotate_item.rpc_id(1, uid)
		return
	if _bank_open:
		request_bank_rotate.rpc_id(1, uid)
		return
	var container := get_node_or_null(_open_container_path)
	if container:
		container.request_rotate.rpc_id(1, uid)


func _on_drop_requested(uid: String, quantity: int = -1) -> void:
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		var held := inventory.get_item(uid)
		if held != null and quantity > 0 and quantity < held.quantity:
			held.quantity -= quantity
		else:
			inventory.remove(uid)
		if _inv_ui:
			_inv_ui.apply_player_snapshot(inventory.to_dict())
		return
	request_drop_item.rpc_id(1, uid, quantity)


func _on_split_requested(uid: String) -> void:
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		_local_split(uid)
		return
	request_split_item.rpc_id(1, uid)


func _on_split_place_requested(inventory_id: String, uid: String, x: int, y: int, quantity: int, from_player: bool) -> void:
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		_local_split_place(inventory_id, uid, x, y, quantity, from_player)
		return
	request_split_place.rpc_id(1, inventory_id, uid, x, y, quantity, from_player, _next_tx())


func _on_split_amount_requested(inventory_id: String, uid: String, quantity: int) -> void:
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		_local_split_amount(inventory_id, uid, quantity)
		return
	request_split_amount.rpc_id(1, inventory_id, uid, quantity, _next_tx())


func _next_tx() -> String:
	return "%d-%d" % [Time.get_ticks_msec(), randi()]


func _on_sort_requested() -> void:
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		inventory.sort_compact()
		_sort_open_storage()
		if _inv_ui:
			_inv_ui.apply_player_snapshot(inventory.to_dict())
		if _prod_ui and _prod_ui.visible:
			_prod_ui.refresh(inventory)
		return
	request_sort_inventory.rpc_id(1)


func _on_transfer_requested(uid: String) -> void:
	if _trading:
		_toggle_trade_offer(uid)
		return
	if not _container_session_open():
		client_inventory_feedback("Open a container to transfer.")
		return
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		_local_quick_transfer(uid)
		return
	request_quick_transfer.rpc_id(1, uid)


func _container_session_open() -> bool:
	if _bank_open:
		return _ui == null or int(_ui.get("state")) == 3
	if _open_container_path.is_empty():
		return false
	if _ui != null and int(_ui.get("state")) != 3:
		return false
	return get_node_or_null(_open_container_path) != null


func _on_inventory_closed() -> void:
	# Panel close also happens while storage or the bank is being opened. Keep the server session until the UI actually leaves.
	_open_container_path = NodePath()


func release_container_session(container_path: NodePath = NodePath()) -> void:
	var path := container_path if not container_path.is_empty() else _open_container_path
	_open_container_path = NodePath()
	if path.is_empty():
		return
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer or multiplayer.is_server():
		_server_close_container(path)
		return
	request_close_container.rpc_id(1, path)


@rpc("any_peer", "reliable", "call_remote")
func request_close_container(container_path: NodePath) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	_server_close_container(container_path)


func _server_close_container(container_path: NodePath) -> void:
	if str(_open_container_path) == str(container_path) or _open_container_path.is_empty():
		_open_container_path = NodePath()
	var container := get_node_or_null(container_path)
	if container != null and container.has_method("close_for"):
		container.close_for(owner_peer_id)


func _on_hotbar_bind_requested(slot: int, uid: String) -> void:
	var bind_uid: String = uid
	if bind_uid.is_empty() and _inv_ui != null and _inv_ui.get("_held_uid") != null:
		bind_uid = str(_inv_ui.get("_held_uid"))
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		_set_hotbar_slot(slot, bind_uid)
		return
	request_hotbar_bind.rpc_id(1, slot, bind_uid)


@rpc("any_peer", "reliable", "call_remote")
func request_split_item(uid: String) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	var item := inventory.get_item(uid)
	if item == null or item.quantity < 2:
		return
	var amount := maxi(1, int(item.quantity / 2.0))
	var probe: ItemInstance = Items.catalog().make_instance(item.def_id, amount, item.rotated)
	var spot := inventory.find_fit(probe)
	if spot.x < 0:
		return
	if inventory.split_stack(uid, amount, spot.x, spot.y, probe.uid) != null:
		_push_inventory()


@rpc("any_peer", "reliable", "call_remote")
func request_split_place(inventory_id: String, uid: String, x: int, y: int, quantity: int, from_player: bool, request_id: String = "") -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	if not _accept_tx(request_id):
		return
	if not _apply_split_place(inventory_id, uid, x, y, quantity, from_player):
		_feedback("blocked")


@rpc("any_peer", "reliable", "call_remote")
func request_split_amount(inventory_id: String, uid: String, quantity: int, request_id: String = "") -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	if not _accept_tx(request_id):
		return
	if not _apply_split_amount(inventory_id, uid, quantity):
		_feedback("split failed")


func _local_split_place(inventory_id: String, uid: String, x: int, y: int, quantity: int, from_player: bool) -> void:
	_apply_split_place(inventory_id, uid, x, y, quantity, from_player)
	if _inv_ui:
		_inv_ui.apply_player_snapshot(inventory.to_dict())
		var container := get_node_or_null(_open_container_path)
		if container:
			_inv_ui.apply_container_snapshot(container.inventory.to_dict())


func _local_split_amount(inventory_id: String, uid: String, quantity: int) -> void:
	_apply_split_amount(inventory_id, uid, quantity)
	if _inv_ui:
		_inv_ui.apply_player_snapshot(inventory.to_dict())


func _bag_for(inventory_id: String) -> InventoryGrid:
	if inventory_id == inventory.inventory_id:
		return inventory
	if _bank_open and inventory_id == bank.inventory_id:
		return bank
	var container := get_node_or_null(_open_container_path)
	if container and str(container.inventory.inventory_id) == inventory_id:
		return container.inventory
	return null


func _apply_split_place(inventory_id: String, uid: String, x: int, y: int, quantity: int, from_player: bool) -> bool:
	if quantity < 1:
		return false
	var dest := _bag_for(inventory_id)
	if dest == null:
		return false
	var source := inventory if from_player else _bag_for(container_inventory_id())
	if source == null or source.get_item(uid) == null:
		return false
	var moved := 0
	if source == dest:
		var result: Dictionary = dest.move_or_merge(uid, x, y, quantity)
		moved = int(result.get("moved", 0))
		if not bool(result.get("ok", false)):
			return false
	else:
		var result_x: Dictionary = source.transfer_at(dest, uid, x, y, quantity)
		moved = int(result_x.get("moved", 0))
		if moved <= 0:
			return false
	_push_inventory()
	_mark_persist_dirty()
	if _bank_open:
		_push_bank()
	var container := get_node_or_null(_open_container_path)
	if container and container.has_method("_broadcast_inventory"):
		container._broadcast_inventory()
		_mark_world_dirty()
		if from_player and Construction:
			Construction.note_storage_deposit(container, self)
	return moved > 0


func container_inventory_id() -> String:
	if _bank_open:
		return bank.inventory_id
	var container := get_node_or_null(_open_container_path)
	if container == null:
		return ""
	return str(container.inventory.inventory_id)


func _apply_split_amount(inventory_id: String, uid: String, quantity: int) -> bool:
	var bag := _bag_for(inventory_id)
	if bag == null:
		return false
	var item := bag.get_item(uid)
	if item == null or quantity < 1 or quantity >= item.quantity:
		return false
	var probe: ItemInstance = Items.catalog().make_instance(item.def_id, quantity, item.rotated)
	var spot := bag.find_fit(probe)
	if spot.x < 0:
		return false
	if bag.split_stack(uid, quantity, spot.x, spot.y, probe.uid) == null:
		return false
	_push_inventory()
	_mark_persist_dirty()
	var container := get_node_or_null(_open_container_path)
	if container and bag == container.inventory and container.has_method("_broadcast_inventory"):
		container._broadcast_inventory()
	return true


@rpc("any_peer", "reliable", "call_remote")
func request_sort_inventory() -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	inventory.sort_compact()
	_sort_open_storage()
	_push_inventory()
	if _prod_ui and _prod_ui.visible:
		_prod_ui.refresh(inventory)


@rpc("any_peer", "reliable", "call_remote")
func request_quick_transfer(uid: String) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	if _bank_open:
		_bank_quick_transfer(uid)
		return
	if _open_container_path.is_empty():
		_feedback("Open a container to transfer.")
		return
	var container := get_node_or_null(_open_container_path)
	if container == null:
		_feedback("Open a container to transfer.")
		return
	if inventory.get_item(uid) != null:
		if _transfer_with_fallback(inventory, container.inventory, uid, -1, -1):
			_push_inventory()
			_mark_persist_dirty()
			_mark_world_dirty()
			if container.has_method("_broadcast_inventory"):
				container._broadcast_inventory()
			if Construction:
				Construction.note_storage_deposit(container, self)
	elif container.inventory.get_item(uid) != null:
		if _transfer_with_fallback(container.inventory, inventory, uid, -1, -1):
			_push_inventory()
			_mark_persist_dirty()
			_mark_world_dirty()
			if container.has_method("_broadcast_inventory"):
				container._broadcast_inventory()


@rpc("any_peer", "reliable", "call_remote")
func request_hotbar_bind(slot: int, uid: String) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	_set_hotbar_slot(slot, uid)
	receive_hotbar.rpc_id(owner_peer_id, hotbar)


func _set_hotbar_slot(slot: int, uid: String) -> void:
	if slot < 0 or slot >= hotbar.size():
		return
	if uid.is_empty() or inventory.get_item(uid) != null:
		hotbar[slot] = uid
	if _inv_ui != null and _inv_ui.visible:
		_inv_ui.set_hotbar(hotbar)


func _local_split(uid: String) -> void:
	var item := inventory.get_item(uid)
	if item == null or item.quantity < 2:
		return
	var amount := maxi(1, int(item.quantity / 2.0))
	var probe: ItemInstance = Items.catalog().make_instance(item.def_id, amount, item.rotated)
	var spot := inventory.find_fit(probe)
	if spot.x < 0:
		return
	inventory.split_stack(uid, amount, spot.x, spot.y, probe.uid)
	if _inv_ui:
		_inv_ui.apply_player_snapshot(inventory.to_dict())


func _local_quick_transfer(uid: String) -> void:
	if not _container_session_open():
		client_inventory_feedback("Open a container to transfer.")
		return
	if _bank_open:
		if inventory.get_item(uid) != null:
			_transfer_with_fallback(inventory, bank, uid, -1, -1)
		elif bank.get_item(uid) != null:
			_transfer_with_fallback(bank, inventory, uid, -1, -1)
		if _inv_ui:
			_inv_ui.apply_player_snapshot(inventory.to_dict())
			_inv_ui.apply_container_snapshot(bank.to_dict())
		return
	var container := get_node_or_null(_open_container_path)
	if container == null:
		client_inventory_feedback("Open a container to transfer.")
		return
	if inventory.get_item(uid) != null:
		if _transfer_with_fallback(inventory, container.inventory, uid, -1, -1) and Construction:
			Construction.note_storage_deposit(container, self)
	elif container.inventory.get_item(uid) != null:
		_transfer_with_fallback(container.inventory, inventory, uid, -1, -1)
	if _inv_ui:
		_inv_ui.apply_player_snapshot(inventory.to_dict())
		_inv_ui.apply_container_snapshot(container.inventory.to_dict())


func _try_start_trade() -> void:
	var other := _nearest_other_player()
	if other == null:
		return
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		return
	request_trade.rpc_id(1, other.owner_peer_id)


func _nearest_other_player() -> Node:
	var best: Node = null
	var best_dist := 4.0
	for node in get_tree().get_nodes_in_group("player"):
		if node == self or not (node is Node3D):
			continue
		var dist := global_position.distance_to((node as Node3D).global_position)
		if dist <= 4.0 and (best == null or dist < best_dist):
			best_dist = dist
			best = node
	return best


@rpc("any_peer", "reliable", "call_remote")
func request_trade(target_peer: int) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender != owner_peer_id:
		return
	var target := _player_by_peer(target_peer)
	if target == null:
		return
	if global_position.distance_to((target as Node3D).global_position) > 4.5:
		return
	if not Economy.invite_trade(sender, target_peer):
		return
	target.receive_trade_invite.rpc_id(target_peer, sender, _trade_display_name(self))
	receive_trade_waiting.rpc_id(sender, target_peer, _trade_display_name(target))


@rpc("any_peer", "reliable", "call_remote")
func request_trade_offer(uids: Array) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	var trade: TradeSession = Economy.trade_for(owner_peer_id)
	if trade == null:
		return
	trade.set_offer(owner_peer_id, uids)
	_broadcast_trade(trade)


@rpc("any_peer", "reliable", "call_remote")
func request_trade_credits(amount: int) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	var trade: TradeSession = Economy.trade_for(owner_peer_id)
	if trade == null:
		return
	trade.set_credits(owner_peer_id, amount)
	_broadcast_trade(trade)


@rpc("any_peer", "reliable", "call_remote")
func request_trade_ready() -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	var trade: TradeSession = Economy.trade_for(owner_peer_id)
	if trade == null:
		return
	trade.set_ready(owner_peer_id, not _peer_ready(trade, owner_peer_id))
	if trade.both_ready():
		var other_id := trade.other(owner_peer_id)
		var other := _player_by_peer(other_id)
		if other == null:
			Economy.cancel_trade_for(owner_peer_id)
			return
		var player_a := _player_by_peer(trade.peer_a)
		var player_b := _player_by_peer(trade.peer_b)
		var result := Economy.settle_trade(trade, player_a.inventory, player_b.inventory)
		player_a._push_inventory()
		player_b._push_inventory()
		player_a._push_credits()
		player_b._push_credits()
		if result == "ok" and Persist:
			Persist.commit_related([player_a.character_id, player_b.character_id], false)
		_send_trade_closed(trade, result)
		return
	_broadcast_trade(trade)


@rpc("any_peer", "reliable", "call_remote")
func request_trade_cancel() -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	var trade: TradeSession = Economy.cancel_trade_for(owner_peer_id)
	if trade != null:
		_send_trade_closed(trade, "cancel")
		return
	var from_peer := Economy.pending_invite_from(owner_peer_id)
	var target_peer := Economy.pending_invite_target(owner_peer_id)
	Economy.clear_invite_for(owner_peer_id)
	if from_peer > 1:
		var requester := _player_by_peer(from_peer)
		if requester:
			requester.receive_trade_closed.rpc_id(from_peer, "declined")
	if target_peer > 1:
		var target := _player_by_peer(target_peer)
		if target:
			target.receive_trade_closed.rpc_id(target_peer, "cancel")
	receive_trade_closed.rpc_id(owner_peer_id, "cancel")


func _peer_ready(trade: TradeSession, peer_id: int) -> bool:
	if peer_id == trade.peer_a:
		return trade.ready_a
	if peer_id == trade.peer_b:
		return trade.ready_b
	return false


func _send_trade_closed(trade: TradeSession, result: String) -> void:
	var player_a := _player_by_peer(trade.peer_a)
	var player_b := _player_by_peer(trade.peer_b)
	if player_a:
		player_a.receive_trade_closed.rpc_id(trade.peer_a, result)
	if player_b:
		player_b.receive_trade_closed.rpc_id(trade.peer_b, result)


func _broadcast_trade(trade: TradeSession) -> void:
	var data := trade.to_dict()
	var player_a := _player_by_peer(trade.peer_a)
	var player_b := _player_by_peer(trade.peer_b)
	data["name_a"] = _trade_display_name(player_a)
	data["name_b"] = _trade_display_name(player_b)
	data["items_a"] = _offer_items(player_a, trade.offer_a)
	data["items_b"] = _offer_items(player_b, trade.offer_b)
	if player_a:
		player_a.receive_trade_state.rpc_id(trade.peer_a, data)
	if player_b:
		player_b.receive_trade_state.rpc_id(trade.peer_b, data)


func _offer_items(owner: Node, uids: Array) -> Array:
	var out: Array = []
	if owner == null:
		return out
	for uid in uids:
		var item: ItemInstance = owner.inventory.get_item(str(uid))
		if item == null:
			continue
		var def: ItemDef = Items.catalog().get_def(item.def_id)
		out.append({
			"uid": item.uid,
			"name": def.display_name if def else item.def_id,
			"qty": item.quantity,
		})
	return out


@rpc("any_peer", "reliable", "call_remote")
func request_trade_respond(accept: bool) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	var from_peer := Economy.pending_invite_from(owner_peer_id)
	if from_peer <= 1:
		return
	var requester := _player_by_peer(from_peer)
	Economy.clear_invite_for(owner_peer_id)
	if not accept or requester == null:
		if requester:
			requester.receive_trade_closed.rpc_id(from_peer, "declined")
		receive_trade_closed.rpc_id(owner_peer_id, "declined")
		return
	var trade: TradeSession = Economy.begin_trade(from_peer, owner_peer_id)
	if trade == null:
		receive_trade_closed.rpc_id(owner_peer_id, "declined")
		requester.receive_trade_closed.rpc_id(from_peer, "declined")
		return
	_broadcast_trade(trade)


@rpc("authority", "reliable", "call_remote")
func receive_trade_invite(from_peer: int, from_name: String) -> void:
	if not is_local_owner():
		return
	if _trade_ui and _trade_ui.has_method("open_invite"):
		_trade_ui.open_invite(from_peer, from_name)
	if _ui and _ui.has_method("open_trade_invite"):
		_ui.open_trade_invite()


@rpc("authority", "reliable", "call_remote")
func receive_trade_waiting(target_peer: int, target_name: String) -> void:
	if not is_local_owner():
		return
	if _trade_ui and _trade_ui.has_method("open_waiting"):
		_trade_ui.open_waiting(target_peer, target_name)
	if _ui and _ui.has_method("open_trade_invite"):
		_ui.open_trade_invite()


@rpc("authority", "reliable", "call_remote")
func receive_trade_state(data: Dictionary) -> void:
	if not is_local_owner():
		return
	_trading = true
	trade_offer.clear()
	var peer_a := int(data.get("peer_a", 0))
	var mine: Array = data.get("offer_a", []) if owner_peer_id == peer_a else data.get("offer_b", [])
	for uid in mine:
		trade_offer.append(str(uid))
	if _trade_ui:
		_trade_ui.open_trade(data, owner_peer_id)
	if _ui:
		_ui.open_trade()
	_sync_inv_icon_state()


@rpc("authority", "reliable", "call_remote")
func receive_trade_closed(result: String) -> void:
	if not is_local_owner():
		return
	_trading = false
	trade_offer.clear()
	var closed_text := "Trade cancelled."
	if result == "ok":
		closed_text = "Trade completed."
	elif result == "declined":
		closed_text = "Trade declined."
	if _hud != null and _hud.has_method("toast"):
		_hud.toast(closed_text)
	if _trade_ui:
		if _trade_ui.has_method("show_closed"):
			_trade_ui.show_closed(result)
			get_tree().create_timer(1.8).timeout.connect(_hide_closed_trade)
		else:
			_trade_ui.close_trade()
	if _ui and _ui.state == _ui.State.TRADE:
		_ui.state = _ui.State.GAMEPLAY
		if _inv_ui:
			_inv_ui.close()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_sync_inv_icon_state()


func _hide_closed_trade() -> void:
	if _trade_ui != null and str(_trade_ui.get("_mode")) == "closed":
		_trade_ui.close_trade()


func _trade_display_name(node: Node) -> String:
	if node == null:
		return "Player"
	var shown := str(node.get("display_name")).strip_edges()
	if shown.is_empty() or shown.begins_with("peer_"):
		return "Player"
	return shown


func _sync_inv_icon_state() -> void:
	if _inv_ui == null:
		return
	_inv_ui.set_equipped(equipped_uid)
	_inv_ui.set_trade_offer(trade_offer)


func _toggle_trade_offer(uid: String) -> void:
	if inventory.get_item(uid) == null:
		return
	if trade_offer.has(uid):
		trade_offer.erase(uid)
	else:
		trade_offer.append(uid)
	_sync_inv_icon_state()
	request_trade_offer.rpc_id(1, trade_offer)


func _on_trade_offer_changed(uids: Array) -> void:
	request_trade_offer.rpc_id(1, uids)


func _on_trade_credits_changed(amount: int) -> void:
	request_trade_credits.rpc_id(1, amount)


func _on_trade_ready_pressed() -> void:
	request_trade_ready.rpc_id(1)


func _on_trade_accept_pressed() -> void:
	request_trade_respond.rpc_id(1, true)


func _on_trade_decline_pressed() -> void:
	request_trade_respond.rpc_id(1, false)


func _on_trade_cancel_pressed() -> void:
	request_trade_cancel.rpc_id(1)


func _player_by_peer(peer_id: int) -> Node:
	for node in get_tree().get_nodes_in_group("player"):
		if int(node.get("owner_peer_id")) == peer_id:
			return node
	return null


func _build_body() -> void:
	if (skin_id == "adventurer" or skin_id.is_empty()) and owner_peer_id > 0:
		skin_id = CharacterCatalog.default_skin_for_peer(owner_peer_id)
	model_id = CharacterCatalog.sanitize_model(model_id)
	skin_id = CharacterCatalog.sanitize_skin(skin_id)
	hair_id = CharacterCatalog.sanitize_hair(model_id, hair_id)
	_rebuild_visual()
	_nameplate = Label3D.new()
	_nameplate.name = "Nameplate"
	_refresh_nameplate()
	_nameplate.position = Vector3(0, 2.15, 0)
	_nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_nameplate.no_depth_test = true
	_nameplate.font_size = 28
	_nameplate.outline_size = 8
	_nameplate.pixel_size = 0.006
	_nameplate.fixed_size = false
	_nameplate.modulate = Color(0.92, 0.93, 0.90, 1)
	_nameplate.outline_modulate = Color(0.04, 0.05, 0.06, 0.92)
	add_child(_nameplate)


func _take_look(blob: Dictionary) -> void:
	model_id = CharacterCatalog.sanitize_model(str(blob.get("model_id", model_id)))
	skin_id = CharacterCatalog.sanitize_skin(str(blob.get("skin_id", skin_id)))
	hair_id = CharacterCatalog.sanitize_hair(model_id, str(blob.get("hair_id", hair_id)))


## Builds the body only if it does not look like this already.
func _dress() -> void:
	if _anim != null and _shown_model == model_id and (CharacterVisual.unseen or (_shown_skin == skin_id and _shown_hair == hair_id)):
		_shown_skin = skin_id
		_shown_hair = hair_id
		return
	_rebuild_visual()


func _rebuild_visual() -> void:
	_shown_model = model_id
	_shown_skin = skin_id
	_shown_hair = hair_id
	_shown_held = ""
	_anim = CharacterVisual.rebuild(self, model_id, skin_id, hair_id)
	if _anim:
		CharacterVisual.play_locomotion(_anim, _motion.posture() if _motion != null else locomotion, _action_clip, false)
	CharacterVisual.align_soles(self)
	_shown_gear = gear_look
	GearVisual.apply(self, gear_look)
	_refresh_held_visual()


func _refresh_nameplate() -> void:
	if _nameplate == null:
		return
	_shown_name = display_name
	_nameplate.text = display_name if not display_name.is_empty() else "Player"


func _set_nameplates_visible(show_plates: bool) -> void:
	var talking := _dialogue != null and bool(_dialogue.visible)
	for node in get_tree().get_nodes_in_group("player"):
		var plate := node.get_node_or_null("Nameplate")
		if plate:
			# Your own name over your own head only stands in the way.
			plate.visible = show_plates and node != self and not talking
			var shown := str(node.get("display_name"))
			plate.text = shown if not shown.is_empty() else "Player"


func _start_ui_capture() -> void:
	var capture_script := "res://scenes/ui/ui_capture.gd"
	if Session.ui_capture_dir.contains("0_1_0b") or Session.ui_capture_dir.contains("0_1_0c"):
		capture_script = "res://scenes/ui/ui_capture_b.gd"
	if Session.ui_capture_dir.contains("arms_"):
		capture_script = "res://tools/arms/live_check.gd"
	var capture: Node = load(capture_script).new()
	capture.name = "UiCapture"
	add_child(capture)
	capture.run(self)


func _build_animations() -> void:
	if _anim == null:
		_rebuild_visual()


func _ensure_capsule() -> void:
	var shape_node := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node == null:
		return
	if shape_node.shape:
		shape_node.shape = shape_node.shape.duplicate()


func _apply_stance_shape() -> void:
	var shape_node := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node == null or not (shape_node.shape is CapsuleShape3D):
		return
	var cap := shape_node.shape as CapsuleShape3D
	match _stance:
		Movement.STANCE_PRONE:
			cap.height = 0.7
			shape_node.position.y = 0.35
			$CameraRig.position.y = 0.45
		Movement.STANCE_CROUCH:
			cap.height = 1.15
			shape_node.position.y = 0.58
			$CameraRig.position.y = 0.85
		_:
			cap.height = 1.8
			shape_node.position.y = 0.9
			$CameraRig.position.y = 1.2
	if _nameplate:
		_nameplate.position.y = 1.15 if _stance == Movement.STANCE_PRONE else (1.55 if _stance == Movement.STANCE_CROUCH else 2.15)


## Far from the middle of the world the usual margin is less than the numbers can tell apart, and stairs would hold people.
func _mind_the_distance() -> void:
	safe_margin = 0.005 if maxf(absf(global_position.x), absf(global_position.z)) > 8000.0 else 0.001


func _detect_climb() -> bool:
	if not Movement.CLIMB_ENABLED:
		return false
	if _stance != Movement.STANCE_STAND:
		return false
	if not _jump_held and _wish.y >= -0.15:
		return false
	var space := get_world_3d().direct_space_state
	if space == null:
		return false
	var forward := Basis(Vector3.UP, _yaw) * Vector3(0, 0, -1)
	var from := global_position + Vector3(0, 0.9, 0)
	var query := PhysicsRayQueryParameters3D.create(from, from + forward * 0.7)
	query.collision_mask = 1
	query.exclude = [get_rid()]
	return not space.intersect_ray(query).is_empty()


## A step in the way is climbed without losing the speed that the walk had before it.
func _try_step_up(before: Vector3 = Vector3.ZERO) -> void:
	if _motion.act in Motion.CLIMBS:
		return
	if not is_on_floor() or not is_on_wall():
		return
	if _stance == Movement.STANCE_PRONE:
		return
	if _wish.length() < 0.05:
		return
	var forward := Basis(Vector3.UP, _yaw) * Vector3(_wish.x, 0.0, _wish.y)
	if forward.length() < 0.05:
		return
	forward = forward.normalized()
	var step := 0.38
	var start := global_transform
	if test_move(start, Vector3.UP * step):
		return
	var raised := start.translated(Vector3.UP * step)
	if test_move(raised, forward * 0.24):
		return
	global_position.y += step
	var pace := Vector2(before.x, before.z).length()
	# The round end of the capsule must come far enough over the edge to stand on it.
	var advance := move_and_collide(forward * (clampf(pace * get_physics_process_delta_time() + 0.08, 0.14, 0.28) if Movement.weighty else 0.28))
	if advance != null and advance.get_travel().length() < 0.04:
		global_transform = start
		return
	var drop := move_and_collide(Vector3.DOWN * (step + 0.06))
	if drop == null or global_position.y < start.origin.y + 0.08:
		global_transform = start
	elif Movement.weighty:
		velocity.x = before.x * 0.85
		velocity.z = before.z * 0.85


func _keep_local_pose() -> void:
	if multiplayer.is_server() or not is_local_owner() or not _have_prediction:
		return
	var incoming := global_position
	var err := incoming.distance_to(_predicted)
	_diag_pred_err = err
	var pace := velocity.length() if _motion.act in Motion.CLIMBS else Vector2(velocity.x, velocity.z).length()
	var moving := _wish.length() > 0.05 or pace > 0.25
	var rtt_s := _rtt_seconds()
	# Snapshots still show the old motion for about one round trip after stopping.
	var now := Time.get_ticks_msec()
	if moving:
		_settle_until_msec = now + int(rtt_s * 1000.0) + 150
	var settling := now < _settle_until_msec
	var limit := MOVE_CORRECT_M if settling else IDLE_CORRECT_M
	# A delayed snapshot is expected to trail a moving client by roughly speed * RTT.
	if moving and rtt_s > 0.0:
		# Jumps and falls trail too, and a dash still trails for a round trip after it has ended.
		var speed := maxf(maxf(pace, velocity.length()), 0.1)
		if speed >= _trail_speed or now > _trail_until_msec:
			_trail_speed = speed
			_trail_until_msec = now + int(rtt_s * 1000.0) + 100
		limit = maxf(limit, _trail_speed * rtt_s + 0.12)
	# The server is a moment behind. If it is where this player just was, both agree and nothing has to move.
	if err > IDLE_CORRECT_M:
		var gap := incoming - _nearest_trail_point(incoming, now - int(rtt_s * 1000.0) - 150)
		var off := gap.length()
		if _motion.act == Motion.VAULT or _motion.act == Motion.MANTLE:
			_climb_until_msec = now + int(rtt_s * 1000.0) + 450
		if now < _climb_until_msec and off < SNAP_CORRECT_M:
			# Both climb the same edge and end on the same spot, but the server may have begun from a little lower or later.
			pass
		elif off > SNAP_CORRECT_M:
			_diag_corr_count += 1
			_diag_corr_dist = off
			_predicted = incoming
			_trail.clear()
			_trail_msec.clear()
		elif err > limit or _trail.size() > 1:
			# Small differences melt away a little at a time, too little to see. Only the real difference is taken out,
			# not the way travelled since.
			var plain := err > limit and (not settling or off > TRAIL_AGREE_M)
			if plain:
				_diag_corr_count += 1
				_diag_corr_dist = off
			var shift := gap * (CORRECT_BLEND if plain else MELT_BLEND)
			global_position = _predicted
			var wall := move_and_collide(shift, true)
			if wall != null and plain:
				# Something solid is in between. The server's own spot is always a free one.
				_predicted = incoming
				_trail.clear()
				_trail_msec.clear()
			else:
				if wall != null:
					shift = shift.slide(wall.get_normal())
				_predicted += shift
				for i in _trail.size():
					_trail[i] += shift
	global_position = _predicted
	var visual := get_node_or_null("Visual") as Node3D
	if visual == null:
		return
	_diag_visual_disp = visual.position.y
	# The server's turn is a moment old, and this side works out the same one.
	visual.rotation.y = _predicted_yaw


## The spot nearest to a place on the way this player has come since a moment ago. Forgets everything older.
func _nearest_trail_point(place: Vector3, since_msec: int) -> Vector3:
	while _trail_msec.size() > 1 and _trail_msec[0] < since_msec:
		_trail.remove_at(0)
		_trail_msec.remove_at(0)
	var best := _predicted
	var last := _predicted
	for i in range(_trail.size() - 1, -1, -1):
		var spot := Geometry3D.get_closest_point_to_segment(place, _trail[i], last) if _trail[i].distance_to(last) < SNAP_CORRECT_M else _trail[i]
		if spot.distance_squared_to(place) < best.distance_squared_to(place):
			best = spot
		last = _trail[i]
	return best


func _smooth_remote(delta: float) -> void:
	if multiplayer.is_server() or is_local_owner():
		return
	if not _remote_have:
		_remote_have = true
		_shown_step = -1
		_playback_running = false
		_playback.clear()
	# Between two messages the place is the one shown last, so only a new step says that there is news.
	if net_step != _shown_step:
		_shown_step = net_step
		var now := Time.get_ticks_msec()
		if _diag_last_snap_msec > 0:
			var interval := float(now - _diag_last_snap_msec) / 1000.0
			_diag_snap_jitter = absf(interval - _diag_snap_interval)
			_diag_snap_interval = interval
		_diag_last_snap_msec = now
		_playback.push(float(net_step) / Engine.physics_ticks_per_second, global_position, $Visual.rotation.y)
	# In a long frame the engine counts less time than really went by; the server's clock does not wait.
	_shown_usec += int(delta * 1000000.0)
	var here := Time.get_ticks_usec()
	if here - _shown_usec > 100000 or here < _shown_usec - 100000:
		delta += maxf(0.0, (here - _shown_usec) / 1000000.0) if _playback_running else 0.0
		_shown_usec = here
	_playback_running = true
	_playback.advance(maxf(delta, 0.0))
	global_position = _playback.place
	$Visual.rotation.y = _playback.turn
	_motion.follow(_playback.newest(), _playback.clock())


func _rtt_seconds() -> float:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer == null or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return 0.0
	var packet_peer := peer.get_peer(1)
	if packet_peer == null:
		return 0.0
	return maxf(0.0, packet_peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) / 1000.0)


func _predict_local(delta: float) -> void:
	if multiplayer.is_server() or not is_local_owner():
		return
	if _health and not _health.alive:
		return
	if harvest_left > 0.0:
		_wish = Vector2.ZERO
	_climb = _detect_climb()
	_motion.tick(delta)
	_stance = _resolved_stance(_stance)
	var result: Dictionary = Movement.step(
		velocity, _wish, _sample_yaw(), _motion.may_jump(_jump), _motion.may_sprint(_sprint), is_on_floor(), delta, _gait, _stance, _jump_held, _climb, move_scale * _motion.speed_scale(), _motion.steady()
	)
	_swim(result, _jump_latch > 0.0, delta)
	velocity = _kit.steer(_motion.steer(result.velocity, delta), delta)
	_yaw = float(result.yaw)
	var before := velocity
	_mind_the_distance()
	move_and_slide()
	_try_step_up(before)
	_motion.turn(delta)
	locomotion = _motion.gait(int(result.locomotion))
	_applied_stance = _stance
	_apply_stance_shape()
	_predicted = global_position
	_predicted_yaw = $Visual.rotation.y
	_have_prediction = true
	_trail.append(_predicted)
	_trail_msec.append(Time.get_ticks_msec())
	if _trail.size() > 90:
		_trail.remove_at(0)
		_trail_msec.remove_at(0)


## Deep water carries the player. Changes the movement result on the server and in prediction alike.
func _swim(result: Dictionary, leap: bool, delta: float) -> void:
	Winds.carry(get_tree(), global_position, velocity, _wish, result, _jump_held, get_physics_process_delta_time())
	var depth := Water.depth(get_tree(), global_position)
	if depth < Water.WADE_DEPTH:
		return
	if depth < (0.9 if locomotion == Movement.LOCO_SWIM else Water.SWIM_DEPTH - 0.1):
		if is_on_floor():
			result.velocity = Water.wade(result.velocity, depth)
		return
	var keys := {"up": _jump_held, "leap": leap, "dive": _stance != Movement.STANCE_STAND, "sprint": _sprint}
	result.velocity = Water.swim(result.velocity, velocity, depth, keys, delta)
	result.locomotion = Movement.LOCO_SWIM
	result.stance = Movement.STANCE_STAND


func _refresh_held_visual() -> void:
	var current := held_def
	if current.is_empty() and not equipped_uid.is_empty():
		var equipped := _equipped_def()
		current = equipped.id if equipped else ""
	# Hands are needed for swimming and steering. What is held comes back while it is used.
	if locomotion in [Movement.LOCO_SWIM, Movement.LOCO_SEAT] and _action_clip.is_empty():
		current = ""
	if current == _shown_held:
		return
	_shown_held = current
	var def: ItemDef = Items.catalog().get_def(current) if not current.is_empty() else null
	CharacterVisual.attach_held(self, def)


@rpc("any_peer", "reliable", "call_remote")
func request_dev_cheat() -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	if not Session.cheat_sender_allowed(owner_peer_id):
		print("Development cheat rejected for peer %d" % owner_peer_id)
		client_harvest_message.rpc_id(owner_peer_id, "This server has free build and craft disabled.")
		return
	set_free_build(not dev_cheat)


## Server only. Building and making things without materials, which was the F9 key once.
func set_free_build(on: bool) -> void:
	dev_cheat = on
	print("Development cheat %s for peer %d character %s" % ["enabled" if dev_cheat else "disabled", owner_peer_id, character_id])
	client_sync_cheat.rpc_id(owner_peer_id, dev_cheat)
	client_harvest_message.rpc_id(owner_peer_id, "Free build and craft %s" % ("on" if dev_cheat else "off"))


func server_dev_cheat_active() -> bool:
	return dev_cheat and Session.dev_cheats


func free_actions_active() -> bool:
	if multiplayer.is_server():
		return server_dev_cheat_active()
	return dev_cheat


@rpc("authority", "reliable", "call_remote")
func client_sync_cheat(enabled: bool) -> void:
	dev_cheat = enabled
	if _systems and _systems.visible:
		_systems.refresh()
	if _prod_ui and _prod_ui.visible:
		_prod_ui.refresh(inventory)


func server_begin_harvest(node: Node) -> void:
	if not multiplayer.is_server() or node == null:
		return
	_begin_harvest(node)


func server_begin_container_interact(container: Node) -> void:
	if not multiplayer.is_server() or container == null:
		return
	if not container.has_method("can_reach") or not container.can_reach(global_position):
		return
	_pending_container = container
	_play_action("interact")


func server_play_interact() -> void:
	if multiplayer.is_server():
		_play_action("interact")


func _play_action(clip: String) -> void:
	_action_clip = clip
	_action_left = CharacterVisual.clip_length(_anim, clip)
	sync_action.rpc(clip)


@rpc("authority", "reliable", "call_local")
func sync_action(clip: String) -> void:
	if multiplayer.get_remote_sender_id() != 0 and not multiplayer.is_server() and is_local_owner() and _kit.own_swing.knows_clip(clip):
		return # this swing is on the screen already
	_action_clip = clip
	if clip.is_empty():
		_action_left = 0.0
		return
	if _kit.voice != null:
		_kit.voice.clip(clip)
	if clip in ["chop", "mine", "harvest"]:
		if not multiplayer.is_server():
			# This call can arrive before the replicated timer does, which would drop the clip.
			harvest_total = HARVEST_SECONDS
			harvest_left = HARVEST_SECONDS
		_action_left = harvest_left
	else:
		_action_left = CharacterVisual.clip_length(_anim, clip)


func _gather_clip(node: Node) -> String:
	var resource_id := str(node.get("resource_id"))
	var def: ResourceDef = GameData.get_resource(resource_id)
	if def != null and def.required_tool == "pickaxe":
		return "mine"
	if resource_id.is_empty() or (def != null and def.required_tool == "axe"):
		return "chop"
	return "harvest"


func _request_stance(wanted: int) -> void:
	var next := clampi(wanted, Movement.STANCE_STAND, Movement.STANCE_PRONE)
	if _stance_height(next) > _stance_height(_stance) and not _can_fit_stance(next):
		_note_blocked_stance(next)
		return
	_stance = next


func _note_blocked_stance(wanted: int) -> void:
	var message := "Not enough room to stand"
	if wanted == Movement.STANCE_CROUCH:
		message = "Not enough room to crouch"
	_show_stance_message(message)
	if multiplayer.is_server() and owner_peer_id > 1:
		client_stance_message.rpc_id(owner_peer_id, message)


func _show_stance_message(message: String) -> void:
	_show_prompt(message)
	_stance_message_left = 1.6


@rpc("authority", "reliable", "call_remote")
func client_stance_message(message: String) -> void:
	_show_stance_message(message)


func _resolved_stance(wanted: int) -> int:
	var current := _applied_stance
	if wanted == current:
		return wanted
	if _stance_height(wanted) > _stance_height(current) and not _can_fit_stance(wanted):
		_note_blocked_stance(wanted)
		return current
	return wanted


func _stance_height(stance_id: int) -> float:
	match stance_id:
		Movement.STANCE_PRONE:
			return 0.7
		Movement.STANCE_CROUCH:
			return 1.15
		_:
			return 1.8


func _can_stand() -> bool:
	return _can_fit_stance(Movement.STANCE_STAND)


func _can_fit_stance(stance_id: int) -> bool:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space == null:
		return true
	var target := _stance_height(stance_id)
	var current := _stance_height(_applied_stance)
	if target <= current + 0.01:
		return true
	# Test only the volume above the current stance. The floor is already occupied
	# and must not reject a stand that has clear headroom.
	var bottom := maxf(current - 0.08, 0.2)
	var probe_height := maxf(target - bottom, 0.7)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = probe_height
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0.0, bottom + probe_height * 0.5, 0.0))
	query.collision_mask = 1
	query.exclude = [get_rid()]
	return space.intersect_shape(query, 1).is_empty()


func _setup_social_ui() -> void:
	if _no_screen():
		return
	_chat = ChatOverlayScript.new()
	_chat.name = "ChatOverlay"
	add_child(_chat)
	_menu = InGameMenuScript.new()
	_menu.name = "InGameMenu"
	_menu.appearance_chosen.connect(_on_appearance_chosen)
	add_child(_menu)
	_systems = SystemsPanelScript.new()
	_systems.name = "SystemsPanel"
	_systems.bind_player(self)
	_systems.craft_requested.connect(_on_craft_requested)
	_systems.tracker_autohide_changed.connect(_on_tracker_autohide)
	_systems.settlement_access_requested.connect(_on_settlement_access_requested)
	_systems.closed.connect(_on_systems_closed)
	add_child(_systems)
	if not OS.has_environment("NO_READ_AHEAD"):
		IconRegistry.read_ahead()
	var talk_view: Camera3D = load("res://scenes/player/talk_camera.gd").new()
	talk_view.setup(self)
	add_child(talk_view)
	_dialogue = DialoguePanelScript.new()
	_dialogue.name = "DialoguePanel"
	_dialogue.choice_picked.connect(_on_dialogue_choice)
	_dialogue.bank_requested.connect(_on_dialogue_bank)
	_dialogue.closed.connect(_on_systems_closed)
	add_child(_dialogue)
	_quest_tracker = QuestTrackerScript.new()
	_quest_tracker.name = "QuestTracker"
	add_child(_quest_tracker)
	if not Session.drive and not Session.watch and Session.ui_capture_dir.is_empty():
		var guide: CanvasLayer = load("res://scenes/ui/first_steps.gd").new()
		guide.name = "FirstSteps"
		guide.setup(self)
		add_child(guide)
	_quest_reward = QuestRewardScript.new()
	_quest_reward.name = "QuestReward"
	_quest_reward.accepted.connect(_on_quest_reward_accepted)
	add_child(_quest_reward)


func _on_appearance_chosen(next_model: String, next_skin: String, next_hair: String = "none") -> void:
	model_id = CharacterCatalog.sanitize_model(next_model)
	skin_id = CharacterCatalog.sanitize_skin(next_skin)
	hair_id = CharacterCatalog.sanitize_hair(model_id, next_hair)
	Session.model_id = model_id
	Session.skin_id = skin_id
	Session.hair_id = hair_id
	Session.save_client_settings()
	_rebuild_visual()
	request_appearance.rpc_id(1, model_id, skin_id, hair_id)


@rpc("any_peer", "reliable", "call_remote")
func request_appearance(next_model: String, next_skin: String, next_hair: String = "none") -> void:
	if not multiplayer.is_server():
		return
	if not Movement.allows_sender(multiplayer.get_remote_sender_id(), owner_peer_id):
		return
	model_id = CharacterCatalog.sanitize_model(next_model)
	skin_id = CharacterCatalog.sanitize_skin(next_skin)
	hair_id = CharacterCatalog.sanitize_hair(model_id, next_hair)
	_dress()
	_mark_persist_dirty()


func _sort_open_storage() -> void:
	if _bank_open:
		bank.sort_compact()
		_push_bank()
	if not _open_container_path.is_empty():
		var container := get_node_or_null(_open_container_path)
		if container != null and container.get("inventory") != null:
			container.inventory.sort_compact()
			if container.has_method("_broadcast_inventory"):
				container._broadcast_inventory()
			if _inv_ui and container.get("inventory") != null:
				_inv_ui.apply_container_snapshot(container.inventory.to_dict())
	if not _open_production_path.is_empty():
		var station := get_node_or_null(_open_production_path)
		if station != null and station.get("input_inventory") != null:
			station.input_inventory.sort_compact()
			station.output_inventory.sort_compact()
			if station.has_method("broadcast"):
				station.broadcast()


func _handle_system_keys() -> void:
	# A name being typed holds letters that are also keys.
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if _dialogue != null and bool(_dialogue.visible):
		return
	if Input.is_action_just_pressed("settlement_menu"):
		_open_systems("settlement")
	elif Input.is_action_just_pressed("quests"):
		_open_systems("quests")
	elif Input.is_action_just_pressed("craft_menu"):
		_open_systems("craft")
	elif Input.is_action_just_pressed("pickup_object") and not (_build != null and bool(_build.get("active"))):
		var piece := _pickup_piece()
		if piece == null:
			return
		_build_seq += 1
		Construction.request_pickup.rpc_id(1, str(piece.get("entity_id")), "pickup-%d-%d" % [Time.get_ticks_msec(), _build_seq])


func _open_systems(page: String) -> void:
	if _systems == null:
		return
	_systems.bind_player(self)
	_systems.set_quest(_current_quest())
	_systems.open_page(page)


func _pickup_piece() -> Node:
	if _focus == null:
		return null
	var piece: Node = _focus
	if not piece.is_in_group("building") and piece.get_parent() != null and piece.get_parent().is_in_group("building"):
		piece = piece.get_parent()
	if not piece.is_in_group("building"):
		return null
	var role := str(piece.get("role"))
	if role in ["storage", "station", "decor"]:
		return piece
	return null


func _current_quest() -> Dictionary:
	var tracked := Journal.tracked_view(inventory)
	if not tracked.is_empty():
		return tracked
	var pieces: Array = Construction.piece_records() if Construction else []
	var crate_counts := {}
	var crate := get_tree().current_scene.get_node_or_null("Settlement/ProjectCrate") if get_tree().current_scene else null
	if crate != null and crate.get("inventory") != null and QuestRegistry:
		for need in QuestRegistry.store_needs():
			var def_id := str(need.get("def_id", ""))
			crate_counts[def_id] = int(crate.inventory.count_def(def_id))
	var project := get_tree().get_first_node_in_group("settlement_project")
	var completed := project != null and bool(project.get("completed"))
	if QuestRegistry:
		return QuestRegistry.outpost_quest(pieces, crate_counts, completed)
	return {}


func near_station(station_type: String) -> bool:
	if station_type.is_empty() or station_type == "inventory":
		return true
	for node in get_tree().get_nodes_in_group("production_station"):
		if str(node.get("station_type")) == station_type and node.has_method("can_reach") and node.can_reach(global_position):
			return true
	return false


func _request_outpost_reward() -> void:
	if not is_local_owner():
		return
	var project := get_tree().get_first_node_in_group("settlement_project")
	if project == null or not project.has_method("request_reward"):
		return
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		if Construction:
			Construction.recheck_outpost(self)
		elif project.has_method("reward_if_due"):
			project.reward_if_due(self)
		return
	project.request_reward.rpc_id(1)


func _on_quest_reward_accepted() -> void:
	var project := get_tree().get_first_node_in_group("settlement_project")
	if project == null:
		return
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		if project.has_method("claim_reward"):
			project.claim_reward(self)
	elif project.has_method("request_claim"):
		project.request_claim.rpc_id(1)
	_refresh_quest_tracker()
	if _systems != null and _systems.has_method("set_quest"):
		_systems.set_quest(_current_quest())


func _refresh_quest_tracker() -> void:
	if _quest_tracker == null:
		return
	if held_by in ["ship", "pod"]:
		_quest_tracker.visible = false
		return
	var quest := _current_quest()
	# The old outpost project stays in the journal. Between quests its long list only gets in the way.
	if bool(quest.get("complete", false)) or (Journal.active and Journal.tracked_view(inventory).is_empty()):
		_quest_tracker.visible = false
		return
	_quest_tracker.set_transparent(true)
	_quest_tracker.apply_quest(quest)
	var signature := "%d/%d" % [int(quest.get("done", 0)), int(quest.get("total", 0))]
	for objective in quest.get("objectives", []):
		signature += "|%s:%d" % [str(objective.get("id", "")), int(objective.get("have", 0))]
	if signature != _quest_sig:
		_quest_sig = signature
		_quest_seen_msec = Time.get_ticks_msec()
	var blocked := _ui != null and bool(_ui.is_blocking())
	var autohide := Session != null and bool(Session.get("quest_autohide"))
	var stale := autohide and Time.get_ticks_msec() - _quest_seen_msec > 8000
	_quest_tracker.visible = not blocked and not stale and not _panel_open()


## A window over the middle of the screen. The display behind it would show through.
func _panel_open() -> bool:
	return (_systems != null and bool(_systems.visible)) or (_menu != null and bool(_menu.get("open"))) or (has_node("CombatControl") and $CombatControl.panel != null and $CombatControl.panel.visible) or (Fleet and Fleet.blocks_input())


func _on_craft_requested(recipe_id: String) -> void:
	request_craft_kit.rpc_id(1, recipe_id, _next_tx())


func _on_tracker_autohide(autohide: bool) -> void:
	if Session:
		Session.quest_autohide = autohide
		Session.save_client_settings()
	_quest_seen_msec = Time.get_ticks_msec()
	if _quest_tracker:
		_quest_tracker.set_transparent(true)


func _on_settlement_access_requested(use_open: bool, build_open: bool) -> void:
	if Construction:
		Construction.request_set_settlement_access.rpc_id(1, use_open, build_open)
	get_tree().create_timer(0.2).timeout.connect(func() -> void:
		if _systems and _systems.visible:
			_systems.refresh()
	)


func _on_systems_closed() -> void:
	if _dialogue != null and bool(_dialogue.visible):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if _ui != null and bool(_ui.is_blocking()):
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_dialogue_choice(choice_id: String) -> void:
	if choice_id.begins_with("jn|"):
		Journal.choose(choice_id)
		return
	if choice_id == "craft" and _systems:
		_open_systems("craft")
	elif choice_id == "quest" and _systems:
		_open_systems("quests")


func _on_dialogue_bank() -> void:
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer or multiplayer.is_server():
		server_open_bank(owner_peer_id)
		_open_bank_storage()
		return
	request_open_bank.rpc_id(1)


@rpc("any_peer", "reliable", "call_remote")
func request_open_bank() -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	server_open_bank(owner_peer_id)


## True on this player's own computer while their conversation with the character is open.
func talks_to(npc: Node) -> bool:
	return _dialogue != null and bool(_dialogue.visible) and str(_dialogue.partner()) == str(npc.get("npc_id"))


@rpc("authority", "reliable", "call_remote")
func client_open_dialogue(payload: Dictionary) -> void:
	if _dialogue:
		_dialogue.open_dialogue(payload)


func server_open_bank(peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	_bank_open = true
	client_open_bank.rpc_id(peer_id)
	client_sync_bank.rpc_id(peer_id, bank.to_dict())


@rpc("authority", "reliable", "call_remote")
func client_open_bank() -> void:
	_open_bank_storage()


func _open_bank_storage() -> void:
	_bank_open = true
	if _systems and _systems.visible:
		_systems.close_panel()
	if _ui != null and _ui.has_method("open_bank"):
		_ui.open_bank()
	elif _inv_ui != null:
		_inv_ui.open_bank(inventory, bank)


@rpc("any_peer", "reliable", "call_remote")
func request_craft_kit(recipe_id: String, request_id: String) -> void:
	if not multiplayer.is_server():
		return
	if not Movement.allows_sender(multiplayer.get_remote_sender_id(), owner_peer_id):
		return
	if not _accept_player_tx(request_id):
		return
	server_craft_kit(recipe_id)


func server_craft_kit(recipe_id: String) -> Dictionary:
	if CraftRegistry == null:
		return {"ok": false, "reason": "missing"}
	var recipe: Dictionary = CraftRegistry.get_recipe(recipe_id)
	if recipe.is_empty():
		return {"ok": false, "reason": "unknown"}
	var station := str(recipe.get("station_type", "inventory"))
	if station != "inventory" and not near_station(station):
		return {"ok": false, "reason": "station"}
	if not Journal.block_for(character_id, recipe_id).is_empty() and not server_dev_cheat_active():
		return {"ok": false, "reason": "locked"}
	var backup: Dictionary = inventory.to_dict()
	if not server_dev_cheat_active():
		for entry in recipe.get("inputs", []):
			if not inventory.consume_def(str(entry.get("def_id", "")), int(entry.get("qty", 0))):
				inventory.from_dict(backup)
				return {"ok": false, "reason": "materials"}
	for entry in recipe.get("outputs", []):
		var made: ItemInstance = Items.catalog().make_instance(str(entry.get("def_id", "")), int(entry.get("qty", 1)))
		if inventory.add_or_stack(made) != null:
			inventory.from_dict(backup)
			return {"ok": false, "reason": "full"}
	_push_inventory()
	_mark_persist_dirty()
	Journal.note_craft(character_id, recipe)
	if _systems:
		_systems.refresh()
	return {"ok": true, "reason": "crafted"}


@rpc("any_peer", "reliable", "call_remote")
func request_select_class(next_class: String) -> void:
	if not multiplayer.is_server():
		return
	if not Movement.allows_sender(multiplayer.get_remote_sender_id(), owner_peer_id):
		return
	if ClassRegistry and ClassRegistry.class_ids().has(next_class):
		var comes_home: bool = _kit.granted.is_empty() and Journal.origins.begins(self, next_class)
		class_id = next_class
		_kit.class_changed()
		_mark_persist_dirty()
		client_sync_progress.rpc_id(owner_peer_id, class_id, skill_ranks)
		if comes_home:
			Journal.origins.arrive(self, next_class)


@rpc("authority", "reliable", "call_remote")
func client_sync_progress(next_class: String, ranks: Dictionary) -> void:
	class_id = next_class
	skill_ranks = ranks.duplicate(true)
	if _systems and _systems.visible:
		_systems.refresh()


func _push_bank() -> void:
	if not multiplayer.is_server():
		return
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		return
	if owner_peer_id > 1 and multiplayer.get_peers().has(owner_peer_id):
		client_sync_bank.rpc_id(owner_peer_id, bank.to_dict())


func _close_bank_session() -> void:
	_bank_open = false
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer or multiplayer.is_server():
		return
	request_close_bank.rpc_id(1)


@rpc("any_peer", "reliable", "call_remote")
func request_close_bank() -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	_bank_open = false


func _bank_quick_transfer(uid: String) -> void:
	if not _bank_open:
		_feedback("Open the bank to transfer.")
		return
	if inventory.get_item(uid) != null:
		if _transfer_with_fallback(inventory, bank, uid, -1, -1):
			_push_inventory()
			_push_bank()
			_mark_persist_dirty()
	elif bank.get_item(uid) != null:
		if _transfer_with_fallback(bank, inventory, uid, -1, -1):
			_push_inventory()
			_push_bank()
			_mark_persist_dirty()


@rpc("any_peer", "reliable", "call_remote")
func request_bank_place(uid: String, x: int, y: int, from_player: bool) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	if not _bank_open:
		return
	if from_player:
		_transfer_with_fallback(inventory, bank, uid, x, y)
	else:
		bank.move_or_merge(uid, x, y)
	_push_inventory()
	_push_bank()
	_mark_persist_dirty()


@rpc("any_peer", "reliable", "call_remote")
func request_bank_take(uid: String, x: int, y: int) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	if not _bank_open:
		return
	_transfer_with_fallback(bank, inventory, uid, x, y)
	_push_inventory()
	_push_bank()
	_mark_persist_dirty()


@rpc("any_peer", "reliable", "call_remote")
func request_bank_rotate(uid: String) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != owner_peer_id:
		return
	if not _bank_open:
		return
	if bank.get_item(uid) != null and not bank.try_rotate(uid):
		client_inventory_feedback.rpc_id(owner_peer_id, "That item cannot rotate here.")
	_push_bank()
	_mark_persist_dirty()


@rpc("any_peer", "reliable", "call_remote")
func request_bank_move(from_bank: bool, uid: String, request_id: String) -> void:
	if not multiplayer.is_server():
		return
	if not Movement.allows_sender(multiplayer.get_remote_sender_id(), owner_peer_id):
		return
	if not _accept_player_tx(request_id):
		return
	var source: InventoryGrid = bank if from_bank else inventory
	var dest: InventoryGrid = inventory if from_bank else bank
	source.transfer_auto(dest, uid, -1)
	_push_inventory()
	_mark_persist_dirty()
	client_sync_bank.rpc_id(owner_peer_id, bank.to_dict())


@rpc("authority", "reliable", "call_remote")
func client_sync_bank(data: Dictionary) -> void:
	bank.from_dict(data)
	bank.resize_keep_items(BANK_WIDTH, BANK_HEIGHT)
	if _inv_ui != null and _inv_ui.visible and _bank_open:
		_inv_ui.apply_container_snapshot(bank.to_dict())
		_inv_ui.apply_player_snapshot(inventory.to_dict())
	if _systems and _systems.visible:
		_systems.refresh()


func _accept_player_tx(request_id: String) -> bool:
	var clean := request_id.strip_edges()
	if clean.is_empty():
		return true
	if _seen_tx.has(clean):
		return false
	_seen_tx[clean] = true
	return true

