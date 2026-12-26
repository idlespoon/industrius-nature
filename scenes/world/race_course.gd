extends Node3D

## A timed course for vehicles. Drive through the first gate to start, then through each lit gate in turn.
## The server keeps the time and pays the reward. Every computer needs the same node with the same name.
## Records live in Vehicles.records and are saved with the world.

const Catalog = preload("res://game/vehicle_catalog.gd")
const Look = preload("res://scenes/vehicles/vehicle_look.gd")
const RaceHud = preload("res://scenes/world/race_hud.gd")
const MEDALS: Array[String] = ["", "bronze", "silver", "gold"]
const REWARDS: Array[Array] = [[20, 10], [60, 50], [90, 90], [140, 150]] # XP and credits, by medal
const REPEAT_REWARD: Array[int] = [15, 10]

## Half the width of the strip along a ground course that has to stay open.
const TRACK := 6.0

@export var course_id := "course"
@export var title := "Course"
## "ground", "sky" or "water". Other vehicles pass through without starting it.
@export var domain := "ground"
## Only this drive may enter, such as "sub". Empty allows every vehicle of the domain.
@export var drive := ""
@export var gates: Array[Vector3] = []
@export var reach := 9.0
## Seconds for gold, silver and bronze.
@export var pars: Array[float] = [60.0, 75.0, 100.0]

var _runs := {} # server: peer -> {next, from, vehicle}
var _leaving := {} # server: who just finished and still has to leave the first gate
var _rings: Array[Node3D] = []
var _paints: Array[StandardMaterial3D] = []
var _next := 0
var _hud: CanvasLayer
var _sign: Label3D
var _beam: MeshInstance3D


func _ready() -> void:
	add_to_group("race_course")
	if DisplayServer.get_name() != "headless":
		_draw_gates()
		_show_gates(0)


func medal_for(seconds: float) -> int:
	for i in pars.size():
		if seconds <= pars[i]:
			return pars.size() - i
	return 0


func allows(vehicle: Node3D) -> bool:
	return str(vehicle.def.domain) == domain and (drive.is_empty() or str(vehicle.def.drive) == drive)


## The title of the ground course that something this wide would stand on, or nothing. For rules about where
## players may build.
static func blocked_by(tree: SceneTree, at: Vector3, radius: float) -> String:
	for course: Node3D in tree.get_nodes_in_group("race_course"):
		if course.domain == "ground" and course.on_track(at, radius):
			return course.title
	return ""


func on_track(at: Vector3, radius: float) -> bool:
	var local := to_local(at)
	if absf(local.y) > 60.0 + absf(gates[0].y):
		return false
	var spot := Vector2(local.x, local.z)
	for i in gates.size():
		var a := Vector2(gates[i].x, gates[i].z)
		var b := a if i == 0 else Vector2(gates[i - 1].x, gates[i - 1].z)
		if spot.distance_to(a) < reach + radius or spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, a, b)) < TRACK + radius:
			return true
	return false


# --- server ------------------------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if not multiplayer.is_server() or gates.size() < 2:
		return
	var racing := {}
	for vehicle: Node3D in Vehicles.all():
		var peer: int = vehicle.driver()
		if peer == 0 or not allows(vehicle):
			continue
		racing[peer] = true
		_follow(peer, vehicle)
	for peer: int in _leaving.keys():
		if not racing.has(peer):
			_leaving.erase(peer)
	for peer: int in _runs.keys():
		if not racing.has(peer):
			_runs.erase(peer)
			_tell(peer, "stopped", [])


func _follow(peer: int, vehicle: Node3D) -> void:
	var at := to_local(vehicle.global_position + Vector3.UP * float(vehicle.def.clear))
	var now := Time.get_ticks_msec()
	# Many courses end where they start. Without this the finish would start the next run at once.
	if _leaving.has(peer):
		if at.distance_to(gates[0]) < reach * 1.6:
			return
		_leaving.erase(peer)
	if at.distance_to(gates[0]) < reach and (not _runs.has(peer) or int(_runs[peer].next) == 1):
		# The clock starts on leaving the first gate.
		var fresh := not _runs.has(peer)
		_runs[peer] = {"next": 1, "from": now, "vehicle": vehicle.vehicle_id}
		if fresh:
			_tell(peer, "progress", [1, 0.0])
		return
	if not _runs.has(peer):
		return
	var run: Dictionary = _runs[peer]
	var seconds := (now - int(run.from)) / 1000.0
	if int(run.vehicle) != int(vehicle.vehicle_id) or seconds > pars[-1] * 4.0:
		_runs.erase(peer)
		_tell(peer, "stopped", [])
		return
	if at.distance_to(gates[int(run.next)]) > reach:
		return
	run.next = int(run.next) + 1
	if int(run.next) < gates.size():
		_tell(peer, "progress", [run.next, seconds])
		return
	_runs.erase(peer)
	_leaving[peer] = true
	_finish(peer, seconds)


