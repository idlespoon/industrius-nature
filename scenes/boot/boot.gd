extends Node

const WarmUp = preload("res://game/warm_up.gd")
const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const CharacterPreview = preload("res://scenes/player/character_preview.gd")
const TitleMark = preload("res://scenes/ui/title_mark.gd")
## What a server or client started from a command line uses when it names no world.
const WORLD := "res://scenes/world/industrial_frontier.tscn"
## The game itself: what the start menu and packaged builds play, on client and server alike.
const GAME_WORLD := "res://scenes/world/galaxy.tscn"
const Updates = preload("res://game/updates.gd")
const MenuScene = preload("res://scenes/boot/menu_scene.gd")
const SettingsMenu = preload("res://scenes/player/in_game_menu.gd")
const NAV_WIDTH := 330.0
const PAGE_WIDTH := 620.0
const KIND_NAMES := {"added": "New", "changed": "Improved", "fixed": "Fixed", "removed": "Removed"}
const KIND_COLORS := {"added": UiTheme.CYAN, "changed": UiTheme.ACCENT, "fixed": Color(0.55, 0.9, 0.6), "removed": Color(0.95, 0.5, 0.45)}
const FRESH_SURE := "Give up my character"

var _status: Label
var _address: LineEdit
var _port: LineEdit
var _name: LineEdit
var _tag: LineEdit
var _model: OptionButton
var _skin: OptionButton
var _hair: OptionButton
var _hair_color: OptionButton
var _preview: Control
var _connect: Button
var _host: Button
var _host_deadline := 0.0
var _waiting := false
var _host_port: LineEdit
var _here: Button
var _nav: VBoxContainer
var _nav_scroll: ScrollContainer
var _page: PanelContainer
var _page_scroll: ScrollContainer
var _pages := {}
var _tabs := {}
var _open_page := ""
var _scene: Control
var _settings: CanvasLayer
var _continue: Label
var _backdrop: ColorRect
var _fresh: Button
var _loading: ProgressBar
## Lies over the menu from PLAY until the world is there.
var _busy: Control
var _busy_text: Label
var _busy_note: Label
var _busy_quit: Button
var _credits: Control
const CREDITS: PackedStringArray = [
	"Hover car models by Papptimus, CC BY 4.0 (creativecommons.org/licenses/by/4.0), converted and recolored",
	"Characters, animations, ships, guns and sci-fi models by Quaternius",
	"Buildings, props, effects and interface sounds by Kenney (kenney.nl)",
	"Icons from the polyperfect Low Poly Icon Pack",
	"Terrain3D by Cory Petkovsek, Roope Palmroos and contributors, MIT license",
	"Made with Godot Engine, MIT license (godotengine.org/license)",
]
## World being read from disk in the background, so that joining does not freeze the window.
var _loading_path := ""
var _loading_then_connect := false


func _world_path() -> String:
	if not Session.world_scene.is_empty():
		return Session.world_scene
	return GAME_WORLD if OS.has_feature("template") or Session.mode == "menu" else WORLD


func _ready() -> void:
	var parsed := Session.parse_args(Session.command_args())
	if Session.begun:
		# Back from a game. Reading the command line again would join that game once more.
		Session.mode = "menu"
	else:
		Session.begun = true
		Session.apply(parsed)
		_place_window(parsed)
		# A test can use the menu without a window.
		var headless := DisplayServer.get_name() == "headless" and not OS.has_environment("MENU_WITHOUT_WINDOW")
		Session.mode = Session.launch_mode(parsed, headless)
		if Session.mode != "server":
			_read_launch(parsed)
	if Session.mode == "server":
		const Look = preload("res://scenes/player/character_visual.gd")
		Look.unseen = true
		Look.prepare()
		WarmUp.keep_for_server()
		get_tree().call_deferred("change_scene_to_file", _world_path())
		return
	UiTheme.install()
	# A lost game can end while it still holds the mouse.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if Session.mode == "menu":
		Session.load_client_settings()
	_build_ui(Session.mode == "menu")
	Session.client_connected.connect(_on_connected)
	Session.client_failed.connect(_on_failed)
	Session.join_rejected.connect(_on_failed)
	if Session.mode == "menu" and not Session.last_fail_reason.is_empty():
		_status.text = "Connection failed: %s" % Session.last_fail_reason
		Session.last_fail_reason = ""
	if Session.mode == "client":
		_set_busy(true)
		_connect_once()
	Session.restore_window()
	AudioManager.set_scene_music("Title")


