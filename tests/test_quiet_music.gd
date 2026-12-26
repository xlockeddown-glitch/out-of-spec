extends RefCounted

const FILE: String = "user://test_quiet_music.cfg"
const FARM: String = SceneSwitcher.FARM_SCENE
const ROOM: String = WalkAreaScene.SCENE_PATH


func test_where_and_when() -> String:
	for row: Array in [[FARM, "", 8, "day"], [FARM, "", 18, "night"], [FARM, "", 2, "night"],
			[SceneSwitcher.MINE_SCENE, "", 12, "cave"], [ROOM, IceCrawl.ID, 12, "cave"],
			[SceneSwitcher.PHOBOS_SCENE, "", 0, "moon"], [MoonCave.SCENE_PATH, "", 9, "moon"],
			[SceneSwitcher.DOME_SCENE, "", 12, "inside"], [ROOM, RelayHut.ID, 5, "inside"],
			[SceneSwitcher.TITLE_SCENE, "", 9, ""], [SceneSwitcher.HULLABALOO_SCENE, "", 9, ""]]:
		if QuietMusic.tune(row[0], row[1], row[2]) != row[3]:
			return "Wrong tune for %s" % [row]
	for area: String in [QuietHouse.ID, SingingCave.ID, MaybeShed.ID, BShift.ID, BurrowEnd.ID,
			DeepLockers.ID, WhiteWalk.ID, LowerGallery.ID, AiringCupboard.ID, MaybeYard.ID,
			WinterGarden.ID, NumberNought.ID, "unknown"] + ElevatorRooms.IDS:
		if QuietMusic.tune(ROOM, area, 19.0) != "":
			return "Music over " + area
	return ""


func _with_music(check: Callable) -> String:
	var old: String = GameSettings.path
	GameSettings.path = FILE
	DirAccess.remove_absolute(FILE)
	GameSettings.reset()
	QuietMusic.reset()
	var second: bool = TwoScreens.second
	var result: Variant = check.call()
	TwoScreens.second = second
	QuietMusic.reset()
	DirAccess.remove_absolute(FILE)
	GameSettings.path = old
	GameSettings.reset()
	return result if result is String else "The music check stopped early."


func test_wait_fade_and_shared_door() -> String:
	return _with_music(func() -> String:
		QuietMusic.advance(29.9, SceneSwitcher.MINE_SCENE, "", 12, false)
		if QuietMusic.playing or QuietMusic.stream != null:
			return "Music loaded too early."
		QuietMusic.advance(0.2, SceneSwitcher.MINE_SCENE, "", 12, false)
		var start: float = QuietMusic.volume_linear
		QuietMusic.advance(6, SceneSwitcher.MINE_SCENE, "", 12, false)
		if not QuietMusic.playing or QuietMusic.volume_linear <= start:
			return "No fade in."
		var length: float = QuietMusic.stream.get_length()
		var left: float = QuietMusic.left
		if not is_equal_approx(left + 6, length) and not is_equal_approx(left + 6, 2 * length):
			return "Expected one or two plays."
		QuietMusic.advance(1, ROOM, MineCrawl.ID, 12, false)
		if not QuietMusic.playing or not is_equal_approx(QuietMusic.left, left - 1):
			return "The door restarted the music."
		var full: float = QuietMusic.volume_linear
		QuietMusic.advance(QuietMusic.left - 1, ROOM, MineCrawl.ID, 12, false)
		if QuietMusic.volume_linear >= full or QuietMusic.volume_linear <= 0:
			return "Missing fade out."
		QuietMusic.advance(1, ROOM, MineCrawl.ID, 12, false)
		var wait: float = QuietMusic.wait
		if QuietMusic.playing or wait < 180 or wait > 360 or wait != QuietMusic.rest(MineCrawl.ID, GameClock.get_day_index()):
			return "Wrong quiet time %s" % wait
		QuietMusic.advance(wait - 0.5, ROOM, MineCrawl.ID, 12, false)
		if QuietMusic.playing:
			return "The break was cut short."
		QuietMusic.advance(1, ROOM, MineCrawl.ID, 12, false)
		return "" if QuietMusic.playing else "Never came back.")


func test_gives_way_to_elevator_trio() -> String:
	return _with_music(func() -> String:
		QuietMusic.advance(35, SceneSwitcher.DOME_SCENE, "", 19, false)
		if not QuietMusic.playing:
			return "No indoor tune."
		QuietMusic.advance(0.01, ROOM, ElevatorRooms.CAR_ID, 19, false)
		return "Music over the trio." if QuietMusic.playing else "")


