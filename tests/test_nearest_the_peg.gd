extends RefCounted
## "Nearest the Peg" (slice 1121): every reading, throw and answer worked out here from the same numbers and
## tried through the farm's own commands, and the round the camp plays every day afterwards.

const PhonePages := preload("res://tests/test_phone_readable.gd")
const Q := preload("res://scripts/quest/beanbag_quest.gd")
const ID := Q.ID
const Solo := preload("res://tests/test_loud_case.gd")
const Offers := Solo.Offers
const Ground := preload("res://tests/test_groundfall_ui.gd")
const Fit := preload("res://tests/test_which_winter.gd")
const Bed := preload("res://tests/test_bed_114.gd")
var net := preload("res://tests/test_burrow_coop.gd").new()


func _bags() -> Dictionary:
	return DataManager.get_value(&"side_quests", "beanbags")


func test_the_numbers() -> String:
	var t := _bags()
	var ferro: float = t.ferro_edge_cm + t.ferro_wide_cm / 2.0
	var dov: float = t.dov_edge_cm + t.dov_wide_cm / 2.0
	if t.ferro_edge_cm >= t.dov_edge_cm or ferro <= dov:
		return "Each has to win by his own way of measuring."
	var want: Array[float] = [float(t.ferro_edge_cm), ferro, float(t.dov_edge_cm), dov]
	for i: int in Q.PAIRS.size():
		if not is_equal_approx(Q.taped_cm(Q.PAIRS[i]), want[i]):
			return "%s reads %s, not %s." % [Q.PAIRS[i], Q.taped_cm(Q.PAIRS[i]), want[i]]
	if not Q.line("no_mine").contains(SP811.integer(t.ferro_edge_cm) + " cm") or not Q.line("no_mine").contains(SP811.integer(t.dov_edge_cm)):
		return "Ferro's first words need the tape's numbers."
	for push: int in range(t.push_least, t.push_most + 1):
		# Flown here in small steps: up at 45 degrees, and down with the planet's pull.
		var speed: float = push * t.push_ms / sqrt(2.0)
		var up := speed
		var high := 0.0
		var far := 0.0
		var time := 0.0
		while high >= 0.0:
			high += up * 0.0005
			up -= t.gravity * 0.0005
			far += speed * 0.0005
			time += 0.0005
		if absf(far - Q.flies_m(push)) > 0.01 or absf(time - Q.flies_s(push)) > 0.004:
			return "Push %d flies %s m in %s s, not %s." % [push, far, time, Q.flies_m(push)]
	return ""


func _at_camp(farm: Node, who: String, where: String = "dov") -> void:
	farm._walkers().stand(who, ClaimPatch.ground(GroundfallCamp.stand_at(where)))


func _offer(farm: Node, who: String) -> void:
	Offers._before_peg(farm)
	farm.side_quests()
	_at_camp(farm, who)


## Up to the question, with all four readings on the board.
func _taped(farm: Node, who: String) -> bool:
	_offer(farm, who)
	var ok: bool = farm.side_step(ID, "talk").ok
	for act: float in [-4.0, -1.0, -3.0, -2.0]:
		ok = ok and farm.side_answer(ID, act).ok and not farm.side_answer(ID, act).ok
	return ok and farm.side_state[ID].stage == "taped"


func _played(farm: Node, who: String, pick: String) -> bool:
	return _taped(farm, who) and farm.side_answer(ID, Q.DEPENDS).ok and farm.side_answer(ID, float(Q.middle_cm())).ok \
		and farm.side_choose(ID, pick).ok


func test_the_gate() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		Offers._before_hill(farm)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before the drop pole."
		Offers._before_peg(farm)
		farm.side_quests()
		return "" if farm.quest_state.has(ID) else "Never offered.")


