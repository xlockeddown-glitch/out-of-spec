extends RefCounted
## Slice 674: the finished everyday talk of every person with a file of their own. The files are
## read raw, because DataManager takes the draft tag off as it loads them. The folder is listed,
## so a new person is checked from the first day.

const FOLDER: String = "res://data"
const PEOPLE: int = 15
## Text that may keep the tag, and why. Nothing else may.
const MAY_KEEP_TAG: Dictionary[String, String] = {
	"_note": "for whoever edits the file: moods, chances and strengths still to be tuned",
}
## The {fields} the code fills in, line by line, in the order they stand. A line not named here has
## none. The talk box and the phone show these lines as they are, so today no line has any.
const FIELDS: Dictionary[String, Array] = {}
## How many percent signs a line has. They are plain text ("10 %"), never a mark to fill in.
const PERCENTS: Dictionary[String, int] = {
	"lin/quests/3/rewards/phone": 1,
}
## Where a person speaks. Left out on purpose: a mood's `reason` (the same event may give two people,
## or a mood and its trigger, the same reason), a quest's step text (the same job is the same words),
## and the player's own buttons.
const SPOKEN: Array[String] = [
	"^\\w+/after/\\d+/lines/\\d+$",
	"^\\w+/moods/\\w+/(lines|friend_lines)/\\d+$",
	"^\\w+/choices/\\d+/replies/",
	"^\\w+/gifts/(replies|dishes)/",
	"^\\w+/(memory_lines|stages|errand_lines)/",
	"^\\w+/leaving_line$",
	"^\\w+/quests/\\d+/(offer_line|rewards/phone)$",
]


func _files() -> Array[String]:
	var out: Array[String] = []
	for file: String in DirAccess.get_files_at(FOLDER):
		if file.begins_with("character_") and file.get_extension() == "json":
			out.append(file)
	return out


func _person(file: String) -> Dictionary:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s/%s" % [FOLDER, file]))
	return raw if raw is Dictionary else {}


## Every text under `value`, as "path" -> text. Keys that may keep the tag are left out.
func _walk(value: Variant, path: String, out: Dictionary[String, String]) -> void:
	if value is String:
		out[path] = value
	elif value is Array:
		for i: int in (value as Array).size():
			_walk(value[i], "%s/%d" % [path, i], out)
	elif value is Dictionary:
		for key: String in value:
			if not key in MAY_KEEP_TAG:
				_walk(value[key], "%s/%s" % [path, key], out)


func _lines() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	for file: String in _files():
		_walk(_person(file), file.get_basename().trim_prefix("character_"), out)
	return out


func _spoken(lines: Dictionary[String, String]) -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	for pattern: String in SPOKEN:
		var find := RegEx.create_from_string(pattern)
		for path: String in lines:
			if find.search(path) != null:
				out[path] = lines[path]
	return out


func test_no_line_still_has_the_draft_tag() -> String:
	if _files().size() < PEOPLE:
		return "Only %d people were read." % _files().size()
	var lines: Dictionary[String, String] = _lines()
	if lines.size() < 1000:
		return "Only %d lines were read." % lines.size()
	for path: String in lines:
		if PlayerText.TAG in lines[path]:
			return "%s is still a draft: %s" % [path, lines[path]]
	return ""


func test_every_line_has_the_marks_the_code_fills() -> String:
	var lines: Dictionary[String, String] = _lines()
	for path: String in FIELDS.keys() + PERCENTS.keys():
		if not path in lines:
			return "%s is gone." % path
	var find := RegEx.create_from_string("\\{(\\w+)\\}")
	for path: String in lines:
		var text: String = lines[path]
		var want: Array[String] = []
		want.assign(FIELDS.get(path, []))
		var got: Array[String] = []
		for found: RegExMatch in find.search_all(text):
			got.append(found.get_string(1))
		if got != want or text.count("{") != want.size() or text.count("}") != want.size():
			return "%s has the fields %s, not %s: %s" % [path, got, want, text]
		if text.count("%") != int(PERCENTS.get(path, 0)):
			return "%s has %d percent signs, not %d: %s" % [path, text.count("%"), int(PERCENTS.get(path, 0)), text]
	return ""


func test_nobody_says_the_same_line_twice() -> String:
	var spoken: Dictionary[String, String] = _spoken(_lines())
	if spoken.size() < 500:
		return "Only %d spoken lines were read." % spoken.size()
	var said: Dictionary[String, String] = {}
	for path: String in spoken:
		var line: String = spoken[path].replace(PlayerText.TAG, "").strip_edges().to_lower()
		if line == "":
			return "%s says nothing." % path
		if line in said:
			return "%s and %s are the same line: %s" % [said[line], path, spoken[path]]
		said[line] = path
	return ""


func test_no_list_of_lines_is_empty() -> String:
	for file: String in _files():
		var person: Dictionary = _person(file)
		var moods: Dictionary = person.get("moods", {})
		if moods.is_empty():
			return "%s has no moods." % file
		for mood: String in moods:
			for list: String in ["lines", "friend_lines"]:
				if (moods[mood].get(list, []) as Array).is_empty():
					return "%s: the mood '%s' has no %s." % [file, mood, list]
		for choice: Dictionary in person.get("choices", []):
			if (choice.get("replies", {}) as Dictionary).is_empty():
				return "%s: '%s' has no replies." % [file, choice.get("id", "")]
		for group: String in ["liked", "disliked"]:
			if (person["gifts"]["dishes"].get(group, {}) as Dictionary).is_empty():
				return "%s has no line for a dish that is %s." % [file, group]
		if (person.get("memory_lines", {}) as Dictionary).is_empty():
			return "%s has no memory lines." % file
	return ""
