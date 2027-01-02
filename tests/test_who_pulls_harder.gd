extends RefCounted
## "Who Pulls Harder" (slice 1264): the tug-of-war rope with three scales in it, by every way through, and the
## game on the rope afterwards.

const Q := preload("res://scripts/quest/rope_scale_quest.gd")
const Section := preload("res://scripts/ui/rope_section.gd")
const Kit := preload("res://tests/field_day_kit.gd")
const Offers := Kit.Offers
const ID := Q.ID
var net := preload("res://tests/test_burrow_coop.gd").new()
var kit := Kit.new()


func test_the_gate() -> String:
	return Kit.gate(Offers._before_blanket, Offers._before_tug, ID)


func test_the_numbers() -> String:
	var t := Q.tune()
	# Counted up here, one more on each side at a time, until it tears.
	var fits := 0
	while (fits + 1) * t.each_n < t.tears_n:
		fits += 1
	if fits != 3 or Q.fits_each() != fits or Q.team_n(fits) != 750 or fits + 1 != Q.MOST:
		return "Three on each side is the most: %s, %s" % [fits, Q.fits_each()]
	# The ring's old rule added both sides up. That has to give one on each side, as Dov says.
	if 2 * t.each_n >= t.tears_n or 4 * t.each_n < t.tears_n:
		return "Dov's line about the old rule is wrong."
	if t.pull_n + t.green_half > Section.TOP_N or t.pull_n - t.green_half <= 0:
		return "The green has to fit on the bar."
	return ""


func _offer(farm: Node, who: String) -> void:
	Offers._before_tug(farm)
	farm.side_quests()
	Kit.at_camp(farm, who, "dov")


func _to(farm: Node, who: String, stage: String) -> bool:
	_offer(farm, who)
	var acts: Dictionary = {"asked": Q.HELD, "guess": Q.SAME, "post": Q.HELD_POST, "teams": Q.TEAM - 3}
	var ok: bool = farm.side_step(ID, "talk").ok
	while ok and farm.side_state[ID].stage != stage:
		ok = farm.side_answer(ID, acts[farm.side_state[ID].stage]).ok
	return ok


func test_every_ending() -> String:
	for pick: String in Q.PICKS:
		var why := Kit.solo(func(farm: Node, who: String) -> String:
			var before := [farm.credits, farm.lab_xp, farm.quest_point_total(who)]
			var time := GameClock.elapsed_days
			if not _to(farm, who, "told") or farm.side_choose(ID, "hat").ok:
				return "Could not get to the choice."
			var reply: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.stage != "chosen" or row.pick != pick or reply.line != Q.line("end_" + pick) or Q.card_of(farm, row).lines[0] != reply.line:
				return "Lost the choice " + pick
			if before != [farm.credits, farm.lab_xp - 80, farm.quest_point_total(who) - 1] or not QuestEngine.is_done(farm, ID) or GameClock.elapsed_days != time:
				return "Check the time and pay for " + pick
			return Kit.refused(farm, ID, ["bell", "mitten", "pompom", Q.HELD, Q.SAME, Q.TEAM - 3]))
		if why != "":
			return why
	return ""


func test_every_miss_and_every_late_press() -> String:
	return Kit.solo(func(farm: Node, who: String) -> String:
		if not _to(farm, who, "guess"):
			return "No first pull."
		var why := Kit.refused(farm, ID, [Q.HELD, Q.HELD_POST, Q.TEAM - 1, 0.0, 400.0, "bell"])
		why += Kit.miss(farm, Q, Q.BOTH, Q.line("wrong_both")) + Kit.miss(farm, Q, Q.NOTHING, Q.line("wrong_nothing"))
		if why != "" or Q.card_of(farm, farm.side_state[ID]).choices.keys() != [Q.SAME] or not farm.side_answer(ID, Q.SAME).ok:
			return why if why != "" else "The right reading must stay."
		why = Kit.refused(farm, ID, [Q.SAME, Q.BOTH, Q.HELD, Q.TEAM - 3])
		if why != "" or not farm.side_answer(ID, Q.HELD_POST).ok:
			return why
		# One or two on each side is safe and free, but it isn't the most.
		var time := GameClock.elapsed_days
		for each: int in [1, 2, 1]:
			var reply: Dictionary = farm.side_answer(ID, Q.TEAM - each)
			if not reply.ok or farm.side_state[ID].stage != "teams" or GameClock.elapsed_days != time or not reply.line.contains(SP811.integer(each * 250)):
				return "%d on each side: %s" % [each, reply]
		why = Kit.miss(farm, Q, Q.TEAM - 4, Q.line("torn", {"force": SP811.integer(1000), "tears": SP811.integer(900)}))
		if why != "":
			return why
		if not farm.side_answer(ID, Q.TEAM - 2).ok or Q.card_of(farm, farm.side_state[ID]).choices.has(Q.TEAM - 4):
			return "A torn ribbon isn't tried twice."
		why = Kit.refused(farm, ID, [Q.TEAM, Q.TEAM - 5, Q.TEAM - 1.5, Q.HELD_POST])
		if why != "" or not farm.side_answer(ID, Q.TEAM - 3).ok or farm.side_state[ID].stage != "told":
			return why if why != "" else "Three on each side is right."
		return Kit.refused(farm, ID, [Q.TEAM - 3, Q.TEAM - 4, Q.result(50)]))


