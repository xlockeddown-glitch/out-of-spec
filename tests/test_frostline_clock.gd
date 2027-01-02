extends RefCounted

const PhonePages := preload("res://tests/test_phone_readable.gd")
const Clock := preload("res://scripts/quest/frostline_clock_quest.gd")
const ID := Clock.ID
const HOST := GameState.HOST_PLAYER_ID
const Farm := preload("res://scripts/autoload/GameState.gd")
const Walkers := preload("res://scripts/autoload/CoopWalkers.gd")
const Offers := preload("res://tests/test_load_offers.gd")

const Yard := preload("res://tests/test_maybe_yard.gd")
const Cards := preload("res://tests/test_side_card_ui.gd")
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(844, 390)]

var net := preload("res://tests/test_burrow_coop.gd").new()


func test_numbers_from_the_log() -> String:
	var sent: int = Clock.tune("sent_h") * 60 + Clock.tune("sent_m")
	var received: int = 10 * 60 + 28
	var delay: float = float(received - sent) / 2.0
	if sent != 9 * 60 + 12 or delay != 38 or Clock.one_way() != delay or Clock.slip() != 1:
		return "The log and the one-way delay disagree."
	if Clock.received_min() != received or Clock.true_min() != received + delay or Clock.nights() != 4:
		return "The clock correction or the trip length moved."
	if Clock.facts().sent != "09:12" or Clock.facts().shown != "10:28" or Clock.facts().packed != "11:06":
		return "The displayed times disagree with the log."
	return ""


func _solo(body: Callable) -> String:
	var held: Array = [GameClock.elapsed_days, GameClock.morning_waits, FarmCommands.guest]
	GameClock.elapsed_days = 5.25
	GameClock.morning_waits = true
	FarmCommands.guest = false
	var farm := Farm.new()
	farm._set_up_farm(77)
	farm.walkers_node = Walkers.new()
	Offers._before_frostline(farm)
	farm.side_quests()
	var why: String = body.call(farm)
	farm.walkers_node.free()
	farm.free()
	GameClock.elapsed_days = held[0]
	GameClock.morning_waits = held[1]
	FarmCommands.guest = held[2]
	return why


func _home(farm: Node, who: String) -> void:
	var at: Vector3 = WalkArea.get_area(BShift.ID).cell_to_world(BShift.CELLS.wendell)
	farm.player_places.erase(who)
	farm._walkers().on_moon.erase(who)
	farm._walkers().in_area[who] = {"area": BShift.ID, "pose": [at.x, at.y, at.z, 0.0, 0.0]}


func _base(farm: Node, who: String, depth: int = 0, away: float = 0.0) -> void:
	var at: Vector3 = FrostlineClock.AT + Vector3(away, 0.0, 0.0)
	farm.player_places[who] = [Clock.ZONE, depth]
	farm._walkers().in_area.erase(who)
	farm._walkers().on_moon[who] = {"moon": CoopWalkers.moon_room(Clock.ZONE, depth),
		"pose": [at.x, at.y, at.z, 0.0, 0.0]}


func _reach_trip(farm: Node) -> bool:
	_home(farm, HOST)
	if not farm.side_step(ID, "talk").ok or farm.side_state[ID].stage != "asked":
		return false
	_base(farm, HOST)
	return farm.side_step(ID, "open").ok and farm.side_state[ID].stage == "read" \
		and farm.side_read(ID, 1).ok and farm.side_state[ID].stage == "trip"


