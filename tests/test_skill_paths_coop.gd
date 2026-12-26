extends "res://tests/coop_net.gd"

const HOST := "player_1"
const FRIEND := "player_2"
const TAKE := &"take_skill_step"
const BACK := &"return_skill_step"


func test_budget_order_and_refunds() -> String:
	var host: Node = _host()
	var farm: Node = host.commands.state
	if host.commands.execute(HOST, TAKE, ["stride"]) == "" or not farm.skill_picks.is_empty():
		return _finish("A step was taken without a point.")
	farm.player_skill_xp[HOST] = {"calibration": farm.xp_for_level(13)}
	for bad: String in ["unknown", "forage_"]:
		if host.commands.execute(HOST, TAKE, [bad]) == "":
			return _finish("Took " + bad)
	for id: String in ["stride", "forage_", "hand_mining"]:
		if host.commands.execute(HOST, TAKE, [id]) != "":
			return _finish("Could not take " + id)
	var original: Array = farm.skill_picks[HOST]
	if SkillPaths.left(farm, HOST) != 0 or host.commands.execute(HOST, BACK, ["stride"]) == "":
		return _finish("Steps cost 1, 1, 2 and come off in reverse.")
	if host.commands.execute(HOST, BACK, ["hand_mining"]) != "" or SkillPaths.left(farm, HOST) != 2 or original.size() != 3:
		return _finish("Refund the whole step on a copy.")
	return _finish(host.commands.execute(HOST, TAKE, ["steering_usage"]))


func test_guest_chooses_and_each_screen_follows() -> String:
	var host: Node = _host()
	var guest: Node = _guest(host)
	var other: Node = _guest(host)
	var farm: Node = host.commands.state
	var shown: Node = other.commands.state
	var changes: Array = []
	shown.skill_picks_changed.connect(func() -> void: changes.append(shown.skill_picks.duplicate(true)))
	for player: String in [HOST, FRIEND, "player_3"]:
		farm.give_skill_xp("agronomy", farm.xp_for_level(22), player)
	if host.commands.execute(FRIEND, TAKE, ["stride", HOST]) == "" or not farm.skill_picks.is_empty():
		return _finish("The sender supplied an owner.")
	for id: String in ["as_left_residual", "sweet", "bench_time", "job_pay", "job_pay"]:
		for link: Dictionary in host._links.values():
			link.tokens = host.BURST
		var answer: Array = _request(guest, TAKE, [id])
		if not _until(func() -> bool: return not answer.is_empty()) or answer != [""]:
			return _finish("Guest failed on %s: %s" % [id, answer])
	var bytes: PackedByteArray = FarmSync.capture(farm)
	FarmCommands.guest = true
	var problem: String = FarmSync.update(bytes, shown)
	FarmCommands.guest = false
	if problem != "" or shown.skill_picks.get(FRIEND, []).size() != 4 or changes.is_empty():
		return _finish("The other screen never saw the pin. " + problem)
	var marks: Dictionary = FarmSync.marks_of(FarmSync.snapshot(farm))
	if farm.skill_picks.keys() != [FRIEND] or SkillPaths.left(farm, FRIEND) != 0:
		return _finish("A repeat cost points or changed players.")
	var answer: Array = _request(guest, BACK, ["job_pay"])
	if not _until(func() -> bool: return answer == [""]):
		return _finish("No refund answer.")
	var now: Dictionary = FarmSync.snapshot(farm)
	var part: PackedByteArray = FarmSync.part(now, FarmSync.marks_of(now), marks, [], farm)
	FarmCommands.guest = true
	problem = FarmSync.update_part(part, shown)
	FarmCommands.guest = false
	if problem != "" or shown.skill_picks[FRIEND].size() != 3 or changes.size() != 2:
		return _finish("The refund did not reach both screens.")
	var erased: Array = []
	farm.skill_picks_changed.connect(func() -> void: erased.append(true))
	farm._forget_a_guest([HOST, "player_3"] as Array[String])
	return _finish("" if farm.skill_picks.is_empty() and erased == [true] else "Forgot the friend but kept their picks.")


func test_a_pin_is_worn_only_by_its_owner() -> String:
	var saved: Dictionary = GameState.skill_picks
	var walker := WalkerModel.new()
	var problem: String = ""
	for path: Dictionary in SkillPaths.book().paths:
		GameState.skill_picks = {FRIEND: path.steps.duplicate()}
		walker.dress_suit(HOST)
		if not walker._pins.is_empty():
			problem = "The friend's pin appeared on the host."
		walker.dress_suit(FRIEND)
		if walker._pins.size() != 1 or walker._pins[0].name != path.pin:
			problem = "Missing " + str(path.pin)
		GameState.skill_picks = {FRIEND: path.steps.slice(0, 3)}
		GameState.skill_picks_changed.emit()
		if not walker._pins.is_empty():
			problem = "The pin stayed after a refund."
	walker.free()
	GameState.skill_picks = saved
	GameState.skill_picks_changed.emit()
	return problem