func test_the_game_of_the_day() -> String:
	return Kit.solo(func(farm: Node, who: String) -> String:
		if not _to(farm, who, "told") or not farm.side_choose(ID, "bell").ok:
			return "No rope."
		var seen: Dictionary = {}
		for day: int in 8:
			var theirs: int = Q.theirs(farm)
			seen[theirs] = true
			if theirs < 60 or theirs > 140 or not Q.card_of(farm, farm.side_state[ID]).lines[-1].contains(Q.seconds(theirs)):
				return "Nobody says what to beat: %s" % theirs
			var xp: int = farm.lab_xp
			# A tie is no win.
			for time: int in [30, theirs]:
				if not farm.side_answer(ID, Q.result(time)).ok or farm.lab_xp != xp or Q.best_of(farm.side_state[ID], -1) != time:
					return "%d is not enough on day %d." % [time, day]
			var why := Kit.refused(farm, ID, [Q.result(theirs), Q.result(30), Q.result(1000), Q.result(20) - 0.5])
			if why != "" or farm.side_answer(ID, Q.result(30)).line != Q.line("shorter", {"time": "3.0", "best": Q.seconds(theirs)}):
				return why if why != "" else "A shorter time needs to be read out."
			if not farm.side_answer(ID, Q.result(theirs + 1)).ok or farm.lab_xp != xp + 10 or not farm.side_answer(ID, Q.result(theirs + 9)).ok or farm.lab_xp != xp + 10:
				return "A win pays once a day."
			if Q.card_of(farm, farm.side_state[ID]).lines[-1] != Q.line("won", {"best": Q.seconds(theirs + 9)}):
				return "Nobody says that it was won."
			GameClock.elapsed_days += 1.0
			if Q.best_of(farm.side_state[ID], -1) != -1:
				return "Yesterday's best counts today."
		return "" if seen.size() > 3 else "It's the same game every day.")


## Somebody who reacts a fifth of a second late can still win on any day, and nobody wins by only holding on.
func test_the_game_can_be_won_and_lost() -> String:
	return Kit.solo(func(farm: Node, _who: String) -> String:
		for day: int in 40:
			var times: Array[float] = []
			for late: int in [10, 9999]:
				var pull := 0.0
				var steady := 0.0
				var out := 0.0
				var ran := false
				var holds: Array[bool] = []
				while steady < 60.0 and out < Section.SLACK_S:
					holds.append(pull < Q.green_at(farm, steady))
					var hold: bool = holds[maxi(0, holds.size() - late)] if late < 100 else true
					pull = clampf(pull + (Section.GROWS if hold else -Section.DROPS) * 0.02, 0, Section.TOP_N)
					if absf(pull - Q.green_at(farm, steady)) <= Q.half_at(steady):
						ran = true
						out = 0.0
						steady += 0.02
					elif ran:
						out += 0.02
				times.append(steady)
			if times[0] * 10.0 <= Q.theirs(farm):
				return "Day %d: a good player got %.1f s and needed %s." % [day, times[0], Q.seconds(Q.theirs(farm))]
			if times[1] * 10.0 >= Q.tune().rope_least:
				return "Day %d: just holding the key is enough, %.1f s." % [day, times[1]]
			GameClock.elapsed_days += 1.0
		return "")


