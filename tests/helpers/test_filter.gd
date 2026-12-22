extends RefCounted
## Argument parsing and file selection for run_tests.gd subset runs (slice 238).
## No arguments means the full suite. Anything not understood is an error, so a typo can
## never turn into a full (or empty) run that looks like the one asked for.


const OPTION: String = "--only="
## Runs the files in a mixed order that the word after it always gives again: a whole number,
## or "reverse" for last name first. Name order and reverse together try every two files both ways round.
const SHUFFLE: String = "--shuffle="
const REVERSE: String = "reverse"
const USAGE: String = "usage: ... --script res://tests/run_tests.gd -- [--only=<name|substring|glob>[,...]] [--shuffle=<whole number|reverse>]"


## user_args are those after `--`; engine_args are the rest of the command line.
## Returns {"patterns": Array[String], "shuffle": String, "error": String}; no patterns and no
## error is a full run, and an empty shuffle is name order.
static func parse(user_args: PackedStringArray, engine_args: PackedStringArray = PackedStringArray()) -> Dictionary:
	var patterns: Array[String] = []
	var shuffle: String = ""
	for arg: String in engine_args:
		if arg.begins_with("--only") or arg.begins_with("--shuffle"):
			return _error("'%s' must come after `--`" % arg)
	for arg: String in user_args:
		if arg.begins_with(SHUFFLE):
			var word: String = arg.substr(SHUFFLE.length())
			if not shuffle.is_empty():
				return _error("--shuffle was given twice")
			if word != REVERSE and not (word.is_valid_int() and str(word.to_int()) == word):
				return _error("'%s' needs a whole number or '%s'" % [arg, REVERSE])
			shuffle = word
			continue
		if not arg.begins_with(OPTION):
			return _error("unknown argument '%s'" % arg)
		for value: String in arg.substr(OPTION.length()).split(",", true):
			if value.strip_edges().is_empty():
				return _error("empty value in '%s'" % arg)
			patterns.append(value.strip_edges())
	return {"patterns": patterns, "shuffle": shuffle, "error": ""}


## The files in the order `shuffle` (as from parse) names. Each file's place comes from its own
## name and the number, so any two files keep their order when others are left out with --only
## or a new one is added. That is what makes it possible to halve a list to find the culprit.
static func mix(files: PackedStringArray, shuffle: String) -> PackedStringArray:
	var order: Array = Array(files)
	order.sort()
	if shuffle == REVERSE:
		order.reverse()
	elif not shuffle.is_empty():
		var place: Dictionary = {}
		for file: String in order:
			place[file] = ("%s:%s" % [shuffle, file]).md5_text()
		order.sort_custom(func(a: String, b: String) -> bool: return place[a] < place[b])
	return PackedStringArray(order)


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
	return {"patterns": [] as Array[String], "shuffle": "", "error": "%s; %s" % [message, USAGE]}
