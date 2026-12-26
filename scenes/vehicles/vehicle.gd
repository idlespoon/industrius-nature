extends CharacterBody3D

## One drivable vehicle. The server moves it from its driver's input. The driver's own computer runs the
## same steps ahead of the server and is nudged back when the two disagree. Everyone else sees it glide
## between server updates. net/vehicles.gd creates vehicles and carries their messages.

const Tuning = preload("res://game/vehicle_tuning.gd")
const Catalog = preload("res://game/vehicle_catalog.gd")
const Galaxy = preload("res://game/galaxy.gd")
const Water = preload("res://game/water.gd")
const Look = preload("res://scenes/vehicles/vehicle_look.gd")
const MechLook = preload("res://scenes/vehicles/mech_look.gd")
const Movement = preload("res://net/movement.gd")
const GRAVITY := 18.0
## How far a hull may dip into the steep ground of a wide world before it is held up.
const DEEPEST := 0.3
const BOOST := 1.45
## What a hovering vehicle glides over, and what big wheels climb.
const MAX_LEDGE := 0.9
const MAX_STEP := 0.6
const MAX_CLIMB := 0.72
## Walking machines step higher, climb steeper, and hurt what they land on at speed.
const LEG_STEP := 1.3
const LEG_CLIMB := 1.15
const LEG_WADE := 1.9
const STOMP_SPEED := 9.0
const STOMP_REACH := 6.5
const REACH := 3.2
const INPUT_TIMEOUT_MSEC := 500
const SNAP_M := 6.0
const HISTORY := 90
## Highest a flyer goes above the ground or water below it.
const CEILING := 140.0
const WADE_DEPTH := 0.9
const RAM_SPEED := 7.0
const WRECK_SECONDS := 20.0

var prompt_text := "Vehicle"
var kind := "scout_rover"
var vehicle_id := 0
var def := {}
## Improvements and finish, see game/vehicle_tuning.gd.
var tune := {}
var seats: Array[int] = []
var pad_key := ""
var hull := 100.0
var wreck_left := 0.0
var home := Transform3D.IDENTITY

var yaw := 0.0
var planar := Vector3.ZERO
var vertical := 0.0
var grounded := true
## x steer, y throttle, z lift, each -1 to 1.
var input := Vector3.ZERO
var boost := false
var look: Node3D
## What is left in the jump jets, 0 to 1.
var fuel := 1.0

var _tilt := Vector3.UP
var _bank := 0.0
var _seq := 0
var _input_msec := 0
var _history := {}
var _net_have := false
var _net_pos := Vector3.ZERO
var _net_quat := Quaternion.IDENTITY
var _net_vel := Vector3.ZERO
var _net_age := 0.0
var _debt := Vector3.ZERO
var _yaw_debt := 0.0
var _still := 0.0
var _crash_msec := 0
## Last place with ground or water below, to turn back to from beyond the edge of a world.
var _solid := Vector3.INF
var _over_ground := false
var _rammed := {}


func setup(new_kind: String, id: int, new_tune: Dictionary = {}) -> void:
	kind = new_kind
	vehicle_id = id
	tune = new_tune.duplicate()
	def = Tuning.apply(kind, tune)
	name = "v%d" % id
	hull = float(def.hull)
	seats.resize((def.seats as Array).size())
	seats.fill(0)


## New improvements or a new finish while it stands in the world. The hull keeps its share.
func set_tune(new_tune: Dictionary) -> void:
	var share := hull / float(def.hull)
	tune = new_tune.duplicate()
	def = Tuning.apply(kind, tune)
	hull = float(def.hull) * share
	if look:
		look.repaint(Tuning.PAINTS[Tuning.paint(tune)])


