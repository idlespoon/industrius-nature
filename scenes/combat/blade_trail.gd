extends MeshInstance3D

## The streak a swung weapon leaves in the air, on every computer: a band of light behind an energy blade, a faint sheen
## behind metal. It follows the weapon itself, so it always fits the movement that plays.

const Arsenal = preload("res://game/combat/arsenal.gd")
const Tempo = preload("res://game/combat/tempo.gd")
const BladeLight = preload("res://scenes/combat/blade_light.gd")

const LIFE_LIGHT := 0.12
const LIFE_METAL := 0.1
const SLOW := 4.0 # metres each second at which the streak begins to show
const FAST := 13.0
const BETWEEN := 4 # extra steps between two frames, so that a quick swing is still a curve
const MOST := 40

var player: Node3D

var _hold: Node3D
var _bands: Array = [] # [from, to] along the weapon
var _marks: Array[Dictionary] = []
var _sheet := ImmediateMesh.new()
var _color := Color.WHITE
var _life := LIFE_METAL
var _clock := 0.0
var _clip := ""
var _began := 0.0


func _ready() -> void:
	mesh = _sheet
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.vertex_color_use_as_albedo = true
	paint.disable_receive_shadows = true
	paint.albedo_texture = _across()
	material_override = paint
	set_process(DisplayServer.get_name() != "headless")
	# The hand has its final place only after everything has moved. Earlier, the streak would trail one picture behind.
	RenderingServer.frame_pre_draw.connect(_follow)


## Clear along the way of the tip, soft on both sides.
static func _across() -> Texture2D:
	var run := Gradient.new()
	run.offsets = PackedFloat32Array([0.0, 0.55, 0.86, 0.93, 1.0])
	run.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.13), Color(1, 1, 1, 0.5), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var out := GradientTexture2D.new()
	out.gradient = run
	out.width = 4
	out.height = 128
	out.fill_from = Vector2(0, 0)
	out.fill_to = Vector2(0, 1)
	return out


static func is_swing(clip: String) -> bool:
	return clip.begins_with("Attack") or clip.begins_with("Sword_Light") or clip.begins_with("Sword_Regular") or clip.begins_with("Sword_Heavy")


func _process(delta: float) -> void:
	_clock += delta
	if _marks.is_empty():
		# Only here: moved later in the picture, the node would arrive one picture after its points.
		global_position = player.global_position
	var clip := str(player._action_clip)
	if clip != _clip:
		_clip = clip
		_began = _clock


## 0 while the weapon is drawn back, 1 around the strike.
func _strike() -> float:
	var at := Tempo.strike_time(_clip)
	var age := _clock - _began
	return smoothstep(at - 0.1, at - 0.04, age) * (1.0 - smoothstep(at + 0.1, at + 0.18, age))


func _follow() -> void:
	if not is_inside_tree() or not player.is_inside_tree():
		return
	var had := not _marks.is_empty()
	_marks = _marks.filter(func(mark: Dictionary) -> bool: return _clock - mark.at < _life)
	if is_swing(_clip) and _find() and (_marks.is_empty() or _clock > _marks[-1].at):
		var place := _hold.global_transform
		var ends := []
		for band: Array in _bands:
			ends.append([place * Vector3(0, band[0], 0), place * Vector3(0, band[1], 0)])
		var pace := 0.0
		if not _marks.is_empty():
			pace = (ends[0][1] as Vector3).distance_to(_marks[-1].ends[0][1]) / (_clock - _marks[-1].at)
		_marks.append({"at": _clock, "ends": ends, "pace": smoothstep(SLOW, FAST, pace) * _strike()})
		if _marks.size() > MOST:
			_marks.pop_front()
	if had or not _marks.is_empty():
		_draw_bands(_clock)


func _find() -> bool:
	if is_instance_valid(_hold) and not _hold.is_queued_for_deletion():
		return not _bands.is_empty()
	_marks.clear()
	_bands.clear()
	_hold = player.find_child("HeldItem", true, false) as Node3D
	if _hold == null:
		return false
	var id := str(_hold.get_meta("held_id", ""))
	var w := Arsenal.look(id)
	if str(w.get("kind", "")) != "blade":
		return false
	var low := 0.0
	var high := 0.0
	for node: MeshInstance3D in _hold.find_children("*", "MeshInstance3D", true, false):
		var full: Transform3D = node.get_meta("full", node.transform)
		var box := full * node.get_aabb()
		low = minf(low, box.position.y)
		high = maxf(high, box.end.y)
	var light := BladeLight.is_light(id)
	var root := 0.35 if light else 0.6
	_bands.append([high * root, high * 1.03])
	if low < -0.45:
		_bands.append([low * root, low])
	_life = LIFE_LIGHT if light else LIFE_METAL
	_color = (w.get("color", Color.WHITE) as Color) if light else Color(0.8, 0.86, 0.95).lerp(w.get("color", Color.WHITE), 0.35)
	_color.a = 0.85 if light else 0.3
	return true


func _draw_bands(now: float) -> void:
	_sheet.clear_surfaces()
	if _marks.size() < 3:
		return
	for band in _marks[-1].ends.size():
		_sheet.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in _marks.size() - 1:
			var a: Dictionary = _marks[maxi(i - 1, 0)]
			var b: Dictionary = _marks[i]
			var c: Dictionary = _marks[i + 1]
			var d: Dictionary = _marks[mini(i + 2, _marks.size() - 1)]
			for step in BETWEEN:
				_edge(band, a, b, c, d, float(step) / BETWEEN, now)
		_edge(band, _marks[-2], _marks[-1], _marks[-1], _marks[-1], 0.0, now)
		_sheet.surface_end()


func _edge(band: int, a: Dictionary, b: Dictionary, c: Dictionary, d: Dictionary, share: float, now: float) -> void:
	var left := clampf(1.0 - (now - lerpf(b.at, c.at, share)) / _life, 0.0, 1.0)
	var glow: float = left * left * left * lerpf(b.pace, c.pace, share)
	var inner := (b.ends[band][0] as Vector3).cubic_interpolate(c.ends[band][0], a.ends[band][0], d.ends[band][0], share)
	var outer := (b.ends[band][1] as Vector3).cubic_interpolate(c.ends[band][1], a.ends[band][1], d.ends[band][1], share)
	_sheet.surface_set_color(Color(_color.lerp(Color.WHITE, 0.25 * left), _color.a * glow))
	_sheet.surface_set_uv(Vector2(0.5, 0.0))
	_sheet.surface_add_vertex(inner - global_position)
	_sheet.surface_set_uv(Vector2(0.5, 1.0))
	_sheet.surface_add_vertex(outer - global_position)
