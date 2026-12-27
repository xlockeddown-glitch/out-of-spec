extends "res://tests/coop_farm.gd"

const FARM: String = ZonePresence.FARM
const HOST: String = GameState.HOST_PLAYER_ID
const Miner: GDScript = preload("res://tests/helpers/miner.gd")
const FAR := Vector3(999, 0, 999)
var _ears: Array[Ear] = []


class Ear extends SceneSounds:
	var heard: Array[StringName] = []
	var when: Array[float] = []
	var levels: Array[float] = []
	var pitches: Array[float] = []

	func _listen() -> void:
		played.connect(func(sound: StringName) -> void:
			heard.append(sound)
			when.append(_clock_s)
			levels.append(_voices[_voice - 1].volume_db)
			pitches.append(_voices[_voice - 1].pitch_scale))


func _listen(end: Node, place: String, at: Vector3) -> Ear:
	var ear := Ear.new()
	_ears.append(ear)
	(Engine.get_main_loop() as SceneTree).root.add_child(ear)
	DailySounds.listen(ear, place, func() -> Vector3: return at, end.commands.state, end.commands)
	return ear


func _step() -> void:
	for ear: Ear in _ears:
		for frame: int in 30:
			ear._process(0.05)
			for child: Node in ear.get_children():
				if child is DailySounds and child.is_processing():
					child._process(0.05)


func _check(body: Callable) -> String:
	var issue: String = _play(body)
	for ear: Ear in _ears:
		ear.free()
	_ears.clear()
	return issue


func _refill() -> void:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)


func test_opening_loading_and_turning_the_day_are_silent() -> String:
	return _check(func(farm: GameStateScript, _guest: Node) -> String:
		var day: int = GameClock.get_day_index()
		farm.animals_met = {"day": day, "players": {HOST: ["pair_0"]}}
		farm.dial_days = {HOST: {"camp_glass": day}}
		var room := _listen(_host_end, LowerGallery.ID, Vector3.ZERO)
		var ear := _listen(_host_end, FARM, Vector3.ZERO)
		_step()
		if not (room.heard + ear.heard).is_empty():
			return "Opening played %s" % [room.heard + ear.heard]
		var saved: Dictionary = farm.farm_to_dict().duplicate(true)
		farm.add_skill_xp(HOST, "hand_mining", 1, "mine_ripple_stone")
		farm.animals_met = {}
		farm.dial_days = {}
		farm.meetings_changed.emit()
		farm.dials_changed.emit()
		farm.dial_days = {HOST: {"camp_glass": day}}
		farm.dials_changed.emit()
		var why: String = farm.farm_from_dict(saved)
		if why != "":
			return why
		farm.dials_changed.emit()
		_step()
		GameClock.elapsed_days += 1
		farm.animals_met = {"day": day + 1, "players": {HOST: ["pair_0", "chicks_0"]}}
		farm.dial_days[HOST].camp_glass = day + 1
		farm.meetings_changed.emit()
		farm.dials_changed.emit()
		_step()
		return "" if (room.heard + ear.heard).is_empty() else "A load or new day played %s" % [room.heard + ear.heard])


func test_wrong_then_right_only_the_written_reading_travels() -> String:
	return _check(func(farm: GameStateScript, guest: Node) -> String:
		farm.groundfall_state = preload("res://tests/test_ring_case.gd").LANDED.duplicate(true)
		var id: String = "camp_glass"
		var at: Vector3 = DailyDials.SPOTS[id]
		var dial: Dictionary = DailyDials.row(id)
		var right: int = DailyDials.reading(farm.world_seed, dial, 7)
		var choices: Array[int] = DailyDials.choices(farm.world_seed, dial, 7)
		choices.erase(right)
		_walk(guest.commands.state.local_player_id, Vector2(at.x, at.z))
		var actor := _listen(guest, FARM, FAR)
		var near := _listen(_host_end, FARM, at)
		var far := _listen(_host_end, FARM, FAR)
		var away := _listen(_host_end, QuietHouse.ID, at)
		for choice: int in [choices[0], right, right]:
			_refill()
			_ask(guest, &"read_dial", [id, 7, choice])
		if not _both(func() -> bool: return guest.commands.state.dial_days == farm.dial_days):
			return "The reading did not arrive."
		farm.dials_changed.emit()
		_step()
		if actor.heard != [&"wrong", &"right"] or actor.when[1] - actor.when[0] < 0.2:
			return "Reader heard %s at %s" % [actor.heard, actor.when]
		if near.heard != [&"right"] or not (far.heard + away.heard).is_empty():
			return "Near %s, far %s, elsewhere %s" % [near.heard, far.heard, away.heard]
		if not is_equal_approx(db_to_linear(near.levels[0] - actor.levels[1]), FarmSounds.OTHERS_SHARE):
			return "Wrong level for the second player."
		return "")


