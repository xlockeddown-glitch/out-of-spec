extends RefCounted
## "Room for Everyone" (slice 1123): the sides and both tapes worked out here from the pegs, and every step
## tried through the farm's own commands.

const PhonePages := preload("res://tests/test_phone_readable.gd")
const Q := preload("res://scripts/quest/blanket_quest.gd")
const ID := Q.ID
const Solo := preload("res://tests/test_loud_case.gd")
const Offers := Solo.Offers
const Ground := preload("res://tests/test_groundfall_ui.gd")
const Fit := preload("res://tests/test_which_winter.gd")
var net := preload("res://tests/test_burrow_coop.gd").new()


func test_the_pegs() -> String:
	var t: Dictionary = DataManager.get_value(&"side_quests", "supper_blanket")
	# Six sheets, three wide and two deep, with a little of each turned under at the seams.
	var sheet: float = DataManager.get_value(&"side_quests", "sheet_drop").sheet_m2
	var used: float = t.long_m * t.short_m / 6.0
	if used > sheet or used < sheet * 0.9:
		return "Each sheet covers %s of its %s square meters." % [used, sheet]
	if fposmod(float(t.start_deg), t.step_deg) != 0.0 or t.start_deg == 0 or t.start_deg > t.most_deg:
		return "The pegs have to start leaning, and reach square."
	var lean: float = -t.most_deg
	while lean <= t.most_deg:
		var at := Q.pegs(lean)
		for i: int in 4:
			if absf(at[i].distance_to(at[(i + 1) % 4]) - (t.long_m if i % 2 == 0 else t.short_m)) > 0.0001:
				return "Side %s changed its length at %s degrees." % [i, lean]
		# The law of cosines, on the two corners of the near side.
		for i: int in 2:
			var corner := deg_to_rad(90.0 + (lean if i == 0 else -lean))
			var tape: float = sqrt(t.long_m ** 2 + t.short_m ** 2 - 2.0 * t.long_m * t.short_m * cos(corner))
			if absf(tape - Q.tapes_m(lean)[i]) > 0.0001:
				return "Tape %s reads %s at %s degrees, not %s." % [i, Q.tapes_m(lean)[i], lean, tape]
		if is_equal_approx(Q.tapes_m(lean)[0], Q.tapes_m(lean)[1]) != (lean == 0.0):
			return "Only square pegs give two equal tapes."
		lean += t.step_deg
	return "" if absf(Q.tapes_m(0.0)[0] - 6.0) < 0.0001 else "Square pegs read %s m." % Q.tapes_m(0.0)[0]


func _at_camp(farm: Node, who: String, where: String = "tamsin") -> void:
	farm._walkers().stand(who, ClaimPatch.ground(GroundfallCamp.stand_at(where)))


func _offer(farm: Node, who: String) -> void:
	Offers._before_blanket(farm)
	farm.side_quests()
	_at_camp(farm, who)


## Moves the pegs with the page's own buttons until the corners are square.
func _level(farm: Node) -> bool:
	while farm.side_state[ID].value != 0.0:
		if not farm.side_answer(ID, Q.LEFT if farm.side_state[ID].value > 0.0 else Q.RIGHT).ok:
			return false
	return true


func _lay(farm: Node) -> bool:
	return _level(farm) and farm.side_answer(ID, Q.LAY).ok and farm.side_state[ID].stage == "square"


func test_the_gate() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		Offers._before_posy_wave(farm)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before Posy's cloud."
		Offers._before_blanket(farm)
		farm.side_quests()
		return "" if farm.quest_state.has(ID) else "Never offered.")


