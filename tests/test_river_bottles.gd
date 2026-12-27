extends "res://tests/coop_farm.gd"

const Rules: GDScript = preload("res://scripts/world/river_bottles.gd")
const World: GDScript = preload("res://tests/test_claim_world.gd")
const ME: String = GameState.HOST_PLAYER_ID
const SEED: int = 754
const REEDS := Vector2(-49, 29)


func test_exactly_one_bay() -> String:
	for day: int in 200:
		for slot: int in 3:
			var chart: Dictionary = Rules.chart(day, slot, SEED)
			var fits: Array[int] = []
			for bay: int in 3:
				if chart.rocks[bay] != chart.no_rock and chart.trees[bay] != chart.no_tree:
					fits.append(bay)
			if fits != [Rules.answer(day, slot, SEED)]:
				return "Day %d, bottle %d leaves %s." % [day, slot, fits]
	return ""


# Walk the last few steps from a cell the rover can reach.
func _walkable(open: Dictionary, foot: Vector2) -> bool:
	for angle: int in 12:
		var step: Vector2 = Vector2.from_angle(angle * PI / 6) * 0.25
		for n: int in 16:
			var at: Vector2 = foot + step * n
			if not Rules.bank(at) or WestRiver.gap_m(at) < 0.4 or at.distance_to(Rules.BANK) < 1.7:
				break
			if open.has(Terrain.cell_at(at)):
				return true
	return false


func test_sixty_days_on_water() -> String:
	var context: Dictionary = LayoutSweep.lane_context()
	var open: Dictionary = LayoutSweep._reachable(context.fixed)
	for foot: Vector2 in [Vector2(-40.3, 21), REEDS]:
		if not Rules.bank(foot) or WestRiver.gap_m(foot) < 0.4 or not _walkable(open, foot):
			return "No path to %s." % foot
	for day: int in 60:
		for slot: int in 3:
			var start: float = GameClock.elapsed_at_hour(day, [8, 12, 17][slot])
			if Rules.position_at(day, slot, start - 0.00001).is_finite() or Rules.position_at(day, slot, day).is_finite():
				return "A bottle came early or stayed past dawn."
			for minute: int in range(241):
				var now: float = start + minute / 1440.0
				var at: Vector2 = Rules.position_at(day, slot, now)
				if WestRiver.depth_m(at) <= 0 or WestRiver.current(at) != 1 or WestRiver.on_bridge(at):
					return "A bottle ran aground at %s." % at
				if minute < 231 and at.distance_to(Rules.position_at(day, slot, now + GameClock.MAX_AHEAD_DAYS)) > 0.8:
					return "Clock allowance too small."
				if minute == 60 and at.distance_to(Vector2(-40.3, 21)) > 2.5:
					return "Out of reach in passing."
				if minute == 240 and (at.distance_to(REEDS) > 2.5 or not at.is_equal_approx(Rules.position_at(day, slot, day - 0.00001))):
					return "Missed the reeds."
	return ""


func _farm(check: Callable) -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(754)
	farm.walkers_node = WalkersScript.new()
	farm.walkers_node.stand(ME, Vector3(REEDS.x, 0, REEDS.y))
	var old: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(0, 22)
	var result: Variant = check.call(farm)
	GameClock.elapsed_days = old
	farm.walkers_node.free()
	farm.free()
	return result if result is String else "Stopped early."


func test_host_checks_place() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.player_places[ME] = [ZonePresence.DOME, 0]
		var before: Dictionary = farm.farm_to_dict()
		if farm.read_bottle(0, 0, Rules.answer(0, 0, SEED), ME) == "" or before != farm.farm_to_dict():
			return "A walker in the dome collected river mail."
		return "")


