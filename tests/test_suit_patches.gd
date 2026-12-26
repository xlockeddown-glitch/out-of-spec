extends RefCounted

const P := SuitPatches
const HOST: String = "player_1"
const State := preload("res://scripts/autoload/GameState.gd")


# Plain enumeration in tray order, including unused patches. No hole index.
func _possible(left: int, taken: int, start: int, budget: int, choices: Array[Array]) -> bool:
	if left == 0:
		return true
	if budget == 0:
		return false
	var need: int = 0
	for i: int in 36:
		need += (left >> i) & 1
	if need > 4 * budget:
		return false
	for i: int in range(start, 5):
		for mask: int in choices[i]:
			if mask & left and not (mask & taken) and _possible(left & ~mask, taken | mask, i + 1, budget - 1, choices):
				return true
	return false


func test_two_hundred_days() -> String:
	var elapsed: int = 0
	var prev: Array[int] = [0, 0]
	var choices: Array[Array] = [[], [], [], [], []]
	P.panel(1, 0, 0)
	for code: String in P.moves:
		choices[int(code[0])].append(P.moves[code])
	for day: int in 200:
		for slot: int in 2:
			var start: int = Time.get_ticks_usec()
			var panel := P.panel(750, day, slot)
			elapsed += Time.get_ticks_usec() - start
			if not is_same(panel, P.panel(750, day, slot)) or panel.holes == prev[slot]:
				return "Daily draw or cache changed."
			prev[slot] = panel.holes
			var count: int = 0
			for bit: int in 36:
				count += (panel.holes >> bit) & 1
			if count < 6 or count > 10 or P.covered(panel.solution) & panel.holes != panel.holes:
				return "Broken holes or solution."
			var fewest: int = 1
			while fewest <= 5 and not _possible(panel.holes, 0, 0, fewest, choices):
				fewest += 1
			if fewest != panel.fewest or fewest != slot + 2:
				return "Wrong minimum on day %d." % day
	print("Suit draw and search averaged %.3f ms." % (elapsed / 400000.0))
	return ""


func test_collars_and_grades() -> String:
	var seen: Array[String] = []
	for i: int in 12:
		var line := P.tag(123, i)
		if line in seen or line.length() > 90 or line != P.tag(123, i + 12):
			return "Broken collar order."
		seen.append(line)
	return "" if [P.grade(0), P.grade(1), P.grade(2), P.grade(3)] == ["neat", "sound", "patched", "patched"] else "Grade edges."


func _at_rail(check: Callable) -> String:
	var time: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.0
	var farm: State = State.new()
	farm.build_registry()
	farm.set_world_seed(750)
	var commands: Node = FarmCommands.get_script().new()
	var walk: Node = CoopWalkers.get_script().new()
	commands.state = farm
	commands.walkers = walk
	farm.walkers_node = walk
	farm.player_places[HOST] = [Shuttle.OUTER_MOONS, 0]
	farm.shuttle_trips[HOST] = {"moon": Shuttle.OUTER_MOONS, "ends_at": 10.0, "expedition": true}
	walk.on_moon[HOST] = {"moon": Shuttle.OUTER_MOONS, "pose": [P.AT.x, 0.0, P.AT.z, 0.0, 0.0]}
	var problem: String = check.call(farm, commands, walk.on_moon[HOST].pose)
	commands.free()
	walk.free()
	farm.free()
	GameClock.elapsed_days = time
	return problem


func test_host_requires_every_hole_and_legal_cloth() -> String:
	return _at_rail(func(farm: State, commands: Node, pose: Array) -> String:
		var good: String = P.panel(750, 0, 0).solution
		var before := farm.farm_to_dict()
		for args: Array in [[0, 0, good.left(4)], [0, 0, "00001000"], [0, 0, "9000"], [0, 0, "00000003"],
				[0, 0, "0055"], [0, 0, good.repeat(3)], [0, 0, "junk"], [0, 0, "000"], [0, 0, {}],
				[NAN, 0, good], [0, 0, NAN], [0, 0], [0, 2, good], [1, 0, good], [0, -1, good]]:
			if commands.execute(HOST, &"patch_suit", args) == "" or farm.farm_to_dict() != before:
				return "Host accepted or wrote on %s." % [args]
		for distance: float in [P.REACH + 0.01, NAN]:
			pose[0] = P.AT.x + distance
			if farm.patch_suit(0, 0, good) == "":
				return "Too far."
		pose[0] = P.AT.x
		farm.player_places[HOST][1] = 1
		if farm.patch_suit(0, 0, good) == "":
			return "Sewing in a cave."
		farm.player_places[HOST] = [Shuttle.BELT, 0]
		return "" if farm.patch_suit(0, 0, good) != "" and farm.suit_rows.is_empty() else "Wrong place.")


func test_only_two_paid_and_no_more_than_two_forage_stones() -> String:
	return _at_rail(func(farm: State, commands: Node, pose: Array) -> String:
		pose[0] += P.REACH
		for slot: int in 2:
			var problem: String = commands.execute(HOST, &"patch_suit", [0, slot, P.panel(750, 0, slot).solution])
			if problem != "":
				return problem
		var before := farm.farm_to_dict()
		if farm.patch_suit(0, 0, P.panel(750, 0, 0).solution) != P.ALREADY or farm.farm_to_dict() != before:
			return "Third suit paid."
		if farm.suits_mended != 2 or farm.suit_rows[HOST].neat != 2 or farm.skill_xp("suit_ops", HOST) != 2 * Forage.KINDS.stone.xp:
			return "Wrong pay."
		var line: String = Notebook._suits(farm, HOST)[0].text
		return "" if line == "2 neat, 2 of 12 tags" else line)


func test_receipts_save_through_backwards_days() -> String:
	return _at_rail(func(farm: State, _commands: Node, _pose: Array) -> String:
		var old: Dictionary = farm.farm_to_dict()
		old.erase("suit_rows")
		old.erase("suits_mended")
		for d: int in [0, 4, 7, 2, 1, 35, 8]:
			GameClock.elapsed_days = d
			if farm.patch_suit(d, 0, P.panel(750, d, 0).solution) != "":
				return "Could not sew day %d." % d
			var book: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			var error: String = farm.farm_dict_problem(book)
			if error != "":
				return error
		GameClock.elapsed_days = 7
		if farm.patch_suit(7, 0, P.panel(750, 7, 0).solution) == "":
			return "Rewinding paid twice."
		var book: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		if farm.farm_from_dict(book) != "" or farm.suits_mended != 7:
			return "Reload lost a suit."
		for bad: Variant in [NAN, "1", false, -1, P.LIMIT + 1, [], {}, null]:
			for key: String in ["day", "count", "neat", "paid"]:
				var broken := book.duplicate(true)
				broken.suit_rows[HOST][key] = bad
				if farm.farm_dict_problem(broken) == "":
					return "Bad " + key
			var broken := book.duplicate(true)
			broken.suits_mended = bad
			if farm.farm_dict_problem(broken) == "":
				return "Bad total."
		return "" if farm.farm_from_dict(old) == "" and farm.suits_mended == 0 and farm.suit_rows.is_empty() else "Old book.")