func test_each_ending_pays_and_leaves_its_clock() -> String:
	for index: int in Clock.PICKS.size():
		var why := _solo(func(farm: Node) -> String:
			var pick: String = Clock.PICKS[index]
			var xp: int = farm.lab_xp
			var credits: int = farm.credits
			if not _reach_trip(farm) or not farm.side_answer(ID, 37.0 + index).ok \
					or farm.side_state[ID].stage != "offset" or not farm.side_answer(ID, Clock.SLOW).ok:
				return "Could not reach the choice for " + pick
			var kept: Array[String] = []
			farm.side_changed.connect(func() -> void: kept.append(FrostlineClock._pick(farm)))
			var reply: Dictionary = farm.side_choose(ID, pick)
			if not reply.ok or reply.line != Clock.line(Clock.ENDINGS[pick]).format(Clock.facts()) \
					or farm.side_state[ID].stage != pick or farm.side_state[ID].pick != pick:
				return "Wrong ending for " + pick
			if not QuestEngine.is_done(farm, ID) or farm.lab_xp != xp + 80 or farm.credits != credits \
					or int(farm.quest_points.get(HOST, {}).get(ID, 0)) != 1 or farm.side_choose(ID, pick).ok:
				return "Incorrect payment for " + pick
			var model := Node3D.new()
			FrostlineClock.show(model, kept[0] if not kept.is_empty() else "")
			var matches: bool = model.has_node("Note") and model.has_node("ClockB") == (pick == "pair")
			model.free()
			return "" if matches and GameClock.elapsed_days == 5.25 else "Wrong clock or elapsed time for " + pick)
		if why != "":
			return why
	return ""


func test_wrong_answers_explain_themselves() -> String:
	return _solo(func(farm: Node) -> String:
		if not _reach_trip(farm):
			return "Could not reach the log."
		for check: Array in [[76.0, "why_round"], [0.0, "why_zero"], [40.0, "why_gap"],
				[Clock.FAST, "why_fast"], [Clock.RIGHT, "why_right"]]:
			if check[1] == "why_fast" and not farm.side_answer(ID, 38.0).ok:
				return "Could not reach the offset."
			var stage: String = farm.side_state[ID].stage
			var hint: String = Clock.line(check[1]).format(Clock.facts())
			var reply: Dictionary = farm.side_answer(ID, check[0])
			if (check[1] == "why_right" and ("?" in hint or not "38 minutes" in hint)) \
					or reply.ok or reply.line != hint or farm.side_state[ID].stage != stage \
					or not Clock.card(farm.side_state[ID], true).lines.has(hint):
				return "Wrong hint for " + str(check[0])
		return "")


func test_wrong_place_at_each_stage() -> String:
	return _solo(func(farm: Node) -> String:
		if farm.side_step(ID, "talk").ok:
			return "Wendell answered from the farm."
		_home(farm, HOST)
		if not farm.side_step(ID, "talk").ok or farm.side_step(ID, "open").ok:
			return "The base clock opened in B Shift."
		_base(farm, HOST, 1)
		if farm.side_step(ID, "open").ok:
			return "The wrong depth counted."
		_base(farm, HOST)
		if not farm.side_step(ID, "open").ok or not farm.side_state[ID].found & Clock.CLOCK_BIT:
			return "Opening the clock should read it."
		if Clock.card(farm.side_state[ID], true).choices != {1: Clock.line("read_log")}:
			return "The clock was offered to be read a second time."
		_base(farm, HOST, 0, 50.0)
		if farm.side_read(ID, 1).ok:
			return "Read the log from out of reach."
		_base(farm, HOST)
		if not farm.side_read(ID, 1).ok:
			return "Could not read the log."
		for step: Array in [[38.0, "offset"], [Clock.SLOW, "set"]]:
			_base(farm, HOST, 0, 50.0)
			if farm.side_answer(ID, step[0]).ok:
				return "Answered from out of reach."
			_base(farm, HOST)
			if not farm.side_answer(ID, step[0]).ok or farm.side_state[ID].stage != step[1]:
				return "Could not answer at the clock."
		_base(farm, HOST, 0, 50.0)
		return "Chose from out of reach." if farm.side_choose(ID, "pair").ok else "")


func test_no_work_while_asleep_or_travelling() -> String:
	return _solo(func(farm: Node) -> String:
		_base(farm, HOST)
		if not FarStop.at(farm, HOST, Clock.ZONE, FrostlineClock.AT):
			return "Could not reach the clock."
		farm._campers[HOST] = true
		farm._beds().in_bed.append(HOST)
		var asleep: bool = FarStop.at(farm, HOST, Clock.ZONE, FrostlineClock.AT)
		farm._campers.erase(HOST)
		farm._beds().in_bed.erase(HOST)
		farm._in_transit[HOST] = 1
		var travelling: bool = FarStop.at(farm, HOST, Clock.ZONE, FrostlineClock.AT)
		farm._in_transit.erase(HOST)
		return "Worked in bed or between two places." if asleep or travelling else "")


