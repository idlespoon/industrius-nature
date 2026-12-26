extends RefCounted

## What's new in the game: one small text file for every change, see updates/README.md for the rules.

const FOLDER := "res://updates"
const KINDS := ["added", "changed", "fixed", "removed"]
const LONGEST := 200
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
## Words that belong in the repository, not in front of a player.
const NOT_FOR_PLAYERS := [".gd", ".tscn", ".gltf", "res://", "_test", "claude/", "http"]


static func files(folder := FOLDER) -> PackedStringArray:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".txt"):
			found.append(file)
	found.sort()
	return found


## {"build", "date", "none", "lines": [{"kind", "text"}], "problems": []}
static func read(file: String, text: String) -> Dictionary:
	var out := {"file": file, "build": "", "date": "", "none": "", "lines": [], "problems": []}
	var shape := RegEx.create_from_string("^(\\d{4})-(\\d{2})-(\\d{2})_(\\d{2})(\\d{2})_[a-z0-9]+(-[a-z0-9]+)*\\.txt$")
	var name := shape.search(file)
	if name == null:
		out.problems.append("the name must look like 2026-12-26_0115_saber-off.txt")
	else:
		var month := int(name.get_string(2))
		var day := int(name.get_string(3))
		if month < 1 or month > 12 or day < 1 or day > 31 or int(name.get_string(4)) > 23 or int(name.get_string(5)) > 59:
			out.problems.append("the name holds a date or time that does not exist")
		else:
			out.date = "%s %d, %s" % [MONTHS[month - 1], day, name.get_string(1)]
	for line: String in text.replace("\r", "").split("\n"):
		line = line.strip_edges().trim_prefix("\ufeff")
		if line.is_empty():
			continue
		var kind := line.get_slice(":", 0)
		var words := line.substr(kind.length() + 1).strip_edges()
		if not line.contains(":") or not (kind in KINDS or kind in ["build", "none"]):
			out.problems.append("a line must start with build:, added:, changed:, fixed:, removed: or none:, not \"%s\"" % line.left(40))
		elif words.is_empty():
			out.problems.append("nothing follows \"%s:\"" % kind)
		elif words.length() > LONGEST:
			out.problems.append("%d characters, at most %d: \"%s...\"" % [words.length(), LONGEST, words.left(40)])
		elif kind == "build":
			if not out.build.is_empty() or not out.lines.is_empty():
				out.problems.append("one build line, and it comes first")
			out.build = words
		elif kind == "none":
			out.none = words
		else:
			for bad: String in NOT_FOR_PLAYERS:
				if words.contains(bad):
					out.problems.append("\"%s\" is not for players: \"%s...\"" % [bad, words.left(40)])
			out.lines.append({"kind": kind, "text": words})
	if out.none.is_empty():
		if out.build.is_empty():
			out.problems.append("the build line is missing")
		if out.lines.is_empty():
			out.problems.append("no change is described")
	elif not out.lines.is_empty():
		out.problems.append("either none: or changes, not both")
	return out


## Newest first: {"build", "date", "added": [], "changed": [], "fixed": [], "removed": []}. Files of one build
## and day are shown together.
static func history(folder := FOLDER) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var names := files(folder)
	names.reverse()
	for file in names:
		var entry := read(file, FileAccess.get_file_as_string(folder.path_join(file)))
		if entry.lines.is_empty():
			continue
		if out.is_empty() or out[-1].build != entry.build or out[-1].date != entry.date:
			out.append({"build": entry.build, "date": entry.date, "added": [], "changed": [], "fixed": [], "removed": []})
		for line: Dictionary in entry.lines:
			out[-1][line.kind].append(line.text)
	return out
