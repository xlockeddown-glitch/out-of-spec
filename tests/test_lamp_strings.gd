extends RefCounted

const L := preload("res://scripts/world/lamp_strings.gd")
const Town := preload("res://tests/test_hullabaloo_town.gd")
const Trip := preload("res://tests/test_twelve_hundred_tall.gd")
const View := preload("res://tests/test_goat_boards.gd")
const Net := preload("res://tests/test_burrow_coop.gd")
const ME := Town.ME
const ACTION := &"mend_lamps"

func test_daily_box() -> String:
	for seed_value: int in [0, -1234, 745]:
		for day: int in 50:
			var pairs := 0
			for i: int in 3:
				var bad := L.draw(seed_value, day, i)
				if bad != L.draw(seed_value, day, i) or bad[0] < 0 or bad.back() > 15:
					return "Inconsistent draw."
				if bad.size() == 2:
					if i == 0 or bad[0] >= bad[1]:
						return "Bad pair."
					pairs += 1
			if pairs != 1 or L.draw(seed_value, day, 0) == L.draw(seed_value, day + 1, 0):
				return "Missing double or stale box."
	return ""

func test_every_gap_and_halving() -> String:
	for first: int in 16:
		for second: int in range(first, 16):
			var bad: Array[int] = [first]
			if first != second:
				bad.append(second)
			var job := L.new(bad)
			for fault: int in bad:
				for gap: int in range(1, 16):
					var probe := L.new(job.dead)
					probe.touch(gap)
					if probe.message != ("Power reaches here" if gap <= fault else "No power here"):
						return "Bad reading at %d on %s." % [gap, job.dead]
				while job.low + 1 < job.high:
					job.touch((job.low + job.high) / 2)
				if job.low != fault:
					return "Marks missed %s." % bad
				job.swap(job.low)
			if job.grade() != "neat" or not job.dead.is_empty() or not L.new(bad).replay(job.history):
				return "Halving lost neat for %s." % bad
	return ""

func test_wrong_swap_and_long_job() -> String:
	var job := L.new([4])
	job.touch(4)
	job.swap(1)
	if job.touches != 2 or job.dead != [4] or job.low != 4 or not job.message.contains("5"):
		return "A miss costs one touch and keeps the marks."
	for i: int in 150:
		job.touch(3)
		if i == 2 and job.grade() != "tidy" or i == 4 and job.grade() != "done":
			return "Wrong grade."
	job.swap(4)
	return "" if L.new([4]).replay(job.history) else "A patient player could not finish."

func _args(farm: Node, slot: int) -> Array:
	var day := GameClock.get_day_index()
	var actions := ""
	for fault: int in L.draw(farm.world_seed, day, slot):
		actions += L.SWAPS[fault]
	return [day, slot, actions, "neat"]

func _alone(body: Callable) -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(func(farm: Node, _finds: Array) -> String:
		var commands: Node = FarmCommands.get_script().new()
		commands.state = farm
		commands.walkers = farm.walkers_node
		Trip.stand(farm, ME, L.AT + Vector2.RIGHT * 1.99)
		var issue: String = body.call(farm, commands)
		commands.free()
		return issue)

func _free_refusal(cmd: Node, args: Array) -> bool:
	var before: Dictionary = cmd.state.farm_to_dict()
	var result: Dictionary = cmd.execute(ME, ACTION, args)
	return not result.ok and before == cmd.state.farm_to_dict()

func test_host_replays_every_touch() -> String:
	return _alone(func(farm: Node, cmd: Node) -> String:
		var answer: String = _args(farm, 0)[2]
		var good := "A" if answer != "0" else "a"
		for bad: Array in [[3,0,("a" if good == "A" else "A") + answer,"neat"], [3,0,good.repeat(5) + answer,"neat"],
				[3,0,"?","neat"], [3,0,answer + good,"neat"], [3,0,"","neat"], [3,0,good.repeat(60) + answer,"done"],
				[3,0,NAN,"neat"], [3,0,{},"neat"], [3,0], [3,-1,answer,"neat"], [3,999,answer,"neat"]]:
			if not _free_refusal(cmd, bad):
				return "Accepted or changed the farm for %s." % [bad]
		return "" if cmd.execute(ME, ACTION, [3,0,good + answer,"neat"]).ok else "Valid reading refused.")