func test_both_rules_and_both_edges() -> String:
	var middle: float = _bags().round_edge_cm + _bags().ferro_wide_cm / 2.0
	for run: Array in [["edge", middle - 0.5], ["middle", middle + 0.5]]:
		var why := Solo.new()._with(func(farm: Node, who: String) -> String:
			var before := [farm.credits, farm.lab_xp, farm.quest_point_total(who), GameClock.elapsed_days]
			if not _taped(farm, who) or farm.side_choose(ID, run[0]).ok or not farm.side_answer(ID, Q.DEPENDS).ok:
				return "Could not lay the tape."
			if not farm.side_answer(ID, run[1]).ok or farm.side_state[ID].stage != "told":
				return "%s cm is near enough." % run[1]
			var reply: Dictionary = farm.side_choose(ID, run[0])
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.pick != run[0] or row.stage != "chosen" or Q.card_of(farm, row).lines[0] != reply.line \
					or reply.line != Q.line("end_" + run[0]) or not QuestEngine.is_done(farm, ID) or farm.side_choose(ID, "edge").ok:
				return "Lost the rule " + run[0]
			if before != [farm.credits, farm.lab_xp - 70, farm.quest_point_total(who) - 1, GameClock.elapsed_days]:
				return "Check the time and pay for " + run[0]
			return "")
		if why != "":
			return why
	return ""


func _miss(farm: Node, value: float, hint: String) -> String:
	var stage: String = farm.side_state[ID].stage
	var time := GameClock.elapsed_days
	var reply: Dictionary = farm.side_answer(ID, value)
	var row: Dictionary = farm.side_state[ID]
	var page: Dictionary = Q.card_of(farm, row)
	if reply.ok or row.stage != stage or reply.line != hint or hint not in page.lines or hint.contains("{") \
			or page.choices.has(value) or farm.side_answer(ID, value).ok \
			or not is_equal_approx(GameClock.elapsed_days - time, SideCase.WRONG_DAYS):
		return "Wrong hint or cost for %s at %s: %s" % [value, stage, reply]
	return ""


## Two players can press at almost the same time. The second press arrives at the next question, where it
## changes nothing and costs nothing.
func test_a_late_press_changes_nothing() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _taped(farm, who):
			return "No readings."
		for stop: Array in [[Q.DEPENDS, "depends"], [float(Q.middle_cm()), "told"]]:
			if not farm.side_answer(ID, stop[0]).ok or farm.side_state[ID].stage != stop[1]:
				return "Could not answer up to " + stop[1]
			var row: Dictionary = farm.side_state[ID].duplicate()
			var time := GameClock.elapsed_days
			for late: float in [Q.DEPENDS, Q.FERRO, Q.DOV, -4.0] + ([float(Q.middle_cm())] if stop[1] == "told" else []):
				if farm.side_answer(ID, late).ok or farm.side_state[ID] != row or GameClock.elapsed_days != time:
					return "A late %s changed something at %s." % [late, stop[1]]
		return "")


func test_every_miss() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _taped(farm, who):
			return "No readings."
		var why := _miss(farm, Q.FERRO, Q.line("wrong_ferro")) + _miss(farm, Q.DOV, Q.line("wrong_dov"))
		if why != "" or Q.card_of(farm, farm.side_state[ID]).choices.keys() != [Q.DEPENDS] or not farm.side_answer(ID, Q.DEPENDS).ok:
			return why if why != "" else "The fair answer must stay."
		if farm.side_answer(ID, 0.0).line != Q.line("negative"):
			return "Zero is no distance."
		var t := _bags()
		for run: Array in [[float(t.round_edge_cm + t.ferro_wide_cm), "wrong_far_edge"], [float(t.round_edge_cm), "wrong_round"],
				[Q.middle_cm() - 0.6, "wrong_round"], [Q.middle_cm() + 0.6, "wrong_round"]]:
			why = _miss(farm, run[0], Q.line(run[1], Q._words(farm, farm.side_state[ID])))
			if why != "":
				return why
		return "" if farm.side_answer(ID, float(Q.middle_cm())).ok else "Could not put the distance right.")


## Sets the throw with the page's own buttons and lets go.
func _throw(farm: Node, push: int) -> Dictionary:
	while Q.push_of(farm.side_state[ID]) != push:
		if not farm.side_answer(ID, Q.HARDER if Q.push_of(farm.side_state[ID]) < push else Q.SOFTER).ok:
			return {}
	return farm.side_answer(ID, Q.THROW)


