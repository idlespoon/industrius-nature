extends CanvasLayer

## The scanner on the player's screen: a list of what this world has, a round map that turns with the view, lights on
## the ground where the material lies, and a reading for the spot under the player's feet.
## Tap {scan} to scan, hold it to take a sample, {scan_choose} opens the list. The server side is net/prospecting.gd.

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const Strata = preload("res://game/strata.gd")
const Variety = preload("res://items/variety.gd")
const Works = preload("res://game/works.gd")
const Catalog = preload("res://game/structure_catalog.gd")
const Prospecting = preload("res://net/prospecting.gd")
const Keys = preload("res://game/keys.gd")
const Art = preload("res://game/art.gd")
const Gear = preload("res://scenes/quests/scan_gear.gd")
const HOLD := 0.35
const SHOW_SEC := 30.0 # the lights on the ground
const RADAR := 150.0
const WORTH := 0.3 # from here on a place is marked

const GUIDE := "1. Pick a material here, then tap {scan}. Walk to the mark; orange ground is the richest.
2. Hold {scan} there and stand still. The sample shows which variety it is and what it is good for.
3. Buy the deed of the right machine and a generator at the land office. Set them up with {build}, Structures.
4. Put fuel in the generator. Machines within 60 metres of it pass materials on by themselves, so a refinery takes the oil of your pump jack.
5. Come back later and take what is ready. Every scan on new ground makes you better at this."

const RAMP := """
vec3 ramp(float v) {
	vec3 c = mix(vec3(0.02, 0.10, 0.20), vec3(0.03, 0.42, 0.58), smoothstep(0.03, 0.25, v));
	c = mix(c, vec3(0.20, 0.85, 0.55), smoothstep(0.25, 0.5, v));
	c = mix(c, vec3(1.0, 0.78, 0.25), smoothstep(0.5, 0.75, v));
	return mix(c, vec3(1.0, 0.42, 0.12), smoothstep(0.75, 1.0, v));
}
"""
const MAP_CODE := "shader_type canvas_item;" + RAMP + """
uniform sampler2D cells : filter_linear, repeat_disable;
uniform float turn = 0.0;
uniform vec2 off = vec2(0.0);
uniform float age = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 w = vec2(cos(turn) * p.x + sin(turn) * p.y, -sin(turn) * p.x + cos(turn) * p.y) + off;
	float v = texture(cells, w * 0.5 + 0.5).r * 1.0625;
	float inside = 1.0 - smoothstep(0.97, 1.0, length(w));
	vec3 c = mix(vec3(0.012, 0.03, 0.045), ramp(v), inside * smoothstep(0.0, 0.15, age * 1.6 - length(w)));
	float line = abs(fract(v * 5.0 + 0.5) - 0.5) / max(fwidth(v * 5.0), 0.0001);
	c += 0.12 * (1.0 - smoothstep(0.6, 1.6, line)) * inside * step(0.15, v);
	float ring = min(abs(r - 0.5), abs(r - 0.985));
	c += vec3(0.10, 0.28, 0.33) * (1.0 - smoothstep(0.004, 0.014, ring));
	COLOR = vec4(c, 0.94 * (1.0 - smoothstep(0.985, 1.0, r)));
}
"""
const LEGEND_CODE := "shader_type canvas_item;" + RAMP + """
void fragment() { COLOR = vec4(ramp(UV.x), 1.0); }
"""
const DOT_CODE := "shader_type spatial; render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;" + RAMP + """
uniform float age = 0.0;
uniform float life = 30.0;
varying float rich;
varying float when;
void vertex() { rich = INSTANCE_CUSTOM.x; when = INSTANCE_CUSTOM.y; }
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float shape = (1.0 - smoothstep(0.15, 0.75, r)) * 0.4 + (1.0 - smoothstep(0.03, 0.09, abs(r - 0.85))) * 0.8;
	float seen = smoothstep(when, when + 0.25, age) * (1.0 - smoothstep(life - 6.0, life, age));
	float flash = 1.0 + 1.5 * exp(-6.0 * max(age - when, 0.0));
	ALBEDO = ramp(rich) * flash;
	ALPHA = min(shape, 1.0) * seen * mix(0.45, 0.95, rich);
}
"""

