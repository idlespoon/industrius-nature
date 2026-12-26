extends Node3D

## Where a plot stands: which world, and how high the ground is there.

const Galaxy = preload("res://game/galaxy.gd")
const Plot = preload("res://scenes/origins/plot.gd")

var site_id := ""
var ground: Node ## Something with height(x, z), or the valley's Terrain3D.


static func add_to(host: Node3D, id: String, on_ground: Node) -> void:
	var here: Node3D = load("res://scenes/origins/plot_site.gd").new()
	here.name = "Plot_" + id
	here.site_id = id
	here.ground = on_ground
	host.add_child(here)
	var plot := Plot.new()
	plot.name = "Plot"
	here.add_child(plot)


func height(x: float, z: float) -> float:
	if ground == null:
		return 0.0
	if ground.has_method("height"):
		return ground.height(x, z)
	var high: float = ground.get("data").get_height(Vector3(x, 0, z))
	return high if is_finite(high) else 0.0


## Trees, rocks and ore that stand where the plot keeps clear give way. The same on the server and on clients.
static func make_room(world: Node, plot_site: Node3D) -> void:
	var marks: Array[Node3D] = []
	for mark in world.get_tree().get_nodes_in_group("keep_clear"):
		if mark is Node3D and plot_site.is_ancestor_of(mark):
			marks.append(mark)
	for host in ["Trees", "NorthTrees", "Rocks", "Resources"]:
		var parent := world.get_node_or_null(host)
		if parent == null:
			continue
		for child in parent.get_children():
			if child is Node3D and marks.any(func(mark: Node3D) -> bool:
				return Vector2(mark.global_position.x - child.global_position.x, mark.global_position.z - child.global_position.z).length() < float(mark.get_meta("radius"))):
				child.free()
