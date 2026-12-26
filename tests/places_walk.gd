extends "res://tests/space_tour.gd"

## A client that walks the hand-made places with a real server: through every door and back, up to every
## person and cache, and along the routes below. Run it with tests/places_walk.sh <port> <site>.

## Routes a player will take, as x,z spots from the middle of the site.
const ROUTES := {
	"cinder": [["pads to the camp", 2.0, Vector2(-15, 12), [Vector2(-15, 2), Vector2(-4, 4), Vector2(0, -8)]],
		["to the mass driver", 0.0, Vector2(20, -48), [Vector2(30, -57), Vector2(33, -61)], 1.5],
		["array road", 0.0, Vector2(50, 10), [Vector2(61, 9), Vector2(70, -8)], 1.5],
		["array to the hatch", 0.0, Vector2(68, 30), [Vector2(70, 40), Vector2(76, 40)], 1.5],
		["through the split star", 0.0, Vector2(-5, 50), [Vector2(-4, 58), Vector2(4, 70), Vector2(4, 86), Vector2(4, 101)], 1.2],
		["first lander", 0.0, Vector2(-54, 30), [Vector2(-62, 47), Vector2(-66, 54)], 1.5]],
	"rustfall": [["pads to the square", 0.0, Vector2(-15, 12), [Vector2(0, 11), Vector2(0, -16), Vector2(-4, -20), Vector2(-4, -36), Vector2(0, -40), Vector2(0, -70)]],
		["up the ramp into the Dawn", 0.0, Vector2(0, -74), [Vector2(-0.4, -78), Vector2(-3.2, -98), Vector2(-9, -98.8), Vector2(-20, -97.4), Vector2(-31, -97)]],
		["through the hold", 0.0, Vector2(-0.4, -78), [Vector2(-3, -97), Vector2(4, -105.5), Vector2(9, -103), Vector2(20, -103.6), Vector2(30.5, -104.8)]],
		["west gate to the vault", 0.0, Vector2(-13, -42), [Vector2(-30, -41), Vector2(-36, -29)]],
		["up to Worm Ridge", 0.0, Vector2(46, 18), [Vector2(46, 44), Vector2(47, 62), Vector2(57, 76), Vector2(60, 84)], 1.5],
		["to the buried ship", 0.0, Vector2(-4, 50), [Vector2(-8, 66), Vector2(-20, 80), Vector2(-22, 83)], 1.5]],
	"frosthollow": [["pads to the hearth", 0.0, Vector2(-15, 12), [Vector2(0, 11), Vector2(0, -12), Vector2(-7.5, -17), Vector2(-10.8, -30), Vector2(-15, -30)]],
		["round the five crystals", 0.0, Vector2(66, -51), [Vector2(74, -56), Vector2(98, -48), Vector2(108, -76), Vector2(82, -96), Vector2(60, -80), Vector2(74, -56)], 2.0],
		["to the warm pools", 0.0, Vector2(48, 20), [Vector2(50, 46), Vector2(54, 58), Vector2(62, 68)], 1.5],
		["up to the shard", 0.0, Vector2(84, -54), [Vector2(84, -60), Vector2(84, -70)]],
		["through the greenhouse", 0.0, Vector2(13, -57), [Vector2(-13, -57)]],
		["to the drill lift", 0.0, Vector2(-54, 44), [Vector2(-66, 50), Vector2(-74, 55)], 1.5]],
	"nocturne": [["up Halflight Street", 0.0, Vector2(-15, 12), [Vector2(0, 6), Vector2(0, -20), Vector2(0, -56), Vector2(0, -90), Vector2(0, -95)]],
		["behind the market", 0.0, Vector2(4, -39), [Vector2(27, -39), Vector2(27, -58), Vector2(27.6, -66), Vector2(34, -72)]],
		["over the roofs", 0.0, Vector3(-19, 34, -51), [Vector2(-11, -54), Vector2(8, -54), Vector2(12, -54), Vector2(23.5, -54), Vector2(31, -54), Vector2(36, -53)]],
		["up the Stacks", 0.0, Vector2(-14, 83), [Vector2(-17.9, 82.9), Vector2(-18, 75.2), Vector2(-20.7, 74.6), Vector2(-20.7, 73.4), Vector2(-11.5, 73.4), Vector2(-10, 76), Vector2(-10, 84.5), Vector2(-8, 86), Vector2(-16, 86), Vector2(-16, 88), Vector2(7.5, 88), Vector2(8, 86.2), Vector2(16, 86), Vector2(18.5, 86)], 0.7],
		["into Noon Park", 0.0, Vector2(50, 0), [Vector2(56, 14), Vector2(63, 19), Vector2(76, 25), Vector2(80, 32)]],
		["to the Drowned Blocks", 0.0, Vector2(-44, -39), [Vector2(-60, -39), Vector2(-74, -39)]],
		["into the yard", 0.0, Vector2(52, 60), [Vector2(62, 78), Vector2(72, 80)], 1.5]],
	"zephyr": [["through the village to the edge", 0.0, Vector2(-15, 12), [Vector2(0, 6), Vector2(0, -7), Vector2(-9, -20), Vector2(0, -36), Vector2(0, -54), Vector2(0, -76), Vector2(0, -82)]],
		["to the gate in the Underland", 0.0, Vector2(44, 92), [Vector2(52, 98), Vector2(63.6, 100)], 1.2],
		["into the liner", 0.0, Vector2(12, 116), [Vector2(4, 112)], 1.2]],
	"meridian": [["along the row and the dock", 0.0, Vector2(-15, 12), [Vector2(-20, 3), Vector2(-28, -0.5), Vector2(-15, 4), Vector2(0, 4), Vector2(0, -12), Vector2(0, 4), Vector2(32, 5), Vector2(45, 4), Vector2(45.6, -1.0)]]],
	"glowmire": [["up into the trees and down the back", 0.0, Vector2(-15, 12), [Vector2(0, 10), Vector2(0, -8), Vector2(0, -24), Vector2(5, -26.5), Vector2(14, -18), Vector2(5.6, -26.8), Vector2(5.4, -37), Vector2(0, -41), Vector2(0, -58)], 1.0],
		["up the root to the high stone", 0.0, Vector2(52, 12), [Vector2(63.7, 9.4), Vector2(65.7, 5.5), Vector2(69.0, 2.7), Vector2(73.2, 1.4), Vector2(77.5, 2.0), Vector2(81.2, 4.2), Vector2(83.7, 7.8), Vector2(84.6, 12.1), Vector2(83.7, 16.3), Vector2(81.1, 19.9), Vector2(77.4, 22.1), Vector2(73.0, 22.6), Vector2(68.9, 21.3), Vector2(65.6, 18.4), Vector2(63.7, 14.5), Vector2(63.9, 10.2), Vector2(68.1, 8.0), Vector2(71.3, 7.8), Vector2(73, 13)], 1.2],
		["into the choir", 0.0, Vector2(1, 50), [Vector2(3, 60), Vector2(4, 72)], 1.2],
		["up to the relay", 0.0, Vector2(-56, -56), [Vector2(-62, -62), Vector2(-68, -67.5), Vector2(-79, -76.4)]],
		["the boardwalk", 0.0, Vector2(18, -74), [Vector2(17.6, -80), Vector2(17, -86), Vector2(20, -94), Vector2(26, -100), Vector2(24, -108)]]],
}


