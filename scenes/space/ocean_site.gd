extends Node3D

## Tidewater as a landing site: the ocean world with two starship pads on its main island.

const Galaxy = preload("res://game/galaxy.gd")
const PlanetSite = preload("res://scenes/space/planet_site.gd")

var site_id := ""


func setup(id: String) -> void:
	site_id = id
	name = "Site_" + id
	position = Galaxy.SITES[id].at


static func pad_spot(pad: int) -> Vector3:
	return Vector3(-10.5 if pad == 0 else 10.5, 4, 0)


func height(x: float, z: float) -> float:
	return get_node("Zone").shape(Vector2(x, z))


func _ready() -> void:
	var zone: Node3D = load("res://scenes/world/tidewater/tidewater_zone.tscn").instantiate()
	zone.name = "Zone"
	add_child(zone)
	PlanetSite.add_places(self, site_id)
	load("res://scenes/origins/plot_site.gd").add_to(self, site_id, self)


func show_art() -> void:
	pass
