extends SceneTree

const SessionScript = preload("res://net/session.gd")

var _failures := 0
var Session: Node
var BuildInfo: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Session = root.get_node("Session")
	BuildInfo = root.get_node("BuildInfo")
	_test_export_presets()
	_test_connection_validation()
	_test_identity_and_version()
	_test_missing_optional_icon()
	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var line := "OK" if _failures == 0 else "FAIL %d" % _failures
	var file := FileAccess.open(results.path_join("distribution.txt"), FileAccess.WRITE)
	if file:
		file.store_string(line)
	print(line)
	quit(0 if _failures == 0 else 1)


func _test_export_presets() -> void:
	_check(FileAccess.file_exists("res://export_presets.cfg"), "export presets exist")
	var text := FileAccess.get_file_as_string("res://export_presets.cfg")
	_check(text.contains("name=\"Windows Client\""), "windows client preset exists")
	_check(text.contains("binary_format/architecture=\"x86_64\""), "windows client targets x86_64")
	_check(text.contains("name=\"Windows Server\""), "windows server preset exists")
	_check(text.contains("name=\"Linux Server\""), "linux server preset exists")
	_check(text.contains("dedicated_server=true"), "server presets are dedicated")
	_check(text.contains("assets/Low Poly Icon Pack/*"), "source icon pack is excluded from export")
	_check(text.contains("tests/*"), "tests are excluded from export")
	_check(not text.contains("dev-alpha"), "export presets contain no development token")


func _test_connection_validation() -> void:
	_check(Session.validate_address("") == "Enter a server address.", "empty address is rejected")
	_check(Session.validate_address("bad host") != "", "address with spaces is rejected")
	_check(Session.validate_address("example.com") == "", "hostname is accepted")
	_check(Session.validate_address("203.0.113.10") == "", "ipv4 address is accepted")
	_check(Session.validate_port_text("7777") == "", "default port is accepted")
	_check(Session.validate_port_text("0") != "", "port 0 is rejected")
	_check(Session.validate_port_text("abc") != "", "non-numeric port is rejected")
	_check(Session.validate_display_name("A") != "", "short character name is rejected")
	_check(Session.validate_display_name("Morgan") == "", "plain character name is accepted")
	_check(Session.validate_display_name("bad/name") != "", "character name with slash is rejected")
	_check(Session.validate_discriminator("7447") == "", "four digit player number is accepted")
	_check(Session.validate_discriminator("12") != "", "short player number is rejected")
	_check(Session.public_name("idlespoon", "7447") == "idlespoon #7447", "public name keeps exact spelling and number")
	var split: Dictionary = Session.split_public_name("idlespoon #0007")
	_check(str(split.get("username", "")) == "idlespoon" and str(split.get("discriminator", "")) == "0007", "saved public name splits into username and number")
	var parsed := SessionScript.parse_args(PackedStringArray(["--client", "--address", "play.example", "--port", "7777"]))
	_check(str(parsed.address) == "play.example" and int(parsed.port) == 7777, "command-line address and port still parse")
	_check(SessionScript.launch_mode(SessionScript.parse_args(PackedStringArray()), false) == "menu", "windowed launch still opens the menu")
	var named := SessionScript.parse_args(PackedStringArray(["--client", "--address", "play.example", "--name", "Morgan", "--profile", "alpha_1", "--protocol", "8"]))
	_check(str(named.display_name) == "Morgan" and str(named.profile) == "alpha_1" and int(named.protocol) == 8, "playtest command-line identity parses")
	_check(SessionScript.validate_credential("") == "", "empty credential means a new character")
	_check(SessionScript.validate_credential("abcd") != "", "short credential is rejected")
	_check(SessionScript.validate_credential("0123456789abcdef0123456789abcdef") == "", "issued credential format is accepted")
	_check(not OS.has_feature("template"), "development runs are not export templates")


func _test_identity_and_version() -> void:
	_check(BuildInfo.VERSION == "0.1.1b.R3" and BuildInfo.PROTOCOL == 15, "build and protocol versions are set")
	var persist: Node = root.get_node("Persist")
	var dir := ProjectSettings.globalize_path("res://").path_join("tests/results/dist_identity")
	_wipe(dir)
	DirAccess.make_dir_recursive_absolute(dir)
	persist._store = load("res://net/persistence/json_persist_store.gd").new()
	_check(persist._store.open(dir) == OK, "identity store opens")
	persist._booted = true
	persist._peer_character.clear()
	persist._character_peer.clear()
	var created: Dictionary = persist.claim_playtest(2, "Morgan", "", "7447")
	_check(bool(created.get("ok", false)), "new playtest character is issued")
	_check(str(created.get("public_name", "")) == "Morgan #7447", "new character reserves the requested number")
	var credential := str(created.get("credential", ""))
	_check(SessionScript.validate_credential(credential) == "", "server issues a credential")
	var cid := str(created.get("character_id", ""))
	persist.release_peer(2)
	var taken: Dictionary = persist.claim_playtest(6, "Morgan", "", "7447")
	_check(not bool(taken.get("ok", false)) and str(taken.get("reason", "")) == "name_taken", "reserved username and number stay unique")
	var other_tag: Dictionary = persist.claim_playtest(7, "Morgan", "", "7448")
	_check(bool(other_tag.get("ok", false)), "same username can reserve a different number")
	persist.release_peer(7)
	var wrong: Dictionary = persist.claim_playtest(3, "Morgan", "not-the-credential")
	_check(not bool(wrong.get("ok", false)), "wrong credential cannot load the character")
	var resumed: Dictionary = persist.claim_playtest(4, "Morgan", credential)
	_check(bool(resumed.get("ok", false)) and str(resumed.get("character_id", "")) == cid, "same credential restores the character")
	_check(str(resumed.get("public_name", "")) == "Morgan #7447", "saved credential keeps the reserved public name")
	var dup: Dictionary = persist.claim_playtest(5, "Other", credential)
	_check(not bool(dup.get("ok", false)) and str(dup.get("reason", "")) == "character_online", "duplicate character login is rejected")
	persist.release_peer(4)
	persist._store.close()
	persist._booted = false
	persist._store = null


func _test_missing_optional_icon() -> void:
	var icons: Node = root.get_node("IconRegistry")
	var fallback: Texture2D = icons.get_texture("general.fallback")
	var missing: Texture2D = icons.get_texture("does.not.exist")
	_check(fallback != null and missing != null, "missing optional icon uses the fallback")


func _wipe(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name != "." and name != "..":
			var full := path.path_join(name)
			if dir.current_is_dir():
				_wipe(full)
				DirAccess.remove_absolute(full)
			else:
				DirAccess.remove_absolute(full)
		name = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(path)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ", message)
		return
	printerr("FAIL ", message)
	_failures += 1
