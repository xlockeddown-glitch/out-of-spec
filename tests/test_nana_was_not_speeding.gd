extends RefCounted

const Q := preload("res://scripts/quest/speeding_quest.gd")
const ID := Q.ID
const Hands := preload("res://tests/test_hand_work.gd")
const Solo := preload("res://tests/test_loud_case.gd")
const Offers := Solo.Offers
const RUN := [[&"side_step", "talk", "asked"], [&"side_read", 0, "read"], [&"side_read", 1, "rolled"],
	[&"side_answer", 2.4, "turn"], [&"side_answer", 24.0, "speed"], [&"side_read", Q.DRIVE, "speed"], [&"side_choose", "card", "cleared"]]
var net := preload("res://tests/test_burrow_coop.gd").new()

func test_tape_and_dial() -> String:
	var t: Dictionary = DataManager.get_value(&"side_quests", "speedometer")
	var length_m: float = t.distance_m / t.turns
	var real: float = t.dial_kmh / t.old_m * length_m
	if [t.turns, t.distance_m, t.old_m, t.dial_kmh, t.limit_kmh] != [10.0, 24.0, 3.0, 30.0, 25.0]:
		return "The ticket, tape or plate changed."
	if length_m != 2.4 or Q.length_m() != length_m or Q.speed() != real or real != 24 or real >= t.limit_kmh:
		return "The dial should overstate Nana's speed."
	if not Q.line("tape").contains("24.0 m") or not Q.line("turn").contains("2.4 m") or not Q.line("speed").contains("24 km/h"):
		return "The page disagrees with the tape."
	return ""

func test_only_home_and_tune_are_needed() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		Offers._before_ticket(farm)
		var home: Dictionary = farm.second_state[EchoCase.KEY]
		home.home = false
		farm.side_quests()
		if ID in farm.quest_state:
			return "Offered before Nana came home."
		home.home = true
		farm.quest_state.erase(TuneQuest.ID)
		farm.side_state[TuneQuest.ID] = SideCase.EMPTY.duplicate()
		farm.side_quests()
		if ID in farm.quest_state:
			return "Offered before the tune."
		farm.quest_state.clear()
		Offers._done(farm, TuneQuest.ID)
		farm.side_quests()
		return "" if Q.offered(farm) else "Another quest held up the ticket.")

func _roll(farm: Node, who: String) -> bool:
	Offers._before_ticket(farm)
	farm.side_quests()
	farm._walkers().stand(who, ClaimPatch.ground(EchoCase.NANA_AT))
	return farm.side_step(ID, "talk").ok and farm.side_read(ID, 0).ok and farm.side_read(ID, 1).ok

func test_all_three_endings_and_inclusive_edges() -> String:
	for i: int in 3:
		var why := Solo.new()._with(func(farm: Node, who: String) -> String:
			var pick: String = Q.PICKS[i]
			if not _roll(farm, who) or not farm.side_answer(ID, [2.35, 2.4, 2.45][i]).ok \
					or not farm.side_answer(ID, [23.5, 24.0, 24.5][i]).ok or farm.side_choose(ID, pick).ok \
					or not farm.side_read(ID, Q.DRIVE).ok or QuestEngine.is_done(farm, ID):
				return "Could not reach the choice for " + pick
			var expected := [farm.credits, farm.lab_xp + 80, QuestEngine.points_of(farm, who) + 1]
			var reply: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.stage != "cleared" or row.pick != pick or reply.line != Q.line("end_" + pick) \
					or not Q.card(row).lines.has(reply.line) or not QuestEngine.is_done(farm, ID):
				return "Wrong ending for " + pick
			if farm.side_choose(ID, pick).ok or GameClock.elapsed_days != 5 or expected != [farm.credits, farm.lab_xp, QuestEngine.points_of(farm, who)]:
				return "Wrong time or payout for " + pick
			return "")
		if why != "":
			return why
	return ""

func test_each_mistake_and_retry() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _roll(farm, who):
			return "Could not roll the wheel."
		for task: Array in [["rolled", 2.4, {24.0: "whole", 2.349: "divide", 2.451: "divide"}],
				["turn", 24.0, {37.5: "reverse", 23.49: "scale", 24.51: "scale"}]]:
			for miss: float in task[2]:
				var before := GameClock.elapsed_days
				for attempt: int in 2:
					var reply: Dictionary = farm.side_answer(ID, miss)
					var row: Dictionary = farm.side_state[ID]
					if reply.ok or row.stage != task[0] or reply.line != Q.line(task[2][miss]) or not Q.card(row).lines.has(reply.line):
						return "Wrong explanation for %s." % miss
					if not is_equal_approx(GameClock.elapsed_days - before, SideCase.WRONG_DAYS):
						return "Wrong time charge for %s." % miss
			if not farm.side_answer(ID, task[1]).ok or farm.side_state[ID].found & Q.HINT:
				return "Could not retry at " + task[0]
		return "")

