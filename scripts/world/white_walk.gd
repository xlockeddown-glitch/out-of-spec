class_name WhiteWalk
extends RefCounted
static var _lines: Dictionary = {}


static func line(key: String) -> String:
	if _lines.is_empty():
		_lines = JSON.parse_string(FileAccess.get_file_as_string("res://data/white_walk.json"))
	return _lines[key]