## What a start file asked for: a character and a game. PLAY returns there each time.
func _read_launch(parsed: Dictionary) -> void:
	if not bool(parsed.client) and str(parsed.character).is_empty() and str(parsed.dev_token).is_empty():
		return
	if DisplayServer.get_name() != "headless":
		# Sound, mouse and picture settings count here too, but not the name and character of another game.
		var keep := [Session.character_id, Session.display_name, Session.discriminator]
		Session.load_client_settings()
		Session.character_id = keep[0]
		Session.display_name = keep[1]
		Session.discriminator = keep[2]
	_prepare_client_identity(parsed)
	Session.seat = {"address": Session.address, "port": Session.port, "character": Session.character_id, "token": Session.dev_token,
		"by_name": Session.playtest_join, "name": Session.display_name, "number": Session.discriminator}


## The server describes its world to a player as soon as they connect, so the world has to be read from
## disk before that.
func _load_world() -> void:
	if _loading_path == _world_path():
		return
	_loading_path = _world_path()
	WarmUp.start(_loading_path, Session.model_id, Session.hair_id)
	# A running 3D picture makes the renderer redo its work after every file read, ten times the reading itself.
	if _preview != null:
		_preview.pause(true)
	if _scene != null:
		_scene.pause(true)
	_loading.value = 0.0


func _process(_delta: float) -> void:
	var read := 1.0
	if not _loading_path.is_empty():
		read = WarmUp.step()
		_loading.value = read
	if _loading_then_connect and read >= 1.0:
		_loading_then_connect = false
		_say("Building the worlds", "The picture stands still for a few seconds. That is normal.")
		# Nothing answers a click from here on.
		_busy_quit.disabled = true
		_busy_quit.modulate.a = 0.0
		# Let the message reach the screen, because building the world takes a moment.
		await get_tree().process_frame
		await get_tree().process_frame
		_connect_now()
		return
	if _host_deadline > 0.0:
		_wait_for_host()
		return
	if not _waiting:
		return
	if Session.connection_timed_out():
		_waiting = false
		Session.cancel_connection()
		_on_failed("Connection timed out. Check the address, port, and that the server is running.")