func test_every_ending() -> String:
	for choice: String in [VoteCase.STAY, VoteCase.DOWN]:
		for pick: String in Q.PICKS:
			var why := Solo.new()._with(func(farm: Node, who: String) -> String:
				_offer(farm, who)
				farm.groundfall_state.vote.choice = choice
				var before := [farm.credits, farm.lab_xp, farm.quest_point_total(who), GameClock.elapsed_days]
				if not farm.side_step(ID, "talk").ok or farm.side_choose(ID, pick).ok or not farm.side_answer(ID, Q.LEAN).ok \
						or not _lay(farm) or not farm.side_answer(ID, Q.NO).ok:
					return "Could not lay the blanket."
				var radio: bool = "BY RADIO" in Q.card_of(farm, farm.side_state[ID]).lines[1]
				if radio != (choice == VoteCase.STAY):
					return "Quade speaks the wrong way at " + choice
				if not farm.side_answer(ID, Q.ASK).ok or farm.side_state[ID].stage != "told":
					return "Could not ask about sheet 114."
				var reply: Dictionary = farm.side_choose(ID, pick)
				var row: Dictionary = farm.side_state[ID]
				if not reply.ok or row.pick != pick or row.stage != "chosen" or Q.card_of(farm, row).lines[0] != reply.line \
						or not QuestEngine.is_done(farm, ID) or farm.side_choose(ID, pick).ok or farm.side_answer(ID, Q.ASK).ok:
					return "Lost the choice " + pick
				if before != [farm.credits, farm.lab_xp - 90, farm.quest_point_total(who) - 1, GameClock.elapsed_days]:
					return "Check the time and pay for " + pick
				return "")
			if why != "":
				return why
	return ""


func test_moving_the_pegs() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		_offer(farm, who)
		if not farm.side_step(ID, "talk").ok or not farm.side_answer(ID, Q.LEAN).ok:
			return "No pegs."
		var t := Q.tune()
		var time := GameClock.elapsed_days
		if farm.side_state[ID].value != float(t.start_deg):
			return "The pegs start leaning."
		for run: Array in [[Q.LEFT, -t.most_deg, -1], [Q.RIGHT, t.most_deg, 1]]:
			while farm.side_state[ID].value != float(run[1]):
				var was: float = farm.side_state[ID].value
				var said: String = farm.side_answer(ID, run[0]).line
				var now: float = farm.side_state[ID].value
				var tapes := Q.tapes_m(now)
				if now != was + run[2] * t.step_deg or said != Q.line("moved", {"one": SP811.number(tapes[0], 2), "two": SP811.number(tapes[1], 2)}):
					return "The pegs slipped at %s: %s" % [was, said]
				var laid: Dictionary = {} if now == 0.0 else farm.side_answer(ID, Q.LAY)
				if laid.get("ok", false) or not laid.is_empty() and laid.line != Q.line("misses"):
					return "Laid the blanket at %s degrees: %s" % [now, laid]
			if farm.side_answer(ID, run[0]).line != Q.line("no_more"):
				return "The pegs can lean only so far."
		return "" if GameClock.elapsed_days == time and _lay(farm) else "Moving the pegs takes no time.")


func _miss(farm: Node, value: float, hint: String) -> String:
	var stage: String = farm.side_state[ID].stage
	var time := GameClock.elapsed_days
	var reply: Dictionary = farm.side_answer(ID, value)
	var row: Dictionary = farm.side_state[ID]
	var page: Dictionary = Q.card(row)
	if reply.ok or row.stage != stage or reply.line != hint or hint not in page.lines or hint.contains("{") \
			or page.choices.has(value) or farm.side_answer(ID, value).ok \
			or not is_equal_approx(GameClock.elapsed_days - time, SideCase.WRONG_DAYS):
		return "Wrong hint or cost for %s at %s: %s" % [value, stage, reply]
	return ""


