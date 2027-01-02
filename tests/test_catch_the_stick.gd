extends RefCounted
## "Catch the Stick" (slice 1264): catching it, the last mark, and two players with one stick.

const Q := preload("res://scripts/quest/catch_stick_quest.gd")
const Section := preload("res://scripts/ui/stick_section.gd")
const Kit := preload("res://tests/field_day_kit.gd")
const Offers := Kit.Offers
const ID := Q.ID
var net := preload("res://tests/test_burrow_coop.gd").new()
var kit := Kit.new()


func test_the_gate() -> String:
	return Kit.gate(Offers._before_snail, Offers._before_stick, ID)


func test_the_numbers() -> String:
	# Dropped in small steps, with the pull of Mars.
	var t := Q.tune()
	var speed := 0.0
	var far := 0.0
	for i: int in 4000:
		speed += t.gravity * 0.0001
		far += speed * 0.0001
		if i + 1 in [1000, 2000, 3000, 4000] and absf(far * 100.0 - Q.fallen((i + 1) * 0.0001)) > 0.1:
			return "%.2f cm after %.1f s, and the page says %.2f." % [far * 100.0, (i + 1) * 0.0001, Q.fallen((i + 1) * 0.0001)]
	# Somebody who carries on with equal steps, or with the last step again, must be wrong.
	for guess: float in [Q.fallen(0.3) + 5.6, Q.fallen(0.3) + Q.fallen(0.3) - Q.fallen(0.2)]:
		if absf(roundf(guess) - Q.fallen(t.last_mark_s)) <= t.mark_near:
			return "%.1f cm would do as well." % guess
	# A quick hand takes a fifth of a second, and that has to be enough on every day.
	return "" if Q.fallen(0.22) < t.catch_least and Q.fallen(0.34) > t.catch_most and absf(Q.time_for(Q.fallen(0.37)) - 0.37) < 0.001 else "The camp is too quick or too slow."


func _offer(farm: Node, who: String) -> void:
	Offers._before_stick(farm)
	farm.side_quests()
	Kit.at_camp(farm, who, "tamsin")


func _to(farm: Node, who: String, stage: String) -> bool:
	_offer(farm, who)
	var acts: Dictionary = {"asked": Q.CATCH - 15, "marks": Q.MARK - 30}
	var ok: bool = farm.side_step(ID, "talk").ok
	while ok and farm.side_state[ID].stage != stage:
		ok = farm.side_answer(ID, acts[farm.side_state[ID].stage]).ok
	return ok


func test_every_ending() -> String:
	for pick: String in Q.PICKS:
		for choice: String in [VoteCase.STAY, VoteCase.DOWN]:
			var why := Kit.solo(func(farm: Node, who: String) -> String:
				var before := [farm.credits, farm.lab_xp, farm.quest_point_total(who)]
				var time := GameClock.elapsed_days
				if not _to(farm, who, "told") or farm.side_choose(ID, "foot").ok:
					return "Could not get to the choice."
				farm.groundfall_state.vote.choice = choice
				var here := "_down" if choice == VoteCase.DOWN else "_stay"
				if Q.line("mine" + here) not in Q.card_of(farm, farm.side_state[ID]).lines:
					return "Nobody hears whose snail it was."
				var reply: Dictionary = farm.side_choose(ID, pick)
				var row: Dictionary = farm.side_state[ID]
				if not reply.ok or row.stage != "chosen" or row.pick != pick or reply.line != Q.line("end_" + pick + here) or Q.card_of(farm, row).lines[0] != reply.line:
					return "Lost the choice %s: %s" % [pick, reply]
				if before != [farm.credits, farm.lab_xp - 90, farm.quest_point_total(who) - 1] or not QuestEngine.is_done(farm, ID) or GameClock.elapsed_days != time:
					return "Check the time and pay for " + pick
				return Kit.refused(farm, ID, ["snail", "hands", Q.MARK - 30]))
			if why != "":
				return "%s, %s: %s" % [pick, choice, why]
	return ""


