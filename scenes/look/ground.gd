extends RefCounted

## Soil, stones, grass and rock faces of every kind of world. Colours come from the world itself.

const Look = preload("res://scenes/look/look.gd")
const Meadow = preload("res://scenes/look/meadow.gd")
const SOIL := "res://art/world/terrain/%s_%s.png"

## Pictures for level ground, for the second soil and for rock, with how the shader should use them.
const SOILS := {
	"moon": ["dirt", "gravel", "rock", {"flat_wide": 3.4, "rock_wide": 9.0, "contrast": 0.75, "cliff": 0.66}],
	"husk": ["dirt", "gravel", "rock", {"flat_wide": 3.4, "rock_wide": 9.0, "contrast": 0.75, "cliff": 0.66}],
	"desert": ["dirt", "dirt", "rock", {"flat_wide": 4.2, "patch_wide": 6.5, "strata": 0.9, "cliff": 0.84, "contrast": 0.45, "relief": 0.7}],
	"dunes": ["dirt", "dirt", "rock", {"flat_wide": 5.0, "patch_wide": 6.5, "strata": 0.7, "cliff": 0.7, "contrast": 0.45, "relief": 0.6}],
	"ice": ["dirt", "dirt", "rock", {"flat_wide": 5.0, "patch_wide": 6.5, "cliff": 0.76, "contrast": 0.22, "relief": 0.45, "sparkle": 1.0, "vein_part": 0.05, "vein_size": 2.6}],
	"glacial": ["dirt", "dirt", "rock", {"flat_wide": 5.0, "patch_wide": 6.5, "cliff": 0.76, "contrast": 0.22, "relief": 0.45, "sparkle": 1.0, "vein_part": 0.06, "vein_size": 2.2}],
	"city": ["dirt", "dirt", "rock", {"contrast": 0.6, "street": 1.0}],
	"cloud": ["grass", "dirt", "rock", {"relief": 0.45, "flat_wide": 4.0, "strata": 0.5}],
	"alien": ["grass", "dirt", "rock", {"relief": 0.45, "flat_wide": 3.6, "contrast": 0.9, "vein_part": 0.06, "vein_size": 0.5}],
	"ocean": ["grass", "dirt", "rock", {"relief": 0.45, "flat_wide": 4.0, "strata": 0.3}],
	"verdant": ["grass", "grass", "rock", {"relief": 0.45, "flat_wide": 4.0, "patch_wide": 5.2, "strata": 0.35}],
	"steppe": ["grass", "dirt", "rock", {"relief": 0.45, "flat_wide": 4.0, "strata": 0.6}],
	"scorched": ["gravel", "dirt", "rock", {"contrast": 1.0, "relief": 1.3, "vein_part": 0.3}],
	"toxic": ["dirt", "grass", "rock", {"relief": 0.45, "contrast": 0.9}],
	"shard": ["gravel", "dirt", "rock", {"contrast": 0.7, "vein_part": 0.26}],
	"fungal": ["grass", "dirt", "rock", {"relief": 0.45, "contrast": 0.9}],
}

## What lies and grows on them: how thick the grass stands, how tall, and how many stones.
const COVERS := {
	"moon": {"stones": 1.0}, "husk": {"stones": 1.0}, "city": {"stones": 0.04},
	"desert": {"stones": 0.9, "tufts": 0.16, "tall": 0.75}, "dunes": {"stones": 0.4, "tufts": 0.12, "tall": 0.9},
	"ice": {"stones": 0.45, "tufts": 0.1, "tall": 0.6}, "glacial": {"stones": 0.45, "tufts": 0.12, "tall": 0.6},
	"cloud": {"stones": 0.4, "grass": 0.95, "tall": 0.75, "flowers": ["Flower_4_Group", "Clover_1"]},
	"alien": {"stones": 0.4, "grass": 0.75, "tall": 0.7, "flowers": ["Fern_1", "Plant_7"]},
	"verdant": {"stones": 0.45, "grass": 1.0, "tall": 0.95, "flowers": ["Fern_1", "Flower_3_Group", "Flower_4_Group", "Clover_1"]},
	"steppe": {"stones": 0.5, "grass": 0.8, "tall": 1.15, "flowers": ["Flower_4_Group"]},
	"scorched": {"stones": 1.0}, "toxic": {"stones": 0.6, "grass": 0.5, "tall": 0.9, "flowers": ["Plant_7", "Fern_1"]},
	"shard": {"stones": 0.9, "tufts": 0.08, "tall": 0.7}, "fungal": {"stones": 0.4, "grass": 0.7, "tall": 0.45, "flowers": ["Mushroom_Common", "Fern_1"]},
}

const SIZES := {"Flower_3_Group": 0.19, "Flower_4_Group": 0.17, "Clover_1": 0.2, "Fern_1": 0.24}


