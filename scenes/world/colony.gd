extends RefCounted

## Dresses the home valley as a frontier colony: new models stand where the old ones were, inside the
## same collision boxes, so nothing changes for walking, saves or the server. Art only.

const Art = preload("res://game/art.gd")
const Models = preload("res://game/world_models.gd")
const ESS := "res://assets/scifi_runtime/essentials/"
const KIT := "res://assets/scifi_runtime/kit/"
const ENV := "res://assets/scifi_runtime/spacekit/env/"
const CARS := "res://assets/scifi_runtime/spacekit/vehicles/"
const KEN := "res://assets/scifi_runtime/worlds/kenney/"

## Name of the old prop, the new model and how to fit it: "box" fills the collision box, "size" keeps
## proportions at the box's longest side.
const SWAPS := {
	"ContainerRed": [ESS + "Prop_Crate_Large.gltf", "box", 0.0], "ContainerGreen": [ESS + "Prop_Crate_Tarp_Large.gltf", "box", 0.0],
	"Truck": [CARS + "Rover_2.gltf", "size", 0.0], "Loader": [CARS + "Rover_1.gltf", "size", 0.0],
	"WaterTower": [ESS + "Prop_SatelliteDish.gltf", "size", 0.0], "FuelTank": [KEN + "machine_generatorLarge.glb", "size", 0.0],
	"PipeStack": [KIT + "Prop_PipeHolder.gltf", "size", 0.0], "Hopper": [KIT + "Prop_Pod.gltf", "size", 0.0],
	"Tire": [KIT + "Prop_Crate3.gltf", "size", 0.0], "Barrel": [ESS + "Prop_Barrel1.gltf", "size", 0.0], "Planks": [ESS + "Prop_Crate.gltf", "size", 0.0],
	"Fence": [KIT + "Prop_Rail_2.gltf", "box", 90.0], "OfficeDesk": [ESS + "Prop_Desk_Medium.gltf", "box", 0.0], "OfficeChair": [ESS + "Prop_Chair.gltf", "size", 0.0],
	"OfficeShelf": [ESS + "Prop_Shelves_WideTall.gltf", "box", 0.0], "ToolShelf": [ESS + "Prop_Shelves_WideTall.gltf", "box", 0.0], "Shelf": [ESS + "Prop_Shelves_ThinTall.gltf", "box", 0.0],
	"WorkshopBarrel": [ESS + "Prop_Barrel2_Closed.gltf", "size", 0.0], "WorkshopBox": [ESS + "Prop_Crate.gltf", "size", 0.0], "StoreBox": [ESS + "Prop_Crate_Tarp.gltf", "size", 0.0],
	"StoreBarrel": [ESS + "Prop_Barrel1.gltf", "size", 0.0], "ShelterTable": [ESS + "Prop_Desk_Small.gltf", "box", 0.0], "ShelterBox": [ESS + "Prop_Chest.gltf", "size", 0.0],
}

## Buildings around the outpost that are only there to be seen: model, place, turn, longest side.
const SKYLINE: Array[Array] = [
	[ENV + "GeodesicDome.gltf", Vector3(-46, -0.4, 104), 20.0, 17.0], [ENV + "Base_Large.gltf", Vector3(-44, -0.4, 80), 90.0, 13.0],
	[ENV + "House_Long.gltf", Vector3(-24, -0.2, 106), 90.0, 10.0], [ENV + "House_Cylinder.gltf", Vector3(-10, -0.2, 112), 0.0, 8.0],
	[ENV + "SolarPanel_Structure.gltf", Vector3(-46, 0, 62), 0.0, 6.0], [ENV + "SolarPanel_Structure.gltf", Vector3(-46, 0, 54), 0.0, 6.0],
	[KEN + "hangar_largeA.glb", Vector3(44, -0.2, 84), 270.0, 18.0], [KEN + "satelliteDish_large.glb", Vector3(30, 0, 98), 200.0, 10.0],
	[ENV + "GeodesicDome.gltf", Vector3(36, -0.4, 66), 0.0, 13.0], [KEN + "rocket_baseA.glb", Vector3(48, 0, 58), 0.0, 9.0],
]


static func dress(world: Node3D) -> void:
	if not ResourceLoader.exists(ESS + "Prop_Desk_Medium.gltf"):
		return
	var outpost := world.get_node("Outpost") as Node3D
	for group in ["Yard", "Interiors", "BuildingField"]:
		for prop in outpost.get_node(group).get_children():
			_swap(prop as Node3D)
	for child: Node3D in outpost.get_children():
		if str(child.name).begins_with("StreetLight"):
			_lamp(child)
		elif str(child.name) in ["Workshop", "Store", "Shelter", "Gate"] or str(child.name).begins_with("YardFence"):
			_repaint(child)
	_alien_trees(world)
	_sky_worlds(world)
	var skyline := Node3D.new()
	skyline.name = "Skyline"
	outpost.add_child(skyline)
	var terrain: Node = world.get_node_or_null("Terrain3D")
	for row in SKYLINE:
		if not ResourceLoader.exists(row[0]):
			continue
		var at: Vector3 = row[1]
		if terrain != null:
			var ground: float = terrain.data.get_height(at)
			if not is_nan(ground):
				at.y += ground
		var spot := Node3D.new()
		spot.position = at
		spot.rotation_degrees.y = row[2]
		skyline.add_child(spot)
		Models.show_prop(spot, row[0], row[3])


