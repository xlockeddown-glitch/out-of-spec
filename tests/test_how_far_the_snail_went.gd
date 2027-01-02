extends RefCounted
## "How Far the Snail Went" (slice 1264): the thread and the pins on the winding trail, the speed of a snail, and
## the new trail in the garden every morning.

const Q := preload("res://scripts/quest/snail_trail_quest.gd")
const Section := preload("res://scripts/ui/trail_section.gd")
const Kit := preload("res://tests/field_day_kit.gd")
const Offers := Kit.Offers
const ID := Q.ID
const THREAD := -9470.0
var net := preload("res://tests/test_burrow_coop.gd").new()
var kit := Kit.new()


func test_the_gate() -> String:
	return Kit.gate(Offers._before_slide, Offers._before_snail, ID)


func test_the_numbers() -> String:
	var t := Q.tune()
	# 4.8 m in 8 hours is 0.6 m an hour, and that takes 2 hours for a race track of 1.2 m.
	var speed: float = t.trail_cm / 100.0 / t.out_h
	if not is_equal_approx(t.track_cm / 100.0 / speed, 2.0) or not is_equal_approx(Q.race_h(), 2.0):
		return "The race takes %s h." % Q.race_h()
	return "" if is_equal_approx(t.track_cm / (t.straight_cm / 8.0), 4.0) else "The straight line gives 4 hours."


## The longest thread with 1, 2, 3... pins on the trail, in centimeters.
static func _longest(path: PackedVector2Array, pins: int) -> Array[float]:
	var spots: Array[Vector2] = []
	for i: int in 65:
		spots.append(Q.point_at(path, Q.length(path) * i / 64.0))
	var best: Array[float] = []
	var upto: Array[float] = []
	for spot: Vector2 in spots:
		upto.append(spots[0].distance_to(spot))
	for pin: int in pins:
		var next: Array[float] = []
		for i: int in spots.size():
			var most := 0.0
			for from: int in i:
				most = maxf(most, upto[from] + spots[from].distance_to(spots[i]))
			next.append(most)
		upto = next
		best.append(upto[-1] * 100.0)
	return best


## Every trail fits on the paper, is as long as it says, can be measured with Posy's pins and not with too few.
func test_every_trail_can_be_measured() -> String:
	return Kit.solo(func(farm: Node, _who: String) -> String:
		var tightest := 99
		for day: int in 41:
			var row := {"stage": "chosen" if day else "asked"}
			var path := Q.trail(farm, row)
			if absf(Q.length(path) * 100.0 - Q.long_cm(farm, row)) > 1.0 or path != Q.trail(farm, row):
				return "Day %d: %.1f cm and not %d." % [day, Q.length(path) * 100.0, Q.long_cm(farm, row)]
			if absf(path[0].distance_to(path[-1]) * 100.0 - Q.tune().straight_cm) > 1.0:
				return "Day %d: the ends are in the wrong place." % day
			for point: Vector2 in path:
				var at := Vector2(24 + point.x * Section.SCALE, 88 - point.y * Section.SCALE)
				if not Rect2(Vector2.ZERO, FieldSection.ROOM).grow(-8).has_point(at):
					return "Day %d: the trail leaves the paper at %s." % [day, at]
			var best := _longest(path, Q.posys(farm, row))
			var least: int = 1 + best.find_custom(func(cm: float) -> bool: return roundi(cm) >= Q.enough_cm(farm, row))
			if least < 1 or least < Q.tune().pins_fewest:
				return "Day %d: %d pins are enough, and Posy has %d." % [day, least, Q.posys(farm, row)]
			tightest = mini(tightest, Q.posys(farm, row) - least)
			GameClock.elapsed_days += 1.0
		return "" if tightest >= 1 else "Posy's pins leave %d to spare on the hardest day." % tightest)


func _offer(farm: Node, who: String) -> void:
	Offers._before_snail(farm)
	farm.side_quests()
	Kit.at_camp(farm, who, "dov")


func _to(farm: Node, who: String, stage: String) -> bool:
	_offer(farm, who)
	var acts: Dictionary = {"asked": THREAD, "speed": 2.0, "end": Q.LOOK}
	var ok: bool = farm.side_step(ID, "talk").ok
	while ok and farm.side_state[ID].stage != stage:
		ok = farm.side_answer(ID, acts[farm.side_state[ID].stage]).ok
	return ok