func _place_window(parsed: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Session.apply_display_settings()
	get_window().content_scale_factor = Session.ui_scale
	if int(parsed.window_x) < 0 or int(parsed.window_y) < 0:
		return
	DisplayServer.window_set_position(Vector2i(int(parsed.window_x), int(parsed.window_y)))


func _build_ui(show_form: bool) -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.name = "MenuRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.01, 0.02, 0.04, 1)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_backdrop)
	if DisplayServer.get_name() != "headless":
		_scene = MenuScene.new()
		_scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(_scene)
	_nav_scroll = ScrollContainer.new()
	_nav_scroll.name = "MenuScroll"
	_nav_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(_nav_scroll)
	_nav = VBoxContainer.new()
	_nav.custom_minimum_size.x = NAV_WIDTH
	_nav.alignment = BoxContainer.ALIGNMENT_CENTER
	_nav.add_theme_constant_override("separation", 5)
	_nav_scroll.add_child(_nav)
	_nav.add_child(TitleMark.make(48))
	var tagline := Label.new()
	tagline.text = "Your homestead in the void."
	UiTheme.apply_label(tagline, 14, UiTheme.CYAN)
	_nav.add_child(tagline)
	_space(_nav, 10.0)
	if show_form:
		_build_nav()
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(NAV_WIDTH, 0)
	_status.text = "" if show_form else "Connecting to %s:%d" % [Session.address, Session.port]
	UiTheme.apply_label(_status, 14, UiTheme.ACCENT)
	_nav.add_child(_status)
	var version := Label.new()
	version.text = "Build %s" % BuildInfo.VERSION
	UiTheme.apply_label(version, 11, UiTheme.MUTED)
	_nav.add_child(version)
	if show_form:
		_build_pages(root)
	_build_busy(root)
	_fit()
	get_viewport().size_changed.connect(_fit)


## The calm picture while a game is loading: the name, what happens, how far it is.
func _build_busy(root: Control) -> void:
	_busy = ColorRect.new()
	_busy.name = "LoadingView"
	_busy.color = Color(0.008, 0.018, 0.032, 0.84)
	_busy.visible = false
	root.add_child(_busy)
	_busy.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	_busy.add_child(middle)
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 400
	box.add_theme_constant_override("separation", 8)
	middle.add_child(box)
	var mark := TitleMark.make(40)
	mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(mark)
	_space(box, 18.0)
	_busy_text = _text(box, _status.text, UiTheme.TEXT, 20)
	_busy_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading = ProgressBar.new()
	_loading.custom_minimum_size.y = 8
	_loading.max_value = 1.0
	UiTheme.apply_bar(_loading, UiTheme.CYAN)
	box.add_child(_loading)
	_busy_note = _text(box, "", UiTheme.MUTED, 14)
	_busy_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Room for its line from the start, so that nothing moves when it is filled.
	_busy_note.custom_minimum_size.y = 20
	_space(box, 18.0)
	_busy_quit = _button(box, "Quit", Session.quit_game)
	_busy_quit.custom_minimum_size.x = 120
	_busy_quit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiTheme.apply_button(_busy_quit)


## What the game is doing on the way into a world.
func _say(words: String, note := "") -> void:
	_status.text = words
	_busy_text.text = words
	_busy_note.text = note


func _build_nav() -> void:
	_host = _button(_nav, "PLAY", _on_play_pressed)
	_host.custom_minimum_size.y = 46
	UiTheme.apply_primary(_host)
	_continue = Label.new()
	UiTheme.apply_label(_continue, 12, UiTheme.MUTED)
	_nav.add_child(_continue)
	_space(_nav, 4.0)
	for caption: String in ["Host a game", "Join a friend", "Character", "Settings", "What's new", "Credits"]:
		_tabs[caption] = _button(_nav, caption, _on_tab.bind(caption))
		UiTheme.apply_plain(_tabs[caption])
	UiTheme.apply_plain(_button(_nav, "Quit", Session.quit_game))


func _space(parent: Node, tall: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = tall
	parent.add_child(gap)
	return gap


func _button(parent: Node, caption: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 32
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(pressed)
	parent.add_child(button)
	return button


func _build_pages(root: Control) -> void:
	_page = PanelContainer.new()
	_page.name = "Page"
	_page.visible = false
	_page.add_theme_stylebox_override("panel", UiTheme.glass_panel_style(0.92))
	root.add_child(_page)
	_page_scroll = ScrollContainer.new()
	_page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UiTheme.apply_scroll(_page_scroll)
	_page.add_child(_page_scroll)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_scroll.add_child(stack)
	for caption: String in ["Host a game", "Join a friend", "Character", "What's new", "Credits"]:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 8)
		box.visible = false
		stack.add_child(box)
		var title := Label.new()
		title.text = caption.to_upper()
		UiTheme.apply_title(title, 18, UiTheme.CYAN)
		box.add_child(title)
		_pages[caption] = box
	_credits = _pages["Credits"]
	for line: String in CREDITS:
		_text(_credits, line)
	_build_character_page(_pages["Character"])
	_build_join_page(_pages["Join a friend"])
	_build_host_page(_pages["Host a game"])
	_say_who()


func _build_character_page(box: VBoxContainer) -> void:
	if not Session.seat.is_empty() and not Session.seat.by_name:
		_text(box, "PLAY continues as %s, the character this game was started with. The name and looks here are for games you host or join." % Session.seat.character, UiTheme.MUTED)
	# The choices on the left, the figure on the right at the full height of the page.
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var halves := _row(box)
	halves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	halves.add_theme_constant_override("separation", 14)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.45
	left.add_theme_constant_override("separation", 10)
	halves.add_child(left)
	_preview = CharacterPreview.new()
	_preview.stage = true
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview.size_flags_stretch_ratio = 0.55
	halves.add_child(_preview)
	_preview.custom_minimum_size = Vector2(90, 280)
	_preview.pause(true)
	var saved := Session.split_public_name(Session.display_name)
	_name = _field(left, "Username", str(saved.get("username", Session.display_name)), "2 to 24 letters")
	_name.max_length = 24
	_name.text_changed.connect(func(_text_now: String) -> void: _say_who())
	_tag = _field(left, "Number (optional)", Session.discriminator, "random")
	_tag.max_length = 4
	_tag.tooltip_text = "Four digits after your name, for when somebody else has the same one."
	if _tag.text.is_empty() and str(saved.get("discriminator", "")).length() == 4:
		_tag.text = str(saved.get("discriminator", ""))
	_appearance_panel(left)
	var gap := _space(left, 0.0)
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_fresh = _button(left, "New character", _on_new_character)
	_fresh.tooltip_text = "Your next game starts from the beginning. The old character can not be brought back."


func _build_join_page(box: VBoxContainer) -> void:
	_text(box, "Your friend's game shows its address on their Host a game page. Both of you need the same build.")
	var row := _row(box)
	var cfg := ConfigFile.new()
	var saved := str(cfg.get_value("client", "address", "")) if cfg.load(Session.settings_path()) == OK else ""
	if not Session.seat.is_empty() and saved == str(Session.seat.address):
		saved = ""
	_address = _field(row, "Their address", saved, "hostname or IP")
	_port = _field(row, "Port", str(Session.port if Session.seat.is_empty() else Session.DEFAULT_PORT), "7777", 84)
	_connect = _button(box, "Connect", _on_connect_pressed)
	UiTheme.apply_primary(_connect)


func _build_host_page(box: VBoxContainer) -> void:
	_text(box, "Your own world on this PC. It opens when you play and closes a little after the last player leaves. Friends can join while you are in it.")
	var row := _row(box)
	var addresses := _own_addresses()
	var mine := _field(row, "Give friends this address", addresses[0] if not addresses.is_empty() else "No network found", "")
	mine.editable = false
	mine.add_theme_stylebox_override("read_only", mine.get_theme_stylebox("normal"))
	mine.add_theme_color_override("font_uneditable_color", Color.WHITE)
	var copy := Button.new()
	copy.text = "Copy"
	copy.disabled = addresses.is_empty()
	copy.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiTheme.apply_button(copy)
	_cell(row, "", 76).add_child(copy)
	var copied := Timer.new()
	copied.one_shot = true
	copied.wait_time = 2.0
	copied.timeout.connect(func() -> void: copy.text = "Copy")
	copy.add_child(copied)
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(mine.text)
		copy.text = "Copied"
		copied.start())
	_host_port = _field(row, "Port", _port.text, "7777", 84)
	_host_port.text_changed.connect(func(text: String) -> void: _port.text = text)
	_port.text_changed.connect(func(text: String) -> void: _host_port.text = text)
	_here = _button(box, "Host and play", _on_here_pressed)
	UiTheme.apply_primary(_here)
	var trouble := _folded(box, "Trouble connecting?")
	if addresses.size() > 1:
		_text(trouble, "This PC is also reached at %s." % " or ".join(addresses.slice(1)), UiTheme.MUTED, 13)
	_text(trouble, "The address works inside your own network. For friends elsewhere, your router has to pass this UDP port on to this PC.", UiTheme.MUTED, 13)


## Room for texts that only few players need, closed until its title is pressed.
func _folded(parent: Node, title: String) -> VBoxContainer:
	var fold := FoldableContainer.new()
	fold.title = title
	fold.folded = true
	for look: String in ["title_panel", "title_hover_panel", "title_collapsed_panel", "title_collapsed_hover_panel", "focus"]:
		fold.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	var inside := StyleBoxEmpty.new()
	inside.content_margin_left = 20
	inside.content_margin_top = 4
	fold.add_theme_stylebox_override("panel", inside)
	fold.add_theme_color_override("font_color", UiTheme.TEXT)
	fold.add_theme_color_override("collapsed_font_color", UiTheme.MUTED)
	fold.add_theme_color_override("hover_font_color", Color.WHITE)
	fold.add_theme_font_size_override("font_size", 13)
	parent.add_child(fold)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", 6)
	fold.add_child(texts)
	return texts


## Where this PC is found in the home network.
func _own_addresses() -> PackedStringArray:
	var found := PackedStringArray()
	for address in IP.get_local_addresses():
		if address.begins_with("192.168.") or address.begins_with("10.") or (address.begins_with("172.") and int(address.get_slice(".", 1)) in range(16, 32)):
			found.append(address)
	return found


func _text(box: Node, words: String, color := UiTheme.TEXT, size := 14) -> Label:
	var label := Label.new()
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_label(label, size, color)
	box.add_child(label)
	return label


## Every update so far, newest first. Built when it is first opened.
func _fill_updates(box: VBoxContainer) -> void:
	for build: Dictionary in Updates.history():
		var head := _row(box)
		var number := Label.new()
		number.text = "Build %s" % build.build
		UiTheme.apply_title(number, 16, UiTheme.ACCENT)
		head.add_child(number)
		var day := Label.new()
		day.text = build.date
		UiTheme.apply_label(day, 13, UiTheme.MUTED)
		head.add_child(day)
		for kind: String in Updates.KINDS:
			if (build[kind] as Array).is_empty():
				continue
			_text(box, "%s  (%d)" % [KIND_NAMES[kind], build[kind].size()], KIND_COLORS[kind], 15)
			for line: String in build[kind]:
				var row := _row(box)
				var dot := Label.new()
				dot.text = "•"
				dot.custom_minimum_size.x = 14
				dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
				UiTheme.apply_label(dot, 14, KIND_COLORS[kind])
				row.add_child(dot)
				_text(row, line.left(1).to_upper() + line.substr(1))
		box.add_child(HSeparator.new())


func _say_who() -> void:
	var nameless: bool = Session.seat.is_empty() and _name.text.strip_edges().is_empty()
	_host.text = "CREATE YOUR CHARACTER" if nameless else "PLAY"
	_continue.visible = not nameless
	if not Session.seat.is_empty():
		_continue.text = "Continue as %s" % (Session.seat.name if Session.seat.by_name else Session.seat.character)
	elif _name.text.strip_edges().is_empty():
		_continue.text = "Choose a name first, on the Character page"
	else:
		_continue.text = "Your own world on this PC, as %s" % _name.text.strip_edges()


func _on_tab(caption: String) -> void:
	if caption == "Settings":
		_show_page("")
		_open_settings()
	else:
		_show_page("" if _open_page == caption else caption)


## An empty name closes the page.
func _show_page(caption: String) -> void:
	if _page == null:
		return
	_open_page = caption
	_page.visible = not caption.is_empty()
	for key: String in _pages:
		_pages[key].visible = key == caption
	for key: String in _tabs:
		UiTheme.apply_plain(_tabs[key], key == caption)
	if caption == "What's new" and _pages[caption].get_child_count() == 1:
		_fill_updates(_pages[caption])
	_page_scroll.scroll_vertical = 0
	_preview.pause(caption != "Character")


func _open_settings() -> void:
	if _settings == null:
		_settings = SettingsMenu.new()
		_settings.settings_only = true
		add_child(_settings)
	_settings.show_settings()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _settings != null and _settings.open:
		_settings.back()
	elif not _open_page.is_empty():
		_show_page("")
	else:
		return
	get_viewport().set_input_as_handled()


func _appearance_panel(side: VBoxContainer) -> void:
	var catalog := load("res://game/character_catalog.gd")
	_model = _choice(side, "Body")
	for model_id in catalog.model_ids():
		_model.add_item(str(catalog.MODEL_LABELS[model_id]))
		_model.set_item_metadata(_model.item_count - 1, model_id)
		if str(model_id) == catalog.sanitize_model(Session.model_id):
			_model.select(_model.item_count - 1)
	_skin = _choice(side, "Skin tone")
	for tone_id in catalog.TONES:
		_skin.add_item(str(catalog.TONES[tone_id]))
		_skin.set_item_metadata(_skin.item_count - 1, tone_id)
		if str(tone_id) == catalog.sanitize_skin(Session.skin_id):
			_skin.select(_skin.item_count - 1)
	CharacterPreview.add_swatches(_skin.get_parent(), _skin, _skin.get_parent().get_child(0))
	_hair = _choice(side, "Hair")
	_hair_color = _choice(side, "Hair color")
	for color: String in catalog.HAIR_COLORS:
		_hair_color.add_item(color.capitalize())
		_hair_color.set_item_metadata(_hair_color.item_count - 1, color)
		var worn: String = catalog.hair_color_id(Session.hair_id)
		if color == (worn if not worn.is_empty() else catalog.DEFAULT_HAIR_COLOR):
			_hair_color.select(_hair_color.item_count - 1)
	CharacterPreview.add_swatches(_hair_color.get_parent(), _hair_color, _hair_color.get_parent().get_child(0), "Hair color", func(id: String) -> Color: return catalog.HAIR_COLORS[id])
	_hair_color.item_selected.connect(func(_index: int) -> void: _refresh_preview())
	_model.item_selected.connect(func(_index: int) -> void: _refresh_hair_and_preview())
	_skin.item_selected.connect(func(_index: int) -> void: _refresh_preview())
	_hair.item_selected.connect(func(_index: int) -> void: _refresh_preview())
	_refresh_hair_and_preview()


func _row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row


## Room under a caption. A width of 0 takes the space that is left.
func _cell(parent: Node, caption: String, width := 0.0) -> VBoxContainer:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 2)
	if width > 0.0:
		cell.custom_minimum_size.x = width
	else:
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(cell)
	var label := Label.new()
	label.text = caption
	UiTheme.apply_label(label, 12, UiTheme.MUTED)
	cell.add_child(label)
	return cell


