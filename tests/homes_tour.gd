extends "res://tests/space_tour.gd"

## Takes pictures of the worlds that classes begin on: the way in, the yard from above, the teacher, a drill and the
## places of the first mission. SERVER=homes_server SCRIPT=homes_tour LIMIT=280 tests/tour.sh <port> homes vanguard,survivor
## An empty third argument takes all of them.

const Data = preload("res://game/quests/origins.gd")
const Homes = preload("res://game/class_homes.gd")
const Galaxy = preload("res://game/galaxy.gd")
## Other places worth a picture: [name, x, z, from where, how high]
const MORE := {
	"vanguard": [["shaft", Vector2(-76, 47), Vector2(-58, 45), 2.6], ["shaft_high", Vector2(-74, 47), Vector2(-56, 58), 9.0]],
	"survivor": [["nest", Vector2(-60, 78), Vector2(-51, 66), 3.4], ["radio", Vector2(-38, 51), Vector2(-36, 55.5), 2.0]],
	"ghost": [["strongbox", Vector2(-74, 66), Vector2(-64, 69), 2.4], ["wall", Vector2(-42, 66), Vector2(-42, 52), 2.2]],
	"scout": [["glass", Vector2(-24, 47), Vector2(-28.5, 41.5), 1.9], ["course", Vector2(-57, 2), Vector2(-33, 34), 3.0]],
	"luminar": [["ice", Vector2(-52, -33), Vector2(-44, -18), 3.2], ["bell", Vector2(-61.6, -33), Vector2(-54, -31), 2.0]],
	"umbral": [["lanterns", Vector2(-40, 78), Vector2(-40, 62), 3.0], ["heart", Vector2(-28, 58), Vector2(-31, 46), 2.0]],
	"medic": [["patient", Vector2(-7, 62), Vector2(-3.5, 59), 2.0], ["shed", Vector2(-57, 22), Vector2(-50, 28), 2.4]],
	"builder": [["pump", Vector2(-35, 98), Vector2(-24, 95), 2.6], ["gantry", Vector2(28, 61), Vector2(14, 61), 2.2]],
}

var eye: Camera3D
var _count := 0


func _run() -> void:
	OS.set_environment("TOUR_ALL", OS.get_environment("TOUR"))
	OS.set_environment("TOUR", "homes")
	await super()


func _send(class_id: String, at: Vector3, yaw: float) -> void:
	_count += 1
	var file := FileAccess.open(out + "/go.txt", FileAccess.WRITE)
	file.store_string("%s %f %f %f %f %d;" % [class_id, at.x, at.y, at.z, yaw, _count])
	file.close()


func _ground(site: String, at: Vector2) -> Vector3:
	var base: Vector3 = Galaxy.SITES[site].at
	var from := base + Vector3(at.x, 30, at.y)
	var hit := root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 60, 0), 1))
	return hit.position if not hit.is_empty() else base + Vector3(at.x, 0, at.y)


func _picture(label: String, from: Vector3, to: Vector3, seconds := 1.2) -> void:
	eye.global_position = from
	eye.look_at(to)
	eye.current = true
	for layer: CanvasLayer in root.find_children("*", "CanvasLayer", true, false): # the world alone
		if layer.visible:
			layer.visible = false
			layer.set_meta("hidden_by_tour", true)
	await wait(seconds)
	await shot(label)


func part_homes() -> void:
	eye = Camera3D.new()
	eye.fov = 70.0
	eye.far = 6000.0
	root.add_child(eye)
	var wanted := OS.get_environment("TOUR_ALL")
	for class_id: String in Homes.HOMES:
		if not wanted.is_empty() and not class_id in wanted.split(","):
			continue
		var yard: Dictionary = Data.YARDS[class_id]
		var site := str(yard.site)
		var gate: Vector2 = yard.gate
		var at: Vector2 = yard.at
		var ahead := (at - gate).normalized()
		var start := at - ahead * (float(yard.radius) + 7.0)
		var stand := _ground(site, start) + Vector3(0, 0.3, 0)
		_send(class_id, stand, atan2(-ahead.x, -ahead.y))
		note(await until(func() -> bool: return me.global_position.distance_to(stand) < 4.0 and me.class_id == class_id, 20.0), "%s stands in front of the yard" % class_id)
		if current_scene.sites.has(site):
			current_scene.sites[site].show_art()
		me.get_node("CameraRig/SpringArm3D/Camera3D").current = true
		look(atan2(-ahead.x, -ahead.y), -0.1)
		await wait(5.0)
		await shot(class_id + "_1_arriving")
		var middle: Vector3 = (root.get_node("Journal").origins.yards[class_id].at as Node3D).global_position
		var side := Vector3(-ahead.y, 0, ahead.x)
		var way := Vector3(ahead.x, 0, ahead.y)
		me.visible = false
		await _picture(class_id + "_2_gate", middle - way * (float(yard.radius) + 5.0) + Vector3(0, 2.3, 0), middle + Vector3(0, 1.6, 0), 2.0)
		await _picture(class_id + "_3_above", middle - way * 17.0 + side * 9.0 + Vector3(0, 12.0, 0), middle)
		for npc: Node3D in get_nodes_in_group("town_npc"):
			if str(npc.get("npc_id")) == str(yard.trainer):
				var front: Vector3 = npc.global_basis.z.normalized()
				await _picture(class_id + "_4_teacher", npc.global_position - front * 2.6 + Vector3(0, 1.55, 0), npc.global_position + Vector3(0, 1.25, 0))
		await _picture(class_id + "_5_light", middle - way * 1.5 + side * 2.5 + Vector3(0, 1.8, 0), middle + way * 6.0 + Vector3(0, 1.0, 0))
		for more: Array in MORE.get(class_id, []):
			await _picture("%s_6_%s" % [class_id, more[0]], _ground(site, more[2]) + Vector3(0, more[3], 0), _ground(site, more[1]) + Vector3(0, 1.0, 0), 2.6)
		me.visible = true
		for layer: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):
			if layer.has_meta("hidden_by_tour"):
				layer.visible = true
