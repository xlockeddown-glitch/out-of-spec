extends RefCounted
## Use the real host and guest books. Only the positions of the ears are supplied here.
const Net := preload("res://tests/test_burrow_coop.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Town := preload("res://tests/test_twelve_hundred_tall.gd")
const Room := preload("res://tests/test_watches.gd")
const Places := preload("res://tests/test_place_sounds.gd")
const FARM: String = ZonePresence.FARM
const TOWN: String = Shuttle.HULLABALOO
const STEP: StringName = &"side_step"
const READ: StringName = &"side_read"
const ANSWER: StringName = &"side_answer"
var net := Net.new()
var _ears: Array[SceneSounds] = []


## The two test farms have their own books. Neither hears the global farm's phone.
class Ear extends SceneSounds:
	func _listen() -> void:
		pass


func test_files_levels_and_callers() -> String:
	var total: int = 0
	var source: String = FileAccess.get_file_as_string("res://scripts/world/quest_sounds.gd")
	for sound: StringName in QuestSounds.SOUNDS:
		var path: String = "res://assets/sounds/quest_%s.wav" % sound
		var row: Array = QuestSounds.SOUNDS[sound]
		var clip := load(path) as AudioStreamWAV
		if clip == null or row[0] != clip or clip.stereo or clip.mix_rate != 32000 or clip.loop_mode != AudioStreamWAV.LOOP_DISABLED:
			return "Expected one mono 32 kHz shot for " + path
		if row[3] or (('ask(&"%s")' % sound) not in source and ('_repeat(&"%s"' % sound) not in source):
			return "Expected a caller and fixed pitch for " + sound
		var data: PackedByteArray = AudioStreamWAV.load_from_file(path).data
		total += data.size()
		var peak: int = 0
		for i: int in range(0, data.size(), 2):
			peak = maxi(peak, absi(data.decode_s16(i)))
		var db: float = Places.new()._rms_db(path) + row[1]
		if peak / 32768.0 > Places.PEAK_LIMIT or peak < 16384 or db > -29 or db < -40 or clip.get_length() > 1:
			return "%s peak %d, %.1f dB, %.2f s" % [sound, peak, db, clip.get_length()]
	for file: String in DirAccess.get_files_at("res://assets/sounds"):
		if file.begins_with("quest_") and file.ends_with(".wav") and not QuestSounds.SOUNDS.has(file.get_basename().trim_prefix("quest_")):
			return "No entry for " + file
	return "" if total < 500000 else "Quest sounds take %d bytes." % total


func _step(ear: SceneSounds) -> void:
	for frame: int in 14:
		ear._process(0.05)
		for child: Node in ear.get_children():
			if child is QuestSounds and child.is_processing():
				child._process(0.05)


func _listen(farm: Node, place: String, at: Vector3) -> Array:
	var ear := Ear.new()
	_ears.append(ear)
	(Engine.get_main_loop() as SceneTree).root.add_child(ear)
	var heard: Array = []
	ear.played.connect(func(sound: StringName) -> void: heard.append(sound))
	QuestSounds.listen(ear, place, func() -> Vector3: return at, farm)
	_step(ear)
	return heard


func _sync(farm: Node, copy: Node) -> bool:
	net._host_sync.send_farm()
	return net._both(func() -> bool: return copy.side_state == farm.side_state)


## Setup, quest, stage, readings, room, spot, command, argument, expected shots, accepted.
func _check(cases: Array) -> String:
	for task: Array in cases:
		var problem: String = net._play(_play.bind(task))
		for ear: SceneSounds in _ears:
			ear.free()
		_ears.clear()
		if problem != "":
			return "%s at %s (%s): %s" % [task[1], task[2], task[7], problem]
	return ""


func _play(farm: Node, guest: Node, task: Array) -> String:
	var copy: Node = guest.commands.state
	var who: String = net._id(guest)
	var id: String = task[1]
	var place: String = task[4]
	task[0].call(farm)
	farm.side_quests()
	farm.side_state[id].merge({"stage": task[2], "found": task[3]}, true)
	var at := Vector3.ZERO
	for player: String in [who, farm.local_player_id]:
		if place == FARM:
			var spot: Vector2 = task[5]
			at = Vector3(spot.x, 0, spot.y)
			net._host_walkers().stand(player, at)
		elif place == TOWN:
			at = HullabalooTown.spot(task[5])
			Town.stand(farm, player, task[5])
		else:
			Room.stand(farm, task[5], place, player)
	if not _sync(farm, copy):
		return "Initial book did not arrive."
	var host: Array = _listen(farm, place, at)
	var friend: Array = _listen(copy, place, at)
	var away: Array = _listen(copy, MaybeYard.ID if place != MaybeYard.ID else WinterGarden.ID, at)
	var far: Array = _listen(copy, place, Vector3.ONE * 999) if place in [FARM, TOWN] else []
	var reply: Variant = net._ask(guest, task[6], [id, task[7]])
	if not reply is Dictionary or reply.ok != task[9] or not _sync(farm, copy):
		return "Unexpected response or sync failure %s" % [reply]
	for ear: SceneSounds in _ears:
		_step(ear)
	copy.side_changed.emit()
	farm.side_changed.emit()
	var late: Node = net._join()
	if late == null:
		return "Could not join after the event."
	var later: Array = _listen(late.commands.state, place, at)
	late.commands.state.side_changed.emit()
	for ear: SceneSounds in _ears:
		_step(ear)
	if host != task[8] or friend != host or not (away + far + later).is_empty():
		return "Host %s, guest %s, elsewhere %s, distant %s, later %s" % [host, friend, away, far, later]
	return ""


func test_right_and_wrong_sound_alike() -> String:
	return _check([
		[Offers._before_colder, GalleryQuests.ID, "halved", 15, LowerGallery.ID, LowerGallery.CELLS["1"], ANSWER, 1.0, [&"giggle"], true],
		[Offers._before_colder, GalleryQuests.ID, "halved", 15, LowerGallery.ID, LowerGallery.CELLS["3"], ANSWER, 3.0, [&"giggle"], false],
		[Offers._before_goat, GoatPrint.ID, "loose", 0, TOWN, GoatPrint.PADS[0][0], ANSWER, 11.0, [&"bleat"], true],
		[Offers._before_goat, GoatPrint.ID, "loose", 0, TOWN, GoatPrint.PADS[0][1], ANSWER, 12.0, [&"bleat"], false],
		[Offers._before_survey, FizzSurvey.ID, "tasted", 1, TOWN, FizzSurvey.TABLE, ANSWER, 2.0, [], true],
		[Offers._before_survey, FizzSurvey.ID, "tasted", 1, TOWN, FizzSurvey.TABLE, ANSWER, 1.0, [], false],
	])


func test_each_shared_moment_once_in_its_place() -> String:
	var cases: Array = [
		[Offers._before_hill, HillQuests.ID, "asked", 0, FARM, CupboardCrack.MOUTH, STEP, "open", [&"crowbar"], true],
		[Offers._before_hill, HillQuests.ID, "open", 0, AiringCupboard.ID, AiringCupboard.CELLS.breathing_gap, READ, HillQuests.LUNG, [&"breath"], true],
		[Offers._before_watches, WatchesQuest.ID, "timed", 127, WinterGarden.ID, WinterGarden.CELLS.crank, STEP, "open", [&"crank", &"snow_off"], true],
		[Offers._before_cloud, YardQuests.ID, "asked", 0, MaybeYard.ID, MaybeYard.CELLS.cloud_oven, STEP, "open", [&"thunder"], true],
		[Offers._before_survey, FizzSurvey.ID, "seen", 1, TOWN, FizzSurvey.TABLE, STEP, "open", [&"cups"], true],
		[Offers._before_survey, FizzSurvey.ID, "shuffled", 1, TOWN, FizzSurvey.TABLE, STEP, "serve", [&"cups"], true],
		[Offers._before_survey, FizzSurvey.ID, "seen", 1, TOWN, FizzSurvey.TABLE, STEP, "serve", [], false],
		[Offers._before_peas, PeasQuest.ID, "heard", 0, FARM, PeasQuest.CLOTH, READ, 0, [&"peas"], true],
	]
	for stage: String in ["asked", "set"]:
		cases.append([Offers._before_soup, SoupQuest.ID, stage, 0, MaybeYard.ID, MaybeYard.CELLS[SoupQuest.SPOT], STEP, "serve", [&"pour"], true])
	for i: int in range(1, 4):
		cases.append([Offers._before_tune, TuneQuest.ID, TuneQuest.STAGES[i], (1 << i) - 1, LowerGallery.ID, LowerGallery.CELLS.tubes, READ, i, [&"pour"], true])
	for i: int in range(2, DipstickQuest.MARKS + 2):
		cases.append([Offers._before_dipstick, DipstickQuest.ID, "caught", (1 << i) - 1, NumberNought.ID, NumberNought.CELLS.tank, READ, i, [&"pour"], true])
	return _check(cases)


func test_loading_the_cleared_roof_is_silent() -> String:
	var rooms := Places.new()
	return rooms._in(WalkAreaScene.SCENE_PATH, func(_scene: Node, sounds: PlaceSounds) -> String:
		var row: Dictionary = GameState.side_state[WatchesQuest.ID]
		row.stage = "timed"
		GameState.side_changed.emit()
		row.stage = "clear"
		GameState.farm_loaded.emit()
		GameState.side_changed.emit()
		_step(sounds)
		GameState.side_changed.emit()
		_step(sounds)
		if not rooms._heard.is_empty():
			return "Loading played %s" % [rooms._heard]
		row.stage = "timed"
		GameState.side_changed.emit()
		row.stage = "clear"
		GameState.side_changed.emit()
		_step(sounds)
		return "" if rooms._heard == [&"crank", &"snow_off"] else "Live roof was %s" % [rooms._heard], WinterGarden.ID)


func test_two_hands_on_one_crank() -> String:
	var why: String = net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_watches(farm)
		farm.side_quests()
		var id: String = WatchesQuest.ID
		farm.side_state[id].merge({"stage": "timed", "found": 127}, true)
		for player: String in [farm.local_player_id, net._id(guest)]:
			Room.stand(farm, WinterGarden.CELLS.crank, WinterGarden.ID, player)
		if not _sync(farm, guest.commands.state):
			return "No crank."
		var a: Array = _listen(farm, WinterGarden.ID, Vector3.ZERO)
		var b: Array = _listen(guest.commands.state, WinterGarden.ID, Vector3.ZERO)
		FarmCommands.guest = true
		var remote: Array = net._send(guest, STEP, [id, "open"])
		FarmCommands.guest = false
		var local: Array = net._send(net._host_end, STEP, [id, "open"])
		if not net._both(func() -> bool: return remote.size() == 1 and local.size() == 1) or remote[0].ok == local[0].ok:
			return "Expected one turn."
		if not _sync(farm, guest.commands.state):
			return "No shared roof."
		for ear: SceneSounds in _ears:
			_step(ear)
		return "" if a == [&"crank", &"snow_off"] and a == b else "Two hands played %s and %s" % [a, b])
	for ear: SceneSounds in _ears:
		ear.free()
	_ears.clear()
	return why