func _field(parent: Node, caption: String, value: String, hint: String, width := 0.0) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = value
	edit.placeholder_text = hint
	UiTheme.apply_line_edit(edit)
	_cell(parent, caption, width).add_child(edit)
	return edit


func _choice(parent: Node, caption: String) -> OptionButton:
	var button := OptionButton.new()
	button.clip_text = true
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_dropdown(button)
	_cell(parent, caption).add_child(button)
	return button


## Everything stays reachable in small windows: both sides scroll when they have to.
func _fit() -> void:
	var view := get_viewport().get_visible_rect().size
	if view.x < 64.0 or view.y < 64.0 or _nav_scroll == null:
		return
	var edge := clampf(view.y * 0.05, 8.0, 56.0)
	var left := clampf(view.x * 0.05, 8.0, 90.0)
	_nav_scroll.position = Vector2(left, edge)
	_nav_scroll.size = Vector2(NAV_WIDTH + 12.0, view.y - edge * 2.0)
	_nav.custom_minimum_size.y = view.y - edge * 2.0
	if _page != null:
		var start := left + NAV_WIDTH + 28.0
		_page.position = Vector2(start, edge)
		_page.size = Vector2(minf(PAGE_WIDTH, view.x - start - minf(left, 24.0)), view.y - edge * 2.0)


