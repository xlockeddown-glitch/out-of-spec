extends RefCounted

const FILE: String = "user://test_quiet_music.cfg"
const FARM: String = SceneSwitcher.FARM_SCENE
const ROOM: String = WalkAreaScene.SCENE_PATH
const FarmTest: GDScript = preload("res://tests/test_farm_sounds.gd")
const PauseTest: GDScript = preload("res://tests/test_pause_and_controls.gd")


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
			WinterGarden.ID, NumberNought.ID, Hairbreadth.ID, TowerTop.ID, Nearly.ID, "unknown"] + ElevatorRooms.IDS:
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
	var bus: StringName = QuietMusic.bus
	var result: Variant = check.call()
	TwoScreens.second = second
	QuietMusic.bus = bus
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
		QuietMusic.advance(QuietMusic.CUT_S, ROOM, ElevatorRooms.CAR_ID, 19, false)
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
					QuietMusic.advance(QuietMusic.CUT_S, FARM, "", 12, false)
					puzzle.free()
					EverydaySounds._watch_screens()
				"storm": QuietMusic.advance(QuietMusic.CUT_S, FARM, "", 12, true)
				"menu": QuietMusic.advance(QuietMusic.CUT_S, SceneSwitcher.TITLE_SCENE, "", 12, false)
				"load": GameState.farm_loaded.emit()
				"lost":
					# Not the real swap to the title: it would still be running in later tests.
					CoopSession.lost.disconnect(CoopScenes._on_lost)
					CoopSession.lost.emit()
					CoopSession.lost.connect(CoopScenes._on_lost)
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


func test_music_gives_way_in_a_short_fade() -> String:
	return _with_music(func() -> String:
		# [the hour it plays at, the hour after, whether the lake or a storm is heard]
		for case: Array in [[17.99, 18.0, false], [4.99, 5.0, false], [19.0, 12.0, false], [12.0, 12.0, true]]:
			QuietMusic.reset()
			QuietMusic.advance(35, FARM, "", case[0], false)
			QuietMusic.advance(6, FARM, "", case[0], false)
			var full: float = QuietMusic.volume_linear
			QuietMusic.advance(QuietMusic.CUT_S * 0.5, FARM, "", case[1], case[2])
			if not QuietMusic.playing or not is_equal_approx(QuietMusic.volume_linear, full * 0.5):
				return "%s: no fade, %s of %s." % [case, QuietMusic.volume_linear, full]
			QuietMusic.advance(QuietMusic.CUT_S * 0.5, FARM, "", case[1], case[2])
			if QuietMusic.playing:
				return "%s: the music stayed." % [case]
			if case[2]:
				var rest: float = QuietMusic.wait
				QuietMusic.advance(400, FARM, "", case[1], true)
				if rest < 180.0 or QuietMusic.playing or QuietMusic.wait != QuietMusic.ARRIVAL_S:
					return "Rested %s s, then held at %s s." % [rest, QuietMusic.wait]
				QuietMusic.advance(10, FARM, "", case[1], false)
				QuietMusic.advance(10, FARM, "", case[1], true)
				if QuietMusic.wait != 20.0:
					return "The wait moved to %s s while something else was heard." % QuietMusic.wait
				continue
			QuietMusic.advance(29, FARM, "", case[1], false)
			if QuietMusic.playing:
				return "%s: the next tune came at once." % [case]
			QuietMusic.advance(1, FARM, "", case[1], false)
			if not QuietMusic.playing or QuietMusic.stream.resource_path != QuietMusic._file(QuietMusic.tune(FARM, "", case[1])):
				return "%s: the wrong tune after the change." % [case]
		return "")


func test_a_track_loads_ahead_and_a_missing_one_is_only_a_rest() -> String:
	return _with_music(func() -> String:
		QuietMusic.advance(QuietMusic.ARRIVAL_S - QuietMusic.AHEAD_S - 0.1, FARM, "", 12, false)
		if not QuietMusic._asked.is_empty():
			return "Loaded too early."
		QuietMusic.advance(0.2, FARM, "", 12, false)
		QuietMusic.advance(0.2, FARM, "", 12, false)
		if QuietMusic._asked != [QuietMusic._file("day")] or QuietMusic.stream != null:
			return "Not loading ahead: %s." % [QuietMusic._asked]
		QuietMusic.reset()  # The player leaves first.
		for i: int in 500:
			QuietMusic._drop_stale()
			if QuietMusic._asked.is_empty():
				break
			OS.delay_msec(10)
		if not QuietMusic._asked.is_empty():
			return "The unused track was never let go."
		QuietMusic._begin("res://assets/sounds/radio_none.wav", FARM)
		return "" if not QuietMusic.playing and QuietMusic.wait >= 180.0 else "A missing track did not rest.")


## The real farm, its lake, its door and its weather, through _process.
func test_the_farm_scene_is_listened_to() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var suite: FarmTest = FarmTest.new()
	return await suite._on_farm(func(farm: Node, _sounds: FarmSounds) -> String:
		var was: Node = tree.current_scene
		var days: float = GameClock.elapsed_days
		tree.current_scene = farm
		var problem: String = _with_music(_hears_the_farm.bind(farm))
		GameClock.elapsed_days = days
		tree.current_scene = was
		EverydaySounds._watch_screens()
		return problem)


