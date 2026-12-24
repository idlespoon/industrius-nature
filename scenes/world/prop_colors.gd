extends RefCounted

## Natural colours for the shared low-poly nature models, whose own materials are teal, salmon and
## fully metallic.

const COLORS := {
	"leafsGreen": Color(0.27, 0.41, 0.17), "leafsDark": Color(0.17, 0.32, 0.18),
	"woodBark": Color(0.36, 0.26, 0.18), "woodBarkDark": Color(0.28, 0.2, 0.15),
	"dirt": Color(0.43, 0.42, 0.4), "grass": Color(0.34, 0.4, 0.27),
}

static var _materials := {}


## Returns true if any surface was recoloured.
static func apply(model: Node) -> bool:
	var changed := false
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.append(model)
	for node in meshes:
		var mesh := node as MeshInstance3D
		for i in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(i)
			if source == null or not COLORS.has(source.resource_name):
				continue
			if not _materials.has(source.resource_name):
				var material := StandardMaterial3D.new()
				material.resource_name = source.resource_name
				material.albedo_color = COLORS[source.resource_name]
				material.roughness = 0.95
				_materials[source.resource_name] = material
			mesh.set_surface_override_material(i, _materials[source.resource_name])
			changed = true
	return changed