## Starting over can not be undone, so it takes two presses.
func _on_new_character() -> void:
	if _fresh.text != FRESH_SURE:
		_fresh.text = FRESH_SURE
		_status.text = "This gives up your saved character for good. Press again if you are sure."
		await get_tree().create_timer(6.0).timeout
		_fresh.text = "New character"
		return
	_fresh.text = "New character"
	var address := _address.text.strip_edges()
	Session.address = address if not address.is_empty() else Session.DEFAULT_ADDRESS
	if Session.validate_port_text(_port.text).is_empty():
		Session.port = int(_port.text.strip_edges())
	Session.clear_local_identity()
	_status.text = "Your next game starts with a new character."


## PLAY: on with the game. A start file's game, or the player's own on this PC.
func _on_play_pressed() -> void:
	if Session.seat.is_empty():
		_on_here_pressed()
		return
	Session.address = Session.seat.address
	Session.port = Session.seat.port
	Session.character_id = Session.seat.character
	Session.dev_token = Session.seat.token
	Session.playtest_join = Session.seat.by_name
	Session.display_name = Session.seat.name
	Session.discriminator = Session.seat.number
	_set_busy(true)
	_connect_once()


func _on_here_pressed() -> void:
	var friend := _address.text
	_address.text = Session.DEFAULT_ADDRESS
	var complete := _read_form()
	_address.text = friend
	if not complete:
		if not Session.validate_display_name(_name.text.strip_edges()).is_empty():
			_show_page("Character")
		return
	_set_busy(true)
	if not Session.udp_port_free(Session.port):
		# A game is already running here, so join that one.
		_say("Joining the game already running on this PC")
		_connect_once()
		return
	_say("Starting the game")
	if Session.start_hosted_server(_world_path()) != OK:
		_on_failed("The game could not start its server.")
		return
	_load_world()
	_host_deadline = Time.get_ticks_msec() / 1000.0 + Session.HOST_START_TIMEOUT_SEC