func _hears_the_farm(farm: Node) -> String:
	var lake := farm.find_child("PuckerSounds", true, false) as PuckerSounds
	var door := farm.find_child("DoorHiss", true, false) as DoorHiss
	if lake == null or door == null:
		return "The farm has no lake or no door to hear."
	EverydaySounds._watch_screens()
	var clear: int = -1
	var stormy: int = -1
	for day: int in range(1, 400):
		if Weather.storm_on(GameState.world_seed, day):
			stormy = day if stormy < 0 else stormy
		elif clear < 0:
			clear = day
	if clear < 0 or stormy < 0:
		return "No clear day or no storm in 400 days."
	for why: String in ["lake", "door", "storm"]:
		QuietMusic.reset()
		_set_day(clear)
		lake._sounding = false
		door._audio.stop()
		QuietMusic._process(35)
		if not QuietMusic.playing:
			return "No tune on the farm before the " + why
		match why:
			"lake": lake._sounding = true
			"door":
				door._audio.volume_linear = 0.0
				door._audio.play()
				QuietMusic._process(QuietMusic.CUT_S)
				if not QuietMusic.playing:
					return "The music left for a hiss out of earshot."
				door._audio.volume_linear = 0.1
			"storm": _set_day(stormy)
		QuietMusic._process(QuietMusic.CUT_S)
		if QuietMusic.playing:
			return "Music over the " + why
	lake._sounding = false
	door.refresh()
	return ""


func _set_day(day: int) -> void:
	GameClock.elapsed_days += day - GameClock.get_day_index()


func test_a_solo_pause_fades_the_music_and_does_not_freeze_it() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	return _with_music(func() -> String:
		var suite: PauseTest = PauseTest.new()
		var state: Dictionary = suite._global_state()
		var pause: PauseUI = suite._pause_with([] as Array[String])
		QuietMusic.advance(35, FARM, "", 12, false)
		pause.open()
		var runs: bool = tree.paused and QuietMusic.can_process()
		EverydaySounds._watch_screens()
		QuietMusic.advance(QuietMusic.CUT_S, FARM, "", 12, false)
		var quiet: bool = not QuietMusic.playing
		suite._end_pause(pause, state)
		EverydaySounds._watch_screens()
		QuietMusic.advance(5, FARM, "", 12, false)
		if not runs:
			return "The solo pause stops the music's own clock."
		return "" if quiet and not QuietMusic.playing else "Music over the pause screen, or straight after it.")


func test_music_waits_after_the_slider_leaves_zero() -> String:
	return _with_music(func() -> String:
		for playing_first: bool in [false, true]:
			QuietMusic.reset()
			GameSettings.set_music_volume(0.8 if playing_first else 0.0)
			if playing_first:
				QuietMusic.advance(35, FARM, "", 12, false)
				GameSettings.set_music_volume(0.0)
				if QuietMusic.playing:
					return "Zero did not stop the tune."
			QuietMusic.advance(500, FARM, "", 12, false)
			GameSettings.set_music_volume(0.8)
			QuietMusic.advance(0.016, FARM, "", 12, false)
			if QuietMusic.playing or QuietMusic.wait < 29.0:
				return "The tune came back on the next frame."
			QuietMusic.advance(30, FARM, "", 12, false)
			if not QuietMusic.playing:
				return "The tune never came back."
		QuietMusic.reset()
		QuietMusic.advance(29, FARM, "", 12, false)
		GameSettings.set_music_volume(0.0)
		QuietMusic.advance(5, FARM, "", 12, false)
		GameSettings.set_music_volume(0.8)
		QuietMusic.advance(2, FARM, "", 12, false)
		if QuietMusic.playing or QuietMusic.wait < 27.0:
			return "One second of wait was left over from before zero."
		return "")


func test_old_and_odd_settings_files() -> String:
	return _with_music(func() -> String:
		var old := ConfigFile.new()
		old.set_value("sound", "volume", 0.25)
		old.save(FILE)
		GameSettings.reset()
		if GameSettings.music_volume() != 0.6 or GameSettings.sound_volume() != 0.25:
			return "A file from before the music reads as %s and %s." % [GameSettings.music_volume(), GameSettings.sound_volume()]
		for row: Array in [[-0.5, 0.0], [2.0, 1.0], [1, 1.0], [true, 0.6]]:
			GameSettings._config().set_value("sound", "music", row[0])
			if GameSettings.music_volume() != row[1]:
				return "%s reads as %s." % [row[0], GameSettings.music_volume()]
		var kept: float = GameSettings.sound_volume()
		for bad: float in [NAN, INF, -INF]:
			GameSettings.set_music_volume(bad)
			GameSettings.set_sound_volume(bad)
			if GameSettings._config().get_value("sound", "music") != 0.6 or GameSettings._config().get_value("sound", "volume") != 1.0:
				return "%s was written to the settings." % bad
		GameSettings.set_sound_volume(kept)
		return "")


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
		var dome: float = _rms_db("res://assets/sounds/dome_air.wav") + DomeSounds.AIR_DB
		var river: float = _rms_db("res://assets/sounds/farm_river.wav") + FarmSounds.RIVER_DB
		if full >= dome or full >= river:
			return "%s: %.1f dB, over the dome's air %.1f or the river %.1f." % [name, full, dome, river]
		if full >= phone or first < wind - 4.0:
			return "%s: %.1f dB full, %.1f dB at first; phone %.1f, wind %.1f." % [name, full, first, phone, wind]
	return ""


func _rms_db(path: String) -> float:
	var pcm: PackedByteArray = AudioStreamWAV.load_from_file(path).data
	var sum: float = 0.0
	for i: int in range(0, pcm.size() - 1, 2):
		sum += pow(pcm.decode_s16(i) / 32768.0, 2.0)
	return linear_to_db(sqrt(sum / (pcm.size() / 2.0)))