func test_every_miss_and_every_late_press() -> String:
	return Kit.solo(func(farm: Node, who: String) -> String:
		_offer(farm, who)
		if not farm.side_step(ID, "talk").ok:
			return "Could not start."
		# The whole stick is a miss, and a miss is never written down here.
		var why := Kit.refused(farm, ID, [Q.CATCH, Q.CATCH - 1, Q.CATCH - 2, Q.CATCH - 60, Q.CATCH - 12.5, Q.MARK - 30, Q.HOLD, 30.0, "snail"])
		if why != "" or not farm.side_answer(ID, Q.CATCH - 41).ok or farm.side_state[ID].stage != "marks":
			return why if why != "" else "Any catch will do."
		why = Kit.refused(farm, ID, [Q.CATCH - 41, Q.MARK, Q.MARK - 60, Q.MARK - 29.5, 30.0, Q.HOLD])
		for cm: int in [22, 24, 28]:
			var time := GameClock.elapsed_days
			if why != "" or farm.side_answer(ID, Q.MARK - cm).ok or farm.side_state[ID].stage != "marks" or not is_equal_approx(GameClock.elapsed_days - time, SideCase.WRONG_DAYS) or Q.line("wrong_past") not in Q.card_of(farm, farm.side_state[ID]).lines:
				return why if why != "" else "%d cm is too low." % cm
			why = Kit.refused(farm, ID, [Q.MARK - cm])
		for cm: int in [31, 45]:
			if why != "" or farm.side_answer(ID, Q.MARK - cm).ok or farm.side_state[ID].stage != "marks" or Q.line("wrong_before") not in Q.card_of(farm, farm.side_state[ID]).lines:
				return why if why != "" else "%d cm is too high." % cm
			why = Kit.refused(farm, ID, [Q.MARK - cm])
		if why != "" or not farm.side_answer(ID, Q.MARK - 29).ok or farm.side_state[ID].stage != "told":
			return why if why != "" else "29 cm is right."
		return Kit.refused(farm, ID, [Q.MARK - 29, Q.MARK - 24, Q.CATCH - 10]))


func test_the_catch_of_the_day() -> String:
	return Kit.solo(func(farm: Node, who: String) -> String:
		if not _to(farm, who, "told") or not farm.side_choose(ID, "steward").ok:
			return "No board."
		var seen: Dictionary = {}
		for day: int in 6:
			var theirs: int = Q.theirs(farm)
			seen[theirs] = true
			var xp: int = farm.lab_xp
			if theirs < 13 or theirs > 20 or not farm.side_answer(ID, Q.CATCH - theirs).ok or farm.lab_xp != xp:
				return "A tie is no win: %d" % theirs
			if farm.side_answer(ID, Q.CATCH - 30).line != Q.line("slower", {"cm": "30", "best": str(theirs)}) or farm.side_answer(ID, Q.CATCH - 60).line != Q.line("missed"):
				return "A slower catch needs to be read out."
			if not farm.side_answer(ID, Q.CATCH - theirs + 1).ok or farm.lab_xp != xp + 10 or not farm.side_answer(ID, Q.CATCH - theirs + 3).ok or farm.lab_xp != xp + 10:
				return "A win pays once a day."
			GameClock.elapsed_days += 1.0
		return "" if seen.size() > 2 else "The same number every day.")