func test_refusals_change_nothing() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var commands: Node = preload("res://scripts/autoload/FarmCommands.gd").new()
		commands.state = farm
		commands.walkers = farm.walkers_node
		var right: int = Rules.answer(0, 0, SEED)
		var before: Dictionary = farm.farm_to_dict()
		var failed: bool = false
		for args: Array in [[0, 0, NAN], [0, 0, {}], [0, 0, "x".repeat(9000)], [0], [1, 0, right], [0, -1, right], [0, 0, 3], [0, 0, (right + 1) % 3]]:
			if commands.execute(ME, &"read_bottle", args) == "" or before != farm.farm_to_dict():
				failed = true
		commands.free()
		if failed or farm.read_bottle(0, 0, right, "player_88") == "":
			return "Bad or unpaid pick changed the farm."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(0, 7)
		if farm.read_bottle(0, 0, right, ME) == "":
			return "Early payment."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(0, 22)
		for at: Vector3 in [Vector3.ZERO, Vector3(-50, 0, 28), Vector3(NAN, 0, 29), Vector3(-49, NAN, 29), Vector3(-49, 0, 31.5)]:
			farm.walkers_node.stand(ME, at)
			if farm.read_bottle(0, 0, right, ME) == "" or before != farm.farm_to_dict():
				return "Accepted %s." % at
		farm.walkers_node.out.clear()
		return "Read while driving." if farm.read_bottle(0, 0, right, ME) == "" else "")


func test_three_a_day_and_letters() -> String:
	if Rules.HOURS != [8, 12, 17] or Rules.LETTERS.size() != 18:
		return "Wrong delivery schedule."
	return _farm(func(farm: GameStateScript) -> String:
		var letters: Array[String] = []
		for day: int in [6, 4, 2, 0, 1, 3, 5]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 22)
			var before: int = farm.skill_xp("navigation", ME)
			for slot: int in [2, 0, 1]:
				var right: int = Rules.answer(day, slot, SEED)
				if farm.read_bottle(day, slot, right, ME) != "":
					return "Missing bottle."
				var kept: Dictionary = farm.farm_to_dict()
				if farm.read_bottle(day, slot, right, ME) != Rules.ALREADY or kept != farm.farm_to_dict():
					return "A lost reply paid twice."
				var reads: PackedInt32Array = Rules.receipts(farm.bottle_post, ME)
				var letter: String = Rules.letter(reads, day, slot)
				if letter != Rules.LETTERS[letters.size() % 18] or letter.length() > 140 or (letters.size() < 18 and letter in letters):
					return "Letter out of order."
				letters.append(letter)
			var paid: int = farm.skill_xp("navigation", ME) - before
			var stone: int = DataManager.get_record(&"skills", "forage_stone", "xp_sources").xp
			if paid != 6 or paid > 2 * stone or farm.read_bottle(day, 3, 0, ME) == "":
				return "Three must pay 6, below two stones in ten minutes."
			var book: Dictionary = farm.farm_to_dict()
			var file: PackedByteArray = SaveGame.to_file_bytes({"clock": {"elapsed_days": maxf(GameClock.elapsed_days, 0)}, "farm": book})
			var got: Dictionary = SaveGame.from_file_bytes(file, "post")
			if not got.has("data") or farm.farm_from_dict(got.data.farm) != "" or farm.bottle_post != book.bottle_post:
				return "Lost the post on day %d. %s" % [day, got.get("problem", "")]
		GameClock.elapsed_days = GameClock.elapsed_at_hour(0, 22)
		if farm.read_bottle(0, 0, Rules.answer(0, 0, SEED), ME) != Rules.ALREADY or farm.bottle_post.total != 21:
			return "Clock rollback erased a receipt."
		return "")


