extends RefCounted
## "Thank You, Bed 114" (slice 1120): the fall is stepped here from the same numbers, and every answer is
## tried through the farm's own commands.

const PhonePages := preload("res://tests/test_phone_readable.gd")
const Q := preload("res://scripts/quest/bed_114_quest.gd")
const ID := Q.ID
const Solo := preload("res://tests/test_loud_case.gd")
const Offers := Solo.Offers
const Ground := preload("res://tests/test_groundfall_ui.gd")
const Fit := preload("res://tests/test_which_winter.gd")
var net := preload("res://tests/test_burrow_coop.gd").new()


## The fall in small steps: weight less the drag, which grows with the square of the speed.
func _stepped(kg: float) -> PackedFloat64Array:
	var t: Dictionary = DataManager.get_value(&"side_quests", "sheet_drop")
	var out: PackedFloat64Array = [0.0]
	var speed := 0.0
	var down := 0.0
	var time := 0.0
	while out.size() <= t.bells:
		var drag: float = 0.5 * t.air_kg_m3 * t.sheet_m2 * t.drag * speed * speed
		speed += (t.gravity - drag / kg) * 0.0002
		down += speed * 0.0002
		time += 0.0002
		if down >= out.size():
			out.append(time)
	return out


func test_the_fall() -> String:
	var t: Dictionary = DataManager.get_value(&"side_quests", "sheet_drop")
	var pod_2m: float = 2.0 / t.pod_ms
	var fits: Array[int] = []
	for scoops: int in range(t.least, t.most + 1):
		var bells := _stepped(t.bag_kg + t.scoop_kg * scoops)
		for i: int in range(1, t.bells + 1):
			if absf(Q.bell_s(scoops, i) - bells[i]) > 0.0062:
				return "%d scoops: bell %d shows %s, not %s." % [scoops, i, Q.bell_s(scoops, i), bells[i]]
		if Q.like_the_pod(scoops):
			fits.append(scoops)
			var last: float = bells[t.bells] - bells[t.bells - 2]
			if absf(last - pod_2m) > 0.015 or bells[2] - last < 0.3:
				return "The last 2 meters must be steady, and the first 2 clearly slower."
	if fits != [Q.right_scoops()] or fits[0] <= t.start + 2:
		return "One load fits, and it takes some work: %s" % [fits]
	var need: float = t.pod_kg / (t.bag_kg + t.scoop_kg * fits[0])
	if absf(need - Q.sheets()) > 0.001 or absf(need - 114) > t.count_off or roundi(need) == 114:
		return "About 114, and honestly not quite: %s" % need
	var off: float = need - t.pod_kg / (t.bag_kg + t.scoop_kg * (fits[0] + 0.5))
	return "" if absf(off - Q.unsure()) < 0.7 else "Dov's half scoop is %s sheets." % off


func test_the_gate() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		Offers._before_hill(farm)
		farm.quest_state.erase(VoteCase.QUEST)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before the vote."
		Offers._before_hill(farm)
		var landed: Dictionary = farm.groundfall_state
		farm.groundfall_state = {}
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered without the camp."
		farm.groundfall_state = landed
		farm.side_quests()
		return "" if farm.quest_state.has(ID) else "Never offered.")


func _at_camp(farm: Node, who: String) -> void:
	farm._walkers().stand(who, ClaimPatch.ground(GroundfallCamp.stand_at("tamsin")))


## Up to the first drop, with the bells rung.
func _dropped(farm: Node, who: String) -> bool:
	Offers._before_hill(farm)
	farm.side_quests()
	_at_camp(farm, who)
	return farm.side_step(ID, "talk").ok and farm.side_step(ID, "open").ok and farm.side_answer(ID, Q.DROP).ok


func _load(farm: Node, scoops: int) -> bool:
	while int(farm.side_state[ID].value) != scoops:
		if not farm.side_answer(ID, Q.MORE if farm.side_state[ID].value < scoops else Q.LESS).ok:
			return false
	return true


