extends SceneTree

## Pictures of the cockpit without a server: quick to look at while changing it. Needs a window: only with the turn
## from tests/turn.sh. Pictures go to tests/results/cockpit. SYSTEM=kestrel picks where the ship is.

const VIEWS := {
	"door": [Vector3(0.6, 2.0, -7.2), Vector3(-0.8, 1.2, -13.0), 70.0],
	"seat": [Vector3(1.5, 1.7, -10.9), Vector3(0, 0.95, -12.6), 50.0],
	"seat_front": [Vector3(-1.05, 1.5, -13.7), Vector3(0, 0.95, -12.6), 60.0],
	"map": [Vector3(-1.9, 1.95, -8.9), Vector3(-3.6, 1.2, -10.4), 55.0],
	"map_near": [Vector3(-2.7, 1.75, -9.5), Vector3(-3.6, 1.25, -10.4), 55.0],
	"helm": [Vector3(0, 1.8, -12.95), Vector3(0, 1.5, -16.0), 75.0],
}


func _initialize() -> void:
	var out := ProjectSettings.globalize_path("res://tests/results/cockpit/")
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	var fleet := root.get_node("Fleet")
	var system := OS.get_environment("SYSTEM") if OS.has_environment("SYSTEM") else "halcyon"
	var data: Dictionary = {
		"slot": 0, "owner": "a", "name": "Wayfarer", "hull_id": "wayfarer", "system": system, "site": "", "pad": 0, "last_site": "",
		"mode": "flying", "timer": 0.0, "target": "", "course": "", "pos": Vector3(-6000, 1500, -22000), "rot": Quaternion(Vector3.UP, 0.5),
		"speed": 0.0, "throttle": 0.0, "stick": Vector3.ZERO, "spin": Vector3.ZERO, "boost": false, "firing": false, "input_msec": 0,
		"pilot": 0, "fuel": 80.0, "locked": false, "flown": true, "upgrades": {}, "cargo": {}, "hulls": ["wayfarer"], "paint": 0, "trim": 0, "logs": [], "crew": {},
	}
	data["hp"] = fleet.max_hp(data)
	data["shield"] = fleet.max_shield(data)
	fleet.ships[0] = data
	var world := Node3D.new()
	root.add_child(world)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color(0.004, 0.005, 0.01)
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.66, 0.76, 0.9)
	air.environment.ambient_light_energy = 0.95
	air.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	air.environment.glow_enabled = true
	world.add_child(air)
	var ship: Node3D = load("res://scenes/space/ship_interior.gd").new()
	ship.setup(0, "wayfarer", fleet.hull_spec(data))
	world.add_child(ship)
	ship.set_art_visible(true)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.near = 0.03
	cam.make_current()
	for view: String in VIEWS:
		cam.fov = VIEWS[view][2]
		cam.position = VIEWS[view][0]
		cam.look_at(VIEWS[view][1])
		for i in 25:
			await process_frame
		root.get_texture().get_image().save_png(out + system + "_" + view + ".png")
	fleet.ships.clear()
	quit()
