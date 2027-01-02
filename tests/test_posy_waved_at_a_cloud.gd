extends RefCounted
## "Posy Waved at a Cloud" (slice 1122): the stick's readings and the distance worked out here from the same
## numbers, and every step tried through the farm's own commands.

const PhonePages := preload("res://tests/test_phone_readable.gd")
const Q := preload("res://scripts/quest/cloud_quest.gd")
const ID := Q.ID
const Solo := preload("res://tests/test_loud_case.gd")
const Offers := Solo.Offers
const Ground := preload("res://tests/test_groundfall_ui.gd")
const Fit := preload("res://tests/test_which_winter.gd")
var net := preload("res://tests/test_burrow_coop.gd").new()


func test_the_numbers() -> String:
	var t: Dictionary = DataManager.get_value(&"side_quests", "distance_stick")
	if not is_equal_approx(t.pod_m, GroundfallCamp.POD_SIZE.x):
		return "The pod in the camp is %s m wide." % GroundfallCamp.POD_SIZE.x
	var post: float = preload("res://scripts/world/distance_stick.gd").AT.distance_to(GroundfallCamp.POD_AT)
	if absf(post - t.near_m) > 0.1:
		return "The post stands %s m from the pod." % post
	var gap: float = t.pod_m * 100.0 * t.arm_cm / (t.near_m * 100.0)
	if not is_equal_approx(gap, Q.pod_cm()) or not is_equal_approx(t.pod_m * t.arm_cm / (t.near_m * 2.0), gap / 2.0) or int(gap) % 4 != 0:
		return "The stick has to read whole centimeters: %s" % gap
	if fposmod(gap - t.start_cm, t.slide_cm) != 0.0 or t.start_cm == gap or gap <= t.least_cm or gap >= t.most_cm:
		return "The wires have to reach the pod's edges, and not start there."
	var far: float = t.chute_m * 100.0 / t.mitten_cm * t.arm_cm / 100.0
	if not is_equal_approx(far, Q.far_m()) or not is_equal_approx(far, 180.0):
		return "The parachute was %s m away." % far
	# A round parachute of as many sheets as the first quest counted.
	var drop: Dictionary = DataManager.get_value(&"side_quests", "sheet_drop")
	var across: float = 2.0 * sqrt((t.sheets + 1) * drop.sheet_m2 / PI)
	return "" if roundi(across) == int(t.chute_m) else "That many sheets make a circle %s m across." % across


func _at_camp(farm: Node, who: String, where: String = "posy") -> void:
	farm._walkers().stand(who, ClaimPatch.ground(GroundfallCamp.stand_at(where)))


func _offer(farm: Node, who: String) -> void:
	Offers._before_posy_wave(farm)
	farm.side_quests()
	_at_camp(farm, who)


## Slides the wires with the page's own buttons and reads the stick.
func _read(farm: Node) -> bool:
	while farm.side_state[ID].value != Q.pod_cm():
		if not farm.side_answer(ID, Q.WIDER if farm.side_state[ID].value < Q.pod_cm() else Q.CLOSER).ok:
			return false
	return farm.side_answer(ID, Q.READ).ok and farm.side_state[ID].stage == "fits"


func test_the_gate() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		Offers._before_peg(farm)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before the beanbags."
		Offers._before_posy_wave(farm)
		farm.side_quests()
		return "" if farm.quest_state.has(ID) else "Never offered.")


func test_every_answer_to_bram() -> String:
	for run: Array in [["keep", 175.0], ["trade", 180.0], ["invite", 185.0]]:
		var why := Solo.new()._with(func(farm: Node, who: String) -> String:
			_offer(farm, who)
			var before := [farm.credits, farm.lab_xp, farm.quest_point_total(who), GameClock.elapsed_days]
			if not farm.side_step(ID, "talk").ok or farm.side_choose(ID, run[0]).ok or not _read(farm) or not farm.side_answer(ID, Q.HALF).ok:
				return "Could not use the stick."
			if not farm.side_answer(ID, run[1]).ok or farm.side_state[ID].stage != "told":
				return "%s m is near enough." % run[1]
			var reply: Dictionary = farm.side_choose(ID, run[0])
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.pick != run[0] or row.stage != "chosen" or Q.card(row).lines[0] != reply.line \
					or reply.line != Q.line("end_" + run[0], Q._words(row)) or not QuestEngine.is_done(farm, ID) \
					or farm.side_choose(ID, "keep").ok or farm.side_answer(ID, Q.READ).ok:
				return "Lost the answer " + run[0]
			if before != [farm.credits, farm.lab_xp - 70, farm.quest_point_total(who) - 1, GameClock.elapsed_days]:
				return "Check the time and pay for " + run[0]
			return "")
		if why != "":
			return why
	return ""