func test_all_cards_and_both_edges() -> String:
	var slack: float = Q.tune().count_off
	for run: Array in [["sheets", 114.0], ["all", Q.sheets() - slack + 0.01], ["whose", Q.sheets() + slack - 0.01]]:
		var why := Solo.new()._with(func(farm: Node, who: String) -> String:
			var before := [farm.credits, farm.lab_xp, farm.quest_point_total(who), GameClock.elapsed_days]
			if not _dropped(farm, who) or not farm.side_answer(ID, Q.LAST).ok or farm.side_state[ID].stage != "beans":
				return "Could not read the bells."
			if not _load(farm, Q.right_scoops()) or farm.side_answer(ID, Q.SAME).ok:
				return "The sheet has to fall before anyone can say how fast."
			if not farm.side_answer(ID, Q.DROP).ok or farm.side_answer(ID, Q.DROP).ok or not farm.side_answer(ID, Q.SAME).ok:
				return "Could not match the pod."
			if farm.side_choose(ID, run[0]).ok or not farm.side_answer(ID, run[1]).ok or farm.side_state[ID].stage != "told":
				return "Could not count %s sheets." % run[1]
			var reply: Dictionary = farm.side_choose(ID, run[0])
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.pick != run[0] or row.stage != "chosen" or Q.card(row).lines[0] != reply.line \
					or reply.line != Q.line("end_" + run[0]) or not QuestEngine.is_done(farm, ID) or farm.side_choose(ID, "all").ok:
				return "Lost the card " + run[0]
			if before != [farm.credits, farm.lab_xp - 80, farm.quest_point_total(who) - 1, GameClock.elapsed_days]:
				return "Check the time and pay for " + run[0]
			return "")
		if why != "":
			return why
	return ""


## A wrong answer costs an hour once, leaves its reason on the page, and can be put right.
func _miss(farm: Node, value: float, hint: String) -> String:
	var stage: String = farm.side_state[ID].stage
	var time := GameClock.elapsed_days
	var reply: Dictionary = farm.side_answer(ID, value)
	var row: Dictionary = farm.side_state[ID]
	if reply.ok or row.stage != stage or reply.line != hint or hint not in Q.card(row).lines or hint.contains("{") \
			or Q.card(row).choices.has(value) or farm.side_answer(ID, value).ok \
			or not is_equal_approx(GameClock.elapsed_days - time, SideCase.WRONG_DAYS):
		return "Wrong hint or cost for %s at %s: %s" % [value, stage, reply]
	return ""


func test_every_miss() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _dropped(farm, who):
			return "No drop."
		var why := _miss(farm, Q.WHOLE, Q.line("wrong_whole")) + _miss(farm, Q.FIRST, Q.line("wrong_first"))
		if why != "" or Q.card(farm.side_state[ID]).choices.keys() != [Q.LAST] or not farm.side_answer(ID, Q.LAST).ok:
			return why if why != "" else "The last bells must stay."
		var time := GameClock.elapsed_days
		for run: Array in [[Q.right_scoops() - 1, "wrong_slow"], [Q.right_scoops() + 1, "wrong_fast"]]:
			if not _load(farm, run[0]) or not farm.side_answer(ID, Q.DROP).ok or not is_equal_approx(time, GameClock.elapsed_days):
				return "The beans and the drops are free."
			why = _miss(farm, Q.SAME, Q.line(run[1], Q._words(run[0])))
			if why != "":
				return why
			time = GameClock.elapsed_days
		for edge: Array in [[Q.tune().most, Q.MORE, "full"], [Q.tune().least, Q.LESS, "light"]]:
			if not _load(farm, edge[0]) or farm.side_answer(ID, edge[1]).line != Q.line(edge[2]):
				return "The bag has no end at %s." % edge[0]
		if not _load(farm, Q.right_scoops()) or not farm.side_answer(ID, Q.DROP).ok or not farm.side_answer(ID, Q.SAME).ok:
			return "Could not match the pod after a miss."
		if farm.side_answer(ID, 0.0).line != Q.line("negative") or not is_equal_approx(time, GameClock.elapsed_days):
			return "Zero sheets is no answer."
		for value: float in [1.0, Q.sheets() - Q.tune().count_off - 0.1, Q.sheets() + Q.tune().count_off + 0.1]:
			why = _miss(farm, value, Q.line("wrong_count", Q._words(Q.right_scoops())))
			if why != "":
				return why
		return "" if farm.side_answer(ID, 113.0).ok else "Could not put the count right.")


