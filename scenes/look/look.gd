extends RefCounted

## The look every place shares: one way to turn light into a picture, one kind of sky with clouds that belong
## to the world, and air that takes colour out of things far away.

const SKY := "res://scenes/space/shaders/sky.gdshader"

## What a sky holds besides its colours. Kinds are the ones in game/frontier.gd, names are biomes in planet_site.gd.
const SKIES := {
	"home": {"cover": 0.5, "veils": 0.45, "glare": 0.9},
	"moon": {}, "husk": {},
	"desert": {"cover": 0.2, "wispy": 0.9, "veils": 0.7, "glare": 1.7, "tint": Color(1.0, 0.9, 0.8)},
	"ocean": {"cover": 0.42, "veils": 0.5, "glare": 0.9},
	"ice": {"cover": 0.4, "wispy": 0.55, "veils": 0.8, "glare": 1.0, "tint": Color(0.94, 0.98, 1.0), "aurora": 1.0, "aurora_color": Color(0.12, 0.9, 0.55)},
	"city": {"cover": 0.45, "wispy": 0.4, "veils": 0.2, "glare": 0.6, "tint": Color(1.0, 0.75, 0.95)},
	"cloud": {"cover": 0.52, "veils": 0.6, "glare": 1.1, "tint": Color(1.0, 0.95, 0.9)},
	"alien": {"cover": 0.4, "wispy": 0.35, "veils": 0.7, "glare": 1.2, "tint": Color(1.0, 0.86, 0.96), "aurora": 0.45, "aurora_color": Color(0.35, 0.8, 0.95)},
	"steppe": {"cover": 0.44, "veils": 0.6, "glare": 1.0},
	"verdant": {"cover": 0.5, "veils": 0.5}, "scorched": {"cover": 0.5, "wispy": 0.6, "veils": 0.3, "glare": 1.8, "tint": Color(0.62, 0.52, 0.5)},
	"glacial": {"cover": 0.45, "wispy": 0.5, "veils": 0.8, "aurora": 0.9, "aurora_color": Color(0.15, 0.85, 0.7)},
	"toxic": {"cover": 0.6, "wispy": 0.4, "glare": 1.4, "tint": Color(0.94, 1.0, 0.75)}, "dunes": {"cover": 0.12, "wispy": 1.0, "veils": 0.7, "glare": 1.5},
	"shard": {"cover": 0.25, "wispy": 0.9, "veils": 0.9, "aurora": 0.6, "aurora_color": Color(0.45, 0.4, 1.0)}, "fungal": {"cover": 0.45, "wispy": 0.3, "veils": 0.6, "glare": 1.2},
}
## Share of the old haze that is left, so that land a mile away can still be read.
const HAZE := {"city": 0.4, "toxic": 0.3, "alien": 0.13, "desert": 0.11, "ocean": 0.35, "cloud": 0.5}

static var _weather: NoiseTexture2D
static var _puffs: ImageTexture3D
static var _waiting: Array[ShaderMaterial] = []
static var _asked := false


static func kind_of(biome_id: String) -> String:
	var galaxy: Script = load("res://game/galaxy.gd")
	return str(galaxy.SITES[biome_id].wild) if galaxy.SITES.has(biome_id) and galaxy.is_wild(biome_id) else biome_id


## Turns light into a picture the same way everywhere, with clean shadows in corners and a soft glow on what is really bright.
static func develop(env: Environment) -> void:
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	env.tonemap_agx_contrast = 1.35
	env.tonemap_agx_white = 12.0
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.04
	env.adjustment_saturation = 1.18
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.5
	env.glow_hdr_scale = 1.4
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.4
	env.ssao_power = 1.4
	env.ssao_light_affect = 0.08


## The sky and the air of a biome.
static func breathe(env: Environment, material: ShaderMaterial, biome_id: String, land: Color, fog: float) -> void:
	develop(env)
	var kind := kind_of(biome_id)
	var spec: Dictionary = SKIES.get(kind, {"cover": 0.4})
	for row: Array in [["cover", 0.0], ["wispy", 0.0], ["veils", 0.0], ["aurora", 0.0], ["glare", 1.0]]:
		material.set_shader_parameter(row[0], float(spec.get(row[0], row[1])))
	material.set_shader_parameter("cloud_tint", spec.get("tint", Color.WHITE))
	material.set_shader_parameter("aurora_color", spec.get("aurora_color", Color(0.15, 0.9, 0.55)))
	material.set_shader_parameter("land", land)
	material.set_shader_parameter("star_size", 0.016)
	_noises(material)
	env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.55
	if env.fog_enabled:
		env.fog_density = fog * float(HAZE.get(kind, 0.2))
		env.fog_aerial_perspective = 0.3
		env.fog_light_energy = 1.3
		env.fog_sun_scatter = 0.12
	if kind == "city": # wet streets show the lights above them
		env.ssr_enabled = true
		env.ssr_max_steps = 48
		env.ssr_fade_in = 0.1
		env.ssr_fade_out = 1.5
		env.ssr_depth_tolerance = 0.5


## The valley's own air, with the same sky as everywhere else.
static func home() -> Environment:
	var env := Environment.new()
	var material := ShaderMaterial.new()
	material.shader = load(SKY)
	material.set_shader_parameter("sky_top", Color(0.17, 0.36, 0.68))
	material.set_shader_parameter("sky_horizon", Color(0.66, 0.79, 0.9))
	material.set_shader_parameter("star_color", Color(1.0, 0.93, 0.82))
	material.set_shader_parameter("air", 1.0)
	material.set_shader_parameter("stars", 0.0)
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = material
	env.sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.ambient_light_color = Color(0.72, 0.8, 0.92)
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color(0.6, 0.73, 0.87)
	env.fog_sky_affect = 0.0
	breathe(env, material, "home", Color(0.24, 0.27, 0.13), 0.0022)
	return env


