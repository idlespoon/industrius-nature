extends Node3D

## Controlled 0.1.1b.R1 movement course. Does not replace the play world.

const MapBuilder = preload("res://scenes/world/map_builder.gd")


func _ready() -> void:
	var host := Node3D.new()
	host.name = "Course"
	add_child(host)
	host.add_child(MapBuilder.slope_model("Ramp", "res://art/world/building/stairs-open.glb", Vector3(4, 0, 0), Vector3(2.4, 1.2, 3.2)))
	host.add_child(MapBuilder.slope_model("Stairs", "res://art/world/building/stairs-open.glb", Vector3(-4, 0, 0), Vector3(1.8, 1.2, 2.6)))
	host.add_child(MapBuilder.solid_model("Platform", "res://art/world/building/floor.glb", Vector3(0, 1.2, -4), Vector3(4.0, 0.2, 3.0), 2.0))
	host.add_child(MapBuilder.doorway_model("Doorway", "res://art/world/factory/structure-doorway.glb", Vector3(0, 0, 4), Vector3(3.2, 3.2, 0.35)))
	host.add_child(MapBuilder.solid_model("WallL", "res://art/world/factory/structure-wall.glb", Vector3(-2.6, 0, 4), Vector3(2.0, 3.2, 0.35), 2.0))
	host.add_child(MapBuilder.solid_model("WallR", "res://art/world/factory/structure-wall.glb", Vector3(2.6, 0, 4), Vector3(2.0, 3.2, 0.35), 2.0))
	if Session.mode == "server":
		var err := Session.start_server()
		if err != OK:
			Session.write_report("FAIL listen %s" % error_string(err))
			get_tree().quit(1)
			return
		var perr := Persist.boot_server()
		if perr != OK:
			Session.write_report("FAIL persist %s" % error_string(perr))
			get_tree().quit(1)
			return
		Session.write_report("LISTENING")
		return
	if multiplayer.multiplayer_peer != null and not multiplayer.is_server():
		if Session.playtest_join:
			$Spawner.request_join.rpc_id(1, Session.protocol, Session.display_name, Session.credential, Session.discriminator)
		else:
			var cid := Session.character_id if not Session.character_id.is_empty() else ""
			var token := Session.dev_token if not Session.dev_token.is_empty() else ""
			$Spawner.request_spawn.rpc_id(1, cid, token)