var material := ""
var result := {}
var _age := 0.0
var _held := -1.0
var _drill := -1.0
var _drill_sec := 1.0
var _ready_at := 0
var _look := 0.0
var _here := {}
var _root: Control
var _card: PanelContainer
var _map: ColorRect
var _over: Control
var _marks: Control
var _name: Label
var _best: Label
var _under: Label
var _bar: ProgressBar
var _wanted := false # a scan for something newly picked waits until the scanner is ready
var _drills := {} # player -> the drill beside them
var _guide: Label
var _legend: ColorRect
var _tip: Label
var _outside := 0.0 # seconds on open ground without ever having scanned
var _traits: Label
var _said: Label
var _list: PanelContainer
var _rows: GridContainer
var _list_note: Label
var _dots: MultiMeshInstance3D
var _dot_look: ShaderMaterial
var _peak_at := Vector3.INF


func _ready() -> void:
	layer = 16
	add_to_group("scanner_hud")
	_marks = Control.new()
	_marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_peak)
	add_child(_marks)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_make_card()
	_make_list()
	Journal.prospecting.scanned.connect(_on_scanned)
	Journal.prospecting.sampled.connect(_on_sampled)
	Journal.prospecting.seen.connect(_on_seen)


func _label(parent: Node, size: int, color: Color = UiTheme.TEXT) -> Label:
	var out := Label.new()
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_label(out, size, color)
	parent.add_child(out)
	return out


func _make_card() -> void:
	_card = PanelContainer.new()
	_card.anchor_left = 1.0
	_card.anchor_right = 1.0
	_card.anchor_top = 1.0
	_card.anchor_bottom = 1.0
	_card.offset_left = -300.0
	_card.offset_right = -16.0
	_card.offset_bottom = -168.0 # above the bars and powers
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_theme_stylebox_override("panel", UiTheme.glass_panel_style(0.72))
	_card.visible = false
	_root.add_child(_card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	_card.add_child(box)
	_name = _label(box, 14, UiTheme.CYAN)
	_best = _label(box, 12)
	var frame := CenterContainer.new()
	box.add_child(frame)
	_map = ColorRect.new()
	_map.custom_minimum_size = Vector2.ONE * RADAR
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look := ShaderMaterial.new()
	look.shader = Shader.new()
	look.shader.code = MAP_CODE
	_map.material = look
	frame.add_child(_map)
	_over = Control.new()
	_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_radar)
	_map.add_child(_over)
	var scale_row := HBoxContainer.new()
	scale_row.add_theme_constant_override("separation", 6)
	box.add_child(scale_row)
	_plain(scale_row, "Poor")
	_legend = ColorRect.new()
	_legend.custom_minimum_size.y = 9
	_legend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_legend.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ramp := ShaderMaterial.new()
	ramp.shader = Shader.new()
	ramp.shader.code = LEGEND_CODE
	_legend.material = ramp
	scale_row.add_child(_legend)
	var needle := Control.new() # a child, so that the colours do not paint over it
	needle.set_anchors_preset(Control.PRESET_FULL_RECT)
	needle.draw.connect(func() -> void:
		var x := clampf(float(_here.get("rich", 0.0)), 0.0, 1.0) * needle.size.x
		needle.draw_colored_polygon(PackedVector2Array([Vector2(x - 6, -6), Vector2(x + 6, -6), Vector2(x, 3)]), Color.WHITE)
		needle.draw_line(Vector2(x, 0), Vector2(x, needle.size.y), Color.WHITE, 2.0))
	_legend.add_child(needle)
	_plain(scale_row, "Rich")
	_under = _label(box, 12, UiTheme.ACCENT)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size.y = 8
	_bar.show_percentage = false
	UiTheme.apply_bar(_bar, UiTheme.ACCENT)
	box.add_child(_bar)
	_traits = _label(box, 11, UiTheme.MUTED)
	_said = _label(box, 12, UiTheme.OK)
	_tip = _label(box, 12)
	_label(box, 11, UiTheme.MUTED).text = "[{scan}] Scan again   [{scan_choose}] Look for something else"