## Two players can press at almost the same time. The second press arrives at the next question, where it
## changes nothing and costs nothing.
func test_a_late_press_changes_nothing() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _dropped(farm, who):
			return "No drop."
		for stop: Array in [[Q.LAST, "beans"], [Q.SAME, "count"], [114.0, "told"]]:
			if stop[1] == "count" and not (_load(farm, Q.right_scoops()) and farm.side_answer(ID, Q.DROP).ok):
				return "Could not load the bag."
			var right: Dictionary = farm.side_answer(ID, stop[0])
			var row: Dictionary = farm.side_state[ID].duplicate()
			if not right.ok or row.stage != stop[1]:
				return "Could not answer up to " + stop[1]
			if stop[1] == "beans" and right.line != Q.line("steady"):
				return "Tamsin has to say why those bells are right."
			var time := GameClock.elapsed_days
			for late: float in [Q.LAST, Q.WHOLE, Q.FIRST, Q.SAME, 0.0] + ([114.0] if stop[1] == "told" else []):
				if late == Q.SAME and stop[1] == "beans":
					continue
				if farm.side_answer(ID, late).ok or farm.side_state[ID] != row or GameClock.elapsed_days != time:
					return "A late %s changed something at %s." % [late, stop[1]]
		return "")


func test_saved_in_the_middle_and_an_old_book() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _dropped(farm, who) or not farm.side_answer(ID, Q.LAST).ok or not _load(farm, 6) or not farm.side_answer(ID, Q.DROP).ok:
			return "Could not load 6 scoops."
		farm.side_answer(ID, Q.SAME)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var before: Dictionary = farm.side_state[ID].duplicate()
		var why: String = farm.farm_from_dict(saved.duplicate(true))
		_at_camp(farm, who)
		if why != "" or farm.side_state[ID] != before or not farm.side_answer(ID, Q.MORE).ok or farm.side_state[ID].value != 7.0:
			return "Lost the beans on reload. " + why
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		saved.quests_known.erase(ID)
		why = farm.farm_from_dict(saved)
		return why if farm.side_state.get(ID) == SideCase.EMPTY else "An older book needs a clean row.")


func test_guest_beside_tamsin_only() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_hill(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		var tasks: Array = [[&"side_step", "talk", "asked"], [&"side_step", "open", "bells"], [&"side_answer", Q.DROP, "bells"],
			[&"side_answer", Q.LAST, "beans"]]
		for i: int in Q.right_scoops() - Q.tune().start:
			tasks.append([&"side_answer", Q.MORE, "beans"])
		tasks.append_array([[&"side_answer", Q.DROP, "beans"], [&"side_answer", Q.SAME, "count"], [&"side_answer", 114.0, "told"],
			[&"side_choose", "whose", "chosen"]])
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
				return "Guest missed " + task[2]
		return "" if farm.side_state[ID].pick == "whose" and QuestEngine.is_done(farm, ID) else "Lost the guest's card.")


func _offer() -> void:
	GameState.side_state = SideCase.clean()
	Offers._before_bolt(GameState)
	GameState.side_quests()


func test_the_way_in_from_tamsin() -> String:
	return await Ground.new()._on_the_farm(_talk, _offer)


func _talk(world: RefCounted, farm: Node) -> String:
	await world._stand(GroundfallCamp.stand_at("ferro"))
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames(3)
	var camp := Ground.new()._screen(world)
	if not camp or not camp.button_for(SorryBoltQuest.ID).visible:
		return "Ferro lost his own quests."
	camp.close()
	await world._frames(2)
	await world._stand(GroundfallCamp.stand_at("tamsin"))
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames(3)
	camp = Ground.new()._screen(world)
	if not camp or not camp.button_for(ID).visible:
		return "Tamsin needs her own button."
	camp.button_for("dov").pressed.emit()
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


func test_the_pole_and_the_card_stand_clear() -> String:
	return await Ground.new()._on_the_farm(_layout, _offer)