func test_save_with_a_hint_and_old_book() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _roll(farm, who) or farm.side_answer(ID, 24).ok:
			return "Could not save a missed turn."
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var loaded := Solo.State.new()
		loaded._set_up_farm(431)
		loaded.walkers_node = farm.walkers_node
		var why: String = loaded.farm_from_dict(saved.duplicate(true))
		if why == "":
			loaded._walkers().stand(who, ClaimPatch.ground(EchoCase.NANA_AT))
			if loaded.side_state[ID] != farm.side_state[ID] or not Q.card(loaded.side_state[ID]).lines.has(Q.line("whole")) \
					or not loaded.side_answer(ID, 2.4).ok:
				why = "Could not resume after the wrong answer."
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		saved.quests_known.erase(ID)
		if why == "":
			why = loaded.farm_from_dict(saved)
			loaded.update_quests_on_load()
			if why == "" and (loaded.side_state.get(ID) != SideCase.EMPTY or not Q.offered(loaded)):
				why = "A farm from before the ticket needs a fresh offer."
		loaded.free()
		return why)

func test_guest_needs_the_chair_for_every_action() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_ticket(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		var copy: Node = guest.commands.state
		for task: Array in RUN:
			var before: Dictionary = farm.side_state[ID].duplicate()
			var now := GameClock.elapsed_days
			net._walk(who, Vector2.ZERO)
			var away: Variant = net._ask(guest, task[0], [ID, task[1]])
			if not (away is Dictionary and not away.ok):
				return "Worked from home at " + task[2]
			net._walk(who, EchoCase.NANA_AT)
			farm._in_transit[who] = [ZonePresence.DOME, 0]
			var moving: Dictionary = farm.call(task[0], ID, task[1], who)
			farm._in_transit.erase(who)
			farm._campers[who] = true
			farm._beds().in_bed.append(who)
			var asleep: Dictionary = farm.call(task[0], ID, task[1], who)
			farm._campers.erase(who)
			farm._beds().in_bed.erase(who)
			if moving.ok or asleep.ok or before != farm.side_state[ID] or now != GameClock.elapsed_days:
				return "Travel or sleep let a command through at " + task[2]
			var reply: Variant = net._ask(guest, task[0], [ID, task[1]])
			var row: Dictionary = farm.side_state[ID]
			if not (reply is Dictionary and reply.ok) or row.stage != task[2] or row.by != who \
					or (task[0] == &"side_answer" and row.value != task[1]):
				return "Host missed the guest at %s: %s" % [task[2], reply]
			if not net._both(func() -> bool: return copy.side_state[ID] == row):
				return "Guest missed " + task[2]
		return "" if QuestEngine.is_done(copy, ID) and copy.side_state[ID].pick == "card" else "Lost the choice.")

var ui := preload("res://tests/test_flag_rope_scene.gd").new()
var guide := preload("res://tests/test_quest_guide.gd").new()

func _at_ship(scene: Node) -> void:
	Offers._before_ticket(GameState)
	GameState.zones_unlocked.append(PolarDepth.ZONE)
	GameState.side_quests()
	GameState.second_changed.emit()
	await guide._walk_to(scene, EchoCase.NANA_AT + Vector2(0, 1.2))
	await guide._settle()

func test_nanas_other_conversations_in_either_order() -> String:
	for ticket_first: bool in [false, true]:
		var why := await guide._on_farm(func(scene: Node, _guide: QuestGuide) -> String:
			await _at_ship(scene)
			QuestPin.pin(Q.ID if ticket_first else FlagRopeQuest.ID)
			if scene.verb_target().get("echo") != "talk":
				return "No prompt at Nana."
			await ui._press_interact()
			var page := ui._card(scene)
			var chat := Q.line("chat") if ticket_first else FlagRopeQuest.line("chat")
			if page == null or not await ui._press(page, chat):
				return "Could not reach today's conversation."
			var talk: Node = scene.get_tree().get_first_node_in_group(ConversationUI.GROUP)
			if talk == null or not Array(scene._hud._log_lines).slice(-3).has(EchoCase.said_today(GameClock.get_day_index())):
				return "Lost Nana's daily words."
			talk.free()
			await ui._settle()
			await ui._press_interact()
			var take := FlagRopeQuest.line("take")
			var ask := Q.line("ask")
			var path := [ask, Q.line("rope"), take] if ticket_first else [take, Q.line("ticket"), ask]
			for text: String in path:
				page = ui._card(scene)
				if page == null or not await ui._press(page, text):
					return "Missing button " + text
			if GameState.side_state[ID].stage != "asked" or GameState.side_state[FlagRopeQuest.ID].stage != "asked":
				return "One request displaced the other."
			ui._card(scene).free()
			await ui._settle()
			await ui._press_interact()
			page = ui._card(scene)
			if page == null or page.quest != ID or not await ui._press(page, Q.line("rope")) \
					or not ui._card(scene)._said.has(PlayerText.glue(FlagRopeQuest.line("go"))):
				return "Lost the rope directions after starting both."
			return "")
		if why != "":
			return why
	return ""