func test_the_wires() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		_offer(farm, who)
		if not farm.side_step(ID, "talk").ok:
			return "No stick."
		var t := Q.tune()
		var time := GameClock.elapsed_days
		for run: Array in [[Q.WIDER, t.most_cm, "widest", 1], [Q.CLOSER, t.least_cm, "closest", -1]]:
			while farm.side_state[ID].value != float(run[1]):
				var was: float = farm.side_state[ID].value
				var said: String = farm.side_answer(ID, run[0]).line
				if farm.side_state[ID].value != was + run[3] * t.slide_cm or said != Q.line("gap", {"cm": SP811.integer(int(was + run[3] * t.slide_cm))}):
					return "The wires slipped at %s: %s" % [was, said]
				var read: Dictionary = {} if farm.side_state[ID].value == Q.pod_cm() else farm.side_answer(ID, Q.READ)
				if read.get("ok", false) or (not read.is_empty() and read.line != Q.line("too_close" if farm.side_state[ID].value < Q.pod_cm() else "too_far")):
					return "Read the pod at %s cm: %s" % [farm.side_state[ID].value, read]
			if farm.side_answer(ID, run[0]).line != Q.line(run[2]):
				return "The stick has two ends."
		return "" if GameClock.elapsed_days == time and _read(farm) else "Sliding the wires takes no time.")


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
		if not farm.side_step(ID, "talk").ok or not _read(farm):
			return "No reading."
		for stop: Array in [[Q.HALF, "half"], [180.0, "told"]]:
			if not farm.side_answer(ID, stop[0]).ok or farm.side_state[ID].stage != stop[1]:
				return "Could not answer up to " + stop[1]
			var row: Dictionary = farm.side_state[ID].duplicate()
			var time := GameClock.elapsed_days
			for late: float in [Q.SAME, Q.HALF, Q.QUARTER, Q.READ] + ([180.0] if stop[1] == "told" else []):
				if farm.side_answer(ID, late).ok or farm.side_state[ID] != row or GameClock.elapsed_days != time:
					return "A late %s changed something at %s." % [late, stop[1]]
		return "")


func test_every_miss() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		_offer(farm, who)
		if not farm.side_step(ID, "talk").ok or not _read(farm):
			return "No reading."
		var why := _miss(farm, Q.SAME, Q.line("wrong_same")) + _miss(farm, Q.QUARTER, Q.line("wrong_quarter"))
		if why != "" or Q.card(farm.side_state[ID]).choices.keys() != [Q.HALF] or not farm.side_answer(ID, Q.HALF).ok:
			return why if why != "" else "The right answer must stay."
		if farm.side_answer(ID, 0.0).line != Q.line("negative"):
			return "Zero is no distance."
		for run: Array in [[300.0, "wrong_times"], [1.8, "wrong_near"], [18.0, "wrong_far"], [174.0, "wrong_far"], [186.0, "wrong_far"]]:
			why = _miss(farm, run[0], Q.line(run[1], Q._words(farm.side_state[ID])))
			if why != "":
				return why
		return "" if farm.side_answer(ID, 180.0).ok else "Could not put the distance right.")


