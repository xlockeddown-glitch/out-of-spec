extends RefCounted

const ID := RulerQuest.ID
const HOST := GameState.HOST_PLAYER_ID
const Offers := preload("res://tests/test_load_offers.gd")
const Hands := preload("res://tests/test_hand_work.gd")
const Clock := preload("res://tests/test_frostline_clock.gd")
var keys := Clock.new()
var net := preload("res://tests/test_burrow_coop.gd").new()

func test_measures() -> String:
	var d := RulerQuest.tune()
	var times := 1 + int(d.whole)
	var short_cm: float = d.length_cm - d.worn_mm / 10.0
	var shown: float = d.whole * d.length_cm + d.last_cm
	var height: float = short_cm * d.whole + d.last_cm - d.worn_mm / 10.0
	if d.worn_mm != 3 or times != 6 or short_cm != 29.7 or shown != 165 or d.last_cm != 15 or d.tape_cm != 163.2 \
			or not is_equal_approx(height, d.tape_cm) or RulerQuest.count() != times or RulerQuest.shown_cm() != shown \
			or RulerQuest.excess_mm() != d.worn_mm * times or RulerQuest.height_cm() != d.tape_cm:
		return "The ruler and tape disagree."
	return "" if "165.0 cm" in RulerQuest.line("asked") and "163.2 cm" in RulerQuest.line("height") else "Check the readings."

func test_only_birthday_and_hatch_needed() -> String:
	return keys._solo(func(farm: Node) -> String:
		farm.quest_state.erase(ID)
		farm.quest_state.erase(FrostlineClockQuest.ID)
		farm.lab_gates_kept.erase("expedition_permit")
		var sticks: Dictionary = farm.sticks_state
		farm.sticks_state = {}
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before the hatch opened."
		farm.sticks_state = sticks
		farm.quest_state.erase(BirthdayQuest.ID)
		farm.side_state[BirthdayQuest.ID] = SideCase.EMPTY.duplicate()
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before the birthday."
		Offers._before_ruler(farm)
		farm.side_quests()
		keys._home(farm, HOST)
		return "" if not farm.quest_state.has(FrostlineClockQuest.ID) and farm.side_step(ID, "talk").ok else "Needed the clock.")

func _compare(farm: Node) -> bool:
	keys._home(farm, HOST)
	return farm.side_step(ID, "talk").ok and farm.side_step(ID, "open").ok and farm.side_state[ID].stage == "looked"

## Marks every length on the wall.
func _lay(farm: Node, who: String = HOST) -> bool:
	for i: int in RulerQuest.count():
		if farm.side_state[ID].stage != "worn" or not farm.side_read(ID, i + 1, who).ok:
			return false
	return farm.side_state[ID].stage == "counted"

func test_lengths_in_order_by_either_player() -> String:
	return keys._solo(func(farm: Node) -> String:
		if not _compare(farm) or farm.side_read(ID, 1).ok or not farm.side_answer(ID, 3.0).ok:
			return "Could not find the worn end."
		for i: int in RulerQuest.count():
			var row: Dictionary = farm.side_state[ID].duplicate()
			if RulerQuest.laid(row.found) != i or farm.side_read(ID, i + 2).ok or farm.side_read(ID, 0).ok or farm.side_answer(ID, 18.0).ok:
				return "Skipped a length after %d." % i
			if i > 0 and (not farm.side_read(ID, i).ok or farm.side_state[ID] != row):
				return "A friend's late press should change nothing."
			var reply: Dictionary = farm.side_read(ID, i + 1)
			if not reply.ok or not ("%d of %d" % [i + 1, RulerQuest.count()]) in reply.line:
				return "Length %d: %s" % [i + 1, reply]
			if i == 2:
				var why: String = farm.farm_from_dict(Offers.new()._saved(farm))
				keys._home(farm, HOST)
				if why != "" or RulerQuest.laid(farm.side_state[ID].found) != 3:
					return "Lost the lengths on load. " + why
		return "" if farm.side_state[ID].stage == "counted" and not farm.side_read(ID, 6).ok else "Still measuring.")