func test_saved_in_the_middle_and_an_old_book() -> String:
	return Kit.solo(func(farm: Node, who: String) -> String:
		if not _to(farm, who, "marks") or farm.side_answer(ID, Q.MARK - 24).ok:
			return "No marks."
		var why := Kit.again(farm, who, ID)
		if why != "" or farm.side_answer(ID, Q.MARK - 24).line != Q.line("wrong_past") or not farm.side_answer(ID, Q.MARK - 30).ok or not farm.side_choose(ID, "hands").ok \
				or not farm.side_answer(ID, Q.CATCH - 12).ok or not farm.side_answer(ID, Q.HOLD).ok:
			return "Could not go on after loading. " + why
		# Somebody who saves with the stick in hand still has it, and can put it down.
		why = Kit.again(farm, who, ID)
		if why != "" or Q.phase(farm.side_state[ID]) != Q.HELD or Q.best_of(farm.side_state[ID], 0) != 12 or not farm.side_answer(ID, Q.PUT_DOWN).ok or Q.phase(farm.side_state[ID]) != Q.FREE:
			return "Lost the stick. " + why
		return Kit.old_book(farm, ID))


func test_a_guest_beside_tamsin_only() -> String:
	return Kit.guest_plays(net, Q, Offers._before_stick, [[&"side_step", "talk", "asked"], [&"side_answer", Q.CATCH - 18, "marks"],
		[&"side_answer", Q.MARK - 30, "told"], [&"side_choose", "snail", "chosen"], [&"side_answer", Q.CATCH - 25, "chosen"],
		[&"side_answer", Q.HOLD, "chosen"], [&"side_answer", Q.LET_GO, "chosen"], [&"side_answer", Q.PUT_DOWN, "chosen"]])


## One holds and lets go, the other catches, and then they change places.
func test_two_players_with_one_stick() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_stick(farm)
		farm.side_quests()
		var two: String = net._id(guest)
		var one: String = farm.local_player_id
		for who: String in [one, two]:
			net._walk(who, GroundfallCamp.stand_at("tamsin"))
		farm.side_state[ID].merge({"stage": "chosen", "pick": "snail", "value": 0.0, "found": 0}, true)
		GameState.side_changed.emit()
		var host := func(value: float) -> bool: return farm.side_answer(ID, value).ok
		var friend := func(value: float) -> bool:
			var reply: Variant = net._ask(guest, &"side_answer", [ID, value])
			return reply is Dictionary and reply.ok
		for pair: Array in [[host, friend, one, 21], [friend, host, two, 17]]:
			var holds: Callable = pair[0]
			var catches: Callable = pair[1]
			if catches.call(Q.LET_GO) or not holds.call(Q.HOLD) or holds.call(Q.HOLD) or catches.call(Q.LET_GO) or catches.call(Q.CATCH - 10):
				return "Only the one who holds it can let go, and nobody catches it before that."
			if not net._both(func() -> bool: return Q.phase(guest.commands.state.side_state[ID]) == Q.HELD and guest.commands.state.side_state[ID].by == pair[2]):
				return "The other one can't see who holds the stick."
			if not holds.call(Q.LET_GO) or holds.call(Q.CATCH - 10) or holds.call(Q.LET_GO) or catches.call(Q.CATCH - 1) or catches.call(Q.CATCH - 2) or not catches.call(Q.CATCH - pair[3]):
				return "The other one catches it, and not the one who let go."
			var row: Dictionary = farm.side_state[ID]
			if Q.phase(row) != Q.FREE or Q.last_cm(row) != pair[3] or Q.best_of(row, 0) != pair[3]:
				return "Lost the catch: %s" % row
			net._now += 1000000
			net._host_sync.tick(net._now)
			if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == row):
				return "The guest sees another number: %s and %s" % [row, guest.commands.state.side_state[ID]]
		# A miss counts as one, and a slower catch is shown to both without taking the best away.
		for cm: int in [60, 33]:
			if not host.call(Q.HOLD) or not host.call(Q.LET_GO) or not friend.call(Q.CATCH - cm) or Q.last_cm(farm.side_state[ID]) != cm or Q.best_of(farm.side_state[ID], 0) != 17:
				return "%d cm: %s" % [cm, farm.side_state[ID]]
		# The one who waits can take the stick over when the other one has left.
		return "" if host.call(Q.HOLD) and friend.call(Q.HOLD) and farm.side_state[ID].by == two and host.call(Q.PUT_DOWN) else "The stick is stuck.")


