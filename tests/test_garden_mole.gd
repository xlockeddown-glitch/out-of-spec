extends "res://tests/moon_animal_play.gd"
## The mole of the winter garden (GardenMole, slice 1266): the hills a day deals, and the game as it is played with the
## key, the pad and the mouse, also with the games' own setting. What the host says to a guest is in
## test_moon_meetings_coop.gd, and its words are in test_place_animals.gd.

const Yard: GDScript = preload("res://tests/test_maybe_yard.gd")


func _in_garden(body: Callable, mode: MinigameSettings.Mode = MinigameSettings.Mode.STANDARD) -> String:
	var yard: RefCounted = Yard.new()
	var met: Dictionary = GameState.animals_met.duplicate(true)
	var asked: bool = FarmCommands.guest
	var held := MinigameSettings.mode()
	MinigameSettings.set_mode(mode)
	var problem: String = await yard._held(func() -> String:
		return await StateHelper.new()._with_state(func() -> String:
			GameState.local_player_id = ME
			GameState.animals_met = {}
			GameClock.elapsed_days = DAY + 0.4
			var scene: WalkAreaScene = yard._scene(WinterGarden.ID)
			await _tree().physics_frame
			await _tree().physics_frame
			var said := "There is no mole."
			for job: Node3D in scene.cave_jobs:
				if job is GardenMole:
					job.set_process(false)
					said = await body.call(scene, job)
			scene.free()
			return said))
	GameState.animals_met = met
	FarmCommands.guest = asked
	MinigameSettings.set_mode(held)
	return problem


func _walk_to(scene: WalkAreaScene, at: Vector3) -> void:
	scene.walker.global_position = Vector3(at.x, scene.walker.global_position.y, at.z)
	scene.walker.velocity = Vector3.ZERO
	scene._hint_dirty = true


func _step(way: String, mole: GardenMole) -> void:
	if way == "click":
		mole.click.clicked.emit()
	else:
		_press(way == "pad")


## Waits by its hill until it has dug home, and asks it for a game.
func _start(scene: WalkAreaScene, mole: GardenMole, way: String = "click") -> bool:
	_run(mole, func() -> bool: return mole.stage == MoonAnimal.Stage.IDLE and not mole.is_digging_home())
	_walk_to(scene, mole.global_position + Vector3(0.9, 0, 0.9))
	mole._process(0.05)
	_step(way, mole)
	return _run(mole, func() -> bool: return mole.stage == MoonAnimal.Stage.PLAY, 3.0)


func test_a_day_deals_hills_for_every_knock_and_every_miss() -> String:
	var first: Dictionary = {}
	var days: Dictionary = {}
	var say := MoonMeetings.words("garden_mole")
	for day: int in 60:
		var made := MoonMeetings.plan(77, "garden_mole", day, 0)
		if made != MoonMeetings.plan(77, "garden_mole", day, 0):
			return "The mole has two minds."
		if made.path.size() < 1 + int(say.pops) - 1 + int(say.misses) or made.path.min() < 0 or made.path.max() >= GardenMole.HILLS.size():
			return "Not enough hills, or one that isn't there: %s" % made
		for i: int in range(1, made.path.size()):
			if made.path[i] == made.path[i - 1]:
				return "It digs to the hill it is in: %s" % made
		first[made.path[0]] = true
		days[str(made.path)] = true
	return "" if first.size() == MoonMeetings.MOLE_HILLS and GardenMole.HILLS.size() == MoonMeetings.MOLE_HILLS and days.size() > 30 \
			else "Too much the same: %d first hills, %d days." % [first.size(), days.size()]


