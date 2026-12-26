extends SceneTree

## What the server's time goes to when nothing happens: stops the scripts of one kind after the other and measures
## how much shorter a step gets. The kinds take turns, so another program on the computer disturbs all alike.
##   godot --headless --fixed-fps 60 --path . -s tests/server_cost.gd -- --server --port 8398 --world galaxy --persist-dir <folder>

const TURNS := 5
const STEPS := 12


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	_run()


func _run() -> void:
	while current_scene == null or not current_scene.has_node("Spawner"):
		await process_frame
	for _i in int(OS.get_environment("SETTLE")) if OS.has_environment("SETTLE") else 600:
		await process_frame
	var kinds := {}
	for node: Node in root.find_children("*", "", true, false):
		if not (node.is_processing() or node.is_physics_processing() or node.is_processing_internal() or node.is_physics_processing_internal()):
			continue
		var script := node.get_script() as Script
		var kind := script.resource_path.get_file() if script != null else node.get_class()
		kinds.get_or_add(kind, []).append(node)
	var times := {}
	var order: Array = kinds.keys()
	for turn in TURNS:
		for kind: String in order + ["(all running)"]:
			var before := []
			for node: Node in kinds.get(kind, []):
				if is_instance_valid(node):
					before.append([node, node.process_mode])
					node.process_mode = Node.PROCESS_MODE_DISABLED
			for i in STEPS:
				var began := Time.get_ticks_usec()
				await process_frame
				if i > 1:
					times.get_or_add(kind, []).append((Time.get_ticks_usec() - began) * 0.001)
			for one: Array in before:
				if is_instance_valid(one[0]):
					one[0].process_mode = one[1]
	var middle := {}
	for kind: String in times:
		var list: Array = times[kind]
		list.sort()
		middle[kind] = list[list.size() / 2]
	order.sort_custom(func(a: String, b: String) -> bool: return middle[a] < middle[b])
	print("COST a step takes %.1f ms, %d nodes, %d moving bodies, %d pairs" % [middle["(all running)"], Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)])
	for kind: String in order.slice(0, 16):
		print("COST without %-28s %6.1f ms  (%d of them)" % [kind, middle[kind], kinds[kind].size()])
	quit()