func test_every_ending() -> String:
	for pick: String in Q.PICKS:
		var why := Kit.solo(func(farm: Node, who: String) -> String:
			var before := [farm.credits, farm.lab_xp, farm.quest_point_total(who)]
			var time := GameClock.elapsed_days
			if not _to(farm, who, "told") or farm.side_choose(ID, "gerald").ok:
				return "Could not get to the choice."
			var reply: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.stage != "chosen" or row.pick != pick or reply.line != Q.line("end_" + pick) or Q.card_of(farm, row).lines[0] != reply.line:
				return "Lost the choice " + pick
			if before != [farm.credits, farm.lab_xp - 90, farm.quest_point_total(who) - 1] or not QuestEngine.is_done(farm, ID) or GameClock.elapsed_days != time:
				return "Check the time and pay for " + pick
			return Kit.refused(farm, ID, ["comet", "express", 2.0, Q.LOOK]))
		if why != "":
			return why
	return ""


func test_every_miss_and_every_late_press() -> String:
	return Kit.solo(func(farm: Node, who: String) -> String:
		_offer(farm, who)
		if not farm.side_step(ID, "talk").ok:
			return "Could not start."
		# Too loose, too long, too few pins, too many, half a centimeter.
		var why := Kit.refused(farm, ID, [-9400.0, -9500.0, -3470.0, -25470.0, -9470.5, -470.0, 2.0, Q.LOOK, "mabel"])
		if why != "" or not farm.side_answer(ID, THREAD).ok or farm.side_state[ID].stage != "speed":
			return why if why != "" else "The thread fits."
		why = Kit.refused(farm, ID, [THREAD, Q.LOOK, 0.0, -2.0])
		var free: Dictionary = farm.side_answer(ID, -2.0)
		if why != "" or free.line != Q.line("negative"):
			return why if why != "" else "A time below zero is a slip of the pen."
		why = Kit.miss(farm, Q, 4.0, Q.line("wrong_straight"))
		if why != "" or farm.side_answer(ID, 9.0).ok or farm.side_state[ID].stage != "speed" or Q.line("wrong_speed") not in Q.card_of(farm, farm.side_state[ID]).lines:
			return why if why != "" else "9 hours is something else."
		if not farm.side_answer(ID, 1.9).ok or farm.side_state[ID].stage != "end":
			return "About two hours is right."
		why = Kit.refused(farm, ID, [THREAD, 2.0, 4.0, "mabel"])
		if why != "" or not farm.side_answer(ID, Q.LOOK).ok:
			return why
		return Kit.refused(farm, ID, [Q.LOOK, THREAD, 2.0]))


func test_the_trail_of_the_day() -> String:
	return Kit.solo(func(farm: Node, who: String) -> String:
		if not _to(farm, who, "told") or not farm.side_choose(ID, "comet").ok:
			return "No garden."
		var longs: Dictionary = {}
		for day: int in 6:
			var row: Dictionary = farm.side_state[ID]
			var long: int = Q.long_cm(farm, row)
			var pins: int = Q.posys(farm, row)
			longs[long] = true
			var xp: int = farm.lab_xp
			if not farm.side_answer(ID, Q.result("chosen", pins + 1, long)).ok or farm.lab_xp != xp:
				return "One pin too many is only a start, day %d." % day
			if farm.side_answer(ID, Q.result("chosen", pins + 2, long)).line != Q.line("more", {"pins": str(pins + 2), "best": str(pins + 1)}):
				return "More pins are not better."
			if not farm.side_answer(ID, Q.result("chosen", pins, long)).ok or farm.lab_xp != xp + 10 or not farm.side_answer(ID, Q.result("chosen", pins - 1, long)).ok or farm.lab_xp != xp + 10:
				return "As few as Posy pays once a day."
			if Q.card_of(farm, farm.side_state[ID]).lines[-1] != Q.line("won", {"best": str(pins - 1)}):
				return "Nobody says that it was won."
			GameClock.elapsed_days += 1.0
		return "" if longs.size() > 3 else "The same trail every day.")


## The thread is a little shorter than the trail. The page and the sign in the garden both say how long the trail is.
func test_the_page_and_the_sign_agree() -> String:
	return Kit.solo(func(farm: Node, who: String) -> String:
		if not _to(farm, who, "told") or not farm.side_choose(ID, "comet").ok:
			return "No garden."
		for day: int in 4:
			var row: Dictionary = farm.side_state[ID]
			var said: String = farm.side_answer(ID, Q.result("chosen", 12, Q.enough_cm(farm, row))).line
			if said != Q.line("measured", {"long": Q.meters(Q.long_cm(farm, row)), "pins": "12"}):
				return "%d cm, and the page says: %s" % [Q.long_cm(farm, row), said]
			GameClock.elapsed_days += 1.0
		return "")