func test_it_is_found_with_the_key_the_pad_and_a_click() -> String:
	for way: String in ["key", "pad", "click"]:
		var why: String = await _in_garden(func(scene: WalkAreaScene, mole: GardenMole) -> String:
			if not _start(scene, mole, way):
				return "It does not want to play."
			for nth: int in 3:
				if not _run(mole, func() -> bool: return mole.is_shaking()):
					return "No hill shakes after %d knocks." % nth
				# From across the room nothing happens but a word.
				_walk_to(scene, mole.global_position + Vector3(mole.near_m + 1.0, 0, 0))
				mole.knock()
				if mole.pops != nth:
					return "One can knock from across the room."
				_walk_to(scene, mole.global_position + Vector3(0.9, 0, 0.9))
				mole._process(0.05)
				if not str(scene.nearest_target().get("hint", "")).ends_with(mole.words().knock):
					return "The key says: %s" % [scene.nearest_target()]
				_step(way, mole)
				if mole.pops != nth + 1 or mole.is_shaking():
					return "Knock %d does not count." % (nth + 1)
			if not _run(mole, func() -> bool: return mole.stage == MoonAnimal.Stage.SHOW, 5.0) or not mole.good:
				return "Three knocks are not enough."
			if not GameState.met_today("garden_mole", ME):
				return "Nobody wrote it down."
			if not _run(mole, func() -> bool: return mole.stage == MoonAnimal.Stage.IDLE and not mole.is_digging_home()):
				return "It never goes home."
			return "")
		if why != "":
			return "%s: %s" % [way, why]
	return ""


func test_being_late_costs_nothing_and_it_plays_again() -> String:
	return await _in_garden(func(scene: WalkAreaScene, mole: GardenMole) -> String:
		if not _start(scene, mole):
			return "It does not want to play."
		if not _run(mole, func() -> bool: return mole.stage == MoonAnimal.Stage.SHOW, 90.0) or mole.good or mole.misses != int(mole.words().misses):
			return "It never gives up: %d misses." % mole.misses
		if GameState.met_today("garden_mole", ME):
			return "Being late counts as a meeting."
		if not _start(scene, mole) or mole.misses != 0 or mole.pops != 0:
			return "It does not play a second time."
		# Two misses and three knocks: there are hills for all of them.
		for late: bool in [true, false, true, false, false]:
			if not _run(mole, func() -> bool: return mole.is_shaking()):
				return "No more hills after %d." % mole.leg
			if late:
				_run(mole, func() -> bool: return not mole.is_shaking())
			else:
				_walk_to(scene, mole.global_position + Vector3(0.9, 0, 0.9))
				mole.knock()
		_run(mole, func() -> bool: return mole.stage == MoonAnimal.Stage.SHOW, 5.0)
		return "" if mole.good else "Two misses are too many.")


func test_the_mole_takes_the_games_own_setting() -> String:
	var spans: Array[float] = []
	for mode: MinigameSettings.Mode in [MinigameSettings.Mode.STANDARD, MinigameSettings.Mode.RELAXED, MinigameSettings.Mode.OFF]:
		var why: String = await _in_garden(func(scene: WalkAreaScene, mole: GardenMole) -> String:
			spans.append(mole.shake_s())
			if mode != MinigameSettings.Mode.OFF:
				return ""
			if not _start(scene, mole) or not _run(mole, func() -> bool: return mole.is_shaking()):
				return "No hill shakes."
			_run(mole, func() -> bool: return not mole.is_shaking(), 60.0)
			if not mole.is_shaking():
				return "It does not wait."
			_walk_to(scene, mole.global_position + Vector3(0.9, 0, 0.9))
			mole.knock()
			_run(mole, func() -> bool: return mole.stage == MoonAnimal.Stage.SHOW, 5.0)
			return "" if mole.good else "One knock is not enough with the games off.", mode)
		if why != "":
			return why
	return "" if spans[1] > spans[0] and spans[2] > spans[1] else "One has as long with every setting: %s" % [spans]


func test_its_hills_are_open_and_apart() -> String:
	return await _in_garden(func(scene: WalkAreaScene, _mole: GardenMole) -> String:
		var ground := scene.state.reachable(scene.area.spawn_cell)
		for cell: Vector2i in GardenMole.HILLS:
			if cell not in ground:
				return "Nobody gets to the hill at %s." % cell
			for target: Array in scene.area.targets():
				if Vector2(target[2] - cell).length() * WalkArea.CELL_M < 2.5:
					return "The hill at %s is on top of %s." % [cell, target]
			for other: Vector2i in GardenMole.HILLS:
				if other != cell and Vector2(other - cell).length() * WalkArea.CELL_M < 4.0:
					return "Two hills at %s." % cell
		return "")