## Somebody walks off or leaves the game with the stick, before and after letting go.
func test_a_holder_who_is_gone_holds_nothing() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_stick(farm)
		farm.side_quests()
		var two: String = net._id(guest)
		var one: String = farm.local_player_id
		net._walk(one, GroundfallCamp.stand_at("tamsin"))
		for found: int in [Q.HELD, Q.DROPPED]:
			for gone: String in ["away", "left"]:
				net._walk(two, GroundfallCamp.stand_at("tamsin"))
				farm.side_state[ID].merge({"stage": "chosen", "pick": "snail", "value": 0.0, "found": found, "by": two}, true)
				GameState.side_changed.emit()
				if Q.phase_now(farm, farm.side_state[ID]) != found or (found == Q.HELD and farm.side_answer(ID, Q.CATCH - 15).ok):
					return "The stick is not in the friend's hand."
				if gone == "away":
					net._walk(two, Vector2.ZERO)
				else:
					farm.side_state[ID].by = "someone who left"
				var page := Q.card_of(farm, farm.side_state[ID], one)
				if Q.phase_now(farm, farm.side_state[ID]) != Q.FREE or page.choices.has(Q.PUT_DOWN) or not page.choices.has(Q.HOLD) or not farm.side_answer(ID, Q.CATCH - 15).ok:
					return "Nobody can play after the friend has gone (%s, %d)." % [gone, found]
		return "")


func _ready_for_it() -> void:
	Kit.ready(Offers._before_stick, ID)


func test_the_way_in() -> String:
	return await Kit.Ground.new()._on_the_farm(func(world: RefCounted, farm: Node) -> String: return await kit.way_in(world, farm, Q), _ready_for_it)


func test_the_board_and_the_flags_stand_clear() -> String:
	return await Kit.Ground.new()._on_the_farm(_board, _ready_for_it)


func _board(_world: RefCounted, farm: Node) -> String:
	var camp: GroundfallCamp = farm._groundfall_camp
	var lawn := camp.find_child("FieldDayLawn", true, false)
	var board := lawn.get_node("StickBoard") as Node3D
	var flags := lawn.get_node("Flags") as Node3D
	if board.visible or flags.visible:
		return "They are there before the quest."
	for choice: String in [VoteCase.STAY, VoteCase.DOWN]:
		GameState.groundfall_state.vote.choice = choice
		camp.refresh()
		for pick: String in Q.PICKS:
			GameState.side_state[ID].merge({"stage": "chosen", "pick": pick}, true)
			GameState.side_changed.emit()
			var why := Kit.clear_of(board) + Kit.clear_of(flags, false)
			if not board.is_visible_in_tree() or not flags.is_visible_in_tree() or lawn._stick_words.text == "" or why != "":
				return "%s: %s" % [pick, why]
	return ""


func test_the_page_fits() -> String:
	return await Kit.Ground.new()._on_the_farm(_fits, _ready_for_it)


static func samples() -> Array:
	var today: int = FieldDay.today() * FieldDay.BASE
	var me: String = GameState.local_player_id
	return [["", 0, 0, ""], ["asked", 0, 0, ""], ["marks", 0, 0, ""], ["marks", 24, 1, ""], ["marks", 45, 2, ""], ["told", 0, 0, ""],
		["chosen", 0, 0, "snail"], ["chosen", 0, 0, "steward"], ["chosen", 0, 0, "hands"], ["chosen", today + 19, 76, "snail"], ["chosen", today + 11, 240, "snail"],
		["chosen", today + 11, 77, "snail", me], ["chosen", today + 11, 77, "snail", "someone"], ["chosen", today + 11, 78, "snail", me], ["chosen", today + 11, 78, "snail", "someone"]]