## In at the outpost gate, through its three buildings and out again.
const OUTPOST: Array[Vector2] = [Vector2(0.6, 97), Vector2(-0.5, 88), Vector2(-6, 84.5), Vector2(-11, 83.8), Vector2(-17, 83.6), Vector2(-20, 80), Vector2(-20, 76.2), Vector2(-20, 74), Vector2(-20, 77.8), Vector2(-17, 78.8), Vector2(-11, 78.8), Vector2(0, 82), Vector2(6, 86.1), Vector2(11, 86.1), Vector2(12.6, 87.5), Vector2(13.6, 86.1), Vector2(12, 86.1), Vector2(6, 86.1), Vector2(3, 78), Vector2(6, 69), Vector2(14, 68)]
## Things to walk against from four sides: name, middle, where to start, and how near a player may get.
const BLOCKS := {
	"industria": [["dome", Vector2(-46, 104), 16.0, 6.5], ["big base", Vector2(-46.5, 80), 9.5, 4.0], ["long house", Vector2(-24, 106), 8.0, 2.0], ["round house", Vector2(-10, 112), 7.0, 3.0],
		["hangar", Vector2(49, 84), 13.0, 5.0], ["dish", Vector2(27.5, 93.7), 6.0, 1.5], ["small dome", Vector2(38, 66), 5.4, 3.0], ["rover", Vector2(-8.6, 67.6), 6.0, 1.2], ["water dish", Vector2(-27.6, 66.5), 4.5, 0.4]],
	"cinder": [["west home", Vector2(-15, -31), 8.5, 4.5], ["east home", Vector2(15, -30), 8.5, 4.5], ["greenhouse", Vector2(28, -29), 8.5, 4.5], ["round house", Vector2(-26.5, -30), 6.0, 2.6],
		["rover", Vector2(-31, 4), 5.5, 1.2], ["boulder", Vector2(42.3, 63.9), 5.5, 1.0], ["boulder 2", Vector2(45.3, 73.7), 5.5, 1.0], ["boulder 3", Vector2(-10, 69.9), 5.0, 0.7]],
}