func test_a_round_every_day() -> String:
	for rule: String in Q.PICKS:
		var why := Solo.new()._with(func(farm: Node, who: String) -> String:
			if not _played(farm, who, rule):
				return "No court."
			var t := _bags()
			var pegs: Dictionary = {}
			for day: int in 6:
				var right: int = Q.right_push(farm)
				var peg: float = Q.peg_m(farm)
				pegs[peg] = true
				var time := GameClock.elapsed_days
				var xp: int = farm.lab_xp
				# One notch too soft, then the right one, then one too hard. Worked out from the sum itself.
				var best := 999.0
				for push: int in [right - 1, right, right + 1]:
					var reply := _throw(farm, push)
					var gap: float = absf(pow(push * t.push_ms, 2.0) / t.gravity - peg) * 100.0
					var off: int = maxi(0, roundi(gap) - (t.ferro_wide_cm / 2 if rule == "edge" else 0))
					best = minf(best, off)
					var said: String = Q.line("on_it" if off == 0 else "short" if push < right else "long", {"cm": SP811.integer(off)})
					if push == right and off > 3:
						return "The best throw has to reach the peg: %s cm." % off
					if not reply.get("ok", false) or (push != right and reply.line != said) or Q.best_cm(farm.side_state[ID]) != int(best):
						return "Day %d, push %d by the %s: %s, not %s." % [day, push, rule, reply, said]
				if farm.side_answer(ID, Q.THROW).ok or Q.card_of(farm, farm.side_state[ID]).choices != {}:
					return "Three throws a day."
				if farm.lab_xp != xp + int(t.win_xp) or not Q.won(farm, farm.side_state[ID]) or GameClock.elapsed_days != time:
					return "A win pays once and takes no time: %d" % (farm.lab_xp - xp)
				GameClock.elapsed_days += 1.0
				if Q.thrown(farm.side_state[ID]) != 0 or Q.won(farm, farm.side_state[ID]):
					return "Every morning starts a new round."
			# The end of the range, and a day with only bad throws.
			var bad: int = t.push_least
			while Q.push_of(farm.side_state[ID]) > bad:
				farm.side_answer(ID, Q.SOFTER)
			if farm.side_answer(ID, Q.SOFTER).line != Q.line("softest"):
				return "It gets no softer."
			var xp: int = farm.lab_xp
			for i: int in Q.THROWS:
				_throw(farm, bad)
			if farm.lab_xp != xp or Q.won(farm, farm.side_state[ID]) or Q.line("lost") not in Q.card_of(farm, farm.side_state[ID]).lines:
				return "Three bad throws can't win."
			GameClock.elapsed_days += 1.0
			while Q.push_of(farm.side_state[ID]) < t.push_most:
				farm.side_answer(ID, Q.HARDER)
			if farm.side_answer(ID, Q.HARDER).line != Q.line("hardest"):
				return "It gets no harder."
			return "" if pegs.size() > 2 else "The peg hardly moves.")
		if why != "":
			return why
	return ""


## The very first round shows the same as every later one: where the peg is, and both ways to change the throw.
func test_the_first_throw_can_be_set() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _played(farm, who, "edge"):
			return "No court."
		var page: Dictionary = Q.card_of(farm, farm.side_state[ID])
		if page.choices.keys() != [Q.SOFTER, Q.HARDER, Q.THROW] or not page.lines[-1].contains(SP811.number(Q.peg_m(farm), 2) + " m") \
				or not page.lines[-1].contains(SP811.integer(_bags().push_start)):
			return "The first round hides the peg or a button: %s" % page
		var right: int = Q.right_push(farm)
		if not _throw(farm, right).get("ok", false) or Q.thrown(farm.side_state[ID]) != 1 or Q.best_cm(farm.side_state[ID]) > 3:
			return "The first throw could not reach the peg."
		return "")


## Only a throw nearer than both of theirs wins. A tie doesn't, and neither does beating one of the two.
func test_a_tie_or_beating_one_is_no_win() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _played(farm, who, "middle"):
			return "No court."
		while absi(Q.theirs_cm(farm, "dov") - Q.theirs_cm(farm, "ferro")) < 2:
			GameClock.elapsed_days += 1.0
		var near: int = mini(Q.theirs_cm(farm, "dov"), Q.theirs_cm(farm, "ferro"))
		for run: Array in [[near - 1, "won"], [near, "lost"], [near + 1, "lost"]]:
			farm.side_state[ID].merge({"found": 2 + 4 * int(run[0]), "value": float((GameClock.get_day_index() + 1) * Q.BASE + _bags().push_least)}, true)
			var xp: int = farm.lab_xp
			if not farm.side_answer(ID, Q.THROW).ok or farm.lab_xp != xp:
				return "The last bad throw changes nothing at %s." % [run]
			if Q.card_of(farm, farm.side_state[ID]).lines[-1] != Q.line(run[1]):
				return "%s cm against %s: %s" % [run[0], near, Q.card_of(farm, farm.side_state[ID]).lines[-1]]
		# "We were nearer" would be false for a tie and for one of the two.
		return "Dov claims both of them were nearer." if Q.line("lost").contains("nearer") else "")