static func paint(material: ShaderMaterial, biome_id: String, biome: Dictionary) -> void:
	var kind := Look.kind_of(biome_id)
	var soil: Array = SOILS.get(kind, SOILS.moon)
	if DisplayServer.get_name() == "headless":
		return
	for i in 3:
		var slot: String = ["flat", "patch", "rock"][i]
		material.set_shader_parameter(slot + "_tex", load(SOIL % [soil[i], "albedo_height"]))
		material.set_shader_parameter(slot + "_bump", load(SOIL % [soil[i], "normal_rough"]))
	for key: String in soil[3]:
		material.set_shader_parameter(key, soil[3][key])
	material.set_shader_parameter("under", float(COVERS.get(kind, {}).get("grass", 1.0 if kind == "ocean" else 0.0)))
	if biome.has("sea") and kind != "scorched":
		material.set_shader_parameter("shore_at", float(biome.sea))
		material.set_shader_parameter("shore_color", (biome.patch as Color).lerp(Color(0.62, 0.55, 0.42), 0.5))


## Grass, stones and flowers for a world. image holds the ground, see meadow.gd.
static func cover(biome_id: String, biome: Dictionary, image: Image, from: Vector2, step: float) -> Node3D:
	var kind := Look.kind_of(biome_id)
	var spec: Dictionary = COVERS.get(kind, {"stones": 0.5})
	return Meadow.make(image, from, step, layers(spec, biome.flat, biome.patch, biome.steep, float(biome.get("sea", -10000.0)), float(str(biome_id).hash() % 97) * 0.13))


static func layers(spec: Dictionary, flat: Color, second: Color, steep: Color, sea: float, shift: float) -> Array:
	var out := []
	var tall: float = spec.get("tall", 1.0)
	var root := flat.darkened(0.3)
	var tip := Color.from_hsv(flat.h, minf(1.0, flat.s * 0.95), minf(1.0, flat.v * 1.5))
	var dry := Color.from_hsv(second.h, second.s * 0.85, minf(1.0, second.v * 1.55))
	var tones := {"root": root, "tip": spec.get("tip", tip), "tip_two": spec.get("dry", dry), "low_at": sea, "patch_shift": shift}
	if spec.has("grass"):
		var full: float = spec.grass
		out.append({"mesh": "grass", "density": 9.0, "reach": 24.0, "set": tones.merged({"fill": full, "clump": 0.2, "tall": tall, "gone_from": 17.0})})
		out.append({"mesh": "grass_far", "density": 4.0, "reach": 80.0, "hole": 16.0, "set": tones.merged({"fill": full, "clump": 0.2, "tall": tall * 1.08, "near_from": 17.0, "gone_from": 42.0})})
	if spec.has("tufts"):
		out.append({"mesh": "tuft", "density": 1.4, "reach": 60.0, "set": tones.merged({"fill": spec.tufts, "clump": 0.8, "tall": tall, "tip": spec.get("dry", dry), "gone_from": 38.0})})
	if spec.has("stones"):
		var grey := steep.lerp(second, 0.35).lerp(Color(0.45, 0.43, 0.4), 0.45 if spec.has("grass") else 0.0)
		var stones := {"stone": 1.0, "give": 0.0, "root": grey.darkened(0.3), "tip": grey.lightened(0.08), "tip_two": grey.lerp(flat, 0.5), "steepest": 0.55, "low_at": sea - 1.0}
		out.append({"mesh": "pebble_small", "density": 1.6 * float(spec.stones), "reach": 30.0, "set": stones.merged({"fill": 1.0, "clump": 0.55, "patch_size": 0.045, "patch_shift": shift + 0.3, "tall": 1.0, "gone_from": 14.0})})
		out.append({"mesh": "pebble", "density": 0.16 * float(spec.stones), "reach": 75.0, "shadow": true, "set": stones.merged({"fill": 1.0, "clump": 0.6, "patch_size": 0.03, "patch_shift": shift + 0.3, "tall": 3.6, "gone_from": 45.0})})
	for i in (spec.get("flowers", []) as Array).size():
		var small := str(spec.flowers[i]).begins_with("Clover")
		out.append({"mesh": spec.flowers[i], "density": 0.42 if small else 0.25, "reach": 38.0, "set": tones.merged({"fill": 1.0, "clump": 1.0, "patch_size": 0.031, "patch_shift": shift + 0.21 * (i + 1), "tall": float(SIZES.get(spec.flowers[i], 0.42)), "give": 0.3, "gone_from": 26.0})})
	return out


