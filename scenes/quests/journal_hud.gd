extends CanvasLayer

## Quest markers, discovery banners and the answers of the survey pulse on the player's screen.

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const Galaxy = preload("res://game/galaxy.gd")
const Layout = preload("res://game/ship_layout.gd")
const Art = preload("res://game/art.gd")
const Hud = preload("res://scenes/ui/hud.gd")
## Closer than this the metres say nothing.
const NUMBER_FROM := 8.0
const KIND_COLOR := {"quest": Color(0.36, 0.78, 0.82), "done": Color(0.86, 0.68, 0.28), "found": Color(0.72, 0.52, 1.0), "rank": Color(0.42, 0.74, 0.46), "rep": Color(0.95, 0.68, 0.28), "info": Color(0.92, 0.93, 0.9), "danger": Color(1.0, 0.42, 0.32)}

## While a large title stands on the screen, messages wait. In milliseconds of Time.get_ticks_msec().
static var title_until := 0

var _marks: Control
var _banner: PanelContainer
var _head: Label
var _text: Label
var _site_line: Label
var _queue: Array = []
var _show_for := 0.0
var _points: Array = []
var _refresh := 0.0
var _echoes: Array = []
var _echo_for := 0.0
var _figure: Array[Vector2] = []


func _ready() -> void:
	layer = 15
	_marks = Control.new()
	_marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	_banner = PanelContainer.new()
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.anchor_left = 0.5
	_banner.anchor_right = 0.5
	_banner.offset_left = -168
	_banner.offset_right = 168
	_banner.offset_top = 100
	_banner.custom_minimum_size.x = 336
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	add_child(_banner)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_child(box)
	_head = Label.new()
	_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_head)
	_text = Label.new()
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 316
	UiTheme.apply_label(_text, 12)
	box.add_child(_text)
	Journal.notice.connect(_on_notice)
	Journal.scanned.connect(_on_scanned)


func _player() -> Node:
	for node in get_tree().get_nodes_in_group("player"):
		if node.has_method("is_local_owner") and node.is_local_owner():
			return node
	return null


func _on_notice(kind: String, title: String, text: String) -> void:
	# Quick updates of the same thing replace each other instead of queueing up.
	if kind == "info" and not _queue.is_empty() and str(_queue[-1][0]) == "info":
		_queue.pop_back()
	_queue.append([kind, title, text])
	if kind == "info":
		_show_for = minf(_show_for, 0.2)


func _on_scanned(from: Vector3, reach: float, echoes: Array) -> void:
	_echoes = echoes
	_echo_for = 12.0
	_pulse(from, reach)
	_beep("computerNoise_001" if echoes.is_empty() else "forceField_002")
	if echoes.is_empty():
		_on_notice("info", "Survey pulse", "Nothing unusual within %d metres." % int(reach))



func _pulse(from: Vector3, reach: float) -> void:
	var ring := MeshInstance3D.new()
	ring.mesh = SphereMesh.new()
	var look := Art.tint(Color(0.35, 0.9, 1.0, 0.13), 0.8)
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring.material_override = look
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(ring)
	ring.global_position = from
	var tween := ring.create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector3.ONE * reach * 2.0, 1.1)
	tween.tween_property(look, "albedo_color:a", 0.0, 1.1)
	tween.chain().tween_callback(ring.queue_free)


func _beep(name: String) -> void:
	var stream := Art.sound(name)
	if stream == null:
		return
	var sound := AudioStreamPlayer.new()
	sound.stream = stream
	sound.volume_db = -14.0
	sound.finished.connect(sound.queue_free)
	add_child(sound)
	sound.play()


func _process(delta: float) -> void:
	var player := _player()
	# News waits behind a window. During a conversation it is shown, because that is where quests end.
	var waiting := Hud.covered(player, false) or Time.get_ticks_msec() < title_until
	_banner.modulate.a = move_toward(_banner.modulate.a, 0.0 if waiting else 1.0, delta * 6.0)
	var shut := Input.mouse_mode == Input.MOUSE_MODE_VISIBLE or Hud.covered(player)
	_marks.modulate.a = move_toward(_marks.modulate.a, 0.0 if shut else 1.0, delta * 6.0)
	_echo_for -= delta
	if not waiting:
		_show_for -= delta
	if _show_for <= 0.0 and not waiting:
		_banner.visible = false
		if not _queue.is_empty():
			var next: Array = _queue.pop_front()
			UiTheme.apply_label(_head, 15, KIND_COLOR.get(next[0], UiTheme.TEXT))
			_head.text = {"done": "Completed: ", "quest": ""}.get(next[0], "") + str(next[1])
			_text.text = str(next[2])
			_text.visible = not _text.text.is_empty()
			var style := UiTheme.glass_panel_style(0.62)
			style.border_color = Color(KIND_COLOR.get(next[0], UiTheme.TEXT), 0.6)
			_banner.add_theme_stylebox_override("panel", style)
			_banner.set_size.call_deferred(Vector2(336, 0))
			_banner.visible = true
			_show_for = 2.6 if str(next[0]) == "info" else 4.5
			if str(next[0]) in ["done", "rank", "rep"]:
				AudioHooks.play_ui("level_up")
			elif str(next[0]) == "found":
				_beep("forceField_001")
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 0.3
		_points = Journal.waypoints(player.inventory) if player != null else []
		for point: Dictionary in _points:
			point.label = _short_name(str(point.label))
		_follow_roads(player)
	visible = player != null and not str(player.held_by) in ["ship", "pod"]
	_marks.queue_redraw()