func test_saved_in_the_middle_and_an_old_book() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		_offer(farm, who)
		if not farm.side_step(ID, "talk").ok or not farm.side_answer(ID, Q.WIDER).ok:
			return "No stick."
		for later: bool in [false, true]:
			if later and not (_read(farm) and farm.side_answer(ID, Q.HALF).ok and not farm.side_answer(ID, 300.0).ok):
				return "Could not go on after loading."
			var before: Dictionary = farm.side_state[ID].duplicate()
			var why: String = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
			_at_camp(farm, who)
			if why != "" or farm.side_state[ID] != before:
				return "Lost the row on reload: %s %s" % [why, farm.side_state[ID]]
		if not farm.side_answer(ID, 180.0).ok or not farm.side_choose(ID, "trade").ok:
			return "Could not finish after loading."
		var saved: Dictionary = farm.farm_to_dict()
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		saved.quests_known.erase(ID)
		var old: String = farm.farm_from_dict(saved)
		return old if farm.side_state.get(ID) == SideCase.EMPTY else "An older book needs a clean row.")


func test_guest_beside_posy_only() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_posy_wave(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		var tasks: Array = [[&"side_step", "talk", "asked"]]
		for i: int in int((Q.pod_cm() - Q.tune().start_cm) / Q.tune().slide_cm):
			tasks.append([&"side_answer", Q.WIDER, "asked"])
		tasks.append_array([[&"side_answer", Q.READ, "fits"], [&"side_answer", Q.HALF, "half"],
			[&"side_answer", 180.0, "told"], [&"side_choose", "invite", "chosen"]])
		for task: Array in tasks:
			var args := [ID, task[1]]
			var before: Dictionary = farm.side_state[ID].duplicate()
			for away: String in ["home", "ferro", "transit", "camp"]:
				net._walk(who, Vector2.ZERO if away == "home" else GroundfallCamp.stand_at("ferro" if away == "ferro" else "posy"))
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
			net._walk(who, GroundfallCamp.stand_at("posy"))
			var reply: Variant = net._ask(guest, task[0], args)
			var row: Dictionary = farm.side_state[ID]
			if not (reply is Dictionary and reply.ok) or row.by != who or row.stage != task[2] or row == before:
				return "Host missed %s: %s" % [task, reply]
			if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == row):
				return "Guest missed %s." % [task]
		return "" if farm.side_state[ID].pick == "invite" and QuestEngine.is_done(farm, ID) else "Lost the guest's answer.")


func _ready_for_it() -> void:
	GameState.side_state = SideCase.clean()
	Offers._before_posy_wave(GameState)
	GameState.side_quests()


func test_the_way_in_from_posy() -> String:
	return await Ground.new()._on_the_farm(_talk, _ready_for_it)


func _camp(world: RefCounted, who: String) -> GroundfallUI:
	await world._stand(GroundfallCamp.stand_at(who))
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames(3)
	return Ground.new()._screen(world)


func _talk(world: RefCounted, farm: Node) -> String:
	# The beanbags go on beside this.
	GameState.side_state[BeanbagQuest.ID].merge({"stage": "chosen", "pick": "edge", "value": float(BeanbagQuest.tune().push_start)}, true)
	var camp: GroundfallUI = await _camp(world, "dov")
	if not camp or camp.button_for(ID) != null or camp.button_for(BeanbagQuest.ID) == null:
		return "Dov keeps his own round, and only that."
	camp.close()
	await world._frames(2)
	camp = await _camp(world, "posy")
	if not camp or camp.button_for(ID) == null or camp.button_for(BeanbagQuest.ID) != null:
		return "Posy needs her own button."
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
		return "The tank cleared Posy's message."
	page._close.pressed.emit()
	await world._frames(2)
	return "The camp kept the controls." if RoverController.input_blocked else ""


func test_the_stick_stands_clear() -> String:
	return await Ground.new()._on_the_farm(_stick, _ready_for_it)


