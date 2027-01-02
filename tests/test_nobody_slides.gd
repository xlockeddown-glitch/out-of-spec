extends RefCounted
## "Nobody Slides" (slice 1264): the board that is tilted until things let go, the seats, the stone that is a
## snail, and the slide that stays.

const Q := preload("res://scripts/quest/slide_quest.gd")
const Section := preload("res://scripts/ui/slide_section.gd")
const Kit := preload("res://tests/field_day_kit.gd")
const Offers := Kit.Offers
const ID := Q.ID
var net := preload("res://tests/test_burrow_coop.gd").new()
var kit := Kit.new()


func test_the_gate() -> String:
	return Kit.gate(Offers._before_tug, Offers._before_slide, ID)


func test_the_numbers() -> String:
	var t := Q.tune()
	if t.lets_go.empty != t.lets_go.full:
		return "The full crate has to slide at the same angle as the empty one."
	# Newton by newton: does the pull down the slope beat what the seat can hold, at the angle of the slide?
	var goes: Array[String] = []
	for seat: String in Q.SEATS:
		var down: float = 30.0 * t.gravity * sin(deg_to_rad(t.slope))
		var holds: float = 30.0 * t.gravity * cos(deg_to_rad(t.slope)) * tan(deg_to_rad(float(t.lets_go[seat])))
		if down > holds:
			goes.append(seat)
			# Counted in small steps, and it has to agree with the time on the page.
			var speed := 0.0
			var far := 0.0
			var time := 0.0
			while far < t.slide_m:
				speed += (down - holds) / 30.0 * 0.001
				far += speed * 0.001
				time += 0.001
			if absf(time - Q.ride_s(t.slope, seat)) > 0.02:
				return "The ride takes %.2f s, and the page says %.2f s." % [time, Q.ride_s(t.slope, seat)]
		elif Q.ride_s(t.slope, seat) != 0.0:
			return "%s can't move at all." % seat
	if goes != ["tray"]:
		return "Only the tray may slide at first: %s" % [goes]
	# Every seat works on a steep enough slide, and none is so quick that it can't be seen.
	for seat: String in Q.SEATS:
		if Q.ride_s(t.steepest, seat) < 0.8 or Q.ride_s(t.steepest, seat) > 9.0:
			return "%s takes %.1f s at the steepest." % [seat, Q.ride_s(t.steepest, seat)]
	return "" if t.lets_go.stone > 90 and fmod(t.steepest - t.slope, t.slope_step) == 0 else "The stone may never slide."


func _offer(farm: Node, who: String) -> void:
	Offers._before_slide(farm)
	farm.side_quests()
	Kit.at_camp(farm, who, "tamsin")


func _next(farm: Node) -> float:
	var row: Dictionary = farm.side_state[ID]
	match row.stage:
		"asked": return Q.FULL if row.found else Q.EMPTY
		"seats": return Q.SLID - row.found
		"ride": return Q.SIT
	return Q.STONE


func _to(farm: Node, who: String, stage: String) -> bool:
	_offer(farm, who)
	var ok: bool = farm.side_step(ID, "talk").ok
	while ok and farm.side_state[ID].stage != stage:
		ok = farm.side_answer(ID, _next(farm)).ok
	return ok


func test_every_ending() -> String:
	for pick: String in Q.PICKS:
		var why := Kit.solo(func(farm: Node, who: String) -> String:
			var before := [farm.credits, farm.lab_xp, farm.quest_point_total(who)]
			var time := GameClock.elapsed_days
			if not _to(farm, who, "told") or farm.side_choose(ID, "mud").ok:
				return "Could not get to the choice."
			var reply: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.stage != "chosen" or row.pick != pick or reply.line != Q.line("end_" + pick) or Q.card_of(farm, row).lines[0] != reply.line:
				return "Lost the choice " + pick
			if before != [farm.credits, farm.lab_xp - 80, farm.quest_point_total(who) - 1] or not QuestEngine.is_done(farm, ID) or GameClock.elapsed_days != time:
				return "Check the time and pay for " + pick
			return Kit.refused(farm, ID, ["cushions", "straw", Q.EMPTY, Q.SLID, Q.SIT, Q.STONE]))
		if why != "":
			return why
	return ""