## Two players can press at almost the same time. The second press arrives at the next question, where it
## changes nothing and costs nothing.
func test_a_late_press_changes_nothing() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		_offer(farm, who)
		if not farm.side_step(ID, "talk").ok:
			return "No supper."
		for stop: Array in [[Q.LEAN, "leans"], [Q.LAY, "square"], [Q.NO, "sewed"], [Q.ASK, "told"]]:
			if stop[0] == Q.LAY and not _level(farm):
				return "Could not square the pegs."
			if not farm.side_answer(ID, stop[0]).ok or farm.side_state[ID].stage != stop[1]:
				return "Could not answer up to " + stop[1]
			var row: Dictionary = farm.side_state[ID].duplicate()
			var time := GameClock.elapsed_days
			for late: float in ([Q.FERRO, Q.SHRANK, Q.LEAN] if stop[1] == "leans" else [Q.LEAN, Q.LAY] if stop[1] == "square" else [Q.LEAN, Q.LAY, Q.NO, Q.YES]):
				if farm.side_answer(ID, late).ok or farm.side_state[ID] != row or GameClock.elapsed_days != time:
					return "A late %s changed something at %s." % [late, stop[1]]
		return "")


func test_every_miss() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		_offer(farm, who)
		if not farm.side_step(ID, "talk").ok:
			return "No supper."
		var why := _miss(farm, Q.FERRO, Q.line("wrong_ferro")) + _miss(farm, Q.SHRANK, Q.line("wrong_shrank"))
		if why != "" or Q.card(farm.side_state[ID]).choices.keys() != [Q.LEAN] or not farm.side_answer(ID, Q.LEAN).ok or not _lay(farm):
			return why if why != "" else "The right answer must stay."
		why = _miss(farm, Q.YES, Q.line("wrong_yes"))
		if why != "":
			return why
		return "" if farm.side_answer(ID, Q.NO).ok and farm.side_state[ID].found == 0 else "Could not put it right.")


func test_saved_in_the_middle_and_an_old_book() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		_offer(farm, who)
		if not farm.side_step(ID, "talk").ok or farm.side_answer(ID, Q.SHRANK).ok:
			return "No supper."
		for later: bool in [false, true]:
			if later and not (farm.side_answer(ID, Q.LEAN).ok and farm.side_answer(ID, Q.LEFT).ok):
				return "Could not go on after loading."
			var before: Dictionary = farm.side_state[ID].duplicate()
			var why: String = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
			_at_camp(farm, who)
			if why != "" or farm.side_state[ID] != before:
				return "Lost the row on reload: %s %s" % [why, farm.side_state[ID]]
		if not _lay(farm) or not farm.side_answer(ID, Q.NO).ok or not farm.side_answer(ID, Q.ASK).ok or not farm.side_choose(ID, "thanks").ok:
			return "Could not finish after loading."
		var saved: Dictionary = farm.farm_to_dict()
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		saved.quests_known.erase(ID)
		var old: String = farm.farm_from_dict(saved)
		return old if farm.side_state.get(ID) == SideCase.EMPTY else "An older book needs a clean row.")


func test_guest_beside_tamsin_only() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_blanket(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		var tasks: Array = [[&"side_step", "talk", "asked"], [&"side_answer", Q.LEAN, "leans"]]
		for i: int in int(Q.tune().start_deg / Q.tune().step_deg):
			tasks.append([&"side_answer", Q.LEFT, "leans"])
		tasks.append_array([[&"side_answer", Q.LAY, "square"], [&"side_answer", Q.NO, "sewed"], [&"side_answer", Q.ASK, "told"],
			[&"side_choose", "names", "chosen"]])
		for task: Array in tasks:
			var args := [ID, task[1]]
			var before: Dictionary = farm.side_state[ID].duplicate()
			for away: String in ["home", "ferro", "transit", "camp"]:
				net._walk(who, Vector2.ZERO if away == "home" else GroundfallCamp.stand_at("ferro" if away == "ferro" else "tamsin"))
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
			net._walk(who, GroundfallCamp.stand_at("tamsin"))
			var reply: Variant = net._ask(guest, task[0], args)
			var row: Dictionary = farm.side_state[ID]
			if not (reply is Dictionary and reply.ok) or row.by != who or row.stage != task[2] or row == before:
				return "Host missed %s: %s" % [task, reply]
			if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == row):
				return "Guest missed %s." % [task]
		return "" if farm.side_state[ID].pick == "names" and QuestEngine.is_done(farm, ID) else "Lost the guest's answer.")


