extends SceneTree

## The player of tools/play_far.sh: stands where they are put and tells how much the picture of themselves shakes
## (the distance the body jumps between frames without moving), then leaves.


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	call_deferred("_run")


func _run() -> void:
	var vehicles := root.get_node("Vehicles")
	var me: Node3D = null
	while me == null:
		await create_timer(0.3).timeout
		if root.multiplayer.multiplayer_peer != null and root.multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			me = vehicles.player_of(root.multiplayer.get_unique_id())
	await create_timer(float(OS.get_environment("FAR_STAY"))).timeout
	var site: Node3D = current_scene.sites.saffra
	var worst := 0.0
	var before := me.global_position
	for _i in 120:
		await physics_frame
		worst = maxf(worst, me.global_position.distance_to(before))
		before = me.global_position
	var at := me.global_position - site.position
	print("FAR the player sees themselves at %s, %.2f m over the ground, tile here %s, moves %.4f m at most in a step while standing" % [at, at.y - site.height(at.x, at.z), site.has_ground(at), worst])
	quit()
