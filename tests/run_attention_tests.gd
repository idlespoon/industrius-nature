extends SceneTree

## Characters turn to players who come close, and to the one who talks to them first.

const Attention = preload("res://scenes/npc/attention.gd")

var _bad := 0


class Somebody extends Node3D:
	var talking: Node

	func talks_to(npc: Node) -> bool:
		return npc == talking


func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)


func _initialize() -> void:
	_run.call_deferred()


func _somebody(at: Vector3) -> Somebody:
	var one := Somebody.new()
	one.add_to_group("player")
	root.add_child(one)
	one.global_position = at
	return one


## Radians between where a body or head looks and a point.
func _off(front: Vector3, from: Vector3, at: Vector3) -> float:
	var way := at - from
	return absf(wrapf(atan2(-front.x, -front.z) - atan2(-way.x, -way.z), -PI, PI))


func _run() -> void:
	await process_frame
	Attention.force = true
	# A ship that is turned, with somebody aboard.
	var ship := Node3D.new()
	root.add_child(ship)
	ship.rotation.y = 1.0
	var npc: Node3D = load("res://scenes/places/resident.gd").new()
	npc.npc_id = "tester"
	npc.display_name = "Tester"
	npc.look = "res://assets/scifi_runtime/worlds/people/F_Casual.gltf"
	ship.add_child(npc)
	npc.show_model()
	var visual: Node3D = npc.get_node("Visual")
	var skeleton: Skeleton3D = visual.find_children("*", "Skeleton3D", true, false).front()
	_check(npc.has_node("Attention"), "every resident pays attention")
	await create_timer(0.4).timeout
	var rest := visual.global_basis.z
	var back := npc.global_position + rest.normalized() * 3.0
	var first := _somebody(back)
	await create_timer(0.3).timeout
	_check(_off(-visual.global_basis.z, npc.global_position, back) > 0.7, "a character turns smoothly")
	await create_timer(3.0).timeout
	_check(_off(-visual.global_basis.z, npc.global_position, back) < 0.5, "a character turns to somebody close (%.2f)" % _off(-visual.global_basis.z, npc.global_position, back))
	# The nose of the head points the same way. The clip moves it a little.
	if skeleton != null:
		_check(npc.get_node("Attention")._neck != null, "the head turns too")
	var talker := _somebody(npc.global_position + visual.global_basis.x * 3.1)
	await create_timer(1.0).timeout
	_check(npc.get_node("Attention").target == first, "the nearest comes first")
	talker.talking = npc
	await create_timer(3.0).timeout
	_check(npc.get_node("Attention").target == talker and _off(-visual.global_basis.z, npc.global_position, talker.global_position) < 0.5, "and whoever talks comes before the nearest")
	first.free()
	talker.free()
	await create_timer(5.5).timeout
	_check(visual.global_basis.z.angle_to(rest) < 0.1 and npc.get_node("Attention")._neck == null, "afterwards the character looks where it did before (%.2f)" % visual.global_basis.z.angle_to(rest))
	var walker := _somebody(npc.global_position + Vector3(6.5, 0, 0))
	await create_timer(1.0).timeout
	_check(npc.get_node("Attention").target == null, "somebody who stands farther away is left alone")
	for i in 20:
		walker.position.z += 0.12
		await create_timer(0.03).timeout
	_check(npc.get_node("Attention").target == walker, "but one who walks by is noticed")
	walker.position.y += 9.0
	await create_timer(4.0).timeout
	_check(npc.get_node("Attention").target == null, "and nobody looks through the ceiling")
	npc.get_node("Attention").turns_body = false
	walker.position = npc.global_position + rest.normalized().rotated(Vector3.UP, PI * 0.72) * 2.0
	await create_timer(2.5).timeout
	_check(visual.global_basis.z.angle_to(rest) < 0.15 and absf(npc.get_node("Attention")._neck.yaw) > 0.5, "somebody who sits turns only the head")
	print("OK" if _bad == 0 else "FAIL %d" % _bad)
	quit(_bad)
