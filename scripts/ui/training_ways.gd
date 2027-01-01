class_name TrainingWays
extends RefCounted
## Turns a long list of ways to train a skill into a few lines, one for each kind of activity. The
## kinds are "ways_groups" in data/skills.json: `like` is a pattern (RegEx) for the ways of a kind and
## `say` is the line's start. What the pattern calls `what` goes in the line's list; what it calls
## `place` goes in `say` for {place}, so each place has its own line.

## What starts each line.
const DOT: String = "\n    \u2022  "


static func lines(ways: PackedStringArray, groups: Array) -> PackedStringArray:
	var out: PackedStringArray = []
	var left: PackedStringArray = ways
	for group: Dictionary in groups:
		var like: RegEx = RegEx.create_from_string(str(group["like"]))
		var said: Dictionary[String, PackedStringArray] = {}
		var rest: PackedStringArray = []
		for way: String in left:
			var found: RegExMatch = like.search(way)
			if found == null:
				rest.append(way)
				continue
			var start: String = str(group["say"]).replace("{place}", found.get_string("place"))
			var list: PackedStringArray = said.get(start, PackedStringArray())
			if found.get_string("what") != "":
				list.append(found.get_string("what"))
			said[start] = list
		left = rest
		for start: String in said:
			out.append(start if said[start].is_empty() else "%s: %s" % [start, ", ".join(said[start])])
	# A new activity that no kind knows still gets its line.
	for way: String in left:
		out.append(way.left(1).to_upper() + way.substr(1))
	return out
