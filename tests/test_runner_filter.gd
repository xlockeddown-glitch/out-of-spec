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


func test_a_mixed_order_is_asked_for_by_a_number_or_reverse() -> String:
	for word: String in ["0", "7", "-3", "reverse"]:
		var parsed: Dictionary = TestFilter.parse(PackedStringArray(["--shuffle=" + word, "--only=gauge"]))
		if parsed["error"] != "" or parsed["shuffle"] != word or parsed["patterns"] != ["gauge"]:
			return "'%s' gave %s" % [word, parsed]
	if TestFilter.parse(PackedStringArray())["shuffle"] != "":
		return "A normal run must keep name order."
	for args: Array in [["--shuffle"], ["--shuffle="], ["--shuffle=x"], ["--shuffle=1.5"], ["--shuffle=07"], ["--shuffle=1", "--shuffle=2"]]:
		if TestFilter.parse(PackedStringArray(args))["error"] == "":
			return "%s was accepted" % [args]
	if TestFilter.parse(PackedStringArray(), PackedStringArray(["--shuffle=1"]))["error"] == "":
		return "--shuffle without the `--` separator was accepted"
	return ""


## The same number gives the same order, whatever order the files are listed in, and leaving
## files out keeps the rest in place, so --only can halve a list of suspects.
func test_a_mixed_order_repeats_and_survives_leaving_files_out() -> String:
	var names: PackedStringArray = []
	for i: int in 40:
		names.append("test_%02d.gd" % i)
	var turned: PackedStringArray = names.duplicate()
	turned.reverse()
	if TestFilter.mix(turned, "") != names or TestFilter.mix(names, "reverse") != turned:
		return "No number means name order, and reverse means the other way round."
	var mixed: PackedStringArray = TestFilter.mix(names, "7")
	if mixed == names or mixed == TestFilter.mix(names, "8") or TestFilter.mix(turned, "7") != mixed:
		return "7 must give one order of its own, got %s" % mixed
	var half: PackedStringArray = names.slice(0, 20)
	var kept: PackedStringArray = PackedStringArray(Array(mixed).filter(func(file: String) -> bool: return file in half))
	if kept.size() != 20 or TestFilter.mix(half, "7") != kept:
		return "Leaving files out must keep the others in order."
	return ""
