extends RefCounted
## Argument parsing and file selection for run_tests.gd subset runs (slice 238).
## No arguments means the full suite. Anything not understood is an error, so a typo can
## never turn into a full (or empty) run that looks like the one asked for.


const OPTION: String = "--only="
const USAGE: String = "usage: ... --script res://tests/run_tests.gd -- --only=<name|substring|glob>[,...]"


## user_args are those after `--`; engine_args are the rest of the command line.
## Returns {"patterns": Array[String], "error": String}; no patterns and no error is a full run.
static func parse(user_args: PackedStringArray, engine_args: PackedStringArray = PackedStringArray()) -> Dictionary:
	var patterns: Array[String] = []
	for arg: String in engine_args:
		if arg.begins_with("--only"):
			return _error("'%s' must come after `--`" % arg)
	for arg: String in user_args:
		if not arg.begins_with(OPTION):
			return _error("unknown argument '%s'" % arg)
		for value: String in arg.substr(OPTION.length()).split(",", true):
			if value.strip_edges().is_empty():
				return _error("empty value in '%s'" % arg)
			patterns.append(value.strip_edges())
	return {"patterns": patterns, "error": ""}


## A pattern with * or ? is a glob over the whole file name; otherwise it is a substring.
## Every pattern must match at least one file. Returns {"files": Array[String], "error": String},
## with the files in the order given and each listed once.
static func select(files: PackedStringArray, patterns: Array[String]) -> Dictionary:
	var chosen: Array[String] = []
	var unmatched: Array[String] = patterns.duplicate()
	for file: String in files:
		for pattern: String in patterns:
			var is_glob: bool = pattern.contains("*") or pattern.contains("?")
			if file.match(pattern) if is_glob else file.contains(pattern):
				unmatched.erase(pattern)
				if not chosen.has(file):
					chosen.append(file)
	if not unmatched.is_empty():
		return {"files": [] as Array[String], "error": "no test file matches '%s'" % "', '".join(unmatched)}
	return {"files": chosen, "error": ""}


static func _error(message: String) -> Dictionary:
	return {"patterns": [] as Array[String], "error": "%s; %s" % [message, USAGE]}