func _ready_for_it() -> void:
	GameState.side_state = SideCase.clean()
	Offers._before_blanket(GameState)
	GameState.side_quests()


func test_the_way_in_from_tamsin() -> String:
	return await Ground.new()._on_the_farm(_talk, _ready_for_it)


func _camp(world: RefCounted, who: String) -> GroundfallUI:
	await world._stand(GroundfallCamp.stand_at(who))
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames(3)
	return Ground.new()._screen(world)


func _talk(world: RefCounted, farm: Node) -> String:
	# The stick and the beanbags go on beside this.
	GameState.side_state[CloudQuest.ID].merge({"stage": "chosen", "pick": "invite"}, true)
	GameState.side_state[BeanbagQuest.ID].merge({"stage": "chosen", "pick": "edge", "value": float(BeanbagQuest.tune().push_start)}, true)
	var camp: GroundfallUI = await _camp(world, "posy")
	if camp and camp.button_for(ID) != null:
		return "Posy is not the one to ask."
	if camp:
		camp.close()
	await world._frames(2)
	camp = await _camp(world, "tamsin")
	if not camp or camp.button_for(ID) == null or camp.button_for(BeanbagQuest.ID) != null:
		return "Tamsin needs her own button."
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
		return "The tank cleared Tamsin's message."
	page._close.pressed.emit()
	await world._frames(2)
	return "The camp kept the controls." if RoverController.input_blocked else ""


func test_the_blanket_lies_clear() -> String:
	return await Ground.new()._on_the_farm(_blanket, _ready_for_it)


func _blanket(_world: RefCounted, farm: Node) -> String:
	var camp: GroundfallCamp = farm._groundfall_camp
	var blanket := camp.find_child("SupperBlanket", true, false) as Node3D
	if not blanket or blanket.visible:
		return "No pegs before the quest."
	var t := Q.tune()
	for choice: String in [VoteCase.STAY, VoteCase.DOWN]:
		GameState.groundfall_state.vote.choice = choice
		camp.refresh()
		for lean: float in [float(t.most_deg), 0.0, -float(t.most_deg)]:
			GameState.side_state[ID].merge({"stage": "leans", "value": lean, "pick": ""}, true)
			GameState.side_changed.emit()
			if not blanket.is_visible_in_tree() or blanket._laid.visible:
				return "Only the pegs show until the blanket fits."
			for i: int in 4:
				var point: Vector3 = blanket._pegs[i].global_position
				var at := Vector2(point.x, point.z)
				if (at - VoteCase.TABLE_AT - Q.pegs(lean)[i]).length() > 0.001 or not GroundfallCamp.YARD.has_point(at):
					return "Peg %s stands at %s." % [i, at]
				for hut: int in camp._huts.size():
					var wall := Vector2(GroundfallCamp.HUT_SIZE.x, GroundfallCamp.HUT_SIZE.z)
					if camp._huts[hut].visible and Rect2(GroundfallCamp.HUTS_AT[hut] - wall / 2.0, wall).has_point(at):
						return "Peg %s is inside hut %s." % [i, hut + 1]
		for pick: String in ["", "names", "thanks", "seat"]:
			GameState.side_state[ID].merge({"stage": "chosen" if pick else "square", "value": 0.0, "pick": pick}, true)
			GameState.side_changed.emit()
			if not blanket._laid.is_visible_in_tree() or blanket._tag.text != ("" if pick == "" else Q.line("tag_" + pick)) \
					or blanket._seat.visible != (pick == "seat") or blanket._radio.visible != (choice == VoteCase.STAY):
				return "Wrong blanket for '%s' and %s." % [pick, choice]
		for body: Node in blanket.find_children("*", "CollisionObject3D", true, false):
			return "The blanket has to stay open to walk on: %s" % body
		for mesh: MeshInstance3D in blanket._laid.find_children("*", "MeshInstance3D", true, false):
			for vertex: Vector3 in mesh.mesh.get_faces():
				var point := mesh.to_global(vertex)
				var at := Vector2(point.x, point.z)
				if not GroundfallCamp.YARD.has_point(at) or DrawnPaths.on_drawn_path(at) or choice == VoteCase.DOWN and at.distance_to(GroundfallCamp.QUADE_AT) < 0.25:
					return "%s crowds the yard at %s." % [mesh.name, at]
	return ""