func test_bad_and_old_books() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.read_bottle(0, 0, Rules.answer(0, 0, SEED), ME)
		var book: Dictionary = farm.farm_to_dict()
		var many := PackedInt32Array()
		many.resize(10001)
		for bad: Variant in [false, NAN, [], {"total": 0}, {"total": 1000000001, "readers": {}}, {"total": 1, "readers": 9},
				{"total": 2, "readers": {ME: PackedInt32Array([0, 0])}}, {"total": 1, "readers": {ME: PackedInt32Array([-1])}},
				{"total": 1, "readers": {"player_88": PackedInt32Array([0])}}, {"total": 1, "readers": {ME: [0]}}, {"total": 10001, "readers": {ME: many}}, {"total": 1, "readers": {1: many}}]:
			book.bottle_post = bad
			if farm.farm_from_dict(book) == "" or farm.bottle_post.total != 1:
				return "Accepted a bad book."
		book.erase("bottle_post")
		return "" if farm.farm_from_dict(book) == "" and farm.bottle_post.is_empty() else "Old book kept another farm's mail.")


func test_post_and_rack() -> String:
	var seen: int = 0
	for across: int in range(-5, 6):
		for depth: float in [-0.25, 0.25]:
			var at: Vector2 = Rules.BANK + Vector2(across * 0.25, depth).rotated(-PI / 4)
			if not Rules.bank(at) or WestRiver.on_bridge(at, 2) or not RiverPumpSite.use_at(at).is_empty() or WestRiver.shore_m(at) >= WestRiver.PLANTS_M:
				return "Post off its protected bank at %s." % at
			if Terrain.height(at, GameState.dug) > 0.27 or Terrain.height(at, GameState.dug) < -0.4:
				return "Unsupported post at %s." % at
	var plants: Dictionary = RiverLook.plant_places()
	for group: Array in plants.values():
		for plant: Transform3D in group:
			var offset: Vector2 = (Vector2(plant.origin.x, plant.origin.z) - Rules.BANK).rotated(PI / 4)
			if absf(offset.x) < 1.42 and absf(offset.y) < 0.43:
				return "Plant at %s under the rack." % plant.origin
	for threshold: int in [1, 6, 15, 30, 60]:
		if Rules.shelves(threshold - 1) != seen or Rules.shelves(threshold) != seen + 1:
			return "Wrong shelf at %d." % threshold
		seen += 1
	return ""


func test_camera_prompt_order_and_cost() -> String:
	var world: World = World.new()
	var held: Dictionary = world._saved()
	var paused: bool = GameClock.paused
	var scale: float = world._tree().root.content_scale_factor
	world._tree().root.content_scale_factor = GameSettings.TEXT_SIZES[-1]
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 22)
	var farm: Node = await world._open_farm()
	var poles: Dictionary = GameState.fishing_poles
	GameState.fishing_poles = {ME: {"kind": "spare"}}
	var why: String = await _on_bank(world, farm)
	GameState.fishing_poles = poles
	world._end_farm(farm)
	world._put_back(held)
	GameClock.paused = paused
	world._tree().root.content_scale_factor = scale
	return why


