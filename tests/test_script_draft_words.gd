extends RefCounted
## Slice 683: no line of text in a script still carries the draft tag. The data files have their own tests. A comment may
## keep the tag: it marks a number or a size that is still being tuned.

const ROOT: String = "res://scripts"
## Code lines that may hold the tag, by file, and why.
const MAY_HOLD_TAG: Dictionary[String, String] = {
	"res://scripts/ui/player_text.gd": "the tag itself, which this script takes off what the screen shows",
	"res://scripts/world/maybe_yard.gd": "a note about sizes and colors, which no script reads",
}
## The scan has to reach the whole folder, so a wrong path can't pass as "nothing found".
const FEWEST_SCRIPTS: int = 400


func test_no_script_text_is_a_draft() -> String:
	var paths: PackedStringArray = []
	_collect(ROOT, paths)
	if paths.size() < FEWEST_SCRIPTS:
		return "Only %d scripts found under %s." % [paths.size(), ROOT]
	var problems: PackedStringArray = []
	var held: Dictionary[String, int] = {}
	for path: String in paths:
		var text: String = FileAccess.get_file_as_string(path)
		if text == "":
			problems.append("%s is empty or can't be read." % path)
		if not text.contains(PlayerText.TAG):
			continue
		var lines: PackedStringArray = text.split("\n")
		for i: int in lines.size():
			if not _tag_in_code(lines[i]):
				continue
			held[path] = held.get(path, 0) + 1
			if not MAY_HOLD_TAG.has(path):
				problems.append("%s:%d still has the draft tag: %s" % [path, i + 1, lines[i].strip_edges()])
	for path: String in MAY_HOLD_TAG:
		if held.get(path, 0) != 1:
			problems.append("%s should hold the tag in one line of code, not %d. Update MAY_HOLD_TAG." % [path, held.get(path, 0)])
	return "\n".join(problems)


func test_the_scan_tells_text_from_comments() -> String:
	var tag: String = PlayerText.TAG
	var cases: Dictionary[String, bool] = {
		"\tpost(\"%s Hello.\")" % tag: true,
		"\tpost('Hello. %s')" % tag: true,
		"\tpost(\"#1 is due. %s\")" % tag: true,
		"\tpost(\"a \\\" # b %s\")" % tag: true,
		"## Sizes are %s." % tag: false,
		"\treturn \"Hello.\" # %s" % tag: false,
		"\treturn \"it's #1\" # %s" % tag: false,
		"\treturn \"Hello.\"": false,
	}
	for line: String in cases:
		if _tag_in_code(line) != cases[line]:
			return "Expected %s for: %s" % [cases[line], line]
	return ""


## True when the tag stands in the line before a comment starts. A # inside quotes doesn't start one.
func _tag_in_code(line: String) -> bool:
	var at: int = line.find(PlayerText.TAG)
	if at < 0:
		return false
	var quote: String = ""
	var i: int = 0
	while i < at:
		var c: String = line[i]
		if quote != "":
			if c == "\\":
				i += 1
			elif c == quote:
				quote = ""
		elif c == "#":
			return false
		elif c == "\"" or c == "'":
			quote = c
		i += 1
	return true


func _collect(folder: String, into: PackedStringArray) -> void:
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() == "gd":
			into.append(folder.path_join(file))
	for child: String in DirAccess.get_directories_at(folder):
		_collect(folder.path_join(child), into)