func test_one_chip_per_deposit_and_no_echo_on_join() -> String:
	return _check(func(farm: GameStateScript, guest: Node) -> String:
		var area := WalkArea.get_area(LowerGallery.ID)
		var row: Dictionary = area.nodes.front()
		var at: Vector3 = area.cell_to_world(row.cell)
		var actor := _listen(_host_end, area.id, FAR)
		var friend := _listen(guest, area.id, at)
		var far := _listen(guest, area.id, FAR)
		var away := _listen(guest, SingingCave.ID, at)
		farm.side_state[GalleryQuests.ID].stage = "agreed"
		farm.add_skill_xp(HOST, "hand_mining", farm.xp_for_level(row.min_level))
		if Miner.mine(farm, area.id, row.id) != "" or Miner.mine(farm, area.id, row.id) == "":
			return "Expected exactly one successful strike."
		_host_sync.send_farm()
		if not _both(func() -> bool: return guest.commands.state.action_count(row.source, HOST) == 1):
			return "Guest missed the deposit."
		var late: Node = _join()
		if not late:
			return "Late join failed."
		var later := _listen(late, area.id, at)
		late.commands.state.skill_xp_changed.emit(HOST, "hand_mining")
		_step()
		if actor.heard != [&"chip"] or friend.heard != actor.heard or friend.levels[0] >= actor.levels[0]:
			return "Miner %s, nearby %s" % [actor.heard, friend.heard]
		return "" if (far.heard + away.heard + later.heard).is_empty() else "A distant or late chip.")


func test_two_people_greet_the_same_animal() -> String:
	return _check(func(farm: GameStateScript, guest: Node) -> String:
		var today: Array[Dictionary] = Meetings.for_day(farm.world_seed, 7)
		if today.is_empty():
			return "No farm meeting."
		var m: Dictionary = today.front()
		var at := Vector3(m.at.x, 0, m.at.y)
		var host := _listen(_host_end, FARM, at)
		var visitor := _listen(guest, FARM, at)
		_walk(HOST, m.at)
		_walk(guest.commands.state.local_player_id, m.at)
		_refill()
		var pending: Array = _request(guest, &"meet_animal", [m.id, 7])
		farm.meet_animal(m.id, 7)
		if not _both(func() -> bool: return pending.size() == 1 and guest.commands.state.animals_met == farm.animals_met):
			return "Missing visits."
		_step()
		for ear: Ear in [host, visitor]:
			if ear.heard != [&"chirp", &"chirp"] or ear.when[1] - ear.when[0] < 0.2:
				return "Two visitors heard %s at %s" % [ear.heard, ear.when]
		return "" if host.levels[0] > host.levels[1] and visitor.levels[0] < visitor.levels[1] else "Wrong greeter.")


func test_room_and_cave_pitches() -> String:
	return _check(func(farm: GameStateScript, _guest: Node) -> String:
		var pitches: Dictionary = {}
		for day: int in [7, 8]:
			GameClock.elapsed_days = day - 1
			var today: Array[Dictionary] = Meetings.rooms_for_day(farm.world_seed, day)
			if day == 7:
				today.append_array(Meetings.cave_for_day(farm.world_seed, day))
			for m: Dictionary in today:
				var ear := _listen(_host_end, m.area, FAR)
				farm.animals_met = {"day": day, "players": {HOST: [m.id]}}
				farm.meetings_changed.emit()
				farm.meetings_changed.emit()
				_step()
				if ear.heard != [&"chirp"]:
					return "%s heard %s" % [m.id, ear.heard]
				var spec: Dictionary = Meetings.ROOMS.get(m.id, Meetings.CAVES.get(m.id))
				pitches[spec.animal] = ear.pitches[0]
		for ear: Ear in _ears:
			if ear.heard.size() != 1:
				return "A chirp crossed rooms."
		return "" if pitches.size() == 3 and pitches.goat < pitches.hen and pitches.hen < pitches.rabbit else str(pitches))


func test_files_and_generator() -> String:
	var output: Array = []
	var script: String = ProjectSettings.globalize_path("res://tools/soundgen/build_daily_sounds.py")
	var python: String = "python" if OS.get_name() == "Windows" else "python3"
	# The generator needs numpy, which a player's or a gate's Python may not have.
	if OS.execute(python, ["-c", "import numpy"]) != 0:
		print("Skipped making the daily sounds again: this Python has no numpy.")
	elif OS.execute(python, [script, "--check"], output, true) != 0:
		return "Could not reproduce the sounds twice. %s" % [output]
	for sound: StringName in DailySounds.CLIPS:
		var path: String = "res://assets/sounds/daily_%s.wav" % sound
		var clip: AudioStreamWAV = AudioStreamWAV.load_from_file(path)
		if load(path) != DailySounds.CLIPS[sound] or clip.stereo or clip.mix_rate != 32000 \
				or clip.get_length() >= 0.6 or DailySounds.CLIPS[sound].loop_mode != AudioStreamWAV.LOOP_DISABLED:
			return "Wrong file, rate or length for " + sound
		var data: PackedByteArray = clip.data
		var peak: int = 0
		for i: int in range(0, data.size(), 2):
			peak = maxi(peak, absi(data.decode_s16(i)))
		if peak == 0 or peak >= 22936 or DailySounds.DB >= -13.0:
			return "Peak or level out of bounds for " + sound
	return ""