func _ready() -> void:
	add_to_group("vehicle")
	add_to_group("interactable")
	collision_layer = 5
	collision_mask = 1
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = def.body
	shape.shape = box
	shape.position.y = float(def.clear) + box.size.y * 0.5 - float(def.ride)
	add_child(shape)
	if DisplayServer.get_name() != "headless":
		look = MechLook.new() if str(def.drive) == "legs" else Look.new()
		add_child(look)
		look.build(self)
		look.repaint(Tuning.PAINTS[Tuning.paint(tune)])
	_refresh_prompt()


func place(at: Vector3, new_yaw: float) -> void:
	yaw = new_yaw
	global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	planar = Vector3.ZERO
	vertical = 0.0
	_still = 0.0
	_net_have = false


func driver() -> int:
	return seats[0] if not seats.is_empty() else 0


func occupied() -> bool:
	return seats.any(func(peer: int) -> bool: return peer != 0)


func seat_of(peer_id: int) -> int:
	return seats.find(peer_id) if peer_id != 0 else -1


func is_wrecked() -> bool:
	return wreck_left > 0.0


func heading() -> Vector3:
	return Basis(Vector3.UP, yaw) * Vector3.FORWARD


func speed() -> float:
	return planar.dot(heading())


# --- getting in and out ------------------------------------------------------------------------

func can_reach(from_position: Vector3) -> bool:
	var local := global_transform.affine_inverse() * from_position
	var half := (def.body as Vector3) * 0.5
	var gap := Vector3(maxf(0.0, absf(local.x) - half.x), maxf(0.0, absf(local.y - half.y) - half.y), maxf(0.0, absf(local.z) - half.z))
	return gap.length() <= REACH


func focus_point() -> Vector3:
	return global_position + Vector3.UP


@rpc("any_peer", "reliable", "call_remote")
func request_interact() -> void:
	if multiplayer.is_server():
		Vehicles.server_enter(self, multiplayer.get_remote_sender_id())


func apply_interact_for_test(peer_id: int, from_position: Vector3) -> bool:
	return can_reach(from_position) and Vehicles.server_enter(self, peer_id)


func refresh_seats() -> void:
	_refresh_prompt()
	_input_msec = 0
	input = Vector3.ZERO
	_history.clear()
	_debt = Vector3.ZERO
	_yaw_debt = 0.0
	_still = 0.0


func _refresh_prompt() -> void:
	var label := str(def.get("label", "Vehicle"))
	if is_wrecked():
		prompt_text = "%s is wrecked" % label
	elif driver() == 0:
		prompt_text = "%s %s" % ["Pilot" if str(def.domain) == Catalog.SKY else "Drive", label]
	elif seats.has(0):
		prompt_text = "Ride in %s" % label
	else:
		prompt_text = "%s is full" % label


func seat_transform(seat: int) -> Transform3D:
	var at: Vector3 = (def.seats as Array)[clampi(seat, 0, seats.size() - 1)]
	return global_transform * Transform3D(Basis.IDENTITY, at)


## A clear place to stand beside the vehicle, or INF when there is none.
func exit_point() -> Vector3:
	var half := (def.body as Vector3) * 0.5
	var space := get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.35
	body.height = 1.7
	var flat := Basis(Vector3.UP, yaw)
	for offset: Vector3 in [
		Vector3(-half.x - 0.8, 0, 0), Vector3(half.x + 0.8, 0, 0), Vector3(0, 0, half.z + 0.9), Vector3(0, 0, -half.z - 0.9),
		Vector3(-half.x - 0.8, 0, half.z), Vector3(half.x + 0.8, 0, half.z),
	]:
		var over := global_position + flat * offset + Vector3.UP * 2.0
		var ground := wide_ground(over)
		over.y = maxf(over.y, ground + 2.0)
		var ray := PhysicsRayQueryParameters3D.create(over, over + Vector3.DOWN * 5.5, 1, [get_rid()])
		var hit := space.intersect_ray(ray)
		var wet := Water.surface(get_tree(), over)
		var floor_y := -INF if hit.is_empty() else float(hit.position.y)
		if not is_nan(wet) and wet < over.y and over.y - wet < 5.5:
			floor_y = maxf(floor_y, wet - Water.SWIM_DEPTH)
		floor_y = maxf(floor_y, ground)
		if floor_y == -INF or floor_y < over.y - 5.5:
			continue
		var stand := Vector3(over.x, floor_y + 0.08, over.z)
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = body
		query.transform = Transform3D(Basis.IDENTITY, stand + Vector3.UP * 0.95)
		query.collision_mask = 1
		if space.intersect_shape(query, 1).is_empty():
			return stand
	return Vector3.INF


