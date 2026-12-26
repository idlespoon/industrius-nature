extends SceneTree

## The server of tools/play_ore_run.sh: sets the player down beside the pads of Saffra and says where they are.

func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	call_deferred("_run")


func _run() -> void:
	while current_scene == null or not current_scene.has_node("Spawner"):
		await create_timer(0.5).timeout
	var site: Node3D = current_scene.sites.saffra
	var me: Node3D
	while me == null:
		await create_timer(0.5).timeout
		for node: Node3D in get_nodes_in_group("player"):
			if root.multiplayer.get_peers().has(node.owner_peer_id) and not str(node.character_id).is_empty():
				me = node
	await create_timer(3.0).timeout
	root.get_node("Fleet").move_player(me, site.position + Vector3(0, site.height(0, -60) + 0.2, -60), 0.0)
	print("PLAY set down beside the pads")
	while is_instance_valid(me) and root.multiplayer.get_peers().has(me.owner_peer_id):
		await create_timer(5.0).timeout
		if is_instance_valid(me):
			var at := me.global_position - site.position
			print("PLAY at %s, %.2f m over the ground, corrections %d" % [at.snappedf(0.1), at.y - site.height(at.x, at.z), me._diag_corr_count])
	quit()