func test_listening_storm_menu_load_and_second_copy() -> String:
	return _with_music(func() -> String:
		for why: String in ["puzzle", "storm", "menu", "load", "lost", "second"]:
			QuietMusic.reset()
			QuietMusic.advance(36, FARM, "", 12, false)
			if not QuietMusic.playing:
				return "Missing tune before " + why
			match why:
				"puzzle":
					var puzzle := DoorGreaseUI.new()
					(Engine.get_main_loop() as SceneTree).root.add_child(puzzle)
					EverydaySounds._watch_screens()
					QuietMusic.advance(0.01, FARM, "", 12, false)
					puzzle.free()
					EverydaySounds._watch_screens()
				"storm": QuietMusic.advance(0.01, FARM, "", 12, true)
				"menu": QuietMusic.advance(0.01, SceneSwitcher.TITLE_SCENE, "", 12, false)
				"load": GameState.farm_loaded.emit()
				"lost": CoopSession.lost.emit()
				"second":
					TwoScreens.second = true
					QuietMusic.advance(40, FARM, "", 12, false)
			if QuietMusic.playing:
				return "Music over " + why
		return "")


func test_music_slider_is_live_and_zero_starts_nothing() -> String:
	return _with_music(func() -> String:
		if GameSettings.music_volume() != 0.6:
			return "Wrong music default."
		for bad: Variant in ["loud", NAN, INF, {}]:
			GameSettings._config().set_value("sound", "music", bad)
			if GameSettings.music_volume() != 0.6:
				return "Bad setting survived."
		var rows := SettingsRows.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(rows)
		QuietMusic.advance(35, FARM, "", 9, false)
		QuietMusic.advance(5, FARM, "", 9, false)
		var before: float = QuietMusic.volume_linear
		rows.music.value = 30
		var half: bool = before > 0 and is_equal_approx(QuietMusic.volume_linear, before * 0.5)
		rows.music.value = 0
		QuietMusic.advance(40, FARM, "", 9, false)
		var muted: bool = not QuietMusic.playing
		rows.music.value = 80
		rows.keep()
		rows.free()
		GameSettings.reset()
		QuietMusic.advance(35, FARM, "", 9, false)
		return "" if half and muted and QuietMusic.playing and GameSettings.music_volume() == 0.8 else "Music slider ignored.")


func test_loop_samples_and_sizes() -> String:
	var total: int = 0
	for name: String in ["day", "night", "inside", "moon", "cave"]:
		var path: String = "res://assets/sounds/radio_%s.wav" % name
		var clip := load(path) as AudioStreamWAV
		var size: int = FileAccess.open(path, FileAccess.READ).get_length()
		total += size
		if size > 4000000 or clip.get_length() < 40 or clip.get_length() > 60 or clip.stereo or clip.mix_rate != 32000:
			return "Wrong size or format " + name
		if clip.loop_mode != AudioStreamWAV.LOOP_FORWARD or clip.format != AudioStreamWAV.FORMAT_16_BITS:
			return "Not a PCM loop " + name
		var pcm: PackedByteArray = clip.data
		var last: int = pcm.size() - 2
		var jump: int = pcm.decode_s16(0) - pcm.decode_s16(last)
		if absi(jump) > 500 or absi(jump - pcm.decode_s16(2) + pcm.decode_s16(0)) > 300:
			return "Click at the seam " + name
	return "" if total <= 16000000 else "The tunes take %d bytes." % total


## In numbers, since nobody hears a test: under the phone, but not lost under the wind.
func test_the_tunes_can_be_heard_and_stay_under_the_phone() -> String:
	var phone: float = _rms_db("res://assets/sounds/farm_phone.wav") + PlaceSounds.DB[&"phone"]
	var wind: float = _rms_db("res://assets/sounds/place_wind.wav") + PlaceSounds.DB[&"wind"]
	for name: String in ["day", "night", "inside", "moon", "cave"]:
		var full: float = _rms_db("res://assets/sounds/radio_%s.wav" % name) + QuietMusic.DB
		var first: float = full + linear_to_db(0.6)
		if full >= phone or first < wind - 4.0:
			return "%s: %.1f dB full, %.1f dB at first; phone %.1f, wind %.1f." % [name, full, first, phone, wind]
	return ""


func _rms_db(path: String) -> float:
	var pcm: PackedByteArray = AudioStreamWAV.load_from_file(path).data
	var sum: float = 0.0
	for i: int in range(0, pcm.size() - 1, 2):
		sum += pow(pcm.decode_s16(i) / 32768.0, 2.0)
	return linear_to_db(sqrt(sum / (pcm.size() / 2.0)))