func test_endings_and_limits() -> String:
	for i: int in 3:
		var why := keys._solo(func(farm: Node) -> String:
			var pick: String = ["ten", "hang", "give"][i]
			var before := [farm.lab_xp, farm.credits, farm.quest_point_total(HOST), GameClock.elapsed_days]
			if not _compare(farm) or not farm.side_answer(ID, 2.5 + i * 0.5).ok or not _lay(farm) or not farm.side_answer(ID, 17.5 + i * 0.5).ok \
					or not farm.side_answer(ID, [163.1, 163.2, 163.3][i]).ok:
				return "Stopped before " + pick
			var reply: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.stage != "kept" or row.pick != pick or reply.line != RulerQuest.line("end_" + pick) \
					or RulerQuest.card(row).lines != [reply.line] or not QuestEngine.is_done(farm, ID) or farm.side_choose(ID, pick).ok:
				return "Wrong ending for " + pick
			return "" if [farm.lab_xp - 80, farm.credits, farm.quest_point_total(HOST) - 1, GameClock.elapsed_days] == before else "Wrong pay.")
		if why != "":
			return why
	return ""

func test_mistakes_and_retries() -> String:
	return keys._solo(func(farm: Node) -> String:
		if not _compare(farm):
			return "No comparison."
		for question: Array in [[3.0, {2.49: "spaces", 3.51: "spaces", 7.0: "spaces"}], [18.0, {3.0: "once", 17.49: "multiply", 18.51: "multiply"}],
				[163.2, {166.8: "added", 163.09: "convert", 163.31: "convert"}]]:
			for value: float in question[1]:
				var time := GameClock.elapsed_days
				var reply: Dictionary = farm.side_answer(ID, value)
				var hint := RulerQuest.line(question[1][value])
				if reply.ok or reply.line != hint or hint not in RulerQuest.card(farm.side_state[ID]).lines \
						or farm.side_answer(ID, value).ok or not is_equal_approx(GameClock.elapsed_days - time, SideCase.WRONG_DAYS):
					return "Wrong hint or cost for " + str(value)
			if not farm.side_answer(ID, question[0]).ok or farm.side_state[ID].found:
				return "The correction failed."
			if question[0] == 3.0 and not _lay(farm):
				return "Could not measure Juniper."
		return "")

## A save from before the numbers changed can hold a last wrong answer that is the right one now.
func test_a_right_answer_counts_after_the_same_number_was_wrong() -> String:
	return keys._solo(func(farm: Node) -> String:
		if not _compare(farm):
			return "No comparison."
		for right: float in [3.0, 18.0, 163.2]:
			var row: Dictionary = farm.side_state[ID]
			var stage: String = row.stage
			row.found |= RulerQuest.HINT
			row.value = right
			if not farm.side_answer(ID, right).ok or farm.side_state[ID].stage == stage:
				return "%s was refused at '%s'." % [right, stage]
			if right == 3.0 and not _lay(farm):
				return "Could not measure Juniper."
		return "")

func test_save_and_old_book() -> String:
	return keys._solo(func(farm: Node) -> String:
		if not _compare(farm) or not farm.side_answer(ID, 3.0).ok or not _lay(farm) or farm.side_answer(ID, 3.0).ok:
			return "No mistake to save."
		var save := Offers.new()._saved(farm)
		var row: Dictionary = farm.side_state[ID]
		var why: String = farm.farm_from_dict(save.duplicate(true))
		keys._home(farm, HOST)
		if why != "" or farm.side_state[ID] != row or not farm.side_answer(ID, 18.0).ok:
			return "Lost the count on load. " + why
		save.side_state.erase(ID)
		save.quest_state.erase(ID)
		save.quests_known.erase(ID)
		why = farm.farm_from_dict(save)
		return "" if why == "" and farm.side_state[ID] == SideCase.EMPTY else "Old save failed. " + why)