func test_saved_in_the_middle_and_an_old_book() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		_offer(farm, who)
		if not farm.side_step(ID, "talk").ok or not farm.side_answer(ID, -2.0).ok:
			return "No first reading."
		for later: bool in [false, true]:
			if later and not (farm.side_answer(ID, -1.0).ok and farm.side_answer(ID, -3.0).ok and farm.side_answer(ID, -4.0).ok \
					and farm.side_answer(ID, Q.DEPENDS).ok and farm.side_answer(ID, float(Q.middle_cm())).ok \
					and farm.side_choose(ID, "middle").ok and farm.side_answer(ID, Q.THROW).ok and farm.side_answer(ID, Q.HARDER).ok):
				return "Could not go on after loading."
			var before: Dictionary = farm.side_state[ID].duplicate()
			var why: String = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
			_at_camp(farm, who)
			if why != "" or farm.side_state[ID] != before:
				return "Lost the row on reload: %s %s" % [why, farm.side_state[ID]]
		if Q.thrown(farm.side_state[ID]) != 1 or not farm.side_answer(ID, Q.THROW).ok:
			return "Today's round has to go on after loading."
		var saved: Dictionary = farm.farm_to_dict()
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		saved.quests_known.erase(ID)
		var old: String = farm.farm_from_dict(saved)
		return old if farm.side_state.get(ID) == SideCase.EMPTY else "An older book needs a clean row.")


func test_guest_beside_dov_only() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_peg(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		var tasks: Array = [[&"side_step", "talk", "asked"], [&"side_answer", -1.0, "asked"], [&"side_answer", -2.0, "asked"],
			[&"side_answer", -3.0, "asked"], [&"side_answer", -4.0, "taped"], [&"side_answer", Q.DEPENDS, "depends"],
			[&"side_answer", float(Q.middle_cm()), "told"], [&"side_choose", "edge", "chosen"],
			[&"side_answer", Q.HARDER, "chosen"], [&"side_answer", Q.THROW, "chosen"]]
		for task: Array in tasks:
			var args := [ID, task[1]]
			var before: Dictionary = farm.side_state[ID].duplicate()
			for away: String in ["home", "ferro", "transit", "camp"]:
				net._walk(who, Vector2.ZERO if away == "home" else GroundfallCamp.stand_at("ferro" if away == "ferro" else "dov"))
				if away == "transit":
					farm._in_transit[who] = 1
				if away == "camp":
					farm._campers[who] = true
					farm._beds().in_bed.append(who)
				var bad: Variant = farm.callv(task[0], args + [who]) if away == "camp" else net._ask(guest, task[0], args)
				farm._in_transit.erase(who)
				farm._campers.erase(who)
				farm._beds().in_bed.erase(who)
				if not bad is Dictionary or bad.ok or farm.side_state[ID] != before:
					return "Accepted %s from %s." % [task, away]
			net._walk(who, GroundfallCamp.stand_at("dov"))
			var reply: Variant = net._ask(guest, task[0], args)
			var row: Dictionary = farm.side_state[ID]
			if not (reply is Dictionary and reply.ok) or row.by != who or row.stage != task[2] or row == before:
				return "Host missed %s: %s" % [task, reply]
			if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == row):
				return "Guest missed %s." % [task]
		return "" if farm.side_state[ID].pick == "edge" and QuestEngine.is_done(farm, ID) else "Lost the guest's rule.")


func _ready_for_it() -> void:
	GameState.side_state = SideCase.clean()
	Offers._before_bolt(GameState)
	Offers._before_peg(GameState)
	GameState.side_quests()


func test_the_way_in_from_dov() -> String:
	return await Ground.new()._on_the_farm(_talk, _ready_for_it)


func _camp(world: RefCounted, who: String) -> GroundfallUI:
	await world._stand(GroundfallCamp.stand_at(who))
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames(3)
	return Ground.new()._screen(world)


