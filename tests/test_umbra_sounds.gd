extends RefCounted
## The Society's sounds, the quiet for the dark, and no line left unused.
const Places := preload("res://tests/test_place_sounds.gd")
## Lines whose key is put together in code: how the path starts, the code that builds it, and the ends
## that code can give. No ends means any number.
const BUILT: Dictionary[String, Array] = {
	"society/members": ["\"members/%d\"", [""]],
	"society/wait/": ["words(\"wait/\" + key)", ["marks", "loss", "moon"]],
	"society/desmond/": ["words(\"desmond/\" + ", ["first", "camped", "viewed", "paper", "blinked", "marks", "loss", "moon"]],
	"line_test/matched": ["_record(farm, state, \"matched\")", [""]],
	"meter_pages/mark_": ["\"mark_%d\"", ["0", "1", "3"]],
	"meter_pages/shape_": ["\"shape_%d\"", ["0", "1", "3"]],
	"meter_pages/steady": ["for key: String in [\"steady\", \"bottom\"]:", [""]],
	"meter_pages/": ["for key: String in [\"down\", \"up\"]:", ["down", "up"]],
	"dark/knew/": ["\"dark/knew/%d\"", []],
	"widest/left_": ["key + \"_minus\"", ["minus", "plus"]], "widest/right_": ["key + \"_plus\"", ["minus", "plus"]],
	"edge/card/": ["for key: String in STEPS:", ["big_south", "small_south", "small_north", "big_north"]],
	"edge/card/camp": ["words(POSTS[", [""]], "edge/card/north": ["words(POSTS[", [""]], "edge/card/south": ["words(POSTS[", [""]],
	"edge/flag/place": ["UmbraEdge.line(\"flag/\" + key)", [""]],
	"pass_light/": ["\"pass_light/\" + key", ["title", "round", "bite", "inside", "night", "storm"]],
	"talk/viewer/": ["UmbraTalk.value(asked + \"/say\")", ["ask", "say", "reply"]],
	"talk/lamp/": ["UmbraTalk.value(asked + \"/say\")", ["say", "reply"]],
	"talk/seats/": ["UmbraTalk.value(asked + \"/say\")", ["ask", "say", "reply"]],
}
## How each section is read: the call other files make, the call without a class name, and the
## file or files in which that short call means this section.
const READERS: Dictionary[String, Array] = {
	"society/": ["UmbraQuests.words(", "words(", "class_name UmbraQuests\n"],
	"line_test/": ["UmbraQuests.line(", "line(", "class_name UmbraQuests\n"],
	"meter_pages/": ["UmbraMeters.line(", "line(", "class_name UmbraMeters\n", "class_name UmbraPage\n", "extends UmbraPage\n"],
	"stones/": ["UmbraStone.line(", "line(", "class_name UmbraStone\n"],
	"ledge/": ["UmbraLedge.line(", "line(", "class_name UmbraLedge\n"],
	"dark/": ["UmbraDark.line(", "line(", "class_name UmbraDark\n"],
	"widest/": ["UmbraWidest.line(", "line(", "class_name UmbraWidest\n"],
	"edge/": ["UmbraEdge.line(", "line(", "class_name UmbraEdge\n"],
	"edge/card/": ["UmbraCardUI.words(", "words(", "class_name UmbraCardUI\n"],
	"edge/calendar/": ["UmbraCalendar.words(", "words(", "class_name UmbraCalendar\n"],
	"edge/flag/": ["UmbraFlagPlace.words(", "words(", "class_name UmbraFlagPlace\n"],
	"talk/": ["UmbraTalk.value(", "value(", "class_name UmbraTalk\n"],
}


func test_every_sound_has_its_words() -> String:
	for sound: StringName in UmbraSounds.FILES.keys() + UmbraSounds.LOOPS.keys():
		if not UmbraSounds.HEARD.has(sound) or DataManager.get_value(UmbraCase.TABLE, UmbraSounds.HEARD[sound], null) == null:
			return "Nothing on screen for " + sound
	return ""