## The ground of a landing site for the meadow: how high, where things grow, where stones may lie.
static func land_of(site: Node3D) -> Image:
	var row: int = site.cells + 1
	var data := PackedFloat32Array()
	data.resize(row * row * 3)
	var heights: PackedFloat32Array = site._heights
	for i in row * row:
		data[i * 3] = heights[i] + site.global_position.y
		data[i * 3 + 1] = 1.0
		data[i * 3 + 2] = 1.0
	var step: float = site.step
	var half: float = site.size * 0.5
	var bare := func(x: float, z: float, wide: float, soft: float) -> void:
		var reach := wide + soft
		for gz in range(maxi(0, floori((z - reach + half) / step)), mini(row, ceili((z + reach + half) / step) + 1)):
			for gx in range(maxi(0, floori((x - reach + half) / step)), mini(row, ceili((x + reach + half) / step) + 1)):
				var out := Vector2(gx * step - half - x, gz * step - half - z).length()
				var at := (gz * row + gx) * 3
				data[at + 1] = minf(data[at + 1], smoothstep(wide - step * 0.3, reach, out))
				if out < wide:
					data[at + 2] = 0.0
	for spot: Vector3 in site._clear:
		if not spot in site.lawns:
			bare.call(spot.x, spot.y, spot.z, 5.0)
	if not (site.lawns as Array).is_empty():
		_mow(site, data, row)
	for pad in load("res://game/galaxy.gd").pads(site.site_id):
		var at: Vector3 = site.pad_spot(pad)
		bare.call(at.x, at.z, 15.5, 4.0)
	bare.call(-63.0, 25.0, 17.0, 4.0)
	return Image.create_from_data(row, row, false, Image.FORMAT_RGBF, data.to_byte_array())


## Takes the grass out from under everything that stands on a lawn.
static func _mow(site: Node3D, data: PackedFloat32Array, row: int) -> void:
	var space := site.get_world_3d().direct_space_state
	var ask := PhysicsRayQueryParameters3D.new()
	ask.collision_mask = 1
	var step: float = site.step
	var half: float = site.size * 0.5
	for i in row * row:
		var at := Vector2(i % row, i / row) * step - Vector2.ONE * half
		if not (site.lawns as Array).any(func(lawn: Vector3) -> bool: return at.distance_to(Vector2(lawn.x, lawn.y)) < lawn.z):
			continue
		var foot := site.to_global(Vector3(at.x, site._heights[i], at.y))
		ask.from = foot + Vector3(0, 7.0, 0)
		ask.to = foot + Vector3(0, 0.12, 0)
		data[i * 3 + 2] = 0.0
		if not space.intersect_ray(ask).is_empty():
			data[i * 3 + 1] = 0.0


## The land past the edge of a landing site.
const BEYOND := {
	"moon": {"relief": 90.0, "wave": 900.0}, "husk": {"relief": 90.0, "wave": 900.0},
	"desert": {"relief": 125.0, "wave": 700.0, "mesa": true}, "dunes": {"relief": 50.0, "wave": 640.0, "mesa": true},
	"ice": {"relief": 190.0, "wave": 800.0}, "glacial": {"relief": 190.0, "wave": 800.0},
	"alien": {"relief": 130.0, "wave": 560.0}, "verdant": {"relief": 130.0, "wave": 760.0}, "scorched": {"relief": 170.0, "wave": 640.0},
	"toxic": {"relief": 80.0, "wave": 700.0}, "shard": {"relief": 190.0, "wave": 480.0}, "fungal": {"relief": 110.0, "wave": 600.0},
}


## How many trees are tried for on the slopes out there.
const WOODS := {"verdant": 22000, "alien": 12000, "toxic": 5000, "fungal": 9000, "glacial": 14000, "ice": 10000, "shard": 3600}


static func beyond(site: Node3D) -> Node3D:
	var form: Dictionary = BEYOND.get(Look.kind_of(str(site.spec.biome)), {})
	if form.is_empty():
		return null
	var half: float = site.size * 0.5 - 0.5
	var rim := func(way: Vector2) -> float: return half / maxf(absf(way.x), absf(way.y))
	var material: ShaderMaterial = site._ground_material()
	material.set_shader_parameter("shore_at", -1000.0)
	material.set_shader_parameter("vein", 0.0)
	if Look.kind_of(str(site.spec.biome)) == "verdant":
		material.set_shader_parameter("snow_at", site.global_position.y + 170.0)
	var vista: Script = preload("res://scenes/look/vista.gd")
	var kind := Look.kind_of(str(site.spec.biome))
	var flora: Script = load("res://scenes/look/flora.gd")
	form = form.merged({"seed": int(site.spec.seed), "base": 4.0})
	if not WOODS.has(kind) or not flora.has(kind):
		return vista.make(material, rim, site.height, form)
	var biome: Dictionary = site.biome
	var kinds: Array = flora.far(kind, biome.get("plant", Color(0.2, 0.3, 0.1)), biome.get("plant_two", Color(0.3, 0.4, 0.12)))
	form["woods"] = {"seed": int(site.spec.seed) + 7, "count": WOODS[kind], "reach": 1300.0, "low": float(biome.get("sea", -50.0)) + 2.5, "top": 150.0, "kinds": kinds}
	material.set_shader_parameter("wooded", 1.0)
	material.set_shader_parameter("wood_color", (kinds[0][1].leaf as Color).darkened(0.35))
	var land: MeshInstance3D = vista.make(material, rim, site.height, form)
	land.set_meta("then", vista.woods.bind(land, form.woods))
	return land
