extends SceneTree

## An uncharted world may close at any moment while it is still being made, without an error, and open again whole.
## Usage: godot --headless --path . -s tests/run_wild_close_tests.gd

const SITE := "vesper_w0"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	change_scene_to_file("res://scenes/world/galaxy.tscn")
	for i in 20:
		await process_frame
	var world: Node3D = current_scene
	var fleet := root.get_node("Fleet")
	fleet.world = world
	var closed := 0
	for frames in [0, 1, 2, 5, 9, 16, 28, 45, 70, 100]:
		fleet.wilds.open(SITE)
		for i in frames:
			await process_frame
		if world.sites.has(SITE) and not world.sites[SITE].built:
			closed += 1
		fleet.wilds._close(fleet.wilds.open_worlds.find_key(SITE))
		for i in 4:
			await process_frame
	# The whole game world may go as well while a world is being made.
	fleet.wilds.open("kestrel_w0")
	await process_frame
	var lone: Node3D = load("res://scenes/space/planet_site.gd").new()
	lone.setup("kestrel_w0")
	root.add_child(lone)
	await process_frame
	lone.queue_free() # as when the scene changes
	for i in 4:
		await process_frame
	fleet.wilds._close(fleet.wilds.open_worlds.find_key("kestrel_w0"))
	fleet.wilds.open(SITE)
	var stop := Time.get_ticks_msec() + 30000
	while not world.sites[SITE].built and Time.get_ticks_msec() < stop:
		await process_frame
	var good: bool = closed >= 4 and world.sites[SITE].built
	print("%s run_wild_close_tests closed_early=%d whole=%s" % ["OK" if good else "FAIL", closed, world.sites[SITE].built])
	quit(0 if good else 1)