func test_last_nights_thread_does_not_count_today() -> String:
	return Kit.solo(func(farm: Node, who: String) -> String:
		if not _to(farm, who, "told") or not farm.side_choose(ID, "comet").ok:
			return "No garden."
		if absf(Q.result("chosen", Q.tune().pins_all, Q.PIN - 1)) >= Q.A_DAY * Q.DAY_KINDS or Q.A_DAY * Q.DAY_KINDS > SideCase.MAX_VALUE or Q.tune().pins_all >= Q.A_DAY / Q.PIN:
			return "The day has no room in the number."
		for days: int in [1, 2, 30]:
			# It would fit the new trail as well.
			var stale := Q.result("chosen", 4, 0)
			GameClock.elapsed_days += days
			stale -= Q.long_cm(farm, farm.side_state[ID])
			var xp: int = farm.lab_xp
			var why := Kit.refused(farm, ID, [stale])
			if why != "" or farm.lab_xp != xp or farm.side_answer(ID, stale).line != Q.line("yesterday"):
				return "A thread from %d days ago counts. %s" % [days, why]
		return "" if farm.side_answer(ID, Q.result("chosen", 4, Q.long_cm(farm, farm.side_state[ID]))).ok else "Today's own thread has to count.")


func test_saved_in_the_middle_and_an_old_book() -> String:
	return Kit.solo(func(farm: Node, who: String) -> String:
		if not _to(farm, who, "speed") or farm.side_answer(ID, 4.0).ok:
			return "No trail."
		var why := Kit.again(farm, who, ID)
		if why != "" or farm.side_answer(ID, 4.0).line != Q.line("wrong_straight") or not farm.side_answer(ID, 2.0).ok or not farm.side_answer(ID, Q.LOOK).ok or not farm.side_choose(ID, "mabel").ok:
			return "Could not go on after loading. " + why
		var long: int = Q.long_cm(farm, farm.side_state[ID])
		if not farm.side_answer(ID, Q.result("chosen", 12, long)).ok:
			return "Could not measure."
		why = Kit.again(farm, who, ID)
		if why != "" or Q.best_of(farm.side_state[ID], 0) != 12 or Q.long_cm(farm, farm.side_state[ID]) != long:
			return "Lost today's trail. " + why
		return Kit.old_book(farm, ID))


func test_a_guest_beside_dov_only() -> String:
	return Kit.guest_plays(net, Q, Offers._before_snail, [[&"side_step", "talk", "asked"], [&"side_answer", THREAD, "speed"],
		[&"side_answer", 2.0, "end"], [&"side_answer", Q.LOOK, "told"], [&"side_choose", "express", "chosen"],
		[&"side_answer", func() -> float: return Q.result("chosen", 12, Q.long_cm(GameState, GameState.side_state[ID])), "chosen"]])


func _ready_for_it() -> void:
	Kit.ready(Offers._before_snail, ID)


func test_the_way_in() -> String:
	return await Kit.Ground.new()._on_the_farm(func(world: RefCounted, farm: Node) -> String: return await kit.way_in(world, farm, Q), _ready_for_it)


func test_the_garden_stands_clear() -> String:
	return await Kit.Ground.new()._on_the_farm(_garden, _ready_for_it)


func _garden(_world: RefCounted, farm: Node) -> String:
	var camp: GroundfallCamp = farm._groundfall_camp
	var lawn := camp.find_child("FieldDayLawn", true, false)
	var garden := lawn.get_node("SnailGarden") as Node3D
	if garden.visible:
		return "The garden is there before the quest."
	for choice: String in [VoteCase.STAY, VoteCase.DOWN]:
		GameState.groundfall_state.vote.choice = choice
		camp.refresh()
		for pick: String in Q.PICKS:
			GameState.side_state[ID].merge({"stage": "chosen", "pick": pick}, true)
			GameState.side_changed.emit()
			var why := Kit.clear_of(garden)
			if not garden.is_visible_in_tree() or not lawn._garden_words.text.to_lower().contains(Q.line(pick).to_lower()) or why != "":
				return "%s: %s '%s'" % [pick, why, lawn._garden_words.text]
	# The snail has been somewhere else the next morning, for the host and for a guest.
	var was: Array = lawn.get_node("SnailGarden/Trail").mesh.get_faces()
	GameClock.elapsed_days += 1.0
	GameClock.day_started.emit(GameClock.get_day_index())
	return "" if was != Array(lawn.get_node("SnailGarden/Trail").mesh.get_faces()) else "The same trail as yesterday."


func test_the_page_fits() -> String:
	return await Kit.Ground.new()._on_the_farm(_fits, _ready_for_it)