func _wait_for_host() -> void:
	var report := Session.hosted_report_path()
	var line := FileAccess.get_file_as_string(report) if FileAccess.file_exists(report) else ""
	if line.begins_with("LISTENING"):
		_host_deadline = 0.0
		_connect_once()
	elif line.begins_with("FAIL") or Time.get_ticks_msec() / 1000.0 >= _host_deadline:
		_host_deadline = 0.0
		_on_failed("The game could not start its server. %s" % line)


func _set_busy(busy: bool) -> void:
	if busy:
		_show_page("")
		_busy_quit.disabled = false
		_busy_quit.modulate.a = 1.0
	_busy.visible = busy
	_nav_scroll.visible = not busy
	for button: Button in [_host, _here, _connect]:
		if button:
			button.disabled = busy


func _prepare_client_identity(parsed: Dictionary) -> void:
	var wants_dev := not Session.character_id.is_empty() or not Session.dev_token.is_empty() or Session.drive or Session.watch or Session.prod_watch
	var cli_name := str(parsed.get("display_name", "")).strip_edges()
	if wants_dev or (Session.allow_dev_auth and cli_name.is_empty()):
		Session.playtest_join = false
		return
	Session.playtest_join = true
	Session.load_client_settings()
	if not cli_name.is_empty():
		var split := Session.split_public_name(cli_name)
		Session.display_name = str(split.get("username", cli_name))
		if str(split.get("discriminator", "")).length() == 4:
			Session.discriminator = str(split.get("discriminator", ""))
	var cli_tag := str(parsed.get("discriminator", "")).strip_edges()
	if not cli_tag.is_empty():
		Session.discriminator = cli_tag
	var name_problem := Session.validate_display_name(Session.display_name)
	if not name_problem.is_empty():
		Session.last_fail_reason = name_problem
	var tag_problem := Session.validate_discriminator(Session.discriminator, true)
	if Session.last_fail_reason.is_empty() and not tag_problem.is_empty():
		Session.last_fail_reason = tag_problem