func test_location_riding_and_morning() -> String:
	return _alone(func(farm: Node, cmd: Node) -> String:
		var args := _args(farm, 0)
		for problem: String in ["far", "place", "rider", "missing", "nan", "yesterday"]:
			Trip.stand(farm, ME, L.AT)
			cmd.walkers.riding.clear()
			match problem:
				"far": Trip.stand(farm, ME, L.AT + Vector2.RIGHT * 2.01)
				"place": farm.player_places.erase(ME)
				"rider": cmd.walkers.riding[ME] = GameState.ROVER
				"missing": cmd.walkers.on_moon.erase(ME)
				"nan": cmd.walkers.on_moon[ME].pose[0] = NAN
				"yesterday": GameClock.elapsed_days = 3.0
			if not _free_refusal(cmd, args):
				return "Paid despite " + problem
		return "" if cmd.execute(ME, ACTION, _args(farm, 0)).ok else "No new box at 06:00.")

func test_three_only_and_forage_budget() -> String:
	return _alone(func(farm: Node, cmd: Node) -> String:
		var credits: int = farm.credits
		for i: int in 3:
			var args := _args(farm, i)
			if not cmd.execute(ME, ACTION, args).ok or not _free_refusal(cmd, args):
				return "Did not pay exactly once for string %d." % i
		if not _free_refusal(cmd, _args(farm, 3)):
			return "Paid a fourth string."
		var xp: int = farm.skill_xp("electrics", ME)
		# Three of the four common stones. Even three diagonals fit ten minutes at walking speed.
		if 3 * Vector2(156, 156).length() / Walker.SPEED_MPS > 600 or xp > 3 * Forage.KINDS.stone.xp or xp >= farm.WALK_XP_BREAKER:
			return "Over the forage or breaker budget."
		return "" if xp == 9 and credits == farm.credits and farm.lamp_strings.players[ME].neat == 3 else "Wrong pay.")

func test_saved_shared_total() -> String:
	return _alone(func(farm: Node, cmd: Node) -> String:
		if not cmd.execute(ME, ACTION, _args(farm, 0)).ok:
			return "No string."
		var saved: Dictionary = farm.farm_to_dict()
		var expected: Dictionary = farm.lamp_strings.duplicate(true)
		farm.lamp_strings = {}
		if farm.farm_from_dict(saved) != "" or farm.lamp_strings != expected or farm.lamp_strings.total != 1:
			return "Lost the town total."
		saved.erase("lamp_strings")
		GameClock.elapsed_days = 0.0
		if farm.farm_from_dict(saved) != "" or not farm.lamp_strings.is_empty():
			return "Old book did not start empty."
		saved.lamp_strings = expected
		saved.lamp_strings.players[ME].day = 0
		if farm.farm_from_dict(saved) != "":
			return "Day zero failed."
		for key: String in ["neat", "count", "day", "mask", "extra"]:
			for value: Variant in [-1, NAN, "1", [], 1000000001]:
				var broken := saved.duplicate(true)
				broken.lamp_strings.players[ME][key] = value
				if farm.farm_from_dict(broken) == "" or farm.lamp_strings != expected:
					return "Loaded bad " + key
		for total: Variant in [2, -1, 9999999999, {}]:
			saved.lamp_strings.total = total
			if farm.farm_from_dict(saved) == "":
				return "Loaded bad total."
		return "")

func test_guest_race_late_join_and_drop() -> String:
	var net := Net.new()
	return net._play(func(farm: Node, guest: Node) -> String:
		var who: String = net._id(guest)
		var args := _args(farm, 0)
		for id: String in [ME, who]:
			Trip.stand(farm, id, L.AT + Vector2.RIGHT)
		var before: Dictionary = farm.farm_to_dict()
		if net._ask(guest, ACTION, [args[0], 0, "aA" + args[2], "neat"]).ok or before != farm.farm_to_dict():
			return "Accepted a guest's impossible pair of readings."
		FarmCommands.guest = true
		var pending: Array = net._send(guest, ACTION, args)
		FarmCommands.guest = false
		var local: Dictionary = net._host_end.commands.execute(ME, ACTION, args)
		if not net._both(func() -> bool: return not pending.is_empty()) or not local.ok or not pending[0].ok:
			return "Simultaneous repairs failed."
		net._host_sync.tick(1000000)
		if not net._both(func() -> bool: return guest.commands.state.lamp_strings == farm.lamp_strings):
			return "Missed the update."
		if farm.lamp_strings.total != 2 or farm.skill_xp("electrics", who) != 3 or farm.skill_xp("electrics", ME) != 3:
			return "Wrong mender."
		var late: Node = net._join()
		if late == null or late.commands.state.lamp_strings != farm.lamp_strings:
			return "Late join missed the lights."
		guest.leave()
		if not net._both(func() -> bool: return who not in net._host_end.players) or farm.lamp_strings.total != 2:
			return "Leaving took down the lights."
		return "")