static func _swap(prop: Node3D) -> void:
	if prop == null:
		return
	var best := ""
	for key: String in SWAPS:
		if str(prop.name).begins_with(key) and key.length() > best.length():
			best = key
	var solid := prop.get_node_or_null("Collision") as CollisionShape3D
	if best.is_empty() or solid == null or not solid.shape is BoxShape3D or not ResourceLoader.exists(SWAPS[best][0]):
		return
	for child in prop.get_children():
		if child != solid and child is Node3D:
			child.visible = false
	var size: Vector3 = (solid.shape as BoxShape3D).size
	var row: Array = SWAPS[best]
	var stand := Node3D.new()
	stand.name = "Dressed"
	stand.position = solid.position - Vector3(0, size.y * 0.5, 0)
	prop.add_child(stand)
	if row[1] == "box":
		Models.show_fitted(stand, row[0], size, Vector3.ZERO, row[2])
	else:
		Models.show_prop(stand, row[0], maxf(size.x, maxf(size.y, size.z)), Vector3.ZERO, row[2])


static func _lamp(post: Node3D) -> void:
	for mesh: MeshInstance3D in post.find_children("*", "MeshInstance3D", true, false):
		mesh.visible = false
	var stem := MeshInstance3D.new()
	stem.mesh = CylinderMesh.new()
	stem.mesh.top_radius = 0.07
	stem.mesh.bottom_radius = 0.13
	stem.mesh.height = 4.4
	stem.position.y = 2.2
	stem.material_override = Art.tint(Color(0.2, 0.23, 0.28), 0.0)
	post.add_child(stem)
	var ring := MeshInstance3D.new()
	ring.mesh = CylinderMesh.new()
	ring.mesh.top_radius = 0.2
	ring.mesh.bottom_radius = 0.2
	ring.mesh.height = 0.5
	ring.position.y = 4.5
	ring.material_override = Art.tint(Color(0.5, 0.9, 1.0), 3.0)
	post.add_child(ring)


## Brick, boards and rusty iron become panels. Glass, signs and lamps stay.
static func _repaint(building: Node3D) -> void:
	var looks := {
		"brick": _panels(Color(0.76, 0.79, 0.83), 1.0), "metal_green": _panels(Color(0.62, 0.68, 0.74), 1.0),
		"metal_roof": _panels(Color(0.24, 0.28, 0.34), -1000.0), "planks": _panels(Color(0.34, 0.38, 0.44), -1000.0),
		"concrete": _panels(Color(0.42, 0.45, 0.5), -1000.0),
	}
	for mesh: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		for i in mesh.mesh.get_surface_count():
			var base := mesh.get_active_material(i)
			var kind := base.resource_path.get_file().get_basename() if base != null else ""
			if looks.has(kind):
				mesh.set_surface_override_material(i, looks[kind])


static func _panels(plate: Color, stripe_y: float) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = load("res://scenes/world/panels.gdshader")
	made.set_shader_parameter("plate", plate)
	made.set_shader_parameter("stripe_y", stripe_y)
	return made


## Leaves that never grew on Earth.
static func _alien_trees(world: Node3D) -> void:
	var done := {}
	for group in ["Trees", "NorthTrees"]:
		var host := world.get_node_or_null(group)
		if host == null:
			continue
		for mesh: MeshInstance3D in host.find_children("*", "MeshInstance3D", true, false):
			for i in mesh.mesh.get_surface_count():
				var base := mesh.get_active_material(i) as BaseMaterial3D
				if base == null or base.albedo_color.g <= base.albedo_color.r:
					continue
				var key := "%d:%d" % [base.get_instance_id(), absi(roundi(mesh.global_position.x)) % 3]
				if not done.has(key):
					var leaf := base.duplicate() as BaseMaterial3D
					leaf.albedo_color = [Color(0.1, 0.42, 0.46), Color(0.36, 0.2, 0.52), Color(0.12, 0.5, 0.38)][absi(roundi(mesh.global_position.x)) % 3]
					done[key] = leaf
				mesh.set_surface_override_material(i, done[key])


## Neighbours in the sky over the valley.
static func _sky_worlds(world: Node3D) -> void:
	for row: Array in [[ESS + "Prop_Planet_Ringed.gltf", Vector3(-300, 330, -560), 260.0], [ESS + "Prop_Planet_Icy.gltf", Vector3(330, 300, -480), 60.0]]:
		if not ResourceLoader.exists(row[0]):
			continue
		var spot := Node3D.new()
		spot.position = row[1]
		spot.rotation_degrees = Vector3(18, 0, 14)
		world.get_node("Outpost").add_child(spot)
		var model: Node3D = Models.show_prop(spot, row[0], row[2])
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for i in mesh.mesh.get_surface_count():
				var base := mesh.get_active_material(i) as BaseMaterial3D
				if base != null:
					var far := base.duplicate() as BaseMaterial3D
					far.disable_fog = true
					far.metallic = 0.0
					far.roughness = 1.0
					mesh.set_surface_override_material(i, far)