func _layout(_world: RefCounted, farm: Node) -> String:
	var camp: GroundfallCamp = farm._groundfall_camp
	var props := camp.find_child("DropPole", true, false) as Node3D
	if not props:
		return "No pole."
	var pole := props.get_node("Pole") as Node3D
	var card := props.get_node("OnTheLine/ThankYouCard") as Node3D
	if pole.visible or card.visible or not props.get_node("OnTheLine/Number").is_visible_in_tree():
		return "Only the number is there before the quest."
	for choice: String in [VoteCase.STAY, VoteCase.DOWN]:
		GameState.groundfall_state.vote.choice = choice
		camp.refresh()
		for pick: String in ["", "sheets", "all", "whose"]:
			GameState.side_state[ID].merge({"stage": "chosen" if pick else "asked", "pick": pick}, true)
			GameState.side_changed.emit()
			if not pole.is_visible_in_tree() or card.visible != (pick != "") or (pick and (card.find_children("*", "Label3D", true, false)[0] as Label3D).text != Q.line(pick)):
				return "Wrong pole or card for '%s'." % pick
		for piece: String in ["Bells", "Sheet"]:
			var mesh := pole.get_node(piece) as MeshInstance3D
			for vertex: Vector3 in mesh.mesh.get_faces():
				var point := mesh.to_global(vertex)
				var at := Vector2(point.x, point.z)
				if not GroundfallCamp.footprint().has_point(at) or DrawnPaths.on_drawn_path(at) \
						or at.distance_to(GroundfallCase.HATCH_AT) < 4.0 or at.distance_to(GroundfallCamp.stand_at("tamsin")) < 2.0 \
						or (point.y < 4.0 and at.distance_to(GroundfallCamp.POD_AT) < 1.8):
					return "The pole crowds the camp at %s." % at
	return ""


func test_the_page_fits_and_plays() -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var held := [root.size, root.content_scale_size, Input.emulate_mouse_from_touch]
	Input.emulate_mouse_from_touch = true
	var why: String = await Ground.new()._on_the_farm(_pages, _offer)
	root.size = held[0]
	root.content_scale_size = held[1]
	Input.emulate_mouse_from_touch = held[2]
	return why


## Every page with its longest hint: stage, value, found, pick.
static func samples() -> Array:
	var right: int = Q.right_scoops()
	return [["", 0.0, 0, ""], ["asked", 0.0, 0, ""], ["bells", 0.0, 0, ""], ["bells", 0.0, Q.DROPPED, ""],
		["bells", 0.0, Q.DROPPED | Q.SLIP_WHOLE | Q.SLIP_FIRST, ""], ["beans", 5.0, 0, ""], ["beans", right, Q.DROPPED, ""],
		["beans", right + 2.0, Q.DROPPED | Q.SLIP_SAME, ""], ["count", 90.0, Q.DROPPED | Q.SLIP_COUNT, ""],
		["told", 0.0, Q.DROPPED, ""], ["chosen", 0.0, Q.DROPPED, "sheets"], ["chosen", 0.0, Q.DROPPED, "all"], ["chosen", 0.0, Q.DROPPED, "whose"]]


func _pages(world: RefCounted, farm: Node) -> String:
	var root: Window = world._tree().root
	await world._stand(GroundfallCamp.stand_at("tamsin"))
	var mouse := preload("res://tests/test_side_card_ui.gd").new()
	mouse.root = root
	var touch := preload("res://tests/test_press_once.gd").new()
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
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
			if drawing.get_script() != preload("res://scripts/ui/drop_section.gd") or page._scroll.get_v_scroll_bar().visible:
				return "The pole and the words need to fit together at %s, %s." % [size, sample]
			var why: String = await Fit.new()._fits(page, false)
			if why != "":
				return "%s %s: %s" % [size, sample, why]
		GameState.side_state[ID].merge({"stage": "bells", "value": 0.0, "found": Q.DROPPED, "pick": ""}, true)
		GameState.side_changed.emit()
		await world._frames(3)
		await _press(page, Q.line("last_two"), size, mouse, touch, world)
		if page._shell.note.text != PlayerText.glue(Q.line("steady")) or page._scroll.get_v_scroll_bar().visible:
			return "The reason for the last bells needs room at %s: %s" % [size, page._shell.note.text]
		GameState.side_state[ID].merge({"stage": "beans", "value": Q.right_scoops() - 1.0, "found": 0, "pick": ""}, true)
		GameState.side_changed.emit()
		await world._frames(3)
		for caption: String in [Q.line("more"), Q.line("drop"), Q.line("same"), "1", "1", "4", SideCase.words("answer")]:
			await _press(page, caption, size, mouse, touch, world)
		if GameState.side_state[ID].stage != "told":
			return "Could not load, drop and count at %s: %s" % [size, GameState.side_state[ID]]
		page.free()
	return ""


func _press(page: SideCardUI, caption: String, size: Vector2i, mouse: RefCounted, touch: RefCounted, world: RefCounted) -> void:
	page._hold_until = 0
	for stop: Control in page._stops:
		if stop is Button and stop.text == PlayerText.glue(caption):
			if size.x == 844:
				touch._tap(stop)
			else:
				mouse._click(stop)
			break
	await world._frames(4)
