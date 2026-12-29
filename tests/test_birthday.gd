extends RefCounted

const Q := preload("res://scripts/quest/birthday_quest.gd")
const D := preload("res://scripts/world/deep_lockers.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const ID: String = Q.ID
const HOST: String = GameState.HOST_PLAYER_ID
var solo := preload("res://tests/test_barrel_case.gd").new()
var yard := preload("res://tests/test_maybe_yard.gd").new()

static func stand(walkers: Node, key: String, who: String = HOST) -> void:
	var here: bool = BShift.CELLS.has(key)
	var area: WalkArea = WalkArea.get_area(BShift.ID if here else D.ID)
	var at: Vector3 = area.cell_to_world(BShift.CELLS[key] if here else D.CELLS[key])
	walkers.enter_area(who, area.id, [at.x, at.y, at.z, 0.0, 0.0])

func test_the_earth_sum() -> String:
	if absf(Q.BELL - 1.02749) > 0.000005 or Q.DAYS != 9007 or Q.EXTRA != 241 or Q.CALL != 121:
		return "A longer day must make her older."
	for value: float in [237.99, 238, 244, 244.01]:
		if Q.new().judge(GameState, {}, value).right != (value in [238.0, 244.0]):
			return "Wrong boundary at %s." % value
	return ""

func test_every_slip_costs_an_hour_and_survives_a_load() -> String:
	return solo._with_farm(func(farm: Node, walkers: Node) -> String:
		Offers._before_birthday(farm)
		farm.side_quests()
		farm.side_state[ID].merge({"stage": "asked", "found": 7}, true)
		stand(walkers, "book")
		for slip: Array in [[230, "divide"], [237.9, "divide"], [8528, "divide"], [8534, "divide"], [9004, "total"], [9010, "total"], [0, "zero"], [12, "compare"]]:
			Q._last_ms = -1000
			var before: float = GameClock.elapsed_days
			var answer: Dictionary = farm.side_answer(ID, slip[0])
			var again: Dictionary = farm.side_answer(ID, 241)
			if answer.ok or not answer.line.contains(D.line(slip[1])) or absf(GameClock.elapsed_days - before - 1.0 / 24) > 1e-9 or again.ok or again.line != D.line("together"):
				return "Slip %s: %s then %s" % [slip, answer, again]
			var copy: Node = Offers.new()._farm()
			var why: String = copy.farm_from_dict(Offers.new()._saved(farm))
			var page: Dictionary = Q.card(copy.side_state[ID], "book")
			copy.free()
			if why != "" or D.line(slip[1]) not in page.lines:
				return "Lost %s: %s" % [slip, why]
		if Q._last_farm != farm.get_instance_id() or farm.farm_from_dict(Offers.new()._saved(farm)) != "":
			return "Missing last answer or failed reload."
		if Q._last_farm != 0 or Q._last_ms != 0:
			return "The birthday answer survived a reload."
		stand(walkers, "book")
		return "" if farm.side_answer(ID, 241).ok else "A fresh answer was blocked.")

func test_from_offer_to_party() -> String:
	return solo._with_farm(func(farm: Node, walkers: Node) -> String:
		stand(walkers, "wendell")
		farm.side_quests()
		if farm.quest_state.has(ID) or farm.side_step(ID, "talk").ok:
			return "Early invitation."
		Offers._before_birthday(farm)
		farm.side_quests()
		if ID not in farm.quest_state or not farm.side_step(ID, "talk").ok:
			return "Missing invitation."
		for who: String in SticksCase.PEOPLE:
			var line: String = SticksCase.line("birthday/" + who)
			if line == "" or SticksCase.page(farm, who, 3).said != line:
				return "After signing out, %s should have a visitor's line." % who
			if "'" in line:
				return "%s has a straight apostrophe in the birthday visit." % who
		var before: float = GameClock.elapsed_days
		var xp: int = farm.lab_xp
		var cr: int = farm.credits
		stand(walkers, "book")
		if farm.side_answer(ID, 241).line != D.line("stamps") or farm.side_read(ID, 0).ok:
			return "Missing readings or wrong station."
		stand(walkers, "cards")
		if not farm.side_read(ID, 0).ok or D.line("interval") in Q.card(farm.side_state[ID], "cards").lines:
			return "The first bell gave the interval."
		if not farm.side_read(ID, 1).ok or D.line("interval") not in Q.card(farm.side_state[ID], "cards").lines:
			return "No interval."
		stand(walkers, "book")
		var clean: Dictionary = farm.side_state[ID].duplicate()
		clean.found = 7
		var page: Dictionary = Q.card(clean, "book")
		if D.line("question") not in page.lines or D.line("compare") in page.lines:
			return "A hint before the first miss."
		if farm.side_answer(ID, 241).line != D.line("log") or not farm.side_read(ID, 2).ok or not farm.side_answer(ID, 241).ok:
			return "Log or sum failed."
		stand(walkers, "wendell")
		if farm.side_step(ID, "talk").line != D.line("private") or farm.side_state[ID].stage != "aged":
			return "Juniper could hear."
		stand(walkers, "book")
		if not farm.side_step(ID, "talk").ok or farm.side_read(ID, 3).ok:
			return "Door or wrong room."
		for i: int in [7, 3, 8, 6, 4, 5]:
			stand(walkers, str(i))
			var got: Dictionary = farm.side_read(ID, i)
			if not got.ok or farm.side_read(ID, i).ok or (i == 3 and got.line != "Four to go."):
				return "Parcel %d: %s" % [i, got]
		stand(walkers, "juniper")
		if farm.side_state[ID].stage != "gathered" or not farm.side_step(ID, "serve").ok or farm.side_step(ID, "serve").ok or not QuestEngine.is_done(farm, ID):
			return "Party should pay once without the chart."
		return "" if farm.credits == cr and farm.lab_xp == xp + 90 and GameClock.elapsed_days == before else "Wrong cost or reward.")

func test_one_of_each_person() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var result: String = await yard._held(func() -> String:
		Offers._before_birthday(GameState)
		GameState.quest_state.erase(ID)
		GameState.side_state = SideCase.clean()
		var bridge: SticksBridge = SticksBridge.build()
		yard._tree().root.add_child(bridge)
		var scene: WalkAreaScene = yard._scene(BShift.ID)
		var room := scene.find_child("BShiftRoom", true, false) as BShiftRoom
		var why: String = ""
		for stage: String in ["before", "", "asked", "aged", "told", "gathered", "party", "tomorrow", "rung"]:
			if stage == "":
				GameState.side_quests()
			elif stage == "tomorrow":
				GameClock.elapsed_days += 1
				GameClock.guest_time_shown.emit()
				room._process(0)
			elif stage != "before":
				GameState.side_state[ID].stage = stage
				GameState.side_state[ID].wait_until = GameClock.get_day_index() + 121.0
				GameState.side_changed.emit()
			if room._flags.visible != (stage not in ["before", ""]) or room._kept.visible != (stage in ["party", "tomorrow", "rung"]):
				why = "Lost the decorations at " + stage
			if stage == "party":
				GameState.phone_message.emit("Thanks.")
				if room._phone.front() != D.line("party") or room._phone.back() != "Thanks.":
					why = "The thanks cut off Juniper."
			var up: bool = stage in ["before", "tomorrow", "rung"]
			if up == (BridgeCase.talk(GameState, 20) == D.line("bridge_note")):
				why = "The bridge page speaks for nobody at '%s'." % stage
			for who: String in SticksCase.PEOPLE:
				var note: bool = SticksCase.page(GameState, who, 20).said == BridgeCase.note(GameState, who)
				scene.walker.position = room._people[who].position
				var verb: String = BridgeCase.line("verb_note") if up else SticksCase.line("stations/" + who)
				if up != bridge._people[who].visible or up == room._people[who].visible or up != note or not scene.nearest_target().hint.contains(verb):
					why = "Wrong place or hint for %s at '%s'." % [who, stage]
		scene.free()
		bridge.free()
		return why)
	return result + SaveGame.restore(held)

func test_party_saves_sleep_and_overdue_call() -> String:
	return solo._with_farm(func(_farm: Node, _walkers: Node) -> String:
		var old: Dictionary = SaveGame.snapshot().duplicate(true)
		old.farm.side_state.erase(ID)
		old.farm.quests_known.erase(ID)
		if SaveGame.restore(old) != "" or GameState.side_state[ID] != SideCase.EMPTY:
			return "Old save failed."
		Offers._before_birthday(GameState)
		GameState.side_quests()
		var offered: Dictionary = SaveGame.snapshot().duplicate(true)
		for hour: float in [6.0, 23.0 + 59.0 / 60]:
			if SaveGame.restore(offered.duplicate(true)) != "":
				return "Invitation lost."
			GameClock.elapsed_days = GameClock.elapsed_at_hour(7, hour)
			GameState.side_state[ID].merge({"stage": "gathered", "found": 511}, true)
			stand(CoopWalkers, "juniper")
			if not GameState.side_step(ID, "serve").ok:
				return "No party at %s." % hour
			var saved: Dictionary = SaveGame.snapshot().duplicate(true)
			if SaveGame.restore(saved) != "" or GameState.side_state[ID].wait_until != 128:
				return "Bad wait at %s." % hour
		CoopWalkers.forget()
		var party: Dictionary = SaveGame.snapshot().duplicate(true)
		var calls: Array[int] = []
		var hear: Callable = func(line: String) -> void:
			if line == D.line("call"):
				calls.append(GameClock.get_day_index())
		GameState.phone_message.connect(hear)
		GameClock.elapsed_days = 125.9
		GameClock.advance(0.2)
		var ok: bool = calls.is_empty() and GameState.side_state[ID].stage == "party"
		GameClock.advance(1.0)
		ok = ok and calls == [128]
		GameClock.advance(2.0)
		ok = ok and SaveGame.restore(party.duplicate(true)) == ""
		GameClock.advance(123.0)
		ok = ok and calls == [128, 128] and GameState.side_state[ID].stage == "rung"
		party.clock.elapsed_days = 150.0
		var why: String = SaveGame.restore(party)
		for i: int in 2:
			GameState.update_quests_on_load()
		GameState.phone_message.disconnect(hear)
		return "" if ok and why == "" and calls == [128, 128, 151] and GameState.side_state[ID].stage == "rung" else "Expected a single call per timeline: %s %s" % [calls, why])

func test_height_marks_do_not_count_as_a_present() -> String:
	return solo._with_farm(func(farm: Node, walkers: Node) -> String:
		Offers._before_birthday(farm)
		farm.side_quests()
		farm.side_state[ID].stage = "told"
		stand(walkers, "chart")
		var first: Dictionary = farm.side_read(ID, 9)
		return "" if first.ok and first.line == D.line("chart_note") and farm.side_read(ID, 9) == first and farm.side_state[ID].found == 512 and farm.side_state[ID].stage == "told" else "Height marks lost.")

func test_fresh_invitation_with_keys_pad_and_mouse() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var controls := preload("res://tests/test_side_card_ui.gd").new()
	controls.root = yard._tree().root
	var device: Variant = Controls.last_device
	var why: String = await yard._held(func() -> String:
		for mode: String in ["keys", "pad", "mouse"]:
			GameState.side_state = SideCase.clean()
			GameState.quest_state.erase(ID)
			Offers._before_birthday(GameState)
			GameState.side_quests()
			var scene: WalkAreaScene = yard._scene(BShift.ID, BShift.CELLS.wendell)
			stand(CoopWalkers, "wendell")
			scene.use_nearest()
			var page := scene.get_child(-1) as SideCardUI
			for frame: int in 4:
				await yard._tree().process_frame
			if not is_instance_valid(page):
				scene.free()
				return "No invitation with " + mode
			page._hold_until = 0
			if mode == "mouse":
				var button: Control = page._stops[1]
				controls._click(button)
				controls._click(button)
			else:
				controls._press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN if mode == "pad" else -1)
				for tap: int in 2:
					controls._press(KEY_ENTER, JOY_BUTTON_A if mode == "pad" else -1)
			await yard._physics()
			var ok: bool = is_instance_valid(page) and GameState.side_state[ID].stage == "asked"
			scene.free()
			if not ok:
				return "Double press lost the page with " + mode
		return "")
	Controls.last_device = device
	return why + SaveGame.restore(held)