func test_every_miss_and_every_late_press() -> String:
	return Kit.solo(func(farm: Node, who: String) -> String:
		_offer(farm, who)
		if not farm.side_step(ID, "talk").ok:
			return "Could not start."
		var gone: Array = [Q.FULL]
		while farm.side_state[ID].stage != "ride":
			var why := Kit.refused(farm, ID, gone + [Q.STONE, Q.SIT, 0.0, 24.0, "straw"])
			var act := _next(farm)
			if why != "" or not farm.side_answer(ID, act).ok:
				return why if why != "" else "%s was refused." % act
			gone.erase(Q.FULL)
			gone.append(act)
		var why := Kit.refused(farm, ID, gone + [Q.SIT - 3, Q.SIT + 1, Q.SIT - 0.5, Q.STONE, Q.RIDE])
		why += Kit.miss(farm, Q, Q.SIT - 1, Q.line("wrong_blanket")) + Kit.miss(farm, Q, Q.SIT - 2, Q.line("wrong_mat"))
		if why != "" or Q.card_of(farm, farm.side_state[ID]).choices.keys() != [Q.SIT]:
			return why if why != "" else "Only the tray is left."
		if not farm.side_answer(ID, Q.SIT).ok:
			return "The tray works."
		why = Kit.refused(farm, ID, gone + [Q.SIT, Q.SIT - 1, Q.RIDE])
		if why != "" or not farm.side_answer(ID, Q.STONE).ok:
			return why
		return Kit.refused(farm, ID, gone + [Q.STONE, Q.RIDE, Q.STEEPER]))


func test_the_slide_afterwards() -> String:
	return Kit.solo(func(farm: Node, who: String) -> String:
		if not _to(farm, who, "told") or not farm.side_choose(ID, "straw").ok:
			return "No slide."
		var xp: int = farm.lab_xp
		var time := GameClock.elapsed_days
		if farm.side_answer(ID, Q.LOWER).line != Q.line("lowest"):
			return "It can't get lower than it was."
		for deg: int in [20, 25, 30, 35, 40]:
			for seat: int in Q.SEATS.size():
				var before: Dictionary = farm.side_state[ID].duplicate()
				for again: int in 2:
					before = farm.side_state[ID].duplicate()
					var reply: Dictionary = farm.side_answer(ID, Q.RIDE - seat)
					var goes: bool = deg > Q.tune().lets_go[Q.SEATS[seat]]
					if not reply.ok or farm.side_state[ID] == before or reply.line.contains("{") or reply.line.contains(SP811.number(Q.ride_s(deg, Q.SEATS[seat]), 1)) != goes or Q.seat_of(farm.side_state[ID]) != Q.SEATS[seat]:
						return "%s at %d: %s" % [Q.SEATS[seat], deg, reply]
			if deg < 40 and (not farm.side_answer(ID, Q.STEEPER).ok or Q.slope(farm.side_state[ID]) != deg + 5):
				return "Could not make it steeper than %d." % deg
		if farm.side_answer(ID, Q.STEEPER).line != Q.line("steepest") or not farm.side_answer(ID, Q.LOWER).ok or Q.slope(farm.side_state[ID]) != 35:
			return "It goes up to 40 and down again."
		return "" if farm.lab_xp == xp and GameClock.elapsed_days == time else "The slide is only for fun.")


