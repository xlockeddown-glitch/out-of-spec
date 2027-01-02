extends RefCounted

const Q := preload("res://scripts/quest/lift_crack_quest.gd")
const Bench := preload("res://tests/test_bait_siphon_quest.gd")
var net := Bench.Net.new()

func test_only_one_mark_meets_and_the_crack_returns() -> String:
	var d := Q.tune()
	for reading: int in [d.first_tenths, d.warm_tenths, d.cool_tenths]:
		var matches: Array[int] = []
		for mark: int in 10:
			var pair := Q.marks(reading, mark)
			if is_equal_approx(pair.x, pair.y):
				matches.append(mark)
		if matches != [reading % 10]:
			return "The vernier does not have exactly one aligned tick."
	if [Q.mm(d.first_tenths), Q.mm(d.warm_tenths), Q.mm(d.cool_tenths)] != ["4.3", "4.5", "4.3"]:
		return "The readings no longer show a return to the first width."
	return "" if Q.daily_reading(1) != Q.daily_reading(2) else "The daily gauge stayed on the same reading."

func test_a_guest_reads_it_on_two_days_and_explains_it() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Bench.offer(farm, MineDepth.ZONE, 17)
		var who: String = net._id(guest)
		Bench.arrive(farm, who, MineDepth.ZONE, Q.ID)
		var xp: int = farm.lab_xp
		var credits: int = farm.credits
		for task: String in ["talk", "play"]:
			var reply: Variant = net._ask(guest, Bench.STEP, [Q.ID, task])
			if not reply is Dictionary or not reply.ok:
				return "Ravi did not slide the scale."
		var wrong: Variant = net._ask(guest, Bench.ANSWER, [Q.ID, float(Q.RECORD)])
		if not wrong is Dictionary or wrong.ok or wrong.line != Q.line("wrong_tick"):
			return "Ravi accepted a misaligned tick."
		for n: int in 3:
			var move: Variant = net._ask(guest, Bench.ANSWER, [Q.ID, float(Q.MOVE)])
			if not move is Dictionary or not move.ok or farm.side_state[Q.ID].value != n + 1:
				return "The index did not move."
		var first: Variant = net._ask(guest, Bench.ANSWER, [Q.ID, float(Q.RECORD + 3)])
		if not first is Dictionary or not first.ok or not Bench.reloaded(farm, Q.ID):
			return "The aligned tick was refused or did not round-trip."
		var early: Variant = net._ask(guest, Bench.STEP, [Q.ID, "play"])
		if not early is Dictionary or early.ok or SideCase.stage_of(farm, Q.ID) != "morning":
			return "The second reading was accepted on the first day."
		GameClock.skip_to_next_morning()
		Bench.arrive(farm, who, MineDepth.ZONE, Q.ID)
		var morning: Variant = net._ask(guest, Bench.STEP, [Q.ID, "play"])
		var twice: Variant = net._ask(guest, Bench.STEP, [Q.ID, "play"])
		if not morning is Dictionary or not morning.ok or not twice is Dictionary or twice.ok:
			return "The two readings were possible before evening."
		GameClock.advance(GameClock.elapsed_at_hour(GameClock.get_day_index(), 18.25) - GameClock.elapsed_days)
		var evening: Variant = net._ask(guest, Bench.STEP, [Q.ID, "play"])
		if not evening is Dictionary or not evening.ok:
			return "The evening reading was refused."
		var before := GameClock.elapsed_days
		for answer: int in [Q.EXPLAIN + 1, Q.EXPLAIN + 2]:
			var got: Variant = net._ask(guest, Bench.ANSWER, [Q.ID, float(answer)])
			if not got is Dictionary or got.ok or got.line != Q.line("wrong_trend"):
				return "Ravi accepted the wrong trend."
		var done: Variant = net._ask(guest, Bench.ANSWER, [Q.ID, float(Q.EXPLAIN)])
		return "" if (done is Dictionary and done.ok and Bench.paid(farm, Q.ID, xp + 70, credits, who)
			and is_equal_approx(GameClock.elapsed_days - before, 2.0 * SideCase.WRONG_DAYS)) else "The trend or reward was wrong.")