func test_save_in_the_middle_and_load_an_old_save() -> String:
	return _solo(func(farm: Node) -> String:
		if not _reach_trip(farm) or not farm.side_answer(ID, 38.0).ok:
			return "Could not reach the offset."
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var loaded := Farm.new()
		loaded.walkers_node = Walkers.new()
		var why: String = loaded.farm_from_dict(saved.duplicate(true))
		if why == "":
			_base(loaded, HOST)
			if loaded.side_state[ID] != farm.side_state[ID] or not loaded.side_answer(ID, Clock.SLOW).ok:
				why = "Could not resume at the offset."
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		if why == "":
			why = loaded.farm_from_dict(saved)
		if why == "" and loaded.side_state[ID] != SideCase.EMPTY:
			why = "An old save did not get a clean row."
		loaded.walkers_node.free()
		loaded.free()
		return why)


func test_guest_answers_over_the_command_path() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_frostline(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		_home(farm, who)
		var reply: Variant = net._ask(guest, &"side_step", [ID, "talk"])
		if not reply is Dictionary or not reply.ok:
			return "The guest could not speak to Wendell."
		_base(farm, who)
		for command: Array in [[&"side_step", "open", "read"],
				[&"side_read", 1, "trip"], [&"side_answer", 38.0, "offset"],
				[&"side_answer", Clock.SLOW, "set"], [&"side_choose", "pair", "pair"]]:
			reply = net._ask(guest, command[0], [ID, command[1]])
			if not reply is Dictionary or not reply.ok or farm.side_state[ID].stage != command[2] \
					or farm.side_state[ID].by != who:
				return "The guest could not reach %s: %s" % [command[2], reply]
		net._host_sync.send_farm()
		var copy: Node = guest.commands.state
		return "" if net._both(func() -> bool: return copy.side_state[ID] == farm.side_state[ID] \
			and QuestEngine.is_done(copy, ID)) else "The guest did not get the ending.")


func test_host_reach_slack_and_birthday_cover() -> String:
	return _solo(func(farm: Node) -> String:
		farm.side_state[BirthdayQuest.ID].stage = "asked"
		_home(farm, HOST)
		if farm.side_step(ID, "talk").ok or farm.side_state[ID].stage != "":
			return "Wendell is below for the birthday, but talked upstairs."
		farm.side_state[BirthdayQuest.ID].stage = "rung"
		if not farm.side_step(ID, "talk").ok:
			return "Wendell did not talk once he was back."
		_base(farm, HOST, 0, PhobosHub.REACH_M + 0.6)
		if farm.side_step(ID, "open").ok:
			return "The host reached too far."
		_base(farm, HOST, 0, PhobosHub.REACH_M + 0.4)
		return "" if farm.side_step(ID, "open").ok else "The host gave a client at the edge no slack.")


func test_withheld_without_either_gate() -> String:
	for missing: String in ["", "quest", "permit"]:
		var why := _solo(func(farm: Node) -> String:
			farm.quest_state.erase(ID)
			farm.side_state[ID] = SideCase.EMPTY.duplicate(true)
			if missing == "quest":
				farm.quest_state.erase("eight_months_late")
				farm.side_state["eight_months_late"] = SideCase.EMPTY.duplicate(true)
			elif missing == "permit":
				farm.lab_gates_kept.erase("expedition_permit")
				if farm.lab_gate_open("expedition_permit"):
					return "The permit is still open."
				# The same call book_long_haul makes, with everything but the permit in hand.
				var refused: String = Shuttle.haul_problem(Clock.ZONE, farm.lab_level(), true, 100000, 1, GameClock.elapsed_at_hour(16, 7.0),
					true, farm.lab_gate_level("expedition_permit"), farm.lab_gate_open("expedition_permit"), 0, 1.0)
				if not "expedition permit" in refused:
					return "The outer moons did not ask for this permit: " + refused
			farm.side_quests()
			_home(farm, HOST)
			if Clock.offered(farm) != (missing == ""):
				return "Offered wrongly with this gate missing: '%s'" % missing
			return "" if farm.side_step(ID, "talk").ok == (missing == "") else "Talk disagreed with the offer: " + missing)
		if why != "":
			return why
	return ""