## On a world with a road the mark shows the next bend, with the whole way still to go.
func _follow_roads(player: Node3D) -> void:
	if player == null:
		return
	var site := Galaxy.site_at(player.global_position)
	for point: Dictionary in _points:
		if str(point.site) != site or not point.has("at"):
			continue
		if point.has("door") and absf(player.global_position.y - float(point.at.y)) > 12.0:
			var middle: Vector3 = Galaxy.SITES[site].at
			var door := Vector3(middle.x + point.door.x, player.global_position.y + 1.6, middle.z + point.door.y)
			if str(Galaxy.SITES[site].get("biome", "")) == "city":
				point.at = Vector3(door.x, middle.y + 1.8, door.z) # below the roofs, streets are flat
				continue
			var ray := PhysicsRayQueryParameters3D.create(door + Vector3.UP * 40.0, door + Vector3.DOWN * 60.0, 1)
			var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
			point.at = hit.position + Vector3(0, 1.8, 0) if not hit.is_empty() else door
		var next := Journal.along_road(site, player.global_position, point.at)
		if next.is_empty():
			continue
		point.left = next.left
		point.at = next.at
		var terrain := get_tree().current_scene.get_node_or_null("Terrain3D")
		if terrain != null:
			var ground: float = terrain.data.get_height(next.at)
			point.at.y = (0.0 if is_nan(ground) else ground) + 2.2


func _draw_marks() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _marks.modulate.a <= 0.0:
		return
	_find_figure(camera)
	var site := Galaxy.site_at(camera.global_position)
	var font := _marks.get_theme_default_font()
	var elsewhere := ""
	for point: Dictionary in _points:
		if str(point.site) == site and point.has("at"):
			_mark(camera, font, point.at, Color(0.95, 0.75, 0.3), str(point.label), float(point.get("left", 0.0)))
		elif str(point.site) != site and elsewhere.is_empty():
			elsewhere = str(point.site)
	# Inside a rift the orders of the room stand in that place.
	if not elsewhere.is_empty() and Galaxy.SITES.has(elsewhere) and (Journal.rifts == null or Journal.rifts.mine.is_empty()):
		var spec: Dictionary = Galaxy.SITES[elsewhere]
		var note := "Next stop: %s, %s system" % [spec.name, Galaxy.SYSTEMS[spec.system].name]
		var aboard: Dictionary = Fleet.ship_at(camera.global_position)
		if not aboard.is_empty() and Fleet.is_at(aboard, elsewhere):
			# The way out is marked at the door itself; the quest list already says what to do there.
			_mark(camera, font, Fleet.origin(aboard) + Layout.airlock_point(Fleet.hull_spec(aboard)) + Vector3(0, 1.6, 0), Color(0.95, 0.75, 0.3), str(spec.name))
			note = ""
		var wide := font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var at := Vector2((_marks.size.x - wide) * 0.5, 54)
		# Below the message box while one is showing.
		var player := _player()
		var box: Control = player._hud._toast_panel if player != null and player._hud != null else null
		if box != null and box.is_visible_in_tree():
			at.y = maxf(at.y, box.get_global_rect().end.y - _marks.global_position.y + 18.0)
		_marks.draw_string_outline(font, at, note, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, 0.7))
		_marks.draw_string(font, at, note, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.95, 0.75, 0.3))
	_draw_anomaly(camera, font, site)
	if _echo_for > 0.0:
		for echo: Dictionary in _echoes:
			_faint(camera, font, (echo.at as Vector3) + Vector3(0, 0.8, 0), minf(1.0, _echo_for / 2.0), str(echo.label))


## Whatever else the scanner picked up: a small pale ring, so that it is not taken for the deposit.
func _faint(camera: Camera3D, font: Font, at: Vector3, seen: float, label: String) -> void:
	if camera.is_position_behind(at):
		return
	var spot := camera.unproject_position(at)
	if not Rect2(Vector2(40, 70), _marks.size - Vector2(80, 170)).has_point(spot):
		return
	var color := Color(0.86, 0.9, 0.94, 0.75 * seen)
	_marks.draw_arc(spot, 4.5, 0.0, TAU, 16, Color(0, 0, 0, 0.6 * seen), 4.0, true)
	_marks.draw_arc(spot, 4.5, 0.0, TAU, 16, color, 1.6, true)
	var text := "%s  %d m" % [label, int(camera.global_position.distance_to(at))]
	var under := spot + Vector2(-font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x * 0.5, 18.0)
	_marks.draw_string_outline(font, under, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color(0, 0, 0, 0.7 * seen))
	_marks.draw_string(font, under, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, color)