func test_the_latest_wrong_answer_is_explained() -> String:
	return Kit.solo(func(farm: Node, who: String) -> String:
		for answers: Array in [[Q.BOTH, Q.NOTHING], [Q.NOTHING, Q.BOTH]]:
			farm.side_state[ID] = SideCase.EMPTY.duplicate()
			if not _to(farm, who, "guess"):
				return "No question."
			for answer: float in answers:
				var why := Kit.miss(farm, Q, answer, Q.line("wrong_both" if answer == Q.BOTH else "wrong_nothing"))
				if why != "":
					return why
		return "")


## Somebody who lets go just before midnight, and the farm hears about it just after.
func test_last_nights_pull_does_not_count_today() -> String:
	return Kit.solo(func(farm: Node, who: String) -> String:
		if not _to(farm, who, "told") or not farm.side_choose(ID, "bell").ok:
			return "No rope."
		for days: int in [1, 2, 40]:
			var late: float = Q.result(Q.theirs(farm) + 60)
			GameClock.elapsed_days += days
			var xp: int = farm.lab_xp
			var why := Kit.refused(farm, ID, [late])
			if why != "" or farm.lab_xp != xp or farm.side_answer(ID, late).line != Q.line("yesterday"):
				return "A pull from %d days ago counts. %s" % [days, why]
		return "" if farm.side_answer(ID, Q.result(50)).ok else "Today's own pull has to count.")


func test_saved_in_the_middle_and_an_old_book() -> String:
	return Kit.solo(func(farm: Node, who: String) -> String:
		if not _to(farm, who, "guess") or farm.side_answer(ID, Q.BOTH).ok:
			return "No first pull."
		var why := Kit.again(farm, who, ID)
		if why != "" or farm.side_answer(ID, Q.BOTH).line != Q.line("wrong_both") or not farm.side_answer(ID, Q.SAME).ok \
				or not farm.side_answer(ID, Q.HELD_POST).ok or not farm.side_answer(ID, Q.TEAM - 2).ok:
			return "Could not go on after loading. " + why
		why = Kit.again(farm, who, ID)
		if why != "" or not farm.side_answer(ID, Q.TEAM - 3).ok or not farm.side_choose(ID, "pompom").ok or not farm.side_answer(ID, Q.result(70)).ok:
			return "Could not finish after loading. " + why
		why = Kit.again(farm, who, ID)
		if why != "" or Q.best_of(farm.side_state[ID], -1) != 70:
			return "Lost today's best. " + why
		return Kit.old_book(farm, ID))


func test_a_guest_beside_dov_only() -> String:
	return Kit.guest_plays(net, Q, Offers._before_tug, [[&"side_step", "talk", "asked"], [&"side_answer", Q.HELD, "guess"],
		[&"side_answer", Q.SAME, "post"], [&"side_answer", Q.HELD_POST, "teams"], [&"side_answer", Q.TEAM - 2, "teams"],
		[&"side_answer", Q.TEAM - 3, "told"], [&"side_choose", "mitten", "chosen"], [&"side_answer", Q.result.bind(55), "chosen"]])


func _ready_for_it() -> void:
	Kit.ready(Offers._before_tug, ID)


func test_the_way_in() -> String:
	return await Kit.Ground.new()._on_the_farm(func(world: RefCounted, farm: Node) -> String: return await kit.way_in(world, farm, Q), _ready_for_it)


func test_the_rope_stands_clear() -> String:
	return await Kit.Ground.new()._on_the_farm(_rope, _ready_for_it)


func _rope(_world: RefCounted, farm: Node) -> String:
	var camp: GroundfallCamp = farm._groundfall_camp
	var rope := camp.find_child("FieldDayLawn", true, false).get_node("Rope") as Node3D
	if rope.visible:
		return "The rope is there before the quest."
	for choice: String in [VoteCase.STAY, VoteCase.DOWN]:
		GameState.groundfall_state.vote.choice = choice
		camp.refresh()
		for pick: String in ["", "bell", "mitten", "pompom"]:
			GameState.side_state[ID].merge({"stage": "chosen" if pick else "asked", "pick": pick}, true)
			GameState.side_changed.emit()
			var label := camp.find_child("FieldDayLawn", true, false)._rope_rule as Label3D
			if not rope.is_visible_in_tree() or rope.get_node("Middle").visible != (pick != "") or label.text != (Q.line("sign_rule", {"n": "3"}) if pick else ""):
				return "The wrong rope for '%s'." % pick
			var why := Kit.clear_of(rope)
			if why != "":
				return why
	return ""