## Puts a rider in the seat. Runs on every computer, after the vehicle has moved.
func seat_player(player: Node3D) -> void:
	var seat := seat_of(int(player.get("owner_peer_id")))
	if seat < 0:
		return
	var at := seat_transform(seat)
	player.global_position = at.origin
	player.set("velocity", Vector3.ZERO)
	var visual := player.get_node_or_null("Visual") as Node3D
	if visual:
		visual.global_basis = at.basis.orthonormalized()
		visual.visible = not bool(def.closed)


# --- driving -----------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_server_step(delta)
	elif driver() != 0 and driver() == multiplayer.get_unique_id():
		_driver_step(delta)
	else:
		_follow_server(delta)
	for peer in seats:
		if peer != 0:
			var rider := Vehicles.player_of(peer)
			if rider:
				if rider.get("riding") != self:
					Vehicles._seat(rider, self)
				seat_player(rider)


func _server_step(delta: float) -> void:
	if is_wrecked():
		wreck_left -= delta
		if wreck_left <= 0.0:
			Vehicles.server_restore(self)
		return
	if driver() == 0 or Time.get_ticks_msec() - _input_msec > INPUT_TIMEOUT_MSEC:
		input = Vector3.ZERO
		boost = false
	if driver() == 0 and _still > 1.0:
		return
	var before := velocity
	simulate(delta)
	_still = _still + delta if velocity.length() < 0.08 and grounded else 0.0
	_crash_damage(before)
	_ram()


func server_input(sequence: int, wanted: Vector3, boosting: bool) -> void:
	if not wanted.is_finite():
		return
	_seq = sequence
	_input_msec = Time.get_ticks_msec()
	input = wanted.clamp(-Vector3.ONE, Vector3.ONE)
	boost = boosting


func _driver_step(delta: float) -> void:
	_seq += 1
	var wanted := Vehicles.read_input(self)
	input = Vector3(wanted.x, wanted.y, wanted.z)
	boost = wanted.w > 0.5
	Vehicles.send_input(self, _seq, input, boost)
	var yaw_before := yaw
	simulate(delta)
	# Pay back a little of the difference from the server each step, so it is never seen as a jump.
	var share := 1.0 - exp(-6.0 * delta)
	global_position += _debt * share
	_debt -= _debt * share
	yaw += _yaw_debt * share
	_yaw_debt -= _yaw_debt * share
	_history[_seq] = [global_position + _debt, yaw + _yaw_debt]
	_history.erase(_seq - HISTORY)
	Vehicles.turn_camera(wrapf(yaw - yaw_before, -PI, PI))


## Moves the vehicle by one step. The same on the server and on the driver's computer.
func simulate(delta: float) -> void:
	match str(def.drive):
		"flyer":
			_fly(delta)
		"boat":
			_sail(delta)
		"sub":
			_dive(delta)
		"legs":
			_walk(delta)
		_:
			_roll(delta)


func _throttle(delta: float, top: float) -> float:
	var along := speed()
	var limit := top * (BOOST if boost and input.y > 0.0 else 1.0)
	var target := input.y * (limit if input.y >= 0.0 else minf(top, float(def.reverse)))
	var braking := absf(target) < absf(along) or target * along < 0.0
	return move_toward(along, target, float(def.brake if braking else def.accel) * (0.45 if is_zero_approx(input.y) else 1.0) * delta)