func test_saved_in_the_middle_and_an_old_book() -> String:
	return Kit.solo(func(farm: Node, who: String) -> String:
		if not _to(farm, who, "ride") or farm.side_answer(ID, Q.SIT - 2).ok:
			return "No seats."
		var why := Kit.again(farm, who, ID)
		if why != "" or farm.side_answer(ID, Q.SIT - 2).line != Q.line("wrong_mat") or not farm.side_answer(ID, Q.SIT).ok or not farm.side_answer(ID, Q.STONE).ok \
				or not farm.side_choose(ID, "sheets").ok or not farm.side_answer(ID, Q.STEEPER).ok or not farm.side_answer(ID, Q.RIDE - 1).ok:
			return "Could not go on after loading. " + why
		why = Kit.again(farm, who, ID)
		return why if why != "" or Q.slope(farm.side_state[ID]) != 25 else Kit.old_book(farm, ID))


func test_a_damaged_save_can_go_on() -> String:
	return Kit.solo(func(farm: Node, who: String) -> String:
		_offer(farm, who)
		for found: int in [3, 7, 1023]:
			var why := Kit.damaged(farm, who, ID, {"stage": "seats", "found": found})
			if why != "" or not farm.side_answer(ID, _next(farm)).ok or farm.side_state[ID].stage != "ride":
				return "Stuck at the board with %d. %s" % [found, why]
			why = Kit.damaged(farm, who, ID, {"stage": "ride", "found": found})
			if why != "" or not Q.card_of(farm, farm.side_state[ID]).choices.has(Q.SIT) or not farm.side_answer(ID, Q.SIT).ok:
				return "Nothing to sit on with %d. %s" % [found, why]
		for quest: String in FieldDay.GIVERS:
			var why := Kit.damaged(farm, who, quest, {"stage": "chosen"})
			if why != "" or farm.side_state[quest].pick != SideCase.rules(quest).picks("chosen")[0]:
				return "%s has no choice. %s" % [quest, why]
		# What is in order stays as it is.
		for row: Dictionary in [{"stage": "seats", "found": 2}, {"stage": "ride", "found": 6}, {"stage": "chosen", "pick": "sheets", "value": 25.0, "found": 6}]:
			var why := Kit.damaged(farm, who, ID, row)
			if why != "" or farm.side_state[ID] != SideCase.EMPTY.merged(row, true):
				return "Changed a good row: %s %s" % [farm.side_state[ID], why]
		return "")


func test_a_guest_beside_tamsin_only() -> String:
	return Kit.guest_plays(net, Q, Offers._before_slide, [[&"side_step", "talk", "asked"], [&"side_answer", Q.EMPTY, "asked"],
		[&"side_answer", Q.FULL, "seats"], [&"side_answer", Q.SLID, "seats"], [&"side_answer", Q.SLID - 1, "seats"], [&"side_answer", Q.SLID - 2, "ride"],
		[&"side_answer", Q.SIT, "snail"], [&"side_answer", Q.STONE, "told"], [&"side_choose", "cushions", "chosen"],
		[&"side_answer", Q.STEEPER, "chosen"], [&"side_answer", Q.RIDE, "chosen"], [&"side_answer", Q.RIDE, "chosen"]])


func _ready_for_it() -> void:
	Kit.ready(Offers._before_slide, ID)


func test_the_way_in() -> String:
	return await Kit.Ground.new()._on_the_farm(func(world: RefCounted, farm: Node) -> String: return await kit.way_in(world, farm, Q), _ready_for_it)


func test_the_slide_stands_clear() -> String:
	return await Kit.Ground.new()._on_the_farm(_slide, _ready_for_it)


func _slide(_world: RefCounted, farm: Node) -> String:
	var camp: GroundfallCamp = farm._groundfall_camp
	var slide := camp.find_child("FieldDayLawn", true, false).get_node("Slide") as Node3D
	if slide.visible:
		return "The slide is there before the quest."
	for choice: String in [VoteCase.STAY, VoteCase.DOWN]:
		GameState.groundfall_state.vote.choice = choice
		camp.refresh()
		for sample: Array in [["ride", "", 0], ["chosen", "cushions", 20], ["chosen", "sheets", 30], ["chosen", "straw", 40]]:
			GameState.side_state[ID].merge({"stage": sample[0], "pick": sample[1], "value": float(sample[2])}, true)
			GameState.side_changed.emit()
			var why := Kit.clear_of(slide)
			if not slide.is_visible_in_tree() or slide.get_node("Landing").visible != (sample[1] != "") or why != "":
				return "%s %s" % [sample, why]
	return ""