func test_files_and_levels() -> String:
	var rows: Dictionary = UmbraSounds.FILES.merged(UmbraSounds.LOOPS)
	for sound: StringName in rows:
		var path: String = "res://assets/sounds/%s.wav" % rows[sound][0]
		var clip := UmbraSounds.clip(rows[sound][0]) as AudioStreamWAV
		if clip == null:
			return "Not built: %s (run tools/soundgen/build_umbra_sounds.py)" % path
		if clip.stereo or clip.mix_rate != 32000:
			return "Expected mono 32 kHz: " + path
		if not String(rows[sound][0]).begins_with("umbra_"):
			continue
		var data: PackedByteArray = AudioStreamWAV.load_from_file(path).data
		var peak: int = 0
		for i: int in range(0, data.size(), 2):
			peak = maxi(peak, absi(data.decode_s16(i)))
		var db: float = Places.new()._rms_db(path) + rows[sound][1]
		if peak / 32768.0 > Places.PEAK_LIMIT or peak < 16384:
			return "%s peak %d" % [sound, peak]
		if UmbraSounds.FILES.has(sound) and (db > -29 or db < -40 or clip.get_length() > 1):
			return "%s %.1f dB, %.2f s" % [sound, db, clip.get_length()]
	return ""


func test_music_leaves_for_the_dark_and_returns() -> String:
	var music: Node = load("res://scripts/world/quiet_music.gd").new()
	(Engine.get_main_loop() as SceneTree).root.add_child(music)
	music.set_process(false)
	# Another test's closed menu still counts as open until the screens are looked at again.
	EverydaySounds._watch_screens()
	music.stream = load(music._file("moon"))
	music.left = 100.0
	music._track = "moon"
	music.play()
	var step := func(dark: bool, path: String) -> void:
		music.advance(1.0, path, UmbraLedge.ID, 12.0, false, dark)
	step.call(true, WalkAreaScene.SCENE_PATH)
	var problem: String = "" if music.playing and music._share == 0.0 else "The music did not fade and hold."
	step.call(false, WalkAreaScene.SCENE_PATH)
	if problem == "" and not (music.playing and music._share == 1.0):
		problem = "The music did not come back with the light."
	step.call(true, WalkAreaScene.SCENE_PATH)
	step.call(true, SceneSwitcher.FARM_SCENE)
	if problem == "" and music.playing:
		problem = "A track left behind in the dark kept on."
	# A track that runs out in the dark is followed by one soon after the light.
	step.call(false, WalkAreaScene.SCENE_PATH)
	music.stream = load(music._file("moon"))
	music._track = "moon"
	music.wait = 0.0
	music.left = 1.5
	music.play()
	for i: int in 40:
		step.call(true, WalkAreaScene.SCENE_PATH)
	if problem == "" and music.playing:
		problem = "A track started in the dark."
	for i: int in 4:
		step.call(false, WalkAreaScene.SCENE_PATH)
	if problem == "" and not music.playing:
		problem = "The light came back and the music rested %.0f s more." % music.wait
	music.free()
	return problem


func test_a_story_sound_plays_once_and_a_loop_fades_out() -> String:
	var sounds := UmbraSounds.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(sounds)
	sounds.set_process(false)
	var heard: Array[StringName] = []
	sounds.played.connect(func(sound: StringName) -> void: heard.append(sound))
	for i: int in 6:
		sounds._process(0.1)
	sounds.ask(&"breath")
	sounds.want[&"hold"] = 1.0
	for i: int in 10:
		sounds._process(0.1)
	var hold: AudioStreamPlayer = sounds._loops[&"hold"]
	var problem: String = "" if heard == [&"breath"] and hold.playing else "Expected one breath over the held note: %s" % [heard]
	sounds.want[&"hold"] = 0.0
	sounds._process(0.1)
	if problem == "" and not hold.playing:
		problem = "The held note was cut, not faded."
	for i: int in 10:
		sounds._process(0.1)
	if problem == "" and hold.playing:
		problem = "The held note never stopped."
	sounds.free()
	return problem


