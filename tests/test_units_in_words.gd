extends RefCounted
## The owner asked what "h" meant, so time is written out in everything a player reads: "hours",
## "minutes", "days". Measuring units on instruments (m, °C, kPa, s) stay as they are.

## A number, or a place for one, followed by a short time unit.
const SHORT: String = "(%s|%d|%\\.[0-9]f|[0-9]|\\})[ \\x{00a0}]?(h|hr|hrs|min|mins|d)(?![\\w'\\-])"
## Data keys that are notes for us and citations, not words on the screen.
const NOT_READ: Array[String] = ["note", "notes", "source", "sources", "comment", "citation", "citations", "costa_2002"]


func test_data_writes_time_out() -> String:
	var short := RegEx.create_from_string(SHORT)
	var found: Array[String] = []
	var files: Array[String] = _files("res://data", ".json")
	for path: String in files:
		_walk(JSON.parse_string(FileAccess.get_file_as_string(path)), short, path.get_file(), found)
	if files.size() < 40:
		return "Only %d data files were read." % files.size()
	return "" if found.is_empty() else "Short time units: %s" % "; ".join(found.slice(0, 12))


func test_scripts_write_time_out() -> String:
	var short := RegEx.create_from_string(SHORT)
	var text := RegEx.create_from_string("\"((?:[^\"\\\\\\n]|\\\\.)*)\"")
	var clock := RegEx.create_from_string("%0[0-9]d|physics/")
	var found: Array[String] = []
	var files: Array[String] = _files("res://scripts", ".gd")
	for path: String in files:
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			if line.strip_edges().begins_with("#"):
				continue
			for quoted: RegExMatch in text.search_all(line):
				var said: String = quoted.get_string(1)
				if clock.search(said) == null and short.search(said) != null:
					found.append("%s: %s" % [path.get_file(), said])
	if files.size() < 300:
		return "Only %d scripts were read." % files.size()
	return "" if found.is_empty() else "Short time units: %s" % "; ".join(found.slice(0, 12))


func test_a_span_is_written_in_words() -> String:
	var cases: Dictionary = { 1.0 / 60.0: "1 minute", 0.25: "15 minutes", 1.0: "1 hour", 2.0: "2 hours",
		1.0 + 1.0 / 60.0: "1 hour 1 minute", 3.0 + 10.0 / 60.0: "3 hours 10 minutes", 24.0: "1 day", 36.0: "1.5 days" }
	for hours: float in cases:
		if Shuttle.span_text(hours) != cases[hours]:
			return "%s hours read '%s', not '%s'." % [hours, Shuttle.span_text(hours), cases[hours]]
	if Shuttle.days_text("1") != "1 day" or Shuttle.days_text("1.4") != "1.4 days":
		return "A count of days read wrong."
	return ""


static func _files(root: String, ending: String) -> Array[String]:
	var found: Array[String] = []
	for name: String in DirAccess.get_files_at(root):
		if name.ends_with(ending):
			found.append(root.path_join(name))
	for name: String in DirAccess.get_directories_at(root):
		found.append_array(_files(root.path_join(name), ending))
	return found


static func _walk(value: Variant, short: RegEx, where: String, found: Array[String]) -> void:
	if value is Dictionary:
		for key: String in value:
			if not key.begins_with("_") and not key in NOT_READ:
				_walk(value[key], short, where + "." + key, found)
	elif value is Array:
		for one: Variant in value:
			_walk(one, short, where, found)
	elif value is String and short.search(value) != null:
		found.append("%s: %s" % [where, value])
