extends "res://tests/steps_server.gd"

## The server for tools/arms/watch.sh. Gives the first player a blade and measures how long each dodge protects them.

var _safe := {}


func _process(delta: float) -> bool:
	for p in get_nodes_in_group("player"):
		if p._health == null:
			continue
		if str(p.character_id) == "alpha" and not p.has_meta("armed") and get_nodes_in_group("player").size() > 1:
			p.set_meta("armed", true)
			_arm(p)
		var id: int = p.get_instance_id()
		if p._kit._trigger != p.get_meta("down", false):
			p.set_meta("down", p._kit._trigger)
			print("STEPS server: button %s at %d ms, %.0f fps" % ["down" if p._kit._trigger else "up", Time.get_ticks_msec(), Engine.get_frames_per_second()])
		if p._motion.invulnerable():
			_safe[id] = float(_safe.get(id, 0.0)) + delta
		elif _safe.has(id):
			print("STEPS a dodge protected %s for %.2f s, number %d, at %d ms" % [p.character_id, _safe[id], p._motion._act_count, Time.get_ticks_msec()])
			_safe.erase(id)
	return super(delta)


func _arm(p: Node) -> void:
	await create_timer(1.0).timeout
	var item: ItemInstance = Items.catalog().make_instance("arc_blade_azure", 1)
	p.inventory.add_or_stack(item)
	p.equipped_uid = item.uid
	for node in get_nodes_in_group("resource_node"):
		node.remove_from_group("resource_node") # next to one, a blade gathers and does not swing
	p._push_stats()
	print("STEPS armed: %s" % p._equipped_def().id)