func _against_things() -> void:
	near_enough = 0.3
	for spec: Array in BLOCKS.get(site, []):
		if OS.has_environment("ONLY") and not str(spec[0]) in OS.get_environment("ONLY").split(","):
			continue
		for i in 4:
			var way := Vector2.from_angle(TAU * i / 4.0 + 0.2)
			var from: Vector2 = spec[1] + way * float(spec[2])
			if not await _stroll_to(_spot(from.x, from.y)):
				print("at no room to start against ", spec[0], " side ", i)
				continue
			await wait(0.6)
			var goal := base + Vector3(spec[1].x, 0, spec[1].y)
			var nearest := [INF]
			await until(func() -> bool:
				var away := goal - me.global_position
				away.y = 0
				nearest[0] = minf(nearest[0], away.length())
				look(atan2(-away.x, -away.z))
				Input.action_press("move_forward")
				if OS.has_environment("TRACE") and Engine.get_process_frames() % 30 == 0:
					print("at ", (me.global_position - base).snapped(Vector3.ONE * 0.01))
				return away.length() < 0.4, 2.2 + float(spec[2]) * 0.25)
			Input.action_release("move_forward")
			note(nearest[0] >= float(spec[3]), "%s from side %d: stopped %.1f m from the middle, began at %.1f, now at %s" % [spec[0], i, nearest[0], spec[2], me.global_position - base])




func note(ok: bool, text: String) -> void:
	super(ok, "%s  [%.1f s]" % [text, Time.get_ticks_msec() * 0.001])


func _walk(goals: Array) -> bool:
	for goal: Vector3 in goals:
		var arrived := func() -> bool:
			var away := goal - me.global_position
			away.y = 0
			look(atan2(-away.x, -away.z))
			Input.action_press("move_forward")
			return away.length() < near_enough # a slow computer steps over anything smaller
		var there := await until(arrived, 14.0)
		Input.action_release("move_forward")
		await wait(0.15)
		if not there:
			note(false, "could not walk to %s, stuck at %s" % [goal - base, me.global_position - base])
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = SphereShape3D.new()
			query.shape.radius = 1.6
			query.transform.origin = me.global_position + Vector3(0, 1.7, 0)
			for hit in me.get_world_3d().direct_space_state.intersect_shape(query, 16):
				if hit.collider != me:
					print("at touching ", hit.collider.get_path(), " shape ", hit.shape, " ", (hit.collider.global_position - base).snapped(Vector3.ONE * 0.1))
			return false
		print("at ", (goal - base).snapped(Vector3.ONE * 0.1), " %.1f s" % (Time.get_ticks_msec() * 0.001))
	return true


var near_enough := 0.9
var site := ""
var base := Vector3.ZERO


func _stroll_to(to: Vector3) -> bool:
	var file := FileAccess.open(OS.get_environment("WALK_OUT") + "/part.txt", FileAccess.WRITE)
	file.store_string("%f,%f,%f" % [to.x, to.y, to.z])
	file.close()
	DirAccess.rename_absolute(OS.get_environment("WALK_OUT") + "/part.txt", OS.get_environment("WALK_OUT") + "/goto.txt")
	return await until(func() -> bool: return me.global_position.distance_to(to) < 2.5, 6.0)


func _spot(x: float, z: float) -> Vector3:
	if site == "industria":
		return Vector3(x, current_scene.get_node("Terrain3D").data.get_height(Vector3(x, 0, z)) + 0.4, z)
	return base + Vector3(x, current_scene.sites[site].height(x, z) + 0.3, z)


