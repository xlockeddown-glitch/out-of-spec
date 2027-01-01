extends RefCounted
## Slice 681: the finished words of Breakfast at Sunset, your own moon and the station's gifts. The
## files are read raw, because DataManager takes the draft tag off as it loads them.

const FILES: Array[String] = ["breakfast_at_sunset", "own_moon", "station_gifts"]
## A note for whoever tunes the file. Players never read it, so it may keep the tag.
const NOTE: String = "_note"
const TAG: String = "[PLACEHOLDER"
## The {fields} and percent marks of each line, in order. The scripts fill them in. A line that isn't
## here has none. A new value in a script has to be added here too.
const MARKS: Dictionary[String, String] = {
	"breakfast_at_sunset/lines/sign": "%s %s",
	"breakfast_at_sunset/lines/first": "%s",
	"breakfast_at_sunset/lines/next": "%s",
	"breakfast_at_sunset/lines/relay_alone": "%s",
	"breakfast_at_sunset/lines/relay_call": "%s",
	"breakfast_at_sunset/lines/day_done": "%s %s",
	"breakfast_at_sunset/lines/rate_done": "%s",
	"breakfast_at_sunset/lines/count": "%s",
	"breakfast_at_sunset/lines/question": "%s",
	"breakfast_at_sunset/lines/pick_day": "%s %s",
	"breakfast_at_sunset/lines/pick_rate": "%s",
	"breakfast_at_sunset/lines/wrong": "%s %s",
	"breakfast_at_sunset/lines/solved": "%s %s %s",
	"own_moon/lines/short": "%s %s",
	"own_moon/lines/not_full": "%s",
	"own_moon/lines/jar": "%s %s",
	"own_moon/lines/last_word": "%s",
	"own_moon/lines/sold": "%s %s",
	"own_moon/lines/deed_by": "%s %s",
	"own_moon/lines/deed_comes": "%s",
	"own_moon/lines/deed_here": "%s",
	"own_moon/lines/deed_when": "%s",
	"own_moon/lines/post_wait": "%s %s",
	"own_moon/lines/post": "%s",
	"own_moon/lines/trip_title": "%s",
	"own_moon/lines/trip_near": "%s",
	"own_moon/lines/trip_book": "%s",
	"own_moon/lines/trip_not_yet": "%s %s",
	"own_moon/lines/trip_late": "%s",
	"own_moon/lines/booked": "%s %s %s %s",
	"own_moon/lines/trip_over": "%s",
	"own_moon/lines/flag_already": "%s",
	"own_moon/lines/plaque_paint": "%s",
	"own_moon/lines/plaque": "%s %s %s",
	"own_moon/lines/planted": "%s",
	"own_moon/lines/deed_landing": "%s",
	"own_moon/on_its_way/0": "%s",
	"own_moon/on_its_way/1": "%s",
	"own_moon/pebble/0": "%s",
	"own_moon/pebble/1": "%s",
	"own_moon/pebble/2": "%s",
	"own_moon/pebble/3": "%s",
	"own_moon/pebble/4": "%s",
	"own_moon/arrived": "%s %s",
	"station_gifts/words/short": "%s %s",
	"station_gifts/words/for_good": "%s",
	"station_gifts/words/to_go": "%s",
	"station_gifts/words/building": "%s",
	"station_gifts/words/standing": "%s",
	"station_gifts/words/morning": "%s %s",
	"station_gifts/words/plate": "%s %s",
	"station_gifts/words/scaffold": "%s",
	"station_gifts/gifts/2/press": "%s",
}


## Every text under `value`, as "path" -> text, without the notes.
func _walk(value: Variant, path: String, out: Dictionary[String, String]) -> void:
	if value is String:
		out[path] = value
	elif value is Array:
		for i: int in (value as Array).size():
			_walk(value[i], "%s/%d" % [path, i], out)
	elif value is Dictionary:
		for key: String in value:
			if key != NOTE:
				_walk(value[key], "%s/%s" % [path, key], out)


func _lines() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	for file: String in FILES:
		_walk(JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file)), file, out)
	return out


func _marks(text: String) -> String:
	var found: PackedStringArray = []
	for hit: RegExMatch in RegEx.create_from_string("\\{\\w+\\}|%(?:[+]?[\\d.]*[sdf]|%)?").search_all(text):
		found.append(hit.get_string())
	return " ".join(found)


func test_no_line_is_a_draft() -> String:
	var lines: Dictionary[String, String] = _lines()
	for file: String in FILES:
		if not lines.keys().any(func(path: String) -> bool: return path.begins_with(file + "/")):
			return "no text found in %s" % file
	for path: String in lines:
		if lines[path].contains(TAG) or lines[path] != lines[path].strip_edges():
			return "%s is still a draft: '%s'" % [path, lines[path]]
	return ""


func test_each_line_keeps_its_fields() -> String:
	var lines: Dictionary[String, String] = _lines()
	for path: String in MARKS:
		if not lines.has(path):
			return "%s is gone" % path
	for path: String in lines:
		if _marks(lines[path]) != MARKS.get(path, ""):
			return "%s has the fields '%s', not '%s'" % [path, _marks(lines[path]), MARKS.get(path, "")]
	return ""


## A person's first line is always the one said on the gift's first morning. The evening before, it was
## still a scaffold, so that line can't tell of using it then.
func test_first_lines_fit_the_first_morning() -> String:
	var seen: int = 0
	for id: String in StationGifts.ids():
		var people: Dictionary = StationGifts.row(id)["people"]
		for who: String in people:
			var first: String = people[who][0]
			if StationGifts.said_by(who, {id: {"by": "Ada", "day": 4}}, 5, 1) != first:
				return "%s doesn't start with their first line about %s" % [who, id]
			seen += 1
			for word: String in ["yesterday", "last night", "every day", "keep going", "always"]:
				if first.to_lower().contains(word):
					return "%s says '%s' on the first morning of %s" % [who, word, id]
	return "" if seen >= 10 else "only %d first lines" % seen
