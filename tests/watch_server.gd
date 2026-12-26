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
		if p._motion.invulnerable():
			_safe[id] = float(_safe.get(id, 0.0)) + delta
		elif _safe.has(id):
			print("STEPS a dodge protected %s for %.2f s" % [p.character_id, _safe[id]])
			_safe.erase(id)
	return super(delta)


func _arm(p: Node) -> void:
	await create_timer(1.0).timeout
	var item: Variant = p.inventory.add("arc_blade_azure", 1)
	for uid: String in p.inventory.items.keys():
		if p.inventory.get_item(uid).def_id == "arc_blade_azure":
			p.equipped_uid = uid
	p._push_stats()
	print("STEPS armed: %s %s" % [p.held_def, item])