func test_keypad_and_messages_at_both_sizes() -> String:
	var root := ui._tree.root
	var held := [root.size, root.content_scale_size, root.content_scale_aspect, Input.emulate_mouse_from_touch]
	Input.emulate_mouse_from_touch = true
	var pointer := preload("res://tests/test_gem_orders_ui.gd").new()
	var keys := preload("res://tests/test_side_card_ui.gd").new()
	keys.root = root
	var why := await guide._on_farm(func(scene: Node, _guide: QuestGuide) -> String:
		await _at_ship(scene)
		QuestPin.pin(ID)
		await ui._press_interact()
		var page := ui._card(scene)
		for key: String in ["ask", "inspect", "roll"]:
			if page == null or (await Hands.finish(page) != "" if key == "roll" else not await ui._press(page, Q.line(key))):
				return "Stopped before the keypad at " + key
		for sz: Vector2i in [Vector2i(844, 390), Vector2i(1280, 720)]:
			root.size = sz
			GameSettings.fill(root)
			await ui._settle()
			for task: Array in [[24.0, 2.4], [37.5, 24.0]]:
				page._number.text = str(task[0])
				await ui._press(page, SideCase.words("answer"))
				var row: Dictionary = GameState.side_state[ID]
				if not page._said.has(PlayerText.glue(Q.hint(row.stage, task[0]))):
					return "The miss was not explained."
				page._shell.note.text = SideCase.words("number")
				GameState.side_state[FlagRopeQuest.ID].stage = "asked"
				GameState.side_changed.emit()
				await ui._settle()
				if page._shell.note.text != SideCase.words("number") or page._number.text != str(task[0]):
					return "Rope news cleared the message or draft."
				var scale := root.get_screen_transform().get_scale().y
				if page._scroll.get_v_scroll_bar().visible or not root.get_visible_rect().encloses(page._shell.panel.get_global_rect()):
					return "The hint or keys do not fit at %s." % sz
				for stop: Control in page._stops:
					if minf(stop.size.x, stop.size.y) * stop.get_global_transform().get_scale().y * scale < 47.99:
						return "Small key at %s." % sz
				var device := "touch" if row.stage == "rolled" else "mouse"
				var digits := ["2", ".", "4"] if row.stage == "rolled" else ["2", "4"]
				for caption: String in [SideCase.words("clear")] + digits:
					if not await pointer._activate(root, ui._key(page, caption), device):
						return "Missing " + caption
				if page._number.text != str(task[1]).trim_suffix(".0"):
					return "Wrong entry with " + device
				var pad := device == "touch"
				page._hold_until = 0
				var submit := ui._key(page, SideCase.words("answer"))
				for step: int in page._stops.size():
					if root.gui_get_focus_owner() == submit:
						break
					keys._press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN if pad else -1)
				keys._press(KEY_ENTER, JOY_BUTTON_A if pad else -1)
				await ui._settle()
			if GameState.side_state[ID].stage != "speed":
				return "The keypad did not reach Ballast."
			GameState.side_state[ID].stage = "rolled"
			GameState.side_changed.emit()
		page.free()
		return "The card kept the controls." if RoverController.input_blocked else "")
	root.size = held[0]
	root.content_scale_size = held[1]
	root.content_scale_aspect = held[2]
	Input.emulate_mouse_from_touch = held[3]
	return why