func _on_bank(world: World, farm: Node) -> String:
	var post: Node = farm._bottles
	await world._stand(REEDS)
	# The farm moves the walker and points the camera at it on a physics tick; wait for that, or the camera can still be on the rover.
	var camera: IsoCamera = farm._world_camera
	for _wait: int in 120:
		if camera.target != null and Vector2(camera.target.global_position.x, camera.target.global_position.z).distance_to(REEDS) < 2.0:
			break
		await world._frames()
	post.refresh()
	if post.target() < 0 or farm.verb_target().get("verb") != "Fish" or not post.flag.visible:
		return "Fishing and a scoop must both be offered."
	camera.global_position = camera._desired_position()
	var base: Vector3 = post.rack.global_position + Vector3.UP
	if not camera.is_position_in_frustum(base) or camera.unproject_position(base).distance_to(camera.unproject_position(base + Vector3.UP * 0.62)) < 5:
		return "Shelves indistinguishable at the farm camera."
	var chart: Node = farm.find_child("BottleChart", true, false)
	var problem: String = await _controls(world, chart)
	if problem != "":
		return problem
	# Compare at one instant before physics separates the walker and rover.
	var rover: RoverController = farm._rover
	rover.global_position = GameState.standing_at(ME) + Vector3.RIGHT * 0.1
	if not farm._rover_nearer_than(1.0) or farm.verb_target().get("action") != &"get_out_in":
		return "A parked rover lost its place. %s" % farm.verb_target()
	await world._stand(RiverPump.PUMP_AT)
	if farm._river_chosen() != "pump" or post.target() != -1:
		return "Pump lost E."
	var before: int = post.checks
	for tick: int in 120:
		post._process(1.0 / 120)
	if post.checks - before > 4:
		return "More than four position checks a second."
	var book: Dictionary = GameState.bottle_post
	GameState.bottle_post = {"total": 6, "readers": {"player_10": [1], "player_9": [2], "player_2": [3], "player_7": [4, 5]}}
	post.show_rack(60)
	var board: String = post.names.text
	GameState.bottle_post = book
	if board != "TOP READERS\nPLAYER 7\nPLAYER 2\nPLAYER 9":
		return "Readers in the wrong order: %s." % board
	post.show_rack(60)
	var faces: int = 0
	var surfaces: int = 0
	for item: MeshInstance3D in post.find_children("*", "MeshInstance3D", true, false):
		faces += item.mesh.get_faces().size() / 3
		surfaces += item.mesh.get_surface_count()
	print("Bottle post and mail: %d triangles and %d surfaces." % [faces, surfaces])
	return "" if faces > 0 and faces <= 4500 and surfaces <= 12 else "Bottle budget exceeded."


func _controls(world: World, chart: Node) -> String:
	var root: Window = world._tree().root
	var saved: Dictionary = GameState.bottle_post.duplicate(true)
	root.push_input(world._press(KEY_SPACE))
	await world._frames()
	if not chart.page.visible or not chart.page.get_global_rect().encloses(chart.shell.panel.get_global_rect()):
		return "The chart didn't open or fit."
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = 0.9
	root.push_input(stick)
	root.push_input(stick)
	if not chart.bays[1].has_focus():
		return "One push moved twice."
	root.push_input(world._press(KEY_ESCAPE))
	if chart.page.visible or RoverController.input_blocked or GameState.bottle_post != saved:
		return "Closing took the bottle."
	chart.prompt.pressed.emit()
	var right: int = Rules.answer(chart.day, chart.slot, GameState.world_seed)
	var wrong: Button = chart.bays[(right + 1) % 3]
	wrong.pressed.emit()
	if not wrong.disabled or GameState.bottle_post != saved:
		return "Wrong bay. Visible %s, blocked %s, message %s, book %s." % [chart.page.visible, chart._blocked(), chart.message.text, GameState.bottle_post]
	var old: Callable = FarmCommands.remote
	var problem: String = ""
	for lost: String in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT]:
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> String: return lost
		chart.send(right)
		if not chart.retry.visible or chart.pick != right:
			problem = "Lost the pick after " + lost
	FarmCommands.remote = old
	FarmCommands.guest = false
	chart.dismiss()
	chart.open()
	chart.retry.pressed.emit()
	if not chart.paid or chart.message.text != Rules.LETTERS[0] or GameState.bottle_post.total != 1:
		return "No letter after retry."
	chart.dismiss()
	chart.open()
	GameClock.elapsed_days = 1
	chart._process(0.1)
	if chart.page.visible or RoverController.input_blocked:
		return "Chart stayed open across dawn."
	return problem


