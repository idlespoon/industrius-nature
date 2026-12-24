extends "res://tests/run_terrain_hill_walk.gd"

## The same server and two-client check for the outpost: walks from the arrival point through the
## workshop, its office and the store to the building field, then builds a foundation there.
## Run: godot --headless --path . --script res://tests/run_outpost_walk.gd

const SPOTS := {
	"Production/Furnace": 3.2, "Production/Workbench": 3.2, "Production/Fabricator": 3.2, "Production/GeneratorProject": 3.2,
	"SupplyCrate": 3.0, "ShippingContainer": 5.0, "BankVault": 3.2, "Settlement/OutpostProject": 3.4,
	"Settlement/ProjectCrate": 3.0, "TownNpcs/Mara": 3.2, "TownNpcs/Bram": 3.2, "TownNpcs/Iris": 3.2,
}


func _initialize() -> void:
	port = "7843"
	world_name = "outpost"
	scene_path = "res://scenes/world/outpost.tscn"
	standing = ["Trees", "Rocks", "Summit", "Outpost", "Production", "SupplyCrate", "ShippingContainer", "BankVault", "Settlement", "TownNpcs", "Resources", "Enemies"]
	checked = Rect2i(-54, -54, 110, 168)
	end_height = -0.05
	super()


func _run() -> void:
	await _check_reachable()
	super()


## Someone standing upright must be able to get within reach of everything that can be used.
func _check_reachable() -> void:
	var world: Node = load(scene_path).instantiate()
	var spawner := world.get_node("Spawner")
	var fallback := Vector3(0, 0.15, 105)
	_check(spawner._sanitize_spawn_origin(Vector3(-20, 0.1, 80), fallback) == Vector3(-20, 0.1, 80), "a position saved in the workshop is kept")
	_check(spawner._sanitize_spawn_origin(Vector3(0, -30, 80), fallback) == fallback, "a position under the world falls back to the spawn point")
	world.set_script(null)
	root.add_child(world)
	for _i in 3:
		await physics_frame
	var body := CapsuleShape3D.new()
	body.radius = 0.35
	body.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = 1
	var space := root.world_3d.direct_space_state
	var targets := SPOTS.duplicate()
	for node in world.get_node("Resources").get_children():
		targets["Resources/%s" % node.name] = node.max_range
	for path: String in targets:
		var target := world.get_node(path) as Node3D
		var free := 0
		for step in 16:
			var from := target.global_position + Vector3(0, 0, float(targets[path]) * 0.7).rotated(Vector3.UP, TAU * step / 16.0)
			var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.6, from + Vector3.DOWN * 3.0, 1))
			if ground.is_empty():
				continue
			query.transform.origin = ground.position + Vector3.UP * 1.05
			if space.intersect_shape(query, 1).is_empty():
				free += 1
		_check(free >= 3, "%s can be reached (%d of 16 spots free)" % [path, free])
	var worst := 0.0
	for x in range(-33, 34):
		for z in range(60, 109):
			worst = maxf(worst, absf(world.get_node("Terrain3D").data.get_height(Vector3(x, 0, z))))
	_check(worst < 0.01, "outpost ground is level at 0 for player building (worst %.3f m)" % worst)
	_check(world.get_node("Settlement/OutpostProject").in_zone(Vector3(16, 0.1, 68)), "building field counts towards the settlement project")
	world.free()


func _judge(walk: Dictionary, watch: Dictionary) -> void:
	super(walk, watch)
	for pair in [["walker", walk], ["watcher", watch]]:
		_check(int(pair[1].get("buildings", 0)) == 1, "%s sees the new foundation" % pair[0])