func test_the_page_fits() -> String:
	return await Kit.Ground.new()._on_the_farm(_fits, _ready_for_it)


static func samples() -> Array:
	var today: int = FieldDay.today() * FieldDay.BASE
	return [["", 0, 0, ""], ["asked", 0, 0, ""], ["guess", 0, 0, ""], ["guess", 0, 1, ""], ["guess", 0, 2, ""], ["guess", 0, 3, ""],
		["post", 0, 0, ""], ["teams", 0, 0, ""], ["teams", 1, 0, ""], ["teams", 2, 4, ""], ["teams", 4, 4, ""], ["told", 0, 0, ""],
		["chosen", 0, 0, "bell"], ["chosen", 0, 0, "mitten"], ["chosen", 0, 0, "pompom"], ["chosen", today + 45, 0, "bell"], ["chosen", today + 888, 0, "bell"]]


func _fits(world: RefCounted, farm: Node) -> String:
	return await kit.all_fit(world, farm, Q, Section, samples(), ["guess", "teams"])


func test_it_plays_by_hand() -> String:
	return await Kit.Ground.new()._on_the_farm(_plays, _ready_for_it)


## Keeps the needle in the green with one key, as a player does, for `time` seconds.
func _pull(how: String, time: float) -> void:
	var drawing := kit.section()
	drawing.set_process(false)
	kit.page._hold_until = 0
	var key := kit.find(Q.line("pull"))
	var down := false
	for i: int in int(time / Kit.STEP):
		var want: bool = drawing.pull < drawing.green() and not drawing._sent
		if want != down:
			down = want
			kit.push(key, down, how)
			if drawing._holding != down:
				return
		drawing._process(Kit.STEP)
	if down:
		kit.push(key, false, how)
	await kit.frames(4)


func _plays(world: RefCounted, farm: Node) -> String:
	await world._stand(GroundfallCamp.stand_at("dov"))
	var fresh: Dictionary = GameState.quest_state[ID].duplicate(true)
	for run: Array in [["mouse", 0], ["keys", 0], ["pad", 1], ["touch", 1]]:
		var how: String = run[0]
		GameState.quest_state[ID] = fresh.duplicate(true)
		GameState.side_state[ID] = SideCase.EMPTY.duplicate()
		await kit.open(world, farm, Q, Kit.SIZES[run[1]])
		var why: String = await kit.press(Q.line("start"), how)
		# A short pull is not enough, and it isn't lost either.
		await _pull(how, 2.0)
		if why != "" or GameState.side_state[ID].stage != "asked" or kit.section().steady <= 0.3:
			return "%s, a short pull: %s %s" % [how, why, GameState.side_state[ID]]
		# The farm turns the finished pull down. Pulling again has to work.
		Kit.away(true)
		await _pull(how, 3.0)
		Kit.away(false)
		if GameState.side_state[ID].stage != "asked" or kit.section()._sent:
			return how + ": the rope waits for an answer that never comes."
		await _pull(how, 5.0)
		if GameState.side_state[ID].stage != "guess":
			return "%s: pulling did nothing, %s s" % [how, kit.section().steady]
		why = await kit.press(Q.line("same", {"n": "200"}), how)
		await _pull(how, 5.0)
		if why != "" or GameState.side_state[ID].stage != "teams":
			return "%s: the post, %s %s" % [how, why, GameState.side_state[ID]]
		for caption: String in [Q.line("team", {"n": "2"}), Q.line("team", {"n": "3"}), Q.line("mitten")]:
			why += await kit.press(caption, how)
		if why != "" or GameState.side_state[ID].stage != "chosen":
			return "%s: the teams, %s %s" % [how, why, GameState.side_state[ID]]
		await _pull(how, 16.0)
		await kit.run(1.0)
		var best: int = Q.best_of(GameState.side_state[ID], -1)
		if best <= Q.theirs(GameState):
			await kit.run(4.0)
			best = Q.best_of(GameState.side_state[ID], -1)
		if best < 60:
			return "%s: the game of the day gave %s." % [how, best]
		kit.page.free()
	return ""