func part_places() -> void:
	site = OS.get_environment("WALK_SITE")
	var part := OS.get_environment("WALK_PART")
	if site != "industria":
		note(await until(func() -> bool: return current_scene.sites.has(site) and (not fleet.Galaxy.is_wild(site) or current_scene.sites[site].built), 20.0), "the world is there")
	base = fleet.Galaxy.SITES[site].at if site != "industria" else Vector3.ZERO
	if part == "solid":
		await _stroll_to(_spot(0, 12))
		await wait(2.0)
		if site == "industria":
			note(await _stroll_to(_spot(OUTPOST[0].x, OUTPOST[0].y)) and await _walk(OUTPOST.map(func(p: Vector2) -> Vector3: return Vector3(p.x, 0, p.y))), "walked through the workshop, the store and the shelter")
		await _against_things()
		return
	var places: Node3D = current_scene.sites[site].get_node("Places")
	await _stroll_to(_spot(0, 12))
	await wait(2.0)
	if part == "winds":
		await _ride_winds(places)
		return
	if part == "air":
		await _breathe_bad_air()
		return
	if part == "day":
		await _watch_day(places)
		return
	for route: Array in (ROUTES.get(site, []) if part in ["", "routes"] else []):
		if not str(route[0]).begins_with(OS.get_environment("WALK_ROUTE")):
			continue
		mode_walked += 1
		near_enough = route[4] if route.size() > 4 else 0.9
		note(await _stroll_to(base + route[2] + Vector3(0, 0.3, 0) if route[2] is Vector3 else _spot(route[2].x, route[2].y)), "%s: at the start" % route[0])
		note(await _walk(route[3].map(func(p: Vector2) -> Vector3: return base + Vector3(p.x, 0, p.y))), "%s: walked" % route[0])
	for door in places.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.is_in_group("passage") and (part != "doors" or str(n.name).begins_with(OS.get_environment("WALK_ROUTE")))) if part in ["", "doors"] else []:
		var out_spot: Vector3 = places.to_global(door.to)
		# The way to this door starts where its partner lets people out.
		var near: Node3D = null
		for other in get_nodes_in_group("passage"):
			if other != door and places.is_ancestor_of(other) and places.to_global(other.to).distance_to(door.global_position) < 14.0:
				near = other
		if near == null:
			note(false, "%s has a partner" % door.name)
			continue
		await _stroll_to(places.to_global(near.to))
		await wait(0.4)
		note(door.can_reach(me.global_position) or await _walk_near(door), "%s: walked to it" % door.name)
		door.request_interact.rpc_id(1)
		note(await until(func() -> bool: return me.global_position.distance_to(out_spot) < 2.5, 4.0), "%s: went through" % door.name)
		await wait(1.0)
		note(absf(me.global_position.y - out_spot.y) < 1.5, "%s: stands on the other side" % door.name)
		await shot("%s_%s" % [site, door.name])
	for person in places.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.is_in_group("town_npc")) if part in ["", "people"] else []:
		await _stroll_to(person.global_position + person.global_basis.z * -1.9 + Vector3(0, 0.3, 0))
		await wait(0.5)
		var way: Vector3 = person.global_position - me.global_position
		look(atan2(-way.x, -way.z))
		note(person.can_reach(me.global_position), "%s: close enough to talk" % person.name)
		person.request_interact.rpc_id(1)
		await wait(0.6)
		await shot("%s_talk_%s" % [site, person.name])
		Input.action_press("ui_cancel")
		await wait(0.1)
		Input.action_release("ui_cancel")
		for panel in root.find_children("*", "Control", true, false):
			if panel.has_method("close_dialogue"):
				panel.close_dialogue()
	note(me.global_position.y > -70.0, "never fell out of the world")
	if mode_walked == 0 and OS.has_environment("WALK_ROUTE"):
		note(false, "a route is called " + OS.get_environment("WALK_ROUTE"))
	var lamp: DirectionalLight3D = root.find_children("Sun", "DirectionalLight3D", true, false).front()
	print("light at the end: hour %.1f, sun or moon %.2f, " % [load("res://scenes/places/day.gd").hour(), lamp.light_energy], Engine.get_frames_per_second(), " frames a second")
	if OS.has_environment("WALK_PICTURE"):
		root.get_texture().get_image().save_jpg(OS.get_environment("WALK_PICTURE"), 0.9)