static func samples() -> Array:
	var today: int = FieldDay.today() * FieldDay.BASE
	return [["", 0, 0, ""], ["asked", 0, 0, ""], ["speed", 0, 0, ""], ["speed", 4, 1, ""], ["speed", 9, 2, ""], ["end", 0, 0, ""], ["told", 0, 0, ""],
		["chosen", 0, 0, "comet"], ["chosen", 0, 0, "mabel"], ["chosen", 0, 0, "express"], ["chosen", today + 19, 0, "express"], ["chosen", today + 8, 0, "express"]]


func _fits(world: RefCounted, farm: Node) -> String:
	return await kit.all_fit(world, farm, Q, Section, samples(), ["speed"])


func test_it_plays_by_hand() -> String:
	return await Kit.Ground.new()._on_the_farm(_plays, _ready_for_it)


## Holds the key until the marker is at `at`, and puts a pin there.
func _walk_to(how: String, at: float) -> String:
	var drawing := kit.section()
	drawing.set_process(false)
	kit.page._hold_until = 0
	var key := kit.find(Q.line("farther"))
	if drawing.far < at:
		kit.push(key, true, how)
		for i: int in 600:
			if drawing.far >= at:
				break
			drawing._process(0.01)
		kit.push(key, false, how)
	await kit.frames(1)
	return await kit.press(Q.line("pin"), how)


func _plays(world: RefCounted, farm: Node) -> String:
	await world._stand(GroundfallCamp.stand_at("dov"))
	var fresh: Dictionary = GameState.quest_state[ID].duplicate(true)
	for run: Array in [["mouse", 0], ["keys", 0], ["pad", 1], ["touch", 1]]:
		var how: String = run[0]
		GameState.quest_state[ID] = fresh.duplicate(true)
		GameState.side_state[ID] = SideCase.EMPTY.duplicate()
		await kit.open(world, farm, Q, Kit.SIZES[run[1]])
		var why: String = await kit.press(Q.line("start"), how)
		# A few pins, then start over, then all along the trail.
		for at: float in [0.5, 1.2]:
			why += await _walk_to(how, at)
		if why != "" or kit.section().pins.size() != 2:
			return "%s: two pins. %s %s" % [how, why, kit.section().pins]
		why += await kit.press(Q.line("clear"), how)
		if kit.section().pins.size() != 0:
			return how + ": could not start over."
		# The farm turns a finished thread down. The player has to be able to start over.
		Kit.away(true)
		kit.page._hold_until = 0
		for i: int in 22:
			kit.section()._pin(4.8 * (i + 1) / 23.0)
		await kit.run(0.5)
		Kit.away(false)
		why += await kit.press(Q.line("clear"), how)
		if why != "" or GameState.side_state[ID].stage != "asked" or kit.section().pins.size() != 0:
			return "%s: stuck with a thread that nobody took. %s" % [how, why]
		kit.section().far = 0.0
		for i: int in 22:
			if GameState.side_state[ID].stage == "asked" and not kit.section()._sent:
				why += await _walk_to(how, 4.8 * (i + 1) / 23.0)
		await kit.run(0.5)
		if why != "" or GameState.side_state[ID].stage != "speed":
			return "%s: the thread. %s %s %s %s" % [how, why, GameState.side_state[ID].stage, kit.section().thread_cm(), kit.section().pins]
		for caption: String in ["2", SideCase.words("answer"), Q.line("look"), Q.line("comet")]:
			why += await kit.press(caption, how)
		if why != "" or GameState.side_state[ID].stage != "chosen":
			return "%s: the rest. %s %s" % [how, why, GameState.side_state[ID]]
		# A pin goes in where the trail is touched, and nowhere else.
		if how in ["mouse", "touch"]:
			var drawing := kit.section()
			drawing.set_process(true)
			await kit.frames(5)
			for at: Vector2 in [drawing._at(Q.point_at(drawing.path, 1.0)), Vector2(drawing._paper.size.x - 4, 6)]:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = true
				click.position = drawing._paper.get_global_transform() * at
				click.global_position = click.position
				kit.root.push_input(click, true)
				click = click.duplicate()
				click.pressed = false
				kit.root.push_input(click, true)
			if drawing.pins.size() != 1 or absf(drawing.pins[0] - 1.0) > 0.05:
				return "%s: touching the trail. %s %s %s" % [how, drawing.pins, drawing._paper.get_global_rect(), kit.page._scroll.get_global_rect()]
			# Nobody keeps yesterday's pins on today's trail.
			GameClock.elapsed_days += 1.0
			GameClock.day_started.emit(GameClock.get_day_index())
			await kit.frames(2)
			if drawing.pins.size() != 0:
				return how + ": yesterday's pins are still in."
		kit.page.free()
	return ""