func _steer(delta: float, along: float, pivot: float) -> void:
	var bite := clampf(absf(along) / 6.0, pivot, 1.0)
	var calm := 1.0 - 0.45 * clampf(absf(along) / float(def.top), 0.0, 1.0)
	var way := -1.0 if along < -0.3 and pivot < 0.3 else 1.0
	yaw = wrapf(yaw - input.x * float(def.turn) * bite * calm * way * delta, -PI, PI)


## The engine sets the speed along the nose. Sideways motion fades at the rate of the grip, so craft drift.
func _slide(along: float, grip: float, delta: float) -> void:
	var face := heading()
	var sideways := planar - face * planar.dot(face)
	planar = face * along + sideways * exp(-grip * delta)


func _roll(delta: float) -> void:
	var hover := str(def.drive) == "hover"
	var ground := _probe(0.9 + float(def.ride))
	var wet := Water.surface(get_tree(), global_position + Vector3.UP * 2.0)
	var top := float(def.top)
	if not is_nan(wet):
		# Hover craft skim the surface. Sealed rovers float low and crawl, so nobody is ever stranded.
		var skim := wet if hover else wet - WADE_DEPTH
		if skim > float(ground.height):
			ground = {"height": skim, "normal": Vector3.UP, "slope": 0.0}
			if not hover:
				top = minf(top, 5.0)
	var ledge := _ledge(ground, MAX_LEDGE if hover else MAX_STEP)
	var gap := global_position.y - (float(ground.height) + float(def.ride) + ledge)
	grounded = gap < (1.0 if hover else 0.3)
	if grounded:
		var along := _throttle(delta, top)
		if input.z > 0.0:
			along = move_toward(speed(), 0.0, float(def.brake) * 1.3 * delta)
		var uphill := float(ground.slope) * signf(along)
		if uphill > MAX_CLIMB:
			along = move_toward(along, -signf(along) * 3.0, 45.0 * delta)
		_steer(delta, along, 0.55 if hover else 0.0)
		_slide(along, float(def.grip), delta)
		vertical = clampf(-gap * (6.0 if hover and ledge <= 0.0 else 14.0), -9.0, 9.0) + planar.dot(Vector3(-ground.normal.x, 0.0, -ground.normal.z)) * 0.9
		_tilt = _tilt.lerp(ground.normal, 1.0 - exp(-9.0 * delta)).normalized()
	else:
		vertical = maxf(vertical - GRAVITY * delta, -45.0)
	_bank = lerpf(_bank, -input.x * 0.35 * clampf(speed() / top, 0.0, 1.0) if hover else 0.0, 1.0 - exp(-6.0 * delta))
	_advance(delta)


func _walk(delta: float) -> void:
	var ground := _probe(LEG_STEP + 0.2)
	var top := float(def.top)
	var wet := Water.surface(get_tree(), global_position + Vector3.UP * 3.0)
	if not is_nan(wet) and wet - LEG_WADE > float(ground.height):
		# It floats low in deep water, like the rovers, so nobody is stranded.
		ground = {"height": wet - LEG_WADE, "normal": Vector3.UP, "slope": 0.0}
		top = minf(top, 5.0)
	var gap := global_position.y - (float(ground.height) + _ledge(ground, LEG_STEP))
	var lifting := input.z > 0.0 and fuel > (0.25 if grounded else 0.0)
	var fell := -vertical
	var was_down := grounded
	grounded = gap < 0.35 and not lifting
	var along := _throttle(delta, top)
	if grounded:
		if not was_down and fell > STOMP_SPEED:
			_stomp(fell)
		fuel = minf(1.0, fuel + delta / 1.6)
		var uphill := float(ground.slope) * signf(along)
		if uphill > LEG_CLIMB:
			along = move_toward(along, -signf(along) * 2.0, 45.0 * delta)
		_steer(delta, along, 0.9)
		_slide(along, float(def.grip), delta)
		vertical = clampf(-gap * 14.0, -9.0, 9.0) + planar.dot(Vector3(-ground.normal.x, 0.0, -ground.normal.z)) * 0.9
	else:
		_steer(delta, along, 0.7)
		_slide(along, 1.5, delta)
		if lifting:
			fuel = maxf(0.0, fuel - delta / float(def.fuel))
			vertical = move_toward(maxf(vertical, -4.0), float(def.climb), 40.0 * delta)
		elif input.z < 0.0:
			vertical = move_toward(vertical, -30.0, 90.0 * delta)
		else:
			vertical = maxf(vertical - GRAVITY * delta, -30.0)
	_tilt = _tilt.lerp(Vector3.UP, 1.0 - exp(-9.0 * delta)).normalized()
	_bank = 0.0
	_advance(delta)