func _plain(parent: Node, text: String) -> void:
	var out := Label.new()
	UiTheme.apply_label(out, 11, UiTheme.MUTED)
	out.text = text
	parent.add_child(out)


func _make_list() -> void:
	_list = PanelContainer.new()
	_list.set_anchors_preset(Control.PRESET_CENTER)
	_list.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_list.grow_vertical = Control.GROW_DIRECTION_BOTH
	_list.custom_minimum_size = Vector2(840, 0) # wide and low, so it stays clear of the quest tracker
	_list.add_theme_stylebox_override("panel", UiTheme.panel_style())
	_list.visible = false
	_root.add_child(_list)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_list.add_child(box)
	_label(box, 18, UiTheme.CYAN).text = "What are you looking for?"
	_list_note = _label(box, 12, UiTheme.MUTED)
	_guide = _label(box, 12)
	_guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide.text = GUIDE
	_rows = GridContainer.new()
	_rows.columns = 2
	_rows.add_theme_constant_override("h_separation", 6)
	_rows.add_theme_constant_override("v_separation", 4)
	box.add_child(_rows)
	var how := Button.new()
	how.text = "How it works"
	UiTheme.apply_button(how)
	how.pressed.connect(func() -> void: _guide.visible = not _guide.visible)
	box.add_child(how)
	var close := Button.new()
	close.text = "Close  [Esc]"
	UiTheme.apply_button(close)
	close.pressed.connect(close_list)
	box.add_child(close)


func _me() -> Node3D:
	return Fleet.player_of(multiplayer.get_unique_id()) if multiplayer.has_multiplayer_peer() else null


# --- choosing ----------------------------------------------------------------------------------------

func open_list() -> void:
	var me := _me()
	var site := Prospecting.ground_site(me.global_position) if me != null else ""
	if site.is_empty():
		Journal.notice.emit("info", "Scanner", "Go outside, onto open ground.")
		return
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var rank := Prospecting.rank_of(Journal.mine)
	_list_note.text = "Everything under %s. Prospecting rank %d, your scanner reaches %d metres." % [Journal.Galaxy.SITES[site].name, rank, roundi(Prospecting.reach_at(rank, me.inventory))]
	for id: String in Strata.materials(site):
		_rows.add_child(_row(site, id))
	# Open by itself until the first few scans are done.
	_guide.visible = int((Journal.mine.get("mastery", {}) as Dictionary).get("prospecting", 0)) < 10
	_list.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _row(site: String, id: String) -> Control:
	var out := Button.new()
	UiTheme.apply_button(out)
	out.alignment = HORIZONTAL_ALIGNMENT_LEFT
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var spots := Strata.deposits(site, id)
	var most := 0.0
	for spot: Dictionary in spots:
		most = maxf(most, float(spot.power))
	var names := []
	for variety: String in Strata.varieties(site, id):
		var name := Variety.tag(variety).capitalize()
		if not name.is_empty() and not names.has(name) and spots.any(func(spot: Dictionary) -> bool: return spot.variety == variety):
			names.append(name)
	var much := "traces only" if spots.is_empty() else "%d deposit%s, the best %d%% rich" % [spots.size(), "" if spots.size() == 1 else "s", roundi(most * 100.0)]
	out.text = "      %s%s\n      %s. For: %s" % [_title(id), "" if names.is_empty() else "  (%s)" % ", ".join(names), much, str(Catalog.TYPES[Strata.machine_for(id)].name)]
	var swatch := ColorRect.new()
	swatch.color = Strata.COLORS.get(id, UiTheme.CYAN)
	swatch.position = Vector2(10, 5)
	swatch.size = Vector2(12, 30)
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.add_child(swatch)
	out.pressed.connect(choose.bind(id))
	return out


func choose(id: String) -> void:
	close_list()
	if id != material:
		_clear()
	material = id
	_wanted = true # the last scan may be only a moment ago
	Journal.notice.emit("info", "Scanner", "Looking for %s." % _title(id).to_lower())


