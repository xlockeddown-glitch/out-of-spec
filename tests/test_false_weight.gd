extends RefCounted

const W = preload("res://scripts/systems/false_weight.gd")
const Belt = preload("res://tests/test_belt_calibration.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const SOLVE: StringName = &"solve_false_weight"

func test_plans_truth_marks_and_grades() -> String:
	for kind: int in 2:
		for secret: int in range(-9 + kind, 1 + 8 * kind):
			if secret == 0:
				continue
			var plan: String = W.plan(secret, kind)
			var game := W.new(kind, secret)
			if not game.proves(absi(secret), plan) or game.grade() != "neat":
				return "Plan failed for %d in set %d" % [secret, kind]
			for extra: int in 4:
				var padded: String = plan.left(3).repeat(2 + kind + extra - plan.length()/3) + plan
				game = W.new(kind, secret)
				if not game.proves(absi(secret), padded) or game.grade() != ["neat", "sound", "sound", "found"][extra]:
					return "Grade edge %d" % extra
			game = W.new(kind, secret)
			var live: Array[int] = game.possible.duplicate()
			for index: int in range(1, 9 - kind):
				var left: int = 1 << (index-1)
				var right: int = left * 2
				var real: int = _difference(secret, index)
				if W.tip(secret, left, right) != real or not game.weigh(left, right):
					return "Bad tip"
				for candidate: int in live.duplicate():
					if _difference(candidate, index) != real:
						live.erase(candidate)
				for i: int in game.marks.size():
					if game.marks[i] != int(-i-1 in live) + 2 * int(i+1 in live):
						return "Bad mark at %d after %d" % [i, index]
			game = W.new(kind, secret)
			for i: int in 200:
				game.weigh(1, 2)
			if not game.proves(absi(secret), plan) or not W.new(kind, secret).proves(absi(secret), game.proof) or game.grade() != "found":
				return "Wasted weighings blocked a finish."
	return ""

func _difference(secret: int, index: int) -> int:
	var masses: Array[int] = [10,10,10,10,10,10,10,10,10]
	masses[absi(secret)-1] += signi(secret)
	return masses[index-1] - masses[index]

func test_day_and_twelve_lines() -> String:
	for kind: int in 2:
		for day: int in 40:
			if W.answer(23, day, kind) == W.answer(23, day+1, kind):
				return "Same set tomorrow."
	var seen: Array[String] = []
	for i: int in 12:
		var line: String = W.story(23, i)
		if line in seen or line.length() > 90 or line != W.story(23, i+12):
			return line
		seen.append(line)
	return ""

func _args(farm: Node, kind: int = 0) -> Array:
	var day: int = GameClock.get_day_index()
	var answer: int = W.answer(farm.world_seed, day, kind)
	return [day, kind, absi(answer), W.plan(answer, kind)]

func _at(farm: Node, distance: float) -> void:
	var at: Vector3 = W.TABLE + Vector3.RIGHT * distance
	farm.walkers_node.on_moon[HOST] = {"moon": Shuttle.BELT, "pose": [at.x,at.y,at.z,0.0,0.0]}

func _run(check: Callable) -> String:
	var fixture := Belt.new()
	return fixture._with_farm(func(farm: Node, commands: Node) -> String:
		fixture._arrive(farm, HOST)
		farm.walkers_node = CoopWalkers.get_script().new()
		_at(farm, W.REACH - 0.01)
		var result: Variant = check.call(farm, commands)
		farm.walkers_node.free()
		return result if result is String else "Test stopped.")

func test_host_proves_named_weight() -> String:
	return _run(func(farm: Node, commands: Node) -> String:
		var args: Array = _args(farm)
		var before: Dictionary = farm.farm_to_dict()
		var wrong: Array = args.duplicate()
		wrong[2] = args[2] % 9 + 1
		for bad: Array in [wrong, [7,0,args[2],args[3].left(3)], [7,2,1,""], [7,0,NAN,""], [7,0,1,{}], [], [6,0,args[2],args[3]]]:
			if commands.execute(HOST, SOLVE, bad) == "" or farm.farm_to_dict() != before:
				return "Accepted %s" % [bad]
		for text: String in [W.encode(0,0),W.encode(1,1),W.encode(1,6),"!#?","a",W.encode(1,2).repeat(19)]:
			if commands.execute(HOST, SOLVE, [7,0,args[2],text + args[3]]) == "" or farm.farm_to_dict() != before:
				return "Bad pans passed."
		_at(farm, W.REACH + 0.01)
		if commands.execute(HOST, SOLVE, args) == "" or farm.farm_to_dict() != before:
			return "Too far."
		return "")

func test_two_sets_per_day() -> String:
	return _run(func(farm: Node, commands: Node) -> String:
		for kind: int in 2:
			if commands.execute(HOST, SOLVE, _args(farm, kind)) != "":
				return "Could not solve set %d" % kind
		var paid: Dictionary = farm.farm_to_dict()
		var xp: int = farm.skill_xp("metrology_theory", HOST)
		if xp != 6 or xp > Forage.KINDS.pebble.xp or farm.false_weights.total != 2:
			return "A day should pay one striped pebble."
		if commands.execute(HOST, SOLVE, _args(farm)) != W.SAVED or paid != farm.farm_to_dict():
			return "Third set paid or lost its receipt."
		GameClock.elapsed_days -= 1
		if commands.execute(HOST, SOLVE, _args(farm)) == "" or not W.valid(farm.false_weights):
			return "Rewind reopened a day."
		GameClock.elapsed_days += 2
		return commands.execute(HOST, SOLVE, _args(farm)))

func test_save_keeps_shared_count() -> String:
	return _run(func(farm: Node, commands: Node) -> String:
		if commands.execute(HOST, SOLVE, _args(farm)) != "":
			return "No solve."
		var saved: Dictionary = farm.farm_to_dict()
		if not saved.has("false_weights") or saved.false_weights.get("total") != 1:
			return "Missing shared count."
		var issue: String = farm.farm_dict_problem(saved)
		if issue != "":
			return issue
		farm.false_weights = {}
		farm.put_farm(saved)
		if farm.false_weights != saved.false_weights:
			return "Lost a solve."
		var player: String = "player_2"
		farm.guest_ids["guest"] = player
		farm.false_weights = W.record(farm.false_weights, player, 0, 1, "sound")
		farm._forget_a_guest([HOST] as Array[String])
		if farm.false_weights.total != 2 or farm.false_weights.rows.has(player) or not W.valid(farm.false_weights):
			return "Forgetting a guest changed the stand."
		saved.erase("false_weights")
		farm.put_farm(saved)
		if not farm.false_weights.is_empty():
			return "Old save inherited progress."
		for bad: Variant in [0, null, NAN, "a", [], {"total": 1}, {"total": 1000000001, "rows": {}}, {"total": 1, "rows": {HOST: false}}]:
			saved.false_weights = bad
			if farm.farm_dict_problem(saved) == "":
				return "Bad save passed."
		return "")
