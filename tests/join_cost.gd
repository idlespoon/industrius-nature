extends SceneTree

## Where the standstill while joining comes from: builds the galaxy the way a client does and times each part.
## Run: godot --path . --resolution 640x360 -s res://tests/join_cost.gd


func _initialize() -> void:
	for i in 5:
		await process_frame
	var began := Time.get_ticks_msec()
	var packed: PackedScene = load("res://scenes/world/galaxy.tscn")
	print("read the scene %d ms" % (Time.get_ticks_msec() - began))
	began = Time.get_ticks_msec()
	var world: Node = packed.instantiate()
	print("instantiate %d ms" % (Time.get_ticks_msec() - began))
	var last := [Time.get_ticks_usec()]
	var costs := []
	var sums := {}
	var counts := {}
	node_added.connect(func(node: Node) -> void:
		var now := Time.get_ticks_usec()
		var parts := str(node.get_path()).trim_prefix("/root/Galaxy/").split("/")
		var area := "/".join(parts.slice(0, 2 if parts[0].begins_with("Site_") or parts[0] == "QuestPlaces" else 1)) if not parts[0].begins_with("@") else "unnamed"
		sums[area] = int(sums.get(area, 0)) + now - int(last[0])
		counts[area] = int(counts.get(area, 0)) + 1
		if now - int(last[0]) > 40000:
			costs.append([(now - int(last[0])) / 1000, str(node.get_path())])
		last[0] = now)
	began = Time.get_ticks_msec()
	root.add_child(world)
	print("add to the tree %d ms" % (Time.get_ticks_msec() - began))
	for frame in 8:
		began = Time.get_ticks_msec()
		await process_frame
		print("frame %d: %d ms" % [frame, Time.get_ticks_msec() - began])
	costs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for row: Array in costs.slice(0, 8):
		print("%5d ms before %s" % row)
	var areas := sums.keys()
	areas.sort_custom(func(a: String, b: String) -> bool: return sums[a] > sums[b])
	for area: String in areas.slice(0, 26):
		print("%6d ms, %5d nodes in %s" % [sums[area] / 1000, counts[area], area])
	quit()