func test_guest_refused_at_the_wrong_place_and_depth() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_frostline(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		var refused := func(command: StringName, arg: Variant) -> bool:
			var before: Dictionary = farm.side_state[ID].duplicate(true)
			var reply: Variant = net._ask(guest, command, [ID, arg])
			return reply is Dictionary and not reply.ok and reply.line != "" and farm.side_state[ID] == before
		_base(farm, who)
		if not refused.call(&"side_step", "talk"):
			return "The guest spoke to Wendell from Frostline."
		_home(farm, who)
		var reply: Variant = net._ask(guest, &"side_step", [ID, "talk"])
		if not reply is Dictionary or not reply.ok:
			return "The guest could not speak to Wendell."
		if not refused.call(&"side_step", "open"):
			return "The guest read the clock from B Shift."
		_base(farm, who, 1)
		if not refused.call(&"side_step", "open"):
			return "The guest read the clock from depth 1."
		_base(farm, who, 0, 50.0)
		return "" if refused.call(&"side_step", "open") else "The guest read the clock from out of reach.")


func test_far_stop_on_foot_and_crawls() -> String:
	return _solo(func(farm: Node) -> String:
		var spot: Vector3 = FrostlineClock.AT
		var walkers: Node = farm._walkers()
		farm.player_places[HOST] = [IceDepth.ZONE, 1]
		walkers.in_zone[HOST] = {"zone": IceDepth.ZONE, "depth": 1, "pose": [spot.x, spot.y, spot.z, 0.0, 0.0]}
		if not FarStop.at(farm, HOST, IceDepth.ZONE, spot, 1):
			return "A walker on foot at the spot was not found."
		if FarStop.at(farm, HOST, IceDepth.ZONE, spot + Vector3(20, 0, 0), 1):
			return "A walker on foot was found too far off."
		walkers.in_zone[HOST].depth = 0
		if FarStop.at(farm, HOST, IceDepth.ZONE, spot, 1):
			return "A crawl pose from another depth counted."
		farm.player_places[HOST] = [IceDepth.ZONE, 0]
		if FarStop.at(farm, HOST, Clock.ZONE, spot):
			return "A crawl matched the hub spot."
		farm.player_places[HOST] = [Clock.ZONE, 0]
		return "A crawl left over matched the hub spot." if FarStop.at(farm, HOST, Clock.ZONE, spot) else "")


func _frames(count: int = 3) -> void:
	for i: int in count:
		await (Engine.get_main_loop() as SceneTree).process_frame


func _physics() -> void:
	for i: int in 3:
		await (Engine.get_main_loop() as SceneTree).physics_frame
	await _frames()


func _page(parent: Node) -> SideCardUI:
	for child: Node in parent.get_children():
		if child is SideCardUI and not child.is_queued_for_deletion():
			return child
	return null