func test_slide_and_drum_at_departure_only() -> String:
	var held: Array[String] = CoopSession.players.duplicate()
	CoopSession.players.append("visitor")
	var why: String = _exit_check(LowerGallery.ID, LowerGallery.SLIDE, LowerGallery.OUT, &"slide")
	if why == "":
		why = _exit_check(NumberNought.ID, NumberNought.ROPE, NumberNought.HOIST, &"drum")
	CoopSession.players.assign(held)
	CoopWalkers.in_area.erase("visitor")
	SideRooms.clear_arrival()
	return why


func _exit_check(place: String, door: String, cell: Vector2i, shot: StringName) -> String:
	var rooms := Places.new()
	return rooms._in(WalkAreaScene.SCENE_PATH, func(scene: WalkAreaScene, sounds: PlaceSounds) -> String:
		var at: Vector3 = scene.area.cell_to_world(cell)
		for spot: Vector3 in [scene.area.cell_to_world(scene.area.spawn_cell), at]:
			CoopWalkers.in_area["visitor"] = {"area": place, "pose": [spot.x, spot.y, spot.z, 0.0, 0.0]}
			scene._show_friends(0.05)
			_step(sounds)
			if not rooms._heard.is_empty():
				return "Arrival played " + shot
			CoopWalkers.in_area.erase("visitor")
			scene._show_friends(0.05)
			scene._show_friends(0.05)
			_step(sounds)
			if rooms._heard != ([shot] if spot == at else []):
				return "Friend leaving %s played %s" % [spot, rooms._heard]
			rooms._heard.clear()
		scene.walker.global_position = at
		scene.use_side_door(door)
		scene.use_side_door(door)
		_step(sounds)
		return "" if rooms._heard == [shot] else "Taking %s played %s" % [door, rooms._heard], place)