func _finish(peer: int, seconds: float) -> void:
	var player := Vehicles.player_of(peer)
	if player == null:
		return
	var medal := medal_for(seconds)
	var table: Dictionary = Vehicles.records.get_or_add(course_id, {})
	var who := str(player.get("character_id"))
	var mine: Dictionary = table.get(who, {})
	var had := int(mine.get("medal", -1))
	var best := minf(seconds, float(mine.get("time", INF)))
	table[who] = {"time": best, "medal": maxi(medal, had), "name": str(player.get("display_name"))}
	var pay: Array = REWARDS[medal] if medal > had else REPEAT_REWARD
	player.server_add_xp(int(pay[0]))
	Economy.add_credits(peer, int(pay[1]))
	player._push_credits()
	if Persist:
		Persist.mark_peer_dirty(peer)
		Persist.mark_world_dirty()
	Vehicles.race_finished.emit(peer, course_id, medal, seconds)
	var leader: Dictionary = {}
	for entry: Dictionary in table.values():
		if leader.is_empty() or float(entry.time) < float(leader.time):
			leader = entry
	_tell(peer, "finished", [seconds, medal, best, float(leader.time), str(leader.name), pay])


func _tell(peer: int, method: String, args: Array) -> void:
	if multiplayer.get_peers().has(peer):
		callv("rpc_id", [peer, method] + args)
	elif peer == multiplayer.get_unique_id():
		callv(method, args)


# --- driver ------------------------------------------------------------------------------------

@rpc("authority", "reliable", "call_remote")
func progress(next: int, seconds: float) -> void:
	if not is_instance_valid(_hud) and DisplayServer.get_name() != "headless":
		Vehicles.jobs.race_started()
		_hud = RaceHud.new()
		add_child(_hud)
		# The sign would cover the clock and the result.
		_sign.hide()
		_hud.tree_exited.connect(func() -> void: if is_instance_valid(_sign): _sign.show())
	if is_instance_valid(_hud):
		_hud.follow(self, next, seconds)
	_next = next
	_show_gates(next)
	AudioHooks.play_ui("click")


@rpc("authority", "reliable", "call_remote")
func stopped() -> void:
	_next = 0
	_show_gates(0)
	if is_instance_valid(_hud):
		_hud.queue_free()


@rpc("authority", "reliable", "call_remote")
func finished(seconds: float, medal: int, best: float, record: float, holder: String, pay: Array) -> void:
	_next = 0
	_show_gates(0)
	if is_instance_valid(_hud):
		_hud.finish(title, seconds, MEDALS[medal], best, record, holder, pay)
	AudioHooks.play_ui("level_up")


func next_gate() -> Vector3:
	return to_global(gates[clampi(_next, 0, gates.size() - 1)])


func _draw_gates() -> void:
	for i in gates.size():
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.outer_radius = reach
		torus.inner_radius = reach - 0.45
		torus.rings = 32
		torus.ring_segments = 6
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		torus.material = paint
		ring.mesh = torus
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var before := gates[maxi(0, i - 1)]
		var after := gates[mini(gates.size() - 1, i + 1)]
		var way := after - before
		way.y = 0.0
		way = way.normalized() if way.length() > 0.1 else Vector3.FORWARD
		# A torus lies flat, so its axis is turned to point along the course.
		ring.basis = Basis(way.cross(Vector3.UP), way, Vector3.UP).orthonormalized()
		ring.position = gates[i]
		add_child(ring)
		_rings.append(ring)
		_paints.append(paint)
	var sign := Label3D.new()
	sign.text = "%s\nDrive through to start" % title.to_upper()
	sign.font_size = 64
	sign.pixel_size = 0.02
	sign.outline_size = 14
	sign.modulate = Look.GLOW[domain]
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = gates[0] + Vector3.UP * (reach + 1.8)
	sign.visibility_range_end = 160.0
	add_child(sign)
	_sign = sign
	if domain == "ground":
		# Players may build beside a track. A beam over the next gate shows above any house.
		_beam = MeshInstance3D.new()
		var pole := CylinderMesh.new()
		pole.top_radius = 0.25
		pole.bottom_radius = 0.6
		pole.height = 60.0
		pole.radial_segments = 8
		_beam.mesh = pole
		var light := StandardMaterial3D.new()
		light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		light.albedo_color = Color(1.0, 0.75, 0.25, 0.4)
		_beam.material_override = light
		_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_beam)


## Before a run only the first gate shows. During a run, the next one is bright and the one after it is faint.
func _show_gates(next: int) -> void:
	if _beam:
		_beam.visible = next > 0
		_beam.position = gates[next] + Vector3.UP * 30.0
	for i in _rings.size():
		_rings[i].visible = i == next or (next > 0 and i == next + 1)
		var color: Color = Color(1.0, 0.75, 0.25) if i == next and next > 0 else Look.GLOW[domain]
		color.a = 0.95 if i == next else 0.3
		_paints[i].albedo_color = color