func _talk(world: RefCounted, farm: Node) -> String:
	var camp: GroundfallUI = await _camp(world, "ferro")
	if not camp or camp.button_for(ID) != null or camp.button_for(SorryBoltQuest.ID) == null:
		return "Ferro keeps his own quests, and only those."
	camp.close()
	await world._frames(2)
	camp = await _camp(world, "dov")
	if not camp or camp.button_for(ID) == null:
		return "Dov needs his own button."
	camp.button_for(ID).pressed.emit()
	await world._frames(4)
	var page := farm.get_child(-1) as SideCardUI
	if not page or page.quest != ID:
		return "Could not open the page."
	var keys := preload("res://tests/test_side_card_ui.gd").new()
	keys.root = world._tree().root
	keys._press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN)
	keys._press(KEY_ENTER, JOY_BUTTON_A)
	await world._frames(3)
	if GameState.side_state[ID].stage != "asked":
		return "Could not start with a controller."
	page._shell.note.text = "Still here."
	GameState.side_state[TankQuest.ID].stage = "asked"
	GameState.side_changed.emit()
	if page._shell.note.text != "Still here.":
		return "The tank cleared Dov's message."
	page._close.pressed.emit()
	await world._frames(2)
	if RoverController.input_blocked:
		return "The camp kept the controls."
	# The way back in on later days.
	GameState.side_state[ID].merge({"stage": "chosen", "pick": "edge", "value": float(Q.tune().push_start), "found": 0}, true)
	GameState.quest_state[ID].done = GameClock.get_day_index()
	GameState.side_changed.emit()
	camp = await _camp(world, "dov")
	return "" if camp and camp.button_for(ID) != null and camp.button_for(ID).text == PlayerText.glue(Q.line("again")) else "No way into the daily round."


func test_the_court_stands_clear() -> String:
	return await Ground.new()._on_the_farm(_court, _ready_for_it)


func _court(_world: RefCounted, farm: Node) -> String:
	var camp: GroundfallCamp = farm._groundfall_camp
	var court := camp.find_child("BeanbagCourt", true, false) as Node3D
	if not court or court.visible:
		return "No court before the quest."
	for choice: String in [VoteCase.STAY, VoteCase.DOWN]:
		GameState.groundfall_state.vote.choice = choice
		camp.refresh()
		for pick: String in ["", "edge", "middle"]:
			GameState.side_state[ID].merge({"stage": "chosen" if pick else "asked", "pick": pick}, true)
			GameState.side_changed.emit()
			if not court.is_visible_in_tree() or court._rule.text != Q.line("sign_" + pick if pick else "sign_none"):
				return "Wrong court for '%s'." % pick
		for mesh: MeshInstance3D in court.find_children("*", "MeshInstance3D", true, false):
			for vertex: Vector3 in mesh.mesh.get_faces():
				var point := mesh.to_global(vertex)
				var at := Vector2(point.x, point.z)
				if not GroundfallCamp.footprint().has_point(at) or DrawnPaths.on_drawn_path(at) \
						or at.distance_to(GroundfallCase.HATCH_AT) < 4.0 or at.distance_to(GroundfallCamp.stand_at("dov")) < 2.0 \
						or at.distance_to(GroundfallCamp.POD_AT) < 1.8 or at.distance_to(preload("res://scripts/world/drop_pole.gd").AT) < 0.9:
					return "%s crowds the camp at %s." % [mesh.name, at]
	return ""


func test_a_page_left_open_overnight() -> String:
	return await Ground.new()._on_the_farm(_overnight, _ready_for_it)


## The host hears day_started at 06:00. A guest only sees its clock move on.
func _overnight(world: RefCounted, farm: Node) -> String:
	await world._stand(GroundfallCamp.stand_at("dov"))
	var court := farm._groundfall_camp.find_child("BeanbagCourt", true, false) as Node3D
	for guest: bool in [true, false]:
		GameState.side_state[ID].merge({"stage": "chosen", "pick": "edge", "found": 3 + 4 * 88,
			"value": float((GameClock.get_day_index() + 1) * Q.BASE + 15)}, true)
		GameState.side_changed.emit()
		SideCardUI.open_for(farm, ID, Q.card)
		var page := farm.get_child(-1) as SideCardUI
		await world._frames(3)
		var drawing := page._lines.get_parent().get_child(0) as Control
		var was: float = Q.peg_m(GameState)
		while is_equal_approx(Q.peg_m(GameState), was):
			GameClock.elapsed_days += 1.0
		if guest:
			GameClock.guest_time_shown.emit()
		else:
			GameClock.day_started.emit(GameClock.get_day_index())
		await world._frames(3)
		var card: Dictionary = Q.card(GameState.side_state[ID])
		if page._said.size() != card.lines.size() or page._said[0] != PlayerText.glue(card.lines[0]) or page._actions.get_child_count() == 0 \
				or page._shown[2] != card.choices or drawing._throws != 0:
			return "The page still shows yesterday's round, guest %s: %s" % [guest, page._said]
		if not is_equal_approx(court._peg.position.x, Q.peg_m(GameState)):
			return "The peg stands where it was yesterday, guest %s." % guest
		page.free()
	return ""