## What others see of somebody at work, and what the player sees of themselves.
func _on_seen(who: Node3D, id: String, seconds: float) -> void:
	var color: Color = Strata.COLORS.get(id, UiTheme.CYAN)
	if _drills.has(who):
		if is_instance_valid(_drills[who]):
			Gear.stop(_drills[who])
		_drills.erase(who)
	if seconds == 0.0:
		Gear.scan(who, color)
	elif seconds > 0.0:
		_drills[who] = Gear.drill(who, color, seconds)


## False when it was not open.
func close_list() -> bool:
	if not _list.visible:
		return false
	_list.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	return true


func _title(id: String) -> String:
	var def: ItemDef = Items.catalog().get_def(id)
	return def.display_name if def != null else id


# --- keys --------------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if _list.visible and not event.is_echo() and (event.is_action_pressed("scan_choose") or event.is_action_pressed("scan")):
		close_list()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not (event.is_action("scan") or event.is_action("scan_choose")):
		return
	if event.is_action_released("scan"):
		if _held >= 0.0 and _held < HOLD:
			scan()
		_held = -1.0
		return
	var me := _me()
	if me == null or not Session.steering() or not str(me.held_by).is_empty():
		return
	if event.is_action_pressed("scan_choose"):
		if me.get("_build") == null or not bool(me._build.active): # the same key has another use while building
			open_list()
	elif event.is_action_pressed("scan"):
		_held = 0.0


func scan() -> void:
	var me := _me()
	if me == null or Time.get_ticks_msec() < _ready_at:
		return
	var site := Prospecting.ground_site(me.global_position)
	if site.is_empty(): # indoors the scanner still listens for signals
		_ready_at = Time.get_ticks_msec() + int(Journal.SCAN_SEC * 1000.0)
		Journal.request_scan.rpc_id(1)
	elif material.is_empty() or not material in Strata.materials(site):
		open_list()
	else:
		_ready_at = Time.get_ticks_msec() + int(Prospecting.SCAN_SEC * 1000.0)
		Journal.prospecting.request_scan.rpc_id(1, material)


func sample() -> void:
	if material.is_empty():
		open_list()
	elif _drill < 0.0:
		Journal.prospecting.request_sample.rpc_id(1, material)


# --- answers -----------------------------------------------------------------------------------------

func _clear() -> void:
	result = {}
	_peak_at = Vector3.INF
	_said.text = ""
	if _dots != null:
		_dots.queue_free()
		_dots = null


func _on_scanned(now: Dictionary) -> void:
	_clear()
	result = now
	_age = 0.0
	var n := int(Prospecting.CELLS)
	var look := _map.material as ShaderMaterial
	look.set_shader_parameter("cells", ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_L8, now.cells)))
	_name.text = _title(str(now.variety)) if float(now.best) >= WORTH else _title(str(now.material))
	if now.has("hint"):
		_said.text = "Nothing rich in reach. The nearest deposit is about %d m to the %s." % [int(now.hint[1]), now.hint[0]]
	_light_ground()
	_sound("forceField_002" if float(now.best) >= WORTH else "computerNoise_001")