func _on_connect_pressed() -> void:
	if not _read_form():
		return
	_say("Connecting")
	_set_busy(true)
	_connect_once()


## Copies the form into Session. Returns false, with the reason shown, when something is not valid.
func _read_form() -> bool:
	var address_problem := Session.validate_address(_address.text)
	if not address_problem.is_empty():
		_status.text = address_problem
		return false
	var port_problem := Session.validate_port_text(_port.text)
	if not port_problem.is_empty():
		_status.text = port_problem
		return false
	var typed := Session.split_public_name(_name.text)
	var username := str(typed.get("username", _name.text)).strip_edges()
	var tag := _tag.text.strip_edges() if _tag else ""
	if tag.is_empty() and str(typed.get("discriminator", "")).length() == 4:
		tag = str(typed.get("discriminator", ""))
	_name.text = username
	if _tag:
		_tag.text = tag
	var name_problem := Session.validate_display_name(username)
	if not name_problem.is_empty():
		_status.text = name_problem
		return false
	var tag_problem := Session.validate_discriminator(tag, true)
	if not tag_problem.is_empty():
		_status.text = tag_problem
		return false
	Session.address = _address.text.strip_edges()
	Session.port = int(_port.text.strip_edges())
	Session.display_name = username
	Session.discriminator = tag
	if _model:
		Session.model_id = str(_model.get_item_metadata(_model.selected))
	if _skin:
		Session.skin_id = str(_skin.get_item_metadata(_skin.selected))
	if _hair and _hair.selected >= 0:
		Session.hair_id = _hair_id()
	Session.playtest_join = true
	Session.save_client_settings()
	return true