func _walk_near(node: Node3D) -> bool:
	var close := func() -> bool:
		var way := node.global_position - me.global_position
		look(atan2(-way.x, -way.z))
		Input.action_press("move_forward")
		return node.can_reach(me.global_position)
	var there := await until(close, 10.0)
	Input.action_release("move_forward")
	return there


var _last_frame := 0
var mode_walked := 0
var _gone_at := 0
var _next_note := 0
var _next_trace := 0


## Says where the game stood still for more than half a second.
func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec()
	if me != null and now - _last_frame > 500 and _last_frame > 0:
		print("at a halt of ", now - _last_frame, " ms (work ", roundi(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0), " physics ", roundi(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0), " video MB ", roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), " pipelines ", Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH), ")", " ms near ", (me.global_position - base).snapped(Vector3.ONE * 0.1), "  %.1f s" % (now * 0.001))
	if _gone_at == 0 and _last_frame > 0 and me != null and (root.multiplayer.multiplayer_peer == null or root.multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED):
		_gone_at = now
		print("at the moment the server went away: %.1f s" % (now * 0.001))
	var net: MultiplayerPeer = root.multiplayer.multiplayer_peer
	if net is ENetMultiplayerPeer and me != null and now > _next_note:
		_next_note = now + 2000
		var line: ENetPacketPeer = net.get_peer(1)
		var spawner := root.find_children("*", "", true, false).filter(func(node: Node) -> bool: return "_quiet_sec" in node)
		print("at link: rtt %s loss %s quiet %s  %.1f s" % [line.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) if line else -1.0, line.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS) if line else -1.0, spawner[0]._quiet_sec if spawner else -9.0, now * 0.001])
	if me != null and OS.get_environment("WALK_TRACE") != "" and now > _next_trace:
		_next_trace = now + 400
		var near := []
		for foe in get_nodes_in_group("enemy"):
			if foe.global_position.distance_to(me.global_position) < 14.0:
				near.append("%s %.1f m %s" % [foe.get("kind_id"), foe.global_position.distance_to(me.global_position), foe.get("state")])
		print("at trace ", (me.global_position - base).snapped(Vector3.ONE * 0.1), " health ", me._health.current if me.get("_health") != null else -1, " ", near, " %.1f s" % (now * 0.001))
	_last_frame = now
	return false


func _finalize() -> void:
	print("at the end: '%s'  %.1f s" % [(root.get_node("Session").last_fail_reason if root != null else ""), Time.get_ticks_msec() * 0.001])


## Stands in one place while a whole day goes by at DAY_SPEED times its pace, and writes down what can be seen of it.
## The clock is the game's own; only its speed is set from here. WALK_SPOT is "x,z,yaw".
func _watch_day(places: Node3D) -> void:
	var day: GDScript = load("res://scenes/places/day.gd")
	var life: Node3D = null
	for node in places.get_children():
		if node.get_script() != null and node.get_script().resource_path.ends_with("life.gd"):
			life = node
	note(life != null, "the life of the site is there")
	var spot := OS.get_environment("WALK_SPOT").split_floats(",")
	await _stroll_to(_spot(spot[0], spot[1]))
	var sun: DirectionalLight3D = root.find_children("Sun", "DirectionalLight3D", true, false).front()
	var speed := float(OS.get_environment("DAY_SPEED"))
	var began := Time.get_ticks_msec()
	var next := 0.0
	var dim := 1.0
	var out := {}
	while true:
		look(deg_to_rad(spot[2]))
		var gone := (Time.get_ticks_msec() - began) * 0.001 * speed
		if gone > day.LENGTH * 1.25:
			break
		OS.set_environment("DAY_HOUR", str(day.hour_at(gone + day.LENGTH * 0.4)))
		if gone >= next:
			next += day.LENGTH / 32.0
			var hour: float = day.hour()
			var picture := root.get_texture().get_image()
			picture.save_jpg("%s/day_%02d.jpg" % [OS.get_environment("WALK_OUT"), roundi(gone / (day.LENGTH / 32.0))], 0.85)
			var small: Image = picture.get_region(Rect2i(250, 330, 400, 60)) # the ground ahead, between the panels
			small.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
			var seen: int = life._people.filter(func(one: Dictionary) -> bool: return one.node.visible).size()
			var late: int = life._people.filter(func(one: Dictionary) -> bool: return one.late and one.home).size()
			dim = minf(dim, small.get_pixel(0, 0).get_luminance())
			out[late] = true
			print("day: hour %.1f sun or moon %.2f ground %.3f people drawn %d of %d, gone home %d, %d frames a second" % [hour, sun.light_energy, small.get_pixel(0, 0).get_luminance(), seen, life._people.size(), late, Engine.get_frames_per_second()])
		await process_frame
	note(dim > 0.03, "the ground can always be seen (darkest %.3f)" % dim)
	note(out.size() > 1, "some people went home and came back (%s at home at different hours)" % [out.keys()])