func _fits(world: RefCounted, farm: Node) -> String:
	Kit.friend("tamsin")
	for choice: String in [VoteCase.STAY, VoteCase.DOWN]:
		GameState.groundfall_state.vote.choice = choice
		var why: String = await kit.all_fit(world, farm, Q, Section, samples(), ["marks"])
		if why != "":
			return choice + ": " + why
	Kit.friend("")
	return ""


func test_it_plays_by_hand() -> String:
	return await Kit.Ground.new()._on_the_farm(_plays, _ready_for_it)


## Waits for the stick and catches it `late` seconds after it is let go.
func _catch(how: String, late: float) -> String:
	var drawing := kit.section()
	drawing.set_process(false)
	kit.page._hold_until = 0
	kit.push(drawing._big, true, how)
	kit.push(drawing._big, false, how)
	if drawing.state != Section.WAITING:
		return "%s did not start it." % how
	for i: int in 500:
		if drawing.state == Section.FALLING:
			break
		drawing._process(0.01)
	while drawing.time < late - 0.001 and drawing.state == Section.FALLING:
		drawing._process(0.01)
	# The press itself counts, and not letting go of the key.
	kit.push(drawing._big, true, how)
	var caught: bool = drawing.state == Section.CAUGHT
	kit.push(drawing._big, false, how)
	for i: int in 60:
		drawing._process(0.02)
	await kit.frames(4)
	return "" if caught else "%s: no catch." % how


func _plays(world: RefCounted, farm: Node) -> String:
	await world._stand(GroundfallCamp.stand_at("tamsin"))
	var fresh: Dictionary = GameState.quest_state[ID].duplicate(true)
	for run: Array in [["mouse", 0], ["keys", 0], ["pad", 1], ["touch", 1]]:
		var how: String = run[0]
		GameState.quest_state[ID] = fresh.duplicate(true)
		GameState.side_state[ID] = SideCase.EMPTY.duplicate()
		await kit.open(world, farm, Q, Kit.SIZES[run[1]])
		var why: String = await kit.press(Q.line("start"), how)
		var drawing := kit.section()
		drawing.set_process(false)
		# Too early, and then not at all: both can be tried again.
		for late: bool in [false, true]:
			await kit.press(Q.line("drop"), how)
			if late:
				await kit.run(6.0)
			elif drawing.state == Section.WAITING:
				await kit.press(Q.line("wait"), how)
			if drawing.state != (Section.MISSED if late else Section.EARLY) or GameState.side_state[ID].stage != "asked":
				return "%s: %s ended as %d." % [how, "missing it" if late else "an early press", drawing.state]
		why += await _catch(how, 0.25)
		if why != "" or GameState.side_state[ID].stage != "marks":
			return "%s: the catch. %s %s" % [how, why, GameState.side_state[ID]]
		# The mark goes up with its key, and is tested.
		drawing = kit.section()
		drawing.set_process(false)
		kit.page._hold_until = 0
		kit.push(kit.find(Q.line("up")), true, how)
		for i: int in 400:
			if drawing.mark >= 30:
				break
			drawing._process(0.02)
		kit.push(kit.find(Q.line("up")), false, how)
		if drawing.mark != 30:
			return "%s: the mark is at %d." % [how, drawing.mark]
		why += await kit.press(Q.line("test"), how)
		await kit.run(3.0)
		why += await kit.press(Q.line("steward"), how)
		if why != "" or GameState.side_state[ID].stage != "chosen":
			return "%s: the mark. %s %s" % [how, why, GameState.side_state[ID]]
		why += await _catch(how, 0.2)
		if why != "" or Q.best_of(GameState.side_state[ID], 0) not in [7, 8]:
			return "%s: the board. %s %s" % [how, why, GameState.side_state[ID]]
		# A friend lets go, and this player catches it.
		Kit.friend("tamsin")
		GameState.side_state[ID].merge({"found": 32 + Q.HELD, "by": "someone"}, true)
		GameState.side_changed.emit()
		await kit.frames(3)
		if kit.section().state != Section.IDLE:
			return how + ": it fell out of the friend's hand."
		GameState.side_state[ID].found = 32 + Q.DROPPED
		GameState.side_changed.emit()
		await kit.frames(3)
		drawing = kit.section()
		if drawing.state != Section.FALLING:
			return how + ": the friend let go and nothing fell."
		while drawing.time < 0.3:
			drawing._process(0.01)
		kit.page._hold_until = 0
		kit.push(drawing._big, true, how)
		kit.push(drawing._big, false, how)
		await kit.run(1.2)
		if Q.phase(GameState.side_state[ID]) != Q.FREE or Q.last_cm(GameState.side_state[ID]) not in [17, 18]:
			return "%s: the friend's stick. %s" % [how, GameState.side_state[ID]]
		why = await _mash(how)
		if why == "":
			why = await _gone(world, farm, run[1])
		Kit.friend("")
		if why != "":
			return "%s: %s" % [how, why]
		kit.page.free()
	return ""