## How far along the nearby anomaly is, and what to do about it.
func _draw_anomaly(camera: Camera3D, font: Font, site: String) -> void:
	var spot: Dictionary = Journal.anomalies.here.get(site, {})
	if not spot.has("at") or bool(spot.done) or camera.global_position.distance_to(spot.at) > 50.0:
		return
	var charge := float(spot.charge)
	var text := "Stand inside the ring until it settles" if str(spot.kind) == "hold" else "Catch the lights: %d left" % (spot.left as Array).size()
	if int(spot.get("depth", 0)) > 0:
		text = "Depth %d, %s. %s" % [int(spot.depth), str(Journal.Pursuits.TWISTS[Journal.Pursuits.twist()].title).to_lower(), text]
	var wide := 220.0
	var at := Vector2((_marks.size.x - wide) * 0.5, 94)
	var long := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	_marks.draw_string_outline(font, Vector2((_marks.size.x - long) * 0.5, at.y - 7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, Color(0, 0, 0, 0.75))
	_marks.draw_string(font, Vector2((_marks.size.x - long) * 0.5, at.y - 7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, KIND_COLOR.found)
	_marks.draw_rect(Rect2(at, Vector2(wide, 7)), Color(0, 0, 0, 0.6))
	_marks.draw_rect(Rect2(at + Vector2.ONE, Vector2((wide - 2) * charge, 5)), KIND_COLOR.found)
	if str(spot.kind) == "catch":
		for i: int in spot.left:
			_mark(camera, font, spot.lights[i], Color(KIND_COLOR.found, 0.8), "Light")


func _mark(camera: Camera3D, font: Font, at: Vector3, color: Color, label: String, left := 0.0) -> void:
	var view := _marks.size
	var behind := camera.is_position_behind(at)
	var spot := camera.unproject_position(at)
	var middle := view * 0.5
	var inside := Rect2(Vector2(40, 70), view - Vector2(80, 180)).has_point(spot) and not behind
	if not inside:
		var way := (spot - middle) * (-1.0 if behind else 1.0)
		if way.length() < 1.0:
			way = Vector2.DOWN
		var half := middle - Vector2(46, 110)
		spot = middle + way * minf(half.x / maxf(1.0, absf(way.x)), half.y / maxf(1.0, absf(way.y)))
	# Neither the player's own figure nor what is aimed at may be covered.
	var clear := spot.distance_to(middle)
	if _figure.size() == 2:
		clear = minf(clear, spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, _figure[0], _figure[1])))
	color.a *= lerpf(0.25, 1.0, smoothstep(45.0, 75.0, clear))
	var size := 6.0 if inside else 5.0
	var diamond := PackedVector2Array([spot + Vector2(0, -size), spot + Vector2(size, 0), spot + Vector2(0, size), spot + Vector2(-size, 0)])
	_marks.draw_colored_polygon(diamond, color)
	diamond.append(diamond[0])
	_marks.draw_polyline(diamond, Color(0, 0, 0, 0.7 * color.a), 1.5)
	var gap := left if left > 0.0 else camera.global_position.distance_to(at)
	var far := "%d m" % int(gap) if gap >= NUMBER_FROM else ""
	var name_wide := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var wide := name_wide + (6.0 + font.get_string_size(far, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x if not far.is_empty() else 0.0)
	var under := Vector2(clampf(spot.x - wide * 0.5, 10.0, maxf(10.0, view.x - wide - 10.0)), spot.y + size + 16.0)
	_marks.draw_rect(Rect2(under + Vector2(-5, -11), Vector2(wide + 10, 15)), Color(0.02, 0.045, 0.07, 0.74 * color.a))
	_marks.draw_string(font, under, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(UiTheme.TEXT, color.a))
	if not far.is_empty():
		_marks.draw_string(font, under + Vector2(name_wide + 6.0, 0), far, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, color)


## Who or what a mark stands for, in few words: "Mara" for "Talk to Mara" and for the report at the end.
func _short_name(label: String) -> String:
	var text := label.trim_prefix("Talk to ")
	if label == "Report":
		text = Journal.who_name(str(Journal.quest_def(Journal.mine, str(Journal.mine.tracked)).get("finish", "")))
	if text.length() > 28:
		text = text.left(27).strip_edges() + "…"
	return text.left(1).to_upper() + text.substr(1)


## Where the player's own figure stands on the screen, as a line from head to feet.
func _find_figure(camera: Camera3D) -> void:
	_figure.clear()
	var player := _player() as Node3D
	if player == null or camera.is_position_behind(player.global_position) or camera.is_position_behind(player.global_position + Vector3.UP * 1.7):
		return
	_figure.append(camera.unproject_position(player.global_position + Vector3.UP * 1.7))
	_figure.append(camera.unproject_position(player.global_position))