## Everything can be reached whole, and is at least 48 window pixels each way.
func _fits(page: SideCardUI) -> String:
	if PhoneZoom.is_small():
		var late: String = await PhonePages._until_the_phone_looks([page])
		if late != "":
			return late
	else:
		await _frames()
	var root: Window = page.get_tree().root
	var units: Vector2 = root.get_visible_rect().size
	var scale: float = minf(root.size.x / units.x, root.size.y / units.y)
	var screen: Rect2 = root.get_visible_rect().grow(0.5)
	if not screen.encloses(page._shell.panel.get_global_rect()):
		return "The page is larger than the window."
	for stop: Control in page._stops:
		stop.grab_focus()
		await _frames(2)
		var rect: Rect2 = stop.get_global_rect()
		var called: String = stop.text
		if rect.size.x * scale < 47.9 or rect.size.y * scale < 47.9:
			return "'%s' is under 48 px: %s" % [called, rect.size * scale]
		if stop.get_combined_minimum_size().x > rect.size.x + 0.5 or not screen.encloses(rect):
			return "'%s' is cut off." % called
		if page._scroll.is_ancestor_of(stop) and not page._scroll.get_global_rect().grow(0.5).encloses(rect):
			return "'%s' is cut off in the list." % called
	for label: Label in page._lines.get_children():
		var line: Rect2 = label.get_global_rect()
		if line.position.x < screen.position.x or line.end.x > screen.end.x or label.get_visible_line_count() < label.get_line_count():
			return "A line is cut off: " + label.text
		page._scroll.ensure_control_visible(label)
		await _frames(2)
		line = label.get_global_rect()
		var pane: Rect2 = page._scroll.get_global_rect().grow(0.5)
		if line.position.y < pane.position.y or line.end.y > pane.end.y:
			return "A line cannot be scrolled into view: " + label.text
	return ""


## Presses the real button: by mouse, or by walking the focus to it with keys or the D-pad.
func _use_button(page: SideCardUI, caption: String, mode: String) -> String:
	var found: Array = page._stops.filter(func(stop: Control) -> bool: return stop is Button and stop.text == PlayerText.glue(caption))
	if found.size() != 1:
		return "No button '%s'." % caption
	var button: Button = found[0]
	var controls := Cards.new()
	controls.root = page.get_tree().root
	page._hold_until = 0
	if mode == "mouse":
		button.grab_focus()  # scrolls it into view, as a wheel would
		await _frames(2)
		controls._click(button)
	else:
		var pad: bool = mode == "pad"
		for i: int in page._stops.size() + 1:
			if controls.root.gui_get_focus_owner() == button:
				break
			controls._press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN if pad else -1)
		if controls.root.gui_get_focus_owner() != button:
			return "Could not walk to '%s'." % caption
		controls._press(KEY_ENTER, JOY_BUTTON_A if pad else -1)
	await _frames()
	return ""


func _interact(root: Window, mode: String) -> void:
	var event: InputEvent
	for action: InputEvent in InputMap.action_get_events(&"interact"):
		if (mode == "pad") == (action is InputEventJoypadButton) and (action is InputEventJoypadButton or action is InputEventKey):
			event = action.duplicate()
			break
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)


func _one_ending(yard: RefCounted, pick: String, mode: String) -> String:
	GameState.side_state = SideCase.clean()
	GameState.quest_state.erase(ID)
	Offers._before_frostline(GameState)
	GameState.side_quests()
	GameState._set_place(HOST, "", 0)
	var scene: WalkAreaScene = yard._scene(BShift.ID, BShift.CELLS.wendell)
	var at: Vector3 = scene.walker.position
	CoopWalkers.enter_area(HOST, BShift.ID, [at.x, at.y, at.z, 0.0, 0.0])
	await _physics()
	var why: String = await _at_home(scene, mode)
	scene.free()
	CoopWalkers.forget()
	if why != "":
		return why
	GameState._set_place(HOST, Clock.ZONE, 0)
	var hub := (load("res://scenes/moon_hub.tscn") as PackedScene).instantiate() as MoonHub
	(Engine.get_main_loop() as SceneTree).root.add_child(hub)
	hub._seen_trip = true  # no shuttle trip here: after GRACE_S the hub would fly home and take the next click
	why = await _at_base(hub, pick, mode)
	hub.free()
	CoopWalkers.forget()
	return why


