extends SceneTree

## Writes the shared materials of the research facility once. Change the .tres files afterwards to
## restyle every kit piece at the same time.
## Run: godot --headless --path . --script res://tools/world/make_facility_materials.gd

const KIT := "res://art/world/scifi/"
const DIR := "res://world/materials/facility/"
## name: [albedo, orm and normal set, tint, metallic, grime]
const WORN := {
	"MI_Trim_01": ["T_Trim_01_BaseColor_Red", "T_Trim_01", Color(1, 1, 1), 0.7, 0.55],
	"MI_Trim_02": ["T_Trim_02_BaseColor_Red", "T_Trim_02", Color(1, 1, 1), 0.7, 0.55],
	"MI_Trim_02_Rails": ["T_Trim_02_BaseColor_Red", "T_Trim_02", Color(0.86, 0.56, 0.12), 0.0, 0.6],
	"MI_Trim_03": ["T_Trim_03_BaseColor", "T_Trim_03", Color(0.93, 0.91, 0.86), 0.0, 0.7],
	"MI_Trim_03_Dark": ["T_Trim_03_BaseColor", "T_Trim_03", Color(0.2, 0.21, 0.22), 0.0, 0.45],
	"MI_Trim_03_Cables": ["T_Trim_03_Cables", "T_Trim_03", Color(1, 1, 1), 0.0, 0.3],
	"MI_PaddedWall": ["T_PaddedWall_BaseColor", "T_PaddedWall", Color(1, 1, 1), 0.0, 0.5],
}
const DECALS := {"M_Decal_White": Color(0.75, 0.73, 0.68), "MI_Decal_Red": Color(0.5, 0.06, 0.04)}
const LIGHTS := {"M_Light": [Color(0.86, 0.95, 1.0), 2.2], "M_Light_Red": [Color(1.0, 0.16, 0.08), 1.6]}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 5
	var stains := NoiseTexture2D.new()
	stains.noise = noise
	stains.width = 512
	stains.height = 512
	stains.seamless = true
	stains.generate_mipmaps = true
	_save(stains, "stains")
	for label: String in WORN:
		var spec: Array = WORN[label]
		var material := ShaderMaterial.new()
		material.shader = load(KIT + "kit_worn.gdshader")
		material.set_shader_parameter("albedo_map", load(KIT + spec[0] + ".png"))
		material.set_shader_parameter("normal_map", load(KIT + spec[1] + "_Normal.png"))
		material.set_shader_parameter("orm_map", load(KIT + spec[1] + "_ORM.png"))
		material.set_shader_parameter("stain_noise", load(DIR + "stains.tres"))
		material.set_shader_parameter("tint", spec[2])
		material.set_shader_parameter("metallic", spec[3])
		material.set_shader_parameter("grime", spec[4])
		_save(material, label)
	# Weathered concrete for the outside, on the same shader.
	var concrete := ShaderMaterial.new()
	concrete.shader = load(KIT + "kit_worn.gdshader")
	concrete.set_shader_parameter("albedo_map", load("res://art/world/surfaces/concrete_albedo.png"))
	concrete.set_shader_parameter("normal_map", load("res://art/world/surfaces/concrete_normal.png"))
	concrete.set_shader_parameter("orm_map", load("res://art/world/surfaces/concrete_rough.png"))
	concrete.set_shader_parameter("stain_noise", load(DIR + "stains.tres"))
	concrete.set_shader_parameter("tint", Color(0.72, 0.71, 0.66))
	concrete.set_shader_parameter("dust", Color(0.2, 0.2, 0.15))
	concrete.set_shader_parameter("grime", 0.95)
	ResourceSaver.save(concrete, "res://world/materials/concrete_worn.tres")
	for label: String in DECALS:
		_save(_decal(DECALS[label]), label)
	var screen := _decal(Color(0.03, 0.04, 0.04))
	screen.emission_enabled = true
	screen.emission = Color(0.35, 1.0, 0.55)
	screen.emission_energy_multiplier = 0.9
	_save(screen, "M_Decal_Screen")
	for label: String in LIGHTS:
		var light := StandardMaterial3D.new()
		light.albedo_color = Color.BLACK
		light.emission_enabled = true
		light.emission = LIGHTS[label][0]
		light.emission_energy_multiplier = LIGHTS[label][1]
		_save(light, label)
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.02, 0.022, 0.024)
	black.roughness = 0.35
	_save(black, "M_Black")
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.36, 0.5, 0.45, 0.28)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.roughness = 0.12
	_save(glass, "M_Glass")
	quit()


func _decal(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.albedo_texture = load(KIT + "T_Decals.png")
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.5
	material.roughness = 0.8
	return material


func _save(resource: Resource, label: String) -> void:
	ResourceSaver.save(resource, DIR + label + ".tres")