func test_seeded_by_the_world_and_wording() -> String:
	var differs: bool = false
	for day: int in 40:
		for slot: int in 3:
			if Rules.chart(day, slot, 5) != Rules.chart(day, slot, 5):
				return "Same seed, different chart."
			differs = differs or Rules.chart(day, slot, 5) != Rules.chart(day, slot, 6)
	if not differs:
		return "Every world gets the same charts."
	var one: String = Rules.summary(PackedInt32Array([0, 1, 2]))
	var two: String = Rules.summary(PackedInt32Array([0, 1, 2, 3, 4, 5]))
	var none: String = Rules.summary(PackedInt32Array([0, 1]))
	if not one.ends_with("1 day with all three.") or not two.ends_with("2 days with all three.") or not none.ends_with("0 days with all three."):
		return "Wrong wording: %s / %s / %s" % [one, two, none]
	return ""


func test_full_log_refusal_changes_nothing() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var row := PackedInt32Array()
		for code: int in range(1, 10001):
			row.append(code)
		farm.bottle_post = {"total": 10000, "readers": {ME: row}}
		var answer: String = farm.read_bottle(0, 0, Rules.answer(0, 0, SEED), ME)
		var kept: PackedInt32Array = Rules.receipts(farm.bottle_post, ME)
		if answer != "The log is full.":
			return "Expected a full log, got '%s'." % answer
		if kept.size() != 10000 or farm.bottle_post.total != 10000 or not Rules.valid(farm.bottle_post, []):
			return "A refusal edited the saved row: %d codes, total %d." % [kept.size(), farm.bottle_post.total]
		return "")


# A foot on the bank between `low` and `high` metres from `near`, or INF.
func _bank_point(near: Vector2, low: float, high: float, fits: Callable) -> Vector2:
	for step: int in range(0, 20):
		for angle: int in 72:
			var foot: Vector2 = near + Vector2.from_angle(angle * PI / 36) * lerpf(low, high, step / 19.0)
			if Rules.bank(foot) and WestRiver.shore_m(foot) >= 0 and fits.call(foot):
				return foot
	return Vector2.INF


# How far the foot is from the nearest spot the bottle held within the grace window.
func _nearest(foot: Vector2, day: int, slot: int, now: float) -> float:
	var best: float = INF
	for back: int in Rules.GRACE_MIN + 1:
		best = minf(best, foot.distance_to(Rules.position_at(day, slot, now - back / 1440.0)))
	return best


func test_drift_never_costs_a_right_answer() -> String:
	var paused: bool = GameClock.paused
	GameClock.paused = false
	var why: String = _farm(func(farm: GameStateScript) -> String:
		var first: float = GameClock.elapsed_at_hour(0, 8) + 30.0 / 1440.0
		var slow: float = first + 45.0 / 1440.0
		var late: float = first + 150.0 / 1440.0
		var start: Vector2 = Rules.position_at(0, 0, first)
		var right: int = Rules.answer(0, 0, SEED)
		var foot: Vector2 = _bank_point(start, 2.0, 2.45, func(at: Vector2) -> bool:
			return at.distance_to(Rules.position_at(0, 0, slow)) > Rules.REACH + 0.2 and _nearest(at, 0, 0, late) > Rules.REACH + 0.2)
		if not foot.is_finite():
			return "No bank spot for the drift test."
		farm.walkers_node.stand(ME, Vector3(foot.x, 0, foot.y))
		GameClock.elapsed_days = late
		var gone: String = farm.read_bottle(0, 0, right, ME)
		if gone == "" or not farm.bottle_post.is_empty():
			return "Someone who left long ago still read it: '%s'." % gone
		GameClock.elapsed_days = slow
		var cost: String = farm.read_bottle(0, 0, right, ME)
		if cost != "" or farm.bottle_post.get("total", 0) != 1:
			return "Slow reading lost a right answer: '%s'." % cost
		# At dawn the bottle is gone for everyone, even next to where it was.
		farm.bottle_post = {}
		GameClock.elapsed_days = 0.0
		farm.walkers_node.stand(ME, Vector3(REEDS.x, 0, REEDS.y))
		if farm.read_bottle(0, 0, right, ME) == "" or not farm.bottle_post.is_empty():
			return "A bottle was read after it vanished."
		return "")
	GameClock.paused = paused
	return why