## Landing hard throws what stands near off its feet.
func _stomp(fell: float) -> void:
	if not multiplayer.is_server():
		return
	for enemy: Node3D in get_tree().get_nodes_in_group("enemy"):
		var off := enemy.global_position - global_position
		if off.length() < STOMP_REACH and enemy.has_method("server_receive_damage"):
			enemy.server_receive_damage(fell * 3.5 * (1.0 - 0.5 * off.length() / STOMP_REACH), driver())


func _fly(delta: float) -> void:
	var ground := _probe(1.2, CEILING + 60.0)
	var wet := Water.surface(get_tree(), global_position)
	if not is_nan(wet) and wet > float(ground.height):
		ground = {"height": wet, "normal": Vector3.UP, "slope": 0.0}
	var gap := global_position.y - (float(ground.height) + float(def.ride))
	# On a slope a wide hull touches down beside the middle first. That is landed too.
	var perched := gap >= 0.25 and gap < 2.0 and input.z <= 0.0 and planar.length() < 6.0 and _touches_floor()
	grounded = gap < 0.25 or perched
	var parked := grounded and input.z <= 0.0
	var along := move_toward(speed(), 0.0, 30.0 * delta) if parked else _throttle(delta, float(def.top))
	_steer(delta, along, 0.0 if parked else 0.85)
	_slide(along, 8.0 if parked else float(def.grip), delta)
	var climb := input.z * float(def.climb)
	if driver() == 0:
		climb = -4.0
	if gap > CEILING:
		climb = minf(climb, -2.0)
	# Settle softly, and rise over hills in the way.
	climb = maxf(climb, -gap * 5.0)
	var rise := _rise_ahead()
	if rise > 0.0:
		climb = maxf(climb, minf(rise * 2.0, 32.0))
	if perched:
		climb = -0.05
		vertical = climb
	vertical = move_toward(vertical, climb, (70.0 if gap < 1.0 or rise > 0.0 else 18.0) * delta)
	_tilt = _tilt.lerp(ground.normal if parked else Vector3.UP, 1.0 - exp(-5.0 * delta)).normalized()
	var fast := clampf(along / float(def.top), -1.0, 1.0)
	_bank = lerpf(_bank, 0.0 if parked else -input.x * (0.2 + 0.5 * absf(fast)), 1.0 - exp(-4.0 * delta))
	_advance(delta)


func _sail(delta: float) -> void:
	var wet := Water.surface(get_tree(), global_position)
	var ground := _probe(1.0)
	var line := (wet if not is_nan(wet) else -INF) - float(def.draft)
	if line < float(ground.height) + 0.05:
		# Aground: it can only be pushed slowly, which is enough to get back into the water.
		var gap := global_position.y - float(ground.height)
		grounded = gap < 0.3
		_steer(delta, 6.0, 0.5)
		planar = planar.lerp(heading() * input.y * 2.5, 1.0 - exp(-4.0 * delta))
		vertical = clampf(-gap * 10.0, -6.0, 6.0) if grounded else maxf(vertical - GRAVITY * delta, -30.0)
		_tilt = _tilt.lerp(ground.normal, 1.0 - exp(-5.0 * delta)).normalized()
	else:
		grounded = absf(global_position.y - line) < 0.4
		var along := _throttle(delta, float(def.top)) if grounded else speed()
		_steer(delta, along, 0.12)
		_slide(along, float(def.grip), delta)
		vertical = clampf((line - global_position.y) * 5.0, -8.0, 8.0) if global_position.y < line + 0.5 else maxf(vertical - GRAVITY * delta, -30.0)
		_tilt = _tilt.lerp(Vector3.UP, 1.0 - exp(-4.0 * delta)).normalized()
	_bank = lerpf(_bank, -input.x * 0.22 * clampf(speed() / float(def.top), 0.0, 1.0), 1.0 - exp(-4.0 * delta))
	_advance(delta)


