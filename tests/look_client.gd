extends SceneTree

## WATCH=1 CLIENT=look_client tools/arms/steps.sh: a player who does not look like the usual one takes a pistol and then an
## axe in the hand. The second player prints what they see of it (lines with WATCH and "looks").


func _initialize() -> void:
	var session := root.get_node("Session")
	session.model_id = "regular_female"
	session.skin_id = "light"
	session.hair_id = "female_bob"
	change_scene_to_file("res://scenes/boot/boot.tscn")
	var me: Node = null
	while me == null:
		await create_timer(0.2).timeout
		for node in get_nodes_in_group("player"):
			if node.is_local_owner():
				me = node
	await create_timer(14.0).timeout
	for slot in [1, 2]:
		me.request_equip.rpc_id(1, me.hotbar[slot])
		await create_timer(4.0).timeout
	print("STEPS the player has %s, %s, %s and holds %s" % [me.model_id, me.skin_id, me.hair_id, me.held_def])
	quit()