func test_the_page_fits_and_plays() -> String:
	return await Ground.new()._on_the_farm(_pages, _ready_for_it)


## Every stage with its longest lines: stage, value, found, pick.
static func samples() -> Array:
	var today: float = (GameClock.get_day_index() + 1) * Q.BASE
	return [["", 0, 0, ""], ["asked", 0, 0, ""], ["asked", 0, 5, ""], ["asked", 0, 14, ""], ["taped", 0, Q.TAPED, ""],
		["taped", 0, Q.TAPED | Q.SLIP_FERRO | Q.SLIP_DOV, ""], ["depends", 0, Q.TAPED, ""], ["depends", 71, Q.TAPED | Q.SLIP_ROUND, ""],
		["depends", 3, Q.TAPED | Q.SLIP_ROUND, ""], ["told", 0, Q.TAPED, ""],
		["chosen", Q.tune().push_start, 0, "edge"], ["chosen", Q.tune().push_start, 0, "middle"],
		["chosen", today - Q.BASE + 15, 0, "middle"], ["chosen", today + 15, 1 + 4 * 88, "middle"],
		["chosen", today + 15, 2 + 4 * Q.FAR, "edge"], ["chosen", today + 15, 3 + 4 * 88, "middle"], ["chosen", today + 15, 3, "middle"]]


func _pages(world: RefCounted, farm: Node) -> String:
	var root: Window = world._tree().root
	await world._stand(GroundfallCamp.stand_at("dov"))
	var mouse := preload("res://tests/test_side_card_ui.gd").new()
	mouse.root = root
	var touch := preload("res://tests/test_press_once.gd").new()
	var fresh: Dictionary = GameState.quest_state[ID].duplicate(true)
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		GameState.quest_state[ID] = fresh.duplicate(true)
		root.size = size
		root.content_scale_size = GameSettings.units_for(size)
		SideCardUI.open_for(farm, ID, Q.card)
		var page := farm.get_child(-1) as SideCardUI
		for sample: Array in samples():
			GameState.side_state[ID].merge({"stage": sample[0], "value": float(sample[1]), "found": sample[2], "pick": sample[3]}, true)
			GameState.side_changed.emit()
			var late: String = await PhonePages._until_the_phone_looks([page])
			if late != "":
				return "%s %s: %s" % [size, sample, late]
			var drawing := page._lines.get_parent().get_child(0) as Control
			if drawing.get_script() != preload("res://scripts/ui/beanbag_section.gd") or page._scroll.get_v_scroll_bar().visible:
				return "The bags and the words need to fit together at %s, %s." % [size, sample]
			if page._shell.title.text.contains(PlayerText.glue(SideCase.words("cost"))) != (sample[0] in ["taped", "depends"]):
				return "The title is wrong about an hour at %s, %s." % [size, sample]
			var why: String = await Fit.new()._fits(page, false)
			if why != "":
				return "%s %s: %s" % [size, sample, why]
		GameState.side_state[ID].merge({"stage": "asked", "value": 0.0, "found": 7, "pick": ""}, true)
		GameState.side_changed.emit()
		await world._frames(3)
		for caption: String in [Q.line("lay_dov_middle"), Q.line("depends"), "5", "6", SideCase.words("answer"), Q.line("edge"),
				Q.line("harder"), Q.line("throw")]:
			page._hold_until = 0
			for stop: Control in page._stops:
				if stop is Button and stop.text == PlayerText.glue(caption):
					if size.x == 844:
						touch._tap(stop)
					else:
						mouse._click(stop)
					break
			await world._frames(4)
		var row: Dictionary = GameState.side_state[ID]
		if row.stage != "chosen" or Q.thrown(row) != 1 or Q.push_of(row) != Q.tune().push_start + 1:
			return "Could not measure, choose and throw at %s: %s" % [size, row]
		page.free()
	return ""