func test_guest_at_each_step() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_ruler(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		keys._home(farm, who)
		if farm.side_answer(ID, 3.0, who).ok or farm.side_choose(ID, "give", who).ok:
			return "Skipped ahead."
		for cmd: Array in [[&"side_step", "talk", "asked"], [&"side_step", "open", "looked"], [&"side_answer", 3.0, "worn"],
				[&"side_read", 1, "worn"], [&"side_read", 2, "worn"], [&"side_read", 3, "worn"],
				[&"side_read", 4, "worn"], [&"side_read", 5, "worn"], [&"side_read", 6, "counted"],
				[&"side_answer", 18.0, "sum"], [&"side_answer", 163.2, "height"], [&"side_choose", "give", "kept"]]:
			var before: Dictionary = farm.side_state[ID].duplicate()
			farm._walkers().in_area.erase(who)
			var reply: Variant = net._ask(guest, cmd[0], [ID, cmd[1]])
			if not reply is Dictionary or reply.ok:
				return "Answered from home at " + cmd[2]
			keys._home(farm, who)
			farm._walkers().in_area[who].pose[0] += 6
			if farm.call(cmd[0], ID, cmd[1], who).ok:
				return "Answered across the room."
			keys._home(farm, who)
			farm._in_transit[who] = 1
			var traveling: Dictionary = farm.call(cmd[0], ID, cmd[1], who)
			farm._in_transit.erase(who)
			farm._campers[who] = true
			farm._beds().in_bed.append(who)
			var camping: Dictionary = farm.call(cmd[0], ID, cmd[1], who)
			farm._beds().in_bed.erase(who)
			farm._campers.erase(who)
			if traveling.ok or camping.ok or farm.side_state[ID] != before:
				return "Worked while traveling or camping."
			reply = net._ask(guest, cmd[0], [ID, cmd[1]])
			if not reply is Dictionary or not reply.ok or farm.side_state[ID].stage != cmd[2] or farm.side_state[ID].by != who:
				return "Guest failed at %s with %s" % [cmd[2], reply]
			net._host_sync.send_farm()
			if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == farm.side_state[ID]):
				return "Guest lost the new stage."
		return "" if QuestEngine.is_done(guest.commands.state, ID) else "Guest missed the ending.")

func test_wendell_offers_both_in_either_order() -> String:
	var yard := Clock.Yard.new()
	var saved := SaveGame.snapshot()
	var root := yard._tree().root
	var held := [root.size, root.content_scale_size, root.content_scale_aspect, Controls.last_device, GameState.player_places.duplicate(true)]
	var why := await yard._held(func() -> String:
		for first: bool in [true, false]:
			root.size = Vector2i(844, 390) if first else Vector2i(1280, 720)
			GameSettings.fill(root)
			GameClock.elapsed_days = 5.25
			GameState.side_state = SideCase.clean()
			GameState.quest_state.erase(ID)
			GameState.quest_state.erase(FrostlineClockQuest.ID)
			Offers._before_frostline(GameState)
			GameState.side_quests()
			var scene := yard._scene(BShift.ID, BShift.CELLS.wendell)
			keys._home(GameState, HOST)
			await keys._physics()
			var issue := await _visit(scene, first)
			scene.free()
			CoopWalkers.forget()
			if issue != "":
				return issue
		return "")
	root.size = held[0]
	root.content_scale_size = held[1]
	root.content_scale_aspect = held[2]
	Controls.last_device = held[3]
	GameState.player_places = held[4]
	return why + SaveGame.restore(saved)

func test_starting_after_the_party() -> String:
	var yard := Clock.Yard.new()
	var saved := SaveGame.snapshot()
	var held := [GameClock.morning_waits, Controls.last_device, GameState.player_places.duplicate(true)]
	var why := await yard._held(func() -> String:
		GameClock.elapsed_days = 5.25
		GameClock.morning_waits = true
		GameState.side_state = SideCase.clean()
		for id: String in [ID, FrostlineClockQuest.ID, BirthdayQuest.ID]:
			GameState.quest_state.erase(id)
		Offers._before_birthday(GameState)
		if not GameState.lab_gates_kept.has("expedition_permit"):
			GameState.lab_gates_kept.append("expedition_permit")
		GameState.side_quests()
		GameState.side_state[BirthdayQuest.ID].merge({"stage": "gathered", "found": 511}, true)
		GameState._set_place(HOST, "", 0)
		var bridge := SticksBridge.build()
		yard._tree().root.add_child(bridge)
		var scene := yard._scene(BShift.ID, BShift.CELLS.juniper)
		var issue := await _after_party(scene, bridge)
		scene.free()
		bridge.free()
		return issue)
	GameClock.morning_waits = held[0]
	Controls.last_device = held[1]
	GameState.player_places = held[2]
	return why + SaveGame.restore(saved)

## Puts the player beside someone they can see, as the host would hear of it.
func _beside(scene: WalkAreaScene, figure: Node3D) -> void:
	var at := figure.position
	scene.walker.position = at
	CoopWalkers.enter_area(HOST, BShift.ID, [at.x, at.y, at.z, 0.0, 0.0])
	await keys._physics()