func _dive(delta: float) -> void:
	var wet := Water.surface(get_tree(), global_position)
	var ground := _probe(1.5)
	if is_nan(wet) or wet - float(def.draft) < float(ground.height) + 0.05:
		_sail(delta)
		return
	var top_line := wet - float(def.draft)
	var gap := global_position.y - float(ground.height) - float(def.ride)
	grounded = true
	var along := _throttle(delta, float(def.top))
	_steer(delta, along, 0.6)
	_slide(along, float(def.grip), delta)
	var climb := input.z * float(def.climb)
	if driver() == 0:
		climb = 1.5
	climb = clampf(climb, -gap * 3.0, (top_line - global_position.y) * 3.0) if -gap * 3.0 < (top_line - global_position.y) * 3.0 else 0.0
	vertical = move_toward(vertical, climb, 9.0 * delta)
	_tilt = _tilt.lerp(Vector3.UP, 1.0 - exp(-4.0 * delta)).normalized()
	_bank = lerpf(_bank, -input.x * 0.18, 1.0 - exp(-3.0 * delta))
	_advance(delta)


func _advance(_delta: float) -> void:
	if _over_ground:
		_solid = global_position
	elif _solid.is_finite():
		var back := _solid - global_position
		planar = Vector3(back.x, 0.0, back.z).limit_length(1.0) * 9.0
		vertical = clampf(back.y, -4.0, 4.0)
	velocity = planar + Vector3.UP * vertical
	var face := heading()
	var side := face.cross(_tilt).normalized()
	var ahead := _tilt.cross(side).normalized()
	global_basis = Basis(side, _tilt, -ahead).rotated(ahead, -_bank).orthonormalized()
	move_and_slide()
	var deep := wide_ground(global_position) - DEEPEST - global_position.y
	if deep > 0.0:
		global_position.y += deep
		vertical = maxf(vertical, 0.0)
	if get_slide_collision_count() > 0:
		var real := get_real_velocity()
		# Being pushed out of a wall must not count as speed.
		planar = Vector3(real.x, 0.0, real.z).limit_length(maxf(planar.length(), 3.0))
		if vertical > 0.0 or not grounded:
			vertical = minf(real.y, maxf(vertical, 4.0))


## How much higher than the slope around it the ground is just ahead or below, such as the edge of a landing
## pad. A vehicle rises over anything lower than the limit.
func _ledge(ground: Dictionary, limit: float) -> float:
	if planar.length() < 1.5 or float(ground.height) == -INF:
		return 0.0
	var space := get_world_3d().direct_space_state
	var way := planar.normalized()
	var half: float = (def.body as Vector3).z * 0.5
	var normal: Vector3 = ground.normal
	var most := 0.0
	for ahead: float in [-half, 0.0, half + 0.3, half + planar.length() * 0.15, half + planar.length() * 0.3]:
		var off := way * ahead
		var level := float(ground.height) - (normal.x * off.x + normal.z * off.z) / maxf(normal.y, 0.3)
		var from := Vector3(global_position.x + off.x, level + limit, global_position.z + off.z)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * limit, 1, [get_rid()]))
		if not hit.is_empty() and (hit.normal as Vector3).y > 0.8:
			most = maxf(most, hit.position.y - level)
	return most if most > 0.12 else 0.0


