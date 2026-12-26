extends SceneTree
func _initialize() -> void:
	await process_frame
	var t := Time.get_ticks_msec()
	var valley = load("res://scenes/world/valley.tscn")
	print("load valley ", Time.get_ticks_msec() - t); t = Time.get_ticks_msec()
	var v = valley.instantiate()
	print("inst valley ", Time.get_ticks_msec() - t); t = Time.get_ticks_msec()
	root.add_child(v)
	print("add valley ", Time.get_ticks_msec() - t); t = Time.get_ticks_msec()
	for id in ["cinder", "rustfall", "frosthollow", "glowmire", "nocturne"]:
		var p = load("res://scenes/space/planet_site.gd").new()
		p.setup(id)
		print("setup ", id, " ", Time.get_ticks_msec() - t); t = Time.get_ticks_msec()
		if false: pass
		print("ground ", Time.get_ticks_msec() - t); t = Time.get_ticks_msec()
		root.add_child(p)
		print("add ", Time.get_ticks_msec() - t); t = Time.get_ticks_msec()
	var s = load("res://scenes/space/station_site.gd").new()
	s.setup("meridian")
	root.add_child(s)
	print("station ", Time.get_ticks_msec() - t); t = Time.get_ticks_msec()
	quit()