func _after_party(scene: WalkAreaScene, bridge: SticksBridge) -> String:
	var room := scene.find_child("BShiftRoom", true, false) as BShiftRoom
	var problems: Array[String] = []
	await _beside(scene, room._people.juniper)
	if not GameState.side_step(BirthdayQuest.ID, "serve").ok or not GameState.quest_state.has(ID):
		return "No party, or no offer after it."
	GameClock.elapsed_days += 0.01
	await _beside(scene, room._people.wendell)
	scene.use_nearest()
	await keys._frames()
	var usual := scene.get_tree().get_first_node_in_group(SticksUI.GROUP) as SticksUI
	if keys._page(scene) != null or usual == null or usual._said.text != PlayerText.glue(SticksCase.line("birthday/wendell")):
		problems.append("On the party day, Wendell should talk about the party.")
	if usual:
		usual.free()
	if keys._page(scene):
		keys._page(scene).free()
	if GameState.side_step(ID, "talk").ok or RulerQuest.open(scene) or FrostlineClockQuest.open_home(scene):
		problems.append("A quest started during the party.")
	if BridgeCase.talk(GameState, GameClock.get_day_index()) != BirthdayQuest.D.line("bridge_note") or bridge._people.aggie.visible:
		problems.append("The party left someone at the bridge.")
	for when: String in ["next day", "rung"]:
		if when == "next day":
			GameClock.elapsed_days += 1
			GameClock.guest_time_shown.emit()  # A guest's bridge hears of the new day only this way.
			if not bridge._people.aggie.visible:
				problems.append("On a guest's screen, Aggie did not come back up.")
		else:
			GameClock.elapsed_days += BirthdayQuest.CALL
			BirthdayQuest.dawn(GameState, GameClock.get_day_index())
		var birthday: String = GameState.side_state[BirthdayQuest.ID].stage
		if birthday != ("party" if when == "next day" else "rung"):
			return "The birthday was at %s on %s." % [birthday, when]
		room._process(0)
		for id: String in [ID, FrostlineClockQuest.ID]:
			GameState.side_state[id] = SideCase.EMPTY.duplicate()
		GameState.side_changed.emit()
		for who: String in ["wendell", "juniper"]:
			if not room._people[who].visible or not room._people[who].position.is_equal_approx(room._spot(who)):
				problems.append("%s is still at the party on %s." % [who, when])
			if SticksCase.page(GameState, who, GameClock.get_day_index()).said != SticksCase.line("birthday/" + who):
				problems.append("%s forgot signing out on %s." % [who, when])
			if bridge._people[who].visible:
				problems.append("%s was in two places on %s." % [who, when])
		if room._people.aggie.visible or not bridge._people.aggie.visible:
			problems.append("Aggie should be at the bridge on " + when)
		for later: int in 4:
			var said := BridgeCase.talk(GameState, GameClock.get_day_index() + later)
			if not said.begins_with(RulerQuest.line("away") + "\nAGGIE: ") or said.count("\n") != 1:
				problems.append("On %s the bridge says: %s" % [when, said])
		await _beside(scene, room._people.wendell)
		scene.use_nearest()
		await keys._frames()
		for label: String in [FrostlineClockQuest.line("ask"), RulerQuest.line("ruler"), RulerQuest.line("ask")]:
			var page := keys._page(scene)
			if page == null:
				return "\n".join(problems) + " No page for %s on %s." % [label, when]
			var why := await keys._use_button(page, label, "keys")
			if why != "":
				return "\n".join(problems) + why
		keys._page(scene).free()
		for id: String in [ID, FrostlineClockQuest.ID]:
			if GameState.side_state[id].stage != "asked":
				problems.append("The host refused %s on %s." % [id, when])
	return "\n".join(problems) if not problems.is_empty() else _endings_in_room(room, bridge)

func _endings_in_room(room: BShiftRoom, bridge: SticksBridge) -> String:
	var open_quest: Variant = GameState.quest_state[ID].duplicate(true)
	var locker: Label3D
	Offers._done(GameState, BirdWallQuest.ID)  # Juniper's next quest would keep them both below.
	for sign: Node in room.get_children():
		if sign is Label3D and sign.text == SticksCase.line("sign_juniper"):
			locker = sign
	for pick: String in RulerQuest.PICKS:
		GameState.quest_state[ID] = open_quest.duplicate(true)
		GameState.side_state[ID].merge({"stage": "height", "pick": ""}, true)
		GameState.side_changed.emit()
		if room._ruler.visible or bridge._people.wendell.visible:
			return "The ending showed before the choice."
		if not GameState.side_choose(ID, pick).ok:
			return "The host refused " + pick
		if not room._ruler.visible or not room._correction.visible or room._card.visible != (pick == "hang") \
				or room._ruler.get_node("Start").visible != (pick == "ten"):
			return "The room shows the wrong ending for " + pick
		if (absf(room._ruler.position.x - locker.position.x) < BShiftRoom.LOCKER_M / 2) != (pick == "give"):
			return "The ruler is in the wrong place for " + pick
		for who: String in ["wendell", "juniper"]:
			if room._people[who].visible or not bridge._people[who].visible:
				return "%s did not go back up after %s." % [who, pick]
		var day := GameClock.get_day_index()
		for later: int in 4:
			if BridgeCase.talk(GameState, day + later) != BridgeCase.after_line(GameState, day + later) \
					or not ["AGGIE: ", "WENDELL: ", "JUNIPER: "].all(func(who: String) -> bool: return BridgeCase.talk(GameState, day + later).count(who) == 1):
				return "The daily lines did not come back after " + pick
	return ""