## Height of the ground under a point of a wide world, whose hills are steep enough to drive into. -INF elsewhere.
func wide_ground(at: Vector3) -> float:
	var id := Galaxy.site_at(at)
	if id.is_empty() or not bool(Galaxy.SITES[id].get("wide", false)) or get_tree().current_scene == null:
		return -INF
	var sites: Variant = get_tree().current_scene.get("sites")
	var site: Node3D = sites.get(id) if sites is Dictionary else null
	if site == null:
		return -INF
	var middle := site.global_position
	return middle.y + float(site.height(at.x - middle.x, at.z - middle.z))


## Down, or as good as down: at rest on a slope that keeps one side of the hull up.
func landed() -> bool:
	if grounded:
		return true
	return velocity.length() < 1.5 and global_position.y - float(_probe(1.2, CEILING + 60.0).height) - float(def.ride) < 2.0


func _touches_floor() -> bool:
	for i in get_slide_collision_count():
		if get_slide_collision(i).get_normal().y > 0.6:
			return true
	return false


## How far a flyer must climb to clear the ground it is about to reach. Zero in open air.
func _rise_ahead() -> float:
	if planar.length() < 8.0:
		return 0.0
	var space := get_world_3d().direct_space_state
	var most := 0.0
	for seconds: float in [0.5, 1.1]:
		var at := global_position + planar * seconds
		var top := Vector3(at.x, global_position.y + 45.0, at.z)
		# Slopes that lean over, such as the underside of a floating island, must not pull a craft up into them.
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 3.0, Vector3(at.x, global_position.y + 3.0, at.z), 1, [get_rid()]))
		if not wall.is_empty() and wall.normal.y > 0.0:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 45.0, 1, [get_rid()]))
			if not hit.is_empty():
				most = maxf(most, hit.position.y + 4.0 - global_position.y)
	return most


## Ground height, normal and forward slope under the vehicle, from four rays near its corners.
func _probe(above: float, below: float = 60.0) -> Dictionary:
	var half := (def.body as Vector3) * 0.4
	var flat := Basis(Vector3.UP, yaw)
	var space := get_world_3d().direct_space_state
	var found: Array[Vector3] = []
	_over_ground = false
	for corner: Vector3 in [Vector3(-half.x, 0, -half.z), Vector3(half.x, 0, -half.z), Vector3(half.x, 0, half.z), Vector3(-half.x, 0, half.z)]:
		# Follow the tilt, so that a corner on a slope still starts above the ground there.
		var from := global_position + global_basis * corner
		from.y += above
		# Off the grid, because rays exactly on terrain mesh edges can slip through.
		from += Vector3(0.0041, 0.0, 0.0033)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (above + below), 1, [get_rid()]))
		if hit.is_empty() and str(def.domain) == Catalog.GROUND:
			# This corner is under the slope: look again from higher up, or the hull would fall after it.
			hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.UP * 5.0, from, 1, [get_rid()]))
		_over_ground = _over_ground or not hit.is_empty()
		found.append(hit.position if not hit.is_empty() else Vector3(from.x, global_position.y - below, from.z))
	var front := (found[0] + found[1]) * 0.5
	var back := (found[2] + found[3]) * 0.5
	var normal := (found[0] - found[2]).cross(found[1] - found[3]).normalized()
	if normal.y < 0.0:
		normal = -normal
	if normal.y < 0.5:
		normal = Vector3.UP
	var run := Vector2(front.x - back.x, front.z - back.z).length()
	return {
		"height": (front.y + back.y) * 0.5, "normal": normal,
		"slope": (front.y - back.y) / maxf(0.1, run),
	}


# --- damage ------------------------------------------------------------------------------------