func test_every_line_is_used() -> String:
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/umbra.json"))
	var files := PackedStringArray()
	_read("res://scripts", files)
	_read("res://data", files)
	var unused := PackedStringArray()
	_walk(table, "", files, unused)
	if not unused.is_empty():
		return "Unused: " + ", ".join(unused)
	# Words that other sections or files use don't keep a line alive, nor does an ending no code builds.
	var dead := PackedStringArray(["dark/signal", "dark/marks", "dark/knew/999", "dark/knew/8", "meter_pages/mark_unused",
			"talk/writing_now", "hints/writing_now", "hints/accept", "hints/slips", "hints/unused/cap_forgotten", "society/writing_now", "line_test/on_rack", "edge/slid", "stones/title_x", "pass_light/marks"])
	var kept := PackedStringArray()
	for path: String in dead:
		if _is_used(path, files):
			kept.append(path)
	return "" if kept.is_empty() else "Nothing reads these, yet they pass: " + ", ".join(kept)


func _read(dir: String, into: PackedStringArray) -> void:
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".gd") or file.ends_with(".json"):
			var text: String = FileAccess.get_file_as_string(dir.path_join(file)).replace("\r", "")
			if "mbra" in text:
				into.append(text)
	for child: String in DirAccess.get_directories_at(dir):
		_read(dir.path_join(child), into)


func _walk(table: Dictionary, at: String, files: PackedStringArray, unused: PackedStringArray) -> void:
	for key: String in table:
		var value: Variant = table[key]
		if key.begins_with("_") or at + key == "limits":  # Numbers. Its slips name hints.
			continue
		if value is Dictionary:
			_walk(value, at + key + "/", files, unused)
		elif value is String or value is Array and not value.is_empty() and not value[0] is float:
			if not _is_used(at + key, files):
				unused.append(at + key)


## A line is used where its whole path is written, where its section's reader asks for it, or where code builds its key.
func _is_used(path: String, files: PackedStringArray) -> bool:
	var key: String = path.get_file()
	if path.begins_with("hints/"):
		return _is_hint(path.trim_prefix("hints/"), files)
	for text: String in files:
		if "\"%s\"" % path in text or "\"umbra/%s\"" % path in text or path.begins_with("meter_pages/layout/") and "_layout." + key in text:
			return true
		for section: String in READERS:
			if path.begins_with(section) and _asks(text, READERS[section], path.trim_prefix(section)):
				return true
	return _is_built(path, files)


func _asks(text: String, reader: Array, key: String) -> bool:
	var short: bool = reader.slice(2).any(func(mark: String) -> bool: return mark in text)
	if not short and not reader[0] in text:
		return false
	var call_of := RegEx.create_from_string("(?<![\\w.])" + reader[1].replace("(", "\\("))
	for row: String in text.split("\n"):
		if "\"%s\"" % key in row and (reader[0] in row or short and call_of.search(row) != null):
			return true
	return false


## A judge names a hint, or a slip in the limits does.
func _is_hint(id: String, files: PackedStringArray) -> bool:
	var limits: Dictionary = DataManager.get_value(UmbraCase.TABLE, "limits", {})
	for limit: Variant in limits.values():
		if limit is Dictionary and id in limit.get("slips", {}):
			return true
	for text: String in files:
		if "class_name UmbraCase\n" in text and "\"%s\"" % id in text:
			return true
	return false


func _is_built(path: String, files: PackedStringArray) -> bool:
	for start: String in BUILT:
		var end: String = path.trim_prefix(start)
		if not path.begins_with(start) or not (end in BUILT[start][1] if BUILT[start][1] else end.is_valid_int()):
			continue
		if start == "dark/knew/" and DataManager.get_value(UmbraCase.TABLE, "dark/lines/%s/Desmond" % end, null) == null:
			continue
		for text: String in files:
			if BUILT[start][0] in text:
				return true
	return false