## Zephyr: from the foot of a wind to an isle, as a player would: up, then arms open toward the middle of the isle.
func _ride_winds(places: Node3D) -> void:
	for ride: Array in [["Porch", places.HARP], ["Porch", places.ORCHARD], ["Mill", places.MILLS], ["East", places.REST], ["Rest", places.NEEDLE], ["Falls", places.FALLS], ["Harp", places.HOLD], ["Home", Vector3(20, 0, 50)], ["Return", Vector3(40, 0, 40)]]:
		var wind: Node3D = places.get_node("Wind_" + ride[0])
		var goal: Vector3 = base + ride[1]
		await _stroll_to(wind.global_position + Vector3(0.5, 0.5, 0.5))
		var began := Time.get_ticks_msec()
		var top: float = wind.global_position.y + float(wind.get_meta("top"))
		var up := await until(func() -> bool: return me.global_position.y > top - 4.5, 15.0)
		note(up, "%s: carried up to %.1f in %.1f s" % [ride[0], me.global_position.y, (Time.get_ticks_msec() - began) / 1000.0])
		Input.action_press("jump")
		Input.action_press("sprint")
		var there := await until(func() -> bool:
			var away := goal - me.global_position
			away.y = 0
			look(atan2(-away.x, -away.z))
			if away.length() > 5.0:
				Input.action_press("move_forward")
			else:
				Input.action_release("move_forward")
			return me.is_on_floor() and me.global_position.y > goal.y - 1.0 and away.length() < 24.0, 22.0)
		for key in ["jump", "sprint", "move_forward"]:
			Input.action_release(key)
		note(there, "%s: glided to %s, came down at %s" % [ride[0], ride[1], (me.global_position - base).snapped(Vector3.ONE * 0.1)])
		await wait(0.5)


## A world with heat, cold or bad air: the suit takes strain in the open, then its wearer is hurt, and a shelter mends it.
func _breathe_bad_air() -> void:
	var hazards: GDScript = load("res://game/hazards.gd")
	var mine := root.multiplayer.get_unique_id()
	var strain := func() -> float: return float(fleet.wilds.strain.get(mine, 0.0))
	await _stroll_to(_spot(0, 30))
	var there: Dictionary = hazards.at(self, me.global_position)
	note(not there.is_empty(), "the air is bad here: %s" % there)
	await wait(4.0)
	note(strain.call() > 0.01, "the suit takes strain first: %.3f" % strain.call())
	var whole: float = me._health.current
	var text := FileAccess.open(OS.get_environment("WALK_OUT") + "/strain.txt", FileAccess.WRITE)
	text.store_string("0.97")
	text.close()
	note(await until(func() -> bool: return strain.call() >= 1.0, 15.0), "the suit gives out")
	var began := Time.get_ticks_msec()
	var before: float = me._health.current
	note(before > whole - 8.0, "no harm before that: %.0f of %.0f" % [before, whole])
	await wait(5.0)
	var rate: float = (before - me._health.current) / ((Time.get_ticks_msec() - began) * 0.001)
	note(rate > 1.0 and rate < 6.0, "then %.1f health a second is lost" % rate)
	var shelters := get_nodes_in_group("shelter").filter(func(node: Node3D) -> bool: return fleet.Galaxy.site_at(node.global_position) == site)
	note(shelters.size() >= 2, "%d shelters" % shelters.size())
	if shelters.is_empty():
		return
	await _stroll_to(shelters[0].global_position + Vector3(0, 0.4, 0))
	note(hazards.at(self, me.global_position).is_empty(), "the shelter keeps it out")
	note(await until(func() -> bool: return strain.call() <= 0.01, 18.0), "the suit recovers there")