## Lights on the ground, one for each cell, brighter where there is more.
func _light_ground() -> void:
	var space := _root.get_viewport().find_world_3d().direct_space_state
	var n := int(Prospecting.CELLS)
	var reach := float(result.reach)
	var step := reach * 2.0 / n
	var at: Vector3 = result.at
	var spots := []
	for z in n:
		for x in n:
			var rich := float(result.cells[z * n + x]) / 240.0
			var off := Vector2((x + 0.5) * step - reach, (z + 0.5) * step - reach)
			if rich < WORTH or off.length() > reach:
				continue
			var hit := _ground(space, at + Vector3(off.x, 0, off.y))
			if not hit.is_empty():
				spots.append([hit.position, hit.normal, rich, off.length() / reach])
	if float(result.best) >= WORTH:
		var under := at + Vector3(result.peak.x, 0, result.peak.y)
		var hit := _ground(space, under)
		_peak_at = hit.position if not hit.is_empty() else under
	if spots.is_empty():
		return
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_custom_data = true
	mesh.mesh = PlaneMesh.new()
	(mesh.mesh as PlaneMesh).size = Vector2.ONE * step * 0.5
	mesh.instance_count = spots.size()
	for i in spots.size():
		var up: Vector3 = spots[i][1]
		var side := up.cross(Vector3.FORWARD).normalized()
		mesh.set_instance_transform(i, Transform3D(Basis(side, up, side.cross(up)), (spots[i][0] as Vector3) - at + up * 0.12))
		mesh.set_instance_custom_data(i, Color(spots[i][2], float(spots[i][3]) * 1.1, 0, 0))
	_dots = MultiMeshInstance3D.new()
	_dots.multimesh = mesh
	_dots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dot_look = ShaderMaterial.new()
	_dot_look.shader = Shader.new()
	_dot_look.shader.code = DOT_CODE
	_dot_look.set_shader_parameter("life", SHOW_SEC)
	_dots.material_override = _dot_look
	get_parent().add_child(_dots)
	_dots.global_position = at


func _ground(space: PhysicsDirectSpaceState3D, point: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 70.0, point + Vector3.DOWN * 90.0, 1)
	var first := {}
	var past: Array[RID] = []
	for i in 5: # through machines, trees and roofs down to the soil
		ray.exclude = past
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			break
		if first.is_empty():
			first = hit
		if not _is_thing(hit):
			first = hit
			break
		past.append(hit.rid)
	return first if not first.is_empty() and (first.normal as Vector3).y > 0.25 else {}


## Boxes and cylinders are things that stand around; soil is a height map or a mesh.
static func _is_thing(hit: Dictionary) -> bool:
	var body := hit.collider as CollisionObject3D
	if body == null:
		return false
	var shape := body.shape_owner_get_shape(body.shape_find_owner(int(hit.shape)), 0)
	return not (shape is HeightMapShape3D or shape is ConcavePolygonShape3D)


func _on_sampled(now: Dictionary) -> void:
	if now.has("seconds"):
		_drill = 0.0
		_drill_sec = float(now.seconds)
		_said.text = ""
		_sound("computerNoise_003")
		return
	_drill = -1.0
	if now.has("problem"):
		_said.text = str(now.problem)
		if result.is_empty():
			Journal.notice.emit("info", "Scanner", str(now.problem))
		return
	var got := int(now.got)
	_said.text = "%d %s in your bag." % [got, _title(str(now.variety))] if got > 0 else "Only dust this time. Try again."
	if not result.is_empty() and str(result.variety) == str(now.variety):
		result.known = true
	_sound("forceField_001")
	if bool(now.first):
		Journal.notice.emit("found", _title(str(now.variety)), "%s. %s" % [Variety.word(str(now.variety)), traits_text(str(now.variety))])


static func traits_text(id: String) -> String:
	var all := Variety.traits(id)
	if Variety.base(id) in Strata.REFINED_ONLY: # only purity counts in a refinery
		var more := roundi(Works.MOST_EXTRA * 100.0 * Variety.help(id, "purity"))
		return "Purity %d: %s" % [all.purity, "gives %d%% more when refined" % more if more > 0 else "gives the usual amount"]
	return "Purity %d   Strength %d   Energy %d" % [all.purity, all.strength, all.energy]


func _sound(name: String) -> void:
	var stream := Art.sound(name)
	if stream == null:
		return
	var sound := AudioStreamPlayer.new()
	sound.stream = stream
	sound.volume_db = -14.0
	sound.finished.connect(sound.queue_free)
	add_child(sound)
	sound.play()


