extends RefCounted

const Q := preload("res://scripts/quest/ice_tape_trial_quest.gd")
const Bench := preload("res://tests/test_bait_siphon_quest.gd")
var net := Bench.Net.new()

func test_guessing_and_the_boot_control() -> String:
	var farm := preload("res://scripts/autoload/GameState.gd").new()
	var d := Q.tune()
	var issue := ""
	if not is_equal_approx(d.rounds * (1.0 / Q.TAPE_COUNT), 3.0):
		issue = "Guessing does not average three out of nine."
	for day: int in range(1, 6):
		for round_index: int in d.rounds:
			var blind := Q.tapes(farm, day, round_index, false)
			var control := Q.tapes(farm, day, round_index, true)
			if blind.clips.count(blind.clips[0]) != Q.TAPE_COUNT or control.clips.count(d.sources.size()) != 1 \
					or control.clips[control.odd] != d.sources.size():
				issue = "The blind and control decks disagree with their sounds."
	if Q.tapes(farm, 1, 0, true).clips == Q.tapes(farm, 2, 0, true).clips:
		issue = "The tapes did not change on the new day."
	farm.free()
	return issue

func test_host_and_guest_answer_apart_then_compare() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Bench.offer(farm, IceDepth.ZONE, 19)
		var who: String = net._id(guest)
		Bench.arrive(farm, Bench.HOST, IceDepth.ZONE, Q.ID)
		Bench.arrive(farm, who, IceDepth.ZONE, Q.ID)
		var xp: int = farm.lab_xp
		var credits: int = farm.credits
		var start: Variant = net._ask(guest, Bench.STEP, [Q.ID, "talk"])
		if not start is Dictionary or not start.ok:
			return "Delphine did not start the guest's tape."
		var before := GameClock.elapsed_days
		var day := GameClock.get_day_index()
		for i: int in int(Q.tune().rounds):
			var tape := Q.tapes(farm, day, i, false)
			var host_pick := Q.answer_for(1, i, posmod(int(tape.odd) + 1, Q.TAPE_COUNT), false)
			if not farm.side_answer(Q.ID, float(host_pick)).ok:
				return "The host's sheet was refused."
			var argument := float(Q.answer_for(0, i, tape.odd, false))
			var got: Variant = net._ask(guest, Bench.ANSWER, [Q.ID, argument])
			if not got is Dictionary or not got.ok or farm.side_answer(Q.ID, argument, who).ok:
				return "A tape pick was refused or counted twice."
		var row: Dictionary = farm.side_state[Q.ID]
		if Q.sheet(row, 0) != 99 or Q.sheet(row, 1) != 90 or not Bench.reloaded(farm, Q.ID):
			return "The scores mixed or did not round-trip."
		var read: Variant = net._ask(guest, Bench.STEP, [Q.ID, "open"])
		if not read is Dictionary or not read.ok or GameClock.elapsed_days != before:
			return "The blind trials cost time or did not open the comparison."
		for answer: int in [Q.CONCLUSION + 1, Q.CONCLUSION + 2]:
			var wrong: Variant = net._ask(guest, Bench.ANSWER, [Q.ID, float(answer)])
			if not wrong is Dictionary or wrong.ok or wrong.line != Q.line("wrong"):
				return "The scores cannot tell which microphone sounds better."
		var right: Variant = net._ask(guest, Bench.ANSWER, [Q.ID, float(Q.CONCLUSION)])
		if not right is Dictionary or not right.ok:
			return "The blind trial did not open the boot trial."
		for retry: bool in [true, false]:
			for i: int in int(Q.tune().boot_rounds):
				var tape := Q.tapes(farm, day, i, true)
				var choice := posmod(int(tape.odd) + int(retry), Q.TAPE_COUNT)
				var got: Variant = net._ask(guest, Bench.ANSWER, [Q.ID, float(Q.answer_for(0, i, choice, true))])
				if not got is Dictionary or not got.ok:
					return "The boot trial stopped."
			if retry and (SideCase.stage_of(farm, Q.ID) != "boots" or Q.attempts(farm.side_state[Q.ID], 0) != 0):
				return "A failed control should offer a fresh try."
		net._host_sync.send_farm()
		return "" if (Bench.paid(farm, Q.ID, xp + 80, credits, who)
			and is_equal_approx(GameClock.elapsed_days - before, 2.0 * SideCase.WRONG_DAYS)
			and net._both(func() -> bool: return guest.commands.state.side_state[Q.ID] == farm.side_state[Q.ID])) else "The tape scores or reward were lost.")
