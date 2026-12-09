extends RefCounted
## Subset arguments for the test runner (slice 238).


const TestFilter: GDScript = preload("res://tests/helpers/test_filter.gd")
const FILES: Array[String] = ["test_gauge.gd", "test_gauge_blocks.gd", "test_rover.gd"]


func test_no_arguments_is_a_full_run() -> String:
	var parsed: Dictionary = TestFilter.parse(PackedStringArray())
	if parsed["error"] != "" or not (parsed["patterns"] as Array).is_empty():
		return "got %s" % parsed
	return ""


func test_several_values_are_collected() -> String:
	var parsed: Dictionary = TestFilter.parse(PackedStringArray(["--only=gauge,rover", "--only=test_x.gd"]))
	if parsed["error"] != "" or parsed["patterns"] != ["gauge", "rover", "test_x.gd"]:
		return "got %s" % parsed
	return ""


func test_bad_arguments_are_errors() -> String:
	for arg: String in ["--onyl=x", "--only=", "--only", "--only=a,", "--only= ", "gauge"]:
		if TestFilter.parse(PackedStringArray([arg]))["error"] == "":
			return "'%s' was accepted" % arg
	if TestFilter.parse(PackedStringArray(), PackedStringArray(["--only=gauge"]))["error"] == "":
		return "--only without the `--` separator was accepted"
	return ""


func test_substring_glob_and_name_select_files() -> String:
	var cases: Dictionary = {
		"gauge": ["test_gauge.gd", "test_gauge_blocks.gd"],
		"test_gauge.gd": ["test_gauge.gd"],
		"test_*r.gd": ["test_rover.gd"],
	}
	for pattern: String in cases:
		var picked: Dictionary = TestFilter.select(PackedStringArray(FILES), [pattern] as Array[String])
		if picked["error"] != "" or picked["files"] != cases[pattern]:
			return "'%s' gave %s" % [pattern, picked]
	var both: Dictionary = TestFilter.select(PackedStringArray(FILES), ["rover", "gauge", "blocks"] as Array[String])
	if both["files"] != FILES:
		return "overlapping patterns gave %s" % both
	return ""


func test_question_mark_matches_exactly_one_character() -> String:
	var cases: Dictionary = {
		"test_rove?.gd": ["test_rover.gd"],
		"test_?????.gd": ["test_gauge.gd", "test_rover.gd"],
		"test_g?uge*": ["test_gauge.gd", "test_gauge_blocks.gd"],
	}
	for pattern: String in cases:
		var picked: Dictionary = TestFilter.select(PackedStringArray(FILES), [pattern] as Array[String])
		if picked["error"] != "" or picked["files"] != cases[pattern]:
			return "'%s' gave %s" % [pattern, picked]
	# Not zero or two characters, and a glob covers the whole name, unlike a substring.
	for pattern: String in ["test_rover?.gd", "test_rov?.gd", "rove?"]:
		if TestFilter.select(PackedStringArray(FILES), [pattern] as Array[String])["error"] == "":
			return "'%s' matched a file" % pattern
	return ""


func test_any_unmatched_pattern_is_an_error() -> String:
	for patterns: Array in [["nothing"], ["gauge", "nothing"], ["gauge*"]]:
		var typed: Array[String] = []
		typed.assign(patterns)
		var picked: Dictionary = TestFilter.select(PackedStringArray(FILES), typed)
		if picked["error"] == "" or not (picked["files"] as Array).is_empty():
			return "%s gave %s" % [patterns, picked]
	return ""