func _stick(_world: RefCounted, farm: Node) -> String:
	var camp: GroundfallCamp = farm._groundfall_camp
	var stick := camp.find_child("DistanceStick", true, false) as Node3D
	if not stick or stick.visible:
		return "No stick before the quest."
	for choice: String in [VoteCase.STAY, VoteCase.DOWN]:
		GameState.groundfall_state.vote.choice = choice
		camp.refresh()
		for pick: String in ["", "keep", "trade", "invite"]:
			GameState.side_state[ID].merge({"stage": "chosen" if pick else "asked", "pick": pick}, true)
			GameState.side_changed.emit()
			if not stick.is_visible_in_tree() or stick._basket.visible != (pick != ""):
				return "Wrong basket for '%s'." % pick
			# Six of the sheets are in the supper blanket once Tamsin has shown it.
			for sewn: bool in [false, true] if pick else []:
				GameState.side_state[BlanketQuest.ID].stage = "asked" if sewn else ""
				GameState.side_changed.emit()
				var first: int = 1 + (3 if pick == "keep" else 0) + (6 if sewn else 0)
				if stick._tag.text != "SHEETS %d TO 113" % first:
					return "The basket says %s for '%s', sewn %s." % [stick._tag.text, pick, sewn]
			GameState.side_state[BlanketQuest.ID].stage = ""
		for mesh: MeshInstance3D in stick.find_children("*", "MeshInstance3D", true, false):
			for vertex: Vector3 in mesh.mesh.get_faces():
				var point := mesh.to_global(vertex)
				var at := Vector2(point.x, point.z)
				if not GroundfallCamp.footprint().has_point(at) or DrawnPaths.on_drawn_path(at) \
						or at.distance_to(GroundfallCase.HATCH_AT) < 3.5 or at.distance_to(GroundfallCamp.stand_at("posy")) < 1.5 \
						or at.distance_to(GroundfallCamp.stand_at("tamsin")) < 1.2 or at.distance_to(GroundfallCamp.PLANTER_AT) < 1.0 \
						or at.distance_to(RingCase.RADIO_AT) < 0.9:
					return "%s crowds the camp at %s." % [mesh.name, at]
	return ""


func test_the_page_fits_and_plays() -> String:
	return await Ground.new()._on_the_farm(_pages, _ready_for_it)


## Every stage with its longest lines: stage, value, found, pick.
static func samples() -> Array:
	return [["", 0, 0, ""], ["asked", Q.tune().start_cm, 0, ""], ["asked", Q.tune().most_cm, 0, ""], ["fits", 0, 0, ""],
		["fits", 0, Q.SLIP_SAME | Q.SLIP_QUARTER, ""], ["half", 0, 0, ""], ["half", 300, Q.SLIP_FAR, ""], ["half", 3, Q.SLIP_FAR, ""],
		["half", 60, Q.SLIP_FAR, ""], ["told", 0, 0, ""], ["chosen", 0, 0, "keep"], ["chosen", 0, 0, "trade"], ["chosen", 0, 0, "invite"]]


func _pages(world: RefCounted, farm: Node) -> String:
	var root: Window = world._tree().root
	await world._stand(GroundfallCamp.stand_at("posy"))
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
			if drawing.get_script() != preload("res://scripts/ui/cloud_section.gd") or page._scroll.get_v_scroll_bar().visible:
				return "The stick and the words need to fit together at %s, %s." % [size, sample]
			if page._shell.title.text.contains(PlayerText.glue(SideCase.words("cost"))) != (sample[0] in ["fits", "half"]):
				return "The title is wrong about an hour at %s, %s." % [size, sample]
			var why: String = await Fit.new()._fits(page, false)
			if why != "":
				return "%s %s: %s" % [size, sample, why]
		GameState.side_state[ID].merge({"stage": "asked", "value": float(Q.pod_cm() + Q.tune().slide_cm), "found": 0, "pick": ""}, true)
		GameState.side_changed.emit()
		await world._frames(3)
		for caption: String in [Q.line("closer"), Q.line("read"), Q.line("half", Q._words(GameState.side_state[ID])), "1", "8", "0",
				SideCase.words("answer"), Q.line("trade")]:
			page._hold_until = 0
			for stop: Control in page._stops:
				if stop is Button and stop.text == PlayerText.glue(caption):
					if size.x == 844:
						touch._tap(stop)
					else:
						mouse._click(stop)
					break
			await world._frames(4)
		if GameState.side_state[ID].stage != "chosen" or GameState.side_state[ID].pick != "trade":
			return "Could not read, answer and choose at %s: %s" % [size, GameState.side_state[ID]]
		page.free()
	return ""