func test_two_pours_in_one_update_and_a_load_between_them() -> String:
	var rooms := Places.new()
	return rooms._in(WalkAreaScene.SCENE_PATH, func(_scene: Node, sounds: PlaceSounds) -> String:
		var row: Dictionary = GameState.side_state[DipstickQuest.ID]
		row.merge({"stage": "caught", "found": 3}, true)
		GameState.side_changed.emit()
		row.found = 15
		GameState.side_changed.emit()
		_step(sounds)
		if rooms._heard != [&"pour", &"pour"]:
			return "Two new marks played %s" % [rooms._heard]
		row.found = 63
		GameState.side_changed.emit()
		GameState.farm_loaded.emit()
		_step(sounds)
		return "" if rooms._heard.size() == 2 else "A pour crossed a load.", NumberNought.ID)


func test_steady_requests_do_not_postpone_a_pour() -> String:
	var rooms := Places.new()
	return rooms._in(WalkAreaScene.SCENE_PATH, func(scene: WalkAreaScene, sounds: PlaceSounds) -> String:
		var watch: QuestSounds = scene.quest_sounds
		watch._repeat(&"pour", 2)
		for i: int in 5:
			sounds._process(0.05)
			watch._process(0.05)
			watch.depart(NumberNought.ROPE)
		return "" if rooms._heard == [&"pour", &"pour"] else "Steady departures left %s" % [rooms._heard], NumberNought.ID)
