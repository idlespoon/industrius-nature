extends SceneTree

## The notes under "What's new": every file is well formed, and a branch that changes the game brings one.

const Updates = preload("res://game/updates.gd")
const SHARED := "origin/claude/project-thread-7j9lf4"
const GAME := ["scenes", "net", "game", "items", "art", "project.godot"]

var _failures := 0


func _initialize() -> void:
	_test_reader()
	_test_files()
	_test_branch()
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _test_reader() -> void:
	var good := "2026-12-26_0115_saber-off.txt"
	_check(Updates.read(good, "build: 0.2.0a\nadded: A thing.\nfixed: Another.").problems.is_empty(), "a proper note is accepted")
	_check(Updates.read(good, "none: only tests").problems.is_empty(), "a note without anything for players is accepted")
	_check(Updates.read(good, "build: 1").date == "December 26, 2026", "the date comes from the name")
	for bad: Array in [["saber.txt", "build: 1\nadded: A."], ["2026-13-26_0115_a.txt", "build: 1\nadded: A."], ["2026-12-26_0115_Saber.txt", "build: 1\nadded: A."],
			[good, "added: No build."], [good, "build: 1"], [good, "build: 1\nnew: A."], [good, "build: 1\nadded:"], [good, "build: 1\nadded: " + "x".repeat(201)],
			[good, "build: 1\nadded: See player.gd."], [good, "build: 1\nadded: A.\nnone: b"], [good, ""], [good, "added: A.\nbuild: 1"]]:
		_check(not Updates.read(bad[0], bad[1]).problems.is_empty(), "refused: %s %s" % [bad[0], str(bad[1]).left(30).c_escape()])


func _test_files() -> void:
	var names := Updates.files()
	_check(names.size() > 0, "%d notes found" % names.size())
	for file in names:
		var entry := Updates.read(file, FileAccess.get_file_as_string(Updates.FOLDER.path_join(file)))
		for problem: String in entry.problems:
			_check(false, "updates/%s: %s" % [file, problem])
	var shown := Updates.history()
	_check(shown.size() > 1 and str(shown[-1].build).begins_with("0.0."), "the list goes back to the first builds")
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	if not presets.is_empty():
		_check(presets.count("include_filter=\"") == presets.count("updates/*.txt"), "packaged games carry the notes")


## Only where git and the shared branch are at hand, so not in a plain copy of the game.
func _test_branch() -> void:
	var root_dir := ProjectSettings.globalize_path("res://")
	if not (FileAccess.file_exists("res://.git") or DirAccess.dir_exists_absolute(root_dir.path_join(".git"))):
		print("NOTE no repository here, so changes are not compared")
		return
	var out: Array = []
	if OS.execute("git", ["-C", root_dir, "merge-base", "HEAD", SHARED], out) != 0:
		print("NOTE the shared branch is not here, so changes are not compared")
		return
	var base := str(out[0]).strip_edges()
	out.clear()
	if OS.execute("git", ["-C", root_dir, "diff", "--name-only", base, "--"] + GAME, out) != 0:
		print("NOTE git could not compare, so changes are not compared")
		return
	var changed := 0
	for path in str(out[0]).split("\n", false):
		if not path.strip_edges().ends_with(".import") and not path.strip_edges().ends_with(".uid"):
			changed += 1
	out.clear()
	OS.execute("git", ["-C", root_dir, "diff", "--name-only", "--diff-filter=A", base, "--", "updates"], out)
	var notes := str(out[0]).count(".txt")
	out.clear()
	OS.execute("git", ["-C", root_dir, "ls-files", "--others", "--exclude-standard", "--", "updates"], out)
	notes += str(out[0]).count(".txt")
	_check(changed == 0 or notes > 0, "%d game files changed since the shared branch, %d notes in updates/ (see updates/README.md)" % [changed, notes])


func _check(good: bool, what: String) -> void:
	if good:
		print("PASS ", what)
		return
	printerr("FAIL ", what)
	_failures += 1
