extends SceneTree
## godot -s tools/arms/sub.gd -- edits.json : exact single-match replacements that keep line endings.
func _initialize() -> void:
	var edits: Array = str_to_var(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	for e: Array in edits:
		var path := "res://" + str(e[0])
		var t := FileAccess.get_file_as_string(path)
		var crlf := t.contains("\r\n")
		t = t.replace("\r\n", "\n")
		if t.count(e[1]) != 1:
			print("!! ", path, " matches=", t.count(e[1]), " :: ", str(e[1]).left(80))
			continue
		t = t.replace(e[1], e[2])
		if crlf: t = t.replace("\n", "\r\n")
		FileAccess.open(path, FileAccess.WRITE).store_string(t)
	quit()