func _friend_has(found: int) -> void:
	GameState.side_state[ID].merge({"found": found, "by": "someone"}, true)
	GameState.side_changed.emit()
	await kit.frames(3)


## Pressing all the time while the friend still holds the stick, and right after the drop: neither catches it.
func _mash(how: String) -> String:
	for before_it: bool in [true, false]:
		await _friend_has(Q.HELD)
		var drawing := kit.section()
		drawing.set_process(false)
		if before_it:
			await kit.press(Q.line("wait"), how)
			if drawing.state != Section.EARLY:
				return "An early press goes unnoticed."
		await _friend_has(Q.DROPPED)
		if drawing.state != Section.FALLING:
			return "Nothing fell after an early press."
		for i: int in 30:
			if drawing.state == Section.FALLING:
				kit.push(drawing._big, true, how)
				kit.push(drawing._big, false, how)
				drawing._process(0.02)
		await kit.run(2.0)
		var row: Dictionary = GameState.side_state[ID]
		if Q.phase(row) != Q.FREE or Q.last_cm(row) != Q.stick_cm():
			return "Mashing caught the stick: %s" % row
		await _friend_has(0)
		if drawing.state != Section.IDLE or drawing._lost:
			return "The early press counts for the next drop as well."
	return ""


## The page is opened after the drop, the friend leaves while holding, and the player closes the page while holding.
func _gone(world: RefCounted, farm: Node, size: int) -> String:
	await _friend_has(Q.DROPPED)
	kit.page.free()
	await kit.open(world, farm, Q, Kit.SIZES[size])
	await kit.run(2.0)
	if kit.section().state != Section.IDLE or Q.phase(GameState.side_state[ID]) != Q.DROPPED or kit.find(Q.line("hold")) == null or kit.section()._big.visible:
		return "Opening the page late plays the fall: %s" % GameState.side_state[ID]
	await _friend_has(Q.HELD)
	Kit.friend("")
	await kit.run(0.1)
	if not kit.section()._big.visible or kit.find(Q.line("put_down")) != null or kit.find(Q.line("drop")) == null:
		return "The stick is still in the hand of somebody who left."
	Kit.friend("tamsin")
	for closed: bool in [true, false]:
		GameState.side_state[ID].merge({"found": Q.HELD, "by": GameState.local_player_id}, true)
		if closed:
			GameState.side_changed.emit()
			await kit.frames(3)
		kit.page.free()
		await kit.frames(3)
		if closed and Q.phase(GameState.side_state[ID]) != Q.FREE:
			return "Whoever closes the page still holds the stick."
		await kit.open(world, farm, Q, Kit.SIZES[size])
		await kit.run(0.5)
		if Q.phase(GameState.side_state[ID]) != Q.FREE:
			return "The stick from the last visit is still in the hand."
	return ""