func test_parking_and_what_stays() -> String:
	return await guide._on_farm(func(scene: Node, _guide: QuestGuide) -> String:
		await _at_ship(scene)
		var car: Node = scene.find_child("NanaRover", true, false)
		if car == null or not car.is_visible_in_tree() or not car.find_children("*", "CollisionObject3D", true, false).is_empty():
			return "The rover is missing or blocks the path."
		# This ship has one fixed footprint across seeds, including both family endings.
		var box := preload("res://tests/test_somewhere_case.gd")._flat(car.get_node("Parked"))
		if not QuillShip.footprint().encloses(box):
			return "Parked off reserved ground: %s" % box
		for at: Vector2 in [SecondCase.LANDING, EchoCase.NANA_AT, NanaCase.RADIO_AT, LiarCase.BOARD_AT,
				SomewhereCase.KEEP_AT, StarCase.SHIP_STAND, PingCase.CASE_AT, SecondCase.spot("ondine"),
				SecondCase.spot("pim"), SecondCase.spot("ballast")]:
			if box.grow(EchoCase.REACH_M).has_point(at):
				return "Parked too close to %s." % at
		for pick: String in Q.PICKS:
			GameState.side_state[ID].merge({"stage": "cleared", "pick": pick}, true)
			GameState.side_changed.emit()
			for other: String in Q.PICKS:
				if car.get("_" + other).is_visible_in_tree() != (pick == other):
					return "Wrong keepsake for " + pick
		return "")

func test_no_skipping_the_readings() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		Offers._before_ticket(farm)
		farm.side_quests()
		farm._walkers().stand(who, ClaimPatch.ground(EchoCase.NANA_AT))
		for i: int in RUN.size() - 1:
			var before: Dictionary = farm.side_state[ID].duplicate()
			for later: Array in RUN.slice(i + 1):
				if later[0] == &"side_answer" and RUN[i][0] == later[0]:
					continue
				if farm.call(later[0], ID, later[1]).ok or farm.side_state[ID] != before or GameClock.elapsed_days != 5:
					return "Skipped ahead from " + before.stage
			if not farm.call(RUN[i][0], ID, RUN[i][1]).ok:
				return "Stuck at " + before.stage
		return "")

## Each page on a phone and a computer, using one device from start to end.
func test_pages_fit_and_answer_every_device() -> String:
	var root := ui._tree.root
	var held := [root.size, root.content_scale_size, root.content_scale_aspect, Input.emulate_mouse_from_touch]
	var away := GameSettings.put_away()
	var pointer := preload("res://tests/test_gem_orders_ui.gd").new()
	var why := ""
	for run: Array in [["touch", Vector2i(844, 390), "dial"], ["controller", Vector2i(844, 390), "card"], ["keyboard", Vector2i(1280, 720), "frame"]]:
		Input.emulate_mouse_from_touch = true
		why = await guide._on_farm(func(scene: Node, _guide: QuestGuide) -> String:
			await _at_ship(scene)
			root.size = run[1]
			GameSettings.fill(root)
			# On a phone this page takes the whole width, over the field phone.
			if GameSettings.put_away() != (run[1].y < 400):
				GameSettings.toggle_phone()
			QuestPin.pin("")
			await ui._settle()
			await ui._press_interact()
			var page := ui._card(scene)
			if page == null or page.quest != FlagRopeQuest.ID:
				return "The rope should come first when nothing is pinned."
			for key: String in ["ticket", "ask", "inspect", "roll", "drive", run[2], "chat"]:
				if key == "drive":
					GameState.side_state[ID].stage = "speed"
					GameState.side_changed.emit()
					await ui._settle()
				var fits := ui._page_fits(page, key, run[1].y < 400)
				if fits != "":
					return fits
				if key in ["roll", "drive"]:
					var worked := await Hands.finish(page)
					if worked != "":
						return worked
					continue
				page._hold_until = 0
				var button: Button = ui._key(page, Q.line(key))
				# Right steps through every button on the page in turn.
				for hop: int in page._stops.size():
					if run[0] == "touch" or root.gui_get_focus_owner() == button:
						break
					pointer._send(root, KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT, run[0])
					await pointer._wait(1)
				if not await pointer._activate(root, button, run[0]):
					return "Could not press " + key
				await ui._settle()
				page = ui._card(scene)
				if key != "chat" and (page == null or page.quest != ID):
					return "Lost the ticket after " + key
			if GameState.side_state[ID].pick != run[2]:
				return "The ending was not kept."
			if page != null or scene.get_tree().get_first_node_in_group(ConversationUI.GROUP) == null:
				return "Chat did not open Nana's daily talk."
			return "")
		if why != "":
			why = "%s at %s: %s" % [run[0], run[1], why]
			break
	root.size = held[0]
	root.content_scale_size = held[1]
	root.content_scale_aspect = held[2]
	Input.emulate_mouse_from_touch = held[3]
	if GameSettings.put_away() != away:
		GameSettings.toggle_phone()
	return why
