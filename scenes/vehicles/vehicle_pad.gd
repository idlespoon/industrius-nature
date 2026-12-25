extends Node3D

## Marks where a vehicle waits. The metadata "kind" names the vehicle; net/vehicles.gd puts it there.
## A pad over water shows a floating marker instead of a plate.

const Catalog = preload("res://game/vehicle_catalog.gd")
const Look = preload("res://scenes/vehicles/vehicle_look.gd")


func _enter_tree() -> void:
	add_to_group("vehicle_pad")


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var def := Catalog.def(str(get_meta("kind", "scout_rover")))
	if def.is_empty():
		return
	var glow: Color = Look.GLOW[str(def.domain)]
	var reach := maxf((def.body as Vector3).x, (def.body as Vector3).z) * 0.62
	if str(def.domain) != Catalog.WATER:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = reach - 0.15
		torus.outer_radius = reach
		var paint := StandardMaterial3D.new()
		paint.albedo_color = glow
		paint.emission_enabled = true
		paint.emission = glow
		paint.emission_energy_multiplier = 1.8
		torus.material = paint
		ring.mesh = torus
		ring.scale.y = 0.25
		ring.position.y = 0.03
		add_child(ring)
	var label := Label3D.new()
	label.text = str(def.label).to_upper()
	label.font_size = 40
	label.pixel_size = 0.008
	label.outline_size = 10
	label.modulate = glow
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = (def.body as Vector3).y + 2.2
	label.visibility_range_end = 45.0
	add_child(label)
