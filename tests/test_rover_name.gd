extends RefCounted
## Slice 1286: the player's vehicle is the rover in every text a player can read. The data files and the
## scripts are read as they are, so a new line is checked from the day it is written.

const AN_ID: String = "an id that the code looks up, never shown"
const OLD_SAVE: String = "a line in the phone log of an older save, which must still be known"
const SAVE_CHECK: String = "why a save is turned down, for the game's own log only"
const MODEL: String = "a model file's name, never shown"
## Where the word may still stand: file -> the whole text -> why. Comments and notes (`_note`) are not read.
const MAY_SAY_TRACTOR: Dictionary[String, Dictionary] = {
	"res://data/finishes.json": { "tractor": AN_ID },
	"res://data/quest_places.json": { "tractor": AN_ID },
	"res://data/side_quests.json": { "Use the old tractor seat": "a seat off a real old tractor, not off the player's rover" },
	"res://data/tarantula_species.json": {
		"Cuts Day 1 tractor input lag when slotted into the dish (bible: 25 %).": "a design note that no screen shows",
	},
	"res://scripts/autoload/GameState.gd": {
		"Tractor controls: W drive, S reverse, A and D steer, F get out. I is the tool roll.": OLD_SAVE,
		"The tractor needs a drive coupling. One is at the field cal pad.": OLD_SAVE,
		"Drive coupling fitted. The tractor starts.": OLD_SAVE,
		"The farm tractor is ready to drive.": OLD_SAVE,
		"The tractor is yours. Drive with ": OLD_SAVE,
	},
	"res://scripts/quests/quest_engine.gd": { "ORIN: That should keep the dust off the encoder. Your tractor": OLD_SAVE },
	"res://scripts/world/mech_rules.gd": {
		"Invalid tractor grades.": SAVE_CHECK,
		"Unknown graded tractor.": SAVE_CHECK,
		"Invalid tractor setup.": SAVE_CHECK,
		"Invalid tractor grade.": SAVE_CHECK,
	},
	"res://scripts/game_settings.gd": { "tractor": AN_ID },
	"res://scripts/metrology/recovery_chain.gd": { "tractor": AN_ID },
	"res://scripts/player/finish_look.gd": { "tractor": AN_ID },
	"res://scripts/quest/sorry_bolt_quest.gd": { "tractor": AN_ID },
	"res://scripts/systems/what_now.gd": { "tractor": AN_ID },
	"res://scripts/ui/field_phone_hud.gd": { "tractor": AN_ID },
	"res://scripts/ui/quest_guide.gd": { "tractor": AN_ID },
	"res://scripts/world/olympus_swing.gd": { "tractor": AN_ID },
	"res://scripts/world/title_scenery.gd": { "tractor": MODEL },
}

## The word by itself: not in "contractor", an id like "tractor_fill" or a model's path.
var _word := RegEx.create_from_string("(?i)(?<![\\w/])tractors?(?!\\w)")
## One text in a line of code, or the comment that ends the line.
var _quoted := RegEx.create_from_string("\"((?:\\\\.|[^\"\\\\])*)\"|'((?:\\\\.|[^'\\\\])*)'|#.*$")


func _files(folder: String, ending: String) -> Array[String]:
	var out: Array[String] = []
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() == ending:
			out.append(folder.path_join(file))
	for inner: String in DirAccess.get_directories_at(folder):
		out.append_array(_files(folder.path_join(inner), ending))
	return out


## Every text with the word in it under `value`. Keys that start with "_" are notes for whoever edits the file.
func _in_data(value: Variant, out: Array[String]) -> void:
	if value is String:
		if _word.search(value) != null:
			out.append(value)
	elif value is Array:
		for one: Variant in value:
			_in_data(one, out)
	elif value is Dictionary:
		for key: String in value:
			if not key.begins_with("_"):
				_in_data(value[key], out)


## Every text with the word in it that stands in quotes in a script, comments left out.
func _in_code(code: String, out: Array[String]) -> void:
	for line: String in code.split("\n"):
		if _word.search(line) == null:
			continue
		for found: RegExMatch in _quoted.search_all(line):
			var text: String = found.get_string(1) + found.get_string(2)
			if _word.search(text) != null:
				out.append(text)


func test_no_text_calls_the_rover_a_tractor() -> String:
	var read: Dictionary[String, int] = { "json": 0, "gd": 0 }
	var seen: Dictionary[String, Array] = {}
	var wrong: Array[String] = []
	for file: String in _files("res://data", "json") + _files("res://scripts", "gd"):
		read[file.get_extension()] += 1
		var raw: String = FileAccess.get_file_as_string(file)
		if _word.search(raw) == null:
			continue
		var texts: Array[String] = []
		if file.get_extension() == "json":
			_in_data(JSON.parse_string(raw), texts)
		else:
			_in_code(raw, texts)
		seen[file] = texts
		for text: String in texts:
			if not (MAY_SAY_TRACTOR.get(file, {}) as Dictionary).has(text):
				wrong.append("%s: \"%s\"" % [file, text])
	if read["json"] < 50 or read["gd"] < 300:
		return "Too few files were read: %s" % read
	if not wrong.is_empty():
		return "The player's vehicle is the rover. Still a tractor in: %s" % "; ".join(wrong)
	for file: String in MAY_SAY_TRACTOR:
		for text: String in MAY_SAY_TRACTOR[file]:
			if not text in seen.get(file, []):
				return "No longer needed in MAY_SAY_TRACTOR: %s, \"%s\"" % [file, text]
	return ""


func test_the_check_tells_texts_from_ids_and_comments() -> String:
	var code: Array[String] = []
	_in_code("x = \"Park your tractor.\" # \"the tractor\"\ny = [&\"tractor_fill\", \"a contractor\", 'TRACTOR']\n## \"My tractor\"\nz = \"res://assets/voxels/tractor.glb\"", code)
	if code != (["Park your tractor.", "TRACTOR"] as Array[String]):
		return "In code it found %s." % [code]
	var data: Array[String] = []
	_in_data({ "_note": "the tractor", "tractor": "a subcontractor", "lines": ["Two tractors.", 3, { "say": "It's the tractor's." }] }, data)
	return "" if data == (["Two tractors.", "It's the tractor's."] as Array[String]) else "In data it found %s." % [data]


## These words are put together while the game runs, so they are read where the player gets them.
func test_the_grade_replies_say_rover() -> String:
	var farm: Node = (load("res://scripts/autoload/GameState.gd") as GDScript).new()
	var graded: Dictionary = { "first_grade": MinigameScore.RARE, "overhaul": "" }
	var said: Array[String] = [
		farm._settle_setup(graded, "rover", "player_1", 0).reason,
		farm._buy_overhaul(graded, "rover"),
		FarmPumpUI.result_line(&"tractor_fill", { "shown_l": 10.0, "temp_c": 4.0 }, 0.0),
	]
	farm.free()
	var want: Array[String] = ["This rover already has a grade.", "This rover already has the top grade.",
		"The meter said 10.00 L at 4.0 °C. That went into your rover."]
	return "" if said == want else "Got %s." % [said]