func _visit(scene: WalkAreaScene, ruler_first: bool) -> String:
	var room := scene.find_child("BShiftRoom", true, false) as BShiftRoom
	if not room._people.wendell.visible or not room._people.juniper.visible:
		return "The birthday wall has no visitors."
	scene.use_nearest()
	await keys._frames()
	var labels := [RulerQuest.line("ruler"), RulerQuest.line("ask"), RulerQuest.line("clock")]
	var clock := FrostlineClockQuest.line("ask")
	if ruler_first:
		labels.append(clock)
		labels.append(RulerQuest.line("ruler"))
	else:
		labels.push_front(clock)
		labels.append(RulerQuest.line("ruler"))
	labels.append(FrostlineClockQuest.line("older"))
	for i: int in labels.size():
		var page := keys._page(scene)
		if page == null:
			return "No page for " + labels[i]
		var why := await keys._fits(page)
		if why == "":
			why = await keys._use_button(page, labels[i], ["pad", "mouse", "keys"][i % 3])
		if why != "":
			return why
	var usual := scene.get_tree().get_first_node_in_group(SticksUI.GROUP) as SticksUI
	if usual == null or usual.station != "wendell" or not RoverController.input_blocked:
		return "Wendell's usual page was lost."
	if usual._said.text != PlayerText.glue(SticksCase.line("birthday/wendell")):
		return "Wendell should have his words from after he signed out."
	usual.free()
	if RoverController.input_blocked or GameState.side_state[ID].stage != "asked" or GameState.side_state[FrostlineClockQuest.ID].stage != "asked":
		return "Starting one quest lost the other or held the controls."
	GameState.side_state[FrostlineClockQuest.ID].stage = "trip"
	scene.use_nearest()
	await keys._frames()
	var page := keys._page(scene) as RulerQuest.Page
	if not page:
		return "The clock trip hid the ruler."
	var answer := SideCase.words("answer")
	var clear := SideCase.words("clear")
	var buttons := [RulerQuest.line("compare"), "5", answer, clear, "3", answer, "lay", "lay", "lay", "lay", "lay", "lay", "3", answer, clear, "1", "8", answer,
		"0", answer, clear, "1", "6", "3", ".", "2", answer, RulerQuest.line("hang")]
	for i: int in buttons.size():
		if page._scroll.get_v_scroll_bar().visible:
			return "The page scrolls before " + buttons[i]
		if buttons[i] in [clear, "lay"] or i == 0 or i == buttons.size() - 1:
			var why := await keys._fits(page)
			if why != "":
				return why
		if buttons[i] == clear:
			page._shell.note.text = "Still here."
			GameState.side_changed.emit()
			if page._shell.note.text != "Still here." or page._number.text == "":
				return "Other news cleared the message or draft."
		if page.comparison.visible:
			var art := page.comparison
			if not is_equal_approx(art.tick(10, true), art.tick(7, false)):
				return "The first centimeter should line up with seven millimeters."
		if i == 0 and ruler_first:
			page._hold_until = 0
			for down: bool in [true, false]:
				var touch := InputEventScreenTouch.new()
				touch.position = page.get_viewport().get_screen_transform() * page._actions.get_child(-1).get_global_rect().get_center()
				touch.pressed = down
				Input.parse_input_event(touch)
				await keys._frames()
			if not page.comparison.visible:
				return "Touch did not open the comparison."
			continue
		if buttons[i] == "lay":
			var laid := await Hands.finish(page)
			if laid != "":
				return laid
			continue
		var issue := await keys._use_button(page, buttons[i], ["keys", "mouse", "pad"][i % 3])
		if issue != "":
			return issue
	if not room._correction.visible or not room._ruler.visible or not room._card.visible or GameState.side_state[ID].pick != "hang":
		return "Missing new mark, card or ruler."
	page.free()
	return "Close left the controls held." if RoverController.input_blocked else ""