## Shadows that hold their shape from the player's feet to the far trees.
static func sunlight(sun: DirectionalLight3D) -> void:
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 260.0
	sun.directional_shadow_split_1 = 0.05
	sun.directional_shadow_split_2 = 0.15
	sun.directional_shadow_split_3 = 0.42
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.85
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.2
	sun.light_angular_distance = 0.0


## Soft patches of light and dark that repeat without a seam. Clouds, wind and meadows share them.
static func weather() -> NoiseTexture2D:
	if _weather == null:
		_weather = NoiseTexture2D.new()
		_weather.width = 512
		_weather.height = 512
		_weather.seamless = true
		_weather.generate_mipmaps = true
		var ramp := Gradient.new()
		_weather.color_ramp = ramp
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.011
		noise.fractal_octaves = 5
		load("res://game/late_noise.gd").fill(_weather, noise)
	return _weather


static func _noises(material: ShaderMaterial) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not _asked:
		_asked = true
		_make_puffs()
	material.set_shader_parameter("weather_tex", weather())
	if _puffs != null:
		material.set_shader_parameter("puff_tex", _puffs)
	else:
		_waiting.append(material)


## Billows for the clouds: rounded cells inside rounded cells, which repeat without a seam.
static func _make_puffs() -> void:
	var file := "res://scenes/look/puffs.res"
	var tall: Image = load(file) if ResourceLoader.exists(file) else puffs(32)
	var side := tall.get_width()
	var images: Array[Image] = []
	for z in side:
		images.append(tall.get_region(Rect2i(0, z * side, side, side)))
	var made := ImageTexture3D.new()
	made.create(Image.FORMAT_R8, side, side, side, false, images)
	_got_puffs(made)


static func _got_puffs(made: ImageTexture3D) -> void:
	_puffs = made
	for material in _waiting:
		material.set_shader_parameter("puff_tex", made)
	_waiting.clear()


static func puffs(side: int) -> Image:
	var sum := PackedFloat32Array()
	sum.resize(side * side * side)
	for octave: Array in [[4, 0.58], [8, 0.28], [16, 0.14]]:
		var n: int = octave[0]
		var rng := RandomNumberGenerator.new()
		rng.seed = 77 + n
		var spots := PackedVector3Array()
		for i in n * n * n:
			spots.append(Vector3(rng.randf(), rng.randf(), rng.randf()))
		var cell := float(side) / n
		for z in side:
			for y in side:
				for x in side:
					var p := Vector3(x + 0.5, y + 0.5, z + 0.5) / cell
					var c := Vector3i(p.floor())
					var near := 9.0
					for k in 27:
						var o := c + Vector3i(k % 3 - 1, (k / 3) % 3 - 1, k / 9 - 1)
						var w := Vector3i(posmod(o.x, n), posmod(o.y, n), posmod(o.z, n))
						near = minf(near, p.distance_squared_to(Vector3(o) + spots[(w.z * n + w.y) * n + w.x]))
					sum[(z * side + y) * side + x] += (1.0 - minf(1.0, sqrt(near))) * float(octave[1])
	var bytes := PackedByteArray()
	bytes.resize(sum.size())
	for i in sum.size():
		bytes[i] = clampi(roundi(sum[i] * 1.55 * 255.0), 0, 255)
	return Image.create_from_data(side, side * side, false, Image.FORMAT_R8, bytes)


const SEAS := ["home", "ocean", "verdant", "cloud", "glacial"]


## A planet in space in the colours of the ground a traveller will stand on. biome is empty where nobody lands.
static func planet(material: ShaderMaterial, id: String, spec: Dictionary, biome: Dictionary) -> void:
	var site: String = str(spec.get("site", ""))
	var galaxy: Script = load("res://game/galaxy.gd")
	var kind := "home" if site == "industria" else kind_of(str(galaxy.SITES[site].get("biome", ""))) if galaxy.SITES.has(site) else ""
	var low: Color = spec.colors[0]
	var mid: Color = spec.colors[1]
	var high: Color = spec.colors[2]
	if not biome.is_empty() and biome.has("patch") and kind != "home" and kind != "ocean":
		mid = (biome.flat as Color).lerp(mid, 0.2)
		high = (biome.patch as Color).lightened(0.12)
		low = (biome.sea_color as Color) if biome.has("sea_color") else (biome.steep as Color).lerp(low, 0.2)
	if kind == "home": # dry highlands; the shader puts the snow on top
		high = Color(0.44, 0.38, 0.25)
	if kind == "ocean": # islands, not shallows
		mid = Color(0.3, 0.38, 0.19)
	for row: Array in [["low", low], ["mid", mid], ["high", high], ["air", spec.air], ["clouds", spec.clouds],
		["bands", 1.0 if str(spec.kind) == "gas" else 0.0], ["glow", 1.0 if kind in ["scorched", "alien"] or id in ["pyre", "glowmire"] else 0.0],
		["seed", float(hash(id) % 100)], ["craters", 1.0 if kind in ["moon", "husk"] else 0.0], ["wet", 1.0 if kind in SEAS or biome.has("sea") and kind != "scorched" else 0.0]]:
		material.set_shader_parameter(row[0], row[1])