func _crash_damage(before: Vector3) -> void:
	if get_slide_collision_count() == 0 or str(def.drive) == "legs":
		return
	var lost := before.length() - get_real_velocity().length()
	if before.length() > 12.0 and lost > 9.0 and Time.get_ticks_msec() >= _crash_msec:
		_crash_msec = Time.get_ticks_msec() + 800
		# Even a fast car survives three bad crashes.
		server_receive_damage(minf((lost - 9.0) * 2.5, float(def.hull) * 0.3), 0)


func _ram() -> void:
	var pace := planar.length()
	if pace < RAM_SPEED:
		return
	var half := (def.body as Vector3) * 0.5
	var inverse := global_transform.affine_inverse()
	var now := Time.get_ticks_msec()
	for enemy: Node3D in get_tree().get_nodes_in_group("enemy"):
		if now - int(_rammed.get(enemy.get_instance_id(), -9999)) < 700:
			continue
		var local := inverse * (enemy.global_position + Vector3.UP * 0.7)
		if absf(local.x) < half.x + 0.5 and absf(local.z) < half.z + 0.6 and local.y > -0.8 and local.y < half.y * 2.0 + 1.0:
			_rammed[enemy.get_instance_id()] = now
			if enemy.has_method("server_receive_damage"):
				enemy.server_receive_damage(pace * 4.0, driver())


## A closed or armored vehicle takes the hits meant for the people in it.
func takes_hit(amount: float) -> bool:
	if not (bool(def.get("closed", false)) or bool(def.get("armored", false))) or is_wrecked():
		return false
	server_receive_damage(amount, 0)
	return true


func server_receive_damage(amount: float, _source: int) -> void:
	if not multiplayer.is_server() or is_wrecked() or amount <= 0.0:
		return
	hull = maxf(0.0, hull - amount)
	if hull <= 0.0:
		Vehicles.server_wreck(self)
	else:
		Vehicles.server_sync(self)


# --- following the server ----------------------------------------------------------------------

func receive_state(sequence: int, at: Vector3, turn: Quaternion, server_yaw: float, motion: Vector3, wanted: Vector3) -> void:
	if driver() != 0 and driver() == multiplayer.get_unique_id():
		var past: Array = _history.get(sequence, [])
		if past.is_empty():
			return
		var gap: Vector3 = at - past[0]
		# After a short stall on this computer the server is ahead by the distance flown meanwhile. At speed that
		# is far, so catch up smoothly instead of jumping.
		if gap.length() > maxf(SNAP_M, velocity.length() * 0.6):
			global_position += gap
			_debt = Vector3.ZERO
			planar = Vector3(motion.x, 0.0, motion.z)
			_history.clear()
			return
		var gain := 0.12
		_debt += gap * gain
		_yaw_debt += wrapf(server_yaw - float(past[1]), -PI, PI) * gain
		for key: int in _history:
			_history[key][0] += gap * gain
			_history[key][1] += wrapf(server_yaw - float(past[1]), -PI, PI) * gain
		return
	input = wanted
	_net_pos = at
	_net_quat = turn
	_net_vel = motion
	_net_age = 0.0
	if not _net_have or global_position.distance_to(at) > 12.0:
		global_transform = Transform3D(Basis(turn), at)
		_net_have = true


func _follow_server(delta: float) -> void:
	if not _net_have:
		return
	_net_age += delta
	var ahead := _net_pos + _net_vel * minf(_net_age, 0.25)
	global_position = (global_position + _net_vel * delta).lerp(ahead, 1.0 - exp(-10.0 * delta))
	global_basis = Basis(global_basis.get_rotation_quaternion().slerp(_net_quat, 1.0 - exp(-12.0 * delta)))
	var before := yaw
	yaw = global_basis.get_euler().y
	velocity = _net_vel
	planar = Vector3(_net_vel.x, 0.0, _net_vel.z)
	vertical = _net_vel.y
	if str(def.drive) == "legs":
		grounded = global_position.y - float(_probe(LEG_STEP).height) < 0.9
	if seat_of(multiplayer.get_unique_id()) > 0:
		Vehicles.turn_camera(wrapf(yaw - before, -PI, PI))