# --- every frame -------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var me := _me()
	if _held >= 0.0:
		_held += delta
		if not Input.is_action_pressed("scan"):
			_held = -1.0
		elif _held >= HOLD and _held - delta < HOLD:
			sample()
	if _drill >= 0.0:
		_drill += delta
		if _drill > _drill_sec + 3.0:
			_drill = -1.0
	if _wanted and Time.get_ticks_msec() >= _ready_at:
		_wanted = false
		scan()
	_age += delta
	if _dots != null:
		_dot_look.set_shader_parameter("age", _age)
		if _age > SHOW_SEC:
			_dots.queue_free()
			_dots = null
	var site := Prospecting.ground_site(me.global_position) if me != null else ""
	# A scan of another world, or one left far behind, is of no use any more.
	if not result.is_empty() and (site != str(result.site) or me.global_position.distance_to(result.at) > float(result.reach) * 2.0):
		_clear()
	_teach(delta, site)
	_card.visible = not result.is_empty() and str(me.held_by).is_empty()
	_marks.queue_redraw()
	if not _card.visible:
		return
	_fit(me)
	var camera := get_viewport().get_camera_3d()
	var look := _map.material as ShaderMaterial
	var off: Vector3 = me.global_position - (result.at as Vector3)
	look.set_shader_parameter("turn", camera.global_rotation.y if camera != null else 0.0)
	look.set_shader_parameter("off", Vector2(off.x, off.z) / float(result.reach))
	look.set_shader_parameter("age", _age)
	_over.queue_redraw()
	_look -= delta
	if _look <= 0.0:
		_look = 0.15
		_read(me, site)


## Somebody who has never scanned is told once how, after a while outdoors.
func _teach(delta: float, site: String) -> void:
	if site.is_empty() or _outside < 0.0 or not Journal.mine.has("mastery"):
		return
	if int((Journal.mine.mastery as Dictionary).get("prospecting", 0)) > 0:
		_outside = -1.0
		return
	_outside += delta
	if _outside > 90.0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_outside = -1.0
		Journal.notice.emit("info", "Your scanner", "Press {scan} to see where ore, oil, gas and water lie under this world.")


## The map gives way to a long quest above it.
func _fit(me: Node) -> void:
	var top := 16.0
	var tracker: CanvasLayer = me.get("_quest_tracker")
	if tracker != null and tracker.visible and tracker._panel.visible:
		top = tracker._panel.get_global_rect().end.y + 8.0
	var rest := _card.get_combined_minimum_size().y - _map.custom_minimum_size.y
	var side := clampf(_root.size.y + _card.offset_bottom - top - rest, 90.0, RADAR)
	if absf(side - _map.custom_minimum_size.y) > 1.0:
		_map.custom_minimum_size = Vector2.ONE * side
		_card.offset_top = _card.offset_bottom # shrinks with it


## The numbers for the spot the player stands on.
func _read(me: Node3D, site: String) -> void:
	var id := str(result.material)
	_here = Strata.look(site, id, Prospecting.away(site, me.global_position))
	var machine := Strata.machine_for(id)
	var hour := roundi(Works.per_hour(machine, maxf(float(_here.rich), float(Works.LEAST.get(machine, 0.0))), str(_here.variety)))
	_under.text = "Under you: %d%%. %s: %d an hour" % [roundi(float(_here.rich) * 100.0), Catalog.TYPES[machine].name, hour]
	_legend.get_child(0).queue_redraw()
	_bar.visible = _drill >= 0.0
	_bar.value = clampf(_drill / _drill_sec, 0.0, 1.0) * 100.0
	# What to do next, in the order somebody would do it.
	if _drill >= 0.0:
		_tip.text = "Drilling a sample. Stand still."
	elif float(_here.rich) >= WORTH and not bool(result.known):
		_tip.text = "Hold [{scan}] here to take a sample."
	elif float(_here.rich) >= WORTH:
		_tip.text = _next_step(me, site, machine)
	elif _peak_at.is_finite():
		_tip.text = "Walk to the mark."
	else:
		_tip.text = "Go on and scan again."
	if _peak_at.is_finite():
		var way := _peak_at - me.global_position
		_best.text = "Best %d%%, %d m away" % [roundi(float(result.best) * 100.0), roundi(Vector2(way.x, way.z).length())]
	else:
		_best.text = "Traces, up to %d%%" % roundi(float(result.best) * 100.0)
	var variety := str(result.variety)
	_traits.visible = variety.contains(Variety.MARK) and bool(result.known)
	_traits.text = "%s. %s" % [Variety.word(variety), traits_text(variety)] if bool(result.known) else "Take a sample to learn its quality."
	_said.visible = not _said.text.is_empty()


