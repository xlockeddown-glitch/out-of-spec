extends RefCounted
## The Society's sounds, the quiet for the dark, and no line left unused.
const Places := preload("res://tests/test_place_sounds.gd")
## Lines whose key is put together in code: how the path starts, and the code that builds it.
const BUILT: Dictionary[String, String] = {
	"society/members": "\"members/%d\"",
	"meter_pages/mark_": "\"mark_%d\"", "meter_pages/shape_": "\"shape_%d\"",
	"dark/knew/": "\"dark/knew/%d\"",
	"widest/left_": "key + \"_minus\"", "widest/right_": "key + \"_plus\"",
	"edge/card/": "for key: String in STEPS:",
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
	var text := PackedStringArray()
	_read("res://scripts", text)
	_read("res://data", text)
	var unused := PackedStringArray()
	_walk(table, "", "\n".join(text), unused)
	return "" if unused.is_empty() else "Unused: " + ", ".join(unused)


func _read(dir: String, into: PackedStringArray) -> void:
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".gd") or file.ends_with(".json"):
			into.append(FileAccess.get_file_as_string(dir.path_join(file)))
	for child: String in DirAccess.get_directories_at(dir):
		_read(dir.path_join(child), into)


## A line is used where its key is named other than to define it.
func _walk(table: Dictionary, at: String, text: String, unused: PackedStringArray) -> void:
	for key: String in table:
		var value: Variant = table[key]
		if key.begins_with("_"):
			continue
		if value is Dictionary:
			_walk(value, at + key + "/", text, unused)
		elif value is String or value is Array and not value.is_empty() and not value[0] is float:
			var named := RegEx.create_from_string("[\"/]%s\"(?!\\s*:)" % key)
			if named.search(text) == null and not _is_built(at + key, text):
				unused.append(at + key)


func _is_built(path: String, text: String) -> bool:
	for start: String in BUILT:
		if path.begins_with(start) and BUILT[start] in text:
			return start != "edge/card/" or UmbraCardUI.STEPS.has(path.trim_prefix(start))
	return false