func test_the_page_fits() -> String:
	return await Kit.Ground.new()._on_the_farm(_fits, _ready_for_it)


static func samples() -> Array:
	return [["", 0, 0, ""], ["asked", 0, 0, ""], ["asked", 0, 1, ""], ["seats", 0, 0, ""], ["seats", 0, 1, ""], ["seats", 0, 2, ""],
		["ride", 0, 0, ""], ["ride", 0, 2, ""], ["ride", 0, 4, ""], ["ride", 0, 6, ""], ["snail", 0, 0, ""], ["told", 0, 0, ""],
		["chosen", 20, 0, "cushions"], ["chosen", 20, 0, "sheets"], ["chosen", 20, 0, "straw"], ["chosen", 20, 1, "straw"],
		["chosen", 20, 2, "sheets"], ["chosen", 40, 3, "cushions"], ["chosen", 40, 0, "cushions"]]


func _fits(world: RefCounted, farm: Node) -> String:
	return await kit.all_fit(world, farm, Q, Section, samples(), ["ride"])


func test_it_plays_by_hand() -> String:
	return await Kit.Ground.new()._on_the_farm(_plays, _ready_for_it)


func _plays(world: RefCounted, farm: Node) -> String:
	await world._stand(GroundfallCamp.stand_at("tamsin"))
	var fresh: Dictionary = GameState.quest_state[ID].duplicate(true)
	for run: Array in [["mouse", 0], ["keys", 0], ["pad", 1], ["touch", 1]]:
		var how: String = run[0]
		GameState.quest_state[ID] = fresh.duplicate(true)
		GameState.side_state[ID] = SideCase.EMPTY.duplicate()
		await kit.open(world, farm, Q, Kit.SIZES[run[1]])
		var why: String = await kit.press(Q.line("start"), how)
		for thing: String in ["empty", "full", "tray", "blanket", "mat"]:
			var before: Dictionary = GameState.side_state[ID].duplicate()
			# It lies still one press before, goes on the next, and the page counts only what has really slid.
			var presses: int = ceili(Q.lets_go(thing) / Section.TILT)
			for i: int in presses:
				await kit.run(1.0)
				if GameState.side_state[ID] != before:
					return "%s: the %s slid after %d of %d presses." % [how, thing, i, presses]
				why += await kit.press(Q.line("more"), how)
			if thing == "full":
				# The farm turns this one down. The board has to be flat again and work once more.
				Kit.away(true)
				await kit.run(2.5)
				Kit.away(false)
				if GameState.side_state[ID] != before or kit.section().angle != 0.0:
					return how + ": the board waits for an answer that never comes."
				for i: int in presses:
					why += await kit.press(Q.line("more"), how)
			await kit.run(2.5)
			if why != "" or GameState.side_state[ID] == before:
				return "%s: the %s never slid. %s" % [how, thing, why]
		why += await kit.press(Q.line("sit_tray"), how)
		await kit.run(6.0)
		for i: int in 6:
			why += await kit.press(Q.line("more"), how)
		await kit.run(4.0)
		if why != "" or GameState.side_state[ID].stage != "told":
			return "%s: the stone. %s %s" % [how, why, GameState.side_state[ID]]
		why += await kit.press(Q.line("straw"), how)
		why += await kit.press(Q.line("more"), how)
		await kit.run(0.5)
		why += await kit.press(Q.line("sit_blanket"), how)
		await kit.run(0.5)
		if why != "" or Q.slope(GameState.side_state[ID]) != 25 or Q.seat_of(GameState.side_state[ID]) != "blanket":
			return "%s: the slide. %s %s" % [how, why, GameState.side_state[ID]]
		kit.page.free()
	return ""