func _connect_once() -> void:
	if Session.playtest_join:
		var name_problem := Session.validate_display_name(Session.display_name)
		if not name_problem.is_empty():
			_on_failed(name_problem)
			return
		var tag_problem := Session.validate_discriminator(Session.discriminator, true)
		if not tag_problem.is_empty():
			_on_failed(tag_problem)
			return
		var credential_problem := Session.validate_credential(Session.credential)
		if not credential_problem.is_empty():
			_on_failed(credential_problem)
			return
	_load_world()
	_say("Loading the galaxy")
	_loading_then_connect = true


func _connect_now() -> void:
	_waiting = true
	var err := Session.start_client()
	if err != OK:
		_waiting = false
		var reason := Session.validate_address(Session.address)
		if reason.is_empty():
			reason = error_string(err)
		_on_failed(reason)


func _on_connected() -> void:
	_waiting = false
	var world := WarmUp.world(_world_path())
	if world != null:
		get_tree().change_scene_to_packed.call_deferred(world)
	else:
		get_tree().change_scene_to_file.call_deferred(_world_path())


func _hair_id() -> String:
	return "%s:%s" % [_hair.get_item_metadata(_hair.selected), _hair_color.get_item_metadata(_hair_color.selected)]


func _refresh_hair_and_preview() -> void:
	if _model == null or _hair == null:
		return
	var catalog := load("res://game/character_catalog.gd")
	var model_id := str(_model.get_item_metadata(_model.selected))
	var previous: String = catalog.hair_style(Session.hair_id)
	if _hair.selected >= 0:
		previous = str(_hair.get_item_metadata(_hair.selected))
	_hair.clear()
	for hair_id in catalog.hair_ids_for(model_id):
		_hair.add_item(str(catalog.HAIR_LABELS[hair_id]))
		_hair.set_item_metadata(_hair.item_count - 1, hair_id)
		if str(hair_id) == previous:
			_hair.select(_hair.item_count - 1)
	if _hair.selected < 0 and _hair.item_count > 0:
		_hair.select(0)
	_refresh_preview()


func _refresh_preview() -> void:
	if _preview == null or not _preview.has_method("show_appearance"):
		return
	if _model == null or _skin == null or _hair == null or _hair.selected < 0:
		return
	_preview.show_appearance(
		str(_model.get_item_metadata(_model.selected)),
		str(_skin.get_item_metadata(_skin.selected)),
		_hair_id()
	)


func _on_failed(reason: String) -> void:
	_waiting = false
	_loading_then_connect = false
	_loading_path = ""
	if Session.mode == "client" and Session.report_path.is_empty():
		# Started straight into a game that is not there: the menu offers the other ways in.
		Session.last_fail_reason = reason
		Session.mode = "menu"
		get_tree().reload_current_scene.call_deferred()
		return
	if _preview != null:
		_preview.pause(_open_page != "Character")
	if _scene != null:
		_scene.pause(false)
	Session.last_fail_reason = reason
	_set_busy(false)
	if _status:
		_status.text = "Connection failed: %s" % reason
	if not Session.report_path.is_empty():
		Session.write_report("FAIL connect %s" % reason)
		get_tree().quit(1)