## From a good place to a machine that works there.
func _next_step(me: Node3D, site: String, machine: String) -> String:
	var name := str(Catalog.TYPES[machine].name)
	var land: Node = Fleet.structures
	for index: int in land.structures:
		var data: Dictionary = land.structures[index]
		if str(data.type) == machine and str(data.site) == site and str(data.owner) == str(me.character_id) and Vector2(float(data.x) - me.global_position.x, float(data.z) - me.global_position.z).length() < 30.0:
			var sign: Array = land.works.seen.get(index, ["", 0])
			if str(sign[0]) == "No power":
				return "Your %s needs a generator with fuel within %d m." % [name.to_lower(), int(Works.REACH)]
			return "Your %s is at work here." % name.to_lower()
	if me.inventory.count_def(Catalog.DEED + machine) > 0:
		return "Press {build}, pick Structures and set up your %s here." % name.to_lower()
	return "Next: buy a %s at the land office, %d credits." % [name, int(Catalog.TYPES[machine].price)]


func _draw_radar() -> void:
	if result.is_empty():
		return
	var middle := _over.size * 0.5
	var radius := _over.size.x * 0.5
	var camera := get_viewport().get_camera_3d()
	var me := _me()
	if camera == null or me == null:
		return
	var turn := camera.global_rotation.y
	if _peak_at.is_finite():
		var way := _peak_at - me.global_position
		var spot := (Vector2(way.x, way.z) / float(result.reach)).rotated(turn)
		var far := spot.length() > 0.92
		var at := middle + (spot.normalized() * 0.92 if far else spot) * radius
		_over.draw_circle(at, 6.5, Color(0, 0, 0, 0.55))
		_over.draw_arc(at, 5.5, 0, TAU, 20, Color.WHITE, 1.6, true)
		_over.draw_circle(at, 2.2, Color.WHITE)
	# The player, looking up.
	_over.draw_colored_polygon(PackedVector2Array([middle + Vector2(0, -8), middle + Vector2(6, 6), middle + Vector2(0, 3), middle + Vector2(-6, 6)]), Color(1, 1, 1, 0.95))
	var north := middle + Vector2(0, -1).rotated(turn) * (radius - 11.0)
	_over.draw_string(_over.get_theme_default_font(), north + Vector2(-4, 4), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UiTheme.MUTED)


## A mark in the world over the best place.
func _draw_peak() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not _peak_at.is_finite() or not _card.visible or Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		return
	var top := _peak_at + Vector3.UP * 2.4
	if camera.is_position_behind(top):
		return
	var me := _me()
	if me == null:
		return
	var real := camera.unproject_position(top)
	var at := real.clamp(Vector2(150, 160), _marks.size - Vector2(330, 190)) # high hills would put it off the screen
	var foot := camera.unproject_position(_peak_at) if not camera.is_position_behind(_peak_at) and at.is_equal_approx(real) else at
	var color: Color = Strata.COLORS.get(str(result.material), UiTheme.CYAN)
	_marks.draw_line(at, foot, Color(color, 0.7), 2.0, true)
	_marks.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -9), at + Vector2(7, 0), at + Vector2(0, 9), at + Vector2(-7, 0)]), Color(0, 0, 0, 0.6))
	_marks.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -6), at + Vector2(5, 0), at + Vector2(0, 6), at + Vector2(-5, 0)]), color)
	var font := _marks.get_theme_default_font()
	var text := "%s %d%%, %d m" % [_title(str(result.variety)), roundi(float(result.best) * 100.0), roundi(Vector2(_peak_at.x - me.global_position.x, _peak_at.z - me.global_position.z).length())]
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var card := _card.position.x - 12.0 # the words stay clear of the card
	var shift := minf(0.0, card - (at.x + wide * 0.5))
	at.x += shift
	_marks.draw_string_outline(font, at + Vector2(-wide * 0.5, -16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, Color(0, 0, 0, 0.75))
	_marks.draw_string(font, at + Vector2(-wide * 0.5, -16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