func _at_home(scene: WalkAreaScene, mode: String) -> String:
	scene.use_nearest()
	await _frames()
	var page: SideCardUI = _page(scene)
	if page == null:
		return "Wendell's page did not open."
	var why: String = await _fits(page)
	if why == "":
		why = await _use_button(page, Clock.line("older"), mode)
	var usual := scene.get_tree().get_first_node_in_group(SticksUI.GROUP) as SticksUI
	if why != "" or usual == null or is_instance_valid(page) or not RoverController.input_blocked:
		return why + " The usual page did not take over."
	usual.free()
	if RoverController.input_blocked:
		return "Closing the usual page left the controls held."
	scene.use_nearest()
	await _frames()
	page = _page(scene)
	why = await _use_button(page, Clock.line("ask"), mode)
	if why == "" and GameState.side_state[ID].stage != "asked":
		why = "Asking did not start the quest."
	if why == "":
		why = await _fits(page)
	if why == "" and not Clock.line("older") in page._stops.map(func(stop: Control) -> String: return str(stop.get("text")).replace(char(0x00a0), " ")):
		why = "No way to the usual page while asked."
	page.free()
	if why != "":
		return why
	var stage: String = GameState.side_state[ID].stage
	GameState.side_state[ID].stage = "trip"
	scene.use_nearest()
	await _frames()
	if RulerQuest.offered(GameState):
		page = _page(scene)
		if page == null or page.quest != RulerQuest.ID:
			return "On the way, Wendell should still offer his ruler."
		why = await _use_button(page, Clock.line("older"), mode)
	usual = scene.get_tree().get_first_node_in_group(SticksUI.GROUP) as SticksUI
	if _page(scene) != null or usual == null:
		return "On the way, Wendell should have his usual page."
	usual.free()
	GameState.side_state[ID].stage = stage
	return why


func _at_base(hub: MoonHub, pick: String, mode: String) -> String:
	await _physics()
	hub.walker.position.x = FrostlineClock.AT.x + 1.5
	hub.walker.position.z = FrostlineClock.AT.z + 1.5
	await _physics()
	if not FarStop.at(GameState, HOST, Clock.ZONE, FrostlineClock.AT, 0, PhobosHub.REACH_M):
		return "The live hub did not record where the player stands."
	_interact(hub.get_tree().root, mode)
	await _frames()
	var page: SideCardUI = _page(hub)
	if page == null:
		return "The clock's page did not open."
	var steps: Array = [[Clock.line("read_clock"), "read"], [Clock.line("read_log"), "trip"],
		["3", "trip"], ["8", "trip"], [SideCase.words("answer"), "offset"],
		[Clock.line("slow").format(Clock.facts()), "set"], [Clock.line(Clock.BUTTONS[pick]), pick]]
	for step: Array in steps:
		var why: String = await _fits(page)
		if why == "":
			why = await _use_button(page, step[0], mode)
		if why == "" and GameState.side_state[ID].stage != step[1]:
			why = "'%s' left the stage at %s: %s" % [step[0], GameState.side_state[ID].stage, page._shell.note.text]
		if why != "":
			return why
	var ending: String = await _fits(page)
	if ending == "" and not page._said.has(PlayerText.glue(Clock.line(Clock.ENDINGS[pick]).format(Clock.facts()))):
		ending = "The ending was not told."
	if ending == "":
		ending = await _use_button(page, SideCase.words("close"), mode)
	if ending == "" and (is_instance_valid(page) or RoverController.input_blocked):
		ending = "Close did not give the controls back."
	return ending


func test_real_pages_through_each_ending() -> String:
	var yard := Yard.new()
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var held: Dictionary = SaveGame.snapshot()
	var kept: Array = [root.size, root.content_scale_size, GameClock.elapsed_days, GameClock.morning_waits,
		Controls.last_device, GameState.player_places.duplicate(true)]
	GameClock.elapsed_days = 5.25
	GameClock.morning_waits = true
	var why: String = await yard._held(func() -> String:
		for dim: Vector2i in SIZES:
			root.size = dim
			root.content_scale_size = GameSettings.units_for(dim)
			for i: int in Clock.PICKS.size():
				var mode: String = ["mouse", "keys", "pad"][i]
				var problem: String = await _one_ending(yard, Clock.PICKS[i], mode)
				if problem != "":
					return "%s, %s at %s: %s" % [Clock.PICKS[i], mode, dim, problem]
		return "")
	root.size = kept[0]
	root.content_scale_size = kept[1]
	GameClock.elapsed_days = kept[2]
	GameClock.morning_waits = kept[3]
	Controls.last_device = kept[4]
	GameState.player_places = kept[5]
	return why + SaveGame.restore(held)
