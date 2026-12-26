extends SceneTree

## A world saved while there still were races loads, and is saved again without them.
## Run: godot --headless --path . -s res://tests/run_old_save_tests.gd

class OldStore extends "res://net/persistence/persist_store.gd":
	var state := {}

	func get_document(collection: String, _id: String) -> Dictionary:
		return state if collection == "world" else {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var persist := root.get_node("Persist")
	var vehicles := root.get_node("Vehicles")
	var world: Node3D = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	for _i in 60:
		await physics_frame
	var old := {"races": {"tidewater_harbor_run": {"alpha": {"time": 41.2, "medal": 2, "name": "Alpha"}}}, "garage": {"alpha": ["coupe"]}}
	var store = persist._store
	persist._store = OldStore.new()
	persist._store.state = old
	persist._booted = true
	persist.load_world_into_scene(world)
	var again: Dictionary = persist.capture_world_blob(world)
	persist._booted = false
	persist._store = store
	var kept: bool = vehicles.owned.get("alpha", []) == ["coupe"]
	print("  %s a world with race records loads, with its garage" % ("ok  " if kept else "FAIL"))
	var none := get_nodes_in_group("race_course").is_empty()
	print("  %s no race is left in the galaxy" % ("ok  " if none else "FAIL"))
	var dropped: bool = not again.has("races") and again.garage.has("alpha")
	print("  %s and is saved again without the records" % ("ok  " if dropped else "FAIL"))
	var fine := kept and none and dropped
	print("OK" if fine else "FAIL")
	quit(0 if fine else 1)