func test_the_page_fits_and_plays() -> String:
	return await Ground.new()._on_the_farm(_pages, _ready_for_it)


## Every stage with its longest lines: stage, value, found, pick.
static func samples() -> Array:
	return [["", 0, 0, ""], ["asked", 0, 0, ""], ["asked", 0, Q.SLIP_FERRO, ""], ["asked", 0, Q.SLIP_FERRO | Q.SLIP_SHRANK, ""],
		["leans", Q.tune().start_deg, 0, ""], ["leans", -Q.tune().most_deg, 0, ""], ["leans", 0, 0, ""], ["square", 0, 0, ""],
		["square", 0, Q.SLIP_YES, ""], ["sewed", 0, 0, ""], ["told", 0, 0, ""], ["chosen", 0, 0, "names"], ["chosen", 0, 0, "thanks"],
		["chosen", 0, 0, "seat"]]


func _pages(world: RefCounted, farm: Node) -> String:
	var root: Window = world._tree().root
	await world._stand(GroundfallCamp.stand_at("tamsin"))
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
			# The steward's lines are longest by radio.
			GameState.groundfall_state.vote.choice = VoteCase.STAY
			GameState.side_state[ID].merge({"stage": sample[0], "value": float(sample[1]), "found": sample[2], "pick": sample[3]}, true)
			GameState.side_changed.emit()
			var late: String = await PhonePages._until_the_phone_looks([page])
			if late != "":
				return "%s %s: %s" % [size, sample, late]
			var drawing := page._lines.get_parent().get_child(0) as Control
			if drawing.get_script() != preload("res://scripts/ui/blanket_section.gd") or page._scroll.get_v_scroll_bar().visible:
				return "The blanket and the words need to fit together at %s, %s." % [size, sample]
			if page._shell.title.text.contains(PlayerText.glue(SideCase.words("cost"))) != (sample[0] in ["asked", "square"]):
				return "The title is wrong about an hour at %s, %s." % [size, sample]
			var why: String = await Fit.new()._fits(page, false)
			if why != "":
				return "%s %s: %s" % [size, sample, why]
		GameState.side_state[ID].merge({"stage": "asked", "value": 0.0, "found": 0, "pick": ""}, true)
		GameState.side_changed.emit()
		await world._frames(3)
		var captions: Array[String] = [Q.line("lean")]
		for i: int in int(Q.tune().start_deg / Q.tune().step_deg):
			captions.append(Q.line("left"))
		captions.append_array([Q.line("lay"), Q.line("no"), Q.line("ask_114"), Q.line("names")])
		for caption: String in captions:
			page._hold_until = 0
			for stop: Control in page._stops:
				if stop is Button and stop.text == PlayerText.glue(caption):
					if size.x == 844:
						touch._tap(stop)
					else:
						mouse._click(stop)
					break
			await world._frames(4)
		if GameState.side_state[ID].stage != "chosen" or GameState.side_state[ID].pick != "names":
			return "Could not lay it, ask and choose at %s: %s" % [size, GameState.side_state[ID]]
		page.free()
	return ""
